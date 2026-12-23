import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghorb/src/core/session.dart';
import 'package:ghorb/src/data/account.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class Store implements TokenStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> save(String? refresh) async {
    value = refresh;
  }
}

Json pair(String account) => {
  'accessToken': 'access-$account',
  'refreshToken': 'refresh-$account',
};
http.Response expired() =>
    http.Response('{}', 401, headers: {'x-session-expired': '1'});
SessionController client(
  Store store,
  Future<http.Response> Function(http.Request) fn,
) => SessionController(
  ApiClient(MockClient(fn), 'http://127.0.0.1:31985'),
  store,
);
final stale = throwsA(isA<ApiFailure>().having((e) => e.code, 'code', 'stale'));

void main() {
  test('concurrent requests share a single renewal and retry once', () async {
    final store = Store();
    var rotations = 0;
    final gate = Completer<void>();
    final s = client(store, (r) async {
      if (r.url.path == '/auth/refresh') {
        rotations++;
        expect(jsonDecode(r.body), {'refreshToken': 'refresh-A'});
        await gate.future;
        return http.Response(jsonEncode(pair('B')), 200);
      }
      if (r.headers['authorization'] == 'Bearer access-A') return expired();
      expect(r.headers['authorization'], 'Bearer access-B');
      return http.Response('{}', 200);
    });
    await s.restore();
    await s.login(pair('A'), s.generation);
    final pending = Future.wait(
      List.generate(5, (_) => s.request('GET', '/api/v1/me')),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    gate.complete();
    await pending;
    expect(rotations, 1);
    expect(store.value, 'refresh-B');
  });
  test('second expiry stops retry loop, clears refresh token', () async {
    var count = 0;
    final store = Store();
    final s = client(store, (r) async {
      count++;
      return r.url.path == '/auth/refresh'
          ? http.Response(jsonEncode(pair('B')), 200)
          : expired();
    });
    await s.restore();
    await s.login(pair('A'), s.generation);
    await expectLater(
      s.request('POST', '/api/v1/me/addresses'),
      throwsA(isA<ApiFailure>()),
    );
    expect(count, 3);
    expect(store.value, isNull);
    expect(s.phase, Phase.signedOut);
  });
  test('suspension rejects session without renewal', () async {
    final store = Store();
    final s = client(store, (r) async {
      expect(r.url.path, '/api/v1/me');
      return http.Response('{}', 401);
    });
    await s.restore();
    await s.login(pair('A'), s.generation);
    await expectLater(
      s.request('GET', '/api/v1/me'),
      throwsA(isA<ApiFailure>()),
    );
    expect(store.value, isNull);
    expect(s.phase, Phase.signedOut);
  });
  for (final result in ['success', 'error', 'renewal']) {
    test('delayed $result cannot cross accounts', () async {
      final store = Store();
      final delayed = Completer<http.Response>();
      final began = Completer<void>();
      final s = client(store, (r) async {
        if (result == 'renewal' && r.url.path != '/auth/refresh') {
          return expired();
        }
        began.complete();
        return delayed.future;
      });
      await s.restore();
      await s.login(pair('A'), s.generation);
      final pending = expectLater(s.request('GET', '/api/v1/me'), stale);
      await began.future;
      await s.clear();
      await s.login(pair('B'), s.generation);
      delayed.complete(
        http.Response(jsonEncode(pair('A')), result == 'error' ? 401 : 200),
      );
      await pending;
      expect(s.phase, Phase.signedIn);
      expect(store.value, 'refresh-B');
    });
  }
  test('failed logout wipes credentials and shows a warning', () async {
    final store = Store();
    final s = client(store, (r) async {
      expect(r.url.path, '/auth/logout');
      throw http.ClientException('offline');
    });
    await s.restore();
    await s.login(pair('A'), s.generation);
    await s.logout();
    expect(store.value, isNull);
    expect(s.phase, Phase.signedOut);
    expect(s.notice, isNotNull);
  });
  test(
    'network loss on restore blocks UI, retry rotates the saved token',
    () async {
      final store = Store()..value = 'refresh-A';
      var offline = true;
      final s = client(store, (r) async {
        if (offline) throw http.ClientException('offline');
        return http.Response(jsonEncode(pair('B')), 200);
      });
      await s.restore();
      expect(s.phase, Phase.offline);
      expect(store.value, 'refresh-A');
      offline = false;
      await s.restore();
      expect(s.phase, Phase.signedIn);
      expect(store.value, 'refresh-B');
    },
  );
  test(
    'account data stays empty on transport failure, with no mock fallback',
    () async {
      final s = client(
        Store(),
        (r) async => throw http.ClientException('offline'),
      );
      await s.restore();
      await s.login(pair('A'), s.generation);
      final controller = AccountController(AccountRepository(s));
      await controller.load();
      expect(controller.error, isNotNull);
      expect(controller.profile, isNull);
      expect(controller.addresses, isEmpty);
    },
  );
}
