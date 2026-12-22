import 'dart:async';
import 'package:flutter/material.dart';
import 'package:mif_app/src/section_heading_band.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mif_app/src/admin_theme.dart';
import 'package:mif_app/src/api_client.dart';
import 'package:mif_app/src/student_reports_page.dart';
import 'package:mif_app/src/parent_reports.dart';
import 'package:mif_app/src/report_preview.dart';
import 'package:mif_app/src/workspace.dart';

Map<String, dynamic> snapshot() => {
  'school': 'Kibada Madrasa',
  'period': {
    'name': 'September 2026',
    'startsOn': '2026-09-01',
    'endsOn': '2026-09-20',
  },
  'student': {'id': '4', 'fullName': 'Amina Hassan', 'admissionNo': 'AFQ-001'},
  'className': 'Level 1A',
  'teacher': 'Ustadh Ahmad',
  'feedback': 'Keep revising at home.',
  'assessments': [
    {
      'releaseId': '7',
      'subject': 'Fiqh',
      'title': 'Wudu practical',
      'date': '2026-09-10',
      'score': 8,
      'maxScore': 10,
      'feedback': 'Correct sequence',
    },
  ],
  'attendance': {
    'present': 10,
    'late': 1,
    'absent': 1,
    'excused': 1,
    'recorded': 13,
    'rate': 91.67,
  },
  'quran': {
    'sessions': 4,
    'memorisedAyahs': 10,
    'reading': 1,
    'revision': 1,
    'tajweed': 0,
  },
  'policy': 'Learning summary, not a weighted term grade or class rank.',
};

class Fixture {
  final loads = <String>[];
  final writes = <(String, Map<String, dynamic>)>[];
  bool fail = false;
  Completer<dynamic>? waiting;
  Map<String, dynamic> row = {
    'id': '1',
    'revision': 1,
    'status': 'DRAFT',
    'sourcesCurrent': true,
    'feedback': 'Keep revising at home.',
    'period': {'name': 'September 2026'},
    'student': {'fullName': 'Amina Hassan', 'admissionNo': 'AFQ-001'},
    'class': {'name': 'Level 1A'},
    'draft': snapshot(),
    'releases': <dynamic>[],
  };
  Future<dynamic> load(String path) async {
    loads.add(path);
    if (path.endsWith('/options')) {
      return {
        'classes': [
          {'id': '2', 'name': 'Level 1A'},
        ],
        'periods': [
          {'id': '3', 'name': 'September 2026'},
        ],
      };
    }
    if (path.contains('?')) {
      return {
        'items': [row],
        'meta': {'totalItems': 21},
        'stats': [
          {'status': row['status'], '_count': 21},
        ],
      };
    }
    return row;
  }

  Future<dynamic> submit(String path, Map<String, dynamic> body) async {
    writes.add((path, Map.of(body)));
    if (waiting != null) return waiting!.future;
    if (fail) throw const ApiException('Offline', 0);
    row = {
      ...row,
      'revision': (row['revision'] as int) + 1,
      'sourcesCurrent': true,
      if (body.containsKey('feedback')) 'feedback': body['feedback'],
      if (body.containsKey('feedback'))
        'draft': {...snapshot(), 'feedback': body['feedback']},
      if (body.containsKey('action'))
        'status': switch (body['action']) {
          'submit' => 'SUBMITTED',
          'publish' => 'PUBLISHED',
          _ => 'DRAFT',
        },
    };
    return row;
  }
}

Widget shell(Widget child) => MaterialApp(
  theme: adminTheme(ThemeData()),
  home: Scaffold(
    body: SingleChildScrollView(
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    ),
  ),
);
Widget host(Fixture f, {bool admin = false}) =>
    shell(StudentReportsPage(load: f.load, submit: f.submit, admin: admin));
void screen(WidgetTester t, double width) {
  t.view.physicalSize = Size(width, 1100);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

Future<void> click(WidgetTester t, String text) async {
  final f = find.text(text).last;
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> open(WidgetTester t, Fixture f, {bool admin = false}) async {
  await t.pumpWidget(host(f, admin: admin));
  await t.pumpAndSettle();
  await click(t, 'Preview');
}

Future<void> feedback(WidgetTester t, String text) async {
  final f = find.widgetWithText(TextField, 'Parent-facing teacher feedback');
  await t.ensureVisible(f);
  await t.enterText(f, text);
  await t.pump();
}

void main() {
  for (final layout in [
    (390.0, 1.0, true),
    (840.0, 1.5, true),
    (1440.0, 1.0, false),
  ]) {
    testWidgets(
      'published marks and complete comments stay together at ${layout.$1} with scale ${layout.$2}',
      (t) async {
        screen(t, layout.$1);
        t.platformDispatcher.textScaleFactorTestValue = layout.$2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final comment = List.filled(
          20,
          'Synthetic feedback sentence.',
        ).join(' ');
        final data = snapshot()
          ..['assessments'] = [
            {
              'subject': 'Sample subject',
              'title': 'First task',
              'date': '2026-09-10',
              'score': 0,
              'maxScore': 10,
              'feedback': comment,
            },
            {
              'subject': 'Sample subject',
              'title': 'Second task',
              'date': '2026-09-11',
              'maxScore': 10,
            },
          ];
        await t.pumpWidget(
          shell(LearningReportPreview(snapshot: data, published: true)),
        );
        await t.pumpAndSettle();
        final feedback = find.text(comment);
        expect(
          find.textContaining('Synthetic feedback sentence.'),
          findsOneWidget,
        );
        expect(t.widget<Text>(feedback).maxLines, isNull);
        expect(
          find.text(layout.$3 ? 'Score: 0 / 10' : '0 / 10'),
          findsOneWidget,
        );
        expect(
          find.text(layout.$3 ? 'Score: Not recorded' : 'Not recorded'),
          findsOneWidget,
        );
        expect(find.text('No comment'), findsOneWidget);
        expect(
          t.getBottomLeft(feedback).dy,
          lessThan(t.getTopLeft(find.text('Second task')).dy),
        );
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is SingleChildScrollView &&
                w.scrollDirection == Axis.horizontal,
          ),
          findsNothing,
        );
        expect(t.takeException(), isNull);
      },
    );
  }
  test('reports append without changing existing remembered routes', () {
    expect(sectionsForRole('TEACHER')[8].path, '/api/assessments');
    expect(sectionsForRole('TEACHER')[9].path, '/api/student-reports');
    expect(sectionsForRole('ADMIN')[11].path, '/api/student-reports');
    expect(sectionsForRole('PARENT')[8].path, '/family/academic');
    expect(sectionsForRole('PARENT')[9].path, '/family/reports');
  });
  for (final width in [320.0, 768.0, 1440.0]) {
    testWidgets('teacher reports and preview fit width $width', (t) async {
      screen(t, width);
      final f = Fixture();
      await t.pumpWidget(host(f));
      expect(find.text('Reports'), findsOneWidget);
      await t.pumpAndSettle();
      expect(
        t.getBottomLeft(find.text('Reports')).dy,
        lessThan(t.getTopLeft(find.byKey(const ValueKey('report-summary'))).dy),
      );
      expect(
        find.widgetWithText(SectionHeadingBand, 'Prepare report'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(SectionHeadingBand, 'My class reports'),
        findsOneWidget,
      );
      expect(
        t.getBottomLeft(find.byKey(const ValueKey('report-summary'))).dy,
        lessThan(t.getTopLeft(find.text('Report filters')).dy),
      );
      expect(
        t.getTopLeft(find.text('Report filters')).dy,
        lessThan(t.getTopLeft(find.text('My class reports')).dy),
      );
      final card = find.byKey(const ValueKey('report-card-1'));
      if (width < 780) {
        expect(find.byType(DataTable), findsNothing);
        for (final label in [
          'Amina Hassan',
          'AFQ-001',
          'Class: Level 1A',
          'Period: September 2026',
          'Draft',
          'Preview',
        ]) {
          expect(
            find.descendant(of: card, matching: find.text(label)),
            findsOneWidget,
          );
        }
      } else {
        expect(card, findsNothing);
        expect(find.byType(DataTable), findsOneWidget);
      }
      final preview = find.text('Preview');
      await t.ensureVisible(preview);
      final position = t.getTopLeft(preview);
      final listLoads = List.of(f.loads);
      await click(t, 'Preview');
      expect(f.loads.last, '/api/student-reports/1');
      expect(f.writes, isEmpty);
      expect(
        find.widgetWithText(SectionHeadingBand, 'Finish the draft'),
        findsOneWidget,
      );
      expect(find.text('Student Learning Report'), findsOneWidget);
      expect(find.text('Save & refresh draft'), findsOneWidget);
      if (width < 600) {
        final content = find
            .ancestor(
              of: find.text('Student Learning Report'),
              matching: find.byType(SingleChildScrollView),
            )
            .first;
        expect(
          find.descendant(
            of: content,
            matching: find.text('Save & refresh draft'),
          ),
          findsOneWidget,
        );
        await t.ensureVisible(find.text('Save & refresh draft'));
        expect(find.byTooltip('Close report').hitTestable(), findsOneWidget);
      }
      await t.tap(find.byTooltip('Close report'));
      await t.pumpAndSettle();
      expect(f.loads, [...listLoads, '/api/student-reports/1']);
      expect(t.getTopLeft(preview), position);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets(
    'phone summary fits two columns and keeps Prepare visible; large text reflows',
    (t) async {
      screen(t, 320);
      t.view.physicalSize = const Size(320, 568);
      await t.pumpWidget(host(Fixture()));
      await t.pumpAndSettle();
      final first = find.text('Student reports'), second = find.text('Drafts');
      expect(t.getTopLeft(first).dy, t.getTopLeft(second).dy);
      expect(t.getTopLeft(second).dx, greaterThan(t.getTopLeft(first).dx));
      expect(find.text('Prepare report').hitTestable(), findsOneWidget);
      t.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpAndSettle();
      expect(t.getTopLeft(second).dy, greaterThan(t.getBottomLeft(first).dy));
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'phone filters stay applied when collapsed without reloading reports',
    (t) async {
      screen(t, 390);
      final f = Fixture();
      await t.pumpWidget(host(f));
      await t.pumpAndSettle();
      expect(find.text('Classes'), findsNothing);
      final initialLoads = List.of(f.loads);
      await click(t, 'Show filters');
      expect(f.loads, initialLoads);
      await click(t, 'All classes');
      await click(t, 'Level 1A');
      expect(f.loads.last, '/api/student-reports?page=1&classId=2');
      final filteredLoads = List.of(f.loads);
      await click(t, 'Hide filters');
      expect(find.text('Classes'), findsNothing);
      expect(find.text('Filtered by: Level 1A'), findsOneWidget);
      expect(f.loads, filteredLoads);
      await click(t, 'Show filters');
      await click(t, 'Level 1A');
      await click(t, 'All classes');
      expect(f.loads.last, '/api/student-reports?page=1');
      await click(t, 'Hide filters');
      expect(find.textContaining('Filtered by:'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('teacher can recover from an empty filtered report list', (
    t,
  ) async {
    screen(t, 390);
    final f = Fixture();
    final classChanges = <String>[];
    await t.pumpWidget(
      shell(
        StudentReportsPage(
          load: (path) async {
            final data = await f.load(path);
            if (!path.contains('classId=')) return data;
            return {
              'items': [],
              'meta': {'totalItems': 0},
              'stats': [],
            };
          },
          submit: f.submit,
          admin: false,
          initialClassId: '2',
          onClassChanged: classChanges.add,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('No reports match these filters.'), findsOneWidget);
    expect(find.byTooltip('Next reports'), findsNothing);
    await click(t, 'Clear filters');
    expect(f.loads.last, '/api/student-reports?page=1');
    expect(classChanges, ['']);
    expect(find.text('Preview'), findsOneWidget);
    expect(find.text('Clear filters'), findsNothing);
    expect(f.writes, isEmpty);
  });

  testWidgets('teacher with no reports sees a first-draft next step', (
    t,
  ) async {
    screen(t, 1440);
    final f = Fixture();
    await t.pumpWidget(
      shell(
        StudentReportsPage(
          load: (path) async => path.contains('?')
              ? {
                  'items': [],
                  'meta': {'totalItems': 0},
                  'stats': [],
                }
              : await f.load(path),
          submit: f.submit,
          admin: false,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(
      find.text('No reports yet. Choose Prepare report to start a draft.'),
      findsOneWidget,
    );
    expect(find.text('Clear filters'), findsNothing);
    expect(find.byTooltip('Previous reports'), findsNothing);
    await click(t, 'Prepare report');
    expect(find.text('Choose learner'), findsOneWidget);
    expect(f.writes, isEmpty);
  });

  testWidgets(
    'scoped preparation goes straight to the roster and only writes on confirmation',
    (t) async {
      screen(t, 390);
      final f = Fixture();
      const roster = '/api/student-reports/roster?classId=2';
      await t.pumpWidget(
        shell(
          StudentReportsPage(
            admin: false,
            initialClassId: '2',
            submit: f.submit,
            load: (path) async {
              if (path != roster) return f.load(path);
              f.loads.add(path);
              return [
                {
                  'id': '4',
                  'fullName': 'Sample Learner',
                  'admissionNo': 'TEST-004',
                },
                {
                  'id': '5',
                  'fullName': 'Sample Learner',
                  'admissionNo': 'TEST-005',
                },
              ];
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      await click(t, 'Show filters');
      await click(t, 'All periods');
      await click(t, 'September 2026');
      await click(t, 'Prepare report');
      expect(find.text('Select learner'), findsOneWidget);
      expect(find.textContaining('Level 1A | September 2026'), findsOneWidget);
      expect(f.loads.last, roster);
      await click(t, 'Cancel');
      expect(f.writes, isEmpty);
      await click(t, 'Prepare report');
      final search = find.widgetWithText(
        TextField,
        'Search name or student number',
      );
      final loadsBeforeSearch = List.of(f.loads);
      await t.enterText(search, 'nobody');
      await t.pumpAndSettle();
      expect(
        find.text('No matches. Try another name or number.'),
        findsOneWidget,
      );
      await click(t, 'Prepare report');
      expect(f.writes, isEmpty);
      await t.enterText(search, 'sAmPle');
      await t.pumpAndSettle();
      await click(t, 'Sample Learner (TEST-005)');
      await click(t, 'Change');
      await t.enterText(search, 'test-004');
      await t.pumpAndSettle();
      expect(find.text('Sample Learner (TEST-005)'), findsNothing);
      await click(t, 'Sample Learner (TEST-004)');
      expect(f.loads, loadsBeforeSearch);
      expect(f.writes, isEmpty);
      await click(t, 'Prepare report');
      expect(f.writes.single.$1, '/api/student-reports');
      expect(f.writes.single.$2, {'studentId': '4', 'periodId': '3'});
      expect(find.text('Student Learning Report'), findsOneWidget);
    },
  );
  testWidgets(
    'save retains feedback on failure then updates revision on retry',
    (t) async {
      screen(t, 1440);
      final f = Fixture()..fail = true;
      await open(t, f);
      await feedback(t, 'Work on sequence');
      await click(t, 'Save & refresh draft');
      expect(find.textContaining('Save not confirmed'), findsOneWidget);
      expect(
        t
            .widget<TextField>(
              find.widgetWithText(TextField, 'Parent-facing teacher feedback'),
            )
            .controller!
            .text,
        'Work on sequence',
      );
      expect(f.writes.single.$2, {
        'revision': 1,
        'feedback': 'Work on sequence',
      });
      f.fail = false;
      await click(t, 'Save & refresh draft');
      expect(f.writes.last.$2['revision'], 1);
      await click(t, 'Submit for review');
      expect(f.writes.length, 2);
      await click(t, 'Confirm');
      expect(f.writes.last.$2, {'revision': 2, 'action': 'submit'});
      expect(find.text('Save & refresh draft'), findsNothing);
      final loadsBeforeClose = f.loads.length;
      await t.tap(find.byTooltip('Close report'));
      await t.pumpAndSettle();
      expect(
        f.loads.skip(loadsBeforeClose),
        contains('/api/student-reports?page=1'),
      );
    },
  );
  testWidgets('unsaved feedback requires explicit discard', (t) async {
    screen(t, 1440);
    final f = Fixture();
    await open(t, f);
    await feedback(t, 'Unsaved note');
    await t.tap(find.byTooltip('Close report'));
    await t.pumpAndSettle();
    expect(find.text('Discard unsaved feedback?'), findsOneWidget);
    await click(t, 'Keep editing');
    expect(find.byType(StudentReportEditor), findsOneWidget);
    await t.tap(find.byTooltip('Close report'));
    await t.pumpAndSettle();
    await click(t, 'Discard changes');
    expect(find.byType(StudentReportEditor), findsNothing);
    expect(f.writes, isEmpty);
  });
  testWidgets('source change blocks publication but permits return', (t) async {
    screen(t, 1440);
    final f = Fixture();
    f.row = {...f.row, 'status': 'SUBMITTED', 'sourcesCurrent': false};
    await open(t, f, admin: true);
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('Source records have changed'), findsOneWidget);
    final publish = find.ancestor(
      of: find.text('Publish report'),
      matching: find.byWidgetPredicate((w) => w is FilledButton),
    );
    expect(t.widget<FilledButton>(publish).onPressed, isNull);
    await click(t, 'Return for corrections');
    expect(find.text('Reason'), findsWidgets);
    expect(f.writes, isEmpty);
  });
  testWidgets(
    'publication requires explicit confirmation and correct revision',
    (t) async {
      screen(t, 1440);
      final f = Fixture();
      f.row = {...f.row, 'status': 'SUBMITTED', 'revision': 4};
      await open(t, f, admin: true);
      await click(t, 'Publish report');
      expect(f.writes, isEmpty);
      await click(t, 'Confirm');
      expect(f.writes.single.$2, {'revision': 4, 'action': 'publish'});
      expect(find.text('Retract publication'), findsOneWidget);
    },
  );
  testWidgets('pending save disables repeated writes', (t) async {
    screen(t, 1440);
    final f = Fixture()..waiting = Completer();
    await open(t, f);
    final button = find.text('Save & refresh draft');
    await t.ensureVisible(button);
    await t.tap(button);
    await t.pump();
    await t.tap(button);
    await t.pump();
    expect(f.writes.length, 1);
    f.waiting!.complete({...f.row, 'revision': 2});
    await t.pumpAndSettle();
  });
  testWidgets('staff pagination preserves filters in API request', (t) async {
    screen(t, 1440);
    final f = Fixture();
    await t.pumpWidget(host(f));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byTooltip('Next reports'));
    await t.tap(find.byTooltip('Next reports'));
    await t.pumpAndSettle();
    expect(f.loads, contains('/api/student-reports?page=2'));
  });
  for (final width in [320.0, 1440.0]) {
    testWidgets(
      'parent published reports fit width $width and preview snapshot',
      (t) async {
        screen(t, width);
        Future<dynamic> load(String _) async => {
          'items': [
            {'id': '8', 'createdAt': '2026-09-21', 'snapshot': snapshot()},
          ],
          'meta': {'totalItems': 1},
        };
        await t.pumpWidget(shell(ParentReports(load: load, childId: '4')));
        await t.pumpAndSettle();
        await click(t, 'View report');
        expect(find.text('Student Learning Report'), findsOneWidget);
        expect(find.byType(LearningReportPreview), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets('empty parent reports do not invent marks or download actions', (
    t,
  ) async {
    screen(t, 1440);
    final loads = <String>[];
    final visits = <int>[];
    await t.pumpWidget(
      shell(
        ParentReports(
          load: (path) async {
            loads.add(path);
            return {
              'items': [],
              'meta': {'totalItems': 0},
            };
          },
          childId: '4',
          onOpen: visits.add,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('No reports published yet'), findsOneWidget);
    expect(find.byType(ReportPdfButton), findsNothing);
    await click(t, 'Refresh reports');
    expect(loads, [
      '/api/student-reports/children/4?page=1',
      '/api/student-reports/children/4?page=1',
    ]);
    await click(t, 'Contact school →');
    expect(find.text('Report enquiry'), findsOneWidget);
    await click(t, 'Close');
    expect(find.text('No reports published yet'), findsOneWidget);
    expect(loads.length, 2);
    for (final label in ['Academic Progress', 'Messages']) {
      await click(t, label);
    }
    expect(visits, [8, 7]);
  });
  testWidgets('changing child resets pagination and hides prior report', (
    t,
  ) async {
    screen(t, 1440);
    final paths = <String>[];
    Future<dynamic> load(String path) async {
      paths.add(path);
      return {
        'items': [],
        'meta': {'totalItems': 21},
      };
    }

    Widget parent(String id) => shell(ParentReports(load: load, childId: id));
    await t.pumpWidget(parent('4'));
    await t.pumpAndSettle();
    await click(t, 'Report history');
    await t.ensureVisible(find.byTooltip('Next reports'));
    await t.tap(find.byTooltip('Next reports'));
    await t.pumpAndSettle();
    await t.pumpWidget(parent('5'));
    await t.pumpAndSettle();
    expect(paths.last, '/api/student-reports/children/5?page=1');
  });

  testWidgets(
    'phone history opens the named child and period without horizontal scrolling',
    (t) async {
      screen(t, 390);
      final data = snapshot()..['student'] = {'fullName': 'Synthetic child'};
      await t.pumpWidget(
        shell(
          ParentReports(
            childId: '4',
            load: (_) async => {
              'items': [
                {'id': '8', 'publishedOn': '2026-09-21', 'snapshot': data},
              ],
              'meta': {'totalItems': 1},
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      await click(t, 'Report history');
      expect(find.text('Synthetic child · September 2026'), findsOneWidget);
      expect(find.byType(DataTable), findsNothing);
      await click(t, 'View report');
      expect(
        find.text('Synthetic child · September 2026\nPublished 2026-09-21'),
        findsOneWidget,
      );
      final pdf = t.widget<ReportPdfButton>(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(ReportPdfButton),
        ),
      );
      expect(pdf.path, '/api/student-reports/children/4/8/pdf');
      await t.tap(find.byTooltip('Close report'));
      await t.pumpAndSettle();
      expect(find.text('Synthetic child · September 2026'), findsOneWidget);
    },
  );
}
