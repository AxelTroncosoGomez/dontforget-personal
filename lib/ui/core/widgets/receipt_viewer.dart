import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../data/services/receipt_store.dart';
import '../../../domain/models/receipt.dart';
import 'dialogs.dart';

Future<void> showReceipt(
  BuildContext context,
  ReceiptStore store,
  Receipt receipt,
) {
  FocusManager.instance.primaryFocus?.unfocus();
  return Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ReceiptViewer(store: store, receipt: receipt),
    ),
  );
}

class ReceiptViewer extends StatefulWidget {
  const ReceiptViewer({super.key, required this.store, required this.receipt});

  final ReceiptStore store;
  final Receipt receipt;

  @override
  State<ReceiptViewer> createState() => _ReceiptViewerState();
}

class _ReceiptViewerState extends State<ReceiptViewer> {
  // Enough detail to zoom into a receipt without using too much memory.
  static const _pageWidth = 1600;
  static const _maxZoom = 6.0;

  final _zoom = TransformationController();
  ReceiptFile? _file;
  Uint8List? _pageImage;
  int _page = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final file = await widget.store.describe(widget.receipt);
      if (!mounted) {
        return;
      }
      setState(() => _file = file);
      if (file.isPdf) {
        await _showPage(0);
      }
    } catch (error) {
      _fail(error);
    }
  }

  Future<void> _showPage(int page) async {
    setState(() {
      _page = page;
      _pageImage = null;
    });
    _zoom.value = Matrix4.identity();
    try {
      final image = await widget.store.renderPage(
        widget.receipt,
        page,
        _pageWidth,
      );
      if (mounted && page == _page) {
        setState(() => _pageImage = image);
      }
    } catch (error) {
      _fail(error);
    }
  }

  void _fail(Object error) {
    debugPrint('could not show the receipt: $error');
    if (mounted) {
      setState(() => _failed = true);
    }
  }

  Future<void> _openOutside() async {
    var opened = false;
    try {
      opened = await widget.store.open(widget.receipt);
    } catch (error) {
      debugPrint('could not open the receipt outside: $error');
    }
    if (!opened && mounted) {
      showMessage(context, 'No se pudo abrir en otra app.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = _file?.pages ?? 1;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.receipt.name, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Abrir en otra app',
            onPressed: _openOutside,
            icon: const Icon(Icons.open_in_new),
          ),
        ],
      ),
      body: _failed ? const _Unavailable() : _buildContent(),
      bottomNavigationBar: pages < 2
          ? null
          : SafeArea(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Pagina anterior',
                    onPressed: _page == 0 ? null : () => _showPage(_page - 1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('Pagina ${_page + 1} de $pages'),
                  IconButton(
                    tooltip: 'Pagina siguiente',
                    onPressed: _page == pages - 1
                        ? null
                        : () => _showPage(_page + 1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildContent() {
    final file = _file;
    final page = _pageImage;
    if (file == null || (file.isPdf && page == null)) {
      return const Center(child: CircularProgressIndicator());
    }
    Widget onError(BuildContext context, Object error, StackTrace? stack) =>
        const _Unavailable();
    return InteractiveViewer(
      transformationController: _zoom,
      maxScale: _maxZoom,
      child: SizedBox.expand(
        child: file.isPdf
            ? Image.memory(page!, errorBuilder: onError)
            : Image.file(File(file.path), errorBuilder: onError),
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Text(
          'No se puede mostrar este archivo aqui. Prueba abrirlo en otra app.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
