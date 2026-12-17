import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:surprising_client/src/app.dart';
import 'package:surprising_client/src/app_state.dart';

void main() {
  for (final width in [320.0, 392.0]) {
    for (final inset in [0.0, 24.0, 48.0, 80.0]) {
      testWidgets('all bottom entries avoid $inset inset at $width / 1.5x', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 760);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = FakeViewPadding(bottom: inset);
        tester.view.viewPadding = FakeViewPadding(bottom: inset);
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPadding);
        addTearDown(tester.view.resetViewPadding);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final state = AppState(offline: true);
        addTearDown(state.dispose);
        await tester.pumpWidget(
          SurprisingClientApp(state: state, bootstrap: false),
        );
        await tester.pumpAndSettle();
        final nav = find.byType(ExchangeBottomNav);
        for (final label in ['首页', '行情', '交易', 'C2C', '资产']) {
          final entry = find.descendant(
            of: nav,
            matching: find.byTooltip(label),
          );
          final bounds = tester.getRect(entry);
          expect(bounds.bottom, lessThanOrEqualTo(760 - inset));
          expect(bounds.height, greaterThanOrEqualTo(44));
          final text = find.descendant(of: entry, matching: find.text(label));
          expect(text, findsOneWidget);
          expect(tester.getRect(text).bottom, lessThanOrEqualTo(760 - inset));
          await tester.tap(entry);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        // The raised design is preserved, rather than shrinking its content.
        expect(
          find.descendant(
            of: nav,
            matching: find.byWidgetPredicate(
              (widget) => widget is SizedBox && widget.height == 68,
            ),
          ),
          findsOneWidget,
        );
      });
    }
  }
}
