import '../../../core/network/api_client.dart';

class CompatibilityQuestion {
  final int id;
  final String question;
  final List<String> options;

  const CompatibilityQuestion({
    required this.id,
    required this.question,
    required this.options,
  });

  factory CompatibilityQuestion.fromJson(Map<String, dynamic> json) {
    return CompatibilityQuestion(
      id: (json['id'] as num).toInt(),
      question: json['question']?.toString() ?? '',
      options: (json['options'] as List<dynamic>)
          .map((option) => option.toString())
          .toList(),
    );
  }
}

class CompatibilityAnswerState {
  final Map<int, String> answers;
  final int answeredCount;
  final int totalQuestions;
  final bool isComplete;

  const CompatibilityAnswerState({
    required this.answers,
    required this.answeredCount,
    required this.totalQuestions,
    required this.isComplete,
  });

  factory CompatibilityAnswerState.fromJson(Map<String, dynamic> json) {
    final answerList = json['answers'] as List<dynamic>? ?? [];

    final answers = <int, String>{};
    for (final item in answerList) {
      final answer = Map<String, dynamic>.from(item as Map);
      answers[(answer['questionId'] as num).toInt()] =
          answer['selectedOption'].toString();
    }

    return CompatibilityAnswerState(
      answers: answers,
      answeredCount: (json['answeredCount'] as num?)?.toInt() ??
          answers.length,
      totalQuestions: (json['totalQuestions'] as num?)?.toInt() ?? 10,
      isComplete: json['isComplete'] == true,
    );
  }
}

class CompatibilityComparison {
  final bool isAvailable;
  final String? reason;
  final int? score;
  final Map<String, dynamic> breakdown;
  final int? youCompleted;
  final int? themCompleted;
  final int? totalQuestions;

  const CompatibilityComparison({
    required this.isAvailable,
    this.reason,
    this.score,
    this.breakdown = const {},
    this.youCompleted,
    this.themCompleted,
    this.totalQuestions,
  });

  factory CompatibilityComparison.fromJson(Map<String, dynamic> json) {
    final completed = json['completed'] is Map
        ? Map<String, dynamic>.from(json['completed'] as Map)
        : <String, dynamic>{};

    final rawBreakdown = json['breakdown'] is Map
        ? Map<String, dynamic>.from(json['breakdown'] as Map)
        : <String, dynamic>{};

    final rawScore = json['score'];

    return CompatibilityComparison(
      isAvailable: json['isAvailable'] == true,
      reason: json['reason']?.toString(),
      score: rawScore is num ? rawScore.toInt() : null,
      breakdown: rawBreakdown,
      youCompleted: (completed['you'] as num?)?.toInt(),
      themCompleted: (completed['them'] as num?)?.toInt(),
      totalQuestions: (completed['total'] as num?)?.toInt(),
    );
  }
}
class CompatibilityRepository {
  final ApiClient _apiClient;

  CompatibilityRepository({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  Future<List<CompatibilityQuestion>> getQuestions() async {
    final response = await _apiClient.get('/compatibility/questions');

    if (!response.isSuccess) {
      throw Exception(
        response.errorMessage ?? 'Could not load compatibility questions.',
      );
    }

    final data = Map<String, dynamic>.from(response.data as Map);
    final questions = data['questions'] as List<dynamic>? ?? [];

    return questions
        .map(
          (question) => CompatibilityQuestion.fromJson(
            Map<String, dynamic>.from(question as Map),
          ),
        )
        .toList();
  }

  Future<CompatibilityAnswerState> getMyAnswers() async {
    final response = await _apiClient.get('/compatibility/me');

    if (!response.isSuccess) {
      throw Exception(
        response.errorMessage ?? 'Could not load your answers.',
      );
    }

    return CompatibilityAnswerState.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<CompatibilityAnswerState> saveAnswers(
    Map<int, String> answers,
  ) async {
    final response = await _apiClient.put(
      '/compatibility/me',
      body: {
        'answers': answers.entries
            .map(
              (entry) => {
                'questionId': entry.key,
                'selectedOption': entry.value,
              },
            )
            .toList(),
      },
    );

    if (!response.isSuccess) {
      throw Exception(
        response.errorMessage ?? 'Could not save your answers.',
      );
    }

    return CompatibilityAnswerState.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }
  Future<CompatibilityComparison> getCompatibility(String userId) async {
    if (userId.trim().isEmpty) {
      throw ArgumentError('A valid user ID is required.');
    }

    final response = await _apiClient.get(
      '/compatibility/${Uri.encodeComponent(userId)}',
    );

    if (!response.isSuccess) {
      throw Exception(
        response.errorMessage ?? 'Could not load compatibility.',
      );
    }

    final data = response.data;
    if (data is! Map) {
      throw const FormatException(
        'The compatibility response has an invalid format.',
      );
    }

    try {
      return CompatibilityComparison.fromJson(
        Map<String, dynamic>.from(data),
      );
    } catch (error) {
      throw FormatException(
        'Could not read compatibility data: $error',
      );
    }
  }
}

