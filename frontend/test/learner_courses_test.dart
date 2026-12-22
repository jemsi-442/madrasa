import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mif_app/src/admin_theme.dart';
import 'package:mif_app/src/api_client.dart';
import 'package:mif_app/src/course_section_heading.dart';
import 'package:mif_app/src/learner_courses_page.dart';
import 'package:mif_app/src/learner_lesson_reader.dart';
import 'package:mif_app/src/lesson_media_viewer.dart';

class CoursesFixture {
  final paths = <String>[];
  final writes = <Map<String, dynamic>>[];
  int completed = 0;
  bool failLoad = false, failSave = false;
  Completer<dynamic>? pendingSave;
  String deliveryUrl = '/api/learner/assets/30/deliver?token=test';
  DateTime expires = DateTime.now().add(const Duration(minutes: 5));
  String deliveryStatus = 'READY';
  String kind = 'PDF';
  Map<String, dynamic> course(String id, String title, String access) => {
    'id': id,
    'title': title,
    'summary': 'Learn at your own pace.',
    'accessState': access,
    'subject': {'id': id, 'name': id == '1' ? 'Arabic' : 'Fiqh'},
    'primaryInstructor': {'fullName': 'Teacher A'},
    'progress': {
      'totalLessons': 2,
      'completedLessons': completed,
      'progressPercent': completed * 50,
    },
  };
  Map<String, dynamic> row(
    String id,
    String title,
    String access,
    int percent,
  ) => {
    'id': id,
    'title': title,
    'accessState': access,
    'estimatedMinutes': 10,
    'progress': {'progressPercent': percent},
  };
  Map<String, dynamic> asset(
    String id,
    String title,
    String access,
    bool ready,
  ) => {
    'id': id,
    'title': title,
    'accessState': access,
    'sourceReady': ready,
    'assetType': kind,
  };
  Future<dynamic> load(String path) async {
    paths.add(path);
    if (failLoad) throw ApiException('Could not load', 503);
    if (path.endsWith('/assets/30/open')) {
      return {
        'asset': {'title': 'Reading notes', 'downloadAllowed': false},
        'delivery': {
          'playerKind': kind,
          'status': deliveryStatus,
          'inlineUrl': deliveryUrl,
          'expiresAt': expires.toUtc().toIso8601String(),
        },
      };
    }
    if (path == '/api/learner/courses') {
      return [
        course('1', 'Arabic foundations', 'OPEN'),
        course('2', 'Practical fiqh', 'PAYWALL'),
      ];
    }
    if (path.contains('/courses/')) {
      return {
        'course': {
          ...course('1', 'Arabic foundations', 'PAYWALL'),
          'description': 'A published curriculum.',
          'modules': [
            {
              'id': '10',
              'title': 'First steps',
              'lessons': [
                row('20', 'Alphabet', 'OPEN', 100),
                row('21', 'Paid lesson', 'PAYWALL', 0),
                row('22', 'Reading words', 'PREVIEW', completed == 0 ? 0 : 100),
              ],
            },
          ],
        },
      };
    }
    if (path.contains('/lessons/')) {
      return {
        'lesson': {
          'id': '22',
          'title': 'Reading words',
          'course': {'title': 'Arabic foundations'},
          'contentText': 'Read these words aloud.',
          'progress': {'progressPercent': completed == 0 ? 0 : 100},
          'assets': [
            asset('30', 'Reading notes', 'OPEN', true),
            asset('31', 'Private notes', 'PAYWALL', true),
            asset('32', 'Upcoming worksheet', 'OPEN', false),
          ],
        },
      };
    }
    throw StateError('Unexpected path: $path');
  }

  Future<dynamic> submit(String path, Map<String, dynamic> body) async {
    writes.add({'path': path, 'body': body});
    if (failSave) throw ApiException('Access has expired', 403);
    if (pendingSave != null) await pendingSave!.future;
    completed = 1;
    return {'progressPercent': 100};
  }

  Widget page({LessonMediaBuilder? builder}) => LearnerCoursesPage(
    load: load,
    submit: submit,
    apiBaseUrl: 'https://school.test',
    surfaceBuilder:
        builder ?? (delivery, ready, failed) => Text('Inline ${delivery.kind}'),
  );
  Widget reader({LessonMediaBuilder? builder}) => LearnerLessonReader(
    id: '22',
    load: load,
    submit: submit,
    apiBaseUrl: 'https://school.test',
    surfaceBuilder:
        builder ?? (delivery, ready, failed) => Text('Inline ${delivery.kind}'),
  );
}

Future<void> host(
  WidgetTester tester,
  Widget child, {
  double width = 1440,
}) async {
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: adminTheme(ThemeData()),
      home: child is LearnerLessonReader
          ? child
          : Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: child,
              ),
            ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String label) async {
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  for (final locked in [false, true]) {
    testWidgets(
      'automatic course entry respects unavailable catalogue $locked',
      (tester) async {
        final data = CoursesFixture();
        await host(
          tester,
          LearnerCoursesPage(
            embeddedCourses: true,
            load: (path) async {
              data.paths.add(path);
              if (path == '/api/learner/courses') {
                return locked
                    ? [data.course('1', 'Restricted course', 'LOCKED')]
                    : [];
              }
              throw StateError('An unavailable course must not open');
            },
            submit: data.submit,
            apiBaseUrl: 'https://school.test',
          ),
        );
        expect(data.paths, ['/api/learner/courses']);
        expect(find.text('Try media player'), findsNothing);
        expect(data.writes, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final width in [390.0, 1440.0]) {
    testWidgets('My courses opens lesson inside workspace at $width', (
      tester,
    ) async {
      final data = CoursesFixture()..kind = 'VIDEO';
      final courseChanges = <bool>[];
      await host(
        tester,
        LearnerCoursesPage(
          embeddedCourses: true,
          onCourseOpenChanged: courseChanges.add,
          load: (path) async {
            final result = await data.load(path);
            if (path.contains('/lessons/')) {
              result['lesson']['assets'][0]['assetType'] = 'VIDEO';
            }
            return result;
          },
          submit: data.submit,
          apiBaseUrl: 'https://school.test',
          surfaceBuilder: (_, ready, failed) =>
              const Text('Course video surface'),
        ),
        width: width,
      );
      await tester.pumpAndSettle();
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.text('Course curriculum'), findsNothing);
      expect(find.text('Course video surface'), findsOneWidget);
      expect(data.paths, contains('/api/learner/lessons/22'));
      expect(data.paths, contains('/api/learner/assets/30/open'));
      expect(data.paths, isNot(contains('/api/learner/lessons/21')));
      expect(data.writes, isEmpty);
      expect(find.text('Lesson resources'), findsOneWidget);
      for (final title in [
        'Lesson resources',
        'Lesson notes',
        'Course contents',
        'About this course',
      ]) {
        expect(
          find.widgetWithText(CourseSectionHeading, title),
          findsOneWidget,
        );
      }
      final heading = tester.widget<Text>(
        find.byKey(const ValueKey('workspace-course-title')),
      );
      expect(heading.style?.fontSize, width < 600 ? 24 : 30);
      expect(
        tester.getSize(find.byKey(const ValueKey('workspace-course-icon'))),
        width < 600 ? const Size(48, 48) : const Size(64, 64),
      );
      final tabs = find.byKey(const ValueKey('course-tab-Lessons'));
      expect(tester.getSize(tabs).height, greaterThanOrEqualTo(48));
      final completionAction = find.byKey(
        const ValueKey('lesson-completion-action'),
      );
      expect(tester.getSize(completionAction).height, greaterThanOrEqualTo(48));
      if (width < 600) {
        expect(tester.getSize(completionAction).width, greaterThan(280));
      } else {
        expect(
          tester.getTopLeft(completionAction).dx,
          greaterThan(
            tester
                .getCenter(find.byKey(const ValueKey('lesson-media-stage')))
                .dx,
          ),
        );
      }
      expect(
        tester.getSize(find.byKey(const ValueKey('lesson-media-stage'))).height,
        lessThanOrEqualTo(1400 * .48),
      );
      expect(
        tester
            .getTopLeft(find.byKey(const ValueKey('workspace-lesson-title')))
            .dy,
        lessThan(tester.getTopLeft(find.text('Course video surface')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Lesson resources')).dy,
        greaterThan(
          tester
              .getBottomLeft(find.byKey(const ValueKey('lesson-media-stage')))
              .dy,
        ),
      );
      final videoRequests = data.paths
          .where((p) => p.endsWith('/assets/30/open'))
          .length;
      for (final tab in ['Resources', 'About', 'Lessons']) {
        final target = find.byKey(ValueKey('course-tab-$tab'));
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(find.text('Course video surface'), findsOneWidget);
      }
      expect(
        data.paths.where((p) => p.endsWith('/assets/30/open')).length,
        videoRequests,
      );
      expect(data.writes, isEmpty);
      expect(
        find.text('Opening media does not mark the lesson complete.'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tap(tester, 'My courses');
      expect(courseChanges, [true, false]);
      expect(find.text('View lessons'), findsWidgets);
      expect(
        find.widgetWithText(CourseSectionHeading, 'My Subjects & Courses'),
        findsOneWidget,
      );
      final cards = [
        for (final id in ['1', '2'])
          tester.getRect(find.byKey(ValueKey('course-card-$id'))),
      ];
      if (width < 660) {
        expect(cards.last.top, greaterThan(cards.first.bottom));
      } else {
        expect(cards.first.bottom, cards.last.bottom);
        final buttons = find.text('View lessons');
        expect(
          tester.getBottomLeft(buttons.first).dy,
          tester.getBottomLeft(buttons.last).dy,
        );
      }
      expect(find.text('Course video surface'), findsNothing);
      expect(find.byType(Scaffold), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('search, subject and access filters work in grid and list', (
    tester,
  ) async {
    final data = CoursesFixture();
    await host(tester, data.page());
    expect(find.text('Arabic foundations'), findsOneWidget);
    expect(find.text('Practical fiqh'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'arabic');
    await tester.pumpAndSettle();
    expect(find.text('Practical fiqh'), findsNothing);
    await tap(tester, 'List');
    expect(find.byType(DataTable), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'unknown');
    await tester.pumpAndSettle();
    expect(find.text('No courses match these filters.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tap(tester, 'All subjects');
    await tap(tester, 'Fiqh');
    expect(find.text('Arabic foundations'), findsNothing);
    expect(find.text('Practical fiqh'), findsOneWidget);
    await tap(tester, 'All courses');
    await tap(tester, 'Available / preview');
    expect(find.text('No courses match these filters.'), findsOneWidget);
    expect(data.writes, isEmpty);
  });

  testWidgets('course load retries without replacing errors with empty data', (
    tester,
  ) async {
    final data = CoursesFixture()..failLoad = true;
    await host(tester, data.page());
    expect(find.text('Try again'), findsOneWidget);
    data.failLoad = false;
    await tap(tester, 'Try again');
    expect(find.text('Arabic foundations'), findsOneWidget);
  });

  testWidgets('empty catalogue shows honest empty state', (tester) async {
    await host(
      tester,
      LearnerCoursesPage(
        load: (_) async => [],
        submit: (_, _) async => null,
        apiBaseUrl: 'https://school.test',
      ),
    );
    expect(
      find.text('No courses have been published for your programme yet.'),
      findsOneWidget,
    );
    expect(find.text('View lessons'), findsNothing);
  });

  for (final width in [320.0, 390.0, 1440.0]) {
    testWidgets('curriculum and completion refresh at width $width', (
      tester,
    ) async {
      final data = CoursesFixture();
      await host(tester, data.page(), width: width);
      await tap(tester, 'View lessons');
      final locked = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Locked'),
      );
      expect(locked.onPressed, isNull);
      await tap(tester, 'Continue learning');
      expect(data.paths.last, '/api/learner/lessons/22');
      expect(find.text('Read these words aloud.'), findsOneWidget);
      await tap(tester, 'Mark complete');
      expect(data.writes.single, {
        'path': '/api/learner/lessons/22/progress',
        'body': {'progressPercent': 100, 'markCompleted': true},
      });
      expect(find.text('Lesson completed'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to course'));
      await tester.pumpAndSettle();
      expect(find.text('Continue learning'), findsNothing);
      await tester.tap(find.byTooltip('Back to courses'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2 lessons complete'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('completion prevents duplicate writes, failure permits retry', (
    tester,
  ) async {
    final data = CoursesFixture()..failSave = true;
    await host(tester, data.reader());
    await tap(tester, 'Mark complete');
    expect(find.text('Access has expired'), findsOneWidget);
    expect(find.text('0% recorded'), findsOneWidget);
    data.failSave = false;
    data.pendingSave = Completer<dynamic>();
    await tester.tap(find.text('Mark complete'));
    await tester.pump();
    await tester.tap(find.text('Saving...'));
    await tester.pump();
    expect(data.writes.length, 2);
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (w) => w is IconButton && w.tooltip == 'Back to course',
            ),
          )
          .onPressed,
      isNull,
    );
    data.pendingSave!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Lesson completed'), findsOneWidget);
  });

  testWidgets('lesson loading errors can be retried', (tester) async {
    final data = CoursesFixture()..failLoad = true;
    await host(tester, data.reader());
    data.failLoad = false;
    await tap(tester, 'Try again');
    expect(find.text('Read these words aloud.'), findsOneWidget);
  });

  testWidgets(
    'resources authorize afresh and stay in the app without saving progress',
    (tester) async {
      final data = CoursesFixture();
      await host(tester, data.reader());
      for (final label in ['Access required', 'Not connected']) {
        final button = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((w) => w is FilledButton),
        );
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
      }
      await tap(tester, 'Open PDF');
      expect(data.paths.last, '/api/learner/assets/30/open');
      expect(find.text('Inline PDF'), findsOneWidget);
      expect(find.text('Open in browser'), findsNothing);
      expect(data.writes, isEmpty);
      await tester.ensureVisible(
        find.byKey(const ValueKey('return-to-lesson-text')),
      );
      await tester.tap(find.byKey(const ValueKey('return-to-lesson-text')));
      await tester.pumpAndSettle();
      await tap(tester, 'Open PDF');
      expect(data.paths.where((p) => p.endsWith('/30/open')).length, 2);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final kind in ['IMAGE', 'TEXT', 'AUDIO', 'VIDEO']) {
    testWidgets('$kind opens within the lesson', (tester) async {
      final data = CoursesFixture()..kind = kind;
      await host(tester, data.reader());
      await tap(tester, switch (kind) {
        'TEXT' => 'Read text',
        'AUDIO' => 'Listen to audio',
        'VIDEO' => 'Watch video',
        'IMAGE' => 'View image',
        _ => 'View resource',
      });
      expect(find.text('Inline $kind'), findsOneWidget);
      expect(find.text('Open in browser'), findsNothing);
      expect(data.writes, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('expired resource links cannot mount the viewer', (tester) async {
    final data = CoursesFixture()..expires = DateTime(2000);
    await host(tester, data.reader());
    await tap(tester, 'Open PDF');
    expect(find.text('Inline PDF'), findsNothing);
    expect(find.textContaining('expired'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'unsafe delivery and pending sources stay unavailable with in-app retry',
    (tester) async {
      final data = CoursesFixture()..deliveryUrl = 'javascript:alert(1)';
      await host(tester, data.reader());
      await tap(tester, 'Open PDF');
      expect(
        find.textContaining('not a signed school resource'),
        findsOneWidget,
      );
      data.deliveryStatus = 'PENDING_SOURCE';
      await tap(tester, 'Reload resource');
      expect(find.textContaining('not connected yet'), findsOneWidget);
      expect(find.text('Inline PDF'), findsNothing);
      expect(data.writes, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
