import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// Minimal zero-dependency PDF 1.4 generator that embeds a high-DPI JPEG image
/// into a single centered Landscape A4 page (`841.89 × 595.28 pt`).
///
/// Using a rasterized image from Flutter's HarfBuzz/CanvasKit renderer guarantees
/// exact Myanmar Unicode shaping with zero missing glyphs or tofu boxes in any PDF viewer.
class SimplePdfBuilder {
  static const double a4LandscapeWidthPt = 841.89;
  static const double a4LandscapeHeightPt = 595.28;

  static Uint8List buildSinglePageLandscapeA4FromJpeg({
    required Uint8List jpegBytes,
    required int imageWidthPx,
    required int imageHeightPx,
    double marginPt = 18.0,
  }) {
    if (jpegBytes.isEmpty) {
      throw ArgumentError('jpegBytes must not be empty');
    }
    if (imageWidthPx <= 0 || imageHeightPx <= 0) {
      throw ArgumentError('image dimensions must be positive');
    }

    final usableW = a4LandscapeWidthPt - marginPt * 2;
    final usableH = a4LandscapeHeightPt - marginPt * 2;
    final scale = math.min(usableW / imageWidthPx, usableH / imageHeightPx);
    final drawW = imageWidthPx * scale;
    final drawH = imageHeightPx * scale;
    final offsetX = (a4LandscapeWidthPt - drawW) / 2.0;
    final offsetY = (a4LandscapeHeightPt - drawH) / 2.0;

    final contentStream = ascii.encode(
      'q\n'
      '${drawW.toStringAsFixed(2)} 0 0 ${drawH.toStringAsFixed(2)} '
      '${offsetX.toStringAsFixed(2)} ${offsetY.toStringAsFixed(2)} cm\n'
      '/Im0 Do\n'
      'Q\n',
    );

    final out = BytesBuilder(copy: false);
    void writeAscii(String text) => out.add(ascii.encode(text));

    // PDF 1.4 header with binary marker comment.
    out.add(const <int>[0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x34, 0x0A, 0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);

    final offsets = <int>[0]; // index 0 is the free object

    // Object 1: Catalog
    offsets.add(out.length);
    writeAscii('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');

    // Object 2: Pages
    offsets.add(out.length);
    writeAscii('2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n');

    // Object 3: Page (Landscape A4)
    offsets.add(out.length);
    writeAscii(
      '3 0 obj\n'
      '<< /Type /Page /Parent 2 0 R '
      '/MediaBox [0 0 ${a4LandscapeWidthPt.toStringAsFixed(2)} ${a4LandscapeHeightPt.toStringAsFixed(2)}] '
      '/Resources << /XObject << /Im0 4 0 R >> >> '
      '/Contents 5 0 R >>\n'
      'endobj\n',
    );

    // Object 4: Image XObject (DCTDecode JPEG)
    offsets.add(out.length);
    writeAscii(
      '4 0 obj\n'
      '<< /Type /XObject /Subtype /Image '
      '/Width $imageWidthPx /Height $imageHeightPx '
      '/ColorSpace /DeviceRGB /BitsPerComponent 8 '
      '/Filter /DCTDecode /Length ${jpegBytes.length} >>\n'
      'stream\n',
    );
    out.add(jpegBytes);
    writeAscii('\nendstream\nendobj\n');

    // Object 5: Content stream
    offsets.add(out.length);
    writeAscii('5 0 obj\n<< /Length ${contentStream.length} >>\nstream\n');
    out.add(contentStream);
    writeAscii('endstream\nendobj\n');

    // Cross-reference table
    final xrefOffset = out.length;
    writeAscii('xref\n0 ${offsets.length}\n');
    writeAscii('0000000000 65535 f \r\n');
    for (int i = 1; i < offsets.length; i++) {
      writeAscii('${offsets[i].toString().padLeft(10, '0')} 00000 n \r\n');
    }

    writeAscii(
      'trailer\n'
      '<< /Size ${offsets.length} /Root 1 0 R >>\n'
      'startxref\n'
      '$xrefOffset\n'
      '%%EOF\n',
    );

    return out.toBytes();
  }
}
