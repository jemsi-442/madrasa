import 'package:flutter/material.dart';
import 'family_office_dialog.dart';
import 'admin_forms.dart' show PageSubmitter;

import 'family_identity_card.dart';
import 'dashboard_components.dart' show recordText;
import 'foundation_ui.dart';
import 'parent_section.dart';

const _topics = [
  (
    Icons.person_add_alt,
    blue,
    'Child linking',
    'Request a verified link',
    'How do I link my child?',
    "Select Request child link and send the details to the school office. Your madrasa must verify your relationship before granting access to your child's records.",
  ),
  (
    Icons.calendar_month_outlined,
    Color(0xff7544b2),
    'Attendance',
    'Understand attendance records',
    'Can I mark attendance?',
    'Only authorised school staff mark attendance. An unmarked date is not an absence. Contact the office to explain an absence or request a correction.',
  ),
  (
    Icons.menu_book_outlined,
    forest,
    "Qur'an progress",
    'Understand recorded progress',
    "How is Qur'an progress calculated?",
    'The total counts unique ayahs recorded by the teacher as independently memorised. Reading, supported practice and revision are separate learning activities.',
  ),
  (
    Icons.description_outlined,
    gold,
    'Reports & messages',
    'Find reports and conversations',
    'Where can I find reports and messages?',
    "Reports contains school-published learning reports. Use Messages to contact your child's current class teacher.",
  ),
];

class ParentSupport extends StatefulWidget {
  const ParentSupport({
    super.key,
    required this.guardian,
    required this.onRequestLink,
    required this.onOpen,
    required this.hasChild,
    this.submit,
  });
  final Map<String, dynamic> guardian;
  final bool hasChild;
  final PageSubmitter? submit;
  final VoidCallback onRequestLink;
  final ValueChanged<int> onOpen;

  @override
  State<ParentSupport> createState() => _ParentSupportState();
}

class _ParentSupportState extends State<ParentSupport> {
  final search = TextEditingController();
  final helpKey = GlobalKey();
  String query = '';
  int? expanded = 0;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void choose(int i) {
    search.clear();
    setState(() {
      query = '';
      expanded = i;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = helpKey.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 220),
        );
      }
    });
  }

  Future<void> call(String phone) async {
    if (await dialFamilyOffice(phone)) return;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Call the school office'),
        content: SelectableText('Dial this number from your phone:\n$phone'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget topicCard(int i) {
    final t = _topics[i];
    return Material(
      color: t.$2.withValues(alpha: .08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: t.$2.withValues(alpha: .25)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => choose(i),
        child: Container(
          constraints: const BoxConstraints(minHeight: 102),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: t.$2.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(t.$1, color: t.$2),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.$3,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ink,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(t.$4, style: const TextStyle(color: muted)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget help() {
    final matches = [
      for (final (i, t) in _topics.indexed)
        if ('${t.$3} ${t.$5} ${t.$6}'.toLowerCase().contains(query)) i,
    ];
    return FamilySection(
      key: helpKey,
      title: 'Help center',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: search,
            decoration: InputDecoration(
              hintText: 'Search help topics...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        search.clear();
                        setState(() => query = '');
                      },
                    ),
            ),
            onChanged: (value) =>
                setState(() => query = value.trim().toLowerCase()),
          ),
          const SizedBox(height: 12),
          if (matches.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'No matching help topics. Try another word or contact the school office.',
              ),
            ),
          for (final i in matches)
            Container(
              decoration: BoxDecoration(
                color: expanded == i ? blue.withValues(alpha: .07) : null,
                border: Border(bottom: BorderSide(color: line)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    expanded: expanded == i,
                    child: ListTile(
                      title: Text(
                        _topics[i].$5,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      trailing: Icon(
                        expanded == i ? Icons.expand_less : Icons.expand_more,
                      ),
                      onTap: () =>
                          setState(() => expanded = expanded == i ? null : i),
                    ),
                  ),
                  if (expanded == i)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_topics[i].$6),
                          if (i == 0)
                            TextButton(
                              onPressed: widget.onRequestLink,
                              child: const Text('Contact the office'),
                            ),
                          if (i != 0 && widget.hasChild)
                            Wrap(
                              children: [
                                TextButton(
                                  onPressed: () =>
                                      widget.onOpen([1, 2, 3, 9][i]),
                                  child: Text(
                                    [
                                      '',
                                      'View attendance',
                                      "View Qur'an progress",
                                      'View reports',
                                    ][i],
                                  ),
                                ),
                                if (i == 3)
                                  TextButton(
                                    onPressed: () => widget.onOpen(7),
                                    child: const Text('View messages'),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget account() {
    final g = widget.guardian;
    final name = recordText(g['fullName'], 'Guardian');
    final issued = (g['familyLoginId'] as String?)?.trim().isNotEmpty ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FamilySection(
          title: 'Family sign-in number',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!issued) const Chip(label: Text('Not issued yet')),
              FamilyIdentityCard(
                number: g['familyLoginId'] as String?,
                embedded: true,
                showTitle: false,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FamilySection(
          title: 'Guardian profile',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: gold.withValues(alpha: .15),
                    child: Icon(Icons.person_outline, color: gold),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              for (final field in [
                ('Email', g['email']),
                ('Phone', g['phone']),
              ]) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Text(field.$1, style: const TextStyle(color: muted)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: SelectableText(
                          recordText(field.$2, 'Not provided'),
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: line),
              ],
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => showFamilyOfficeDialog(
                  context,
                  FamilyOfficeReason.guardianUpdate,
                  submit: widget.submit,
                ),
                child: const Text('Request profile update'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final cols = box.maxWidth >= 1060
          ? 4
          : box.maxWidth >= 520
          ? 2
          : 1;
      final width = (box.maxWidth - 12 * (cols - 1)) / cols;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (var i = 0; i < _topics.length; i++)
                SizedBox(width: width, child: topicCard(i)),
            ],
          ),
          const SizedBox(height: 18),
          if (box.maxWidth >= 900)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: help()),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: account()),
              ],
            )
          else ...[
            help(),
            const SizedBox(height: 14),
            account(),
          ],
          const SizedBox(height: 18),
          FamilySection(
            title: 'Contact support',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 20,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      'School office',
                      style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                    for (final phone in familyOfficePhones)
                      OutlinedButton.icon(
                        onPressed: () => call(phone),
                        icon: const Icon(Icons.phone_outlined),
                        label: Text(phone),
                      ),
                    if (widget.hasChild)
                      OutlinedButton.icon(
                        onPressed: () => widget.onOpen(7),
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: const Text('Open Messages'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'For urgent school matters, call the office directly. Never share your password.',
                  style: TextStyle(color: muted),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}
