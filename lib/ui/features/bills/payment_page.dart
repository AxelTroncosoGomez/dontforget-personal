import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../domain/models/bill.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/notice.dart';

class PaymentPage extends StatefulWidget {
  const PaymentPage({super.key, required this.setup});

  final BillSetup setup;

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  late final WebViewController _web;
  late final Uri _url = widget.setup.payUrl!;
  late String _host = _url.host;
  int _progress = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: _decide,
          onProgress: (progress) => _update(() => _progress = progress),
          onUrlChange: (change) => _update(() {
            final host = Uri.tryParse(change.url ?? '')?.host ?? '';
            if (host.isNotEmpty) {
              _host = host;
            }
          }),
          onPageFinished: _fillClientNumber,
          onWebResourceError: (error) {
            if (error.isForMainFrame ?? false) {
              debugPrint('payment page: ${error.description}');
              _update(() => _failed = true);
            }
          },
        ),
      )
      ..loadRequest(_url);
  }

  void _update(VoidCallback change) {
    if (mounted) {
      setState(change);
    }
  }

  /// Types the number on the site known to have a stable field for it.
  Future<void> _fillClientNumber(String url) async {
    final number = widget.setup.clientNumber;
    if (number == null || Uri.tryParse(url)?.host != 'sencillito.com') {
      return;
    }
    try {
      await _web.runJavaScript('''
        (() => {
          const field = document.getElementById('utility-argument-value-input');
          if (!field || field.value) return;
          field.value = ${jsonEncode(number)};
          field.dispatchEvent(new Event('input', {bubbles: true}));
          field.dispatchEvent(new Event('change', {bubbles: true}));
        })();
      ''');
    } catch (error) {
      debugPrint('could not fill the client number: $error');
    }
  }

  Future<void> _copyClientNumber(String number) async {
    await Clipboard.setData(ClipboardData(text: number));
    if (mounted) {
      showMessage(context, 'Numero copiado: $number');
    }
  }

  // Passwords are typed here, so nothing travels without encryption.
  NavigationDecision _decide(NavigationRequest request) {
    final scheme = Uri.tryParse(request.url)?.scheme;
    if (scheme == 'https' || !request.isMainFrame) {
      return NavigationDecision.navigate;
    }
    if (mounted) {
      showMessage(context, 'Ese enlace no se puede abrir aqui.');
    }
    return NavigationDecision.prevent;
  }

  void _retry() {
    setState(() => _failed = false);
    _web.loadRequest(_url);
  }

  Future<void> _back() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    } else if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _back();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Cerrar',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pagar ${widget.setup.name}',
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                _host,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            if (widget.setup.clientNumber case final number?)
              IconButton(
                tooltip: 'Copiar numero de cliente',
                onPressed: () => _copyClientNumber(number),
                icon: const Icon(Icons.copy),
              ),
            IconButton(
              tooltip: 'Recargar',
              onPressed: _failed ? _retry : _web.reload,
              icon: const Icon(Icons.refresh),
            ),
            const SizedBox(width: 8),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(2),
            child: _progress < 100 && !_failed
                ? LinearProgressIndicator(value: _progress / 100, minHeight: 2)
                : const SizedBox(height: 2),
          ),
        ),
        body: _failed
            ? Align(
                alignment: Alignment.topCenter,
                child: Notice(
                  text: 'No se pudo abrir la pagina. Revisa tu conexion.',
                  isError: true,
                  actionLabel: 'Reintentar',
                  onAction: _retry,
                ),
              )
            : SafeArea(top: false, child: WebViewWidget(controller: _web)),
      ),
    );
  }
}
