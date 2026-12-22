import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mif_app/src/course_section_heading.dart';
import 'package:mif_app/src/learner_updates_page.dart';
import 'lesson_media_flow_test.dart' show host, tap;

void main() {
  const notices = [
    {
      'id': 'new',
      'title': 'Practice timetable',
      'message': 'Bring your notebook.\nMeet in the library.',
      'branch': {'name': 'Sample Campus'},
      'publishAt': '2026-04-20T11:00:00Z',
    },
    {
      'id': 'old',
      'title': 'School reading day',
      'message': 'Choose a book to read.',
      'branch': null,
      'publishAt': '2026-04-10T11:00:00Z',
    },
  ];
  for (final (width, scale) in [(320.0, 2.0), (1280.0, 1.0)]) {
    testWidgets('student reads and searches published notices at $width', (
      t,
    ) async {
      await host(
        t,
        const LearnerUpdatesPage(notices: notices),
        width: width,
        scale: scale,
      );
      expect(
        find.widgetWithText(CourseSectionHeading, 'My updates'),
        findsOneWidget,
      );
      expect(find.text('Campus: Sample Campus'), findsOneWidget);
      expect(find.text('School-wide'), findsOneWidget);
      expect(find.text('Published: 20 Apr 2026'), findsOneWidget);
      expect(
        t.getTopLeft(find.text('Practice timetable')).dy,
        lessThan(t.getTopLeft(find.text('School reading day')).dy),
      );
      await t.enterText(find.byType(TextField), '  NOTEBOOK  ');
      await t.pumpAndSettle();
      expect(find.text('1 of 2 updates'), findsOneWidget);
      expect(find.text('School reading day'), findsNothing);
      expect(
        find.text('Bring your notebook.\nMeet in the library.'),
        findsOneWidget,
      );
      await t.enterText(find.byType(TextField), 'missing');
      await t.pumpAndSettle();
      expect(find.text('No updates match your search.'), findsOneWidget);
      await tap(t, find.byTooltip('Clear search'));
      expect(find.text('2 updates'), findsOneWidget);
      expect(find.text('School reading day'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('empty noticeboard is not a failed search', (t) async {
    await host(t, const LearnerUpdatesPage(notices: []));
    expect(
      find.text('No school updates have been published for you yet.'),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsNothing);
  });
}
