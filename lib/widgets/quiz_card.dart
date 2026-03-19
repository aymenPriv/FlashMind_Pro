import 'package:flutter/material.dart';
import '../models/quiz_item.dart';

// Punctuation helper — same logic as flashcards_screen
String _ensureQuestionMark(String text) {
  final t = text.trim();
  if (t.isEmpty) return t;
  final last = t[t.length - 1];
  if (last == '?' || last == '.' || last == '!') return t;
  final lower = t.toLowerCase();
  final questionStarters = [
    'why ', 'how ', 'what ', 'when ', 'where ', 'which ', 'who ',
    'is ', 'are ', 'does ', 'do ', 'can ', 'could ', 'should ',
  ];
  return questionStarters.any((w) => lower.startsWith(w)) ? '$t?' : '$t.';
}

class QuizCard extends StatelessWidget {
  final int index;
  final QuizItem item;
  final ValueChanged<String> onSelect;

  const QuizCard({
    super.key,
    required this.index,
    required this.item,
    required this.onSelect,
  });

  Color _optionBg(String key) {
    if (item.selectedAnswer == null) return Colors.white;
    if (key == item.correctAnswer) return const Color(0xFFE7F8EC);
    if (key == item.selectedAnswer && key != item.correctAnswer) {
      return const Color(0xFFFFEFEF);
    }
    return Colors.white;
  }

  Color _optionBorder(String key) {
    if (item.selectedAnswer == null) return const Color(0xFFE0DBF8);
    if (key == item.correctAnswer) return const Color(0xFF4CAF50);
    if (key == item.selectedAnswer && key != item.correctAnswer) {
      return const Color(0xFFE53935);
    }
    return const Color(0xFFE0DBF8);
  }

  @override
  Widget build(BuildContext context) {
    // Guard: only show correctAnswer feedback if it's a single valid letter
    final validAnswer = RegExp(r'^[ABCD]$').hasMatch(item.correctAnswer);
    final isCorrect = item.selectedAnswer == item.correctAnswer;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.65),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD8D1F7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Question
          Text(
            "${index + 1}. ${_ensureQuestionMark(item.question)}",
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),

          // Options
          ...item.options.entries.map(
                (entry) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: _optionBg(entry.key),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _optionBorder(entry.key)),
                ),
                child: InkWell(
                  onTap: item.selectedAnswer == null
                      ? () => onSelect(entry.key)
                      : null,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            "${entry.key}) ${entry.value}",
                            style: const TextStyle(fontSize: 14),
                          ),
                        ),
                        // Show tick/cross icon after answering
                        if (item.selectedAnswer != null)
                          if (entry.key == item.correctAnswer)
                            const Icon(Icons.check_circle,
                                color: Color(0xFF4CAF50), size: 18)
                          else if (entry.key == item.selectedAnswer)
                            const Icon(Icons.cancel,
                                color: Color(0xFFE53935), size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Result line
          if (item.selectedAnswer != null) ...[
            const SizedBox(height: 6),
            if (isCorrect)
              const Text(
                "Correct!",
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1C7C3A),
                ),
              )
            else if (validAnswer)
              Text(
                "Correct answer: ${item.correctAnswer}",
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFB42318),
                ),
              )
            else
            // Fallback if model gave a garbage answer — don't show "A OR B OR C OR D"
              const Text(
                "Answer unclear — check the highlighted option",
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: Colors.black54,
                  fontSize: 13,
                ),
              ),
          ],
        ],
      ),
    );
  }
}