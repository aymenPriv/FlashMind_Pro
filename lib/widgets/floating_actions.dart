import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class FloatingActions extends StatelessWidget {
  final VoidCallback onUpload;
  final VoidCallback onSummarize;
  final VoidCallback onFlashcards;
  final VoidCallback onQuiz;

  const FloatingActions({
    super.key,
    required this.onUpload,
    required this.onSummarize,
    required this.onFlashcards,
    required this.onQuiz,
  });

  void _showActions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: false,
      builder: (context) {
        Widget actionTile({
          required IconData icon,
          required String label,
          required VoidCallback onTap,
        }) {
          return Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                Navigator.pop(context);
                onTap();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Icon(icon, color: AppColors.primaryBlue),
                    const SizedBox(width: 12),
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF7FAFF),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  actionTile(
                    icon: Icons.upload_file_rounded,
                    label: "Upload",
                    onTap: onUpload,
                  ),
                  const SizedBox(height: 8),
                  actionTile(
                    icon: Icons.subject_rounded,
                    label: "Summarize",
                    onTap: onSummarize,
                  ),
                  const SizedBox(height: 8),
                  actionTile(
                    icon: Icons.style_rounded,
                    label: "Flashcards",
                    onTap: onFlashcards,
                  ),
                  const SizedBox(height: 8),
                  actionTile(
                    icon: Icons.quiz_rounded,
                    label: "Quiz",
                    onTap: onQuiz,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _showActions(context),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.primaryBlue,
        ),
        child: const Icon(
          Icons.add,
          color: Colors.white,
        ),
      ),
    );
  }
}