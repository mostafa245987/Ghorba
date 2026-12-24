import 'package:flutter/foundation.dart';

import '../core/session.dart';
import 'directory.dart';

String isoDay(DateTime d) => d.toIso8601String().substring(0, 10);
String get today => isoDay(DateTime.now());

class LivingRepository {
  final SessionController session;
  final int epoch;
  LivingRepository(this.session) : epoch = session.generation;
  Future<Json> read(String path, [Map<String, String>? query]) {
    session.guard(epoch);
    return session.request(
      'GET',
      Uri(path: '/api/v1/$path', queryParameters: query).toString(),
    );
  }

  Future<Json> write(
    String path,
    Json data, {
    String method = 'PUT',
    String? key,
  }) {
    session.guard(epoch);
    return session.request(
      method,
      '/api/v1/living/$path',
      body: data,
      key: key,
    );
  }

  Future<List<Json>> districts(String gov) async =>
      records(await read('governorates/$gov/neighborhoods'));
}

class LivingController extends ChangeNotifier {
  final LivingRepository repo;
  LivingController(this.repo, this.view);
  String view, month = today.substring(0, 7), gov = '';
  Map<String, String> filters = {};
  List<Json> centers = [], districts = [], tags = [], categories = [];
  Json? profile;
  Json data = {};
  int offset = 0, _ticket = 0;
  bool busy = false, writing = false, closed = false;
  String? error;
  Future<void> open(String page, {int start = 0}) async {
    if (closed || writing) return;
    view = page;
    offset = start;
    await load();
  }

  Future<void> load({Future<void> Function()? action}) async {
    if (closed || writing) return;
    final ticket = ++_ticket;
    bool current() => !closed && ticket == _ticket;
    writing = action != null;
    busy = true;
    error = null;
    data = {};
    profile = null;
    notifyListeners();
    try {
      if (action != null) await action();
      if (!current()) return;
      if (centers.isEmpty) {
        final parts = await Future.wait([
          repo.read('directory/centers'),
          repo.read('me'),
          repo.read('living/options'),
        ]);
        if (!current()) return;
        tags = records(parts[2], 'tags');
        categories = records(parts[2], 'categories');
        centers = records(parts[0]);
        if (centers.isEmpty) throw const ApiFailure('invalid_location');
        gov = centers.any((x) => x['id'] == parts[1]['governorateId'])
            ? parts[1]['governorateId']
            : centers.first['id'];
      }
      final query = {'offset': '$offset'};
      var path = view;
      if (view == 'housing' || view == 'saved') {
        final ns = await repo.districts(gov);
        if (!current()) return;
        districts = ns;
        query['governorateId'] = gov;
        path = 'housing';
        if (view == 'saved') {
          query['saved'] = '1';
        } else {
          query.addAll(filters..removeWhere((k, v) => v.isEmpty));
          if (query['sort'] == 'distance') {
            final center = centers.firstWhere((x) => x['id'] == gov);
            query['lat'] = center['lat'].toString();
            query['lon'] = center['lon'].toString();
            query['radiusKm'] ??= '50';
          } else {
            query.remove('radiusKm');
          }
        }
      } else if (view == 'mine') {
        path = 'housing/mine';
      } else if (view == 'roommates') {
        final mine = await repo.read('living/roommates/me');
        if (!current()) return;
        profile = mine['item'];
      } else if (view == 'expenses') {
        query['month'] = month;
      }
      final result = await repo.read('living/$path', query);
      if (current()) data = result;
    } catch (e) {
      if (current()) error = ApiFailure.message(e);
    } finally {
      if (current()) {
        busy = false;
        writing = false;
        notifyListeners();
      }
    }
  }

  Future<void> mutate(String path, Json body, {String method = 'PUT'}) => load(
    action: () async {
      await repo.write(path, body, method: method);
    },
  );
  @override
  void dispose() {
    closed = true;
    _ticket++;
    super.dispose();
  }
}
