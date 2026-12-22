import 'dart:typed_data';

Future<bool> triggerBytesDownloadImpl({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) async {
  return false;
}

Future<Uint8List> convertPngToJpegBytesImpl({
  required Uint8List pngBytes,
  required int width,
  required int height,
  double quality = 0.94,
}) async {
  throw UnsupportedError('PNG-to-JPEG conversion is only supported on Flutter Web.');
}
