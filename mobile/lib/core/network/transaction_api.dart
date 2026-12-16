import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'session_manager.dart';

class TransactionApiException implements Exception {
  const TransactionApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class TransactionApi {
  TransactionApi(this._client);

  final http.Client _client;

  static const _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  Uri get _transactionsUri => Uri.parse('$_baseUrl/api/v1/transactions');

  Map<String, String> _headers() {
    final token = SessionManager.instance.accessToken;

    if (token == null || token.isEmpty) {
      throw const TransactionApiException(
        'Bạn cần đăng nhập trước.',
        statusCode: 401,
      );
    }

    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json; charset=UTF-8',
    };
  }

  /// Lấy lịch sử giao dịch của tài khoản đang đăng nhập.
  Future<Map<String, dynamic>> listTransactions({
    DateTime? from,
    DateTime? to,
    String? type,
    int? categoryId,
    int page = 0,
    int size = 20,
  }) {
    final query = <String, String>{
      'page': '$page',
      'size': '$size',
      'from': ?from?.toIso8601String().split('T').first,
      'to': ?to?.toIso8601String().split('T').first,
      'type': ?type,
      'categoryId': ?categoryId?.toString(),
    };

    final uri = _transactionsUri.replace(queryParameters: query);

    return _readJson(
      _client.get(uri, headers: _headers()),
      expectedStatus: 200,
    );
  }

  Future<List<Map<String, dynamic>>> listCategories() async {
    final response = await _send(
      _client.get(
        Uri.parse('$_baseUrl/api/v1/categories'),
        headers: _headers(),
      ),
    );

    if (response.statusCode != 200) {
      final data = _tryDecodeMap(response);
      final message = data?['message'];

      throw TransactionApiException(
        message is String && response.statusCode < 500
            ? message
            : 'Không tải được danh mục (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));

      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .toList();
      }
    } on FormatException {
      // Báo lỗi ở dưới nếu phản hồi không phải JSON hợp lệ.
    }

    throw const TransactionApiException(
      'Phản hồi danh mục không hợp lệ.',
    );
  }

  /// Tạo giao dịch. type phải là INCOME hoặc EXPENSE.
  Future<Map<String, dynamic>> createTransaction({
    required String type,
    required num amount,
    required int categoryId,
    required String date, // Định dạng yyyy-MM-dd
    String? note,
  }) {
    final body = <String, dynamic>{
      'type': type,
      'amount': amount,
      'categoryId': categoryId,
      'date': date,
      'note': ?note,
    };

    return _readJson(
      _client.post(
        _transactionsUri,
        headers: _headers(),
        body: jsonEncode(body),
      ),
      expectedStatus: 201,
    );
  }

  Future<Map<String, dynamic>> getTransaction(int id) {
    return _readJson(
      _client.get(
        _transactionsUri.replace(path: '${_transactionsUri.path}/$id'),
        headers: _headers(),
      ),
      expectedStatus: 200,
    );
  }

  /// Chỉ gửi các trường muốn thay đổi.
  /// Gửi {'note': null} hoặc {'note': ''} để xóa ghi chú.
  Future<Map<String, dynamic>> updateTransaction(
    int id,
    Map<String, dynamic> changes,
  ) {
    if (changes.isEmpty) {
      throw const TransactionApiException('Chưa có trường nào để cập nhật.');
    }
    return _readJson(
      _client.patch(
        _transactionsUri.replace(path: '${_transactionsUri.path}/$id'),
        headers: _headers(),
        body: jsonEncode(changes),
      ),
      expectedStatus: 200,
    );
  }

  /// Xóa mềm. Thành công trả HTTP 204 và không có JSON body.
  Future<void> deleteTransaction(int id) async {
    final uri = _transactionsUri.replace(
      path: '${_transactionsUri.path}/$id',
    );

    final response = await _send(
      _client.delete(uri, headers: _headers()),
    );

    if (response.statusCode != 204) {
      final data = _tryDecodeMap(response);
      final message = data?['message'];

      throw TransactionApiException(
        message is String && response.statusCode < 500
            ? message
            : 'Xóa giao dịch thất bại (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
  }

  Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw const TransactionApiException(
        'Máy chủ phản hồi quá lâu. Vui lòng thử lại.',
      );
    } on http.ClientException {
      throw const TransactionApiException('Không kết nối được máy chủ.');
    }
  }

  Map<String, dynamic>? _tryDecodeMap(http.Response response) {
    if (response.bodyBytes.isEmpty) return null;

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // Phản hồi không phải JSON.
    }

    return null;
  }

  Future<Map<String, dynamic>> _readJson(
    Future<http.Response> request, {
    required int expectedStatus,
  }) async {
    final response = await _send(request);
    final data = _tryDecodeMap(response);

    if (response.statusCode != expectedStatus) {
      final message = data?['message'];

      throw TransactionApiException(
        message is String && response.statusCode < 500
            ? message
            : 'Yêu cầu thất bại (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    if (data == null) {
      throw const TransactionApiException(
        'Phản hồi máy chủ không hợp lệ.',
      );
    }

    return data;
  }
}