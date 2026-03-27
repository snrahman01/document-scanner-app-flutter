import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../cubit/scan_session_cubit.dart';
import '../cubit/scan_session_state.dart';
import '../model/scanned_page.dart';
import 'ocr_details_page.dart';
import 'scanner_capture_page.dart';

class ScanHomePage extends StatelessWidget {
  const ScanHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Document Scanner'),
      ),
      body: BlocConsumer<ScanSessionCubit, ScanSessionState>(
        listener: (context, state) {
          final msg = state.errorMessage;
          if (msg != null && msg.isNotEmpty && state.status == ScanSessionStatus.failure) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(msg)),
            );
          }
        },
        builder: (context, state) {
          final isBusy = state.status == ScanSessionStatus.addingPage || state.status == ScanSessionStatus.exportingPdf;
          final pageCount = state.pages.length;
          final pageSuffix = pageCount == 1 ? '' : 's';
          return Stack(
            children: [
              Column(
                children: [
                  Expanded(
                    child: state.pages.isEmpty
                        ? const Center(child: Text('No pages yet. Add a page to start scanning.'))
                        : ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: state.pages.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final page = state.pages[index];
                              return _PageTile(
                                page: page,
                                onRemove: () => context.read<ScanSessionCubit>().removePage(page.pageIndex),
                                onOpenDetails: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => OcrDetailsPage(page: page),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Offline OCR'),
                      subtitle: const Text('Disable for faster scanning on low-end devices'),
                      value: state.ocrEnabled,
                      onChanged: isBusy ? null : (v) => context.read<ScanSessionCubit>().setOcrEnabled(v),
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '$pageCount page$pageSuffix ready for export',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.tonal(
                                  onPressed: isBusy
                                      ? null
                                      : () async {
                                          final Uint8List? rectifiedBytes = await Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) => const ScannerCapturePage(),
                                            ),
                                          ) as Uint8List?;
                                          if (!context.mounted) return;
                                          if (rectifiedBytes == null) return;

                                          await context.read<ScanSessionCubit>().addPage(rectifiedBytes);
                                        },
                                  child: const Text('Add Page'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: FilledButton(
                                  onPressed: isBusy || pageCount == 0
                                      ? null
                                      : () async {
                                          final file = await context.read<ScanSessionCubit>().exportPdf();
                                          if (!context.mounted) return;
                                          if (file == null) return;

                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Saved $pageCount page$pageSuffix to: ${file.path}',
                                              ),
                                            ),
                                          );

                                          await SharePlus.instance.share(
                                            ShareParams(
                                              files: [XFile(file.path)],
                                              text: 'Scanned PDF',
                                            ),
                                          );
                                        },
                                  child: Text('Export PDF ($pageCount)'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: isBusy || pageCount == 0
                                      ? null
                                      : () async {
                                          final file = await context.read<ScanSessionCubit>().exportOcrTextFile();
                                          if (!context.mounted) return;
                                          if (file == null) return;

                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text('Saved OCR text to: ${file.path}'),
                                            ),
                                          );

                                          await SharePlus.instance.share(
                                            ShareParams(
                                              files: [XFile(file.path)],
                                              text: 'OCR text export',
                                            ),
                                          );
                                        },
                                  child: const Text('Export TXT'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (isBusy)
                const ModalBarrier(
                  dismissible: false,
                  color: Color.fromARGB(80, 0, 0, 0),
                ),
              if (isBusy)
                const Center(child: CircularProgressIndicator()),
            ],
          );
        },
      ),
    );
  }
}

class _PageTile extends StatelessWidget {
  const _PageTile({
    required this.page,
    required this.onRemove,
    required this.onOpenDetails,
  });

  final ScannedPage page;
  final VoidCallback onRemove;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 1 / 1.3,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(page.imageBytes, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Page ${page.pageIndex + 1}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'OCR details',
                onPressed: onOpenDetails,
                icon: const Icon(Icons.article_outlined),
              ),
              IconButton(
                tooltip: 'Remove page',
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          if (page.extractedText.isNotEmpty) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'OCR (${page.ocrScript}):',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                page.extractedText.length > 220 ? '${page.extractedText.substring(0, 220)}...' : page.extractedText,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ] else ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'OCR: No text detected',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

