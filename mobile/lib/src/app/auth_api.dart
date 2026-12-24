import 'dart:convert';

import 'package:http/http.dart' as http;

class AuthApi {
  static const base = String.fromEnvironment('GHORBA_API');
  static const enabled = base != '';

  static http.Client client = http.Client();

  final String phone;
  final String name;
  final String governorate;
  final String email;
  String? _challenge;
  AuthApi(this.phone, this.name, this.governorate, [this.email = '']);

  static Future<Map<String, dynamic>> post(
    String path,
    Map<String, String> body, {
    String? accessToken,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (accessToken != null && accessToken.isNotEmpty)
        'Authorization': 'Bearer $accessToken',
    };
    final response = await client
        .post(
          Uri.parse('$base/auth/$path'),
          headers: headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 204) return {};
    final result =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    if (response.statusCode >= 400) throw AuthError(result['error']['code']);
    return result;
  }

  static Future<void> setPassword(String accessToken, String password) async {
    await post('password', {'password': password}, accessToken: accessToken);
  }

  static Future<Map<String, dynamic>> loginWithPassword({
    String phone = '',
    String email = '',
    required String password,
  }) {
    return post('login', {
      if (phone.isNotEmpty) 'phone': phone,
      if (email.isNotEmpty) 'email': email,
      'password': password,
    });
  }

  Future<void> request() async {
    final result = await post('request', {
      'phone': phone,
      'email': email,
      'name': name,
      'governorate': governorate,
    });
    _challenge = result['challenge'] as String;
  }

  Future<Map<String, dynamic>> verify(String code) async {
    return post('verify', {
      'challenge': _challenge!,
      'email': email,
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
      'invalid_email' => 'أدخل بريداً إلكترونياً صحيحاً',
      'email_in_use' => 'هذا البريد الإلكتروني مستخدم بالفعل',
      'email_send_failed' => 'تعذر إرسال الرمز إلى البريد الإلكتروني',
      'invalid_credentials' => 'بيانات الدخول أو كلمة السر غير صحيحة',
      'password_already_set' => 'تم تعيين كلمة السر بالفعل، سجل الدخول بكلمة السر الحالية',
      'weak_password' => 'كلمة السر يجب أن لا تقل عن ٨ أحرف',
      _ => 'تحقق من البيانات وحاول مرة أخرى',
    };
  }
}
