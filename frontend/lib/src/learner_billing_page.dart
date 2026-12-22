import 'package:flutter/material.dart';

import 'admin_forms.dart' show shortDate;
import 'course_section_heading.dart';
import 'dashboard_components.dart';
import 'foundation_ui.dart';
import 'teacher_ui.dart';

class LearnerBillingPage extends StatelessWidget {
  const LearnerBillingPage({super.key, required this.invoices});
  final List<Map<String, dynamic>> invoices;

  @override
  Widget build(BuildContext context) {
    final unpaid = invoices
        .where(
          (row) => const {
            'PENDING',
            'PARTIALLY_PAID',
            'OVERDUE',
          }.contains(row['status']),
        )
        .length;
    final paid = invoices.where((row) => row['status'] == 'PAID').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CourseSectionHeading(
          'My billing',
          icon: Icons.account_balance_wallet_outlined,
        ),
        const SizedBox(height: 8),
        const Text(
          'View your invoices, balances and recorded payments.',
          style: TextStyle(color: muted),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, box) {
            final wide =
                box.maxWidth >=
                720 * MediaQuery.textScalerOf(context).scale(16) / 16;
            final cards = [
              for (final (label, value, icon, accent) in [
                (
                  'Invoices issued',
                  invoices.length,
                  Icons.receipt_long_outlined,
                  blue,
                ),
                ('Awaiting payment', unpaid, Icons.schedule_outlined, gold),
                ('Paid in full', paid, Icons.check_circle_outline, forest),
              ])
                DashboardMetric(
                  key: ValueKey(label),
                  label: label,
                  value: '$value',
                  icon: icon,
                  accent: accent,
                  labelFirst: true,
                  dense: wide,
                ),
            ];
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, card) in cards.indexed) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(child: card),
                  ],
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, card) in cards.indexed) ...[
                  if (i > 0) const SizedBox(height: 8),
                  card,
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        SurfacePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CourseSectionHeading(
                'My invoices',
                icon: Icons.receipt_long_outlined,
              ),
              const SizedBox(height: 12),
              if (invoices.isEmpty)
                const EmptyRecords('No invoices have been issued to you yet.')
              else ...[
                const Text(
                  'Select an invoice to see its charges and payment history.',
                  style: TextStyle(color: muted),
                ),
                for (final invoice in invoices) ...[
                  const SizedBox(height: 10),
                  _InvoiceEntry(key: ValueKey(invoice['id']), invoice: invoice),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _InvoiceEntry extends StatelessWidget {
  const _InvoiceEntry({super.key, required this.invoice});
  final Map<String, dynamic> invoice;

  String amount(Map<String, dynamic> row, String field) =>
      row[field] == null || row['currency'] == null
      ? 'Not available'
      : "${row['currency']} ${row[field]}";

  @override
  Widget build(BuildContext context) {
    final payments = recordList(invoice['payments']);
    final reason =
        recordMap(invoice['course'])['title'] ??
        recordMap(invoice['feeStructure'])['name'];
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: line),
    );
    return ExpansionTile(
      key: PageStorageKey('billing-invoice-${invoice['id']}'),
      shape: shape,
      collapsedShape: shape,
      backgroundColor: Colors.white,
      collapsedBackgroundColor: paper,
      title: Text(
        recordText(invoice['invoiceNo']),
        style: const TextStyle(fontWeight: FontWeight.w700, color: ink),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (reason != null) Text(reason.toString()),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TeacherTag(
                friendlyStatus(invoice['status']),
                color: invoice['status'] == 'PAID' ? forest : muted,
              ),
              if (invoice['status'] != 'CANCELLED')
                Text('Balance: ${amount(invoice, 'balanceRemaining')}'),
            ],
          ),
        ],
      ),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        const Divider(),
        Wrap(
          spacing: 20,
          runSpacing: 8,
          children: [
            Text('Billed: ${amount(invoice, 'amountDue')}'),
            Text('Paid: ${amount(invoice, 'amountPaid')}'),
            if (invoice['issuedAt'] != null)
              Text('Issued: ${shortDate(invoice['issuedAt'])}'),
            if (invoice['dueDate'] != null)
              Text('Due: ${shortDate(invoice['dueDate'])}'),
          ],
        ),
        const SizedBox(height: 14),
        const Text(
          'Payment history',
          style: TextStyle(color: ink, fontWeight: FontWeight.w700),
        ),
        if (payments.isEmpty)
          const Text(
            'No payments recorded for this invoice.',
            style: TextStyle(color: muted),
          ),
        for (final payment in payments) ...[
          const Divider(),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              Text(amount(payment, 'amount')),
              Text(friendlyStatus(payment['status'])),
              if (payment['channel'] != null)
                Text(friendlyStatus(payment['channel'])),
              Text(shortDate(payment['paidAt'] ?? payment['createdAt'])),
              if (payment['reference'] != null)
                Text('Ref: ${payment['reference']}'),
            ],
          ),
        ],
      ],
    );
  }
}
