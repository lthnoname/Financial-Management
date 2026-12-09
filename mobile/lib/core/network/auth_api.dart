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
  }) =>
      _readJson(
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

  /// Updates wallet settings (FR-26, FR-27) via `PATCH /api/v1/me`.
  Future<Map<String, dynamic>> updateWalletSettings(
    String accessToken, {
    String? currency,
    String? timezone,
    double? openingBalance,
  }) {
    final payload = <String, dynamic>{
      'currency': ?currency,
      'timezone': ?timezone,
      'openingBalance': ?openingBalance,
    };
    return patchMe(accessToken, payload);
  }

  /// Updates profile fields (FR-05) via `PATCH /api/v1/me`.
  ///
  /// Note: Follows `docs/api-spec.md` (`fullName`, `avatarIndex`).
  Future<Map<String, dynamic>> updateProfile(
    String accessToken, {
    required String fullName,
    int? avatarIndex,
  }) {
    final payload = <String, dynamic>{
      'fullName': fullName,
      'avatarIndex': ?avatarIndex,
    };
    return patchMe(accessToken, payload);
  }

  /// Changes user password (FR-05) via `PATCH /api/v1/me`.
  ///
  /// Note: Follows `docs/api-spec.md` (`oldPassword`, `newPassword`).
  Future<Map<String, dynamic>> changePassword(
    String accessToken, {
    required String oldPassword,
    required String newPassword,
  }) {
    return patchMe(accessToken, {
      'oldPassword': oldPassword,
      'newPassword': newPassword,
    });
  }

  Future<Map<String, dynamic>> patchMe(
    String accessToken,
    Map<String, dynamic> body,
  ) =>
      _readJson(
        _client.patch(
          Uri.parse('$_baseUrl/api/v1/me'),
          headers: {
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: jsonEncode(body),
        ),
        200,
      );

  /// Revokes refresh token on the backend (`POST /api/v1/auth/logout`, 204).
  Future<void> logout(String accessToken, String refreshToken) async {
    final response = await _send(
      _client.post(
        Uri.parse('$_baseUrl/api/v1/auth/logout'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode({'refreshToken': refreshToken}),
      ),
    );
    if (response.statusCode != 204 && response.statusCode != 200) {
      final data = _tryDecodeMap(response);
      final message = data?['message'];
      throw AuthApiException(
        message is String && response.statusCode < 500
            ? message
            : 'Đăng xuất thất bại (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
  }

  Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw const AuthApiException(
        'Máy chủ phản hồi quá lâu. Vui lòng thử lại.',
      );
    } on http.ClientException {
      throw const AuthApiException('Không kết nối được máy chủ.');
    }
  }

  Map<String, dynamic>? _tryDecodeMap(http.Response response) {
    if (response.bodyBytes.isEmpty) return null;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // Máy chủ hoặc proxy có thể trả về nội dung ngoài JSON.
    }
    return null;
  }

  Future<Map<String, dynamic>> _readJson(
    Future<http.Response> request,
    int expectedStatus,
  ) async {
    final response = await _send(request);
    final data = _tryDecodeMap(response);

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
