import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class BankApp {
  const BankApp();

  static const name = 'Mi Banco';
  static const _channel = MethodChannel('dontforget/apps');

  /// Opens the app, or its store page when it is missing.
  Future<bool> open() async {
    try {
      return await _channel.invokeMethod<bool>('openBank') ?? false;
    } catch (error) {
      debugPrint('could not open the bank app: $error');
      return false;
    }
  }
}
