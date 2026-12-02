import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'receipt_pdf.dart';

/// Camera QR scanner. The camera starts only after a tap (browsers need a
/// gesture for the permission prompt); a manual code field is always on top.
/// Note: kept to a Column layout - a Row with an Expanded TextField fails to
/// paint on the current Flutter web build.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key});
  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  MobileScannerController? _controller;
  final _manual = TextEditingController();
  bool _camOn = false;
  bool _done = false;

  @override
  void dispose() {
    _controller?.dispose();
    _manual.dispose();
    super.dispose();
  }

  void _accept(String raw) {
    if (_done) return;
    final id = parseItemCode(raw);
    if (id == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('الكود ده مش صحيح.')));
      return;
    }
    _done = true;
    if (context.canPop()) {
      context.pop(id);
    } else {
      context.go('/quickout');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('مسح كود الصنف')),
        body: Column(children: [
          Card(
            margin: const EdgeInsets.all(12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _manual,
                    decoration: const InputDecoration(
                        labelText: 'اكتب كود الصنف يدوي',
                        hintText: 'wh:item:...'),
                    onSubmitted: _accept,
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                      onPressed: () => _accept(_manual.text),
                      child: const Text('فتح الصنف')),
                ],
              ),
            ),
          ),
          Expanded(
            child: _camOn
                ? MobileScanner(
                    controller: _controller,
                    onDetect: (c) {
                      final v =
                          c.barcodes.isEmpty ? null : c.barcodes.first.rawValue;
                      if (v != null) _accept(v);
                    },
                    errorBuilder: (c, e, _) => const Center(
                        child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                                'الكاميرا مش متاحة هنا. اكتب الكود يدوي من فوق.',
                                textAlign: TextAlign.center))),
                  )
                : Center(
                    child: FilledButton.icon(
                      onPressed: () => setState(() {
                        _controller = MobileScannerController();
                        _camOn = true;
                      }),
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('تشغيل الكاميرا'),
                    ),
                  ),
          ),
        ]),
      ),
    );
  }
}
