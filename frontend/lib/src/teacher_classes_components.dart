import 'package:flutter/material.dart';
import 'design_tokens.dart';
import 'foundation_ui.dart';
import 'section_heading_band.dart';
import 'teacher_ui.dart';

class TeacherDaySchedule extends StatefulWidget {
  const TeacherDaySchedule({
    super.key,
    required this.slots,
    required this.buildEntry,
  });
  final List<Map<String, dynamic>> slots;
  final Widget Function(Map<String, dynamic>) buildEntry;

  @override
  State<TeacherDaySchedule> createState() => _TeacherDayScheduleState();
}

class _TeacherDayScheduleState extends State<TeacherDaySchedule> {
  late int day = DateTime.now().toUtc().add(const Duration(hours: 3)).weekday;

  @override
  Widget build(BuildContext context) {
    final periods = widget.slots.where((s) => s['weekday'] == day).toList()
      ..sort((a, b) => '${a['startsAt']}'.compareTo('${b['startsAt']}'));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<int>(
          initialValue: day,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Day of the week'),
          items: [
            for (final (i, name) in teachingDays.indexed)
              DropdownMenuItem(value: i + 1, child: Text(name)),
          ],
          onChanged: (value) {
            if (value != null) setState(() => day = value);
          },
        ),
        const SizedBox(height: 16),
        if (periods.isEmpty)
          Text('No periods scheduled for ${teachingDays[day - 1]}.')
        else
          for (final period in periods) widget.buildEntry(period),
      ],
    );
  }
}

class TeacherScheduleEntry extends StatelessWidget {
  const TeacherScheduleEntry({
    super.key,
    required this.className,
    required this.subject,
    required this.time,
    required this.room,
    required this.onOpen,
  });

  final String className, subject, time, room;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              className,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AfaqDesign.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(subject, style: const TextStyle(fontSize: 13, height: 1.4)),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Divider(height: 1),
            ),
            Text(
              time,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            if (room.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.place_outlined, size: 16),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(room, style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class TeacherClassQuickActions extends StatelessWidget {
  const TeacherClassQuickActions({super.key, required this.onOpen});
  final TeacherNavigate onOpen;

  @override
  Widget build(BuildContext context) => SurfacePanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeadingBand('Quick actions'),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 1100
                ? 4
                : constraints.maxWidth >= 600
                ? 2
                : 1;
            final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final (label, icon, page, color) in [
                  (
                    'Record attendance',
                    Icons.calendar_month_outlined,
                    4,
                    AfaqDesign.blue,
                  ),
                  (
                    'Manage my courses',
                    Icons.menu_book_outlined,
                    5,
                    AfaqDesign.actionGold,
                  ),
                  (
                    'View curriculum',
                    Icons.layers_outlined,
                    10,
                    AfaqDesign.green,
                  ),
                  (
                    'Class reports',
                    Icons.bar_chart_outlined,
                    9,
                    AfaqDesign.actionGold,
                  ),
                ])
                  SizedBox(
                    width: width,
                    child: Material(
                      color: color.withValues(alpha: .07),
                      borderRadius: BorderRadius.circular(12),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        leading: Icon(icon, color: color),
                        title: Text(
                          label,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right, size: 20),
                        onTap: () => onOpen(page),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}
