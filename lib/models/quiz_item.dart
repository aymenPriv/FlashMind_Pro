class QuizItem {
  final String question;
  final Map<String, String> options;
  final String correctAnswer;
  String? selectedAnswer;

  QuizItem({
    required this.question,
    required this.options,
    required this.correctAnswer,
    this.selectedAnswer,
  });
}