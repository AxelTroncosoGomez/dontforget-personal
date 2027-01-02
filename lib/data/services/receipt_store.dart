import 'package:flutter/services.dart';

import '../../domain/models/receipt.dart';

class ReceiptFile {
  const ReceiptFile({
    required this.path,
    required this.isPdf,
    required this.pages,
  });

  final String path;
  final bool isPdf;
  final int pages;
}

/// A file offered by a site, and the browser and page that asked for it.
typedef SiteDownload = ({String url, String? agent, String? page});

class ReceiptStore {
  const ReceiptStore();

  static const _channel = MethodChannel('dontforget/receipts');

  /// Copies the chosen PDF, JPG or PNG. Returns null when the user cancels.
  Future<Receipt?> pick() async {
    final raw = await _channel.invokeMapMethod<String, String>('pick');
    return raw == null ? null : _toReceipt(raw);
  }

  static Receipt _toReceipt(Map<String, String> raw) =>
      Receipt(file: raw['file']!, name: raw['name']!);

  /// Keeps a PDF, JPG or PNG, with a copy in the phone's Downloads.
  Future<Receipt> saveBytes(Uint8List bytes, String title) async {
    final raw = await _channel.invokeMapMethod<String, String>('save', {
      'bytes': bytes,
      'title': title,
    });
    return _toReceipt(raw!);
  }

  /// Like [saveBytes], from an https address and with its site's session.
  Future<Receipt> download(SiteDownload source, String title) async {
    final raw = await _channel.invokeMapMethod<String, String>('download', {
      'url': source.url,
      'agent': source.agent,
      'page': source.page,
      'title': title,
    });
    return _toReceipt(raw!);
  }

  /// Reports what a watched web view wants to download.
  void listenDownloads(void Function(SiteDownload source) onDownload) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'download') {
        final arguments = call.arguments as Map;
        onDownload((
          url: arguments['url'] as String,
          agent: arguments['agent'] as String?,
          page: arguments['page'] as String?,
        ));
      }
    });
  }

  Future<void> watchDownloads(int webViewId) =>
      _channel.invokeMethod<void>('watchDownloads', webViewId);

  void stopListeningDownloads() => _channel.setMethodCallHandler(null);

  Future<ReceiptFile> describe(Receipt receipt) async {
    final raw = await _channel.invokeMapMethod<String, Object?>(
      'describe',
      receipt.file,
    );
    return ReceiptFile(
      path: raw!['path']! as String,
      isPdf: raw['isPdf']! as bool,
      pages: raw['pages']! as int,
    );
  }

  /// Image of one PDF page, counted from zero.
  Future<Uint8List> renderPage(Receipt receipt, int page, int width) async {
    final bytes = await _channel.invokeMethod<Uint8List>('renderPage', {
      'file': receipt.file,
      'page': page,
      'width': width,
    });
    return bytes!;
  }

  /// False when the file is gone or no app can show it.
  Future<bool> open(Receipt receipt) async {
    return await _channel.invokeMethod<bool>('open', receipt.file) ?? false;
  }

  Future<void> delete(Receipt receipt) async {
    await _channel.invokeMethod<void>('delete', receipt.file);
  }
}
