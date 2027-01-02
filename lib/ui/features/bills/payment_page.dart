import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../../data/services/receipt_store.dart';
import '../../../domain/models/bill.dart';
import '../../../domain/models/month.dart';
import '../../../domain/models/receipt.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/notice.dart';
import 'page_files.dart';

class PaymentPage extends StatefulWidget {
  const PaymentPage({
    super.key,
    required this.setup,
    required this.store,
    required this.onReceipt,
  });

  final BillSetup setup;
  final ReceiptStore store;

  /// Receives each file downloaded from the site.
  final ValueChanged<Receipt> onReceipt;

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  late final WebViewController _web;
  late final Uri _url = widget.setup.payUrl!;
  late String _host = _url.host;
  int _progress = 0;
  bool _failed = false;
  bool _reading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        PageFiles.channel,
        onMessageReceived: (message) => _receive(message.message),
      );
    _start();
  }

  Future<void> _start() async {
    widget.store.listenDownloads(_download);
    try {
      await _web.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: _decide,
          onProgress: (progress) => _update(() => _progress = progress),
          onUrlChange: (change) => _update(() {
            final host = Uri.tryParse(change.url ?? '')?.host ?? '';
            if (host.isNotEmpty) {
              _host = host;
            }
          }),
          onPageStarted: (_) => _run(PageFiles.remember),
          onPageFinished: (url) {
            _run(PageFiles.remember);
            _fillClientNumber(url);
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame ?? false) {
              debugPrint('payment page: ${error.description}');
              _update(() => _failed = true);
            }
          },
        ),
      );
      if (_web.platform case final AndroidWebViewController web) {
        await widget.store.watchDownloads(web.webViewIdentifier);
      }
    } catch (error) {
      debugPrint('could not prepare the payment page: $error');
    }
    if (mounted) {
      await _web.loadRequest(_url);
    }
  }

  @override
  void dispose() {
    widget.store.stopListeningDownloads();
    super.dispose();
  }

  Future<void> _run(String script) async {
    try {
      await _web.runJavaScript(script);
    } catch (error) {
      debugPrint('payment page script: $error');
    }
  }

  String get _title =>
      'Comprobante ${widget.setup.name} ${dayKey(DateTime.now())}';

  void _download(SiteDownload source) {
    final url = source.url;
    // A download never finishes loading as a page.
    _update(() => _progress = 100);
    switch (Uri.tryParse(url)?.scheme) {
      case 'blob':
        // Arrives later through the page's channel.
        _reading = true;
        _run(PageFiles.read(url));
      case 'data':
        _keep(
          () => widget.store.saveBytes(
            UriData.parse(url).contentAsBytes(),
            _title,
          ),
        );
      case 'https':
        _keep(() => widget.store.download(source, _title));
      default:
        _notify('Ese enlace no se puede abrir aqui.');
    }
  }

  // The page can write here at any time; only a requested file counts.
  void _receive(String base64) {
    if (!_reading) {
      return;
    }
    _reading = false;
    _keep(() => widget.store.saveBytes(base64Decode(base64), _title));
  }

  Future<void> _keep(Future<Receipt> Function() save) async {
    if (_saving) {
      return;
    }
    _saving = true;
    _notify('Descargando el comprobante...');
    try {
      final receipt = await save();
      if (!mounted) {
        await widget.store.delete(receipt);
        return;
      }
      widget.onReceipt(receipt);
      _notify('Comprobante en Descargas y adjunto. Vuelve y guarda el pago.');
    } catch (error) {
      debugPrint('could not keep the download: $error');
      _notify('No se pudo descargar. Toma una captura y adjuntala al pago.');
    } finally {
      _saving = false;
    }
  }

  void _notify(String text) {
    if (mounted) {
      showMessage(context, text);
    }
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
    _download((url: request.url, agent: null, page: null));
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
