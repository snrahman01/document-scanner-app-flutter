import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

class ReceiptBinarizer {
  const ReceiptBinarizer._();

  /// Produces a clean black/white scanner image (PNG bytes).
  ///
  /// Pipeline:
  /// - downscale for speed (keeps readability)
  /// - compute a small edge metric to decide between "receipt" and "book"
  /// - grayscale + adaptive threshold (local mean - C)
  /// - optional speckle cleanup using a small morphology open
  static Future<Uint8List> binarize(Uint8List inputBytes) {
    return compute(_binarizeEntry, inputBytes);
  }
}

class _BinarizePreset {
  const _BinarizePreset({
    required this.blockSize,
    required this.c,
  });

  final int blockSize; // must be odd
  final int c; // constant subtracted from local mean
}

Uint8List _binarizeEntry(Uint8List inputBytes) {
  final decoded = img.decodeImage(inputBytes);
  if (decoded == null) {
    throw StateError('Could not decode image.');
  }

  // Keep text crisp but avoid extremely heavy processing.
  const maxShortSide = 2000;
  final shortSide = min(decoded.width, decoded.height);
  final scale = shortSide > maxShortSide ? (maxShortSide / shortSide) : 1.0;
  final resized = scale == 1.0
      ? decoded
      : img.copyResize(decoded, width: (decoded.width * scale).round(), height: (decoded.height * scale).round());

  final gray = _toGrayscale(resized);

  // Decide preset: receipts tend to have denser edges (smaller text).
  final edgeMetric = _edgeMetric(gray, resized.width, resized.height);
  final preset = _choosePreset(edgeMetric);

  final bw = _adaptiveThreshold(gray, resized.width, resized.height, preset);

  // Morphology open removes small speckles (helps receipts).
  final cleaned = _morphologyOpen(bw, resized.width, resized.height);

  final out = img.Image(width: resized.width, height: resized.height);
  final w = resized.width;
  final h = resized.height;
  for (var y = 0; y < h; y++) {
    final row = y * w;
    for (var x = 0; x < w; x++) {
      final v = cleaned[row + x];
      out.setPixelRgba(x, y, v, v, v, 255);
    }
  }

  return Uint8List.fromList(img.encodePng(out));
}

Uint8List _toGrayscale(img.Image input) {
  final w = input.width;
  final h = input.height;
  final out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    final row = y * w;
    for (var x = 0; x < w; x++) {
      final p = input.getPixel(x, y);
      final r = p.r;
      final g = p.g;
      final b = p.b;
      out[row + x] = (0.299 * r + 0.587 * g + 0.114 * b).round().clamp(0, 255);
    }
  }
  return out;
}

double _edgeMetric(Uint8List gray, int w, int h) {
  // Evaluate on a small 64x64 grid for speed.
  final sampleW = 64;
  final sampleH = 64;
  final sx = w / sampleW;
  final sy = h / sampleH;

  double sum = 0;
  int count = 0;

  // Simple Sobel magnitude approximation on the sampled grid.
  for (var y = 1; y < sampleH - 1; y++) {
    final yy = (y * sy).floor();
    for (var x = 1; x < sampleW - 1; x++) {
      final xx = (x * sx).floor();

      final i00 = gray[(yy - 1) * w + (xx - 1)];
      final i01 = gray[(yy - 1) * w + (xx)];
      final i02 = gray[(yy - 1) * w + (xx + 1)];
      final i10 = gray[(yy) * w + (xx - 1)];
      final i12 = gray[(yy) * w + (xx + 1)];
      final i20 = gray[(yy + 1) * w + (xx - 1)];
      final i21 = gray[(yy + 1) * w + (xx)];
      final i22 = gray[(yy + 1) * w + (xx + 1)];

      final gx = -i00 + i02 + (-2 * i10) + (2 * i12) + -i20 + i22;
      final gy = -i00 + i20 + (-2 * i01) + (2 * i21) + -i02 + i22;

      final mag = sqrt(gx * gx + gy * gy);
      sum += mag;
      count++;
    }
  }
  return count == 0 ? 0 : sum / count;
}

_BinarizePreset _choosePreset(double edgeMetric) {
  // Heuristic threshold: tune later after real scans.
  if (edgeMetric > 40) {
    // Receipts: smaller text, dense edges -> smaller neighborhood.
    return const _BinarizePreset(blockSize: 15, c: 7);
  }
  // Books: larger text, larger neighborhood works well.
  return const _BinarizePreset(blockSize: 21, c: 9);
}

Uint8List _adaptiveThreshold(
  Uint8List gray,
  int w,
  int h,
  _BinarizePreset preset,
) {
  final radius = preset.blockSize ~/ 2;

  // Integral image of gray values.
  final ii = Int32List((w + 1) * (h + 1));
  for (var y = 1; y <= h; y++) {
    var rowSum = 0;
    for (var x = 1; x <= w; x++) {
      rowSum += gray[(y - 1) * w + (x - 1)];
      ii[y * (w + 1) + x] = ii[(y - 1) * (w + 1) + x] + rowSum;
    }
  }

  Uint8List out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    final y1 = max(0, y - radius);
    final y2 = min(h - 1, y + radius);
    final y1i = y1;
    final y2i = y2;

    for (var x = 0; x < w; x++) {
      final x1 = max(0, x - radius);
      final x2 = min(w - 1, x + radius);

      final x1i = x1;
      final x2i = x2;

      // Sum over rectangle [x1..x2] x [y1..y2] using integral image.
      final sum = ii[(y2i + 1) * (w + 1) + (x2i + 1)]
          - ii[(y1i) * (w + 1) + (x2i + 1)]
          - ii[(y2i + 1) * (w + 1) + (x1i)]
          + ii[(y1i) * (w + 1) + (x1i)];

      final area = (x2 - x1 + 1) * (y2 - y1 + 1);
      final mean = sum / area;
      final threshold = mean - preset.c;
      final g = gray[y * w + x];
      out[y * w + x] = g > threshold ? 255 : 0;
    }
  }

  return out;
}

Uint8List _morphologyOpen(Uint8List bw, int w, int h) {
  // Open = erode then dilate with 3x3.
  final eroded = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var allOnes = true;
      for (var ky = -1; ky <= 1; ky++) {
        final yy = y + ky;
        if (yy < 0 || yy >= h) continue;
        for (var kx = -1; kx <= 1; kx++) {
          final xx = x + kx;
          if (xx < 0 || xx >= w) continue;
          if (bw[yy * w + xx] == 0) {
            allOnes = false;
            break;
          }
        }
        if (!allOnes) break;
      }
      eroded[y * w + x] = allOnes ? 255 : 0;
    }
  }

  final dilated = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var anyOne = false;
      for (var ky = -1; ky <= 1; ky++) {
        final yy = y + ky;
        if (yy < 0 || yy >= h) continue;
        for (var kx = -1; kx <= 1; kx++) {
          final xx = x + kx;
          if (xx < 0 || xx >= w) continue;
          if (eroded[yy * w + xx] != 0) {
            anyOne = true;
            break;
          }
        }
        if (anyOne) break;
      }
      dilated[y * w + x] = anyOne ? 255 : 0;
    }
  }

  return dilated;
}

