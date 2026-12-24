import '../core/session.dart';

class BookingRepository {
  final SessionController session;
  final int epoch;
  BookingRepository(this.session) : epoch = session.generation;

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
