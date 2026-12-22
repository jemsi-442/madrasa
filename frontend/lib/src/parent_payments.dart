import 'package:flutter/material.dart';
import 'admin_forms.dart' show shortDate;
import 'dashboard_components.dart';
import 'foundation_ui.dart';
import 'parent_section.dart';
import 'teacher_ui.dart';

class ParentPayments extends StatefulWidget {
  const ParentPayments({
    super.key,
    required this.childId,
    required this.load,
    required this.refreshToken,
    required this.onOpen,
  });
  final String childId;
  final PageLoader load;
  final int refreshToken;
  final ValueChanged<int> onOpen;
  @override
  State<ParentPayments> createState() => _ParentPaymentsState();
}

class _ParentPaymentsState extends State<ParentPayments> {
  bool history = false;
  int revision = 0;
  void refresh() => setState(() => revision++);
  static const missing = '—';

  // The API serialises fixed-point decimal amounts; sum minor units without floating-point rounding.
  String? total(List<Map<String, dynamic>> rows, String field) {
    if (rows.isEmpty) return null;
    final currency = rows.first['currency'];
    if (currency is! String || currency.isEmpty) return null;
    var sum = BigInt.zero;
    for (final row in rows) {
      if (row['currency'] != currency) return null;
      final match = RegExp(
        r'^(-?)(\d+)(?:\.(\d{1,2}))?$',
      ).firstMatch('${row[field]}');
      if (match == null) return null;
      final cents = BigInt.parse(match[2]! + (match[3] ?? '').padRight(2, '0'));
      sum += match[1] == '-' ? -cents : cents;
    }
    final raw = sum.abs().toString().padLeft(3, '0');
    final whole = raw.substring(0, raw.length - 2);
    final fraction = raw.substring(raw.length - 2);
    return '$currency ${sum.isNegative ? '-' : ''}$whole${fraction == '00' ? '' : '.$fraction'}';
  }

  String amount(Map<String, dynamic> record, String field) =>
      record[field] == null || record['currency'] == null
      ? missing
      : "${record['currency']} ${record[field]}";

  @override
  Widget build(BuildContext context) => TeacherData(
    path: '/api/parent-portal/students/${widget.childId}/finance',
    load: widget.load,
    refreshToken: widget.refreshToken + revision,
    builder: (raw) {
      final invoices = recordList(raw);
      final active = invoices.where((r) => r['status'] != 'CANCELLED').toList();
      final mixed = active.map((r) => r['currency']).toSet().length > 1;
      final payments =
          [
            for (final inv in invoices)
              for (final p in recordList(inv['payments']))
                {...p, 'invoiceNo': inv['invoiceNo']},
          ]..sort(
            (a, b) => recordText(
              b['paidAt'] ?? b['createdAt'],
              '',
            ).compareTo(recordText(a['paidAt'] ?? a['createdAt'], '')),
          );
      final stats = [
        (
          'Invoices issued',
          '${invoices.length}',
          'For the selected child',
          Icons.description_outlined,
          lavender,
        ),
        for (final f in [
          (
            'Amount billed',
            'amountDue',
            'No amount available',
            Icons.receipt_long_outlined,
            blue,
          ),
          (
            'Total paid',
            'amountPaid',
            'No total available',
            Icons.receipt_outlined,
            forest,
          ),
          (
            'Balance',
            'balanceRemaining',
            'No balance available',
            Icons.account_balance_wallet_outlined,
            gold,
          ),
        ])
          (
            f.$1,
            total(active, f.$2) ?? missing,
            mixed
                ? 'See amounts by currency below'
                : active.isEmpty
                ? f.$3
                : 'Non-cancelled invoices',
            f.$4,
            f.$5,
          ),
      ];
      return LayoutBuilder(
        builder: (context, box) {
          final cols = box.maxWidth >= 920
              ? 4
              : box.maxWidth >= 500
              ? 2
              : 1;
          final listing = FamilySection(
            title: 'Invoices & payment history',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  children: [
                    tab('Invoices (${invoices.length})', false),
                    tab('Payment history', true),
                  ],
                ),
                const Divider(height: 1, color: line),
                if (history ? payments.isEmpty : invoices.isEmpty)
                  empty(context)
                else ...[
                  if (history)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'A pending payment is not a receipt.',
                        style: TextStyle(color: muted),
                      ),
                    ),
                  if (history)
                    for (final p in payments) entry(context, p, true)
                  else
                    for (final inv in invoices) entry(context, inv, false),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: refresh,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Refresh'),
                    ),
                  ),
                ],
              ],
            ),
          );
          final help = FamilySection(
            title: 'Payment help',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                helpTile(
                  'Need help with an invoice or payment?',
                  'Contact your madrasa for clarification.',
                  Icons.headset_mic_outlined,
                  lavender,
                ),
                const SizedBox(height: 14),
                helpTile(
                  'Support',
                  'Ask a payment question',
                  Icons.people_outline,
                  forest,
                  page: 6,
                ),
                const SizedBox(height: 10),
                helpTile(
                  'Messages',
                  'Contact your madrasa',
                  Icons.chat_bubble_outline,
                  gold,
                  page: 7,
                ),
              ],
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final s in stats)
                    SizedBox(
                      width: (box.maxWidth - 12 * (cols - 1)) / cols,
                      child: DashboardMetric(
                        label: s.$1,
                        value: s.$2,
                        note: s.$3,
                        icon: s.$4,
                        accent: s.$5,
                        dense: true,
                        labelFirst: true,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              if (box.maxWidth >= 900)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: listing),
                    const SizedBox(width: 16),
                    Expanded(flex: 3, child: help),
                  ],
                )
              else ...[
                listing,
                const SizedBox(height: 16),
                help,
              ],
            ],
          );
        },
      );
    },
  );

  Widget tab(String title, bool showHistory) => Semantics(
    selected: history == showHistory,
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            width: 3,
            color: history == showHistory ? gold : Colors.transparent,
          ),
        ),
      ),
      child: TextButton(
        onPressed: () => setState(() => history = showHistory),
        child: Text(title),
      ),
    ),
  );

  Widget entry(BuildContext context, Map<String, dynamic> r, bool payment) {
    final date = payment ? r['paidAt'] ?? r['createdAt'] : r['dueDate'];
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SelectableText(
                recordText(payment ? r['reference'] : r['invoiceNo']),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              TeacherTag(friendlyStatus(r['status'])),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 18,
            runSpacing: 6,
            children: [
              if (payment) Text("Invoice: ${recordText(r['invoiceNo'])}"),
              if (date != null)
                Text("${payment ? 'Recorded' : 'Due'}: ${shortDate(date)}"),
              if (payment)
                Text("Amount: ${amount(r, 'amount')}")
              else ...[
                Text("Billed: ${amount(r, 'amountDue')}"),
                Text("Paid: ${amount(r, 'amountPaid')}"),
                Text("Balance: ${amount(r, 'balanceRemaining')}"),
              ],
            ],
          ),
          const Divider(height: 22, color: line),
        ],
      ),
    );
  }

  Widget empty(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 8),
    child: Column(
      children: [
        Container(
          width: 130,
          height: 98,
          decoration: BoxDecoration(
            color: blue.withValues(alpha: .09),
            borderRadius: BorderRadius.circular(40),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(Icons.description_outlined, size: 68, color: ink),
              Positioned(
                right: 10,
                bottom: 9,
                child: Icon(Icons.folder, size: 46, color: gold),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          history
              ? 'No payment records yet.'
              : 'No invoices issued for this child.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          history
              ? 'Payments recorded for this child will appear here.'
              : 'Any invoices issued by your madrasa will appear here.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: refresh,
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh'),
        ),
      ],
    ),
  );

  Widget helpTile(
    String title,
    String note,
    IconData icon,
    Color accent, {
    int? page,
  }) => Material(
    color: accent.withValues(alpha: .06),
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: accent.withValues(alpha: .23)),
    ),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      leading: Icon(icon, color: accent, size: 30),
      title: Text(
        title,
        style: const TextStyle(color: ink, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(note),
      trailing: page == null ? null : const Icon(Icons.chevron_right),
      onTap: page == null ? null : () => widget.onOpen(page),
    ),
  );
}
