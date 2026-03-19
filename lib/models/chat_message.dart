enum MessageKind {
  text,
  flashcards,
  quiz,
}

class ChatMessage {
  final String role; // "user" or "assistant"
  String text;
  MessageKind kind;

  ChatMessage({
    required this.role,
    required this.text,
    this.kind = MessageKind.text,
  });
}