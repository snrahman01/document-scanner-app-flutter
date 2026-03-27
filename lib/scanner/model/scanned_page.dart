import 'dart:typed_data';

class ScannedPage {
  const ScannedPage({
    required this.imageBytes,
    required this.pageIndex,
    required this.extractedText,
    required this.ocrScript,
  });

  /// Final rectified + enhanced image bytes (PNG preferred).
  final Uint8List imageBytes;

  /// 0-based page order inside the current scan session.
  final int pageIndex;

  /// On-device OCR text extracted from the final page image.
  final String extractedText;

  /// Script used by the best OCR run (latin/chinese/...).
  final String ocrScript;
}

