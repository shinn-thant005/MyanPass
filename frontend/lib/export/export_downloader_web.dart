import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

@JS('document')
external _Document get _document;

@JS('URL.createObjectURL')
external String _createObjectUrl(_Blob blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(String url);

@JS('createImageBitmap')
external JSPromise<_ImageBitmap> _createImageBitmap(_Blob blob);

@JS('Blob')
extension type _Blob._(JSObject _) implements JSObject {
  external factory _Blob(JSArray<JSAny> parts, _BlobPropertyBag options);
}

extension type _BlobPropertyBag._(JSObject _) implements JSObject {
  external factory _BlobPropertyBag({String type});
}

extension type _Document._(JSObject _) implements JSObject {
  external _Element createElement(String tagName);
  external _Element? get body;
}

extension type _Element._(JSObject _) implements JSObject {
  external void appendChild(_Element child);
  external void removeChild(_Element child);
}

extension type _AnchorElement._(JSObject _) implements _Element {
  external set href(String value);
  external set download(String value);
  external _CssStyleDeclaration get style;
  external void click();
}

extension type _CssStyleDeclaration._(JSObject _) implements JSObject {
  external set display(String value);
}

extension type _ImageBitmap._(JSObject _) implements JSObject {
  external void close();
}

extension type _CanvasElement._(JSObject _) implements _Element {
  external set width(int value);
  external set height(int value);
  external _CanvasContext2D getContext(String contextId);
  external String toDataURL(String type, double quality);
}

extension type _CanvasContext2D._(JSObject _) implements JSObject {
  external set fillStyle(String value);
  external void fillRect(num x, num y, num w, num h);
  external void drawImage(_ImageBitmap image, num dx, num dy, num dWidth, num dHeight);
}

Future<bool> triggerBytesDownloadImpl({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) async {
  final blob = _Blob(
    <JSAny>[bytes.toJS].toJS,
    _BlobPropertyBag(type: mimeType),
  );
  final objectUrl = _createObjectUrl(blob);
  final anchor = _document.createElement('a') as _AnchorElement;
  anchor.href = objectUrl;
  anchor.download = filename;
  anchor.style.display = 'none';
  final body = _document.body;
  body?.appendChild(anchor);
  anchor.click();
  body?.removeChild(anchor);
  // Delay revoke slightly so the browser starts streaming the blob cleanly.
  Future<void>.delayed(const Duration(seconds: 2), () {
    _revokeObjectUrl(objectUrl);
  });
  return true;
}

Future<Uint8List> convertPngToJpegBytesImpl({
  required Uint8List pngBytes,
  required int width,
  required int height,
  double quality = 0.94,
}) async {
  final blob = _Blob(
    <JSAny>[pngBytes.toJS].toJS,
    _BlobPropertyBag(type: 'image/png'),
  );
  final bitmap = await _createImageBitmap(blob).toDart;
  try {
    final canvas = _document.createElement('canvas') as _CanvasElement;
    canvas.width = width;
    canvas.height = height;
    final ctx = canvas.getContext('2d');
    ctx.fillStyle = '#FFFFFF';
    ctx.fillRect(0, 0, width, height);
    ctx.drawImage(bitmap, 0, 0, width, height);
    final dataUrl = canvas.toDataURL('image/jpeg', quality);
    final commaIdx = dataUrl.indexOf(',');
    if (commaIdx < 0) {
      throw StateError('Invalid JPEG data URL returned from canvas.');
    }
    return base64Decode(dataUrl.substring(commaIdx + 1));
  } finally {
    bitmap.close();
  }
}
