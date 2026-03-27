import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_document_scanner/flutter_document_scanner.dart';

class ScannerCapturePage extends StatefulWidget {
  const ScannerCapturePage({super.key});

  @override
  State<ScannerCapturePage> createState() => _ScannerCapturePageState();
}

class _ScannerCapturePageState extends State<ScannerCapturePage> {
  final _controller = DocumentScannerController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan a page'),
      ),
      body: DocumentScanner(
        controller: _controller,
        resolutionCamera: ResolutionPreset.high,
        initialCameraLensDirection: CameraLensDirection.back,
        onSave: (Uint8List imageBytes) {
          if (!context.mounted) return;
          Navigator.of(context).pop(imageBytes);
        },
      ),
    );
  }
}

