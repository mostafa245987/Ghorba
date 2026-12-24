import '../core/session.dart';

class BookingRepository {
  final SessionController session;
  final int epoch;
  BookingRepository(this.session) : epoch = session.generation;

  String? _role;
  final _pending = <String>{};

  Future<Json> _customer(
    String method,
    String path, {
    Json? body,
    String? key,
  }) async {
    session.guard(epoch);
    final data = await session.request(method, path, body: body, key: key);
    final booking = data['booking'];
    if (booking is! Json ||
        booking['id'] is! String ||
        booking['role'] != 'customer') {
      throw const ApiFailure('bad_response');
    }
    return booking;
  }

  Future<Json> createBooking(Json body, {required String key}) =>
      _customer('POST', '/bookings', body: body, key: key);

  Future<Json> myBookings({int offset = 0}) async {
    session.guard(epoch);
    final data = await session.request('GET', '/bookings/my?offset=$offset');
    if (data['bookings'] is! List) throw const ApiFailure('bad_response');
    return {'items': data['bookings'], 'next': data['next']};
  }

  Future<Json> detail(String id) async {
    session.guard(epoch);
    _role ??= (await session.request('GET', '/api/v1/me'))['role'] as String?;
    final path = '/bookings/${Uri.encodeComponent(id)}';
    return switch (_role) {
      'user' => _customer('GET', path),
      'provider' || 'admin' => read(path),
      _ => throw const ApiFailure('bad_response'),
    };
  }

  Future<Json> updatePhoto(Json booking, String photoUrl) async {
    final value = photoUrl.trim();
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        value.runes.length > 1024 ||
        RegExp(r'[\x00-\x20]').hasMatch(value)) {
      throw const ApiFailure('invalid_photo');
    }
    return _patch(booking, '', {'photoUrl': value});
  }

  Future<Json> cancelPending(Json booking) =>
      _patch(booking, '/cancel', {'note': 'إلغاء الحجز'});

  Future<Json> _patch(Json booking, String suffix, Json body) async {
    session.guard(epoch);
    if (booking['role'] != 'customer') throw const ApiFailure('forbidden');
    if (booking['status'] != 'pending') throw const ApiFailure('not_pending');
    final id = booking['id'] as String;
    if (!_pending.add(id)) throw const ApiFailure('retry');
    try {
      return await _customer(
        'PATCH',
        '/bookings/${Uri.encodeComponent(id)}$suffix',
        body: body,
      );
    } finally {
      _pending.remove(id);
    }
  }

  Future<Json> read(String path, [Map<String, String>? query]) {
    session.guard(epoch);
    return session.request(
      'GET',
      Uri(path: '/api/v1/booking$path', queryParameters: query).toString(),
    );
  }

  Future<Json> send(
    String path,
    Json body, {
    String method = 'POST',
    String? key,
  }) {
    session.guard(epoch);
    return session.request(
      method,
      '/api/v1/booking$path',
      body: body,
      key: key,
    );
  }
}
