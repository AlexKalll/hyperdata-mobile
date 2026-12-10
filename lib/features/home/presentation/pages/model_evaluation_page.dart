import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/api/api_client.dart';
import '../../data/datasources/evaluation_remote_data_source.dart';

class ModelEvaluationPage extends StatefulWidget {
  const ModelEvaluationPage({super.key});

  @override
  State<ModelEvaluationPage> createState() => _ModelEvaluationPageState();
}

class _ModelEvaluationPageState extends State<ModelEvaluationPage> {
  final _source = EvaluationRemoteDataSource(Get.find<ApiClient>());
  Map<String, dynamic>? _list;
  Map<String, dynamic>? _task;
  EvaluationReview? _review;
  Map<String, Map<String, int>> _ratings = {};
  final Set<String> _expanded = {};
  int _page = 1;
  bool _busy = false;
  bool _dirty = false;
  String? _error;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = _task == null
          ? await _source.assigned(_page)
          : await _source.questions(_task!['id'] as String, _page);
      if (mounted) setState(() => _list = data);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(int qid) async {
    if (_dirty) {
      setState(
          () => _error = 'Save your draft before opening another question.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      final review = await _source.open(_task!['id'] as String, qid);
      if (mounted) {
        setState(() {
          _review = review;
          _ratings = {
            for (final answer in review.answers)
              answer.id: Map.of(answer.ratings)
          };
          _expanded.clear();
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(bool submit) async {
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      final review = await _source.save(
          _task!['id'] as String, _review!, _ratings, submit);
      if (!mounted) return;
      setState(() {
        _review = review;
        _dirty = false;
        _message = submit ? 'Review submitted. Thank you.' : 'Draft saved.';
      });
      final questions = await _source.questions(_task!['id'] as String, _page);
      if (mounted) setState(() => _list = questions);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _chooseTask(Map<String, dynamic>? task) {
    if (_dirty || _busy) return;
    setState(() {
      _task = task;
      _page = 1;
      _list = null;
      _review = null;
      _ratings = {};
      _message = null;
      _error = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final review = _review;
    final complete = review != null &&
        review.answers.every((answer) => review.metrics
            .every((metric) => _ratings[answer.id]?[metric.key] != null));
    return PopScope(
      canPop: !_dirty && !_busy,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _dirty) {
          setState(() => _error =
              'Save your draft before leaving, or discard unsaved scores.');
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Model evaluations')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          if (_task != null) ...[
            TextButton(
                onPressed: _busy || _dirty ? null : () => _chooseTask(null),
                child: const Text('Back to evaluations')),
            Text(_task!['name'] as String,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            const Text(
                'Answers are anonymous and shuffled. Read every answer fully and rate each selected metric. Equal scores are allowed. Save drafts before leaving; submitted reviews are final.'),
            const SizedBox(height: 12),
            Text(
                '${_list?['submitted'] ?? 0} / ${_list?['total'] ?? 0} submitted'),
          ] else
            const Text(
                'Choose an assigned evaluation task. Contributors and reviewers can evaluate.'),
          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: Colors.red)),
            if (_review != null)
              TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            _dirty = false;
                            _review = null;
                            _ratings = {};
                            _error = null;
                          }),
                  child: const Text('Discard unsaved scores and reopen')),
            if (!_dirty)
              TextButton(
                  onPressed: _busy ? null : _load,
                  child: const Text('Retry loading')),
          ],
          if (_message != null)
            Text(_message!, style: const TextStyle(color: Colors.green)),
          if (_busy) const LinearProgressIndicator(),
          for (final item in (_list?['result'] as List? ?? []))
            Card(
                child: ListTile(
              title: Text(_task == null
                  ? item['name'] as String
                  : 'Question ${item['question_id']}'),
              subtitle: _task == null
                  ? null
                  : Text('${item['status']} · ${item['question']}',
                      maxLines: 2, overflow: TextOverflow.ellipsis),
              selected: _task != null && review?.qid == item['qid'],
              onTap: _busy
                  ? null
                  : () => _task == null
                      ? _chooseTask(Map<String, dynamic>.from(item))
                      : _open(item['qid'] as int),
            )),
          if (!_busy && _list != null && (_list!['result'] as List).isEmpty)
            Text(_task == null
                ? 'No assigned evaluations yet.'
                : 'No questions imported yet.'),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            TextButton(
                onPressed: _busy || _dirty || _page <= 1
                    ? null
                    : () {
                        setState(() => _page--);
                        _load();
                      },
                child: const Text('Previous')),
            Text(
                '$_page / ${(_list?['totalPages'] as int? ?? 0) < 1 ? 1 : _list!['totalPages']}'),
            TextButton(
                onPressed: _busy ||
                        _dirty ||
                        _page >= (_list?['totalPages'] as int? ?? 0)
                    ? null
                    : () {
                        setState(() => _page++);
                        _load();
                      },
                child: const Text('Next')),
          ]),
          if (review != null) ...[
            const Divider(),
            Text('Question ${review.questionId}',
                style: Theme.of(context).textTheme.titleMedium),
            SelectableText(review.question),
            Text(review.scaleMax == 5
                ? '1 Bad · 2 Poor · 3 Fair · 4 Good · 5 Excellent'
                : 'Legacy scale: 1 Very bad · 10 Excellent'),
            for (final answer in review.answers)
              Card(
                  child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(answer.label,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Text(answer.text,
                          maxLines: _expanded.contains(answer.id) ? null : 6,
                          overflow: _expanded.contains(answer.id)
                              ? null
                              : TextOverflow.ellipsis),
                      if (answer.text.length > 120 ||
                          answer.text.split('\n').length > 6)
                        TextButton(
                            onPressed: () => setState(() {
                                  if (!_expanded.add(answer.id)) {
                                    _expanded.remove(answer.id);
                                  }
                                }),
                            child: Text(_expanded.contains(answer.id)
                                ? 'Show less'
                                : 'Show more')),
                      for (final metric in review.metrics) ...[
                        const SizedBox(height: 12),
                        Text('${metric.label}: ${metric.description}'),
                        RadioGroup<int>(
                          groupValue: _ratings[answer.id]?[metric.key],
                          onChanged: (score) {
                            if (score == null ||
                                _busy ||
                                review.status == 'submitted') {
                              return;
                            }
                            setState(() {
                              _ratings.putIfAbsent(
                                  answer.id, () => {})[metric.key] = score;
                              _dirty = true;
                              _message = null;
                            });
                          },
                          child: Wrap(children: [
                            for (int score = 1;
                                score <= review.scaleMax;
                                score++)
                              Semantics(
                                  label:
                                      '${answer.label} ${metric.label} $score',
                                  child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Radio<int>(
                                            value: score,
                                            enabled: !_busy &&
                                                review.status != 'submitted'),
                                        Text('$score'),
                                      ])),
                          ]),
                        ),
                      ],
                    ]),
              )),
            if (review.status == 'submitted')
              const Text('Submitted · read only',
                  style: TextStyle(color: Colors.green))
            else ...[
              if (_dirty) const Text('Unsaved scores'),
              OutlinedButton(
                  onPressed: _busy ? null : () => _save(false),
                  child: const Text('Save draft')),
              FilledButton(
                  onPressed: _busy || !complete ? null : () => _save(true),
                  child: const Text('Submit final ratings')),
            ],
          ],
        ]),
      ),
    );
  }
}
