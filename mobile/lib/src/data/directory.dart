import 'package:flutter/foundation.dart';

import '../core/session.dart';

class DirectoryRepository {
  final SessionController session;
  final int epoch;
  DirectoryRepository(this.session) : epoch = session.generation;
  Future<Json> get(String path, [Map<String, String>? query]) {
    session.guard(epoch);
    return session.request(
      'GET',
      Uri(path: '/api/v1$path', queryParameters: query).toString(),
    );
  }

  Future<Json> put(String path, Json body) {
    session.guard(epoch);
    return session.request('PUT', '/api/v1/directory/$path', body: body);
  }
}

List<Json> records(Json j, [String key = 'items']) {
  final value = j[key];
  return value is List ? value.cast<Json>() : const [];
}

class DirectoryController extends ChangeNotifier {
  final DirectoryRepository repo;
  DirectoryController(this.repo);
  int _ticket = 0;
  bool busy = false, writing = false, closed = false;
  String? error;
  Json profile = {}, result = {};
  List<Json> centers = [], categories = [], districts = [];
  String gov = '',
      district = '',
      category = '',
      query = '',
      kind = '',
      sort = 'rank',
      minRating = '',
      availability = '',
      radius = '5000';
  String lat = '', lon = '', view = 'home', parent = 'home', target = '';
  int offset = 0;
  bool get map => view == 'map';
  Json get center => centers.firstWhere((x) => x['id'] == gov);
  void locate(String id) {
    gov = id;
    district = '';
    lat = center['lat'].toString();
    lon = center['lon'].toString();
  }

  Future<void> open(String page, {int start = 0}) async {
    if (writing || closed) return;
    view = page;
    offset = start;
    await load();
  }

  Future<void> detail(Json x) {
    parent = view;
    target = "items/${x['kind']}/${x['id']}";
    view = 'detail';
    return load();
  }

  Future<void> save(String path, Json data) async {
    if (busy || closed) return;
    writing = true;
    await load(path, data);
  }

  Future<void> load([String? path, Json? body]) async {
    if (closed) return;
    final ticket = ++_ticket;
    bool current() => !closed && ticket == _ticket;
    busy = true;
    error = null;
    result = {};
    notifyListeners();
    try {
      if (path != null) await repo.put(path, body!);
      if (!current()) return;
      if (centers.isEmpty) {
        final parts = await Future.wait([
          repo.get('/me'),
          repo.get('/directory/centers'),
          repo.get('/directory/categories'),
        ]);
        if (!current()) return;
        profile = parts.first;
        categories = records(parts[2]);
        final options = records(parts[1]);
        if (options.isEmpty) throw const ApiFailure('invalid_location');
        centers = options;
        locate(
          options.any((x) => x['id'] == gov)
              ? gov
              : options.any((x) => x['id'] == profile['governorateId'])
              ? profile['governorateId']
              : options.first['id'],
        );
      }
      Json data;
      if (view == 'detail') {
        data = await repo.get('/directory/$target');
      } else if (view == 'mine' || view == 'moderation') {
        data = await repo.get(
          '/directory/$view',
          view == 'moderation' ? {'offset': '$offset'} : null,
        );
        if (!current()) return;
        if (view == 'mine') {
          final id = data['item']?['governorateId'] ?? gov;
          final ns = await repo.get('/governorates/$id/neighborhoods');
          if (!current()) return;
          districts = records(ns);
        }
      } else {
        final ns = await repo.get('/governorates/$gov/neighborhoods');
        if (!current()) return;
        districts = records(ns);
        final location = {
          'governorateId': gov,
          if (district != '') 'neighborhoodId': district,
        };
        if (view == 'guide') {
          data = await repo.get('/directory/guide', location);
        } else {
          data = await repo.get('/directory', {
            ...location,
            'offset': '$offset',
            'limit': '20',
            if (view == 'saved') 'saved': '1',
            if (view == 'home' && query.isNotEmpty) 'q': query,
            if (view != 'home' && view != 'saved') ...{
              if (query.isNotEmpty) 'q': query,
              if (category != '') 'categoryId': category,
              if (kind != '') 'kind': kind,
              if (minRating.isNotEmpty) 'minRating': minRating,
              if (availability != '') 'availability': availability,
              'sort': map ? 'distance' : sort,
              if (map) ...{'lat': lat, 'lon': lon, 'radius': radius},
            },
          });
        }
      }
      if (current()) result = data;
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

  @override
  void dispose() {
    closed = true;
    _ticket++;
    super.dispose();
  }
}

// mysql2 can return BIGINT expressions as strings on older demo servers.
bool flag(Object? value) => value == 1 || value == '1' || value == true;
