import 'package:flutter/services.dart';

import '../../domain/models/receipt.dart';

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

  /// False when the file is gone or no app can show it.
  Future<bool> open(Receipt receipt) async {
    return await _channel.invokeMethod<bool>('open', receipt.file) ?? false;
  }

  Future<void> delete(Receipt receipt) async {
    await _channel.invokeMethod<void>('delete', receipt.file);
  }
}
