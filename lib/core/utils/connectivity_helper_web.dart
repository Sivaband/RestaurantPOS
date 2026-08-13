import 'dart:html' as html;

bool isWebOnline() {
  return html.window.navigator.onLine ?? true;
}
