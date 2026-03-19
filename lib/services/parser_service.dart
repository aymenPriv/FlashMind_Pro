import 'dart:io';

class ParseResult {
  final String? extractedText;
  final String fileState;

  ParseResult({
    required this.extractedText,
    required this.fileState,
  });
}

class ParserService {
  Future<ParseResult> parseFile({
    required String filePath,
    required String fileName,
  }) async {
    final lower = filePath.toLowerCase();

    if (lower.endsWith('.txt') || lower.endsWith('.md')) {
      final text = await File(filePath).readAsString();

      return ParseResult(
        extractedText: text,
        fileState:
        "Parsed successfully as text.\nLength: ${text.length} characters.",
      );
    }

    if (lower.endsWith('.pdf')) {
      return ParseResult(
        extractedText: null,
        fileState:
        "Attached file: $fileName\nType: pdf\nStatus: PDF parsing not implemented yet.",
      );
    }

    if (lower.endsWith('.docx')) {
      return ParseResult(
        extractedText: null,
        fileState:
        "Attached file: $fileName\nType: docx\nStatus: DOCX parsing not implemented yet.",
      );
    }

    if (lower.endsWith('.pptx')) {
      return ParseResult(
        extractedText: null,
        fileState:
        "Attached file: $fileName\nType: pptx\nStatus: PPTX parsing not implemented yet.",
      );
    }

    return ParseResult(
      extractedText: null,
      fileState:
      "Attached file: $fileName\nType: unknown\nStatus: This file type is not supported yet.",
    );
  }
}