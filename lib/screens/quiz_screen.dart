import 'package:flutter/material.dart';
import '../models/quiz_item.dart';
import '../widgets/quiz_card.dart';

class QuizScreen extends StatefulWidget {
  final List<QuizItem> quizItems;
  final String title;

  const QuizScreen({
    super.key,
    required this.quizItems,
    this.title = "Quiz",
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  int get score {
    int total = 0;
    for (final item in widget.quizItems) {
      if (item.selectedAnswer == item.correctAnswer) {
        total++;
      }
    }
    return total;
  }

  int get answeredCount {
    return widget.quizItems.where((q) => q.selectedAnswer != null).length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F4FB),
      appBar: AppBar(
        title: Text(widget.title),
      ),
      body: widget.quizItems.isEmpty
          ? const Center(
        child: Text("No quiz questions available."),
      )
          : Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Text(
                "Answered: $answeredCount / ${widget.quizItems.length}\nScore: $score",
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: widget.quizItems.length,
                itemBuilder: (context, index) {
                  return QuizCard(
                    index: index,
                    item: widget.quizItems[index],
                    onSelect: (choice) {
                      setState(() {
                        widget.quizItems[index].selectedAnswer = choice;
                      });
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}