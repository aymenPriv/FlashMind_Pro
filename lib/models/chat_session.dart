import 'chat_message.dart';
import 'document_context.dart';
import 'flashcard_item.dart';
import 'quiz_item.dart';

class SavedFlashcardDeck {
  final String title;
  final DateTime createdAt;
  final List<FlashcardItem> cards;

  SavedFlashcardDeck({
    required this.title,
    required this.createdAt,
    required this.cards,
  });
}

class SavedQuizSet {
  final String title;
  final DateTime createdAt;
  final List<QuizItem> questions;

  SavedQuizSet({
    required this.title,
    required this.createdAt,
    required this.questions,
  });
}

class ChatSession {
  final String id;
  String title;
  bool pinned;
  DateTime updatedAt;
  List<ChatMessage> messages;
  DocumentContext documentContext;

  List<SavedFlashcardDeck> savedFlashcardDecks;
  List<SavedQuizSet> savedQuizSets;

  ChatSession({
    required this.id,
    required this.title,
    this.pinned = false,
    required this.updatedAt,
    List<ChatMessage>? messages,
    DocumentContext? documentContext,
    List<SavedFlashcardDeck>? savedFlashcardDecks,
    List<SavedQuizSet>? savedQuizSets,
  })  : messages = messages ?? [],
        documentContext = documentContext ?? DocumentContext(),
        savedFlashcardDecks = savedFlashcardDecks ?? [],
        savedQuizSets = savedQuizSets ?? [];
}