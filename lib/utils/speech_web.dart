// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:js_interop' as js;

@js.JS('myWebSpeech.start')
external void _startNativeWebSpeech(js.JSFunction onResult, js.JSFunction onEnd);

@js.JS('myWebSpeech.stop')
external void _stopNativeWebSpeech();

void startNativeWebSpeech(void Function(String, bool) onResult, void Function() onEnd) {
  // Bọc hàm Dart thành hàm tương thích JS
  void jsOnResult(js.JSString text, js.JSBoolean isFinal) {
    onResult(text.toDart, isFinal.toDart);
  }

  void jsOnEnd() {
    onEnd();
  }

  _startNativeWebSpeech(
    jsOnResult.toJS,
    jsOnEnd.toJS,
  );
}

void stopNativeWebSpeech() {
  _stopNativeWebSpeech();
}