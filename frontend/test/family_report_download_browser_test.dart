@TestOn('browser')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mif_app/src/api_client.dart';
import 'package:mif_app/src/report_preview.dart';
import 'package:web/web.dart' as web;

void main() {
  testWidgets(
    'an open report explains a temporary failure and withdrawal inside the reader',
    (t) async {
      var attempts = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showPublishedReport(
                  context,
                  {
                    'publishedOn': '2026-09-21',
                    'snapshot': {
                      'student': {'fullName': 'Synthetic child'},
                      'period': {'name': 'Synthetic term'},
                    },
                  },
                  (path) async {
                    expect(path, '/api/student-reports/children/1/8/pdf');
                    throw ApiException(
                      'Sample response',
                      ++attempts == 1 ? 0 : 404,
                    );
                  },
                  '/api/student-reports/children/1/8/pdf',
                  reportLabel: 'Synthetic term',
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      await t.tap(find.text('Download PDF'));
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.textContaining('Check your connection'),
        ),
        findsOneWidget,
      );
      await t.tap(find.text('Retry download'));
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.textContaining('no longer available'),
        ),
        findsOneWidget,
      );
      expect(attempts, 2);
    },
  );
  testWidgets(
    'family PDF retries only a temporary error and ignores a previous child response',
    (t) async {
      final downloads = <String>[];
      final listener = ((web.Event event) {
        final target = event.target;
        if (target != null && target.isA<web.HTMLAnchorElement>()) {
          event.preventDefault();
          downloads.add((target as web.HTMLAnchorElement).download);
        }
      }).toJS;
      web.document.addEventListener('click', listener);
      addTearDown(() => web.document.removeEventListener('click', listener));
      var response = Completer<dynamic>();
      final paths = <String>[];
      final file = {
        'fileName': 'sample.pdf',
        'base64': base64Encode(utf8.encode('%PDF-1.4\n%%EOF')),
      };
      Widget host(String child) => MaterialApp(
        home: Scaffold(
          body: ReportPdfButton(
            load: (path) {
              paths.add(path);
              return response.future;
            },
            path: '/api/student-reports/children/$child/8/pdf',
            reportLabel: 'Family $child',
          ),
        ),
      );
      Future<void> tap(String text) async {
        await t.tap(find.text(text));
        await t.pump();
      }

      await t.pumpWidget(host('1'));
      await tap('Download PDF');
      await t.pumpWidget(host('2'));
      response.complete(file);
      await t.pumpAndSettle();
      expect(downloads, isEmpty);
      response = Completer<dynamic>();
      await tap('Download PDF');
      response.completeError(const ApiException('Offline', 0));
      await t.pumpAndSettle();
      response = Completer<dynamic>();
      await tap('Retry');
      response.complete(file);
      await t.pumpAndSettle();
      expect(downloads, ['sample.pdf']);
      expect(paths, [
        '/api/student-reports/children/1/8/pdf',
        '/api/student-reports/children/2/8/pdf',
        '/api/student-reports/children/2/8/pdf',
      ]);
      expect(find.text('Download started: Family 2'), findsOneWidget);
      await t.pump(const Duration(seconds: 31));
      await t.pumpAndSettle();
      response = Completer<dynamic>();
      await tap('Download PDF');
      response.completeError(const ApiException('Unavailable', 404));
      await t.pumpAndSettle();
      expect(find.textContaining('no longer available'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      expect(downloads, hasLength(1));
    },
  );
}
