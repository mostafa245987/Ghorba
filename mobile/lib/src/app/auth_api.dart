import 'dart:convert';

import 'package:http/http.dart' as http;

class AuthApi {
  static const base = String.fromEnvironment('GHORBA_API');
  static const enabled = base != '';
  static Map<String, dynamic>? session;
  static http.Client client = http.Client();

  final String phone;
  final String name;
  final String governorate;
  String? _challenge;
  AuthApi(this.phone, this.name, this.governorate);

  static Future<Map<String, dynamic>> post(
    String path,
    Map<String, String> body,
  ) async {
    final response = await client
        .post(
          Uri.parse('$base/auth/$path'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 204) return {};
    final result =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    if (response.statusCode >= 400) throw AuthError(result['error']['code']);
    return result;
  }

  Future<void> request() async {
    final result = await post('request', {
      'phone': phone,
      'name': name,
      'governorate': governorate,
    });
    _challenge = result['challenge'] as String;
  }

  Future<Map<String, dynamic>> verify(String code) async {
    return post('verify', {
      'challenge': _challenge!,
      'name': name,
      'governorate': governorate,
      'code': code,
    });
  }
}

class AuthError implements Exception {
  final String code;
  AuthError(this.code);
  static String message(Object error) {
    if (error is! AuthError) return 'تعذر الاتصال بالخادم';
    return switch (error.code) {
      'rate_limited' => 'انتظر قبل إعادة المحاولة',
      'invalid_code' => 'الرمز غير صحيح أو انتهت صلاحيته',
      'unknown_governorate' => 'المحافظة غير متاحة',
      _ => 'تحقق من البيانات وحاول مرة أخرى',
    };
  }
}
