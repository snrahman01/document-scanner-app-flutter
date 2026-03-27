import 'package:equatable/equatable.dart';

import '../model/scanned_page.dart';

enum ScanSessionStatus {
  idle,
  addingPage,
  exportingPdf,
  success,
  failure,
}

class ScanSessionState extends Equatable {
  const ScanSessionState({
    required this.status,
    required this.pages,
    required this.ocrEnabled,
    this.errorMessage,
  });

  factory ScanSessionState.initial() => const ScanSessionState(
        status: ScanSessionStatus.idle,
        pages: [],
        ocrEnabled: true,
      );

  final ScanSessionStatus status;
  final List<ScannedPage> pages;
  final bool ocrEnabled;
  final String? errorMessage;

  ScanSessionState copyWith({
    ScanSessionStatus? status,
    List<ScannedPage>? pages,
    bool? ocrEnabled,
    String? errorMessage,
  }) {
    return ScanSessionState(
      status: status ?? this.status,
      pages: pages ?? this.pages,
      ocrEnabled: ocrEnabled ?? this.ocrEnabled,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, pages, ocrEnabled, errorMessage];
}

