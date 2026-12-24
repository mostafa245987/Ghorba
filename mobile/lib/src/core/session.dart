import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../app/auth_api.dart';

typedef Json = Map<String, dynamic>;

class ApiFailure implements Exception {
  final String code;
  const ApiFailure(this.code);
  static String message(Object? error) =>
      switch (error is ApiFailure ? error.code : '') {
        'invalid_location' => 'اختر محافظة ومنطقة متطابقتين',
        'invalid_input' => 'راجع البيانات المطلوبة',
        'invalid_photo' => 'أدخل رابط صورة صالحاً يبدأ بـ https://',
        'not_pending' => 'لم يعد الحجز قيد الانتظار. حدّث التفاصيل لمعرفة حالته',
        'immutable_booking_terms' => 'يمكن تعديل الصورة فقط. لتغيير الوصف أو العنوان أو الموعد، ألغِ الحجز ثم احجز من جديد',
        'multiple_photos' => 'لا يمكن استبدال عدة صور برابط واحد',
        'invalid_title' => 'اكتب عنواناً لا يتجاوز 180 حرفاً',
        'invalid_session' => 'انتهت الجلسة. سجّل الدخول من جديد',
        'address_in_use' => 'العنوان مرتبط بحجز ولا يمكن حذفه',
        'storage' => 'تعذّر الوصول للتخزين الآمن. أعد المحاولة',
        'rate_limited' => 'انتظر قليلاً وأعد المحاولة',
        'retry' || 'idempotency_conflict' => 'تعارض في البيانات. حدّث الصفحة',
        'forbidden' => 'ليس لديك صلاحية لهذا الإجراء',
        'not_found' => 'هذا السجل غير متاح',
        'hold_expired' => 'انتهت مهلة تثبيت الموعد. أعد الحجز',
        'slot_unavailable' => 'هذا الموعد لم يعد متاحاً',
        'slot_full' => 'هذا الموعد ممتلئ',
        'slot_conflict' => 'يتعارض الموعد مع موعد آخر',
        'invalid_transition' => 'هذا الإجراء غير مسموح في الحالة الحالية',
        'invalid_state' => 'الحالة الحالية لا تسمح بهذا الإجراء',
        'invoice_overflow' => 'إجمالي الفاتورة يتجاوز الحد المسموح',
        'private_contact' => 'احذف رقم الهاتف أو البريد الإلكتروني قبل النشر',
        'pin_reissue_required' => 'اطلب كود وصول جديداً',
        'pin_expired' => 'انتهت صلاحية كود الوصول. اطلب كوداً جديداً',
        'pin_locked' => 'تم قفل المحاولات. اطلب كوداً جديداً',
        'already_paid' => 'الفاتورة مدفوعة بالفعل',
        'not_issued' => 'الفاتورة لم تُصدر بعد',
        'invoice_issued' => 'لا يمكن تعديل فاتورة صدرت',
        'already_issued' => 'الفاتورة صدرت بالفعل',
        'already_claimed' => 'تم تسجيل طلب الضمان بالفعل',
        'already_reviewed' => 'تم تقييم هذا الحجز بالفعل',
        'not_completed' => 'التقييم متاح بعد إكمال الحجز فقط',
        'dispute_exists' => 'يوجد نزاع مسجل على هذه الفاتورة',
        'already_refunded' => 'تم رد المبلغ بالفعل',
        'disputed' => 'الفاتورة عليها نزاع مفتوح',
        'provider_unavailable' => 'مقدم الخدمة غير متاح حالياً',
        'closed' => 'لا يمكن مراسلة حجز مغلق',
        'network' => 'تعذر الاتصال بالخادم. تحقق من الشبكة وأعد المحاولة',
        _ => 'تعذر إتمام الطلب. أعد المحاولة',
      };
}

class ApiClient {
  final http.Client client;
  final String base;
  ApiClient(this.client, this.base);

  Future<Json> send(
    String method,
    String path, {
    String? access,
    Json? body,
    String? key,
  }) async {
    if (base.isEmpty) throw const ApiFailure('configuration');
    final request = http.Request(method, Uri.parse('$base$path'))
      ..followRedirects = false;
    if (access != null) request.headers['Authorization'] = 'Bearer $access';
    if (key != null) request.headers['Idempotency-Key'] = key;
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    late http.Response response;
    try {
      response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      throw const ApiFailure('network');
    }
    if (response.statusCode == 204) return {};
    if (response.statusCode == 401) {
      throw ApiFailure(
        response.headers['x-session-expired'] == '1'
            ? 'expired'
            : 'invalid_session',
      );
    }
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiFailure(data['error']['code'] as String);
      }
      return data;
    } on ApiFailure {
      rethrow;
    } catch (_) {
      throw const ApiFailure('bad_response');
    }
  }
}

abstract interface class TokenStore {
  Future<String?> read();
  Future<void> save(String? refresh);
}

// Web and other targets never persist a token. Android uses the OS-backed vault.
class PlatformStore implements TokenStore {
  static const vault = FlutterSecureStorage();
  final String key;
  PlatformStore(String base)
    : key = 'ghorba.refresh.${base64Url.encode(utf8.encode(base))}';
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  @override
  Future<String?> read() async {
    if (!supported) return null;
    try {
      return await vault.read(key: key);
    } catch (_) {
      throw const ApiFailure('storage');
    }
  }

  @override
  Future<void> save(String? refresh) async {
    if (!supported) return;
    try {
      if (refresh == null) {
        await vault.delete(key: key);
      } else {
        await vault.write(key: key, value: refresh);
      }
    } catch (_) {
      throw const ApiFailure('storage');
    }
  }
}

enum Phase { restoring, offline, signedOut, signedIn, signingOut, locked }

class SessionController extends ChangeNotifier {
  final ApiClient api;
  final TokenStore store;
  SessionController(this.api, this.store);
  factory SessionController.live() => SessionController(
    ApiClient(AuthApi.client, AuthApi.base),
    PlatformStore(AuthApi.base),
  );
  Phase phase = Phase.restoring;
  String? notice;
  String? _access, _refresh;
  int _generation = 0;
  Future<void>? _rotation;
  Future<void> _writes = Future.value();
  int get generation => _generation;
  void guard(int expected) {
    if (expected != _generation) throw const ApiFailure('stale');
  }

  void _state(Phase value) {
    phase = value;
    notifyListeners();
  }

  Future<void> _store(String? value) {
    final next = _writes.then((_) => store.save(value));
    _writes = next.catchError((Object _) {});
    return next;
  }

  Future<void> _install(Json data, int epoch) async {
    guard(epoch);
    final access = data['accessToken'], refresh = data['refreshToken'];
    if (access is! String ||
        refresh is! String ||
        access.isEmpty ||
        refresh.isEmpty) {
      throw const ApiFailure('bad_response');
    }
    await _store(refresh);
    guard(epoch);
    _access = access;
    _refresh = refresh;
  }

  Future<void> login(Json result, int epoch) async {
    guard(epoch);
    if (phase != Phase.signedOut) throw const ApiFailure('stale');
    try {
      await _install(result, epoch);
    } on ApiFailure catch (e) {
      if (e.code == 'storage' && epoch == _generation) {
        try {
          await api.send('POST', '/auth/logout', access: result['accessToken']);
        } catch (_) {}
        if (epoch == _generation) {
          await clear(ApiFailure.message(e));
        }
      }
      rethrow;
    }
    _generation++;
    notice = null;
    _state(Phase.signedIn);
  }

  Future<void> restore() async {
    final epoch = ++_generation;
    _state(Phase.restoring);
    try {
      final refresh = await store.read();
      guard(epoch);
      if (refresh == null) {
        _state(Phase.signedOut);
        return;
      }
      _refresh = refresh;
      await _renew(epoch);
      guard(epoch);
      notice = null;
      _state(Phase.signedIn);
    } catch (e) {
      if (epoch != _generation) return;
      notice = ApiFailure.message(e);
      _state(Phase.offline);
    }
  }

  Future<void> _renew(int epoch) {
    guard(epoch);
    return _rotation ??= _rotate(epoch).whenComplete(() {
      if (epoch == _generation) _rotation = null;
    });
  }

  Future<void> _rotate(int epoch) async {
    try {
      final pair = await api.send(
        'POST',
        '/auth/refresh',
        body: {'refreshToken': _refresh},
      );
      await _install(pair, epoch);
    } on ApiFailure catch (e) {
      guard(epoch);
      if (e.code == 'invalid_session' || e.code == 'storage') {
        await clear(ApiFailure.message(e));
      }
      rethrow;
    }
  }

  Future<Json> request(
    String method,
    String path, {
    Json? body,
    String? key,
  }) async {
    if (phase != Phase.signedIn) throw const ApiFailure('stale');
    final epoch = _generation;
    final access = _access;
    void current() {
      guard(epoch);
      if (phase != Phase.signedIn) {
        throw const ApiFailure('stale');
      }
    }

    Future<Json> send(String? token) =>
        api.send(method, path, access: token, body: body, key: key);
    try {
      Json result;
      try {
        result = await send(access);
      } on ApiFailure catch (e) {
        current();
        if (e.code != 'expired' && e.code != 'invalid_session') rethrow;
        if (access == _access) {
          // The server can retire this token before the vault saves its replacement.
          final pending = _rotation;
          if (pending != null) {
            await pending;
          } else if (e.code == 'expired') {
            await _renew(epoch);
          } else {
            rethrow;
          }
        }
        current();
        if (access == _access) rethrow;
        result = await send(_access);
      }
      current();
      return result;
    } on ApiFailure catch (e) {
      current();
      if (e.code == 'invalid_session' || e.code == 'expired') {
        await clear(ApiFailure.message(e));
      }
      rethrow;
    }
  }

  Future<void> clear([String? warning]) async {
    final epoch = ++_generation;
    _access = null;
    _refresh = null;
    _rotation = null;
    notice = warning;
    try {
      await _store(null);
      guard(epoch);
      _state(Phase.signedOut);
    } catch (_) {
      if (epoch != _generation) return;
      notice = ApiFailure.message(const ApiFailure('storage'));
      _state(Phase.locked);
    }
  }

  Future<void> logout() async {
    if (phase != Phase.signedIn) return;
    final epoch = _generation;
    _state(Phase.signingOut);
    String? warning;
    try {
      await _rotation;
      guard(epoch);
      try {
        await api.send('POST', '/auth/logout', access: _access);
      } on ApiFailure catch (e) {
        if (e.code != 'expired') rethrow;
        await _renew(epoch);
        guard(epoch);
        await api.send('POST', '/auth/logout', access: _access);
      }
    } catch (_) {
      warning = 'تم الخروج محلياً. تعذّر تأكيد إلغاء الجلسة على الخادم';
    } finally {
      if (epoch == _generation) await clear(warning);
    }
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }
}
