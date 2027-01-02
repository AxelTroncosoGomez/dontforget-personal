import 'package:dont4get/data/services/receipt_store.dart';
import 'package:dont4get/domain/models/bill.dart';
import 'package:dont4get/domain/models/receipt.dart';
import 'package:dont4get/ui/core/theme/app_theme.dart';
import 'package:dont4get/ui/features/bills/payment_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

void main() {
  late _FakePlatform platform;

  final received = <Receipt>[];

  setUp(() {
    WebViewPlatform.instance = platform = _FakePlatform();
    received.clear();
  });

  Future<void> open(WidgetTester tester, String url) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: PaymentPage(
          store: const ReceiptStore(),
          onReceipt: received.add,
          setup: BillSetup(
            name: 'Luz',
            payUrl: Uri.parse(url),
            clientNumber: '1111111-1',
          ),
        ),
      ),
    );
  }

  testWidgets('llena el numero de cliente solo en el sitio conocido', (
    tester,
  ) async {
    await open(tester, 'https://sencillito.com/pagos');
    platform.delegate.finished('https://sencillito.com.otro.cl/');
    platform.delegate.finished('https://otro.cl/');
    expect(platform.controller.scripts.join(), isNot(contains('1111111-1')));
    platform.delegate.finished('https://sencillito.com/pagos');
    expect(platform.controller.scripts.last, contains('"1111111-1"'));
  });

  testWidgets('copia el numero y no navega sin cifrado', (tester) async {
    final copied = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text']);
        }
        return null;
      },
    );
    await open(tester, 'https://sencillito.com/pagos');
    await tester.tap(find.byTooltip('Copiar numero de cliente'));
    await tester.pumpAndSettle();
    expect(copied, ['1111111-1']);

    Future<NavigationDecision> go(String url) async => platform.delegate.decide(
      NavigationRequest(url: url, isMainFrame: true),
    );
    expect(await go('https://banco.cl'), NavigationDecision.navigate);
    expect(await go('http://banco.cl'), NavigationDecision.prevent);
    expect(await go('intent://banco'), NavigationDecision.prevent);
  });

  testWidgets('guarda el comprobante que arma la pagina', (tester) async {
    final saved = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dontforget/receipts'),
      (call) async {
        final arguments = call.arguments as Map;
        saved.add(arguments['bytes'] ?? arguments['url']);
        if (arguments['bytes'] case final List<int> bytes when bytes.isEmpty) {
          throw PlatformException(code: 'receipt_failed');
        }
        return {'file': 'a.pdf', 'name': '${arguments['title']}.pdf'};
      },
    );
    await open(tester, 'https://sencillito.com/pagos');
    Future<void> tapDownload(String url) async {
      final decision = await platform.delegate.decide(
        NavigationRequest(url: url, isMainFrame: true),
      );
      expect(decision, NavigationDecision.prevent);
      await tester.pumpAndSettle();
    }

    platform.controller.send('AQID');
    await tester.pumpAndSettle();
    expect(saved, isEmpty);

    await tapDownload('blob:https://sencillito.com/1');
    expect(platform.controller.scripts.last, contains('sencillito.com/1'));
    platform.controller.send('AQID');
    await tester.pumpAndSettle();
    expect(saved.single, [1, 2, 3]);
    expect(received.single.name, startsWith('Comprobante Luz '));

    await tapDownload('data:application/pdf;base64,BAU=');
    expect(saved.last, [4, 5]);
    expect(received, hasLength(2));

    platform.delegate.progress(10);
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'dontforget/receipts',
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('download', {'url': 'https://banco.cl/pdf'}),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(saved.last, 'https://banco.cl/pdf');
    expect(received, hasLength(3));
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await tapDownload('blob:https://sencillito.com/2');
    platform.controller.send('');
    await tester.pumpAndSettle();
    expect(received, hasLength(3));
    expect(find.textContaining('No se pudo descargar'), findsOneWidget);
  });
}

class _FakePlatform extends WebViewPlatform {
  late _FakeController controller;
  late _FakeDelegate delegate;

  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) => controller = _FakeController(params);

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => delegate = _FakeDelegate(params);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) => _FakeWidget(params);
}

class _FakeController extends PlatformWebViewController {
  _FakeController(super.params) : super.implementation();

  final scripts = <String>[];
  late JavaScriptChannelParams _channel;

  void send(String text) =>
      _channel.onMessageReceived(JavaScriptMessage(message: text));

  @override
  Future<void> addJavaScriptChannel(JavaScriptChannelParams params) async =>
      _channel = params;

  @override
  Future<void> setJavaScriptMode(JavaScriptMode mode) async {}
  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate handler,
  ) async {}
  @override
  Future<void> loadRequest(LoadRequestParams params) async {}
  @override
  Future<void> runJavaScript(String javaScript) async =>
      scripts.add(javaScript);
}

class _FakeDelegate extends PlatformNavigationDelegate {
  _FakeDelegate(super.params) : super.implementation();

  late PageEventCallback finished;
  late ProgressCallback progress;
  late NavigationRequestCallback decide;

  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback c) async =>
      decide = c;
  @override
  Future<void> setOnPageFinished(PageEventCallback c) async => finished = c;
  @override
  Future<void> setOnPageStarted(PageEventCallback c) async {}
  @override
  Future<void> setOnProgress(ProgressCallback c) async => progress = c;
  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback c) async {}
  @override
  Future<void> setOnUrlChange(UrlChangeCallback c) async {}
}

class _FakeWidget extends PlatformWebViewWidget {
  _FakeWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
