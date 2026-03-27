import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model/scanned_page.dart';

class OcrDetailsPage extends StatelessWidget {
  const OcrDetailsPage({
    super.key,
    required this.page,
  });

  final ScannedPage page;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('OCR Page ${page.pageIndex + 1}'),
        actions: [
          IconButton(
            tooltip: 'Copy OCR text',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: page.extractedText));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('OCR text copied')),
              );
            },
            icon: const Icon(Icons.copy),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Script: ${page.ocrScript}', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    page.extractedText.isEmpty ? 'No OCR text detected.' : page.extractedText,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

