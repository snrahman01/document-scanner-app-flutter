import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';

class OcrResult {
  const OcrResult({
    required this.text,
    required this.script,
  });

  final String text;
  final TextRecognitionScript script;
}

class OcrService {
  const OcrService();

  static const _scripts = <TextRecognitionScript>[
    TextRecognitionScript.latin,
    TextRecognitionScript.chinese,
    TextRecognitionScript.devanagiri,
    TextRecognitionScript.japanese,
    TextRecognitionScript.korean,
  ];

  Future<OcrResult> extractBestText(Uint8List imageBytes) async {
    final tempDir = await getTemporaryDirectory();
    final tempFile = File(
      '${tempDir.path}/ocr_${DateTime.now().microsecondsSinceEpoch}.png',
    );
    await tempFile.writeAsBytes(imageBytes, flush: true);

    final inputImage = InputImage.fromFilePath(tempFile.path);
    OcrResult? best;

    for (final script in _scripts) {
      final recognizer = TextRecognizer(script: script);
      try {
        final recognized = await recognizer.processImage(inputImage);
        final text = recognized.text.trim();
        if (best == null || text.length > best.text.length) {
          best = OcrResult(text: text, script: script);
        }
      } finally {
        recognizer.close();
      }
    }

    if (await tempFile.exists()) {
      await tempFile.delete();
    }

    return best ??
        const OcrResult(
          text: '',
          script: TextRecognitionScript.latin,
        );
  }
}

