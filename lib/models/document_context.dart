class DocumentContext {
  String? fileName;
  String? filePath;
  String? extractedText;
  String fileState;

  DocumentContext({
    this.fileName,
    this.filePath,
    this.extractedText,
    this.fileState = "No file uploaded",
  });

  bool get hasDocument => fileName != null;

  bool get hasParsedText =>
      extractedText != null && extractedText!.trim().isNotEmpty;

  void clear() {
    fileName = null;
    filePath = null;
    extractedText = null;
    fileState = "No file uploaded";
  }
}