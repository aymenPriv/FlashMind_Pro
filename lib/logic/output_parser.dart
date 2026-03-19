// lib/logic/output_parser.dart
//
// Post-processing and parsing for raw LLM output.
// Pure functions — no Flutter or state dependencies.

import '../models/flashcard_item.dart';
import '../models/quiz_item.dart';

class OutputParser {
  OutputParser._();

  static String cleanSummary(String raw) {
    const stopMarkers = [
      "[END]",
      "<|im_end|>",
      "<|endoftext|>",
      "Flashcards:",
      "Flashcard 1:",
      "Q:",
      "Quiz:",
      "ANSWER:",
      "In conclusion",
      "I hope this",
      "Let me know",
      "Feel free to",
      "Note:",
      "Example:",
      "Additional",
      "Furthermore",
      "Moreover",
    ];

    String cleaned = raw;
    for (final marker in stopMarkers) {
      final index = cleaned.indexOf(marker);
      if (index != -1) {
        cleaned = cleaned.substring(0, index).trim();
      }
    }

    final sentences = cleaned.split(RegExp(r'(?<=[.!?])\s+'));
    if (sentences.length > 5) {
      cleaned = sentences.take(5).join(' ');
    }

    return cleaned.trim();
  }

  static String formatFlashcardAnswer(String answer) {
    if (answer.contains('\n')) return answer;

    final parts = answer
        .split(RegExp(r'[,;]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    if (parts.length < 2) return answer;

    final avgWords =
        parts.map((p) => p.split(' ').length).reduce((a, b) => a + b) /
            parts.length;
    if (avgWords < 3) return answer;

    return parts
        .map((p) => '• ${p[0].toUpperCase()}${p.substring(1)}')
        .join('\n');
  }


  static List<FlashcardItem> parseFlashcards(String raw) {
    String cleaned = 'Q:$raw';


    cleaned = cleaned
        .replaceAll(RegExp(r'<\|im_end\|>.*', dotAll: true), '')
        .replaceAll(RegExp(r'\[END\].*', dotAll: true), '');

    cleaned = cleaned
        .replaceAll(RegExp(r'\bQ\d+[:.)]\s*', caseSensitive: false), 'Q: ')
        .replaceAll(RegExp(r'\bA\d+[:.)]\s*', caseSensitive: false), 'A: ');

    cleaned = cleaned
        .replaceAllMapped(
      RegExp(r'([^\n])(Q:)', caseSensitive: false),
          (m) => '${m.group(1)!}\n${m.group(2)!}',
    )
        .replaceAllMapped(
      RegExp(r'([^\n])(A:)', caseSensitive: false),
          (m) => '${m.group(1)!}\n${m.group(2)!}',
    );

    final lines = cleaned
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final List<FlashcardItem> cards = [];
    String? currentQuestion;
    String? currentAnswer;

    for (final line in lines) {
      final upper = line.toUpperCase();
      if (upper.startsWith('Q:')) {
        if (currentQuestion != null && currentAnswer != null) {
          cards.add(FlashcardItem(
            question: currentQuestion.trim(),
            answer: formatFlashcardAnswer(currentAnswer.trim()),
          ));
        }
        currentQuestion = line.substring(2).trim();
        currentAnswer = null;
      } else if (upper.startsWith('A:')) {
        currentAnswer = line.substring(2).trim();
      } else {
        if (currentAnswer != null) {
          currentAnswer = '$currentAnswer $line'.trim();
        } else if (currentQuestion != null) {
          currentQuestion = '$currentQuestion $line'.trim();
        }
      }
    }


    if (currentQuestion != null && currentAnswer != null) {
      cards.add(FlashcardItem(
        question: currentQuestion.trim(),
        answer: formatFlashcardAnswer(currentAnswer.trim()),
      ));
    }

    return cards
        .where((c) => c.question.isNotEmpty && c.answer.isNotEmpty)
        .take(4)
        .toList();
  }


  static List<QuizItem> parseQuiz(String raw) {
    String cleaned = raw;

    cleaned = cleaned
        .replaceAll(RegExp(r'<\|im_end\|>.*', dotAll: true), '')
        .replaceAll(RegExp(r'\[END\].*', dotAll: true), '')
        .replaceAll(RegExp(r'\bQ\d+[:.)]\s*', caseSensitive: false), 'Q: ')
        .replaceAll(
        RegExp(r'\bQuestion\s+\d+[:.)]\s*', caseSensitive: false), 'Q: ')
        .replaceAll(RegExp(r'^\d+[:.)]\s*', multiLine: true), 'Q: ');

    // Put labels on their own lines if the model runs things together
    for (final label in ['Q:', 'A:', 'B:', 'C:', 'D:', 'ANSWER:']) {
      cleaned = cleaned.replaceAllMapped(
        RegExp(r'([^\n])(' + RegExp.escape(label) + r')', caseSensitive: false),
            (m) => '${m.group(1)!}\n${m.group(2)!}',
      );
    }

    final lines = cleaned
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final List<QuizItem> items = [];

    String? question;
    String? optA;
    String? optB;
    String? optC;
    String? optD;
    String? answer;

    bool isLikelyQuestionLine(String line) {
      final upper = line.toUpperCase();
      if (upper.startsWith('Q:') ||
          upper.startsWith('A:') ||
          upper.startsWith('B:') ||
          upper.startsWith('C:') ||
          upper.startsWith('D:') ||
          upper.startsWith('ANSWER:')) {
        return false;
      }
      return line.endsWith('?');
    }

    void flush() {
      if (question != null &&
          optA != null &&
          optB != null &&
          optC != null &&
          optD != null &&
          answer != null) {
        items.add(
          QuizItem(
            question: question!.trim(),
            options: {
              'A': optA!.trim(),
              'B': optB!.trim(),
              'C': optC!.trim(),
              'D': optD!.trim(),
            },
            correctAnswer: answer!.trim(),
          ),
        );
      }
      question = null;
      optA = null;
      optB = null;
      optC = null;
      optD = null;
      answer = null;
    }

    for (final line in lines) {
      final upper = line.toUpperCase();

      if (upper.startsWith('Q:')) {
        flush();
        question = line.substring(2).trim();
      } else if (question == null && isLikelyQuestionLine(line)) {
        flush();
        question = line.trim();
      } else if (upper.startsWith('A:')) {
        optA = line.substring(2).trim();
      } else if (upper.startsWith('B:')) {
        optB = line.substring(2).trim();
      } else if (upper.startsWith('C:')) {
        optC = line.substring(2).trim();
      } else if (upper.startsWith('D:')) {
        optD = line.substring(2).trim();
      } else if (upper.startsWith('ANSWER:')) {
        final rawAns = line.substring(7).trim().toUpperCase();
        final match = RegExp(r'\b([ABCD])\b').firstMatch(rawAns);
        answer = match?.group(1);
      } else {
        if (answer == null) {
          if (optD != null) {
            optD = '$optD $line'.trim();
          } else if (optC != null) {
            optC = '$optC $line'.trim();
          } else if (optB != null) {
            optB = '$optB $line'.trim();
          } else if (optA != null) {
            optA = '$optA $line'.trim();
          } else if (question != null) {
            question = '$question $line'.trim();
          }
        }
      }
    }

    flush();

    return items.take(5).toList();
  }
}