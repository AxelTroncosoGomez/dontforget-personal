import 'dart:convert';

/// Scripts to take out files that a site builds inside its own page.
abstract final class PageFiles {
  static const channel = 'D4GFile';

  /// Sites often discard the file right after the tap, so the page keeps it.
  static const remember = '''
    (() => {
      if (window.__d4gFiles) return;
      const files = window.__d4gFiles = new Map();
      const create = URL.createObjectURL.bind(URL);
      URL.createObjectURL = (source) => {
        const url = create(source);
        if (source instanceof Blob) {
          files.set(url, source);
          if (files.size > 10) files.delete(files.keys().next().value);
        }
        return url;
      };
    })();
  ''';

  /// Sends the file at [url] as base64, or an empty message when it is gone.
  static String read(String url) =>
      '''
    (async () => {
      const url = ${jsonEncode(url)};
      try {
        const blob = window.__d4gFiles?.get(url)
          ?? await (await fetch(url)).blob();
        const reader = new FileReader();
        reader.onload = () => $channel.postMessage(reader.result.split(',')[1] ?? '');
        reader.onerror = () => $channel.postMessage('');
        reader.readAsDataURL(blob);
      } catch (_) {
        $channel.postMessage('');
      }
    })();
  ''';
}
