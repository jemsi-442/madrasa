import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mif_app/src/admin_theme.dart';
import 'package:mif_app/src/dashboard_components.dart';
import 'package:mif_app/src/parent_portal_page.dart';
import 'package:mif_app/src/office_requests_panel.dart';
import 'package:mif_app/src/workspace.dart';

final child = <String, dynamic>{
  'id': '1',
  'fullName': 'Amina Hassan',
  'admissionNo': 'AFQ001',
  'gender': 'FEMALE',
  'status': 'ACTIVE',
  'dob': '2017-03-15',
  'joinedOn': '2023-09-01',
  'currentClass': {
    'id': '8',
    'name': 'Level 1A',
    'academicYear': '2026',
    'teacher': {'fullName': 'Teacher Ayesha'},
  },
  'branch': {'name': 'Main campus'},
  'attendance': {
    'PRESENT': 1,
    'ABSENT': 1,
    'LATE': 1,
    'EXCUSED': 1,
    'rate': 67,
    'markedDays': 4,
  },
  'quran': {'percent': 0.1, 'memorisedAyahs': 8, 'totalAyahs': 6236},
};
final sibling = {
  ...child,
  'id': '2',
  'fullName': 'Yusuf Hassan',
  'attendance': {'rate': null},
  'admissionNo': 'AFQ002',
};
const notice = {
  'title': 'Family notice',
  'message': 'Please contact the office for term dates.',
  'publishAt': '2026-09-01',
};
const guardian = {
  'fullName': 'Mariam Hassan',
  'phone': '255700000000',
  'relationship': 'Mother',
};
final session = {
  'surahId': 67,
  'ayahFrom': 1,
  'ayahTo': 8,
  'activity': 'MEMORIZATION',
  'observation': 'INDEPENDENT',
  'learnedOn': '2026-09-20',
  'teacher': {'fullName': 'Teacher Ahmad'},
};

Future<dynamic> familyLoad(String path) async {
  if (path.endsWith('/overview')) {
    return {
      'guardian': guardian,
      'month': '2026-09',
      'children': [child, sibling],
      'announcements': [notice],
    };
  }
  if (path.endsWith('/announcements')) return [notice];
  if (path.endsWith('/profile')) {
    return {
      'student': path.contains('/children/2/') ? sibling : child,
      'guardian': guardian,
      'timetable': [
        {
          'weekday': 1,
          'startsAt': '08:00',
          'endsAt': '08:45',
          'subject': 'Quran',
          'room': 'Room 1',
        },
      ],
      'courseProgress': {
        'linked': true,
        'trackedLessons': 3,
        'completedLessons': 1,
        'recent': [
          {
            'course': {'title': 'Synthetic learning course'},
            'lesson': {'title': 'Synthetic completed lesson'},
            'progressPercent': 100,
            'updatedAt': '2026-01-01T00:00:00Z',
          },
        ],
      },
    };
  }
  if (path.contains('/attendance?')) {
    return {
      'summary': child['attendance'],
      'records': [
        {'date': '2026-09-01', 'status': 'PRESENT'},
        {'date': '2026-09-02', 'status': 'LATE', 'reason': 'Traffic'},
        {'date': '2026-09-03', 'status': 'ABSENT'},
        {'date': '2026-09-04', 'status': 'EXCUSED'},
      ],
    };
  }
  if (path.contains('/quran?')) {
    return {
      'memorisedAyahs': 8,
      'totalAyahs': 6236,
      'percent': 0.1,
      'latestSession': session,
      'sessions': [session],
      'chapters': [
        {'id': 67, 'name': 'Al-Mulk', 'ayahCount': 30, 'memorisedAyahs': 8},
      ],
      'juzs': [
        for (var n = 1; n <= 30; n++)
          {'number': n, 'memorisedAyahs': n == 29 ? 8 : 0, 'totalAyahs': 431},
      ],
      'meta': {'totalItems': 21, 'totalPages': 2},
    };
  }
  if (path.endsWith('/finance')) {
    return [
      {
        'invoiceNo': 'INV-1',
        'dueDate': '2026-10-01',
        'amountDue': '10000',
        'amountPaid': '0',
        'balanceRemaining': '10000',
        'currency': 'TZS',
        'status': 'ISSUED',
        'payments': [
          {
            'status': 'PENDING',
            'reference': 'PAY-1',
            'amount': '10000',
            'currency': 'TZS',
          },
        ],
      },
    ];
  }
  throw StateError('Unexpected endpoint $path');
}

Widget host(Widget child) => MaterialApp(
  theme: adminTheme(ThemeData()),
  home: Scaffold(
    body: SingleChildScrollView(
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    ),
  ),
);
void screen(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

ParentPortalPage portal(
  int page, {
  PageLoader load = familyLoad,
  int refresh = 0,
}) => ParentPortalPage(
  key: ValueKey('parent-$page'),
  load: load,
  page: page,
  refreshToken: refresh,
  onChildSelected: (_) {},
  onOpen: (_, {childId}) {},
);

void main() {
  testWidgets(
    'opening a dashboard reply does not acknowledge it; explicit retry records it',
    (tester) async {
      screen(tester, 390);
      var read = false, attempts = 0;
      await tester.pumpWidget(
        host(
          ParentPortalPage(
            page: 0,
            load: (_) async {
              final row = {
                'id': '18',
                'reason': 'link',
                'officeReply': 'Decision',
                'replyRead': read,
              };
              return {
                'guardian': guardian,
                'children': [],
                'latestOfficeReply': row,
                'unreadOfficeReply': read ? null : row,
              };
            },
            submit: (path, body) async {
              expect(path, '/api/parent-portal/office-requests/18/read');
              attempts++;
              if (attempts == 1) throw StateError('offline');
              read = true;
              return {'id': '18', 'replyRead': true};
            },
            onChildSelected: (_) {},
            onOpen: (_, {childId}) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unread office reply'));
      await tester.pumpAndSettle();
      expect(attempts, 0);
      final mark = find.text('Mark as read');
      await tester.ensureVisible(mark);
      await tester.tap(mark);
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not mark'), findsOneWidget);
      await tester.tap(mark);
      await tester.pumpAndSettle();
      expect(find.text('Latest office reply'), findsOneWidget);
      expect(find.text('Unread office reply'), findsNothing);
      expect(attempts, 2);
    },
  );
  testWidgets(
    'phone dashboard opens the latest family reply before a child is linked',
    (tester) async {
      screen(tester, 320);
      await tester.pumpWidget(
        host(
          portal(
            0,
            load: (path) async {
              expect(path, '/api/parent-portal/workspace/dashboard/overview');
              return {
                'guardian': guardian,
                'children': [],
                'latestOfficeReply': {
                  'id': '21',
                  'reason': 'link',
                  'studentId': null,
                  'updatedAt': '2026-11-30',
                  'officeReply': 'Please confirm the admission number.',
                  'nextStep': 'Bring the registration slip.',
                },
              };
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Request #21'), findsOneWidget);
      expect(find.text('Please confirm the admission number.'), findsNothing);
      await tester.tap(find.text('Latest office reply'));
      await tester.pumpAndSettle();
      expect(find.text('Please confirm the admission number.'), findsOneWidget);
      expect(find.text('Bring the registration slip.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'school updates search and sort family notices without changing child context',
    (tester) async {
      screen(tester, 1440);
      final destinations = <String>[];
      await tester.pumpWidget(
        host(
          ParentPortalPage(
            page: 4,
            childId: '2',
            onOpen: (page, {childId}) => destinations.add('$page:$childId'),
            onChildSelected: (_) {},
            load: (path) async => path.endsWith('/announcements')
                ? [
                    {
                      ...notice,
                      'title': 'Term opening',
                      'message': 'Registration is open.',
                      'audience': 'ALL',
                    },
                    {
                      ...notice,
                      'title': 'Family meeting',
                      'message': 'Visit the library.',
                      'publishAt': '2026-08-14',
                      'audience': 'PARENTS',
                    },
                  ]
                : await familyLoad(path),
          ),
        ),
      );
      await tester.pumpAndSettle();
      double y(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(y('Term opening'), lessThan(y('Family meeting')));
      await tester.tap(find.text('Newest first').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Oldest first').last);
      await tester.pumpAndSettle();
      expect(y('Family meeting'), lessThan(y('Term opening')));
      await tester.enterText(find.byType(TextField), ' LIBRARY ');
      await tester.pumpAndSettle();
      expect(find.text('Showing 1 of 2 updates'), findsOneWidget);
      expect(find.text('Term opening'), findsNothing);
      await tester.enterText(find.byType(TextField), 'no match');
      await tester.pumpAndSettle();
      expect(find.text('No updates match your search.'), findsOneWidget);
      await tester.tap(find.text('Show all updates'));
      await tester.pumpAndSettle();
      expect(find.text('Showing 2 updates'), findsOneWidget);
      for (final link in ['Messages', 'My Children', 'Support']) {
        await tester.tap(find.text(link));
      }
      expect(destinations, ['7:2', '1:2', '6:2']);
    },
  );

  testWidgets(
    'school updates handles an empty family feed without inventing an announcement',
    (tester) async {
      screen(tester, 390);
      await tester.pumpWidget(
        host(
          portal(
            4,
            load: (path) async => path.endsWith('/overview')
                ? {'children': [], 'guardian': guardian}
                : [],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('No published notices for your family.'),
        findsOneWidget,
      );
      expect(find.text('Showing 0 updates'), findsOneWidget);
      expect(find.text('No linked child'), findsOneWidget);
      expect(find.text('Messages'), findsNothing);
      expect(find.text('Support'), findsOneWidget);
    },
  );

  testWidgets(
    'payments separates invoice totals from pending attempts and keeps actions scoped',
    (tester) async {
      screen(tester, 1440);
      final calls = <String>[], destinations = <String>[];
      await tester.pumpWidget(
        host(
          ParentPortalPage(
            page: 5,
            childId: '2',
            load: (path) {
              calls.add(path);
              return familyLoad(path);
            },
            onChildSelected: (_) {},
            onOpen: (page, {childId}) => destinations.add('$page:$childId'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('TZS 0'), findsOneWidget);
      expect(find.text('PAY-1'), findsNothing);
      await tester.tap(find.text('Payment history'));
      await tester.pumpAndSettle();
      expect(find.text('PAY-1'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();
      expect(calls.where((s) => s.endsWith('/students/2/finance')).length, 2);
      expect(find.text('PAY-1'), findsOneWidget);
      await tester.tap(find.text('Support'));
      await tester.tap(find.text('Messages'));
      expect(destinations, ['6:2', '7:2']);
    },
  );

  testWidgets(
    'payments distinguishes empty records and avoids totals across currencies',
    (tester) async {
      screen(tester, 1440);
      final records = <Map<String, dynamic>>[];
      await tester.pumpWidget(
        host(
          portal(
            5,
            load: (path) async =>
                path.endsWith('/finance') ? records : await familyLoad(path),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('—'), findsNWidgets(3));
      expect(find.text('No invoices issued for this child.'), findsOneWidget);
      for (final currency in ['TZS', 'USD']) {
        records.add({
          'currency': currency,
          'invoiceNo': 'INV-$currency',
          'status': 'PENDING',
          'amountDue': '1.25',
          'amountPaid': '0.00',
          'balanceRemaining': '1.25',
          'payments': [],
        });
      }
      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();
      expect(find.text('See amounts by currency below'), findsNWidgets(3));
      expect(find.text('Billed: TZS 1.25'), findsOneWidget);
      expect(find.text('Billed: USD 1.25'), findsOneWidget);
    },
  );

  testWidgets(
    'support filters answers and opens messages for the selected child',
    (tester) async {
      screen(tester, 1440);
      int? dest;
      String? recipient;
      await tester.pumpWidget(
        host(
          ParentPortalPage(
            page: 6,
            childId: '2',
            load: familyLoad,
            onChildSelected: (_) {},
            onOpen: (page, {childId}) {
              dest = page;
              recipient = childId;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Not issued yet'), findsOneWidget);
      expect(find.text(guardian['fullName']!), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'attendance');
      await tester.pumpAndSettle();
      expect(find.text('Can I mark attendance?'), findsOneWidget);
      expect(find.text('How do I link my child?'), findsNothing);
      await tester.enterText(find.byType(TextField), 'unmatched topic');
      await tester.pumpAndSettle();
      expect(find.textContaining('No matching help topics'), findsOneWidget);
      await tester.tap(find.text('Reports & messages'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('View messages'));
      await tester.tap(find.text('View messages'));
      expect(dest, 7);
      expect(recipient, '2');
    },
  );

  testWidgets(
    'support without a linked child keeps office and verified-link guidance available',
    (tester) async {
      screen(tester, 390);
      await tester.pumpWidget(
        host(
          portal(
            6,
            load: (_) async => {
              'guardian': {...guardian, 'familyLoginId': 'FAM-TEST'},
              'children': [],
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('FAM-TEST'), findsOneWidget);
      expect(find.text('Open Messages'), findsNothing);
      expect(find.text('Contact support'), findsOneWidget);
      await tester.tap(find.text('Request child link'));
      await tester.pumpAndSettle();
      expect(find.text('Contact the school office'), findsOneWidget);
      expect(find.text('Call'), findsNWidgets(2));
      expect(find.text('Copy number'), findsNWidgets(2));
      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = call.arguments['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final copyAlternative = find.text('Copy number').last;
      await tester.ensureVisible(copyAlternative);
      await tester.tap(copyAlternative);
      await tester.pumpAndSettle();
      expect(copied, '+255 683 186 987');
      expect(find.text('Copied +255 683 186 987.'), findsOneWidget);
      expect(find.text('Verification required'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Contact the school office'), findsNothing);
      final profileUpdate = find.text('Request profile update');
      await tester.ensureVisible(profileUpdate);
      await tester.tap(profileUpdate);
      await tester.pumpAndSettle();
      expect(find.textContaining('verify your identity'), findsOneWidget);
      expect(find.textContaining('before linking the child'), findsNothing);
      expect(find.text('Copy number'), findsNWidgets(2));
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'parent sends a link request on a phone and retries without a duplicate',
    (tester) async {
      screen(tester, 390);
      final writes = <Map<String, dynamic>>[];
      await tester.pumpWidget(
        host(
          ParentPortalPage(
            page: 1,
            childId: '2',
            load: familyLoad,
            onChildSelected: (_) {},
            onOpen: (_, {childId}) {},
            submit: (path, body) async {
              expect(path, '/api/parent-portal/office-requests');
              writes.add(body);
              if (writes.length == 1) throw StateError('response lost');
              return {'id': '17'};
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Request child link'));
      await tester.pumpAndSettle();
      expect(writes, isEmpty);
      final field = find.widgetWithText(TextField, 'Request details');
      await tester.enterText(field, 'Please verify a new child link.');
      await tester.pumpAndSettle();
      for (var attempt = 0; attempt < 2; attempt++) {
        final button = find.text('Send to school office');
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(writes, hasLength(attempt + 1));
        if (attempt == 0) {
          expect(
            find.textContaining('Delivery not confirmed.'),
            findsOneWidget,
          );
        }
      }
      expect(find.textContaining('Request #17 received'), findsOneWidget);
      expect(writes[0], writes[1]);
      expect(writes.first['reason'], 'link');
      expect(writes.first.containsKey('studentId'), isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'office reviews a received request without altering a child record',
    (tester) async {
      var status = 'RECEIVED';
      String? reply, next;
      await tester.pumpWidget(
        host(
          OfficeRequestsPanel(
            load: (_) async => {
              'items': [
                {
                  'id': '17',
                  'body': 'Synthetic request',
                  'reason': 'link',
                  'status': status,
                  'officeReply': reply,
                  'nextStep': next,
                  'parent': {'id': '1', 'fullName': 'Synthetic parent'},
                },
              ],
            },
            review: (path, body) async {
              expect(path, '/api/parent-portal/office-requests/17/status');
              status = body['status'] as String;
              reply = body['officeReply'] as String?;
              next = body['nextStep'] as String?;
              return {'status': status};
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final action in ['Start review', 'Close request']) {
        await tester.tap(find.text(action));
        await tester.pumpAndSettle();
      }
      final send = find.text('Send reply and close');
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(status, 'IN_REVIEW');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Reply to parent'),
        'We reviewed your request.',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Next step (optional)'),
        'Bring your registration slip.',
      );
      await tester.ensureVisible(send);
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(status, 'CLOSED');
      expect(find.text('We reviewed your request.'), findsOneWidget);
      expect(find.text('Bring your registration slip.'), findsOneWidget);
      expect(find.textContaining('|  Closed'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'parent can read an office decision and recognises older requests without replies',
    (tester) async {
      screen(tester, 390);
      await tester.pumpWidget(
        host(
          OfficeRequestsPanel(
            load: (_) async => {
              'items': [
                {
                  'id': '19',
                  'status': 'CLOSED',
                  'reason': 'link',
                  'body': 'Synthetic request',
                  'officeReply': 'Your link was verified.',
                  'nextStep': 'Open My Children.',
                },
                {
                  'id': '18',
                  'status': 'CLOSED',
                  'reason': 'link',
                  'body': 'Older synthetic request',
                },
              ],
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your link was verified.'), findsOneWidget);
      expect(find.text('Open My Children.'), findsOneWidget);
      expect(
        find.text('No office reply was recorded for this request.'),
        findsOneWidget,
      );
      expect(find.text('Close request'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reports opens school services for the selected sibling', (
    tester,
  ) async {
    screen(tester, 320);
    final visits = <(int, String?)>[];
    await tester.pumpWidget(
      host(
        ParentPortalPage(
          page: 9,
          childId: '2',
          onChildSelected: (_) {},
          load: (path) async {
            if (path.endsWith('/overview')) return familyLoad(path);
            expect(path, '/api/student-reports/children/2?page=1');
            return {
              'items': [],
              'meta': {'totalItems': 0, 'latestPublishedOn': null},
            };
          },
          onOpen: (page, {childId}) => visits.add((page, childId)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No reports published yet'), findsOneWidget);
    final contact = find.text('Contact school →');
    await tester.ensureVisible(contact);
    await tester.tap(contact);
    await tester.pumpAndSettle();
    expect(find.text('Report enquiry'), findsOneWidget);
    expect(find.text('Copy number'), findsNWidgets(2));
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('No reports published yet'), findsOneWidget);
    for (final label in ['Academic Progress', 'Messages']) {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(visits, [(8, '2'), (7, '2')]);
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 1440.0]) {
    testWidgets(
      'academic results and destinations retain the selected child at $width',
      (tester) async {
        screen(tester, width);
        final visits = <(int, String?)>[];
        await tester.pumpWidget(
          host(
            ParentPortalPage(
              page: 8,
              childId: '2',
              load: (path) async {
                if (path.contains('/academic?')) {
                  expect(
                    path,
                    startsWith('/api/assessments/children/2/academic?year='),
                  );
                  return {'subjects': [], 'records': [], 'average': null};
                }
                return familyLoad(path);
              },
              onChildSelected: (_) {},
              onOpen: (page, {childId}) => visits.add((page, childId)),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Results for Yusuf Hassan'), findsOneWidget);
        for (final label in [
          'Open Messages',
          'View reports',
          "Qur'an Progress",
        ]) {
          await tester.ensureVisible(find.text(label));
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
        }
        expect(visits, [(7, '2'), (9, '2'), (3, '2')]);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final page in [8, 3]) {
    testWidgets(
      'progress page $page ignores a previous child thread on phone',
      (tester) async {
        screen(tester, 390);
        final pending = Completer<String>();
        final requests = <(String, String)>[], visits = <(String, String)>[];
        Future<void> showChild(String id) async {
          await tester.pumpWidget(
            host(
              ParentPortalPage(
                page: page,
                childId: id,
                load: (path) async {
                  if (path.endsWith('/overview')) {
                    return {
                      'children': [
                        for (final student in [child, sibling])
                          {
                            ...student,
                            'currentClass': {
                              'teacher': {
                                'id': 't${student['id']}',
                                'fullName': 'Class teacher ${student['id']}',
                              },
                            },
                          },
                      ],
                    };
                  }
                  if (path.contains('/academic?')) {
                    return {'subjects': [], 'records': []};
                  }
                  return familyLoad(path);
                },
                openTeacherThread: (student, teacher) async {
                  requests.add((student, teacher));
                  return student == '1' ? await pending.future : 'thread-2';
                },
                onThreadReady: (student, thread) =>
                    visits.add((student, thread)),
                onChildSelected: (_) {},
                onOpen: (_, {childId}) => fail('Expected direct conversation'),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        Future<void> ask() async {
          final button = find.text('Ask class teacher');
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.pump();
        }

        await showChild('1');
        await ask();
        await showChild('2');
        pending.complete('thread-1');
        await tester.pumpAndSettle();
        expect(visits, isEmpty);
        expect(
          find.text('Current class teacher: Class teacher 2'),
          findsOneWidget,
        );
        await ask();
        await tester.pumpAndSettle();
        expect(requests, [('1', 't1'), ('2', 't2')]);
        expect(visits, [('2', 'thread-2')]);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'dashboard shows the unread shortcut only for its child and opens that thread',
    (tester) async {
      screen(tester, 390);
      final visits = <(String, String)>[];
      Future<void> show(String id, {bool unread = true}) async {
        await tester.pumpWidget(
          host(
            ParentPortalPage(
              load: (path) async {
                expect(path, '/api/parent-portal/workspace/dashboard/overview');
                return {
                  'guardian': guardian,
                  'children': [
                    child,
                    {...sibling, if (unread) 'unreadTeacherThreadId': '41'},
                  ],
                };
              },
              refreshToken: unread ? 0 : 1,
              page: 0,
              childId: id,
              onChildSelected: (_) {},
              onOpen: (_, {childId}) => fail('Expected a specific thread'),
              onThreadReady: (child, thread) => visits.add((child, thread)),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show('1');
      final alert = find.text('Unread teacher message');
      expect(alert, findsNothing);
      await show('2');
      await tester.ensureVisible(alert);
      await tester.tap(alert);
      expect(visits, [('2', '41')]);
      await show('2', unread: false);
      expect(alert, findsNothing);
    },
  );

  testWidgets('overview actions retain the selected child', (tester) async {
    screen(tester, 1440);
    final opened = <(int, String?)>[];
    await tester.pumpWidget(
      host(
        ParentPortalPage(
          load: familyLoad,
          page: 0,
          childId: '2',
          onChildSelected: (_) {},
          onOpen: (page, {childId}) => opened.add((page, childId)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final label in [
      'View profile',
      "Qur'an progress",
      'Academic progress',
      'Learning reports',
      'View all',
      'Attendance',
      'Payments',
      'Messages',
      'Support',
    ]) {
      final action = find.text(label).last;
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
    }
    expect(opened, [
      (1, '2'),
      (3, '2'),
      (8, '2'),
      (9, '2'),
      (4, '2'),
      (2, '2'),
      (5, '2'),
      (7, '2'),
      (6, '2'),
    ]);
    expect(tester.takeException(), isNull);
  });

  for (final hasRecords in [false, true]) {
    testWidgets(
      'overview distinguishes missing Quran data from zero: $hasRecords',
      (tester) async {
        screen(tester, 1440);
        await tester.pumpWidget(
          host(
            portal(
              0,
              load: (path) async => {
                'guardian': guardian,
                'month': '2026-09',
                'children': [
                  {
                    ...child,
                    'quran': hasRecords
                        ? {
                            'percent': 0,
                            'memorisedAyahs': 0,
                            'totalAyahs': 6236,
                          }
                        : <String, dynamic>{},
                  },
                ],
                'announcements': [notice],
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('null%'), findsNothing);
        expect(
          find.text(
            'No memorisation records are available for this child yet.',
          ),
          hasRecords ? findsNothing : findsOneWidget,
        );
        expect(
          find.text('0 ayahs recorded as independently memorised'),
          hasRecords ? findsOneWidget : findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final width in [390.0, 1440.0]) {
    testWidgets('selected child panels adapt to $width', (tester) async {
      screen(tester, width);
      await tester.pumpWidget(host(portal(1)));
      await tester.pumpAndSettle();
      final first = tester.getTopLeft(find.text('Child profile'));
      final second = tester.getTopLeft(find.text('Learning & reports'));
      if (width >= 1100) {
        expect(second.dy, first.dy);
        expect(second.dx, greaterThan(first.dx));
      } else {
        expect(second.dx, first.dx);
        expect(second.dy, greaterThan(first.dy));
      }
      expect(tester.takeException(), isNull);
    });
  }

  test(
    'parent navigation exposes implemented pages, never admin endpoints',
    () {
      final sections = sectionsForRole('PARENT');
      expect(sections.map((s) => s.title), [
        'Dashboard',
        'My Children',
        'Attendance',
        "Qur'an Progress",
        'School updates',
        'Payments',
        'Support',
        'Messages',
        'Academic Progress',
        'Reports',
      ]);
      expect(sections.any((s) => s.path.contains('/admin/')), isFalse);
    },
  );

  testWidgets('My Children shortcuts use the selected sibling', (tester) async {
    screen(tester, 1440);
    final opened = <(int, String?)>[];
    await tester.pumpWidget(
      host(
        ParentPortalPage(
          page: 1,
          childId: '2',
          load: familyLoad,
          onChildSelected: (_) {},
          onOpen: (page, {childId}) => opened.add((page, childId)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('AFQ002'), findsOneWidget);
    expect(find.text('AFQ001'), findsNothing);
    for (final hint in [
      'View recorded learning',
      'See subject progress',
      'View attendance records',
      'View published reports',
      'Contact your madrasa',
      'View payment information',
      'Get help',
    ]) {
      await tester.ensureVisible(find.text(hint));
      await tester.tap(find.text(hint));
      await tester.pumpAndSettle();
    }
    expect(opened, [
      (3, '2'),
      (8, '2'),
      (2, '2'),
      (9, '2'),
      (7, '2'),
      (5, '2'),
      (6, '2'),
    ]);
  });

  for (final width in [320.0, 768.0, 1440.0]) {
    testWidgets('all parent pages fit at $width', (tester) async {
      screen(tester, width);
      for (var page = 0; page < 7; page++) {
        await tester.pumpWidget(host(portal(page)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Page $page at $width');
      }
    });
  }

  testWidgets(
    'attendance refresh, month navigation and corrections stay scoped to the child',
    (tester) async {
      screen(tester, 1440);
      final paths = <String>[];
      await tester.pumpWidget(
        host(
          ParentPortalPage(
            page: 2,
            childId: '2',
            onChildSelected: (_) {},
            onOpen: (_, {childId}) =>
                fail('Office contact should not navigate away'),
            load: (path) async {
              if (!path.contains('/attendance?')) return familyLoad(path);
              paths.add(path);
              return {
                'summary': {'PRESENT': 0, 'ABSENT': 0, 'LATE': 0, 'EXCUSED': 0},
                'records': [],
              };
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final currentMonth = paths.single;
      expect(currentMonth, contains('/children/2/attendance?month='));
      expect(find.text('No records this month'), findsOneWidget);
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      final previousMonth = paths.last;
      expect(previousMonth, isNot(currentMonth));
      await tester.tap(find.text('Refresh records'));
      await tester.pumpAndSettle();
      expect(paths, [currentMonth, previousMonth, previousMonth]);
      await tester.tap(find.text('Contact school office'));
      await tester.pumpAndSettle();
      expect(find.text('Attendance correction'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(paths, [currentMonth, previousMonth, previousMonth]);
      await tester.tap(find.text('This month'));
      await tester.pumpAndSettle();
      expect(paths.last, currentMonth);
    },
  );

  testWidgets('calendar distinguishes unmarked from absent and holidays', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      host(
        FamilyAttendanceCalendar(
          tiled: true,
          month: DateTime(2026, 9),
          records: const [
            {'date': '2026-09-01T00:00:00.000Z', 'status': 'LATE'},
            {'date': '2026-09-02', 'status': 'ABSENT'},
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel(RegExp('2026-09-01: Late')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('2026-09-02: Absent')), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('2026-09-03: No record')),
      findsOneWidget,
    );
    expect(find.text('No School'), findsNothing);
    semantics.dispose();
  });

  testWidgets(
    'child selector changes scoped request and hides old data while loading',
    (tester) async {
      screen(tester, 1200);
      String? selected;
      final paths = <String>[];
      final waiting = Completer<dynamic>();
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) => ParentPortalPage(
              page: 5,
              childId: selected,
              load: (path) {
                paths.add(path);
                return path.contains('/students/2/finance')
                    ? waiting.future
                    : familyLoad(path);
              },
              onChildSelected: (id) => setState(() => selected = id),
              onOpen: (_, {childId}) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('INV-1'), findsOneWidget);
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yusuf Hassan').last);
      await tester.pump();
      expect(paths, contains('/api/parent-portal/students/2/finance'));
      expect(find.text('INV-1'), findsNothing);
      waiting.complete([]);
      await tester.pumpAndSettle();
      expect(find.text('No invoices issued for this child.'), findsOneWidget);
    },
  );

  testWidgets(
    'switching children keeps profile open and removes previous child details',
    (tester) async {
      screen(tester, 1440);
      String? selected;
      final waiting = Completer<dynamic>();
      final paths = <String>[];
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) => ParentPortalPage(
              page: 1,
              childId: selected,
              load: (path) {
                paths.add(path);
                return path.endsWith('/children/2/profile')
                    ? waiting.future
                    : familyLoad(path);
              },
              onChildSelected: (id) => setState(() => selected = id),
              onOpen: (_, {childId}) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('View profile').first);
      await tester.pumpAndSettle();
      expect(find.text('AFQ001'), findsOneWidget);
      await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yusuf Hassan').last);
      await tester.pump();
      expect(
        paths,
        contains('/api/parent-portal/workspace/children/2/profile'),
      );
      expect(find.text('AFQ001'), findsNothing);
      waiting.complete(
        await familyLoad('/api/parent-portal/workspace/children/2/profile'),
      );
      await tester.pumpAndSettle();
      expect(find.text('AFQ002'), findsOneWidget);
      expect(find.text('All children'), findsOneWidget);
      expect(find.text('View profile'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'profile loads safe details and timetable; child linking requires office',
    (tester) async {
      screen(tester, 1440);
      final paths = <String>[];
      await tester.pumpWidget(
        host(
          portal(
            1,
            load: (path) {
              paths.add(path);
              return familyLoad(path);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('View profile').first);
      await tester.pumpAndSettle();
      expect(
        paths,
        contains('/api/parent-portal/workspace/children/1/profile'),
      );
      expect(find.text('Teacher Ayesha'), findsOneWidget);
      expect(find.text('Course activity'), findsOneWidget);
      expect(find.text('Synthetic completed lesson'), findsOneWidget);
      expect(find.text('Marked complete by learner'), findsOneWidget);
      expect(find.text('Monday'), findsOneWidget);
      await tester.tap(find.text('Request child link'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Staff must verify'), findsOneWidget);
      expect(find.text('Save student'), findsNothing);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      final correction = find.text('Request a correction');
      await tester.ensureVisible(correction);
      await tester.tap(correction);
      await tester.pumpAndSettle();
      expect(find.textContaining('check the correction'), findsOneWidget);
      expect(find.textContaining('before linking the child'), findsNothing);
      expect(find.text('Call'), findsNWidgets(2));
    },
  );

  testWidgets('empty Quran history keeps message action scoped on a phone', (
    tester,
  ) async {
    screen(tester, 320);
    final visits = <(int, String?)>[];
    await tester.pumpWidget(
      host(
        ParentPortalPage(
          page: 3,
          childId: '2',
          load: (path) async {
            if (path.endsWith('/overview')) return familyLoad(path);
            expect(
              path,
              '/api/parent-portal/workspace/children/2/quran?page=1',
            );
            return {
              'memorisedAyahs': 0,
              'totalAyahs': 6236,
              'percent': 0,
              'totalSessions': 0,
              'latestSession': null,
              'chapters': [],
              'juzs': [],
              'sessions': [],
              'meta': {'page': 1, 'totalItems': 0, 'totalPages': 0},
            };
          },
          onChildSelected: (_) {},
          onOpen: (page, {childId}) => visits.add((page, childId)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No sessions recorded yet'), findsOneWidget);
    expect(find.text('No learning history yet'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    await tester.ensureVisible(find.text('Open Messages'));
    await tester.tap(find.text('Open Messages'));
    await tester.pumpAndSettle();
    expect(visits, [(7, '2')]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Quran switches views and requests next history page', (
    tester,
  ) async {
    screen(tester, 1440);
    final paths = <String>[];
    await tester.pumpWidget(
      host(
        portal(
          3,
          load: (path) {
            paths.add(path);
            return familyLoad(path);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('By Surah'));
    await tester.pumpAndSettle();
    expect(find.text('67. Al-Mulk'), findsOneWidget);
    await tester.tap(find.text('67. Al-Mulk'));
    await tester.pumpAndSettle();
    expect(find.text('8 of 30 ayahs independently memorised'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Next'));
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(paths.last, '/api/parent-portal/workspace/children/1/quran?page=2');
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Revision'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Revision'));
    await tester.pumpAndSettle();
    expect(
      paths.last,
      '/api/parent-portal/workspace/children/1/quran?page=1&activity=REVISION',
    );
    expect(find.text('Save progress'), findsNothing);
  });

  testWidgets(
    'refresh removes an unlinked child profile and explains the change',
    (tester) async {
      screen(tester, 1440);
      var refresh = 0;
      var linked = true;
      late StateSetter update;
      final paths = <String>[];
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return ParentPortalPage(
                page: 1,
                childId: '1',
                refreshToken: refresh,
                load: (path) async {
                  paths.add(path);
                  if (path.endsWith('/overview')) {
                    return {
                      'guardian': guardian,
                      'children': linked ? [child, sibling] : [sibling],
                    };
                  }
                  return familyLoad(path);
                },
                onChildSelected: (_) {},
                onOpen: (_, {childId}) {},
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('View profile').first);
      await tester.pumpAndSettle();
      expect(find.text('AFQ001'), findsOneWidget);
      paths.clear();
      update(() {
        linked = false;
        refresh++;
      });
      await tester.pumpAndSettle();
      expect(find.text('AFQ001'), findsNothing);
      expect(
        find.textContaining('previously selected child is no longer available'),
        findsOneWidget,
      );
      expect(find.text('View profile'), findsOneWidget);
      expect(
        paths.where((path) => path.endsWith('/children/1/profile')),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('empty family has office guidance, no invented metrics', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        portal(
          0,
          load: (_) async => {
            'guardian': guardian,
            'children': [],
            'announcements': [],
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('No children are linked yet'), findsOneWidget);
    expect(find.text('96%'), findsNothing);
    expect(find.text('Request child link'), findsOneWidget);
    final contactOffice = find.text('Contact school office');
    await tester.ensureVisible(contactOffice);
    await tester.tap(contactOffice);
    await tester.pumpAndSettle();
    expect(find.text('Family sign-in number').hitTestable(), findsOneWidget);
    expect(find.text('Call'), findsNWidgets(2));
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No children are linked yet'), findsOneWidget);
  });

  testWidgets('overview errors can retry without showing sample records', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      host(
        portal(
          0,
          load: (path) {
            if (++calls == 1) return Future.error(StateError('offline'));
            return familyLoad(path);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Amina Hassan'), findsNothing);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Learning overview'), findsOneWidget);
  });
}
