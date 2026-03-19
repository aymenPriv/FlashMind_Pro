import 'package:flutter/material.dart';
import '../models/flashcard_item.dart';

class FlashcardView extends StatefulWidget {
  final FlashcardItem card;

  const FlashcardView({
    super.key,
    required this.card,
  });

  @override
  State<FlashcardView> createState() => _FlashcardViewState();
}

class _FlashcardViewState extends State<FlashcardView> {
  bool showAnswer = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        setState(() {
          showAnswer = !showAnswer;
        });
      },
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.65),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFD8D1F7)),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: showAnswer
              ? Column(
            key: const ValueKey("answer"),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Answer",
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF6D4AFF),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.card.answer,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.45,
                ),
              ),
            ],
          )
              : Column(
            key: const ValueKey("question"),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Question",
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF6D4AFF),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.card.question,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                "Tap to reveal answer",
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.black54,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}