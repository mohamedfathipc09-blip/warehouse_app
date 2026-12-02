import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warehouse_app/features/auth/data/demo_auth_repository.dart';
import 'package:warehouse_app/features/auth/presentation/auth_providers.dart';
import 'package:warehouse_app/features/inventory/domain/models.dart';
import 'package:warehouse_app/features/inventory/presentation/inventory_providers.dart';
import 'package:warehouse_app/main.dart';

Widget app(DemoAuthRepository repo) => ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        itemsProvider.overrideWith((ref) => Stream.value(<Item>[])),
        movementsProvider.overrideWith((ref) => Stream.value(<Movement>[])),
      ],
      child: const WarehouseApp(),
    );

void main() {
  // Tall window so the whole form is on screen (setup form is long).
  void bigWindow(WidgetTester t) {
    t.view.physicalSize = const Size(1000, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('first run shows setup, creating admin lands on home',
      (tester) async {
    bigWindow(tester);
    await tester.pumpWidget(app(DemoAuthRepository(firstRun: true)));
    await tester.pumpAndSettle();
    expect(find.text('إنشاء حساب المدير الأول'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'المدير');
    await tester.enterText(fields.at(1), 'admin');
    await tester.enterText(fields.at(2), 'secret1');
    await tester.enterText(fields.at(3), 'secret1');
    await tester.tap(find.text('إنشاء الحساب'));
    await tester.pumpAndSettle();
    expect(find.text('إجمالي الأصناف'), findsOneWidget);
  });

  testWidgets('login shows validation and wrong-password error',
      (tester) async {
    bigWindow(tester);
    await tester.pumpWidget(app(DemoAuthRepository()));
    await tester.pumpAndSettle();
    expect(find.text('تسجيل الدخول'), findsWidgets);

    await tester.tap(find.widgetWithText(FilledButton, 'تسجيل الدخول'));
    await tester.pumpAndSettle();
    expect(find.text('اكتب اسم المستخدم'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'nobody');
    await tester.enterText(fields.at(1), 'badpass');
    await tester.tap(find.widgetWithText(FilledButton, 'تسجيل الدخول'));
    await tester.pumpAndSettle();
    expect(find.text('اسم المستخدم أو كلمة السر غلط.'), findsOneWidget);
  });
}
