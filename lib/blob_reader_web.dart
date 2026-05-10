// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:async';
import 'dart:typed_data';

/// Đọc Blob URL thành bytes dùng XMLHttpRequest của browser.
/// Blob URL (blob://...) không thể fetch bằng http.get() vì không
/// phải HTTP URL thật — phải dùng XHR với responseType='arraybuffer'.
Future<Uint8List> readBlobUrl(String blobUrl) async {
  final completer = Completer<Uint8List>();

  final xhr = html.HttpRequest();
  xhr.open('GET', blobUrl, async: true);
  xhr.responseType = 'arraybuffer';

  xhr.onLoad.listen((_) {
    if (xhr.status == 200 || xhr.status == 0) {
      // status 0 là bình thường với blob:// URL
      final buffer = xhr.response as ByteBuffer;
      completer.complete(Uint8List.view(buffer));
    } else {
      completer.completeError('XHR status ${xhr.status}');
    }
  });

  xhr.onError.listen((e) => completer.completeError('XHR error: $e'));

  xhr.send();
  return completer.future;
}