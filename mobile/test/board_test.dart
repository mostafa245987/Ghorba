import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghorb/src/app/app_layout.dart';
import 'package:ghorb/src/app/board_page.dart';
import 'package:ghorb/src/data/board.dart';
import 'package:http/http.dart' as http;

import 'directory_test.dart' show login, ok, fake;
import 'session_test.dart' show pair;

void main() {
  test('late feed and old session cannot overwrite a failed search', () async {
    final sent = Completer<void>(), reply = Completer<http.Response>();
    final session = await login((r) async {
      if (r.url.path.endsWith('/posts')) {
        if (r.url.queryParameters['search'] == 'old') {
          sent.complete();
          return reply.future;
        }
        throw http.ClientException('offline');
      }
      return fake(r);
    });
    final m = BoardController(BoardRepository(session))..query = 'old';
    final old = m.load();
    await sent.future;
    m.query = 'new';
    await m.load();
    reply.complete(
      ok({
        'items': [
          {'title': 'stale'},
        ],
      }),
    );
    await old;
    expect(m.error, isNotNull);
    expect(m.result, isEmpty);
    await session.clear();
    await session.login(pair('new'), session.generation);
    await m.open('reports');
    expect(m.error, isNotNull);
    expect(m.result, isEmpty);
  });
  for (final admin in [false, true]) {
    testWidgets('compact Arabic board 320x568 1.6 admin=$admin', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final writes = <String>[];
      final session = await login((r) async {
        final path = r.url.path;
        if (r.method != 'GET') {
          writes.add(path);
          if (!admin) {
            expect(jsonDecode(r.body)['targetId'], '42');
            expect(r.headers['idempotency-key'], isNotEmpty);
          }
          return ok({});
        }
        if (path.endsWith('/neighborhoods')) {
          return ok({
            'items': [
              {'id': '1', 'name': 'المعادي'},
            ],
          });
        }
        if (path.endsWith('/posts')) {
          return ok({
            'posts': [
              {
                'id': '42',
                'title': 'سؤال تجريبي',
                'body': 'مكتبة',
                'topic': 'study',
                'neighborhood': 'الحي',
                'mine': false,
                'marked': false,
                'upvotes_count': 1,
                'replies_count': 0,
                'is_upvoted': false,
                'is_bookmarked': false,
                'created': '2030-01-01',
              },
            ],
          });
        }
        if (path.endsWith('/queue')) {
          return ok({
            'items': [
              {
                'id': '3',
                'kind': 'post',
                'targetId': '42',
                'status': 'open',
                'category': 'spam',
                'description': 'تجربة',
                'revision': 0,
              },
            ],
          });
        }
        return fake(r, admin ? 'admin' : 'user');
      });
      await tester.pumpWidget(
        SessionScope(
          session: session,
          child: MaterialApp(
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx)
                  .copyWith(textScaler: const TextScaler.linear(1.6)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
            ),
            home: const BoardPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        final f = find.text(label);
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      expect(
        find.text('مراجعة البلاغات'),
        admin ? findsOneWidget : findsNothing,
      );
      if (admin) {
        await tap('مراجعة البلاغات');
        await tap('بدء المراجعة');
        expect(writes.single, '/api/v1/community/queue/3');
      } else {
        await tap('إبلاغ');
        await tap('إرسال البلاغ');
        expect(writes, isEmpty);
        await tester.enterText(find.byType(TextFormField).last, 'تجربة');
        await tap('إرسال البلاغ');
        expect(writes.single, '/api/v1/community/reports');
      }
      expect(tester.takeException(), isNull);
    });
  }
}
