import 'dart:io';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:path_provider/path_provider.dart';

import '../model/scanned_page.dart';

class PdfExporter {
  const PdfExporter();

  Future<File> exportImageOnlyA4({
    required List<ScannedPage> pages,
    required String fileName,
  }) async {
    final doc = pw.Document();

    for (final page in pages) {
      final imageProvider = pw.MemoryImage(page.imageBytes);
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (context) {
            return pw.Center(
              child: pw.Image(
                imageProvider,
                fit: pw.BoxFit.contain,
              ),
            );
          },
        ),
      );
    }

    final bytes = await doc.save();
    final dir = await getApplicationDocumentsDirectory();
    final outPath = '${dir.path}/$fileName';
    final file = File(outPath);
    return file.writeAsBytes(bytes);
  }
}

