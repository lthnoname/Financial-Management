import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class AuthApiException implements Exception {
  const AuthApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;
}

class AuthApi {
  AuthApi(this._client);

  final http.Client _client;

  static const _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  Future<Map<String, dynamic>> post(
    String endpoint,
    Map<String, String> body, {
    int expectedStatus = 200,
  }) => _readJson(
    _client.post(
      Uri.parse('$_baseUrl/api/v1/auth/$endpoint'),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: jsonEncode(body),
    ),
    expectedStatus,
  );

  Future<Map<String, dynamic>> getProfile(String accessToken) => _readJson(
    _client.get(
      Uri.parse('$_baseUrl/api/v1/me'),
      headers: {'Authorization': 'Bearer $accessToken'},
    ),
    200,
  );

  Future<Map<String, dynamic>> _readJson(
    Future<http.Response> request,
    int expectedStatus,
  ) async {
    late final http.Response response;

    try {
      response = await request.timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw const AuthApiException(
        'Máy chủ phản hồi quá lâu. Vui lòng thử lại.',
      );
    } on http.ClientException {
      throw const AuthApiException('Không kết nối được máy chủ.');
    }

    Map<String, dynamic>? data;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) data = decoded;
    } on FormatException {
      // Máy chủ hoặc proxy có thể trả về nội dung ngoài JSON.
    }

    if (response.statusCode != expectedStatus) {
      final message = data?['message'];
      throw AuthApiException(
        message is String && response.statusCode < 500
            ? message
            : 'Yêu cầu thất bại (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    if (data == null) {
      throw const AuthApiException('Phản hồi máy chủ không hợp lệ.');
    }

    return data;
  }
}
