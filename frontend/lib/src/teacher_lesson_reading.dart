import 'package:flutter/material.dart';
import 'design_tokens.dart';
import 'section_heading_band.dart';

/// Written content stays separate from media and teaching records.
class TeacherLessonReading extends StatelessWidget {
  const TeacherLessonReading({
    super.key,
    required this.text,
    this.summary = '',
  });

  final String text;
  final String summary;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 18 : 24),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFFFF8E9), Color(0xFFFFFDF8)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFECE2CD)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeadingBand('Lesson notes'),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (summary.trim().isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7E6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      summary,
                      style: const TextStyle(
                        fontSize: 17,
                        height: 1.6,
                        color: AfaqDesign.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                ],
                if (text.trim().isNotEmpty)
                  SelectableText(
                    text,
                    style: const TextStyle(
                      fontSize: 17,
                      height: 1.8,
                      color: AfaqDesign.ink,
                    ),
                  )
                else
                  const Text(
                    'No written lesson content has been added yet.',
                    style: TextStyle(fontSize: 16, height: 1.6),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
