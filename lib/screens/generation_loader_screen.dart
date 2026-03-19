// lib/screens/generation_loader_screen.dart

import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  GenerationLoaderScreen
//
//  Full-screen loading overlay shown during flashcard / quiz generation.
//
//  [statusNotifier] is optional. When provided (quiz loop), it drives a live
//  subtitle showing "Generating question 2 of 5..." as each pass completes.
//  When absent (flashcards), just the title and spinner are shown.
// ─────────────────────────────────────────────────────────────────────────────

class GenerationLoaderScreen extends StatelessWidget {
  final String title;
  final ValueNotifier<String>? statusNotifier;

  const GenerationLoaderScreen({
    super.key,
    required this.title,
    this.statusNotifier,
  });

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Prevent back-swipe during generation
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Spinner
                  SizedBox(
                    width: 56,
                    height: 56,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppColors.primaryBlue,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Title
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Live subtitle — only shown when statusNotifier is provided
                  if (statusNotifier != null)
                    ValueListenableBuilder<String>(
                      valueListenable: statusNotifier!,
                      builder: (context, value, _) => AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: Text(
                          value,
                          key: ValueKey(value),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ),
                    )
                  else
                    Text(
                      "This may take a moment...",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade500,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}