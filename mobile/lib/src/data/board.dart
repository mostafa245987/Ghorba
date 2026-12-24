import 'package:flutter/foundation.dart';

import '../core/session.dart';
import 'directory.dart';

class BoardRepository {
  final SessionController session;
  final int epoch;
  BoardRepository(this.session) : epoch = session.generation;
  Future<Json> read(String path, [Map<String, String>? query]) {
    session.guard(epoch);
    return session.request(
      'GET',
      Uri(path: '/api/v1/$path', queryParameters: query).toString(),
    );
  }

  Future<Json> send(
    String path,
    Json body, {
    String method = 'PUT',
    String? key,
  }) {
    session.guard(epoch);
    return session.request(
      method,
      '/api/v1/community/$path',
      body: body,
      key: key,
    );
  }
}

class BoardController extends ChangeNotifier {
  final BoardRepository repo;
  BoardController(this.repo);
  bool busy = false, closed = false, admin = false;
  int ticket = 0, offset = 0;
  String view = 'posts',
      gov = '',
      district = '',
      topic = '',
      query = '',
      status = '';
  Json result = {};
  List<Json> centers = [], districts = [];
  String? error;
  Future<void> open(String path, {int start = 0}) async {
    if (closed) return;
    view = path;
    offset = start;
    await load();
  }

  Future<void> load({String? path, Json? body}) async {
    if (closed || (busy && path != null)) return;
    final request = ++ticket;
    bool current() => !closed && request == ticket;
    busy = true;
    result = {};
    error = null;
    notifyListeners();
    try {
      if (path != null) await repo.send(path, body!);
      if (!current()) return;
      if (centers.isEmpty) {
        final me = await repo.read('me');
        final options = records(await repo.read('directory/centers'));
        if (!current()) return;
        if (options.isEmpty) throw const ApiFailure('invalid_location');
        centers = options;
        admin = me['role'] == 'admin';
        gov = options.any((x) => x['id'] == me['governorateId'])
            ? me['governorateId']
            : options.first['id'];
      }
      final params = {'offset': '$offset'};
      if (view == 'posts') {
        final ns = records(await repo.read('governorates/$gov/neighborhoods'));
        if (!current()) return;
        districts = ns;
        params.addAll({
          'governorateId': gov,
          if (district != '') 'neighborhoodId': district,
          if (query != '') 'q': query,
          if (topic != '') 'topic': topic,
        });
      } else if (view == 'queue' && status != '') {
        params['status'] = status;
      }
      final data = await repo.read('community/$view', params);
      if (current()) result = data;
    } catch (e) {
      if (current()) error = ApiFailure.message(e);
    } finally {
      if (current()) {
        busy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    closed = true;
    ticket++;
    super.dispose();
  }
}
