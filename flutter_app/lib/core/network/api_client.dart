import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class ApiConfig {
  /// Android Emulator дээр 10.0.2.2:8000, iOS Simulator / Chrome / Desktop дээр 127.0.0.1:8000 ашиглана
  static String get baseUrl => _override.isNotEmpty ? _override :
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? 'http://10.0.2.2:8000' : 'http://127.0.0.1:8000');
  static const String _override = String.fromEnvironment(
    'AURA_API_URL',

  );
  static const String wsUrl = String.fromEnvironment(
    'AURA_WS_URL',
    defaultValue: 'ws://127.0.0.1:8000/ws/catalog/',
  );
}

String apiErrorMessage(Object error, String fallback) {
  if (error is DioException) {
    final body = error.response?.data;
    if (body is Map && body.isNotEmpty) {
      final message = body.values.first;
      if (message is List && message.isNotEmpty) return message.first.toString();
      if (message is String) return message;
    }
    if (error.response == null) return 'Сервертэй холбогдож чадсангүй. Холболтоо шалгана уу.';
  }
  return fallback;
}

String canonicalizePhoneMn(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 13 && digits.startsWith('00976')) {
    return digits.substring(5);
  }
  if (digits.length == 11 && digits.startsWith('976')) {
    return digits.substring(3);
  }
  return digits;
}

class AuraApiClient {
  final Dio dio;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  AuraApiClient()
      : dio = Dio(BaseOptions(
          baseUrl: ApiConfig.baseUrl,
          connectTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 10),
          headers: {'Content-Type': 'application/json'},
        )) {
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        if (options.path == '/api/dashboard/home/' || options.path.startsWith('/api/auth/')) return handler.next(options);
        if (options.extra['anonymous'] == true) return handler.next(options);
        final token = await _storage.read(key: 'access_token');
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        return handler.next(options);
      },
    ));
  }

  Future<Map<String, dynamic>> fetchDashboardHome() async {
    final res = await dio.get('/api/dashboard/home/');
    final dashboard = Map<String, dynamic>.from(res.data as Map);
    for (final key in ['products', 'featured_products']) {
      for (final product in dashboard[key] as List) {
        if (product['image'] != null) product['image_url'] = product['image'];
      }
    }
    return dashboard;
  }

  Future<List<Map<String, dynamic>>> searchProducts({
    String? search,
    String? category,
    String? productType,
    String? ordering,
  }) async {
    final res = await dio.get('/api/products/', queryParameters: {
      if (search != null && search.isNotEmpty) 'search': search,
      if (category != null && category != 'all') 'category': category,
      if (productType != null && productType != 'all') 'product_type': productType,
      if (ordering != null && ordering.isNotEmpty) 'ordering': ordering,
    });
    final data = res.data;
    final list = data is Map ? (data['results'] as List? ?? []) : (data as List? ?? []);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> loginWithPhone(String phone, String password) async {
    final normalized = canonicalizePhoneMn(phone);
    final res = await dio.post('/api/auth/login/', data: {
      'phone': normalized.isEmpty ? phone.trim() : normalized,
      'password': password,
    });
    final body = Map<String, dynamic>.from(res.data as Map);
    await _storage.write(key: 'access_token', value: body['access']?.toString());
    await _storage.write(key: 'refresh_token', value: body['refresh']?.toString());
    if (body['user'] is Map) {
      return Map<String, dynamic>.from(body['user'] as Map);
    }
    return fetchProfile();
  }

  Future<Map<String, dynamic>> registerWithPhone({
    required String fullName,
    required String phone,
    required String password,
  }) async {
    final normalized = canonicalizePhoneMn(phone);
    final res = await dio.post('/api/auth/register/', data: {
      'full_name': fullName.trim(),
      'phone': normalized,
      'password': password,
    });
    final body = Map<String, dynamic>.from(res.data as Map);
    await _storage.write(key: 'access_token', value: body['access']?.toString());
    await _storage.write(key: 'refresh_token', value: body['refresh']?.toString());
    return Map<String, dynamic>.from(body['user'] as Map);
  }

  Future<Map<String, dynamic>?> restoreProfile() async {
    if (await _storage.read(key: 'access_token') == null) return null;
    try {
      return await fetchProfile();
    } on DioException catch (e) {
      if (e.response?.statusCode != 401) rethrow;
      final refresh = await _storage.read(key: 'refresh_token');
      if (refresh == null) return null;
      final result = await dio.post('/api/auth/token/refresh/', data: {'refresh': refresh});
      await _storage.write(key: 'access_token', value: result.data['access'] as String);
      return fetchProfile();
    }
  }

  Future<Map<int, int>> fetchFavorites() async {
    final favorites = <int, int>{};
    String? page = '/api/favorites/';
    while (page != null) {
      final data = (await dio.get(page)).data;
      for (final item in data['results'] as List) {
        favorites[item['product'] as int] = item['id'] as int;
      }
      page = data['next'] as String?;
    }
    return favorites;
  }

  Future<void> setFavorite(int product, int? existing) async {
    if (existing == null) {
      await dio.post('/api/favorites/', data: {'product': product});
    } else {
      await dio.delete('/api/favorites/$existing/');
    }
  }

  /// For pages anyone may read: an expired sign-in must not lock them.
  Future<Response<dynamic>> _publicGet(String path, {Map<String, dynamic>? query}) async {
    try {
      return await dio.get(path, queryParameters: query);
    } on DioException catch (e) {
      if (e.response?.statusCode != 401) rethrow;
      return dio.get(path, queryParameters: query, options: Options(extra: {'anonymous': true}));
    }
  }

  Future<Map<String, dynamic>> fetchReviewSummary(int product) async {
    final res = await _publicGet('/api/products/$product/review-summary/');
    return Map<String, dynamic>.from(res.data as Map);
  }

  /// One page of reviews, newest first: (rows, whether more follow).
  Future<(List<Map<String, dynamic>>, bool)> fetchReviews(int product, int page) async {
    final res = await _publicGet('/api/reviews/', query: {'product': product, 'page': page});
    final data = res.data as Map;
    return (
      [for (final row in data['results'] as List) Map<String, dynamic>.from(row as Map)],
      data['next'] != null,
    );
  }

  /// Writes the member's review, or rewrites their earlier one.
  Future<void> saveReview(int product, int rating, String comment) async {
    await dio.post('/api/reviews/', data: {'product': product, 'rating': rating, 'comment': comment});
  }

  Future<void> deleteReview(int id) async {
    await dio.delete('/api/reviews/$id/');
  }

  Future<Map<String, dynamic>> fetchProfile() async {
    final res = await dio.get('/api/profile/');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> logout() async {
    await _storage.delete(key: 'access_token');
    await _storage.delete(key: 'refresh_token');
  }

  Future<List<Map<String, dynamic>>> fetchOrders() async {
    final res = await dio.get('/api/orders/');
    final data = res.data;
    final list = data is Map ? (data['results'] as List? ?? []) : (data as List? ?? []);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> createOrder({
    required int branchId,
    required String orderType,
    required List<Map<String, dynamic>> items,
    String pickupTime = '15 минутын дараа',
    int? deliveryAddressId,
    String deliveryAddress = '',
    String deliveryPhone = '',
    String paymentMethod = 'Очихдоо төлөх',
  }) async {
    final res = await dio.post('/api/orders/', data: {
      'branch_id': branchId,
      'order_type': orderType,
      'pickup_time': pickupTime,
      if (deliveryAddressId != null) 'delivery_address_id': deliveryAddressId,
      'delivery_address': deliveryAddress,
      'delivery_phone': deliveryPhone,
      'payment_method': paymentMethod,
      'items': items,
    });
    return Map<String, dynamic>.from(res.data as Map);
  }

  /// Every customer's orders (only for users with the manage_orders permission).
  Future<List<Map<String, dynamic>>> fetchAllOrders() async {
    final rows = <Map<String, dynamic>>[];
    String? url = '/api/orders/manage/';
    while (url != null) {
      final data = (await dio.get(url)).data as Map;
      rows.addAll([for (final e in data['results'] as List) Map<String, dynamic>.from(e as Map)]);
      url = data['next'] as String?;
    }
    return rows;
  }

  /// Admin moves an order to [status] (confirmed, preparing, ready, ...).
  Future<Map<String, dynamic>> setOrderStatus(int orderId, String status) async {
    final res = await dio.post('/api/orders/$orderId/set-status/', data: {'status': status});
    return Map<String, dynamic>.from(res.data as Map);
  }

  /// Asks the backend to check the order's MDPay invoice; returns the order.
  Future<Map<String, dynamic>> checkPayment(int orderId) async {
    final res = await dio.get('/api/orders/$orderId/payment/');
    return Map<String, dynamic>.from(res.data as Map);
  }

  /// Cancels the order's unpaid MDPay invoice; returns the order.
  Future<Map<String, dynamic>> cancelPayment(int orderId) async {
    final res = await dio.post('/api/orders/$orderId/payment/');
    return Map<String, dynamic>.from(res.data as Map);
  }

  WebSocketChannel connectRealtime(void Function(Map<String, dynamic>) onEvent) {
    final channel = WebSocketChannel.connect(Uri.parse(ApiConfig.wsUrl));
    channel.stream.listen(
      (raw) {
        final decoded = jsonDecode(raw.toString()) as Map<String, dynamic>;
        onEvent(decoded);
      },
      onError: (_) {},
    );
    return channel;
  }
}
