import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'session_manager.dart';

class ReportApiException implements Exception {
  const ReportApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ReportApi {
  ReportApi(this._client);

  final http.Client _client;

  static const _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  Uri get _exportUri => Uri.parse('$_baseUrl/api/v1/reports/export.csv');

  Future<Uint8List> exportCsv({
    required DateTime from,
    required DateTime to,
  }) async {
    final token = SessionManager.instance.accessToken;
    if (token == null || token.isEmpty) {
      throw const ReportApiException(
        'Bạn cần đăng nhập trước khi xuất báo cáo.',
        statusCode: 401,
      );
    }

    final uri = _exportUri.replace(
      queryParameters: {'from': _formatDate(from), 'to': _formatDate(to)},
    );

    late final http.Response response;
    try {
      response = await _client
          .get(
            uri,
            headers: {'Authorization': 'Bearer $token', 'Accept': 'text/csv'},
          )
          .timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw const ReportApiException(
        'Máy chủ phản hồi quá lâu. Vui lòng thử lại.',
      );
    } on http.ClientException {
      throw const ReportApiException('Không kết nối được máy chủ.');
    }

    if (response.statusCode != 200) {
      final message = _readErrorMessage(response);
      throw ReportApiException(
        message ?? 'Xuất báo cáo thất bại (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    if (response.bodyBytes.isEmpty) {
      throw const ReportApiException('Báo cáo CSV không có dữ liệu.');
    }

    return response.bodyBytes;
  }

  String _formatDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  String? _readErrorMessage(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic> && decoded['message'] is String) {
        return decoded['message'] as String;
      }
    } on FormatException {
      // Error response may not contain JSON.
    }
    return null;
  }
}
