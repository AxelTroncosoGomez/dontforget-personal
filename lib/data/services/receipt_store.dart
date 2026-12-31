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

class ReceiptStore {
  const ReceiptStore();

  static const _channel = MethodChannel('dontforget/receipts');

  /// Copies the chosen PDF, JPG or PNG. Returns null when the user cancels.
  Future<Receipt?> pick() async {
    final raw = await _channel.invokeMapMethod<String, String>('pick');
    if (raw == null) {
      return null;
    }
    return Receipt(file: raw['file']!, name: raw['name']!);
  }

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
