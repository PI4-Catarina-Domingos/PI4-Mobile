import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_colaborador/core/fdi_odontogram.dart';
import 'package:mobile_colaborador/core/theme.dart';

void main() {
  for (final (dentition, expected) in [
    (
      FdiDentition.permanent,
      [
        18,
        17,
        16,
        15,
        14,
        13,
        12,
        11,
        21,
        22,
        23,
        24,
        25,
        26,
        27,
        28,
        48,
        47,
        46,
        45,
        44,
        43,
        42,
        41,
        31,
        32,
        33,
        34,
        35,
        36,
        37,
        38,
      ],
    ),
    (
      FdiDentition.primary,
      [
        55,
        54,
        53,
        52,
        51,
        61,
        62,
        63,
        64,
        65,
        85,
        84,
        83,
        82,
        81,
        71,
        72,
        73,
        74,
        75,
      ],
    ),
  ]) {
    test('FDI ordering and individual IDs for ${dentition.name}', () {
      final teeth = [
        for (final upper in [true, false])
          for (final right in [true, false])
            ...dentition.quadrant(upper: upper, right: right),
      ];
      expect(teeth, expected);
      expect(teeth.toSet(), hasLength(teeth.length));
    });
  }

  testWidgets('no editing controls by default', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: atelierTheme(),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: FdiOdontogram(
              dentition: FdiDentition.permanent,
              selected: {11},
            ),
          ),
        ),
      ),
    );
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.bySemanticsLabel('Dente 11'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small screen, large text, tap targets and last quadrant', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    int? toggled;
    await tester.pumpWidget(
      MaterialApp(
        theme: atelierTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: FdiOdontogram(
              dentition: FdiDentition.primary,
              selected: const {},
              onToggle: (id) => toggled = id,
            ),
          ),
        ),
      ),
    );
    final last = find.widgetWithText(OutlinedButton, '75');
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    expect(tester.getSize(last).shortestSide, greaterThanOrEqualTo(48));
    await tester.tap(last);
    expect(toggled, 75);
    expect(tester.takeException(), isNull);
  });
}
