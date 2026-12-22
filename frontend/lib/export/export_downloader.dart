import 'dart:typed_data';

import 'export_downloader_stub.dart'
    if (dart.library.js_interop) 'export_downloader_web.dart' as impl;

/// Triggers a file download in the browser (no-op returning false in non-web tests).
Future<bool> triggerBytesDownload({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) {
  return impl.triggerBytesDownloadImpl(
    bytes: bytes,
    filename: filename,
    mimeType: mimeType,
  );
}

/// Converts PNG image bytes into white-backed JPEG bytes for embedding in PDF 1.4.
/// Uses the browser's native Canvas encoder on Flutter Web so zero extra pub deps are needed.
Future<Uint8List> convertPngToJpegBytes({
  required Uint8List pngBytes,
  required int width,
  required int height,
  double quality = 0.94,
}) {
  return impl.convertPngToJpegBytesImpl(
    pngBytes: pngBytes,
    width: width,
    height: height,
    quality: quality,
  );
}
