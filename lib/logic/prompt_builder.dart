// lib/logic/prompt_builder.dart

class PromptBuilder {
  PromptBuilder._();


  static String chat(String userMessage) {
    return """<|im_start|>system
You are FlashMind, a concise offline study assistant.
Answer in 2 to 4 sentences.<|im_end|>
<|im_start|>user
$userMessage<|im_end|>
<|im_start|>assistant
""";
  }


  static String summaryFromMaterial(String material) {
    return """<|im_start|>system
Summarise the material in one short paragraph (max 80 words).<|im_end|>
<|im_start|>user
$material<|im_end|>
<|im_start|>assistant
""";
  }

  static String summaryFromTopic(String topic) {
    return """<|im_start|>system
Summarise the topic in one short paragraph (max 80 words).<|im_end|>
<|im_start|>user
$topic<|im_end|>
<|im_start|>assistant
""";
  }

  static String flashcardsFromMaterial(String material) {
    return "<|im_start|>system\n"
        "Create study flashcards.\n"
        "Format:\n"
        "Q: Question\n"
        "A: Answer\n"
        "<|im_end|>\n"
        "<|im_start|>user\n"
        "Create flashcards about this material:\n"
        "$material\n"
        "<|im_end|>\n"
        "<|im_start|>assistant\n"
        "Q:";
  }

  static String flashcardsFromTopic(String topic) {
    return "<|im_start|>system\n"
        "Create study flashcards.\n"
        "Format:\n"
        "Q: Question\n"
        "A: Answer\n"
        "<|im_end|>\n"
        "<|im_start|>user\n"
        "Create flashcards about: $topic\n"
        "<|im_end|>\n"
        "<|im_start|>assistant\n"
        "Q:";
  }

  static String singleFlashcardFromTopic(
      String topic,
      List<({String question, String answer})> previous,
      ) {
    final priorBlock = previous
        .map((c) => 'Q: ${c.question}\nA: ${c.answer}')
        .join('\n');
    final priorSection = priorBlock.isNotEmpty ? '$priorBlock\n' : '';

    return '<|im_start|>system\n'
        'Create study flashcards about the topic.\n'
        'Format:\n'
        'Q: Question\n'
        'A: Answer\n'
        '<|im_end|>\n'
        '<|im_start|>user\n'
        'Topic: $topic\n'
        '<|im_end|>\n'
        '<|im_start|>assistant\n'
        '${priorSection}Q:';
  }


  static String singleFlashcardFromMaterial(
      String material,
      List<({String question, String answer})> previous,
      ) {
    final priorBlock = previous
        .map((c) => 'Q: ${c.question}\nA: ${c.answer}')
        .join('\n');
    final priorSection = priorBlock.isNotEmpty ? '$priorBlock\n' : '';

    return '<|im_start|>system\n'
        'Create study flashcards from the material.\n'
        'Format:\n'
        'Q: Question\n'
        'A: Answer\n'
        '<|im_end|>\n'
        '<|im_start|>user\n'
        '$material\n'
        '<|im_end|>\n'
        '<|im_start|>assistant\n'
        '${priorSection}Q:';
  }

  static String quizFromMaterial(String material, {int count = 5}) {
    return "<|im_start|>system\n"
        "Create multiple choice quiz questions.\n"
        "Format:\n"
        "Q: Question\n"
        "A: Option\n"
        "B: Option\n"
        "C: Option\n"
        "D: Option\n"
        "ANSWER: Letter\n"
        "<|im_end|>\n"
        "<|im_start|>user\n"
        "Create $count quiz questions from this material:\n"
        "$material\n"
        "<|im_end|>\n"
        "<|im_start|>assistant\n"
        "Q:";
  }

  static String quizFromTopic(String topic, {int count = 5}) {
    return "<|im_start|>system\n"
        "Create multiple choice quiz questions.\n"
        "Format:\n"
        "Q: Question\n"
        "A: Option\n"
        "B: Option\n"
        "C: Option\n"
        "D: Option\n"
        "ANSWER: Letter\n"
        "<|im_end|>\n"
        "<|im_start|>user\n"
        "Create $count quiz questions about: $topic\n"
        "<|im_end|>\n"
        "<|im_start|>assistant\n"
        "Q:";
  }
}