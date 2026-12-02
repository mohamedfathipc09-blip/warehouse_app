import 'package:flutter_test/flutter_test.dart';
import 'package:warehouse_app/features/purchase_requests/domain/purchase_request.dart';
import 'package:warehouse_app/features/purchase_requests/presentation/request_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('purchase order PDF builds with items, supplier and no prices', () async {
    final r = PurchaseRequest(
      id: 'x',
      seq: 7,
      requestNumber: 'PR-0007',
      byUid: 'u1',
      byName: 'أحمد الكهربائي',
      priority: RequestPriority.urgent,
      note: 'مطلوب لموقع برج النخيل',
      status: RequestStatus.ordered,
      supplier: 'مؤسسة النور',
      expectedDate: DateTime(2026, 12, 5),
      createdAt: DateTime(2026, 12, 2, 16, 49),
      items: const [
        RequestItem(name: 'كابل نحاس 2.5 مم', unit: 'متر', qty: 5, note: 'للدور الثالث'),
        RequestItem(name: 'مصباح ليد 50 واط', unit: 'قطعة', qty: 10),
      ],
    );
    final bytes = await buildPurchaseOrderPdf(r);
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
