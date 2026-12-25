import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghorb/src/app/app_layout.dart';
import 'package:ghorb/src/app/directory_page.dart';
import 'package:ghorb/src/core/session.dart';
import 'package:ghorb/src/data/directory.dart';
import 'package:http/http.dart' as http;

import 'map_tiles.dart';
import 'session_test.dart' show Store, client, pair;

http.Response ok(Json data) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
final place = {
  'id': '1',
  'lat': 30.0,
  'lon': 31.0,
  'kind': 'place',
  'category': 'مطعم',
  'neighborhood': 'المعادي',
  'status': 'unverified',
  'reviews': 0,
  'name': 'تجربة',
  'description': 'وصف',
  'saved': '1',
};
http.Response fake(http.Request r, [String role = 'user']) {
  final path = r.url.path;
  if (path.endsWith('/me')) {
    return ok({'role': role, 'fullName': 'تجربة', 'governorateId': '1'});
  }
  if (path.endsWith('/centers')) {
    return ok({
      'items': [
        {'id': '1', 'name': 'القاهرة', 'lat': 30, 'lon': 31},
      ],
    });
  }
  if (path.endsWith('/directory')) {
    return ok({
      'items': [place],
    });
  }
  if (path.contains('/items/')) return ok(place);
  return ok({'items': []});
}

Future<SessionController> login(
  Future<http.Response> Function(http.Request) fn,
) async {
  final s = client(Store(), fn);
  await s.restore();
  await s.login(pair('A'), s.generation);
  return s;
}

void main() {
  test(
    'late search and detail replies cannot overwrite newer filters or errors',
    () async {
      final old = Completer<http.Response>(),
          sent = Completer<void>(),
          detail = Completer<http.Response>();
      final session = await login((r) async {
        if (r.url.queryParameters['q'] == 'old') {
          sent.complete();
          return old.future;
        }
        if (r.url.path.contains('/items/')) return detail.future;
        if (r.url.queryParameters['q'] == 'fail') {
          throw http.ClientException('offline');
        }
        return fake(r);
      });
      final m = DirectoryController(DirectoryRepository(session))
        ..query = 'old';
      final first = m.open('explore');
      await sent.future;
      m.query = 'new';
      await m.open('explore');
      old.complete(ok({'items': []}));
      await first;
      expect(records(m.result).single['name'], 'تجربة');
      final delayed = m.detail(place);
      m.query = 'fail';
      await m.open('explore');
      detail.complete(ok(place));
      await delayed;
      expect(m.result, isEmpty);
      expect(m.error, isNotNull);
      await session.clear();
      await session.login(pair('B'), session.generation);
      await m.open('home');
      expect(m.result, isEmpty);
      expect(m.error, isNotNull);
    },
  );
  test(
    'saved and checklist flags accept numeric and mysql2 string results',
    () {
      for (final yes in [1, '1', true]) {
        expect(flag(yes), isTrue);
      }
      for (final no in [0, '0', false, null]) {
        expect(flag(no), isFalse);
      }
    },
  );
  test('new controller reloads saved state and guide from server', () async {
    var saved = false, done = false;
    final s = await login((r) async {
      if (r.method == 'PUT') {
        final b = jsonDecode(r.body);
        if (r.url.path.endsWith('guide/1')) {
          done = b['done'];
        } else {
          saved = b['saved'];
        }
        return ok({});
      }
      if (r.url.path.endsWith('/guide')) {
        return ok({
          'items': [
            {'done': done ? 1 : 0},
          ],
        });
      }
      if (r.url.queryParameters['saved'] == '1') {
        return ok({
          'items': [if (saved) place],
        });
      }
      return fake(r);
    });
    final m = DirectoryController(DirectoryRepository(s));
    await m.open('home');
    await m.save('saved/place/1', {'saved': true});
    await m.save('guide/1', {'done': true});
    m.dispose();
    final fresh = DirectoryController(DirectoryRepository(s));
    await fresh.open('saved');
    expect(records(fresh.result).single['id'], '1');
    await fresh.open('guide');
    expect(records(fresh.result).single['done'], 1);
  });
  for (final tab in ['explore', 'map']) {
    testWidgets('minimum rating applies and clears on compact RTL $tab', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final queries = <Map<String, String>>[];
      final s = await login((r) async {
        if (r.url.path.endsWith('/directory')) {
          final q = r.url.queryParameters;
          queries.add(q);
          if (q.containsKey('minRating')) {
            return ok({'items': []});
          }
          return ok({
            'items': [place],
            'next': 20,
          });
        }
        return fake(r);
      });
      await tester.pumpWidget(
        SessionScope(
          session: s,
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: DirectoryPage(
                  tab,
                  key: ValueKey(tab),
                  tileFactory: FakeTiles.new,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(find.text('التالي'));
      expect(queries.last['offset'], '20');
      await tap(find.text('تصفية النتائج'));
      await tap(find.text('4 ★'));
      expect(queries.last['minRating'], '4');
      expect(queries.last['offset'], '0');
      expect(find.text('لا توجد نتائج'), findsOneWidget);
      expect(find.text('تجربة'), findsNothing);
      await tap(find.byTooltip('مسح التقييم'));
      expect(queries.last.containsKey('minRating'), isFalse);
      expect(queries.last['offset'], '0');
      expect(find.text('تجربة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  for (final role in ['user', 'provider', 'admin']) {
    testWidgets('compact RTL role controls $role and map selection', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final paths = <String>[];
      final s = await login((r) async {
        paths.add(r.url.path);
        return fake(r, role);
      });
      Future<void> page(String tab) async {
        await tester.pumpWidget(
          SessionScope(
            session: s,
            child: MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: DirectoryPage(
                    tab,
                    key: ValueKey(tab),
                    tileFactory: FakeTiles.new,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await page('home');
      expect(
        find.text('إدارة خدماتي'),
        role == 'provider' ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('مراجعة مقدمي الخدمات'),
        role == 'admin' ? findsOneWidget : findsNothing,
      );
      await page('map');
      final pin = find.byKey(const ValueKey('place-1'));
      await tester.ensureVisible(pin);
      await tester.pumpAndSettle();
      await tester.tap(pin);
      await tester.pumpAndSettle();
      expect(paths.last, '/api/v1/directory/items/place/1');
      expect(find.text('وصف'), findsOneWidget);
      expect(find.text('إزالة من المفضلة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
