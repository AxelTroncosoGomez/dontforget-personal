import 'package:flutter/material.dart';

import '../../../domain/models/bill.dart';
import 'payment_page.dart';

/// Opens the site where a bill is paid, without leaving the app.
class PaymentBrowser {
  const PaymentBrowser();

  /// [setup] must have a payment site.
  Future<void> open(BuildContext context, BillSetup setup) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => PaymentPage(setup: setup)),
  );
}
