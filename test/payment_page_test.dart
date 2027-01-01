import 'package:dont4get/domain/models/bill.dart';
import 'package:dont4get/ui/core/theme/app_theme.dart';
import 'package:dont4get/ui/features/bills/payment_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

void main() {
  late _FakePlatform platform;

  setUp(() => WebViewPlatform.instance = platform = _FakePlatform());

  Future<void> open(WidgetTester tester, String url) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: PaymentPage(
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
    expect(platform.controller.scripts, isEmpty);
    platform.delegate.finished('https://sencillito.com/pagos');
    expect(platform.controller.scripts.single, contains('"1111111-1"'));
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
  late NavigationRequestCallback decide;

  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback c) async =>
      decide = c;
  @override
  Future<void> setOnPageFinished(PageEventCallback c) async => finished = c;
  @override
  Future<void> setOnPageStarted(PageEventCallback c) async {}
  @override
  Future<void> setOnProgress(ProgressCallback c) async {}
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
