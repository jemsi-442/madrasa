import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mif_app/src/school_curriculum_page.dart';
import 'package:mif_app/src/api_client.dart';

void main() {
  testWidgets('class handoff scopes curriculum without modifying API data', (
    tester,
  ) async {
    final selections = <String>[];
    final assignments = [
      for (final id in ['1', '2'])
        {
          'id': 'a$id',
          'version': {
            'subject': 'Subject $id',
            'version': '1.0',
            'level': 'Level 1',
            'topics': [],
            'lessons': [],
          },
          'adoptions': [
            {
              'id': 'ad$id',
              'class': {'id': id, 'name': 'Class $id', 'academicYear': '2026'},
            },
          ],
        },
    ];
    Widget page(String id) => MaterialApp(
      home: Scaffold(
        body: SchoolCurriculumPage(
          isAdmin: false,
          initialClassId: id,
          onClassChanged: selections.add,
          load: (_) async => {
            'assignments': assignments,
            'classes': [
              {'id': '1', 'name': 'Class 1'},
              {'id': '2', 'name': 'Class 2'},
            ],
            'subjects': [],
          },
          submit: (_, body) async => {},
        ),
      ),
    );
    await tester.pumpWidget(page('1'));
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.text('Curriculum')).dy,
      lessThan(tester.getTopLeft(find.text('Choose your teaching class')).dy),
    );
    expect(find.text('Subject 1'), findsWidgets);
    expect(find.text('Subject 2'), findsNothing);
    await tester.pumpWidget(page('2'));
    await tester.pumpAndSettle();
    expect(find.text('Subject 2'), findsWidgets);
    expect(find.text('Subject 1'), findsNothing);
    expect(selections, isEmpty);
    final classPicker = find.byWidgetPredicate(
      (widget) =>
          widget is DropdownButtonFormField<String> &&
          widget.decoration.labelText == 'Teaching class',
    );
    await tester.tap(classPicker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Class 1').last);
    await tester.pumpAndSettle();
    expect(selections, ['1']);
    expect(find.text('Subject 1'), findsWidgets);
    expect(find.text('Subject 2'), findsNothing);
    await tester.tap(classPicker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('All assigned classes').last);
    await tester.pumpAndSettle();
    expect(selections, ['1', '']);
    expect(find.text('Subject 1'), findsWidgets);
    expect(find.text('Subject 2'), findsWidgets);
    expect((assignments.first['adoptions'] as List).length, 1);
    expect(tester.takeException(), isNull);
  });
  for (final status in [401, 403]) {
    testWidgets(
      'curriculum refresh clears old view on access failure $status',
      (tester) async {
        var calls = 0;
        Future<dynamic> load(String _) async {
          if (++calls > 1) {
            throw ApiException('Private server detail', status);
          }
          return {'assignments': [], 'classes': [], 'subjects': []};
        }

        Widget page(int refresh) => MaterialApp(
          home: Scaffold(
            body: SchoolCurriculumPage(
              isAdmin: false,
              load: load,
              refreshToken: refresh,
              submit: (_, body) async => {},
            ),
          ),
        );
        await tester.pumpWidget(page(0));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('No curriculum has been adopted'),
          findsOneWidget,
        );
        await tester.pumpWidget(page(1));
        await tester.pumpAndSettle();
        expect(calls, 2);
        expect(
          find.textContaining(
            status == 401
                ? 'Your session has expired.'
                : 'Curriculum is not available for this account.',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining('No curriculum has been adopted'),
          findsNothing,
        );
        expect(find.text('Try again'), findsNothing);
        expect(find.text('Private server detail'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final width in [390.0, 1440.0]) {
    for (final admin in [true, false]) {
      for (final embedded in [false, true]) {
        testWidgets('school curriculum at $width admin=$admin embedded=$embedded', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 1000);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          Map<String, dynamic>? submitted;
          final data = {
            'assignments': [
              {
                'id': 'a1',
                'version': {
                  'subject': 'Arabic',
                  'version': '1.0',
                  'level': 'Level 1',
                  'description': 'Reading foundations',
                  'topics': [],
                  'lessons': [
                    {
                      'title': 'Reading practice',
                      'durationMinutes': 30,
                      'activities': 'Read in pairs',
                      'objectives': [],
                    },
                  ],
                },
                'adoptions': [
                  {
                    'id': 'adoption-1',
                    'teachingCoverage': {
                      'version': '1.0',
                      'taughtLessons': 1,
                      'totalLessons': 3,
                    },
                    'createdAt': '2026-09-15T08:00:00.000Z',
                    'class': {
                      'id': '10',
                      'name': 'Class A',
                      'academicYear': '2026',
                    },
                    'subject': {'id': '20', 'name': 'Arabic language'},
                    'history': [
                      {
                        'id': 'history-1',
                        'replacedAt': '2026-09-15T08:00:00.000Z',
                        'previousAdoptedAt': '2026-01-01T08:00:00.000Z',
                        'previousAssignment': {
                          'version': {
                            'subject': 'Arabic',
                            'level': 'Level 1',
                            'version': '0.9',
                          },
                        },
                      },
                    ],
                  },
                ],
              },
            ],
            'classes': [
              {
                'id': '10',
                'name': 'Class A',
                'level': 'Level 1',
                'academicYear': '2026',
              },
            ],
            'subjects': [
              {'id': '20', 'name': 'Arabic language', 'isActive': true},
            ],
          };
          final curriculum = SchoolCurriculumPage(
            isAdmin: admin,
            embedded: embedded,
            load: (_) async => data,
            submit: (path, body) async {
              expect(path, '/api/school-curriculum/adoptions');
              submitted = body;
              return {};
            },
          );
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: embedded ? ListView(children: [curriculum]) : curriculum,
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (!admin) {
            await tester.ensureVisible(find.text('Lesson plan'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Lesson plan'));
            await tester.pumpAndSettle();
          }
          expect(find.text('Teaching coverage'), findsOneWidget);
          expect(find.text('1 of 3 lessons'), findsOneWidget);
          expect(
            find.textContaining(
              'Previous: Arabic / Level 1 / v0.9 · in use from 1/1/2026 to 15/9/2026',
            ),
            findsOneWidget,
          );
          expect(find.text('Current curriculum'), findsOneWidget);
          expect(find.text('Version 1.0'), findsWidgets);
          expect(find.text('In use since'), findsOneWidget);
          expect(find.text('15/9/2026'), findsOneWidget);
          if (admin) {
            await tester.ensureVisible(find.text('Use in a class'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Use in a class'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Confirm adoption'));
            await tester.pumpAndSettle();
            expect(find.text('Choose a class'), findsOneWidget);
            expect(submitted, isNull);
            await tester.tap(
              find.byType(DropdownButtonFormField<String>).first,
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text('Class A (Level 1, 2026)').last);
            await tester.pumpAndSettle();
            await tester.tap(find.byType(DropdownButtonFormField<String>).last);
            await tester.pumpAndSettle();
            await tester.tap(find.text('Arabic language').last);
            await tester.pumpAndSettle();
            await tester.tap(find.text('Confirm adoption'));
            await tester.pumpAndSettle();
            expect(submitted, {
              'assignmentId': 'a1',
              'classId': '10',
              'subjectId': '20',
            });
          } else {
            expect(find.text('Use in a class'), findsNothing);
          }
          // Let the adoption confirmation snackbar stop covering the mobile list.
          await tester.pump(const Duration(seconds: 5));
          await tester.pumpAndSettle();
          if (admin) {
            await tester.ensureVisible(find.text('Shared lesson plans'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Shared lesson plans'));
            await tester.pumpAndSettle();
          } else {
            expect(find.text('Shared lesson plans (1)'), findsOneWidget);
          }
          expect(find.text('Read in pairs'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
  testWidgets('error offers retry without fabricated curriculum', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SchoolCurriculumPage(
            isAdmin: true,
            load: (_) async => throw Exception('offline'),
            submit: (_, _) async => {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Use in a class'), findsNothing);
  });
  testWidgets('a mapped assignment locks its school subject choice', (
    tester,
  ) async {
    final data = {
      'assignments': [
        {
          'id': 'a1',
          'subjectId': '20',
          'version': {
            'subject': 'Arabic',
            'version': '1.0',
            'level': 'Level 1',
            'description': 'Reading foundations',
            'topics': [],
            'lessons': [],
          },
          'adoptions': [],
        },
      ],
      'classes': [
        {
          'id': '10',
          'name': 'Class A',
          'level': 'Level 1',
          'academicYear': '2026',
        },
      ],
      'subjects': [
        {'id': '20', 'name': 'Arabic language', 'isActive': true},
      ],
    };
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SchoolCurriculumPage(
            isAdmin: true,
            load: (_) async => data,
            submit: (_, _) async => {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Use in a class'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use in a class'));
    await tester.pumpAndSettle();
    final subjectField = tester.widget<DropdownButtonFormField<String>>(
      find.byType(DropdownButtonFormField<String>).last,
    );
    expect(subjectField.initialValue, '20');
    expect(subjectField.onChanged, isNull);
    expect(find.text('Arabic language'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('inactive mapped subject blocks adoption with a clear reason', (
    tester,
  ) async {
    final data = {
      'assignments': [
        {
          'id': 'a1',
          'subjectId': '20',
          'version': {
            'subject': 'Arabic',
            'version': '1.0',
            'level': 'Level 1',
            'description': 'Reading foundations',
            'topics': [],
            'lessons': [],
          },
          'adoptions': [],
        },
      ],
      'classes': [
        {
          'id': '10',
          'name': 'Class A',
          'level': 'Level 1',
          'academicYear': '2026',
        },
      ],
      'subjects': [
        {'id': '20', 'name': 'Arabic language', 'isActive': false},
      ],
    };
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SchoolCurriculumPage(
            isAdmin: true,
            load: (_) async => data,
            submit: (_, _) async => {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Reactivate it before adopting this version'),
      findsOneWidget,
    );
    final adoptLabel = find.text('Use in a class');
    final adoptButton = find.ancestor(
      of: adoptLabel,
      matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    );
    expect(adoptButton, findsOneWidget);
    expect(tester.widget<ButtonStyleButton>(adoptButton).onPressed, isNull);
    expect(tester.takeException(), isNull);
  });
}
