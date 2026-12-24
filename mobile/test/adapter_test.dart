import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghorb/src/app/app_layout.dart';
import 'package:ghorb/src/app/board_page.dart';
import 'package:ghorb/src/app/booking_page.dart';
import 'package:ghorb/src/core/session.dart';
import 'package:ghorb/src/data/board.dart';
import 'package:ghorb/src/data/booking.dart';
import 'package:ghorb/src/data/directory.dart';
import 'package:http/http.dart' as http;

import 'directory_test.dart' show fake, login, ok;
import 'session_test.dart' show expired, pair, stale;

http.Response failure(int status, String code) => http.Response(
  jsonEncode({
    'error': {'code': code},
  }),
  status,
);

Matcher fails(String code) =>
    throwsA(isA<ApiFailure>().having((e) => e.code, 'code', code));

const booking = {
  'id': '8',
  'code': 'GH-8',
  'role': 'customer',
  'status': 'pending',
  'urgency': 'emergency',
  'paymentMethod': 'cash',
  'inspectionFee': '50.00',
  'service': {'name': 'إصلاح'},
  'address': {'label': 'المنزل'},
  'problemDescription': 'تسريب',
  'created': '2031-01-01T10:00:00Z',
  'version': 1,
};

const post = {
  'id': '6',
  'title': 'منزل',
  'body': 'التفاصيل',
  'is_upvoted': false,
  'is_bookmarked': false,
  'upvotes_count': 3,
  'replies_count': 1,
};

void main() {
  testWidgets(
    'existing board controls publish, refresh replies and keep answer votes explicit',
    (tester) async {
      var published = false, voted = false, replied = false, answerVote = false;
      final session = await login((r) async {
        final common = {
          'mine': false,
          'marked': false,
          'created': '2031-02-03',
        };
        final question = {
          ...post,
          ...common,
          'topic': 'housing',
          'neighborhood': 'المعادي',
          'is_upvoted': voted,
          'upvotes_count': voted ? 9 : 3,
          'replies_count': replied ? 2 : 1,
        };
        final answer = {
          ...common,
          'id': '2',
          'body': 'اقتراح',
          'votes': answerVote ? 1 : 0,
          'voted': answerVote,
        };
        final mine = {...answer, 'id': '3', 'mine': true, 'body': 'إجابتي'};
        switch ((r.method, r.url.path)) {
          case ('GET', '/api/v1/governorates/1/neighborhoods'):
            return ok({
              'items': [
                {'id': '1', 'name': 'المعادي'},
              ],
            });
          case ('GET', '/community/posts'):
            return ok({
              'posts': [
                question,
                if (published)
                  {...question, 'id': '7', 'title': 'سؤالي', 'mine': true},
              ],
            });
          case ('POST', '/community/posts'):
            expect(r.headers['idempotency-key'], isNotEmpty);
            expect(jsonDecode(r.body)['title'], 'سؤالي');
            published = true;
            return ok({
              'post': {...question, 'id': '7', 'title': 'سؤالي', 'mine': true},
            });
          case ('GET', '/community/posts/6'):
            return ok({
              'post': question,
              'replies': [answer, if (replied) mine],
            });
          case ('POST', '/community/posts/6/upvote'):
            voted = true;
            return ok({'isUpvoted': true, 'upvotesCount': 9});
          case ('PUT', '/api/v1/community/items/answer/2/vote'):
            expect(jsonDecode(r.body), {'voted': true});
            answerVote = true;
            return ok({'voted': true});
          case ('POST', '/community/posts/6/replies'):
            expect(r.headers['idempotency-key'], isNotEmpty);
            expect(jsonDecode(r.body), {'body': 'إجابتي'});
            replied = true;
            return ok({'reply': mine});
          default:
            return fake(r);
        }
      });
      await tester.pumpWidget(
        SessionScope(
          session: session,
          child: const MaterialApp(home: BoardPage()),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        final button = find.text(label).first;
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await tap('مفيد 3');
      expect(find.text('تراجع 9'), findsOneWidget);
      await tap('الإجابات (1)');
      await tap('مفيد 0');
      expect(find.text('تراجع 1'), findsOneWidget);
      await tap('أضف إجابة');
      await tester.enterText(find.byType(TextFormField).last, 'إجابتي');
      await tap('حفظ');
      expect(find.text('إجابتي'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back).first);
      await tester.pumpAndSettle();
      await tap('اطرح سؤالاً');
      await tester.enterText(find.byType(TextFormField).first, 'سؤالي');
      await tester.enterText(find.byType(TextFormField).last, 'تفاصيل');
      await tap('حفظ');
      expect(find.text('سؤالي'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  test('a cancelled result blocks a second patch and an expired session never repeats an accepted toggle', () async {
    var cancels = 0, toggles = 0;
    final session = await login((r) async {
      if (r.url.path == '/bookings/8/cancel') {
        cancels++;
        return ok({
          'booking': {...booking, 'status': 'cancelled'},
        });
      }
      if (r.url.path == '/auth/refresh') return ok(pair('B'));
      expect(r.url.path, '/community/posts/6/upvote');
      if (r.headers['authorization'] == 'Bearer access-A') return expired();
      toggles++;
      return ok({'isUpvoted': true, 'upvotesCount': 5});
    });
    final repo = BookingRepository(session);
    final result = await repo.cancelPending(booking);
    expect(result['status'], 'cancelled');
    await expectLater(repo.cancelPending(result), fails('not_pending'));
    expect(cancels, 1);
    final patch = await BoardRepository(session).toggle('6', bookmark: false);
    expect(patch['votes'], 5);
    expect(toggles, 1);
  });

  test('resident create retries only after auth rejection with the same key, lists and reads', () async {
    final keys = <String>[];
    final session = await login((r) async {
      switch (r.url.path) {
        case '/bookings':
          expect(r.method, 'POST');
          keys.add(r.headers['idempotency-key']!);
          if (keys.length == 1) {
            expect(r.headers['Authorization'], 'Bearer access-A');
            return expired();
          }
          expect(r.headers['Authorization'], 'Bearer access-B');
          expect(jsonDecode(r.body)['addressId'], '4');
          return http.Response.bytes(
            utf8.encode(jsonEncode({'booking': booking})),
            201,
          );
        case '/auth/refresh':
          return ok(pair('B'));
        case '/bookings/my':
          expect(r.url.queryParameters, {'offset': '20'});
          return ok({
            'bookings': [booking],
            'next': 40,
          });
        case '/bookings/8':
          return ok({'booking': booking});
        default:
          return fake(r);
      }
    });
    final repo = BookingRepository(session);
    final created = await repo.createBooking({
      'providerId': '1',
      'serviceId': '2',
      'addressId': '4',
      'issueTags': [],
      'problemDescription': 'Leak',
      'urgency': 'emergency',
      'paymentMethod': 'cash',
    }, key: 'once');
    expect(created, booking);
    expect(keys, ['once', 'once']);
    final page = await repo.myBookings(offset: 20);
    expect(page['next'], 40);
    expect(records(page).single, booking);
    expect(await repo.detail('8'), booking);
  });

  test(
    'photo is HTTPS only, excludes terms, and serializes with cancellation',
    () async {
      final pending = Completer<http.Response>();
      final sent = Completer<void>();
      var calls = 0;
      const link = 'https://example.invalid/p.jpg';
      final session = await login((r) async {
        calls++;
        expect(r.method, 'PATCH');
        expect(r.url.path, '/bookings/8');
        expect(jsonDecode(r.body), {'photoUrl': link});
        sent.complete();
        return pending.future;
      });
      final repo = BookingRepository(session);
      for (final url in [
        'file:///p.jpg',
        'http://example.invalid/p',
        'https://user@example.invalid/p',
        'https://',
      ]) {
        await expectLater(
          repo.updatePhoto(booking, url),
          fails('invalid_photo'),
        );
      }
      final confirmed = {...booking, 'status': 'confirmed'};
      await expectLater(
        repo.updatePhoto(confirmed, link),
        fails('not_pending'),
      );
      await expectLater(repo.cancelPending(confirmed), fails('not_pending'));
      final updating = repo.updatePhoto(booking, link);
      await sent.future;
      await expectLater(repo.cancelPending(booking), fails('retry'));
      pending.complete(
        ok({
          'booking': {...booking, 'photo_url': link},
        }),
      );
      expect((await updating)['photo_url'], link);
      expect(calls, 1);
    },
  );

  for (final role in ['customer', 'technician']) {
    for (final initial in ['pending', 'confirmed', 'en_route']) {
      testWidgets('single confirmed cancellation for $role in $initial', (
        tester,
      ) async {
        final customer = role == 'customer';
        final pendingCustomer = customer && initial == 'pending';
        final writes = <http.Request>[];
        var status = initial;
        final session = await login((r) async {
          final item = {...booking, 'role': role, 'status': status};
          if (r.method != 'GET') {
            writes.add(r);
            status = 'cancelled';
            final cancelled = {...item, 'status': status};
            return ok(pendingCustomer ? {'booking': cancelled} : cancelled);
          }
          if (r.url.path == '/bookings/8') return ok({'booking': item});
          if (r.url.path == '/api/v1/booking/bookings/8') return ok(item);
          return fake(r, customer ? 'user' : 'provider');
        });
        await tester.pumpWidget(
          SessionScope(
            session: session,
            child: const MaterialApp(home: BookingDetailPage(bookingId: '8')),
          ),
        );
        await tester.pumpAndSettle();
        final button = find.widgetWithText(FilledButton, 'إلغاء الحجز');
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        final press = tester.widget<FilledButton>(button).onPressed!;
        press();
        press();
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(
          find.textContaining('احجز من جديد'),
          pendingCustomer ? findsOneWidget : findsNothing,
        );
        expect(writes, isEmpty);
        await tester.tap(find.text('تأكيد'));
        await tester.pumpAndSettle();
        expect(writes.single.method, pendingCustomer ? 'PATCH' : 'PUT');
        expect(
          writes.single.url.path,
          pendingCustomer
              ? '/bookings/8/cancel'
              : '/api/v1/booking/bookings/8/status',
        );
        expect(jsonDecode(writes.single.body), {
          if (!pendingCustomer) 'status': 'cancelled',
          'note': 'إلغاء الحجز',
        });
        expect(button, findsNothing);
        press();
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(writes.length, 1);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
    'customer cancellation requires confirmation and refreshes after a conflict',
    (tester) async {
      var attempts = 0;
      var status = 'pending';
      final session = await login((r) async {
        switch (r.url.path) {
          case '/bookings/my':
            return ok({
              'bookings': [booking],
            });
          case '/bookings/8':
            return ok({
              'booking': {...booking, 'status': status},
            });
          case '/bookings/8/cancel':
            expect(r.method, 'PATCH');
            expect(jsonDecode(r.body), {'note': 'إلغاء الحجز'});
            attempts++;
            status = 'confirmed';
            return failure(409, 'not_pending');
          default:
            return fake(r);
        }
      });
      await tester.pumpWidget(
        SessionScope(
          session: session,
          child: const MaterialApp(home: BookingPage()),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        final button = find.text(label).last;
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await tap('التفاصيل');
      await tap('إلغاء الحجز');
      expect(find.textContaining('احجز من جديد'), findsOneWidget);
      await tap('إلغاء');
      expect(attempts, 0);
      await tap('إلغاء الحجز');
      await tap('تأكيد');
      expect(attempts, 1);
      expect(find.textContaining('لم يعد الحجز'), findsOneWidget);
      expect(find.textContaining('مؤكد'), findsWidgets);
      await tap('إلغاء الحجز');
      expect(find.textContaining('احجز من جديد'), findsNothing);
      await tap('إلغاء');
      expect(attempts, 1);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'community filters, idempotent posts and replies, detail and reply paging',
    () async {
      final session = await login((r) async {
        expect(r.headers['Authorization'], 'Bearer access-A');
        switch ((r.method, r.url.path)) {
          case ('GET', '/community/posts'):
            expect(r.url.queryParameters, {
              'city': 'القاهرة',
              'district': 'المعادي',
              'category': 'سكن وإيجارات',
              'search': 'منزل',
              'offset': '0',
            });
            return ok({
              'posts': [post],
            });
          case ('POST', '/community/posts'):
            expect(r.headers['Idempotency-Key'], 'post-key');
            final body = jsonDecode(r.body);
            expect(body['category'], 'أفضل مطاعم');
            expect(body.containsKey('topic'), false);
            return ok({'post': post});
          case ('GET', '/community/posts/6'):
            return ok({
              'post': post,
              'replies': [
                {'id': '1'},
              ],
              'next': 20,
            });
          case ('POST', '/community/posts/6/replies'):
            expect(r.headers['Idempotency-Key'], 'reply-key');
            expect(jsonDecode(r.body), {'body': 'answer'});
            return ok({
              'reply': {'id': '2'},
            });
          case ('GET', '/community/posts/6/replies'):
            expect(r.url.queryParameters['offset'], '20');
            return ok({
              'replies': [
                {'id': '2'},
              ],
            });
          case ('GET', '/api/v1/governorates/1/neighborhoods'):
            return ok({
              'items': [
                {'id': '10', 'name': 'المعادي'},
              ],
            });
          default:
            return fake(r);
        }
      });
      final repo = BoardRepository(session);
      final m = BoardController(repo)
        ..district = '10'
        ..query = 'منزل'
        ..topic = 'housing';
      addTearDown(m.dispose);
      await m.load();
      expect(records(m.result).single['votes'], 3);
      expect(records(m.result).single['answers'], 1);
      final data = {
        'governorateId': '1',
        'neighborhoodId': '10',
        'topic': 'restaurants',
        'title': 'منزل',
        'body': 'التفاصيل',
      };
      expect(
        (await repo.send('posts', data, method: 'POST', key: 'post-key'))['id'],
        '6',
      );
      expect(data['topic'], 'restaurants');
      await expectLater(
        repo.send(
          'posts',
          {...data, 'title': 'z' * 181},
          method: 'POST',
          key: 'bad',
        ),
        fails('invalid_title'),
      );
      await m.open('posts/6');
      expect(m.result['post']['id'], '6');
      expect(records(m.result).single['id'], '1');
      expect(
        (await repo.send(
          'posts/6/answers',
          {'body': 'answer'},
          method: 'POST',
          key: 'reply-key',
        ))['id'],
        '2',
      );
      await m.open('posts/6', start: 20);
      expect(m.result['post']['id'], '6');
      expect(records(m.result).single['id'], '2');
    },
  );

  test('toggles ignore double taps, use server counts and clear private saves on account switch', () async {
    var votes = 0, saves = 0;
    final session = await login((r) async {
      if (r.url.path == '/community/bookmarks') {
        return ok({
          'posts': saves.isOdd
              ? [
                  {...post, 'is_bookmarked': true},
                ]
              : [],
        });
      }
      if (r.url.path == '/community/posts/6') {
        return ok({'post': post, 'replies': []});
      }
      if (r.method == 'POST') {
        expect(jsonDecode(r.body), {});
        if (r.url.path == '/community/posts/6/upvote') {
          votes++;
          return ok({
            'isUpvoted': votes.isOdd,
            'upvotesCount': votes.isOdd ? 91 : 90,
          });
        }
        expect(r.url.path, '/community/posts/6/bookmark');
        saves++;
        return ok({'isBookmarked': saves.isOdd});
      }
      return fake(r);
    });
    final m = BoardController(BoardRepository(session));
    addTearDown(m.dispose);
    await m.open('posts/6');
    await Future.wait([m.vote('post', '6', true), m.vote('post', '6', true)]);
    expect(votes, 1);
    expect(m.result['post']['voted'], true);
    expect(m.result['post']['votes'], 91);
    await m.vote('post', '6', false);
    expect(m.result['post']['votes'], 90);
    await Future.wait([m.bookmark('6'), m.bookmark('6')]);
    expect(saves, 1);
    expect(m.result['post']['bookmarked'], true);
    await m.open('bookmarks');
    expect(records(m.result).single['bookmarked'], true);
    await m.bookmark('6');
    expect(records(m.result), isEmpty);
    await m.bookmark('6');
    await m.open('bookmarks');
    expect(records(m.result), isNotEmpty);
    await session.clear();
    expect(m.result, isEmpty);
    await session.login(pair('other'), session.generation);
    await expectLater(m.repo.bookmarks(), stale);
  });

  for (final entry in {404: 'not_found', 409: 'retry'}.entries) {
    test('toggle ${entry.key} refreshes once and retains the error', () async {
      var writes = 0, reads = 0;
      final session = await login((r) async {
        if (r.method == 'POST') {
          writes++;
          return failure(entry.key, entry.value);
        }
        if (r.url.path == '/community/posts/6') {
          reads++;
          return ok({
            'post': {...post, 'upvotes_count': reads},
            'replies': [],
          });
        }
        return fake(r);
      });
      final m = BoardController(BoardRepository(session));
      addTearDown(m.dispose);
      await m.open('posts/6');
      await m.vote('post', '6', true);
      expect(m.error, ApiFailure.message(ApiFailure(entry.value)));
      expect(m.result['post']['votes'], 2);
      expect(reads, 2);
      expect(writes, 1);
      await m.load();
      expect(m.error, isNull);
      expect(writes, 1);
    });
  }

  for (final logout in [true, false]) {
    test(
      'late reconciliation after ${logout ? 'logout' : 'navigation'} is discarded',
      () async {
        final sent = Completer<void>(), lateRead = Completer<http.Response>();
        var reads = 0;
        final session = await login((r) async {
          if (r.method == 'POST') return failure(409, 'retry');
          if (r.url.path == '/community/posts/6') {
            if (++reads == 1) return ok({'post': post, 'replies': []});
            sent.complete();
            return lateRead.future;
          }
          if (r.url.path == '/community/bookmarks') return ok({'posts': []});
          return fake(r);
        });
        final m = BoardController(BoardRepository(session));
        addTearDown(m.dispose);
        await m.open('posts/6');
        final action = m.bookmark('6');
        await sent.future;
        if (logout) {
          await session.clear();
          await session.login(pair('B'), session.generation);
        } else {
          await m.open('bookmarks');
        }
        lateRead.complete(ok({'post': post, 'replies': []}));
        await action;
        expect(
          m.error,
          logout
              ? ApiFailure.message(const ApiFailure('invalid_session'))
              : null,
        );
        expect(m.result.containsKey('post'), false);
        expect(m.busy, false);
      },
    );
  }

  test('lost toggle response reconciles by GET, and late replies cannot cross contexts', () async {
    var writes = 0;
    final delayed = Completer<http.Response>(), sent = Completer<void>();
    final session = await login((r) async {
      if (r.url.path == '/community/posts/6') {
        return ok({
          'post': {...post, 'is_bookmarked': writes > 0},
          'replies': [],
        });
      }
      if (r.url.path == '/community/posts/6/bookmark') {
        writes++;
        if (writes == 1) throw http.ClientException('offline');
        sent.complete();
        return delayed.future;
      }
      if (r.url.path == '/community/bookmarks') return ok({'posts': []});
      return fake(r);
    });
    final m = BoardController(BoardRepository(session));
    addTearDown(m.dispose);
    await m.open('posts/6');
    await m.bookmark('6');
    expect(writes, 1);
    expect(m.result['post']['bookmarked'], true);
    expect(m.error, ApiFailure.message(const ApiFailure('network')));
    final toggle = m.bookmark('6');
    await sent.future;
    await m.open('bookmarks');
    delayed.complete(ok({'isBookmarked': false}));
    await toggle;
    expect(m.view, 'bookmarks');
    expect(records(m.result), isEmpty);
    expect(m.result.containsKey('post'), false);
  });

  test('input, not found, conflict, throttling and revoked sessions reach the existing error states', () async {
    for (final entry in {
      400: 'invalid_input',
      404: 'not_found',
      409: 'retry',
      429: 'rate_limited',
      401: 'invalid_session',
    }.entries) {
      final session = await login(
        (r) async => r.url.path == '/community/posts'
            ? failure(entry.key, entry.value)
            : fake(r),
      );
      final m = BoardController(BoardRepository(session));
      await m.load();
      expect(m.error, ApiFailure.message(ApiFailure(entry.value)));
      expect(m.busy, false);
      expect(m.result, isEmpty);
      if (entry.key == 401) expect(session.phase, Phase.signedOut);
      m.dispose();
    }
  });
}
