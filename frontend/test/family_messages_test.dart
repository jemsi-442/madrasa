import 'dart:async';
import 'package:flutter/material.dart';
import 'package:mif_app/src/section_heading_band.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mif_app/src/admin_theme.dart';
import 'package:mif_app/src/api_client.dart';
import 'package:mif_app/src/family_messages_page.dart';
import 'package:mif_app/src/workspace.dart';

const student = {
  'id': '4',
  'fullName': 'Amina Hassan',
  'admissionNo': 'MIF001',
  'currentClass': {'name': 'Level 1A'},
};
const contact = {'id': '9', 'fullName': 'Teacher Ahmad'};
const other = {'id': '10', 'fullName': 'Teacher Ayesha'};
const base = '/api/family-messages';

class MessageFixture {
  final loads = <String>[];
  final writes = <(String, Map<String, dynamic>)>[];
  bool failSend = false, failHistory = false, empty = false, failRead = false;
  Completer<dynamic>? sendWait;
  Completer<dynamic>? firstThreadWait;
  Map<String, dynamic>? sendReceipt;
  final messages = <Map<String, dynamic>>[
    {
      'id': '11',
      'senderId': '9',
      'body': 'Please revise Al-Mulk.',
      'createdAt': '2026-09-27T08:00:00Z',
    },
    {
      'id': '12',
      'senderId': '1',
      'body': 'Thank you, teacher.',
      'createdAt': '2026-09-27T08:05:00Z',
    },
  ];
  Future<dynamic> load(String path) async {
    loads.add(path);
    if (path.contains('/contacts?')) {
      return {
        'items': empty
            ? []
            : [
                {'student': student, 'contact': contact},
              ],
        'meta': {'totalPages': 1},
      };
    }
    if (path.contains('/conversations?')) {
      return {
        'items': empty
            ? []
            : [
                {
                  'id': '20',
                  'student': student,
                  'contact': contact,
                  'unread': 1,
                  'latestMessage': {'body': 'Learning update'},
                },
                {
                  'id': '21',
                  'student': {
                    ...student,
                    'id': '5',
                    'fullName': 'Yusuf Hassan',
                  },
                  'contact': other,
                  'unread': 0,
                },
              ],
        'meta': {'totalPages': 2},
      };
    }
    if (path.contains('/conversations/')) {
      if (path.endsWith('/20') && firstThreadWait != null) {
        return firstThreadWait!.future;
      }
      if (failHistory) throw const ApiException('No longer available', 404);
      return {
        'id': path.contains('/21') ? '21' : '20',
        'student': path.contains('/21')
            ? {...student, 'id': '5', 'fullName': 'Yusuf Hassan'}
            : student,
        'totalMessages': messages.length,
        if (Uri.parse(path).queryParameters.containsKey('confirmSend'))
          'sendReceipt': sendReceipt,
        'contact': path.contains('/21') ? other : contact,
        'readThrough': '0',
        'otherReadThrough': '12',
        'hasOlder': !path.contains('before='),
        'nextBefore': '11',
        'messages': path.contains('before=')
            ? [
                {
                  'id': '5',
                  'senderId': '9',
                  'body': 'An earlier conversation.',
                  'createdAt': '2026-09-01T08:00:00Z',
                },
              ]
            : List.of(messages),
      };
    }
    throw StateError('Unexpected load $path');
  }

  Future<dynamic> submit(String path, Map<String, dynamic> body) async {
    writes.add((path, Map.of(body)));
    if (path.endsWith('/read')) {
      if (failRead) throw const ApiException('Offline', 0);
      return {'readThrough': body['throughId']};
    }
    if (path.endsWith('/messages')) {
      if (failSend) {
        failSend = false;
        throw const ApiException('Response lost', 0);
      }
      if (sendWait != null) await sendWait!.future;
      final message = {
        'id': '13',
        'senderId': '1',
        'body': body['body'],
        'createdAt': '2026-09-27T08:10:00Z',
      };
      messages.add(message);
      return {'message': message};
    }
    if (path.endsWith('/conversations')) return {'id': '20'};
    throw StateError('Unexpected write $path');
  }
}

Widget host(
  MessageFixture fixture, {
  GlobalKey<FamilyMessagesPageState>? pageKey,
  bool teacher = false,
  String? initialChildId,
  void Function(int, String?)? onParentOpen,
}) => MaterialApp(
  theme: adminTheme(ThemeData()),
  home: Scaffold(
    body: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FamilyMessagesPage(
          key: pageKey,
          load: fixture.load,
          submit: fixture.submit,
          userId: teacher ? '9' : '1',
          teacherMode: teacher,
          initialChildId: initialChildId,
          onParentOpen: onParentOpen,
        ),
      ),
    ),
  ),
);
void screen(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> openFirst(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Teacher Ahmad').first);
  await tester.tap(find.text('Teacher Ahmad').first);
  await tester.pumpAndSettle();
}

Future<void> click(WidgetTester tester, String text) async {
  await tester.pump();
  await tester.ensureVisible(find.text(text).first);
  await tester.tap(find.text(text).first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'teacher phone opens the child and latest message above the reply box',
    (tester) async {
      screen(tester, 390);
      tester.view.physicalSize = const Size(390, 720);
      final fixture = MessageFixture();
      await tester.pumpWidget(host(fixture, teacher: true));
      await tester.pumpAndSettle();
      expect(
        find
            .widgetWithText(WorkspacePageTitle, 'Parent Communication')
            .hitTestable(),
        findsOneWidget,
      );
      await click(tester, 'Teacher Ayesha');
      final child = find.text('Parent of Yusuf Hassan');
      expect(child.hitTestable(), findsOneWidget);
      final incoming = find.text('Thank you, teacher.');
      final field = find.byKey(const ValueKey('message-composer'));
      expect(
        tester.getBottomLeft(incoming).dy,
        lessThan(tester.getTopLeft(field).dy),
      );
      expect(incoming.hitTestable(), findsOneWidget);
      await click(tester, 'Older messages');
      expect(find.text('Viewing older messages.'), findsOneWidget);
      await click(tester, 'Latest messages');
      expect(
        find.text('Latest messages update automatically.'),
        findsOneWidget,
      );
      await click(tester, 'Back to inbox');
      expect(find.text('Recent communications').hitTestable(), findsOneWidget);
    },
  );
  testWidgets(
    'teacher filters across pages while keeping the search and draft',
    (tester) async {
      screen(tester, 1440);
      final fixture = MessageFixture();
      await tester.pumpWidget(host(fixture, teacher: true));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('message-composer'));
      await tester.enterText(field, 'Unsent note');
      final search = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == 'Search name or child...',
      );
      await tester.ensureVisible(search);
      await tester.enterText(search, 'Test family');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      final next = find.byTooltip('Next page');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text('Page 2'), findsOneWidget);
      fixture.empty = true;
      await click(tester, 'Family wrote last');
      expect(Uri.parse(fixture.loads.last).queryParameters, {
        'page': '1',
        'search': 'Test family',
        'lastSender': 'family',
      });
      expect(find.textContaining('No matching families.'), findsOneWidget);
      fixture.empty = false;
      await click(tester, 'Family wrote last');
      expect(Uri.parse(fixture.loads.last).queryParameters, {
        'page': '1',
        'search': 'Test family',
      });
      expect(tester.widget<TextField>(field).controller!.text, 'Unsent note');
      expect(fixture.writes, isEmpty);
    },
  );
  testWidgets(
    'teacher phone starts with the inbox and receives a family reply while typing',
    (tester) async {
      screen(tester, 390);
      final fixture = MessageFixture();
      await tester.pumpWidget(host(fixture, teacher: true));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Recent communications')).dy,
        lessThan(tester.getTopLeft(find.text('Compose message')).dy),
      );
      await openFirst(tester);
      expect(find.text('Parent of Amina Hassan'), findsOneWidget);
      final field = find.byKey(const ValueKey('message-composer'));
      await tester.ensureVisible(field);
      await tester.enterText(field, 'My reply to this family');
      final focus = tester
          .widget<EditableText>(
            find.descendant(of: field, matching: find.byType(EditableText)),
          )
          .focusNode;
      fixture.messages.add({
        'id': '24',
        'senderId': '1',
        'body': 'A question from the parent.',
      });
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('A question from the parent.'), findsOneWidget);
      expect(focus.hasFocus, isTrue);
      expect(
        tester.widget<TextField>(field).controller!.text,
        'My reply to this family',
      );
      expect(
        fixture.writes.where((w) => w.$2['throughId'] == '24'),
        hasLength(1),
      );
      expect(fixture.writes.where((w) => w.$1.endsWith('/messages')), isEmpty);
      await click(tester, 'Back to inbox');
      await click(tester, 'Keep draft');
      expect(find.text('Parent of Amina Hassan'), findsOneWidget);
      await click(tester, 'Send');
      final delivery = fixture.writes.singleWhere(
        (w) => w.$1.endsWith('/messages'),
      );
      expect(delivery.$1, '$base/conversations/20/messages');
      expect(delivery.$2['body'], 'My reply to this family');
      await click(tester, 'Back to inbox');
      expect(find.text('Recent communications'), findsOneWidget);
    },
  );
  testWidgets('a delayed reply cannot replace a different child conversation', (
    tester,
  ) async {
    screen(tester, 390);
    final fixture = MessageFixture();
    await tester.pumpWidget(host(fixture));
    await tester.pumpAndSettle();
    await openFirst(tester);
    final wait = fixture.firstThreadWait = Completer<dynamic>();
    await tester.pump(const Duration(seconds: 30));
    await click(tester, 'Back to inbox');
    await click(tester, 'Teacher Ayesha');
    wait.complete({
      'id': '20',
      'student': student,
      'contact': contact,
      'messages': [
        {'id': '19', 'body': 'A reply about the first child.', 'senderId': '9'},
      ],
    });
    await tester.pumpAndSettle();
    expect(find.text('About Yusuf Hassan'), findsOneWidget);
    expect(find.text('A reply about the first child.'), findsNothing);
    expect(fixture.writes.where((w) => w.$2['throughId'] == '19'), isEmpty);
  });
  testWidgets(
    'phone checks for replies without losing typing focus or sending a draft',
    (tester) async {
      screen(tester, 390);
      final fixture = MessageFixture();
      await tester.pumpWidget(host(fixture));
      await tester.pumpAndSettle();
      await openFirst(tester);
      final field = find.byKey(const ValueKey('message-composer'));
      await tester.ensureVisible(field);
      await tester.enterText(field, 'My unsent question');
      final editor = find.descendant(
        of: field,
        matching: find.byType(EditableText),
      );
      final focus = tester.widget<EditableText>(editor).focusNode;
      expect(focus.hasFocus, isTrue);
      fixture.messages.add({
        'id': '15',
        'senderId': '9',
        'body': 'A new reply.',
      });
      expect(find.text('A new reply.'), findsNothing);
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('A new reply.'), findsOneWidget);
      expect(focus.hasFocus, isTrue);
      expect(
        tester.widget<TextField>(field).controller!.text,
        'My unsent question',
      );
      expect(fixture.writes.where((w) => w.$1.endsWith('/messages')), isEmpty);
      expect(
        fixture.writes.where((w) => w.$2['throughId'] == '15'),
        hasLength(1),
      );
      fixture.failHistory = true;
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('A new reply.'), findsNothing);
      expect(
        find.text('This conversation could not be loaded.'),
        findsOneWidget,
      );
    },
  );
  testWidgets(
    'parent desktop opens the preferred child and refresh keeps the draft',
    (tester) async {
      screen(tester, 1440);
      final fixture = MessageFixture();
      final destinations = <String>[];
      await tester.pumpWidget(
        host(
          fixture,
          initialChildId: '5',
          onParentOpen: (page, childId) => destinations.add('$page:$childId'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('About Yusuf Hassan'), findsOneWidget);
      expect(fixture.loads, isNot(contains('$base/conversations/20')));
      final field = find.byKey(const ValueKey('message-composer'));
      await tester.enterText(field, 'Unsent question');
      await click(tester, 'Refresh messages');
      expect(
        tester.widget<TextField>(field).controller!.text,
        'Unsent question',
      );
      expect(fixture.writes.where((w) => w.$1.endsWith('/messages')), isEmpty);
      await click(tester, 'Support');
      await click(tester, 'School updates');
      expect(destinations, ['6:5', '4:5']);
    },
  );

  testWidgets('teacher inbox search can be cleared without losing a draft', (
    tester,
  ) async {
    screen(tester, 1440);
    final fixture = MessageFixture();
    await tester.pumpWidget(host(fixture, teacher: true));
    await tester.pumpAndSettle();
    expect(find.text('2 conversations on this page'), findsOneWidget);
    expect(find.text('1 with unread messages'), findsOneWidget);
    expect(find.text('1 unread'), findsOneWidget);
    final composer = find.byKey(const ValueKey('message-composer'));
    await tester.enterText(composer, 'Please bring your workbook.');
    final search = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'Search name or child...',
    );
    await tester.ensureVisible(search);
    await tester.enterText(search, 'Ahmad');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(fixture.loads, contains('$base/conversations?page=1&search=Ahmad'));
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(search).controller!.text, isEmpty);
    expect(
      tester.widget<TextField>(composer).controller!.text,
      'Please bring your workbook.',
    );
    expect(fixture.writes, isEmpty);
    expect(tester.takeException(), isNull);
  });
  for (final width in [390.0, 1440.0]) {
    testWidgets(
      'teacher composer and templates fit at $width and preserve draft when choosing a parent',
      (tester) async {
        screen(tester, width);
        final fixture = MessageFixture();
        await tester.pumpWidget(host(fixture, teacher: true));
        await tester.pumpAndSettle();
        for (final heading in [
          'Compose message',
          'Recent communications',
          'Message templates',
          'Verified families',
        ]) {
          expect(
            find.widgetWithText(SectionHeadingBand, heading),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);
        await click(tester, 'Class reminder');
        final composer = find.byKey(const ValueKey('message-composer'));
        final text = tester.widget<TextField>(composer).controller!.text;
        expect(text, contains('next class'));
        expect(fixture.writes, isEmpty);
        await click(tester, 'Select parent and student');
        expect(
          find.widgetWithText(SectionHeadingBand, 'New message'),
          findsOneWidget,
        );
        expect(find.text('Parent of Amina Hassan'), findsOneWidget);
        expect(find.text('Student number: MIF001'), findsOneWidget);
        final contactSearch = find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.labelText == 'Search contacts',
        );
        await tester.enterText(contactSearch, 'Ahmad');
        await click(tester, 'Find contact');
        expect(fixture.loads, contains('$base/contacts?page=1&search=Ahmad'));
        await click(tester, 'Show all contacts');
        expect(
          tester.widget<TextField>(contactSearch).controller!.text,
          isEmpty,
        );
        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Teacher Ahmad'),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(composer).controller!.text, text);
        expect(
          find.widgetWithText(SectionHeadingBand, 'Conversation history'),
          findsOneWidget,
        );
        expect(find.text('Sending to: Teacher Ahmad'), findsOneWidget);
        await click(tester, 'Clear draft');
        await click(tester, 'Keep draft');
        expect(tester.widget<TextField>(composer).controller!.text, text);
        await click(tester, 'Homework update');
        expect(find.text('Replace this draft?'), findsOneWidget);
        await click(tester, 'Keep draft');
        expect(tester.widget<TextField>(composer).controller!.text, text);
        await click(tester, 'Send');
        final sends = fixture.writes
            .where((w) => w.$1.endsWith('/messages'))
            .toList();
        expect(sends, hasLength(1));
        expect(sends.single.$2['body'], text);
        expect(
          tester
              .widget<FilledButton>(
                find
                    .ancestor(
                      of: find.text('Send'),
                      matching: find.byWidgetPredicate(
                        (widget) => widget is FilledButton,
                      ),
                    )
                    .first,
              )
              .onPressed,
          isNull,
        );
        await tester.enterText(composer, 'Temporary draft');
        await click(tester, 'Clear draft');
        await click(tester, 'Discard draft');
        expect(tester.widget<TextField>(composer).controller!.text, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }
  test(
    'private messaging belongs to parents and teachers, not other roles',
    () {
      for (final role in ['PARENT', 'TEACHER']) {
        expect(
          sectionsForRole(role).any((s) => s.path == '$base/conversations'),
          isTrue,
        );
      }
      for (final role in ['ADMIN', 'ACCOUNTANT', 'LEARNER']) {
        expect(
          sectionsForRole(role).any((s) => s.path == '$base/conversations'),
          isFalse,
        );
      }
    },
  );
  for (final width in [320.0, 768.0, 1440.0]) {
    testWidgets('inbox, conversation and contact picker fit at $width', (
      tester,
    ) async {
      screen(tester, width);
      await tester.pumpWidget(host(MessageFixture()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await openFirst(tester);
      expect(find.text('Please revise Al-Mulk.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await click(tester, 'New message');
      expect(find.text('Search contacts'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'failed send retains exact UUID and body; confirmed retry clears the draft',
    (tester) async {
      screen(tester, 1440);
      final fixture = MessageFixture()..failSend = true;
      await tester.pumpWidget(host(fixture));
      await tester.pumpAndSettle();
      await openFirst(tester);
      final composer = find.byKey(const ValueKey('message-composer'));
      await tester.enterText(composer, 'We will revise tonight.');
      await click(tester, 'Send');
      expect(find.textContaining('Delivery not confirmed.'), findsOneWidget);
      expect(
        tester.widget<TextField>(composer).controller!.text,
        'We will revise tonight.',
      );
      expect(tester.widget<TextField>(composer).readOnly, isTrue);
      await click(tester, 'Retry send');
      final sends = fixture.writes
          .where((w) => w.$1.endsWith('/messages'))
          .toList();
      expect(sends, hasLength(2));
      expect(sends[0].$2, sends[1].$2);
      expect(sends[0].$2['clientId'], matches(RegExp(r'^[a-f0-9-]{36}$')));
      expect(tester.widget<TextField>(composer).controller!.text, isEmpty);
      expect(find.text('We will revise tonight.'), findsOneWidget);
      expect(find.text('Retry send'), findsNothing);
    },
  );
  for (final teacher in [false, true]) {
    testWidgets(
      'lost send response recovers the exact receipt without resending: teacher=$teacher',
      (tester) async {
        screen(tester, 390);
        final fixture = MessageFixture()..failSend = true;
        await tester.pumpWidget(host(fixture, teacher: teacher));
        await tester.pumpAndSettle();
        await openFirst(tester);
        final field = find.byKey(const ValueKey('message-composer'));
        await tester.ensureVisible(field);
        await tester.enterText(field, 'Synthetic update');
        await click(tester, 'Send');
        final attempt = fixture.writes
            .singleWhere((w) => w.$1.endsWith('/messages'))
            .$2;
        fixture.sendReceipt = {...attempt, 'body': 'Different update'};
        await click(tester, 'Check delivery');
        expect(find.text('Retry send'), findsOneWidget);
        expect(
          tester.widget<TextField>(field).controller!.text,
          'Synthetic update',
        );
        fixture.sendReceipt = attempt;
        fixture.messages.add({
          'id': '18',
          'body': 'Synthetic update',
          'senderId': teacher ? '9' : '1',
        });
        if (teacher) {
          await click(tester, 'Refresh messages');
        } else {
          await tester.pump(const Duration(seconds: 30));
          await tester.pumpAndSettle();
        }
        expect(
          fixture.loads,
          contains('$base/conversations/20?confirmSend=${attempt['clientId']}'),
        );
        expect(
          fixture.writes.where((w) => w.$1.endsWith('/messages')),
          hasLength(1),
        );
        expect(tester.widget<TextField>(field).controller!.text, isEmpty);
        expect(find.text('Retry send'), findsNothing);
        expect(find.textContaining('Message confirmed.'), findsOneWidget);
      },
    );
  }
  testWidgets(
    'read acknowledgement uses newest displayed ID, not an unbounded read-all',
    (tester) async {
      screen(tester, 1440);
      final fixture = MessageFixture();
      await tester.pumpWidget(host(fixture));
      await tester.pumpAndSettle();
      await openFirst(tester);
      final reads = fixture.writes
          .where((w) => w.$1.endsWith('/read'))
          .toList();
      expect(reads, hasLength(1));
      expect(reads.single.$2, {'throughId': '12'});
      expect(find.textContaining('| Read'), findsOneWidget);
      await click(tester, 'Older messages');
      expect(fixture.loads, contains('$base/conversations/20?before=11'));
      expect(find.text('An earlier conversation.'), findsOneWidget);
      await click(tester, 'Latest messages');
      expect(find.text('Please revise Al-Mulk.'), findsOneWidget);
    },
  );
  testWidgets(
    'changing conversations or leaving the page requires draft confirmation',
    (tester) async {
      screen(tester, 1440);
      final key = GlobalKey<FamilyMessagesPageState>();
      await tester.pumpWidget(host(MessageFixture(), pageKey: key));
      await tester.pumpAndSettle();
      await openFirst(tester);
      final composer = find.byKey(const ValueKey('message-composer'));
      await tester.enterText(composer, 'Unsent draft');
      await click(tester, 'Teacher Ayesha');
      expect(find.text('Leave this message?'), findsOneWidget);
      await click(tester, 'Keep draft');
      expect(
        tester.widget<TextField>(composer).controller!.text,
        'Unsent draft',
      );
      final leave = key.currentState!.confirmLeave();
      await tester.pumpAndSettle();
      await click(tester, 'Discard draft');
      expect(await leave, isTrue);
      expect(tester.widget<TextField>(composer).controller!.text, isEmpty);
      await click(tester, 'Teacher Ayesha');
      expect(find.text('About Yusuf Hassan'), findsOneWidget);
    },
  );
  testWidgets('new conversation uses verified contact and student IDs', (
    tester,
  ) async {
    screen(tester, 1440);
    final fixture = MessageFixture();
    await tester.pumpWidget(host(fixture));
    await tester.pumpAndSettle();
    await click(tester, 'New message');
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Teacher Ahmad'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      fixture.writes.where((w) => w.$1.endsWith('/conversations')).single.$2,
      {'studentId': '4', 'contactId': '9'},
    );
    expect(find.text('Please revise Al-Mulk.'), findsOneWidget);
  });
  testWidgets(
    'permission failure hides composer and context instead of exposing old messages',
    (tester) async {
      screen(tester, 1440);
      final fixture = MessageFixture();
      await tester.pumpWidget(host(fixture));
      await tester.pumpAndSettle();
      await openFirst(tester);
      fixture.failHistory = true;
      await click(tester, 'Refresh messages');
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Please revise Al-Mulk.'), findsNothing);
      expect(find.byKey(const ValueKey('message-composer')), findsNothing);
      expect(find.text('Student context'), findsNothing);
    },
  );
  testWidgets(
    'empty contact directory offers office guidance without fake contacts',
    (tester) async {
      screen(tester, 768);
      final fixture = MessageFixture()..empty = true;
      await tester.pumpWidget(host(fixture));
      await tester.pumpAndSettle();
      expect(find.textContaining('No conversations found'), findsOneWidget);
      await click(tester, 'New message');
      expect(
        find.textContaining('No authorised contacts found'),
        findsOneWidget,
      );
      expect(find.text('Teacher Ahmad'), findsNothing);
    },
  );
  testWidgets('send in flight cannot be double clicked or abandoned', (
    tester,
  ) async {
    screen(tester, 1440);
    final fixture = MessageFixture()..sendWait = Completer();
    final key = GlobalKey<FamilyMessagesPageState>();
    await tester.pumpWidget(host(fixture, pageKey: key));
    await tester.pumpAndSettle();
    await openFirst(tester);
    await tester.enterText(
      find.byKey(const ValueKey('message-composer')),
      'One message',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Send'));
    await tester.tap(find.text('Send'));
    await tester.pump();
    expect(find.text('Sending...'), findsOneWidget);
    expect(await key.currentState!.confirmLeave(), isFalse);
    expect(
      fixture.writes.where((w) => w.$1.endsWith('/messages')),
      hasLength(1),
    );
    fixture.sendWait!.complete({});
    await tester.pumpAndSettle();
    expect(find.text('Send'), findsOneWidget);
  });
  testWidgets(
    'teacher mode uses the same private chat without admin controls',
    (tester) async {
      screen(tester, 1440);
      final fixture = MessageFixture()..failRead = true;
      await tester.pumpWidget(host(fixture, teacher: true));
      await tester.pumpAndSettle();
      await openFirst(tester);
      expect(find.textContaining('Only verified parents'), findsOneWidget);
      expect(find.textContaining('Read status was not saved'), findsOneWidget);
      expect(find.text('Delete conversation'), findsNothing);
    },
  );
}
