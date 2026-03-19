import 'package:flutter/material.dart';
import '../models/flashcard_item.dart';
import '../theme/app_colors.dart';

// ─────────────────────────────────────────────
//  Punctuation helper (fix #4)
// ─────────────────────────────────────────────

String _ensurePunctuation(String text) {
  final t = text.trim();
  if (t.isEmpty) return t;
  final last = t[t.length - 1];
  if (last == '?' || last == '.' || last == '!') return t;
  final lower = t.toLowerCase();
  final questionStarters = [
    'why ', 'how ', 'what ', 'when ', 'where ', 'which ', 'who ',
    'is ', 'are ', 'does ', 'do ', 'can ', 'could ', 'should ',
  ];
  final looksLikeQuestion = questionStarters.any((w) => lower.startsWith(w));
  return looksLikeQuestion ? '$t?' : '$t.';
}

// ─────────────────────────────────────────────
//  Screen
// ─────────────────────────────────────────────

class FlashcardsScreen extends StatefulWidget {
  final List<FlashcardItem> flashcards;
  final String title;

  const FlashcardsScreen({
    super.key,
    required this.flashcards,
    required this.title,
  });

  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.flashcards.length;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F2F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF3F2F8),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.title,
          style: const TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w600,
            fontSize: 17,
          ),
        ),
        centerTitle: false,
      ),
      body: Column(
        children: [
          // ── Progress bar — smooth TweenAnimationBuilder (fix #2) ───
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(
                begin: 0,
                end: total > 0 ? (_currentIndex + 1) / total : 0,
              ),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeInOut,
              builder: (context, value, _) => ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: value,
                  minHeight: 6,
                  backgroundColor: Colors.grey.shade300,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppColors.primaryBlue,
                  ),
                ),
              ),
            ),
          ),

          // ── Cards ───────────────────────────────────────────────────
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: total,
              onPageChanged: (index) {
                setState(() => _currentIndex = index);
              },
              itemBuilder: (context, index) {
                final card = widget.flashcards[index];
                return _FlashCard(
                  question: _ensurePunctuation(card.question),
                  answer: card.answer,
                );
              },
            ),
          ),

          // ── Dot indicators — animated, tappable, no arrows (fix #1 #3) ──
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 8, 0, 36),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(total, (i) {
                final isActive = i == _currentIndex;
                return GestureDetector(
                  onTap: () => _pageController.animateToPage(
                    i,
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeInOut,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: isActive ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: isActive
                          ? AppColors.primaryBlue
                          : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Flip card
// ─────────────────────────────────────────────

class _FlashCard extends StatefulWidget {
  final String question;
  final String answer;

  const _FlashCard({required this.question, required this.answer});

  @override
  State<_FlashCard> createState() => _FlashCardState();
}

class _FlashCardState extends State<_FlashCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  bool _showAnswer = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _animation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void didUpdateWidget(_FlashCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question != widget.question) {
      _controller.reset();
      if (mounted) setState(() => _showAnswer = false);
    }
  }

  void _flip() {
    if (_showAnswer) {
      _controller.reverse().then((_) {
        if (mounted) setState(() => _showAnswer = false);
      });
    } else {
      setState(() => _showAnswer = true);
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: GestureDetector(
        onTap: _flip,
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, _) {
            final showingAnswer = _animation.value > 0.5;
            final angle = _animation.value * 3.14159;

            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.001)
                ..rotateY(angle),
              child: showingAnswer
                  ? Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()..rotateY(3.14159),
                child: _CardFace(
                  label: 'Answer',
                  text: widget.answer,
                  isAnswer: true,
                ),
              )
                  : _CardFace(
                label: 'Question',
                text: widget.question,
                isAnswer: false,
              ),
            );
          },
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Card face  (fix #5)
//  Question side → white bg, blue text
//  Answer side   → blue bg, white text
// ─────────────────────────────────────────────

class _CardFace extends StatelessWidget {
  final String label;
  final String text;
  final bool isAnswer;

  const _CardFace({
    required this.label,
    required this.text,
    required this.isAnswer,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor    = isAnswer ? AppColors.primaryBlue : Colors.white;
    final textColor  = isAnswer ? Colors.white : AppColors.primaryBlue;
    final labelBg    = isAnswer
        ? Colors.white.withOpacity(0.18)
        : AppColors.primaryBlue.withOpacity(0.08);
    final labelColor = isAnswer ? Colors.white : AppColors.primaryBlue;
    final hintColor  = isAnswer
        ? Colors.white.withOpacity(0.55)
        : Colors.grey.shade400;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: isAnswer
                ? AppColors.primaryBlue.withOpacity(0.30)
                : Colors.black.withOpacity(0.07),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Label pill
            Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: labelBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: labelColor,
                  letterSpacing: 0.3,
                ),
              ),
            ),

            const Spacer(),

            // Main text — left-aligned
            Text(
              text,
              style: TextStyle(
                fontSize: text.length > 80 ? 18 : 22,
                fontWeight: FontWeight.w600,
                color: textColor,
                height: 1.45,
              ),
              textAlign: TextAlign.left,
            ),

            const Spacer(),

            // Tap hint
            Center(
              child: Text(
                isAnswer ? 'Tap to see question' : 'Tap card to reveal',
                style: TextStyle(fontSize: 13, color: hintColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}