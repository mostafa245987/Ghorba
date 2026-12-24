import 'package:flutter/foundation.dart';

import '../core/session.dart';
import 'directory.dart';

class BoardRepository {
  final SessionController session;
  final int epoch;
  BoardRepository(this.session) : epoch = session.generation;

  static const categories = {
    'housing': 'سكن وإيجارات',
    'services': 'صنايعية وفنيين',
    'restaurants': 'أفضل مطاعم',
  };

  Future<Json> _get(String path, Map<String, String>? query) {
    session.guard(epoch);
    return session.request(
      'GET',
      Uri(path: path, queryParameters: query).toString(),
    );
  }

  Future<Json> read(String path, [Map<String, String>? query]) =>
      _get('/api/v1/$path', query);

  Json _post(Json row) => {
    ...row,
    'voted': row['is_upvoted'],
    'votes': row['upvotes_count'],
    'answers': row['replies_count'],
    'bookmarked': row['is_bookmarked'],
  };

  Json _page(Json data, String field) {
    if (data[field] is! List) throw const ApiFailure('bad_response');
    final items = records(data, field);
    return {
      'items': field == 'posts' ? items.map(_post).toList() : items,
      'next': data['next'],
    };
  }

  Future<Json> posts({
    String city = '',
    String district = '',
    String search = '',
    String category = '',
    int offset = 0,
  }) async {
    final data = await _get('/community/posts', {
      if (city.isNotEmpty) 'city': city,
      if (district.isNotEmpty) 'district': district,
      if (search.isNotEmpty) 'search': search,
      if (categories.containsKey(category))
        'category': categories[category]!
      else if (categories.containsValue(category) || category == 'الكل')
        'category': category
      else if (category.isNotEmpty)
        'topic': category,
      'offset': '$offset',
    });
    return _page(data, 'posts');
  }

  Future<Json> bookmarks({int offset = 0}) async =>
      _page(await _get('/community/bookmarks', {'offset': '$offset'}), 'posts');

  Future<Json> thread(String id, {int offset = 0}) async {
    final data = await _get('/community/posts/$id', {'offset': '$offset'});
    return {'post': _post(data['post']), ..._page(data, 'replies')};
  }

  Future<Json> replies(String id, {int offset = 0}) async => _page(
    await _get('/community/posts/$id/replies', {'offset': '$offset'}),
    'replies',
  );

  Future<Json> send(
    String path,
    Json body, {
    String method = 'PUT',
    String? key,
  }) async {
    session.guard(epoch);
    if (method == 'POST' && path == 'posts') {
      final title = body['title'];
      if (title is! String ||
          title.trim().isEmpty ||
          title.trim().runes.length > 180) {
        throw const ApiFailure('invalid_title');
      }
      final payload = {...body};
      if (categories.containsKey(body['topic'])) {
        payload['category'] = categories[payload.remove('topic')];
      }
      final data = await session.request(
        'POST',
        '/community/posts',
        body: payload,
        key: key,
      );
      return _post(data['post']);
    }
    final answer = RegExp(r'^posts/([0-9]+)/answers$').firstMatch(path);
    if (method == 'POST' && answer != null) {
      final data = await session.request(
        'POST',
        '/community/posts/${answer[1]}/replies',
        body: body,
        key: key,
      );
      return data['reply'] as Json;
    }
    return session.request(
      method,
      '/api/v1/community/$path',
      body: body,
      key: key,
    );
  }

  Future<Json> toggle(String id, {required bool bookmark}) async {
    session.guard(epoch);
    final action = bookmark ? 'bookmark' : 'upvote';
    final data = await session.request(
      'POST',
      '/community/posts/$id/$action',
      body: {},
    );
    if (bookmark && data['isBookmarked'] is bool) {
      return {
        'bookmarked': data['isBookmarked'],
        'is_bookmarked': data['isBookmarked'],
      };
    }
    if (!bookmark && data['isUpvoted'] is bool && data['upvotesCount'] is int) {
      return {
        'voted': data['isUpvoted'],
        'votes': data['upvotesCount'],
        'is_upvoted': data['isUpvoted'],
        'upvotes_count': data['upvotesCount'],
      };
    }
    throw const ApiFailure('bad_response');
  }
}

class BoardController extends ChangeNotifier {
  final BoardRepository repo;
  BoardController(this.repo) {
    repo.session.addListener(_sessionChanged);
  }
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

  void _sessionChanged() {
    if (repo.epoch == repo.session.generation &&
        repo.session.phase == Phase.signedIn) {
      return;
    }
    ticket++;
    result = {};
    centers = [];
    districts = [];
    admin = busy = false;
    error = ApiFailure.message(const ApiFailure('invalid_session'));
    notifyListeners();
  }

  Future<void> open(String path, {int start = 0}) async {
    if (closed) return;
    final post = path == view && path.startsWith('posts/') && start != offset
        ? result['post'] as Json?
        : null;
    view = path;
    offset = start;
    await load(post: post);
  }

  Future<void> vote(String kind, String id, bool voted) => kind == 'post'
      ? _toggle(id, bookmark: false)
      : load(path: 'items/answer/$id/vote', body: {'voted': voted});

  Future<void> bookmark(String id) => _toggle(id, bookmark: true);

  Future<void> _toggle(String id, {required bool bookmark}) async {
    if (closed || busy) return;
    final request = ++ticket;
    bool current() => !closed && request == ticket;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final patch = await repo.toggle(id, bookmark: bookmark);
      if (!current()) return;
      if (view == 'bookmarks' && patch['bookmarked'] == false) {
        await load();
      } else if (view == 'posts/$id') {
        result = {
          ...result,
          'post': {...result['post'] as Json, ...patch},
        };
      } else {
        result = {
          ...result,
          'items': [
            for (final item in records(result))
              if (item['id'] == id) {...item, ...patch} else item,
          ],
        };
      }
    } catch (e) {
      if (!current()) return;
      if (e is ApiFailure &&
          const {
            'retry',
            'conflict',
            'network',
            'bad_response',
            'not_found',
          }.contains(e.code)) {
        await load(notice: ApiFailure.message(e));
      } else {
        error = ApiFailure.message(e);
      }
    } finally {
      if (current()) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> load({
    String? path,
    Json? body,
    Json? post,
    String? notice,
  }) async {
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
      final Json data;
      if (view == 'posts') {
        final ns = records(await repo.read('governorates/$gov/neighborhoods'));
        if (!current()) return;
        districts = ns;
        String name(List<Json> options, String id) {
          final item = options.where((x) => x['id'] == id).firstOrNull;
          if (item == null) throw const ApiFailure('invalid_location');
          return item['name'] as String;
        }

        data = await repo.posts(
          city: name(centers, gov),
          district: district.isEmpty ? '' : name(districts, district),
          search: query,
          category: topic,
          offset: offset,
        );
      } else if (view == 'bookmarks') {
        data = await repo.bookmarks(offset: offset);
      } else if (view.startsWith('posts/')) {
        final id = view.split('/').last;
        data = post == null
            ? await repo.thread(id, offset: offset)
            : {'post': post, ...await repo.replies(id, offset: offset)};
      } else {
        data = await repo.read('community/$view', {
          'offset': '$offset',
          if (view == 'queue' && status != '') 'status': status,
        });
      }
      if (current()) {
        result = data;
        error = notice;
      }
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
    repo.session.removeListener(_sessionChanged);
    closed = true;
    ticket++;
    super.dispose();
  }
}
