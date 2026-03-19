// lib/screens/chat_screen.dart
//
// UI layer only. All prompt construction lives in logic/prompt_builder.dart
// and all parsing lives in logic/output_parser.dart.

import 'dart:async';
import 'package:flutter/material.dart';

import '../models/chat_message.dart';
import '../models/chat_session.dart';
import '../models/document_context.dart';
import '../models/flashcard_item.dart';
import '../models/quiz_item.dart';

import '../services/document_service.dart';
import '../services/llm_service.dart';

import '../widgets/app_drawer.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/document_card.dart';
import '../widgets/typing_indicator.dart';
import '../widgets/dynamic_island.dart';
import '../widgets/floating_actions.dart';
import '../widgets/action_chip.dart';

import '../theme/app_colors.dart';

import '../logic/prompt_builder.dart';
import '../logic/output_parser.dart';

import 'flashcards_screen.dart';
import 'quiz_screen.dart';
import 'generation_loader_screen.dart';

const _chatStopSequences = [
  "<|im_end|>",
  "<|endoftext|>",
  "[END]",
  "\n\n\n\n",
];

const _structuredStopSequences = [
  "<|im_end|>",
  "<|endoftext|>",
  "\nQ:",
];

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final LlmService llm = LlmService();
  final DocumentService documentService = DocumentService();

  final TextEditingController promptController = TextEditingController();
  final FocusNode promptFocusNode = FocusNode();
  final ScrollController scrollController = ScrollController();
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();

  final List<ChatSession> sessions = [];

  String? currentSessionId;
  String status = "Starting FlashMind...";
  bool modelLoaded = false;
  bool isLoadingModel = true;
  bool isGenerating = false;
  bool canSend = false;
  bool isPickingFile = false;
  bool _showReadyBadgeTemporarily = false;

  String? _currentStructuredAction;

  final ValueNotifier<String> _quizLoopStatus =
  ValueNotifier("Generating question 1...");
  final ValueNotifier<String> _flashcardLoopStatus =
  ValueNotifier("Generating card 1...");

  Timer? _statusResetTimer;
  StreamSubscription<String>? _generationSub;

  ChatSession get currentSession => sessions.firstWhere(
        (s) => s.id == currentSessionId,
    orElse: () => sessions.last,
  );

  DocumentContext get documentContext => currentSession.documentContext;

  bool get sendEnabled =>
      canSend && modelLoaded && !isGenerating && !isLoadingModel;

  @override
  void initState() {
    super.initState();
    promptController.addListener(_handlePromptChanged);
    _createNewChat(initial: true);
    _autoLoadModel();
  }

  @override
  void dispose() {
    _generationSub?.cancel();
    _statusResetTimer?.cancel();
    promptController.dispose();
    promptFocusNode.dispose();
    scrollController.dispose();
    llm.dispose();
    _quizLoopStatus.dispose();
    _flashcardLoopStatus.dispose();
    super.dispose();
  }

  void _handlePromptChanged() {
    final hasText = promptController.text.trim().isNotEmpty;
    if (hasText != canSend) {
      setState(() => canSend = hasText);
    }
  }

  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  void _createNewChat({bool initial = false}) {
    final session = ChatSession(
      id: _newId(),
      title: "New chat",
      updatedAt: DateTime.now(),
    );

    setState(() {
      sessions.add(session);
      currentSessionId = session.id;
      promptController.clear();
    });

    if (!initial && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _selectChat(String id) {
    if (isGenerating) {
      _showSnack("Stop generation before switching chats.");
      return;
    }

    setState(() {
      currentSessionId = id;
      promptController.clear();
    });

    Navigator.of(context).pop();
    _scrollToBottom(force: true);
  }

  void _deleteChat(String id) {
    if (sessions.length == 1) {
      setState(() => sessions.clear());
      _createNewChat();
      return;
    }

    final deletingCurrent = currentSessionId == id;

    setState(() {
      sessions.removeWhere((s) => s.id == id);
      if (deletingCurrent) {
        currentSessionId = _sortedSessions().first.id;
      }
    });
  }

  void _togglePin(String id) {
    final s = sessions.firstWhere((s) => s.id == id);
    setState(() {
      s.pinned = !s.pinned;
      s.updatedAt = DateTime.now();
    });
  }

  Future<void> _renameChat(String id) async {
    final session = sessions.firstWhere((s) => s.id == id);
    final controller = TextEditingController(text: session.title);

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Rename chat"),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration:
          const InputDecoration(hintText: "Enter a new chat name"),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text("Save"),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty) {
      setState(() {
        session.title = result;
        session.updatedAt = DateTime.now();
      });
    }
  }

  List<ChatSession> _sortedSessions() {
    final copy = [...sessions];
    copy.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return copy;
  }

  Future<void> _pickDocument() async {
    if (isPickingFile || isGenerating) return;

    setState(() {
      isPickingFile = true;
      status = "Opening file picker...";
    });

    try {
      final result = await documentService.pickDocument();
      if (result == null) {
        setState(() => status = modelLoaded ? "Ready" : status);
        return;
      }

      setState(() {
        documentContext.fileName = result.fileName;
        documentContext.filePath = result.filePath;
        documentContext.extractedText = result.extractedText;
        documentContext.fileState = result.fileState;
        currentSession.updatedAt = DateTime.now();
        status = "Document attached 📄";
      });

      currentSession.messages.add(
        ChatMessage(
          role: "assistant",
          text: result.extractedText != null
              ? "Attached ${result.fileName}.\n\nParsed text preview:\n${result.extractedText!.length > 700 ? '${result.extractedText!.substring(0, 700)}...' : result.extractedText!}"
              : "Attached ${result.fileName}.\n\nCurrent file state:\n${result.fileState}",
        ),
      );

      _scrollToBottom(force: true);
    } catch (e) {
      setState(() => status = "Upload failed ❌");

      currentSession.messages.add(
        ChatMessage(
          role: "assistant",
          text: "Could not attach document.\n$e",
        ),
      );

      _scrollToBottom(force: true);
    } finally {
      if (mounted) setState(() => isPickingFile = false);
    }
  }

  void _removeDocument() {
    setState(() {
      documentContext.clear();
      currentSession.updatedAt = DateTime.now();
      status = modelLoaded ? "Ready" : status;
    });
  }

  Future<void> _autoLoadModel() async {
    setState(() => status = "Loading model");

    try {
      final modelPath = await documentService.getModelPath();
      await llm.loadModel(modelPath);

      if (!mounted) return;

      setState(() {
        modelLoaded = true;
        isLoadingModel = false;
        status = "Ready";
      });

      await _showModelReadyThenReset();
      _scrollToBottom(force: true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoadingModel = false;
        status = "Load failed ❌";
        currentSession.messages.add(
          ChatMessage(
            role: "assistant",
            text: "Failed to load model.\n$e",
          ),
        );
      });

      _scrollToBottom(force: true);
    }
  }

  Future<void> _showModelReadyThenReset() async {
    setState(() => _showReadyBadgeTemporarily = true);
    await Future.delayed(const Duration(seconds: 1));
    if (mounted) setState(() => _showReadyBadgeTemporarily = false);
  }

  Future<void> runPrompt() async {
    if (!modelLoaded || isGenerating || promptController.text.trim().isEmpty) {
      return;
    }

    _currentStructuredAction = null;
    final userPrompt = promptController.text.trim();

    await _runPromptInternal(
      PromptBuilder.chat(userPrompt),
      visibleUserText: userPrompt,
      stopSequences: _chatStopSequences,
      maxTokens: 256,
    );
  }

  Future<void> _runQuickAction(String action) async {
    if (!modelLoaded || isGenerating) return;

    final typedTopic = promptController.text.trim();
    final hasTextDoc = documentContext.hasParsedText;
    final hasDoc = documentContext.hasDocument;

    String prompt;
    String visibleText;

    if (action == 'summarize') {
      _currentStructuredAction = null;
      visibleText = hasDoc ? "Summarize document" : "Summarize topic";

      if (hasTextDoc) {
        prompt = PromptBuilder.summaryFromMaterial(
          documentContext.extractedText!,
        );
      } else if (hasDoc) {
        _addAssistantMessage(
          "Cannot summarize — file has not been parsed into text yet.\n\n${documentContext.fileState}",
        );
        return;
      } else if (typedTopic.isNotEmpty) {
        prompt = PromptBuilder.summaryFromTopic(typedTopic);
      } else {
        _showSnack("Attach a document or type a topic first.");
        return;
      }
    } else if (action == 'flashcards') {
      if (!hasTextDoc && !hasDoc && typedTopic.isEmpty) {
        _showSnack("Attach a document or type a topic first.");
        return;
      }

      if (hasDoc && !hasTextDoc) {
        _addAssistantMessage(
          "Cannot create flashcards — file has not been parsed into text yet.\n\n${documentContext.fileState}",
        );
        return;
      }

      promptController.clear();

      await _generateFlashcardLoop(
        topic: hasTextDoc ? null : typedTopic,
        material: hasTextDoc ? documentContext.extractedText : null,
      );
      return;
    } else {
      if (!hasTextDoc && !hasDoc && typedTopic.isEmpty) {
        _showSnack("Attach a document or type a topic first.");
        return;
      }

      final int? count = await _pickQuizCount();
      if (count == null || !mounted) return;

      if (hasDoc && !hasTextDoc) {
        _addAssistantMessage(
          "Cannot create a quiz — file has not been parsed into text yet.\n\n${documentContext.fileState}",
        );
        return;
      }

      promptController.clear();

      await _generateQuizLoop(
        topic: hasTextDoc ? null : typedTopic,
        material: hasTextDoc ? documentContext.extractedText : null,
        count: count,
      );
      return;
    }

    promptController.clear();

    await _runPromptInternal(
      prompt,
      visibleUserText: visibleText,
      stopSequences: _structuredStopSequences,
      maxTokens: 1024,
    );
  }

  Future<void> _runPromptInternal(
      String finalPrompt, {
        required String visibleUserText,
        required List<String> stopSequences,
        required int maxTokens,
      }) async {
    setState(() {
      isGenerating = true;
      status = "Generating...";
      currentSession.messages
          .add(ChatMessage(role: "user", text: visibleUserText));
      currentSession.messages.add(ChatMessage(role: "assistant", text: ""));
      _maybeSetTitleFromUserText(visibleUserText);
    });

    promptController.clear();
    FocusScope.of(context).unfocus();
    _scrollToBottom(force: true);

    try {
      await _generationSub?.cancel();

      _generationSub = llm
          .streamGenerate(
        finalPrompt,
        stopSequences: stopSequences,
        maxTokens: maxTokens,
      )
          .listen(
            (token) {
          if (!mounted) return;

          final currentText = currentSession.messages.last.text + token;
          bool hitStop = false;
          String trimmed = currentText;

          for (final stop in stopSequences) {
            final idx = trimmed.indexOf(stop);
            if (idx != -1) {
              trimmed = trimmed.substring(0, idx);
              hitStop = true;
            }
          }

          final shouldStickToBottom = _isNearBottom();

          setState(() {
            currentSession.messages.last.text = hitStop ? trimmed : currentText;
            currentSession.updatedAt = DateTime.now();
          });

          if (hitStop) {
            llm.stop();
            return;
          }

          if (shouldStickToBottom) _scrollToBottom();
        },
        onDone: () async {
          if (!mounted) return;
          if (Navigator.canPop(context)) Navigator.pop(context);
          final raw = currentSession.messages.last.text;
          await _handleGenerationDone(raw);
        },
        onError: (e) {
          if (!mounted) return;
          if (Navigator.canPop(context)) Navigator.pop(context);

          setState(() {
            currentSession.messages.last.text = "Error: $e";
            isGenerating = false;
            status = "Error ❌";
          });

          _showTemporaryCancelledState();
        },
        cancelOnError: true,
      );
    } catch (e) {
      if (!mounted) return;
      if (Navigator.canPop(context)) Navigator.pop(context);

      setState(() {
        currentSession.messages.last.text = "Error: $e";
        isGenerating = false;
        status = "Error ❌";
      });
    }
  }

  Future<void> _handleGenerationDone(String raw) async {
    final action = _currentStructuredAction;
    _currentStructuredAction = null;

    if (action == 'flashcards') {
      final cards = OutputParser.parseFlashcards(raw);

      if (cards.isNotEmpty) {
        currentSession.savedFlashcardDecks.insert(
          0,
          SavedFlashcardDeck(
            title: _lastUserMessage(),
            createdAt: DateTime.now(),
            cards: cards,
          ),
        );
      }

      setState(() {
        currentSession.messages.last.text =
        cards.isNotEmpty ? "Generated ${cards.length} flashcards." : raw;
        isGenerating = false;
        status = "Done.";
        currentSession.updatedAt = DateTime.now();
      });

      if (cards.isNotEmpty && mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FlashcardsScreen(
              flashcards: cards,
              title: "Study Flashcards",
            ),
          ),
        );
      }
    } else if (action == 'quiz') {
      final quizItems = OutputParser.parseQuiz(raw);

      if (quizItems.isNotEmpty) {
        currentSession.savedQuizSets.insert(
          0,
          SavedQuizSet(
            title: _lastUserMessage(),
            createdAt: DateTime.now(),
            questions: quizItems,
          ),
        );
      }

      setState(() {
        currentSession.messages.last.text = quizItems.isNotEmpty
            ? "Generated ${quizItems.length} quiz questions."
            : raw;
        isGenerating = false;
        status = "Done.";
        currentSession.updatedAt = DateTime.now();
      });

      if (quizItems.isNotEmpty && mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => QuizScreen(
              quizItems: quizItems,
              title: "Study Quiz",
            ),
          ),
        );
      }
    } else {
      setState(() {
        currentSession.messages.last.text = OutputParser.cleanSummary(raw);
        isGenerating = false;
        status = "Done.";
        currentSession.updatedAt = DateTime.now();
      });
    }

    _scrollToBottom();
  }

  Future<void> stopGeneration() async {
    await llm.stop();
    if (!mounted) return;

    _showTemporaryCancelledState();

    setState(() {
      isGenerating = false;
      _currentStructuredAction = null;
    });

    if (Navigator.canPop(context)) Navigator.pop(context);
  }

  Future<void> _generateFlashcardLoop({
    required String? topic,
    required String? material,
  }) async {
    if (isGenerating) return;

    const int count = 4;
    final visibleText =
    material != null ? "Create flashcards from document" : "Create flashcards";

    setState(() {
      isGenerating = true;
      status = "Generating card 1 of $count...";
      currentSession.messages
          .add(ChatMessage(role: "user", text: visibleText));
      currentSession.messages.add(ChatMessage(role: "assistant", text: ""));
      _maybeSetTitleFromUserText(visibleText);
    });
    _scrollToBottom(force: true);

    _flashcardLoopStatus.value = "Generating card 1 of $count...";

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GenerationLoaderScreen(
          title: "Generating Flashcards",
          statusNotifier: _flashcardLoopStatus,
        ),
      ),
    );

    final List<FlashcardItem> collected = [];
    bool cancelled = false;
    int attempts = 0;

    while (collected.length < count && attempts < 12) {
      attempts++;

      if (!mounted || !isGenerating) {
        cancelled = true;
        break;
      }

      final cardNumber = collected.length + 1;
      final progressMsg = "Generating card $cardNumber of $count...";
      setState(() => status = progressMsg);
      _flashcardLoopStatus.value = progressMsg;

      final previous = collected
          .map((c) => (question: c.question, answer: c.answer))
          .toList();

      final String prompt = material != null
          ? PromptBuilder.singleFlashcardFromMaterial(material, previous)
          : PromptBuilder.singleFlashcardFromTopic(topic!, previous);

      try {
        final StringBuffer raw = StringBuffer();

        await llm
            .streamGenerate(
          prompt,
          stopSequences: _structuredStopSequences,
          maxTokens: 120,
        )
            .forEach((token) {
          raw.write(token);
        });

        final parsed = OutputParser.parseFlashcards(raw.toString());

        if (parsed.isNotEmpty) {
          final card = parsed.first;

          final isDuplicate = collected.any(
                (c) =>
            c.question.toLowerCase().trim() ==
                card.question.toLowerCase().trim(),
          );

          final topicWords = (topic ?? "")
              .toLowerCase()
              .split(RegExp(r'\s+'))
              .where((w) => w.length > 3)
              .toList();

          bool isClearlyOffTopic = false;
          if (topicWords.isNotEmpty) {
            final haystack =
            "${card.question} ${card.answer}".toLowerCase();
            final hasTopicWord = topicWords.any(haystack.contains);
            isClearlyOffTopic = !hasTopicWord;
          }

          if (!isDuplicate && !isClearlyOffTopic) {
            collected.add(card);
            debugPrint('[FlashMind] Card$cardNumber OK: ${card.question}');
          } else {
            debugPrint('[FlashMind] Card$cardNumber SKIPPED');
          }
        } else {
          debugPrint('[FlashMind] Card$cardNumber SKIPPED — parse failed');
        }
      } catch (e) {
        debugPrint('[FlashMind] Card$cardNumber ERROR: $e');
        if (!isGenerating) {
          cancelled = true;
          break;
        }
      }
    }

    if (!mounted) return;
    if (Navigator.canPop(context)) Navigator.pop(context);

    if (cancelled || collected.isEmpty) {
      setState(() {
        currentSession.messages.last.text = "Could not generate flashcards.";
        isGenerating = false;
        status = cancelled ? "Stopped ⏹" : "Done.";
        currentSession.updatedAt = DateTime.now();
      });
      return;
    }

    currentSession.savedFlashcardDecks.insert(
      0,
      SavedFlashcardDeck(
        title: _lastUserMessage(),
        createdAt: DateTime.now(),
        cards: collected,
      ),
    );

    setState(() {
      currentSession.messages.last.text =
      "Generated ${collected.length} of $count flashcards.";
      isGenerating = false;
      status = "Done.";
      _flashcardLoopStatus.value = "Done!";
      currentSession.updatedAt = DateTime.now();
    });

    _scrollToBottom();

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FlashcardsScreen(
          flashcards: collected,
          title: "Study Flashcards",
        ),
      ),
    );
  }

  Future<void> _generateQuizLoop({
    required String? topic,
    required String? material,
    required int count,
  }) async {
    if (isGenerating) return;

    final visibleText =
    material != null ? "Create quiz from document" : "Create quiz";

    setState(() {
      isGenerating = true;
      status = "Generating question 1 of $count...";
      currentSession.messages
          .add(ChatMessage(role: "user", text: visibleText));
      currentSession.messages.add(ChatMessage(role: "assistant", text: ""));
      _maybeSetTitleFromUserText(visibleText);
    });
    _scrollToBottom(force: true);

    _quizLoopStatus.value = "Generating question 1 of $count...";

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GenerationLoaderScreen(
          title: "Generating Quiz",
          statusNotifier: _quizLoopStatus,
        ),
      ),
    );

    final List<QuizItem> collected = [];
    bool cancelled = false;

    for (int i = 0; i < count; i++) {
      if (!mounted || !isGenerating) {
        cancelled = true;
        break;
      }

      final questionNumber = i + 1;
      final progressMsg = "Generating question $questionNumber of $count...";
      setState(() => status = progressMsg);
      _quizLoopStatus.value = progressMsg;

      final String prompt = _buildSingleQuizPrompt(
        topic: topic,
        material: material,
        questionNumber: questionNumber,
        previousItems: List.from(collected),
      );

      try {
        final StringBuffer raw = StringBuffer();

        await llm
            .streamGenerate(
          prompt,
          stopSequences: _structuredStopSequences,
          maxTokens: 220,
        )
            .forEach((token) {
          raw.write(token);
        });

        final parsed = OutputParser.parseQuiz(raw.toString());
        if (parsed.isNotEmpty) {
          collected.add(parsed.first);
          debugPrint(
            '[FlashMind] Q$questionNumber OK: ${parsed.first.question}',
          );
        } else {
          debugPrint(
            '[FlashMind] Q$questionNumber SKIPPED — parse failed',
          );
        }
      } catch (e) {
        debugPrint('[FlashMind] Q$questionNumber ERROR: $e');
        if (!isGenerating) {
          cancelled = true;
          break;
        }
      }
    }

    if (!mounted) return;
    if (Navigator.canPop(context)) Navigator.pop(context);

    if (cancelled || collected.isEmpty) {
      setState(() {
        currentSession.messages.last.text =
        "Could not generate quiz questions.";
        isGenerating = false;
        status = cancelled ? "Stopped ⏹" : "Done.";
        currentSession.updatedAt = DateTime.now();
      });
      return;
    }

    currentSession.savedQuizSets.insert(
      0,
      SavedQuizSet(
        title: _lastUserMessage(),
        createdAt: DateTime.now(),
        questions: collected,
      ),
    );

    setState(() {
      currentSession.messages.last.text =
      "Generated ${collected.length} of $count quiz questions.";
      isGenerating = false;
      status = "Done.";
      _quizLoopStatus.value = "Done!";
      currentSession.updatedAt = DateTime.now();
    });

    _scrollToBottom();

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuizScreen(
          quizItems: collected,
          title: "Study Quiz",
        ),
      ),
    );
  }

  String _buildSingleQuizPrompt({
    required String? topic,
    required String? material,
    required int questionNumber,
    required List<QuizItem> previousItems,
  }) {
    final subject = topic ?? 'the provided material';
    final materialBlock = material != null ? 'Material:\n$material\n\n' : '';

    final priorBlock = previousItems.map((q) {
      final opts = q.options;
      return 'Q: ${q.question}\n'
          'A: ${opts['A']}\n'
          'B: ${opts['B']}\n'
          'C: ${opts['C']}\n'
          'D: ${opts['D']}\n'
          'ANSWER: ${q.correctAnswer}';
    }).join('\n');

    final priorSection = priorBlock.isNotEmpty ? '$priorBlock\n' : '';

    return '<|im_start|>system\n'
        'You create multiple-choice quiz questions in this exact format:\n'
        'Q: What is the powerhouse of the cell?\n'
        'A: Nucleus\n'
        'B: Mitochondria\n'
        'C: Ribosome\n'
        'D: Vacuole\n'
        'ANSWER: B\n'
        'Output only Q:, A:, B:, C:, D:, and ANSWER: lines. Nothing else.<|im_end|>\n'
        '<|im_start|>user\n'
        '${materialBlock}Write quiz questions about: $subject<|im_end|>\n'
        '<|im_start|>assistant\n'
        '${priorSection}Q:';
  }

  void _openSavedFlashcardDeck(SavedFlashcardDeck deck) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FlashcardsScreen(
          flashcards: deck.cards,
          title: deck.title,
        ),
      ),
    );
  }

  void _openSavedQuizSet(SavedQuizSet quizSet) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuizScreen(
          quizItems: quizSet.questions,
          title: quizSet.title,
        ),
      ),
    );
  }

  String _lastUserMessage() {
    return currentSession.messages
        .lastWhere(
          (m) => m.role == "user",
      orElse: () => ChatMessage(role: "user", text: "Study"),
    )
        .text;
  }

  void _maybeSetTitleFromUserText(String text) {
    if (currentSession.title == "New chat") {
      final clean = text.trim().replaceAll('\n', ' ');
      currentSession.title =
      clean.length > 28 ? "${clean.substring(0, 28)}..." : clean;
    }
    currentSession.updatedAt = DateTime.now();
  }

  void _addAssistantMessage(String text) {
    setState(() {
      currentSession.messages.add(ChatMessage(role: "assistant", text: text));
      currentSession.updatedAt = DateTime.now();
    });
    _scrollToBottom(force: true);
  }

  bool _isNearBottom() {
    if (!scrollController.hasClients) return true;
    final pos = scrollController.position;
    return (pos.maxScrollExtent - pos.pixels) < 120;
  }

  void _scrollToBottom({bool force = false}) {
    if (!scrollController.hasClients) return;

    if (force || _isNearBottom()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scrollController.hasClients) {
          scrollController.animateTo(
            scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<int?> _pickQuizCount() async {
    return showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  "How many questions?",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  "Fewer questions = faster generation",
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [3, 5, 7, 10].map((n) {
                    return _QuizCountChip(
                      count: n,
                      onTap: () => Navigator.pop(ctx, n),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showTemporaryCancelledState() {
    _statusResetTimer?.cancel();
    setState(() => status = "Generation stopped ⏹");
    _statusResetTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => status = modelLoaded ? "Ready" : status);
    });
  }

  String get _islandText {
    if (isLoadingModel) return "Loading";
    if (_showReadyBadgeTemporarily) return "Ready ✓";
    if (isGenerating) return "Generating";
    return "FlashMind";
  }

  Color get _islandColor {
    if (isLoadingModel) return Colors.grey.shade700;
    if (_showReadyBadgeTemporarily) return const Color(0xFF2E7D32);
    if (isGenerating) return AppColors.primaryBlue;
    return Colors.black87;
  }

  bool get _islandDots => isLoadingModel || isGenerating;
  bool get _islandDarkText => false;

  @override
  Widget build(BuildContext context) {
    final showIdleText = currentSession.messages.isEmpty;

    return Scaffold(
      key: scaffoldKey,
      drawer: AppDrawer(
        sessions: _sortedSessions(),
        currentSessionId: currentSessionId,
        isGenerating: isGenerating,
        onNewChat: _createNewChat,
        onSelectChat: _selectChat,
        onDeleteChat: _deleteChat,
        onTogglePin: _togglePin,
        onRenameChat: _renameChat,
      ),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.menu),
                    onPressed: () => scaffoldKey.currentState?.openDrawer(),
                  ),
                ],
              ),
            ),
            Center(
              child: DynamicIsland(
                text: _islandText,
                color: _islandColor,
                modelInfo: "Qwen 2.5 3B Instruct Q4 GGUF",
                statusInfo: status,
                animateDots: _islandDots,
                darkText: _islandDarkText,
              ),
            ),
            const SizedBox(height: 20),
            if (documentContext.hasDocument)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DocumentCard(
                  fileName: documentContext.fileName!,
                  hasParsedText: documentContext.hasParsedText,
                  onRemove: _removeDocument,
                ),
              ),
            const SizedBox(height: 10),
            if (currentSession.savedFlashcardDecks.isNotEmpty ||
                currentSession.savedQuizSets.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  height: 46,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      ...currentSession.savedFlashcardDecks.map((deck) {
                        final label = deck.title.length > 20
                            ? "${deck.title.substring(0, 20)}..."
                            : deck.title;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChipWidget(
                            icon: Icons.style,
                            label: label,
                            onTap: () => _openSavedFlashcardDeck(deck),
                          ),
                        );
                      }),
                      ...currentSession.savedQuizSets.map((quizSet) {
                        final label = quizSet.title.length > 20
                            ? "${quizSet.title.substring(0, 20)}..."
                            : quizSet.title;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChipWidget(
                            icon: Icons.quiz,
                            label: label,
                            onTap: () => _openSavedQuizSet(quizSet),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Expanded(
              child: showIdleText
                  ? Center(child: _buildIdleTypewriter())
                  : ListView.builder(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: currentSession.messages.length,
                itemBuilder: (context, index) {
                  final message = currentSession.messages[index];
                  final isUser = message.role == "user";

                  return ChatBubble(
                    isUser: isUser,
                    child: isUser
                        ? SelectableText(
                      message.text,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.white,
                      ),
                    )
                        : message.text.isEmpty
                        ? const TypingIndicator()
                        : SelectableText(
                      message.text,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.black87,
                      ),
                    ),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: Colors.grey.shade200),
                ),
              ),
              child: Row(
                children: [
                  FloatingActions(
                    onUpload: _pickDocument,
                    onSummarize: () => _runQuickAction('summarize'),
                    onFlashcards: () => _runQuickAction('flashcards'),
                    onQuiz: () => _runQuickAction('quiz'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: promptController,
                      focusNode: promptFocusNode,
                      enabled: modelLoaded && !isLoadingModel,
                      minLines: 1,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        hintText: "Ask FlashMind...",
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: isGenerating
                        ? IconButton(
                      key: const ValueKey("stop"),
                      icon: const Icon(Icons.stop),
                      color: Colors.red,
                      onPressed: stopGeneration,
                    )
                        : IconButton(
                      key: const ValueKey("send"),
                      icon: const Icon(Icons.arrow_upward),
                      color: sendEnabled
                          ? AppColors.primaryBlue
                          : Colors.grey,
                      onPressed: sendEnabled ? runPrompt : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIdleTypewriter() => const _SmoothTypewriterText();
}

class _SmoothTypewriterText extends StatefulWidget {
  const _SmoothTypewriterText();

  @override
  State<_SmoothTypewriterText> createState() => _SmoothTypewriterTextState();
}

class _SmoothTypewriterTextState extends State<_SmoothTypewriterText> {
  String visibleText = "";
  Timer? timer;
  int index = 0;
  final String fullText = "Enjoy a more Private Chat";

  @override
  void initState() {
    super.initState();

    timer = Timer.periodic(const Duration(milliseconds: 85), (t) {
      if (!mounted) return;

      if (index < fullText.length) {
        setState(() {
          visibleText += fullText[index];
          index++;
        });
      } else {
        t.cancel();
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const blueWord = "Private";

    final baseStyle = Theme.of(context).textTheme.titleLarge?.copyWith(
      fontSize: 24,
      fontWeight: FontWeight.w600,
      color: Colors.black54,
    ) ??
        const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w600,
          color: Colors.black54,
        );

    if (!visibleText.contains(blueWord)) {
      return Text(
        visibleText,
        textAlign: TextAlign.center,
        style: baseStyle,
      );
    }

    final startIndex = visibleText.indexOf(blueWord);
    final endIndex = startIndex + blueWord.length;

    final before = visibleText.substring(0, startIndex);
    final bluePart = visibleText.substring(startIndex, endIndex);
    final after =
    visibleText.length > endIndex ? visibleText.substring(endIndex) : "";

    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(
        style: baseStyle,
        children: [
          TextSpan(text: before),
          TextSpan(
            text: bluePart,
            style: baseStyle.copyWith(
              color: AppColors.primaryBlue,
            ),
          ),
          TextSpan(text: after),
        ],
      ),
    );
  }
}

class _QuizCountChip extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const _QuizCountChip({
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          color: AppColors.primaryBlue.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.primaryBlue.withOpacity(0.25),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$count',
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryBlue,
              ),
            ),
            Text(
              count == 1 ? 'question' : 'questions',
              style: TextStyle(
                fontSize: 10,
                color: AppColors.primaryBlue.withOpacity(0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}