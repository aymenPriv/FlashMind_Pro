import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../models/document_context.dart';
import 'parser_service.dart';

class PickedDocumentResult {
  final String fileName;
  final String filePath;
  final String? extractedText;
  final String fileState;

  PickedDocumentResult({
    required this.fileName,
    required this.filePath,
    required this.extractedText,
    required this.fileState,
  });
}

class DocumentService {
  final ParserService _parserService = ParserService();

  Future<String> getModelPath() async {
    final dir = await getExternalStorageDirectory();
    if (dir == null) {
      throw Exception("External storage directory is null");
    }
    return "${dir.path}/qwen3B.gguf";
  }

  Future<PickedDocumentResult?> pickDocument() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      withData: false,
      type: FileType.any,
    );

    if (result == null || result.files.isEmpty) {
      return null;
    }

    final file = result.files.single;
    final path = file.path;

    if (path == null) {
      throw Exception("Could not access selected file path.");
    }

    final parseResult = await _parserService.parseFile(
      filePath: path,
      fileName: file.name,
    );

    return PickedDocumentResult(
      fileName: file.name,
      filePath: path,
      extractedText: parseResult.extractedText,
      fileState: parseResult.fileState,
    );
  }

  Future<String> saveDocumentStateAsText(DocumentContext context) async {
    if (context.fileName == null) {
      throw Exception("No document available to save.");
    }

    final dir = await getExternalStorageDirectory();
    if (dir == null) {
      throw Exception("External storage directory is null");
    }

    final safeName =
    context.fileName!.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');

    final outFile = File("${dir.path}/${safeName}_state.txt");

    final content = context.hasParsedText
        ? "File Name: ${context.fileName}\n\nParsed Contents:\n\n${context.extractedText}"
        : "File Name: ${context.fileName}\n\nCurrent State:\n${context.fileState}";

    await outFile.writeAsString(content);

    return outFile.path;
  }
}