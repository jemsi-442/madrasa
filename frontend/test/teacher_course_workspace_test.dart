import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mif_app/src/api_client.dart';
import 'package:mif_app/src/teacher_course_workspace.dart';
import 'package:mif_app/src/teacher_courses_page.dart';

// Simulates an expansion flag left in page storage by an earlier widget tree.
class _ExpansionStateBucket extends PageStorageBucket {
  @override
  dynamic readState(BuildContext context, {Object? identifier}) {
    if (context.widget is ExpansionTile ||
        context.findAncestorWidgetOfExactType<ReorderableListView>() != null) {
      return true;
    }
    return super.readState(context, identifier: identifier);
  }
}

void main() {
  testWidgets('Blocked deletion offers hiding without saving or losing edits', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final writes = <Map<String, dynamic>>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TeacherCourseWorkspace(
              load: (path) async {
                if (path.endsWith('/courses'))
                  return [
                    {'id': 'c', 'title': 'Course'},
                  ];
                if (path.endsWith('/modules'))
                  return [
                    {'id': 'm', 'title': 'Module'},
                  ];
                if (path.endsWith('/lessons'))
                  return [
                    {
                      'id': 'l',
                      'title': 'Practice',
                      'publicationStatus': 'PUBLISHED',
                    },
                  ];
                return [];
              },
              submit: (_, body) async => body,
              remove: (_) async => throw const ApiException(
                'Learner activity',
                409,
                code: 'LESSON_HAS_ACTIVITY',
              ),
              update: (path, body) async {
                expect(path, '/api/courses/lessons/l');
                writes.add(body);
                return body;
              },
              onPreview: (_, _, _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final state = tester.state<TeacherCourseWorkspaceState>(
      find.byType(TeacherCourseWorkspace),
    );
    state.notes.text = 'Unfinished practice notes';
    state.updateDirtyState();
    await tester.pumpAndSettle();
    Future<void> press(String text, {bool dialog = false}) async {
      final button = dialog
          ? find.descendant(
              of: find.byType(AlertDialog),
              matching: find.text(text),
            )
          : find.text(text);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    for (final closeOnly in [true, false]) {
      await press('Delete lesson');
      await press('Delete lesson', dialog: true);
      expect(find.text('Keep learner history'), findsOneWidget);
      expect(writes, isEmpty);
      await press(closeOnly ? 'Close' : 'Hide from learners', dialog: true);
      expect(
        state.lesson?['publicationStatus'],
        closeOnly ? 'PUBLISHED' : 'DRAFT',
      );
    }
    expect(writes, [
      {'publicationStatus': 'DRAFT'},
    ]);
    expect(state.lessons['m']!.single['publicationStatus'], 'DRAFT');
    expect(state.notes.text, 'Unfinished practice notes');
    expect(state.dirty, isTrue);
  });
  testWidgets('Teacher confirms removal of one file or the whole lesson', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final requests = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TeacherCourseWorkspace(
              load: (path) async {
                if (path.endsWith('/courses'))
                  return [
                    {'id': '1', 'title': 'Practice course'},
                  ];
                if (path.endsWith('/modules'))
                  return [
                    {'id': '2', 'title': 'Practice module'},
                  ];
                if (path.endsWith('/lessons'))
                  return [
                    {
                      'id': '3',
                      'title': 'Practice lesson',
                      'publicationStatus': 'DRAFT',
                    },
                  ];
                return [
                  {
                    'id': '4',
                    'title': 'Practice guide',
                    'assetType': 'PDF',
                    'visibility': 'LOCKED',
                  },
                ];
              },
              submit: (_, body) async => body,
              update: (_, body) async => body,
              remove: (path) async {
                requests.add(path);
                return {};
              },
              onPreview: (_, _, _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> press(String label, {bool dialog = false}) async {
      final target = dialog
          ? find.descendant(
              of: find.byType(AlertDialog),
              matching: find.text(label),
            )
          : find.text(label);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await press('Delete lesson');
    await press('Cancel', dialog: true);
    expect(requests, isEmpty);
    await press('Remove resource');
    await press('Remove resource', dialog: true);
    expect(requests, ['/api/courses/lessons/3/assets/4']);
    expect(find.text('Practice guide'), findsNothing);
    await press('Delete lesson');
    await press('Delete lesson', dialog: true);
    expect(requests.last, '/api/courses/lessons/3');
    final state = tester.state<TeacherCourseWorkspaceState>(
      find.byType(TeacherCourseWorkspace),
    );
    expect(state.lessons['2'], isEmpty);
    expect(state.lesson, isNull);
    expect(tester.takeException(), isNull);
  });
  for (final failureStage in ['modules', 'lessons']) {
    testWidgets('Initial $failureStage failure can retry without empty state', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var failed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: TeacherCourseWorkspace(
                load: (path) async {
                  if (path == '/api/teaching/courses') {
                    return [
                      {'id': 'c1', 'title': 'Test course'},
                    ];
                  }
                  if (path.endsWith('/$failureStage') && !failed) {
                    failed = true;
                    throw Exception('Offline');
                  }
                  if (path.endsWith('/modules')) {
                    return [
                      {'id': 'm1', 'title': 'Test module'},
                    ];
                  }
                  return [
                    {
                      'id': 'l1',
                      'title': 'Test lesson',
                      'contentText': 'Notes',
                      'publicationStatus': 'DRAFT',
                    },
                  ];
                },
                submit: (_, body) async => body,
                update: (_, body) async => body,
                onPreview: (_, _, _) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could not open Test course'), findsOneWidget);
      expect(find.text('No assigned courses available.'), findsNothing);
      await tester.tap(find.text('Retry course'));
      await tester.pumpAndSettle();
      final state = tester.state<TeacherCourseWorkspaceState>(
        find.byType(TeacherCourseWorkspace),
      );
      expect(state.lesson?['id'], 'l1');
      expect(find.text('Retry course'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Failed course switch preserves notes and retry respects dirty guard',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var secondAttempts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: TeacherCourseWorkspace(
                load: (path) async {
                  if (path == '/api/teaching/courses') {
                    return [
                      {'id': 'c1', 'title': 'First'},
                      {'id': 'c2', 'title': 'Second'},
                    ];
                  }
                  if (path == '/api/courses/c2/modules' &&
                      ++secondAttempts == 1) {
                    throw Exception('Offline');
                  }
                  if (path.endsWith('/modules')) {
                    return [
                      {'id': 'm1', 'title': 'Module'},
                    ];
                  }
                  return [
                    {
                      'id': 'l1',
                      'title': 'Lesson',
                      'contentText': 'Saved notes',
                      'publicationStatus': 'DRAFT',
                    },
                  ];
                },
                submit: (_, body) async => body,
                update: (_, body) async => body,
                onPreview: (_, _, _) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<TeacherCourseWorkspaceState>(
        find.byType(TeacherCourseWorkspace),
      );
      await state.openCourse({'id': 'c2', 'title': 'Second'});
      await tester.pumpAndSettle();
      expect(state.course?['id'], 'c1');
      expect(state.lesson?['id'], 'l1');
      state.notes.text = 'Unsaved teacher notes';
      state.updateDirtyState();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry course'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(secondAttempts, 1);
      expect(state.notes.text, 'Unsaved teacher notes');
      await tester.tap(find.text('Retry course'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(state.course?['id'], 'c2');
      expect(secondAttempts, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Course failure retries without showing a false empty state', (
    tester,
  ) async {
    var attempts = 0;
    final retry = Completer<List<Map<String, dynamic>>>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TeacherCourseWorkspace(
              load: (path) async {
                attempts++;
                if (attempts == 1) throw Exception('Offline');
                return retry.future;
              },
              submit: (_, body) async => body,
              update: (_, body) async => body,
              onPreview: (_, _, _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Courses are temporarily unavailable.'), findsOneWidget);
    expect(find.text('No assigned courses available.'), findsNothing);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(
      find.text('Could not load courses. Please try again.'),
      findsNothing,
    );
    retry.complete([]);
    await tester.pumpAndSettle();
    expect(find.text('No assigned courses available.'), findsOneWidget);
    expect(find.text('Courses are temporarily unavailable.'), findsNothing);
    expect(attempts, 2);
  });

  testWidgets(
    'Reorder ignores filtered and stale drags but saves valid order',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final writes = <Map<String, dynamic>>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: TeacherCourseWorkspace(
                load: (path) async {
                  if (path == '/api/teaching/courses') {
                    return [
                      {'id': 'c1', 'title': 'Course'},
                    ];
                  }
                  if (path.endsWith('/modules')) {
                    return [
                      {'id': 'm1', 'title': 'First module'},
                      {'id': 'm2', 'title': 'Second module'},
                    ];
                  }
                  return <Map<String, dynamic>>[];
                },
                submit: (_, body) async => body,
                update: (_, body) async {
                  writes.add(body);
                  return body;
                },
                onPreview: (_, _, _) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<TeacherCourseWorkspaceState>(
        find.byType(TeacherCourseWorkspace),
      );
      state.outlineSearch.text = 'First';
      await state.reorder(0, 2);
      state.outlineSearch.clear();
      await state.reorder(-1, 2);
      await state.reorder(2, 0);
      await state.reorder(0, 3);
      await state.reorder(0, 1, parent: {'id': 'missing'});
      expect(writes, isEmpty);
      expect(state.modules.map((row) => row['id']), ['m1', 'm2']);
      await state.reorder(0, 2);
      await tester.pumpAndSettle();
      expect(writes.single['ids'], ['m2', 'm1']);
      expect(writes.single['expectedIds'], ['m1', 'm2']);
      expect(state.modules.map((row) => row['id']), ['m2', 'm1']);
      expect(tester.takeException(), isNull);
    },
  );
  for (final fails in [false, true]) {
    testWidgets('Stale course response cannot replace selection: $fails', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final delayed = Completer<dynamic>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: TeacherCourseWorkspace(
                load: (path) async {
                  if (path == '/api/teaching/courses') {
                    return [
                      {'id': 'c1', 'title': 'First course'},
                    ];
                  }
                  if (path == '/api/courses/c2/modules') {
                    return delayed.future;
                  }
                  if (path.endsWith('/modules')) {
                    return [
                      {'id': 'm1', 'title': 'Module'},
                    ];
                  }
                  if (path.endsWith('/lessons')) {
                    return [
                      {
                        'id': 'l1',
                        'title': 'Selected lesson',
                        'contentText': 'Saved notes',
                        'publicationStatus': 'DRAFT',
                      },
                    ];
                  }
                  return <Map<String, dynamic>>[];
                },
                submit: (_, body) async => body,
                update: (_, body) async => body,
                onPreview: (_, _, _) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<TeacherCourseWorkspaceState>(
        find.byType(TeacherCourseWorkspace),
      );
      final oldRequest = state.openCourse({'id': 'c2', 'title': 'Old course'});
      await tester.pump();
      await state.openCourse({'id': 'c1', 'title': 'First course'});
      if (fails) {
        delayed.completeError(Exception('Delayed failure'));
      } else {
        delayed.complete(<Map<String, dynamic>>[]);
      }
      await oldRequest;
      await tester.pumpAndSettle();
      expect(state.course?['id'], 'c1');
      expect(state.lesson?['id'], 'l1');
      expect(state.title.text, 'Selected lesson');
      expect(state.notes.text, 'Saved notes');
      expect(state.loading, isFalse);
      expect(state.error, isNull);
      expect(tester.takeException(), isNull);
    });
  }
  for (final action in ['save', 'discard', 'stay', 'failed save']) {
    testWidgets('Unsaved lesson preview: $action', (tester) async {
      tester.view.physicalSize = const Size(1440, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Map<String, dynamic>? preview;
      var writes = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: TeacherCourseWorkspace(
                load: (path) async {
                  if (path == '/api/teaching/courses') {
                    return [
                      {'id': 'c1', 'title': 'Course'},
                    ];
                  }
                  if (path.endsWith('/modules')) {
                    return [
                      {'id': 'm1', 'title': 'Module'},
                    ];
                  }
                  if (path.endsWith('/lessons')) {
                    return [
                      {
                        'id': 'l1',
                        'title': 'Lesson',
                        'contentText': 'Saved notes',
                        'publicationStatus': 'DRAFT',
                      },
                    ];
                  }
                  return <Map<String, dynamic>>[];
                },
                submit: (_, body) async => body,
                update: (_, body) async {
                  writes++;
                  if (action == 'failed save') throw Exception('Unavailable');
                  return body;
                },
                onPreview: (_, _, lesson) => preview = Map.of(lesson),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<TeacherCourseWorkspaceState>(
        find.byType(TeacherCourseWorkspace),
      );
      state.title.text = 'Edited title';
      state.notes.text = 'Edited notes';
      state.updateDirtyState();
      await tester.pumpAndSettle();
      final button = find.widgetWithText(OutlinedButton, 'Preview lesson');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      await state.previewLesson();
      bool? competingNavigationAllowed;
      final competingNavigation = state.canLeave().then((allowed) {
        competingNavigationAllowed = allowed;
      });
      await tester.pumpAndSettle();
      expect(competingNavigationAllowed, isFalse);
      await competingNavigation;
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(
        find.text(
          action == 'discard'
              ? 'Discard'
              : action == 'stay'
              ? 'Keep editing'
              : 'Save and continue',
        ),
      );
      await tester.pumpAndSettle();
      expect(writes, action.contains('save') ? 1 : 0);
      if (action == 'save' || action == 'discard') {
        final expectedTitle = action == 'save' ? 'Edited title' : 'Lesson';
        final expectedNotes = action == 'save' ? 'Edited notes' : 'Saved notes';
        expect(preview?['title'], expectedTitle);
        expect(preview?['contentText'], expectedNotes);
        expect(state.title.text, expectedTitle);
        expect(state.notes.text, expectedNotes);
        expect(state.dirty, isFalse);
        await state.previewLesson();
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(writes, action == 'save' ? 1 : 0);
      } else {
        expect(preview, isNull);
        expect(state.dirty, isTrue);
        expect(state.title.text, 'Edited title');
        expect(state.notes.text, 'Edited notes');
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Preview returns to the selected course and lesson', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TeacherCoursesPage(
              load: (path) async {
                if (path == '/api/teaching/courses') {
                  return [
                    {'id': 'c1', 'title': 'First course'},
                    {'id': 'c2', 'title': 'Second course'},
                  ];
                }
                if (path.endsWith('/modules')) {
                  final id = path.contains('/c2/') ? 'm2' : 'm1';
                  return [
                    {'id': id, 'title': 'Module $id'},
                  ];
                }
                if (path.endsWith('/lessons')) {
                  return [
                    {
                      'id': 'l1',
                      'title': 'First lesson',
                      'contentText': 'First notes',
                      'publicationStatus': 'DRAFT',
                    },
                    {
                      'id': 'l2',
                      'title': 'Second lesson',
                      'contentText': 'Second notes',
                      'publicationStatus': 'DRAFT',
                    },
                  ];
                }
                return <Map<String, dynamic>>[];
              },
              submit: (_, body) async => body,
              update: (_, body) async => body,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final workspace = tester.state<TeacherCourseWorkspaceState>(
      find.byType(TeacherCourseWorkspace),
    );
    await workspace.openCourse(
      workspace.courses[1],
      restoreModuleId: 'm2',
      restoreLessonId: 'l2',
    );
    await tester.pumpAndSettle();
    final preview = find.widgetWithText(OutlinedButton, 'Preview lesson');
    await tester.ensureVisible(preview);
    await tester.tap(preview);
    await tester.pumpAndSettle();
    final back = find.text('All my courses');
    await tester.ensureVisible(back);
    await tester.tap(back);
    await tester.pumpAndSettle();
    final restored = tester.state<TeacherCourseWorkspaceState>(
      find.byType(TeacherCourseWorkspace),
    );
    expect(restored.course?['id'], 'c2');
    expect(restored.module?['id'], 'm2');
    expect(restored.lesson?['id'], 'l2');
    expect(restored.notes.text, 'Second notes');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Unavailable restored selection falls back to fetched content', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TeacherCourseWorkspace(
              initialCourseId: 'removed-course',
              initialModuleId: 'removed-module',
              initialLessonId: 'removed-lesson',
              load: (path) async {
                if (path == '/api/teaching/courses') {
                  return [
                    {'id': 'c1', 'title': 'Available course'},
                  ];
                }
                if (path.endsWith('/modules')) {
                  return [
                    {'id': 'm1', 'title': 'Available module'},
                  ];
                }
                return [
                  {
                    'id': 'l1',
                    'title': 'Available lesson',
                    'contentText': 'Current notes',
                    'publicationStatus': 'DRAFT',
                  },
                ];
              },
              submit: (_, body) async => body,
              update: (_, body) async => body,
              onPreview: (_, _, _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final state = tester.state<TeacherCourseWorkspaceState>(
      find.byType(TeacherCourseWorkspace),
    );
    expect(state.course?['id'], 'c1');
    expect(state.module?['id'], 'm1');
    expect(state.lesson?['id'], 'l1');
    expect(state.notes.text, 'Current notes');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Course page guards sidebar departure with unsaved notes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final page = GlobalKey<TeacherCoursesPageState>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TeacherCoursesPage(
              key: page,
              load: (path) async {
                if (path == '/api/teaching/courses') {
                  return [
                    {'id': 'c1', 'title': 'Test course'},
                  ];
                }
                if (path.endsWith('/modules')) {
                  return [
                    {'id': 'm1', 'title': 'Test module'},
                  ];
                }
                if (path.endsWith('/lessons')) {
                  return [
                    {
                      'id': 'l1',
                      'title': 'Test lesson',
                      'contentText': 'Original notes',
                      'publicationStatus': 'DRAFT',
                    },
                  ];
                }
                return <Map<String, dynamic>>[];
              },
              submit: (_, body) async => body,
              update: (_, body) async => body,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(await page.currentState!.confirmLeave(), isTrue);
    await tester.enterText(
      find.widgetWithText(TextField, 'Original notes'),
      'Keep these notes',
    );
    await tester.pump();
    final stay = page.currentState!.confirmLeave();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(await stay, isFalse);
    expect(find.text('Keep these notes'), findsOneWidget);
    final discard = page.currentState!.confirmLeave();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(await discard, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Back preserves notes until the teacher confirms leaving', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final navigator = GlobalKey<NavigatorState>();
    var failSave = true;
    final writes = <Map<String, dynamic>>[];
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: const Scaffold(body: Text('Course home')),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: SingleChildScrollView(
              child: TeacherCourseWorkspace(
                load: (path) async {
                  if (path == '/api/teaching/courses') {
                    return [
                      {'id': 'c1', 'title': 'Test course'},
                    ];
                  }
                  if (path.endsWith('/modules')) {
                    return [
                      {'id': 'm1', 'title': 'Test module'},
                    ];
                  }
                  if (path.endsWith('/lessons')) {
                    return [
                      {
                        'id': 'l1',
                        'title': 'Test lesson',
                        'contentText': 'Original notes',
                        'publicationStatus': 'DRAFT',
                      },
                    ];
                  }
                  return <Map<String, dynamic>>[];
                },
                submit: (_, body) async => body,
                update: (_, body) async {
                  if (failSave) throw StateError('Offline');
                  writes.add(body);
                  return body;
                },
                onPreview: (_, _, _) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final notes = find.widgetWithText(TextField, 'Original notes');
    await tester.enterText(notes, 'Notes to preserve');
    await tester.pump();
    await navigator.currentState!.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Save your lesson changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Notes to preserve'), findsOneWidget);
    await navigator.currentState!.maybePop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save and continue'));
    await tester.pumpAndSettle();
    expect(find.text('Notes to preserve'), findsOneWidget);
    expect(find.byType(TeacherCourseWorkspace), findsOneWidget);
    expect(writes, isEmpty);
    failSave = false;
    await navigator.currentState!.maybePop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save and continue'));
    await tester.pumpAndSettle();
    expect(find.text('Course home'), findsOneWidget);
    expect(find.byType(TeacherCourseWorkspace), findsNothing);
    expect(writes.single['contentText'], 'Notes to preserve');
  });

  testWidgets('created module is visible despite active outline filters', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var createAttempts = 0;
    final creation = Completer<Map<String, dynamic>>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TeacherCourseWorkspace(
              load: (path) async => path == '/api/teaching/courses'
                  ? [
                      {'id': 'c1', 'title': 'Sample course'},
                    ]
                  : <Map<String, dynamic>>[],
              submit: (path, body) async {
                expect(path, '/api/courses/c1/modules');
                createAttempts++;
                if (createAttempts == 1) throw StateError('Connection failed');
                return creation.future;
              },
              update: (_, body) async => body,
              onPreview: (_, _, _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('outline-search')),
      'missing',
    );
    await tester.tap(find.byKey(const ValueKey('outline-status')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Published').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add module'));
    await tester.pumpAndSettle();
    final workspace = tester.state<TeacherCourseWorkspaceState>(
      find.byType(TeacherCourseWorkspace),
    );
    expect(await workspace.canLeave(), isFalse);
    await workspace.openCourse({'id': 'c2', 'title': 'Another course'});
    await workspace.add();
    expect(workspace.course!['id'], 'c1');
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a title of at least two characters.'),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'New module',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('Your title is still here'), findsOneWidget);
    expect(find.text('New module'), findsOneWidget);
    expect(createAttempts, 1);
    await tester.tap(find.text('Create'));
    await tester.pump();
    expect(createAttempts, 2);
    expect(await workspace.canLeave(), isFalse);
    expect(find.text('Creating...'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Creating...'),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
          .onPressed,
      isNull,
    );
    creation.complete({'id': 'm1', 'title': 'New module', 'position': 1});
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('New module'), findsOneWidget);
    expect(await workspace.canLeave(), isTrue);
    expect(find.text('All statuses'), findsOneWidget);
    expect(
      find.text('Filtered outline. Clear filters to reorder.'),
      findsNothing,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('outline-search')))
          .controller!
          .text,
      isEmpty,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow outline survives expansion and status filtering', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PageStorage(
              bucket: _ExpansionStateBucket(),
              child: TeacherCourseWorkspace(
                load: (path) async {
                  if (path == '/api/teaching/courses') {
                    return [
                      {'id': 'c1', 'title': 'Sample course'},
                    ];
                  }
                  if (path.endsWith('/modules')) {
                    return [
                      {'id': 'm1', 'title': 'Practice module', 'position': 1},
                    ];
                  }
                  if (path.endsWith('/lessons')) {
                    return [
                      {
                        'id': 'l1',
                        'title': 'Practice lesson',
                        'publicationStatus': 'DRAFT',
                      },
                    ];
                  }
                  return <Map<String, dynamic>>[];
                },
                submit: (_, body) async => body,
                update: (_, body) async => body,
                onPreview: (_, _, _) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (var i = 0; i < 2; i++) {
      await tester.ensureVisible(find.text('Practice module').first);
      await tester.tap(find.text('Practice module').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    for (final label in ['Draft', 'All statuses']) {
      final filter = find.byKey(const ValueKey('outline-status'));
      await tester.ensureVisible(filter);
      await tester.tap(filter);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('lesson-l1')), findsOneWidget);
    }
  });

  testWidgets('edits stay in workspace and save to selected lesson', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final writes = <Map<String, dynamic>>[];
    var failSave = false;
    Future<dynamic> load(String path) async {
      if (path == '/api/teaching/courses') {
        return [
          {'id': '1', 'title': 'Sample course'},
        ];
      }
      if (path.endsWith('/modules')) {
        return [
          {'id': '2', 'title': 'Getting started', 'position': 1},
        ];
      }
      if (path.endsWith('/lessons')) {
        return [
          {
            'id': '3',
            'title': 'Sample lesson',
            'contentText': 'Original notes',
            'publicationStatus': 'DRAFT',
          },
          {
            'id': '4',
            'title': 'Second lesson',
            'contentText': 'Second notes',
            'publicationStatus': 'DRAFT',
          },
        ];
      }
      return <Map<String, dynamic>>[];
    }

    Widget app() => MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PageStorage(
            bucket: _ExpansionStateBucket(),
            child: TeacherCourseWorkspace(
              load: load,
              submit: (_, body) async => body,
              update: (path, body) async {
                if (failSave) throw StateError('Simulated connection failure');
                writes.add({'path': path, ...body});
                return body;
              },
              onPreview: (_, _, _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Course outline'), findsOneWidget);
    expect(find.text('Edit lesson'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Total lessons')).dy,
      lessThan(tester.getTopLeft(find.text('Selected course')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Selected course')).dy,
      lessThan(tester.getTopLeft(find.text('Course outline')).dy),
    );
    for (var attempt = 0; attempt < 2; attempt++) {
      await tester.tap(find.text('Getting started'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Getting started'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('lesson-3')), findsOneWidget);
    }
    await tester.enterText(
      find.widgetWithText(TextField, 'Original notes'),
      'Revised notes',
    );
    await tester.pump();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('lesson-3')));
    await tester.pumpAndSettle();
    expect(find.text('Save your lesson changes?'), findsNothing);
    expect(find.text('Revised notes'), findsOneWidget);
    expect(find.text('Unsaved changes'), findsOneWidget);
    expect(writes, isEmpty);
    await tester.enterText(
      find.byKey(const ValueKey('outline-search')),
      'second',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('lesson-3')), findsNothing);
    expect(find.byKey(const ValueKey('lesson-4')), findsOneWidget);
    expect(find.text('Revised notes'), findsOneWidget);
    expect(find.text('Unsaved changes'), findsOneWidget);
    for (final list in tester.widgetList<ReorderableListView>(
      find.byType(ReorderableListView),
    )) {
      list.onReorder(0, 1);
    }
    expect(writes, isEmpty);
    await tester.enterText(
      find.byKey(const ValueKey('outline-search')),
      'missing',
    );
    await tester.pumpAndSettle();
    expect(
      find.text('No modules or lessons match these filters.'),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const ValueKey('outline-search')), '');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('outline-status')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Published').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('lesson-3')), findsNothing);
    expect(find.text('Revised notes'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('outline-status')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All statuses').last);
    await tester.pumpAndSettle();
    final lessonList = tester
        .widgetList<ReorderableListView>(find.byType(ReorderableListView))
        .last;
    lessonList.onReorder(0, 2);
    await tester.pumpAndSettle();
    expect(writes.single['path'], '/api/courses/modules/2/lessons/order');
    expect(writes.single['ids'], ['4', '3']);
    expect(writes.single['expectedIds'], ['3', '4']);
    expect(find.text('Revised notes'), findsOneWidget);
    expect(find.text('Unsaved changes'), findsOneWidget);
    writes.clear();
    await tester.pumpWidget(app());
    await tester.pump();
    expect(find.text('Revised notes'), findsOneWidget);
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(writes.single['path'], '/api/courses/lessons/3');
    expect(writes.single['contentText'], 'Revised notes');
    expect(find.text('Unsaved changes'), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextField, 'Revised notes'),
      'Keep these changes',
    );
    await tester.ensureVisible(find.text('Second lesson'));
    await tester.tap(find.text('Second lesson'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Keep these changes'), findsOneWidget);

    failSave = true;
    await tester.tap(find.text('Second lesson'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save and continue'));
    await tester.pumpAndSettle();
    expect(find.text('Keep these changes'), findsOneWidget);
    expect(find.text('Unsaved changes'), findsOneWidget);
    expect(find.textContaining('Your edits are still here'), findsOneWidget);

    failSave = false;
    await tester.tap(find.text('Second lesson'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save and continue'));
    await tester.pumpAndSettle();
    expect(writes.last['path'], '/api/courses/lessons/3');
    expect(writes.last['contentText'], 'Keep these changes');
    expect(find.text('Second notes'), findsOneWidget);
    expect(find.text('Unsaved changes'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('lesson-3')));
    await tester.pumpAndSettle();
    expect(find.text('Keep these changes'), findsOneWidget);

    const formattedNotes =
        '  First paragraph with  two spaces.\n\n'
        '    Indented practice step.\n';
    await tester.enterText(
      find.widgetWithText(TextField, 'Keep these changes'),
      formattedNotes,
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(writes.last['contentText'], formattedNotes);
    await tester.ensureVisible(find.text('Second lesson'));
    await tester.tap(find.text('Second lesson'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lesson-3')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, formattedNotes), findsOneWidget);

    final savedWriteCount = writes.length;
    await tester.enterText(
      find.widgetWithText(TextField, formattedNotes),
      'Unwanted changes',
    );
    await tester.tap(find.text('Second lesson'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Second notes'), findsOneWidget);
    expect(find.text('Unsaved changes'), findsNothing);
    expect(writes.length, savedWriteCount);
    await tester.tap(find.byKey(const ValueKey('lesson-3')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, formattedNotes), findsOneWidget);
    expect(find.text('Unwanted changes'), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextField, formattedNotes),
      '$formattedNotes ',
    );
    await tester.pump();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, '$formattedNotes '),
      formattedNotes,
    );
    await tester.pump();
    expect(find.text('Unsaved changes'), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextField, 'Sample lesson'),
      'Changed title',
    );
    await tester.pump();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Changed title'),
      'Sample lesson',
    );
    await tester.pump();
    expect(find.text('Unsaved changes'), findsNothing);
    await tester.ensureVisible(find.text('Second lesson'));
    await tester.tap(find.text('Second lesson'));
    await tester.pumpAndSettle();
    expect(find.text('Save your lesson changes?'), findsNothing);
    expect(find.text('Second notes'), findsOneWidget);
    expect(writes.length, savedWriteCount);
    expect(tester.takeException(), isNull);
  });
}
