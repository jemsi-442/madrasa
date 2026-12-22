import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mif_app/src/section_heading_band.dart';

void main() {
  Future<void> pumpHeading(
    WidgetTester tester, {
    required double width,
    required String title,
    required Widget action,
    double scale = 1,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: SizedBox(
            width: width,
            child: SectionHeadingBand(title, action: action),
          ),
        ),
      ),
    ),
  );

  testWidgets(
    'compact phone heading keeps its close action alongside the title',
    (tester) async {
      var closed = false;
      await pumpHeading(
        tester,
        width: 280,
        title: 'Course lesson',
        action: IconButton(
          tooltip: 'Close lesson',
          onPressed: () => closed = true,
          icon: const Icon(Icons.close),
        ),
      );
      final title = tester.getRect(find.text('Course lesson'));
      final close = find.byTooltip('Close lesson');
      expect(title.right, lessThan(tester.getRect(close).left));
      expect(title.center.dy, closeTo(tester.getCenter(close).dy, 1));
      await tester.tap(close);
      expect(closed, isTrue);
    },
  );

  testWidgets(
    'larger type wraps the action below the title without clipping it',
    (tester) async {
      var opened = false;
      await pumpHeading(
        tester,
        width: 320,
        scale: 1.6,
        title: 'Recent learning updates',
        action: TextButton(
          onPressed: () => opened = true,
          child: const Text('View all'),
        ),
      );
      final title = tester.getRect(find.text('Recent learning updates'));
      final action = find.widgetWithText(TextButton, 'View all');
      expect(tester.getRect(action).top, greaterThan(title.bottom));
      expect(tester.getRect(action).left, closeTo(title.left, 1));
      expect(tester.takeException(), isNull);
      await tester.tap(action);
      expect(opened, isTrue);
    },
  );
}
