import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/session.dart';

class Locations {
  final ApiClient api;
  Locations(this.api);
  Future<List<Json>> load([String? gov]) async {
    final data = await api.send(
      'GET',
      '/api/v1/governorates${gov == null ? '' : '/$gov/neighborhoods'}',
    );
    return (data['items'] as List).map((item) {
      if (item is! Json || item['id'] is! String || item['name'] is! String) {
        throw const ApiFailure('bad_response');
      }
      return item;
    }).toList();
  }
}

class AccountRepository {
  final SessionController session;
  AccountRepository(this.session);
  static const path = '/api/v1/me';
  Future<Json> profile() async {
    final value = await session.request('GET', path);
    if ([
      'id',
      'fullName',
      'phone',
      'governorate',
      'governorateId',
    ].any((field) => value[field] is! String)) {
      throw const ApiFailure('bad_response');
    }
    return value;
  }

  Future<List<Json>> addresses() async {
    final data = await session.request('GET', '$path/addresses');
    return (data['items'] as List).map((a) {
      if (a is! Json ||
          [
            'id',
            'label',
            'streetDetails',
            'governorateId',
            'neighborhoodId',
          ].any((field) => a[field] is! String)) {
        throw const ApiFailure('bad_response');
      }
      return a;
    }).toList();
  }

  static String newKey() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<Json> update(Json values) =>
      session.request('PATCH', path, body: values);
  Future<Json> saveAddress(Json values, String? id, String key) => id == null
      ? session.request('POST', '$path/addresses', body: values, key: key)
      : session.request('PATCH', '$path/addresses/$id', body: values);
  Future<Json> makeDefault(String id) =>
      session.request('PUT', '$path/addresses/$id/default');
  Future<Json> remove(String id) =>
      session.request('DELETE', '$path/addresses/$id');
}

class AccountController extends ChangeNotifier {
  final AccountRepository repo;
  AccountController(this.repo);
  Json? profile;
  List<Json> addresses = [];
  bool busy = false;
  Object? error;
  bool _disposed = false;
  Future<void> load([Future<Object?> Function()? action]) async {
    if (busy) return;
    final generation = repo.session.generation;
    busy = true;
    error = null;
    notifyListeners();
    try {
      if (action != null) await action();
      repo.session.guard(generation);
      final result = await (repo.profile(), repo.addresses()).wait;
      repo.session.guard(generation);
      if (!_disposed) {
        profile = result.$1;
        addresses = result.$2;
      }
    } catch (e) {
      if (!_disposed && generation == repo.session.generation) error = e;
    } finally {
      if (!_disposed && generation == repo.session.generation) {
        busy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    profile = null;
    addresses = [];
    super.dispose();
  }
}
