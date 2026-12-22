import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mif_app/src/learner_progress_page.dart';
import 'package:mif_app/src/course_section_heading.dart';
import 'lesson_media_flow_test.dart' show host, tap;

void main() {
  final rows = [
    {
      'progressPercent': 100,
      'completedAt': '2026-01-01T00:00:00Z',
      'course': {'id': '1', 'title': 'Sample course'},
      'lesson': {'id': '11', 'title': 'Finished practice'},
    },
    {
      'progressPercent': 30,
      'course': {'id': '2', 'title': 'Second course'},
      'lesson': {'id': '12', 'title': 'Ongoing practice'},
    },
  ];
  for (final width in [390.0, 1024.0, 1440.0]) {
    testWidgets('tracker filters and rechecks lesson access at $width', (
      t,
    ) async {
      final paths = <String>[];
      final writes = <String>[];
      await host(
        t,
        LearnerProgressPage(
          apiBaseUrl: 'https://school.test',
          onBrowse: () {},
          submit: (path, body) async {
            writes.add(path);
            return {};
          },
          load: (path) async {
            paths.add(path);
            if (path == '/api/learner/progress') return {'items': rows};
            throw Exception('Access removed');
          },
        ),
        width: width,
      );
      expect(find.text('Finished practice'), findsOneWidget);
      expect(find.text('Ongoing practice'), findsOneWidget);
      for (final title in ['My progress', 'Recorded lesson progress']) {
        expect(
          find.widgetWithText(CourseSectionHeading, title),
          findsOneWidget,
        );
      }
      final cards = [
        for (final label in ['Tracked lessons', 'Completed', 'In progress'])
          t.getRect(find.byKey(ValueKey('summary-$label'))),
      ];
      if (width >= 1024) {
        expect(cards.last.top, cards.first.top);
        expect(cards.last.bottom, cards.first.bottom);
        expect(cards.last.width, closeTo(cards.first.width, 1));
      } else {
        expect(cards.last.top, greaterThan(cards.first.bottom));
        expect(cards.last.left, cards.first.left);
        expect(cards.first.height, lessThan(80));
      }
      expect(
        find.ancestor(
          of: find.text('Continue lesson'),
          matching: find.byWidgetPredicate((w) => w is FilledButton),
        ),
        findsOneWidget,
      );
      expect(
        find.ancestor(
          of: find.text('Review lesson'),
          matching: find.byWidgetPredicate((w) => w is TextButton),
        ),
        findsOneWidget,
      );
      await tap(t, find.widgetWithText(ChoiceChip, 'In progress  1'));
      expect(find.text('Finished practice'), findsNothing);
      expect(find.text('Ongoing practice'), findsOneWidget);
      await tap(t, find.text('Continue lesson'));
      expect(paths, contains('/api/learner/lessons/12'));
      expect(
        find.text('We could not load this page. Please try again.'),
        findsOneWidget,
      );
      expect(writes, isEmpty);
      await tap(t, find.byTooltip('Back to my progress'));
      expect(paths.where((path) => path == '/api/learner/progress').length, 2);
      expect(find.text('Finished practice'), findsNothing);
      await t.enterText(find.byType(TextField), 'missing');
      await t.pumpAndSettle();
      expect(find.text('No lessons match these filters.'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'All  0'), findsOneWidget);
      await tap(t, find.byTooltip('Clear search'));
      expect(find.text('Finished practice'), findsNothing);
      expect(find.text('Ongoing practice'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'All  2'), findsOneWidget);
      await tap(t, find.text('Clear filters'));
      expect(find.text('Finished practice'), findsOneWidget);
      expect(find.text('Ongoing practice'), findsOneWidget);
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(find.text('Clear filters'), findsNothing);
      expect(writes, isEmpty);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets(
    'continue prepares only the available video and returns to progress',
    (t) async {
      final paths = <String>[];
      await host(
        t,
        LearnerProgressPage(
          apiBaseUrl: 'https://school.test',
          onBrowse: () {},
          submit: (_, _) async =>
              throw StateError('Viewing must not write progress'),
          load: (path) async {
            paths.add(path);
            if (path == '/api/learner/progress') return {'items': rows};
            if (path == '/api/learner/lessons/12') {
              return {
                'lesson': {
                  'id': '12',
                  'title': 'Practice video',
                  'assets': [
                    {
                      'id': 'locked',
                      'assetType': 'VIDEO',
                      'accessState': 'PAYWALL',
                      'sourceReady': true,
                    },
                    {
                      'id': 'ready',
                      'assetType': 'VIDEO',
                      'accessState': 'OPEN',
                      'sourceReady': true,
                    },
                  ],
                },
              };
            }
            // Delivery still has the final say, independently of the lesson listing.
            throw StateError('Delivery unavailable');
          },
        ),
      );
      await tap(t, find.text('Continue lesson'));
      expect(paths, [
        '/api/learner/progress',
        '/api/learner/lessons/12',
        '/api/learner/assets/ready/open',
      ]);
      expect(find.text('Needs attention'), findsOneWidget);
      await tap(t, find.byTooltip('Back to my progress'));
      expect(paths.last, '/api/learner/progress');
      expect(find.text('Ongoing practice'), findsOneWidget);
    },
  );
  testWidgets('course counts and search reset preserve selected course', (
    t,
  ) async {
    await host(
      t,
      LearnerProgressPage(
        load: (_) async => {'items': rows},
        submit: (_, _) async => throw StateError('Unexpected write'),
        apiBaseUrl: 'https://school.test',
        onBrowse: () {},
      ),
      width: 1440,
    );
    await tap(t, find.text('All courses'));
    await tap(t, find.text('Sample course').last);
    expect(find.widgetWithText(ChoiceChip, 'All  1'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Completed  1'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'In progress  0'), findsOneWidget);
    expect(find.text('Ongoing practice'), findsNothing);
    await t.enterText(find.byType(TextField), 'missing');
    await t.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'All  0'), findsOneWidget);
    await tap(t, find.byTooltip('Clear search'));
    expect(find.text('Finished practice'), findsOneWidget);
    expect(find.text('Ongoing practice'), findsNothing);
    await tap(t, find.text('Clear filters'));
    expect(find.text('Ongoing practice'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets('long lesson titles wrap without squeezing desktop actions', (
    t,
  ) async {
    const title =
        'Synthetic practice lesson with a longer title for checking readable table layout';
    await host(
      t,
      LearnerProgressPage(
        load: (_) async => {
          'items': [
            {
              ...rows.last,
              'lesson': {'id': '12', 'title': title},
            },
          ],
        },
        submit: (_, _) async => throw StateError('Unexpected write'),
        apiBaseUrl: 'https://school.test',
        onBrowse: () {},
      ),
      width: 1024,
    );
    expect(find.text(title), findsOneWidget);
    expect(find.byType(Table), findsOneWidget);
    expect(
      t
          .getSize(
            find.ancestor(
              of: find.text('Continue lesson'),
              matching: find.byWidgetPredicate((w) => w is FilledButton),
            ),
          )
          .height,
      greaterThanOrEqualTo(44),
    );
    expect(t.takeException(), isNull);
  });
  testWidgets('empty tracker offers courses without inventing progress', (
    t,
  ) async {
    var browsed = false;
    var quranOpened = false;
    var assessmentsOpened = false;
    await host(
      t,
      LearnerProgressPage(
        load: (_) async => {'items': []},
        submit: (_, _) async => throw StateError('Unexpected write'),
        apiBaseUrl: 'https://school.test',
        onBrowse: () => browsed = true,
        onQuran: () => quranOpened = true,
        onAssessments: () => assessmentsOpened = true,
      ),
      width: 390,
      scale: 2,
    );
    expect(find.text('No lesson progress recorded yet.'), findsOneWidget);
    await tap(t, find.text("Qur'an learning"));
    await tap(t, find.text('Teacher assessments'));
    expect(quranOpened, isTrue);
    expect(assessmentsOpened, isTrue);
    await tap(t, find.text('Browse courses'));
    expect(browsed, isTrue);
    expect(t.takeException(), isNull);
  });
  testWidgets('pagination and search reset work on desktop', (t) async {
    await host(
      t,
      LearnerProgressPage(
        load: (_) async => {
          'items': List.generate(
            12,
            (i) => {
              'progressPercent': 20,
              'course': {'id': '1', 'title': 'Synthetic course'},
              'lesson': {'id': '$i', 'title': 'Practice $i'},
            },
          ),
        },
        submit: (_, _) async => throw StateError('Unexpected write'),
        apiBaseUrl: 'https://school.test',
        onBrowse: () {},
      ),
      width: 1440,
    );
    expect(find.byType(Table), findsOneWidget);
    expect(find.text('Practice 0'), findsOneWidget);
    expect(find.text('Practice 5'), findsNothing);
    await tap(t, find.text('Next'));
    expect(find.text('Practice 5'), findsOneWidget);
    expect(find.text('Showing 6-10 of 12 lessons'), findsOneWidget);
    await tap(t, find.widgetWithText(OutlinedButton, '3'));
    expect(find.text('Showing 11-12 of 12 lessons'), findsOneWidget);
    expect(find.text('Practice 10'), findsOneWidget);
    await tap(t, find.widgetWithText(OutlinedButton, '1'));
    expect(find.text('Practice 0'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Practice 11');
    await t.pumpAndSettle();
    expect(
      find
          .text('Practice 11', findRichText: false)
          .evaluate()
          .where((element) => element.widget is Text),
      hasLength(1),
    );
    expect(find.text('Showing 1-1 of 1 lessons'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
