import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'session_manager.dart';

class BudgetApiException implements Exception {
  const BudgetApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class BudgetApi {
  BudgetApi(this._client);

  final http.Client _client;

  static const _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  Uri get _budgetsUri => Uri.parse('$_baseUrl/api/v1/budgets');
  Uri get _categoriesUri => Uri.parse('$_baseUrl/api/v1/categories');

  Map<String, String> _headers() {
    final token = SessionManager.instance.accessToken;

    if (token == null || token.isEmpty) {
      throw const BudgetApiException(
        'Bạn cần đăng nhập để quản lý ngân sách.',
        statusCode: 401,
      );
    }

    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json; charset=UTF-8',
    };
  }

  /// Fetches budgets for a given month (`YYYY-MM`) via `GET /api/v1/budgets`.
  Future<List<Map<String, dynamic>>> listBudgets({String? month}) async {
    final uri = month != null && month.trim().isNotEmpty
        ? _budgetsUri.replace(queryParameters: {'month': month.trim()})
        : _budgetsUri;

    final response = await _send(_client.get(uri, headers: _headers()));

    if (response.statusCode != 200) {
      throw _buildError(
        response,
        fallback: 'Không tải được danh sách ngân sách (HTTP ${response.statusCode}).',
      );
    }

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
      if (decoded is Map<String, dynamic>) {
        final content = decoded['content'] ?? decoded['items'] ?? decoded['data'];
        if (content is List) {
          return content.whereType<Map<String, dynamic>>().toList();
        }
      }
    } on FormatException {
      throw const BudgetApiException('Phản hồi ngân sách không hợp lệ.');
    }

    throw const BudgetApiException('Phản hồi ngân sách không hợp lệ.');
  }

  /// Fetches categories via `GET /api/v1/categories` for budget category selection.
  Future<List<Map<String, dynamic>>> listCategories() async {
    final response = await _send(
      _client.get(_categoriesUri, headers: _headers()),
    );

    if (response.statusCode != 200) {
      throw _buildError(
        response,
        fallback: 'Không tải được danh mục (HTTP ${response.statusCode}).',
      );
    }

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
    } on FormatException {
      throw const BudgetApiException('Phản hồi danh mục không hợp lệ.');
    }

    throw const BudgetApiException('Phản hồi danh mục không hợp lệ.');
  }

  /// Creates a monthly category budget via `POST /api/v1/budgets` (`FR-15`).
  Future<Map<String, dynamic>> createBudget({
    required String month,
    required int categoryId,
    required double limitAmount,
  }) {
    final body = <String, dynamic>{
      'month': month,
      'categoryId': categoryId,
      'limitAmount': limitAmount,
    };

    return _readJson(
      _client.post(
        _budgetsUri,
        headers: _headers(),
        body: jsonEncode(body),
      ),
      acceptedStatuses: const {200, 201},
    );
  }

  /// Updates an existing budget limit via `PATCH /api/v1/budgets/{id}` (`FR-16`).
  Future<Map<String, dynamic>> updateBudget(
    int id, {
    required double limitAmount,
  }) {
    final uri = _budgetsUri.replace(path: '${_budgetsUri.path}/$id');

    return _readJson(
      _client.patch(
        uri,
        headers: _headers(),
        body: jsonEncode({'limitAmount': limitAmount}),
      ),
      acceptedStatuses: const {200},
    );
  }

  /// Deletes a budget via `DELETE /api/v1/budgets/{id}` (`FR-16`).
  Future<void> deleteBudget(int id) async {
    final uri = _budgetsUri.replace(path: '${_budgetsUri.path}/$id');
    final response = await _send(_client.delete(uri, headers: _headers()));

    if (response.statusCode != 204 && response.statusCode != 200) {
      throw _buildError(
        response,
        fallback: 'Xóa ngân sách thất bại (HTTP ${response.statusCode}).',
      );
    }
  }

  Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw const BudgetApiException(
        'Máy chủ phản hồi quá lâu. Vui lòng thử lại.',
      );
    } on http.ClientException {
      throw const BudgetApiException('Không kết nối được máy chủ.');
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

  BudgetApiException _buildError(
    http.Response response, {
    required String fallback,
  }) {
    final data = _tryDecodeMap(response);
    final message = data?['message'];

    return BudgetApiException(
      message is String && message.trim().isNotEmpty && response.statusCode < 500
          ? message.trim()
          : fallback,
      statusCode: response.statusCode,
    );
  }

  Future<Map<String, dynamic>> _readJson(
    Future<http.Response> request, {
    required Set<int> acceptedStatuses,
  }) async {
    final response = await _send(request);
    final data = _tryDecodeMap(response);

    if (!acceptedStatuses.contains(response.statusCode)) {
      throw _buildError(
        response,
        fallback: 'Yêu cầu thất bại (HTTP ${response.statusCode}).',
      );
    }

    if (data == null) {
      throw const BudgetApiException('Phản hồi máy chủ không hợp lệ.');
    }

    return data;
  }
}
