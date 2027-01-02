import 'package:flutter/material.dart';

import '../../../data/services/receipt_store.dart';
import '../../../domain/models/bill.dart';
import '../../../domain/models/receipt.dart';
import 'payment_page.dart';

/// Opens the site where a bill is paid, without leaving the app.
class PaymentBrowser {
  const PaymentBrowser();

  /// [setup] must have a payment site.
  Future<void> open(
    BuildContext context,
    BillSetup setup, {
    required ReceiptStore store,
    required ValueChanged<Receipt> onReceipt,
  }) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) =>
          PaymentPage(setup: setup, store: store, onReceipt: onReceipt),
    ),
  );
}
