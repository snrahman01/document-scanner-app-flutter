import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';

import '../export/pdf_exporter.dart';
import '../image/receipt_binarizer.dart';
import '../model/scanned_page.dart';
import '../ocr/ocr_service.dart';
import 'scan_session_state.dart';

class ScanSessionCubit extends Cubit<ScanSessionState> {
  ScanSessionCubit() : super(ScanSessionState.initial());

  final _pdfExporter = const PdfExporter();
  final _ocrService = const OcrService();

  Future<void> addPage(Uint8List rawRectifiedImageBytes) async {
    if (state.status == ScanSessionStatus.addingPage) return;

    emit(
      state.copyWith(
        status: ScanSessionStatus.addingPage,
        errorMessage: null,
      ),
    );

    try {
      final enhancedBytes = await ReceiptBinarizer.binarize(rawRectifiedImageBytes);
      String extractedText = '';
      String script = 'disabled';
      if (state.ocrEnabled) {
        final ocrResult = await _ocrService.extractBestText(enhancedBytes);
        extractedText = ocrResult.text;
        script = ocrResult.script.name;
      }
      final nextIndex = state.pages.length;
      final nextPage = ScannedPage(
        imageBytes: enhancedBytes,
        pageIndex: nextIndex,
        extractedText: extractedText,
        ocrScript: script,
      );

      emit(
        state.copyWith(
          status: ScanSessionStatus.success,
          pages: [...state.pages, nextPage],
        ),
      );

      // Move back to idle so UI can enable buttons again.
      emit(state.copyWith(status: ScanSessionStatus.idle));
    } catch (e) {
      emit(
        state.copyWith(
          status: ScanSessionStatus.failure,
          errorMessage: e.toString(),
        ),
      );
    }
  }

  void setOcrEnabled(bool enabled) {
    emit(
      state.copyWith(
        status: ScanSessionStatus.idle,
        ocrEnabled: enabled,
      ),
    );
  }

  void removePage(int pageIndex) {
    final pages = state.pages.where((p) => p.pageIndex != pageIndex).toList(growable: false);
    emit(
      state.copyWith(
        status: ScanSessionStatus.idle,
        pages: [
          for (var i = 0; i < pages.length; i++)
            ScannedPage(
              imageBytes: pages[i].imageBytes,
              pageIndex: i,
              extractedText: pages[i].extractedText,
              ocrScript: pages[i].ocrScript,
            ),
        ],
      ),
    );
  }

  Future<File?> exportPdf() async {
    if (state.pages.isEmpty) return null;
    if (state.status == ScanSessionStatus.exportingPdf) return null;

    emit(state.copyWith(status: ScanSessionStatus.exportingPdf, errorMessage: null));

    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'scanned_$timestamp.pdf';
      final dir = await getApplicationDocumentsDirectory();
      final file = await _pdfExporter.exportImageOnlyA4(
        pages: state.pages,
        fileName: fileName,
      );
      // Ensure it is created inside app dir (for consistent sharing).
      if (!file.path.startsWith(dir.path)) {
        throw StateError('PDF export path mismatch.');
      }

      emit(state.copyWith(status: ScanSessionStatus.success));
      emit(state.copyWith(status: ScanSessionStatus.idle));

      return file;
    } catch (e) {
      emit(state.copyWith(status: ScanSessionStatus.failure, errorMessage: e.toString()));
      return null;
    }
  }

  Future<File?> exportOcrTextFile() async {
    if (state.pages.isEmpty) return null;

    final buffer = StringBuffer();
    for (final page in state.pages) {
      buffer.writeln('--- Page ${page.pageIndex + 1} ---');
      if (page.extractedText.trim().isEmpty) {
        buffer.writeln('[No OCR text]');
      } else {
        buffer.writeln(page.extractedText.trim());
      }
      buffer.writeln();
    }

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/ocr_${DateTime.now().millisecondsSinceEpoch}.txt');
    return file.writeAsString(buffer.toString());
  }
}

