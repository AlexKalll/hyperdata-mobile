import '../../../../core/api/api_client.dart';

class EvaluationMetric {
  final String key;
  final String label;
  final String description;

  EvaluationMetric.fromJson(Map<String, dynamic> json)
      : key = json['key'] as String,
        label = json['label'] as String,
        description = json['description'] as String;
}

class EvaluationAnswer {
  final String id;
  final String label;
  final String text;
  final Map<String, int> ratings;

  EvaluationAnswer.fromJson(Map<String, dynamic> json)
      : id = json['id'] as String,
        label = json['label'] as String,
        text = json['text'] as String,
        ratings = Map<String, int>.from(json['ratings'] as Map);
}

class EvaluationReview {
  final int qid;
  final String questionId;
  final String question;
  final int version;
  final String status;
  final int scaleMax;
  final List<EvaluationMetric> metrics;
  final List<EvaluationAnswer> answers;

  EvaluationReview.fromJson(Map<String, dynamic> json)
      : qid = json['qid'] as int,
        questionId = json['question_id'] as String,
        question = json['question'] as String,
        version = json['version'] as int,
        status = json['status'] as String,
        scaleMax = json['rubric']['scale_max'] as int,
        metrics = (json['rubric']['metrics'] as List)
            .map((item) =>
                EvaluationMetric.fromJson(Map<String, dynamic>.from(item)))
            .toList(),
        answers = (json['answers'] as List)
            .map((item) =>
                EvaluationAnswer.fromJson(Map<String, dynamic>.from(item)))
            .toList();
}

class EvaluationRemoteDataSource {
  final ApiClient client;
  EvaluationRemoteDataSource(this.client);

  Future<Map<String, dynamic>> assigned(int page) async {
    final response =
        await client.get('/model-evaluation/assigned', params: {'page': page});
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<Map<String, dynamic>> questions(String taskId, int page) async {
    final response = await client.get(
        '/model-evaluation/tasks/$taskId/questions',
        params: {'page': page});
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<EvaluationReview> open(String taskId, int qid) async {
    final response = await client
        .post('/model-evaluation/tasks/$taskId/questions/$qid/open');
    return EvaluationReview.fromJson(
        Map<String, dynamic>.from(response.data['data']));
  }

  Future<EvaluationReview> save(String taskId, EvaluationReview review,
      Map<String, Map<String, int>> ratings, bool submit) async {
    final response = await client.put(
        '/model-evaluation/tasks/$taskId/questions/${review.qid}/review',
        data: {
          'version': review.version,
          'ratings': ratings,
          'submit': submit,
        });
    return EvaluationReview.fromJson(
        Map<String, dynamic>.from(response.data['data']));
  }
}
