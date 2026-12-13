import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'session_manager.dart';

class CategoryApiException implements Exception {
  const CategoryApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class CategoryApi {
  CategoryApi(this._client);

  final http.Client _client;

  static const _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  Uri get _categoriesUri => Uri.parse('$_baseUrl/api/v1/categories');

  Map<String, String> _headers() {
    final token = SessionManager.instance.accessToken;

    if (token == null || token.isEmpty) {
      throw const CategoryApiException(
        'Bạn cần đăng nhập trước.',
        statusCode: 401,
      );
    }

    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json; charset=UTF-8',
    };
  }

  Future<List<Map<String, dynamic>>> listCategories() async {
    final response = await _send(
      _client.get(_categoriesUri, headers: _headers()),
    );

    if (response.statusCode != 200) {
      final data = _tryDecodeMap(response);
      final message = data?['message'];

      throw CategoryApiException(
        message is String && response.statusCode < 500
            ? message
            : 'Không tải được danh mục (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
    } on FormatException {
      throw const CategoryApiException('Phản hồi danh mục không hợp lệ.');
    }

    throw const CategoryApiException('Phản hồi danh mục không hợp lệ.');
  }

  Future<Map<String, dynamic>> createCategory({
    required String name,
    required String type,
  }) {
    final body = <String, dynamic>{
      'name': name.trim(),
      'type': type,
    };

    return _readJson(
      _client.post(
        _categoriesUri,
        headers: _headers(),
        body: jsonEncode(body),
      ),
      expectedStatus: 201,
    );
  }

  Future<Map<String, dynamic>> updateCategory(
    int id, {
    String? name,
    bool? isActive,
  }) {
    final body = <String, dynamic>{};
    if (name != null) {
      body['name'] = name.trim();
    }
    if (isActive != null) {
      body['isActive'] = isActive;
    }

    if (body.isEmpty) {
      throw const CategoryApiException('Chưa có thông tin cần cập nhật.');
    }

    return _readJson(
      _client.patch(
        _categoriesUri.replace(path: '${_categoriesUri.path}/$id'),
        headers: _headers(),
        body: jsonEncode(body),
      ),
      expectedStatus: 200,
    );
  }

  Future<void> deleteCategory(int id) async {
    final uri = _categoriesUri.replace(path: '${_categoriesUri.path}/$id');
    final response = await _send(_client.delete(uri, headers: _headers()));

    if (response.statusCode != 204) {
      final data = _tryDecodeMap(response);
      final message = data?['message'];

      throw CategoryApiException(
        message is String && response.statusCode < 500
            ? message
            : 'Xóa danh mục thất bại (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
  }

  Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw const CategoryApiException(
        'Máy chủ phản hồi quá lâu. Vui lòng thử lại.',
      );
    } on http.ClientException {
      throw const CategoryApiException('Không kết nối được máy chủ.');
    }
  }

  Map<String, dynamic>? _tryDecodeMap(http.Response response) {
    if (response.bodyBytes.isEmpty) return null;

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      return null;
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

      throw CategoryApiException(
        message is String && response.statusCode < 500
            ? message
            : 'Yêu cầu thất bại (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    if (data == null) {
      throw const CategoryApiException('Phản hồi máy chủ không hợp lệ.');
    }

    return data;
  }
}
