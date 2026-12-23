import 'package:dio/dio.dart';
import '../models/tracking_models.dart';
import 'api_config.dart';

/// Clean REST API client for the Moghtareb Tracking Backend.
class MoghtarebApiService {
  MoghtarebApiService({
    String? baseUrl,
    String? token,
  }) : _dio = Dio(
          BaseOptions(
            baseUrl: baseUrl ?? ApiConfig.baseUrl,
            connectTimeout: ApiConfig.connectTimeout,
            receiveTimeout: ApiConfig.receiveTimeout,
            headers: {
              'Content-Type': 'application/json',
              if (token != null && token.isNotEmpty)
                'Authorization': 'Bearer $token',
            },
          ),
        );

  final Dio _dio;

  void setAuthToken(String token) {
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  void clearAuthToken() {
    _dio.options.headers.remove('Authorization');
  }

  ApiException _mapError(DioException error) {
    final data = error.response?.data;
    if (data is Map<String, dynamic>) {
      return ApiException(
        (data['message'] ?? 'حدث خطأ أثناء الاتصال بالخادم').toString(),
        statusCode: error.response?.statusCode,
        code: data['code']?.toString(),
      );
    }
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return const ApiException(
        'انتهت مهلة الاتصال بالخادم. تأكد من اتصالك بالإنترنت.',
        code: 'TIMEOUT',
      );
    }
    return const ApiException(
      'تعذر الاتصال بالخادم. تأكد من تشغيل الـ Backend.',
      code: 'NETWORK_ERROR',
    );
  }

  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: query,
      );
      return res.data ?? {};
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Map<String, dynamic>> _post(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(path, data: body);
      return res.data ?? {};
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Map<String, dynamic>> _patch(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(path, data: body);
      return res.data ?? {};
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  // --- Auth ---
  Future<String> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    String role = 'customer',
    Map<String, dynamic>? technicianProfile,
  }) async {
    final json = await _post('/auth/register', body: {
      'fullName': fullName,
      'email': email,
      'phone': phone,
      'password': password,
      'role': role,
      if (technicianProfile != null) 'technicianProfile': technicianProfile,
    });
    final data = json['data'] as Map<String, dynamic>;
    final token = data['token'].toString();
    setAuthToken(token);
    return token;
  }

  Future<String> login({
    required String emailOrPhone,
    required String password,
  }) async {
    final json = await _post('/auth/login', body: {
      'identifier': emailOrPhone,
      'password': password,
    });
    final data = json['data'] as Map<String, dynamic>;
    final token = data['token'].toString();
    setAuthToken(token);
    return token;
  }

  Future<Map<String, dynamic>> getCurrentUser() async {
    final json = await _get('/auth/me');
    return json['data'] as Map<String, dynamic>;
  }

  // --- Orders ---
  Future<List<OrderDetailsModel>> getMyOrders({
    int page = 1,
    int limit = 20,
    String? status,
  }) async {
    final json = await _get('/orders', query: {
      'page': page,
      'limit': limit,
      if (status != null) 'status': status,
    });
    return (json['data'] as List<dynamic>? ?? [])
        .map((e) => OrderDetailsModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<OrderDetailsModel> getOrderDetails(String orderId) async {
    final json = await _get('/orders/$orderId');
    return OrderDetailsModel.fromJson(json['data'] as Map<String, dynamic>);
  }

  Future<TechnicianInfo> getOrderTechnician(String orderId) async {
    final json = await _get('/orders/$orderId/technician');
    return TechnicianInfo.fromJson(json['data'] as Map<String, dynamic>);
  }

  Future<TrackingInfo> getOrderTracking(String orderId) async {
    final json = await _get('/orders/$orderId/tracking');
    return TrackingInfo.fromJson(json['data'] as Map<String, dynamic>);
  }

  Future<TrackingInfo> updateTechnicianLocation(
    String orderId, {
    required double lat,
    required double lng,
  }) async {
    final json = await _patch('/orders/$orderId/tracking/location', body: {
      'lat': lat,
      'lng': lng,
    });
    return TrackingInfo.fromJson(json['data'] as Map<String, dynamic>);
  }

  Future<bool> verifySecurityCode(String orderId, String code) async {
    final json = await _post('/orders/$orderId/verify-code', body: {
      'code': code,
    });
    final data = (json['data'] as Map<String, dynamic>?) ?? {};
    return data['verified'] == true;
  }

  Future<List<OrderStepModel>> getOrderTimeline(String orderId) async {
    final json = await _get('/orders/$orderId/timeline');
    final data = json['data'] as Map<String, dynamic>;
    return (data['steps'] as List<dynamic>? ?? [])
        .map((e) => OrderStepModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> updateOrderStatus(
    String orderId, {
    required String status,
    String? note,
  }) async {
    final json = await _patch('/orders/$orderId/status', body: {
      'status': status,
      if (note != null && note.isNotEmpty) 'note': note,
    });
    return json['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> cancelOrder(
    String orderId, {
    required String reason,
  }) async {
    final json = await _patch('/orders/$orderId/cancel', body: {
      'reason': reason,
    });
    return json['data'] as Map<String, dynamic>;
  }

  // --- Chat ---
  Future<List<ChatMessageModel>> getMessages(
    String orderId, {
    int page = 1,
    int limit = 50,
  }) async {
    final json = await _get(
      '/orders/$orderId/messages',
      query: {'page': page, 'limit': limit},
    );
    return (json['data'] as List<dynamic>? ?? [])
        .map((e) => ChatMessageModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ChatMessageModel> sendMessage(String orderId, String content) async {
    final json = await _post(
      '/orders/$orderId/messages',
      body: {'content': content},
    );
    return ChatMessageModel.fromJson(json['data'] as Map<String, dynamic>);
  }

  Future<void> markMessagesRead(String orderId) async {
    await _patch('/orders/$orderId/messages/read');
  }

  // --- Invoice & Payment ---
  Future<InvoiceSummaryModel> getInvoiceSummary(String orderId) async {
    final json = await _get('/orders/$orderId/invoice');
    return InvoiceSummaryModel.fromJson(json['data'] as Map<String, dynamic>);
  }

  Future<void> selectPaymentMethod(
    String orderId,
    String methodCode,
  ) async {
    await _patch('/orders/$orderId/invoice', body: {
      'selectedPaymentMethod': methodCode,
    });
  }

  // --- Support ---
  Future<SupportRequestModel> createSupportRequest(
    String orderId, {
    required String category,
    required String subject,
    required String description,
  }) async {
    final json = await _post('/orders/$orderId/support', body: {
      'category': category,
      'subject': subject,
      'description': description,
      'priority': 'high',
    });
    return SupportRequestModel.fromJson(json['data'] as Map<String, dynamic>);
  }

  Future<List<SupportRequestModel>> getOrderSupportRequests(
    String orderId,
  ) async {
    final json = await _get('/orders/$orderId/support');
    return (json['data'] as List<dynamic>? ?? [])
        .map((e) => SupportRequestModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<SupportRequestModel> getSupportRequestById(String requestId) async {
    final json = await _get('/support/$requestId');
    return SupportRequestModel.fromJson(json['data'] as Map<String, dynamic>);
  }
}
