import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/app.dart';
import 'package:mobile/core/routing/app_routes.dart';
import 'package:mobile/features/auth/screens/login_screen.dart';
import 'package:mobile/features/dashboard/dashboard_screen.dart';

void main() {
  testWidgets('login uses the issued JWT to load the signed-in profile', (
    tester,
  ) async {
    final requests = <String>[];
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const FinanceApp(initialRoute: AppRoutes.login),
        );
        await tester.enterText(find.byType(EditableText).at(0), 'test-account');
        await tester.enterText(
          find.byType(EditableText).at(1),
          'test-password',
        );
        await tapAndSettle(tester, 'Đăng nhập');

        expect(
          requests,
          containsAll([
            'POST /api/v1/auth/login',
            'GET /api/v1/me',
            'GET /api/v1/categories',
            'GET /api/v1/transactions',
          ]),
        );
        final dashboard = tester.widget<DashboardScreen>(
          find.byType(DashboardScreen),
        );
        expect(dashboard.fullName, 'Tài khoản kiểm thử');
      },
      () => MockClient((request) async {
        requests.add('${request.method} ${request.url.path}');
        if (request.url.path == '/api/v1/auth/login') {
          return jsonResponse({
            'accessToken': 'test-access',
            'refreshToken': 'test-refresh',
          });
        }
        expect(request.headers['authorization'], 'Bearer test-access');

        if (request.url.path == '/api/v1/categories') {
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        if (request.url.path == '/api/v1/transactions') {
          return jsonResponse({'content': []});
        }

        if (request.url.path == '/api/v1/me') {
          return jsonResponse({'fullName': 'Tài khoản kiểm thử'});
        }

        throw StateError('Request không được mock: ${request.url.path}');
              }),
    );
  });

  testWidgets('recovery sends the OTP with the identifier and new password', (
    tester,
  ) async {
    final requests = <String>[];
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const FinanceApp(initialRoute: AppRoutes.forgotPassword),
        );
        await tester.enterText(find.byType(EditableText), 'test-account');
        await tapAndSettle(tester, 'Gửi mã xác nhận');

        final digits = '012345'.split('');
        for (var index = 0; index < digits.length; index++) {
          await tester.enterText(
            find.byType(EditableText).at(index),
            digits[index],
          );
        }
        await tapAndSettle(tester, 'Tiếp tục');
        await tester.enterText(find.byType(EditableText).at(0), 'new-password');
        await tester.enterText(find.byType(EditableText).at(1), 'new-password');
        await tapAndSettle(tester, 'Cập nhật mật khẩu');

        expect(requests, [
          '/api/v1/auth/forgot-password',
          '/api/v1/auth/reset-password',
        ]);
        expect(find.byType(LoginScreen), findsOneWidget);
      },
      () => MockClient((request) async {
        requests.add(request.url.path);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['identifier'], 'test-account');
        if (request.url.path == '/api/v1/auth/reset-password') {
          expect(body['resetToken'], '012345');
          expect(body['newPassword'], 'new-password');
        }
        return jsonResponse({'message': 'OK'});
      }),
    );
  });
}

http.Response jsonResponse(Map<String, dynamic> body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<void> tapAndSettle(WidgetTester tester, String label) async {
  final button = find.text(label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}
