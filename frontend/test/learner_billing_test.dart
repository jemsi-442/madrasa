import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mif_app/src/course_section_heading.dart';
import 'package:mif_app/src/foundation_ui.dart';
import 'package:mif_app/src/learner_billing_page.dart';
import 'lesson_media_flow_test.dart' show host, tap;

void main() {
  for (final (width, scale) in [(320.0, 2.0), (1280.0, 1.0)]) {
    testWidgets('billing groups records by invoice at $width / $scale', (
      tester,
    ) async {
      await host(
        tester,
        const LearnerBillingPage(
          invoices: [
            {
              'id': '1',
              'invoiceNo': 'SAMPLE-1',
              'status': 'PARTIALLY_PAID',
              'currency': 'TZS',
              'amountDue': '2500.00',
              'amountPaid': '1000.00',
              'balanceRemaining': '1500.00',
              'payments': [
                {
                  'amount': '1000.00',
                  'currency': 'TZS',
                  'status': 'COMPLETED',
                  'createdAt': '2026-03-01',
                },
              ],
            },
            {
              'id': '2',
              'invoiceNo': 'SAMPLE-2',
              'status': 'CANCELLED',
              'currency': 'USD',
              'balanceRemaining': '99.00',
            },
            {
              'id': '3',
              'invoiceNo': 'SAMPLE-3',
              'status': 'PAID',
              'currency': 'USD',
              'balanceRemaining': '0.00',
            },
          ],
        ),
        width: width,
        scale: scale,
      );
      for (final title in ['My billing', 'My invoices']) {
        expect(
          find.widgetWithText(CourseSectionHeading, title),
          findsOneWidget,
        );
      }
      for (final (label, count) in [
        ('Invoices issued', '3'),
        ('Awaiting payment', '1'),
        ('Paid in full', '1'),
      ]) {
        expect(
          tester.widget<DashboardMetric>(find.byKey(ValueKey(label))).value,
          count,
        );
      }
      final first = tester.getRect(
        find.byKey(const ValueKey('Invoices issued')),
      );
      final last = tester.getRect(find.byKey(const ValueKey('Paid in full')));
      if (width > 1000) {
        expect(last.top, first.top);
      } else {
        expect(last.top, greaterThan(first.bottom));
      }
      expect(find.text('Balance: USD 99.00'), findsNothing);
      expect(find.text('Balance: TZS 1500.00'), findsOneWidget);
      await tap(tester, find.text('SAMPLE-1'));
      expect(find.text('Paid: TZS 1000.00'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      await tap(tester, find.text('SAMPLE-1'));
      expect(find.text('Payment history'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('empty billing does not invent balances', (tester) async {
    await host(tester, const LearnerBillingPage(invoices: []));
    expect(
      find.text('No invoices have been issued to you yet.'),
      findsOneWidget,
    );
    expect(find.byType(ExpansionTile), findsNothing);
  });
}
