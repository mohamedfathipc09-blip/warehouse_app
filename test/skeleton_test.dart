import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warehouse_app/core/widgets/states.dart';

void main() {
  // The skeletons are hard to capture in screenshots (emulator loads fast),
  // so this test proves they build and lay out without overflow.
  testWidgets('skeleton widgets render without errors', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: const [
          SizedBox(height: 60, child: SkeletonCards(count: 1)),
          Expanded(child: SkeletonList(count: 3)),
        ]),
      ),
    ));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(SkeletonList), findsOneWidget);
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: SkeletonGrid(count: 2))));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(SkeletonGrid), findsOneWidget);
  });
}
