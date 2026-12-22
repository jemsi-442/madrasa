import 'package:flutter/material.dart';
import 'admin_forms.dart' show shortDate;
import 'dashboard_components.dart';
import 'foundation_ui.dart';
import 'parent_section.dart';

class ParentSchoolUpdates extends StatefulWidget {
  const ParentSchoolUpdates({
    super.key,
    required this.notices,
    required this.childName,
    required this.onOpen,
  });
  final List<Map<String, dynamic>> notices;
  final String? childName;
  final ValueChanged<int> onOpen;

  @override
  State<ParentSchoolUpdates> createState() => _ParentSchoolUpdatesState();
}

class _ParentSchoolUpdatesState extends State<ParentSchoolUpdates> {
  final search = TextEditingController();
  bool newestFirst = true;
  String query = '';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void clearSearch() {
    search.clear();
    setState(() => query = '');
  }

  @override
  Widget build(BuildContext context) {
    // The parent API supplies family-visible notices in descending publication order.
    final notices = widget.notices;
    final ordered = newestFirst ? notices : notices.reversed;
    final matches = ordered
        .where(
          (n) => '${n['title']} ${n['message']}'.toLowerCase().contains(query),
        )
        .toList();
    final metrics = [
      (
        'Available updates',
        '${notices.length}',
        'Visible to your family',
        Icons.campaign_outlined,
        blue,
      ),
      (
        'Latest update',
        notices.isEmpty ? '—' : shortDate(notices.first['publishAt']),
        'Most recent announcement',
        Icons.calendar_month_outlined,
        forest,
      ),
      (
        'Selected child',
        widget.childName ?? 'No linked child',
        'Current viewing context',
        Icons.people_outline,
        lavender,
      ),
    ];
    final list = FamilySection(
      title: 'Latest updates',
      action: Chip(
        label: Text('${notices.length}'),
        visualDensity: VisualDensity.compact,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final field = TextField(
                controller: search,
                decoration: InputDecoration(
                  hintText: 'Search updates...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: clearSearch,
                          icon: const Icon(Icons.close),
                        ),
                ),
                onChanged: (value) =>
                    setState(() => query = value.trim().toLowerCase()),
              );
              final sort = DropdownButtonFormField<bool>(
                initialValue: newestFirst,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Sort updates'),
                items: const [
                  DropdownMenuItem(value: true, child: Text('Newest first')),
                  DropdownMenuItem(value: false, child: Text('Oldest first')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => newestFirst = v);
                },
              );
              if (box.maxWidth < 440) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [field, const SizedBox(height: 10), sort],
                );
              }
              return Row(
                children: [
                  Expanded(child: field),
                  const SizedBox(width: 14),
                  SizedBox(width: 168, child: sort),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          if (matches.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: [
                  Icon(
                    notices.isEmpty
                        ? Icons.campaign_outlined
                        : Icons.search_off,
                    color: muted,
                    size: 36,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    notices.isEmpty
                        ? 'No published notices for your family.'
                        : 'No updates match your search.',
                    textAlign: TextAlign.center,
                  ),
                  if (notices.isNotEmpty)
                    TextButton(
                      onPressed: clearSearch,
                      child: const Text('Show all updates'),
                    ),
                ],
              ),
            )
          else
            for (final n in matches)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _NoticeCard(n),
              ),
          const Divider(color: line),
          Text(
            'Showing ${matches.length}${query.isEmpty ? '' : ' of ${notices.length}'} ${(query.isEmpty ? matches.length : notices.length) == 1 ? 'update' : 'updates'}',
            style: const TextStyle(color: muted),
          ),
        ],
      ),
    );
    final links = FamilySection(
      title: 'Quick links',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final link in [
            if (widget.childName != null)
              (
                7,
                'Messages',
                'Contact your madrasa',
                Icons.chat_bubble_outline,
                gold,
              ),
            (
              1,
              'My Children',
              "View your child's information",
              Icons.people_outline,
              forest,
            ),
            (
              6,
              'Support',
              'Get help with Afaq',
              Icons.headset_mic_outlined,
              lavender,
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: link.$5.withValues(alpha: .06),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: link.$5.withValues(alpha: .24)),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  leading: Icon(link.$4, size: 30, color: link.$5),
                  title: Text(
                    link.$2,
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(link.$3),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => widget.onOpen(link.$1),
                ),
              ),
            ),
          const Divider(color: line),
          Text(
            widget.childName == null
                ? 'Questions about an update? Contact the school office through Support.'
                : 'Questions about an update? Use Messages.',
            style: const TextStyle(color: muted),
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth >= 760 ? 3 : 1;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 14,
              runSpacing: 12,
              children: [
                for (final m in metrics)
                  SizedBox(
                    width: (box.maxWidth - (columns - 1) * 14) / columns,
                    child: DashboardMetric(
                      label: m.$1,
                      value: m.$2,
                      note: m.$3,
                      icon: m.$4,
                      accent: m.$5,
                      labelFirst: true,
                      dense: true,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            if (box.maxWidth >= 900)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: list),
                  const SizedBox(width: 16),
                  Expanded(flex: 4, child: links),
                ],
              )
            else ...[
              list,
              const SizedBox(height: 16),
              links,
            ],
          ],
        );
      },
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard(this.notice);
  final Map<String, dynamic> notice;
  @override
  Widget build(BuildContext context) {
    final audience = switch (notice['audience']) {
      'PARENTS' => 'Parents',
      'ALL' => 'School-wide',
      _ => null,
    };
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: blue.withValues(alpha: .1),
                child: const Icon(Icons.campaign_outlined, color: blue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          recordText(notice['title']),
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: ink,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        if (audience != null)
                          Chip(
                            label: Text(audience),
                            backgroundColor: gold.withValues(alpha: .11),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      shortDate(notice['publishAt']),
                      style: const TextStyle(color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SelectableText(
            recordText(notice['message']),
            style: const TextStyle(color: ink, fontSize: 16, height: 1.55),
          ),
        ],
      ),
    );
  }
}
