import 'package:flutter/material.dart';
import 'package:mif_app/src/section_heading_band.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mif_app/src/school_curriculum_page.dart';
import 'package:mif_app/src/page_selection.dart';

Map<String, dynamic> assignment(
  String id,
  String subject,
  String year, {
  int taught = 1,
}) => {
  'id': id,
  'version': {
    'subject': subject,
    'level': 'Level 1',
    'version': '1.0',
    'description': 'Synthetic teaching framework',
    'topics': [
      {
        'title': 'Foundations',
        'objectives': [
          {
            'code': '$id-1',
            'description': 'Read words',
            'assessmentMethod': 'Observation',
            'criteria': 'Read independently',
          },
        ],
      },
    ],
    'lessons': [
      {
        'id': 'lesson-$id',
        'title': '$subject practice',
        'durationMinutes': 20,
        'activities': 'Guided practice',
        'objectives': [],
      },
    ],
  },
  'adoptions': [
    {
      'id': 'adoption-$id',
      'class': {'id': id, 'name': 'Class $id', 'academicYear': year},
      'subject': {'name': subject},
      'history': [],
      'teachingCoverage': {'taughtLessons': taught, 'totalLessons': 1},
    },
  ],
};

void main() {
  testWidgets('empty class can return to available assigned curriculum', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    String? changed;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              PageSelection(
                child: SchoolCurriculumPage(
                  embedded: true,
                  isAdmin: false,
                  initialClassId: '2',
                  onClassChanged: (value) => changed = value,
                  load: (_) async => {
                    'classes': [
                      {'id': '1', 'name': 'Class 1'},
                      {'id': '2', 'name': 'Class 2'},
                    ],
                    'subjects': [],
                    'assignments': [assignment('1', 'Arabic', '2026')],
                  },
                  submit: (_, _) async => {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No curriculum adopted for this class'), findsOneWidget);
    expect(find.text('Arabic'), findsNothing);
    await tester.tap(find.text('View all assigned classes'));
    await tester.pumpAndSettle();
    expect(changed, '');
    expect(find.text('Arabic'), findsWidgets);
    expect(find.text('No curriculum adopted for this class'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'embedded curriculum survives class changes and dropdown routes',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                PageSelection(
                  child: SchoolCurriculumPage(
                    embedded: true,
                    isAdmin: false,
                    load: (_) async => {
                      'classes': [
                        {'id': '1', 'name': 'Class 1'},
                        {'id': '2', 'name': 'Class 2'},
                      ],
                      'subjects': [],
                      'assignments': [
                        assignment('1', 'Arabic', '2026'),
                        assignment('2', 'Fiqh', '2027'),
                      ],
                    },
                    submit: (_, _) async => {},
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final id in ['1', '2', '1']) {
        final picker = find.byType(DropdownButtonFormField<String>).first;
        await tester.ensureVisible(picker);
        await tester.tap(picker);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Class $id').last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('View lessons'));
        await tester.tap(find.text('View lessons'));
        await tester.pumpAndSettle();
        expect(
          find.text(id == '1' ? 'Arabic practice' : 'Fiqh practice'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
  testWidgets('changing class clears the previous class search', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SchoolCurriculumPage(
            isAdmin: false,
            initialClassId: '1',
            load: (_) async => {
              'classes': [
                {'id': '1', 'name': 'Class 1'},
                {'id': '2', 'name': 'Class 2'},
              ],
              'subjects': [],
              'assignments': [
                assignment('1', 'Arabic', '2026'),
                assignment('2', 'Fiqh', '2027'),
              ],
            },
            submit: (_, _) async => {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Arabic');
    await tester.pumpAndSettle();
    final picker = find.byType(DropdownButtonFormField<String>).first;
    await tester.ensureVisible(picker);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Class 2').last);
    await tester.pumpAndSettle();
    expect(find.text('Fiqh'), findsWidgets);
    expect(find.text('Arabic'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      isEmpty,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'class selection and parent echo preserve an applicable open plan',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      String? selected;
      var loads = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, update) => Scaffold(
              body: SchoolCurriculumPage(
                isAdmin: false,
                initialClassId: selected,
                onClassChanged: (value) =>
                    update(() => selected = value.isEmpty ? null : value),
                load: (_) async {
                  loads++;
                  return {
                    'classes': [
                      {'id': '1', 'name': 'Class 1'},
                    ],
                    'subjects': [],
                    'assignments': [assignment('1', 'Arabic', '2026')],
                  };
                },
                submit: (_, _) async => {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('View lessons'));
      await tester.tap(find.text('View lessons'));
      await tester.pumpAndSettle();
      final picker = find.byType(DropdownButtonFormField<String>);
      await tester.ensureVisible(picker.first);
      await tester.tap(picker.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Class 1').last);
      await tester.pumpAndSettle();
      expect(find.text('My assigned curriculum'), findsOneWidget);
      expect(find.text('Arabic practice'), findsOneWidget);
      expect(loads, 1);
      expect(selected, '1');
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('open plan records teaching for the newly selected class', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final shared = assignment('1', 'Arabic', '2026', taught: 0);
    (shared['adoptions'] as List).add(
      (assignment('2', 'Arabic', '2026', taught: 0)['adoptions'] as List)
          .single,
    );
    String? submittedPath;
    dynamic submittedData;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SchoolCurriculumPage(
            isAdmin: false,
            initialClassId: '1',
            load: (_) async => {
              'classes': [
                {'id': '1', 'name': 'Class 1'},
                {'id': '2', 'name': 'Class 2'},
              ],
              'subjects': [],
              'assignments': [shared],
            },
            submit: (path, data) async {
              submittedPath = path;
              submittedData = data;
              return {};
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('View lessons'));
    await tester.tap(find.text('View lessons'));
    await tester.pumpAndSettle();
    final picker = find.byType(DropdownButtonFormField<String>).first;
    await tester.ensureVisible(picker);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Class 2').last);
    await tester.pumpAndSettle();
    expect(find.text('Arabic practice'), findsOneWidget);
    await tester.ensureVisible(find.text('Record teaching'));
    await tester.tap(find.text('Record teaching'));
    await tester.pumpAndSettle();
    final classPicker = tester.widget<DropdownButtonFormField<String>>(
      find.byType(DropdownButtonFormField<String>).last,
    );
    expect(classPicker.initialValue, 'adoption-2');
    await tester.ensureVisible(find.text('Confirm taught'));
    await tester.tap(find.text('Confirm taught'));
    await tester.pumpAndSettle();
    expect(submittedPath, '/api/school-curriculum/deliveries');
    expect(submittedData['classCurriculumId'], 'adoption-2');
    expect(submittedData['assignmentId'], '1');
    expect(submittedData['lessonId'], 'lesson-1');
    expect(submittedData['clientEventId'], isNotEmpty);
    expect(tester.takeException(), isNull);
  });
  for (final width in [390.0, 1440.0]) {
    testWidgets('teacher library filters and opens real plans at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var writes = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SelectionArea(
              child: SingleChildScrollView(
                key: const PageStorageKey('teacher-curriculum-page'),
                child: SchoolCurriculumPage(
                  embedded: true,
                  isAdmin: false,
                  load: (_) async => {
                    'classes': [],
                    'subjects': [],
                    'assignments': [
                      assignment('1', 'Arabic', '2026', taught: 0),
                      assignment('2', 'Fiqh', '2027'),
                    ],
                  },
                  submit: (_, _) async {
                    writes++;
                    return {};
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('My Curriculum'), findsNothing);
      for (final heading in [
        'Choose your teaching class',
        'My Assigned Curriculum',
      ]) {
        expect(
          find.widgetWithText(SectionHeadingBand, heading),
          findsOneWidget,
        );
      }
      expect(
        find.text(
          'Your subjects, lesson plans and teaching progress in one place.',
        ),
        findsNothing,
      );
      expect(find.text('Learning objectives'), findsOneWidget);
      expect(find.text('Resources'), findsNothing);
      expect(find.text('Taught 0 of 1 lessons'), findsOneWidget);
      expect(find.text('Taught 1 of 1 lessons'), findsOneWidget);
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'Arabic practice');
      await tester.pumpAndSettle();
      expect(find.text('Arabic'), findsOneWidget);
      expect(find.text('Fiqh'), findsNothing);
      await tester.ensureVisible(find.text('View lessons'));
      await tester.tap(find.text('View lessons'));
      await tester.pumpAndSettle();
      expect(find.text('Guided practice'), findsOneWidget);
      expect(find.text('Record teaching'), findsOneWidget);
      for (final heading in ['Shared lesson plans (1)', 'Class adoption']) {
        expect(
          find.widgetWithText(SectionHeadingBand, heading),
          findsOneWidget,
        );
      }
      expect(writes, 0);
      await tester.ensureVisible(find.text('My assigned curriculum'));
      await tester.tap(find.text('My assigned curriculum'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Arabic practice',
      );
      await tester.ensureVisible(find.byTooltip('Clear search'));
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      final academicYear = find.ancestor(
        of: find.text('Academic year'),
        matching: find.byType(DropdownButtonFormField<String>),
      );
      await tester.ensureVisible(academicYear);
      await tester.tap(academicYear);
      await tester.pumpAndSettle();
      await tester.tap(find.text('2027').last);
      await tester.pumpAndSettle();
      expect(find.text('Arabic'), findsNothing);
      expect(find.text('Fiqh'), findsOneWidget);
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'No match');
      await tester.pumpAndSettle();
      expect(find.text('No curriculum matches these filters.'), findsOneWidget);
      await tester.ensureVisible(find.text('Clear filters'));
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('Arabic'), findsOneWidget);
      expect(find.text('Fiqh'), findsOneWidget);
      expect(writes, 0);
      expect(tester.takeException(), isNull);
    });
  }
}
