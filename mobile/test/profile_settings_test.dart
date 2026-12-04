import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/app.dart';
import 'package:mobile/core/network/session_manager.dart';
import 'package:mobile/core/routing/app_routes.dart';

void main() {
  setUp(() {
    SessionManager.instance.clear();
  });

  testWidgets(
    'opens Profile & Settings from Dashboard and updates full name & avatar',
    (tester) async {
      await tester.pumpWidget(const FinanceApp());

      final avatarButton = find.byTooltip('Hồ sơ & Thiết lập');
      expect(avatarButton, findsOneWidget);
      await tester.tap(avatarButton);
      await tester.pumpAndSettle();

      expect(find.text('Hồ sơ & Thiết lập'), findsOneWidget);
      expect(find.text('Thông tin cá nhân'), findsOneWidget);

      // Update Họ và tên
      final fullNameField = find.byType(TextFormField).first;
      await tester.enterText(fullNameField, 'Trần Lê Anh Khoa');
      await tester.pump();

      // Open avatar preset sheet and select an icon preset
      await tester.tap(find.text('Đổi biểu tượng Avatar'));
      await tester.pumpAndSettle();
      expect(find.text('Chọn ảnh đại diện'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.savings_rounded));
      await tester.pumpAndSettle();

      final saveProfileBtn = find.text('Lưu thông tin');
      await tester.ensureVisible(saveProfileBtn);
      await tester.tap(saveProfileBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('Cập nhật thông tin cá nhân thành công!'),
        findsOneWidget,
      );
      expect(SessionManager.instance.fullName, 'Trần Lê Anh Khoa');
      expect(SessionManager.instance.avatarIndex, 6);

      // Navigate back to Dashboard and verify updated greeting & avatar
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Chào Khoa, một ngày tốt lành!'), findsOneWidget);
      expect(find.byIcon(Icons.savings_rounded), findsOneWidget);
    },
  );

  testWidgets(
    'updates currency and timezone via PATCH /api/v1/me and syncs Dashboard',
    (tester) async {
      SessionManager.instance.setAuthTokens(
        accessToken: 'jwt-token',
        refreshToken: 'refresh-token',
      );
      SessionManager.instance.updateFromProfileJson({
        'identifier': 'khoa_dev',
        'fullName': 'Anh Khoa',
        'currency': 'VND',
        'timezone': 'Asia/Saigon',
      });

      final requests = <String>[];
      Map<String, dynamic>? patchedBody;

      await http.runWithClient(
        () async {
          await tester.pumpWidget(const FinanceApp());

          await tester.tap(find.byTooltip('Hồ sơ & Thiết lập'));
          await tester.pumpAndSettle();

          expect(
            requests,
            containsAll([
              'GET /api/v1/me',
              'GET /api/v1/categories',
              'GET /api/v1/transactions',
            ]),
          );

          // Change currency to USD
          final currencyDropdown = find.byType(DropdownButtonFormField<String>).at(0);
          await tester.ensureVisible(currencyDropdown);
          await tester.tap(currencyDropdown);
          await tester.pumpAndSettle();
          await tester.tap(find.text('USD — Đô la Mỹ').last);
          await tester.pumpAndSettle();

          // Change timezone to Asia/Tokyo
          final timezoneDropdown = find.byType(DropdownButtonFormField<String>).at(1);
          await tester.ensureVisible(timezoneDropdown);
          await tester.tap(timezoneDropdown);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Asia/Tokyo (Nhật Bản, UTC+9)').last);
          await tester.pumpAndSettle();

          final saveSettingsBtn = find.text('Lưu thiết lập');
          await tester.ensureVisible(saveSettingsBtn);
          await tester.tap(saveSettingsBtn);
          await tester.pumpAndSettle();

          expect(
            requests,
            containsAll([
              'GET /api/v1/me',
              'GET /api/v1/categories',
              'GET /api/v1/transactions',
              'PATCH /api/v1/me',
            ]),
          );
          expect(patchedBody, {
            'currency': 'USD',
            'timezone': 'Asia/Tokyo',
          });
          expect(SessionManager.instance.currency, 'USD');
          expect(SessionManager.instance.timezone, 'Asia/Tokyo');

          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(find.text('USD'), findsOneWidget);
        },
        () => MockClient((request) async {
          requests.add('${request.method} ${request.url.path}');
          expect(request.headers['authorization'], 'Bearer jwt-token');
          
          if (request.url.path == '/api/v1/categories') {
            return http.Response(
              '[]',
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }

          if (request.url.path == '/api/v1/transactions') {
            return http.Response(
              jsonEncode({'content': []}),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.method == 'PATCH') {
            patchedBody = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'id': 1,
                'identifier': 'khoa_dev',
                'fullName': 'Anh Khoa',
                'currency': patchedBody!['currency'],
                'timezone': patchedBody!['timezone'],
                'openingBalance': 0,
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(
            jsonEncode({
              'id': 1,
              'identifier': 'khoa_dev',
              'fullName': 'Anh Khoa',
              'currency': 'VND',
              'timezone': 'Asia/Saigon',
              'openingBalance': 0,
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
    },
  );

  testWidgets(
    'ChangePasswordScreen validates inputs and submits PATCH /api/v1/me',
    (tester) async {
      SessionManager.instance.setAuthTokens(
        accessToken: 'jwt-token',
        refreshToken: 'refresh-token',
      );
      SessionManager.instance.updateFromProfileJson({
        'identifier': 'khoa_dev',
        'fullName': 'Anh Khoa',
      });

      Map<String, dynamic>? sentBody;

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const FinanceApp(initialRoute: AppRoutes.changePassword),
          );

          final submitBtn = find.text('Cập nhật mật khẩu');
          await tester.ensureVisible(submitBtn);
          await tester.tap(submitBtn);
          await tester.pump();
          expect(find.text('Vui lòng nhập mật khẩu hiện tại'), findsOneWidget);

          // Same old and new password
          await tester.enterText(find.byType(TextFormField).at(0), 'secret123');
          await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
          await tester.enterText(find.byType(TextFormField).at(2), 'mismatch');
          await tester.ensureVisible(submitBtn);
          await tester.tap(submitBtn);
          await tester.pump();
          expect(
            find.text('Mật khẩu mới phải khác mật khẩu hiện tại'),
            findsOneWidget,
          );
          expect(find.text('Mật khẩu xác nhận không khớp'), findsOneWidget);

          // Valid passwords
          await tester.enterText(find.byType(TextFormField).at(1), 'newpass123');
          await tester.enterText(find.byType(TextFormField).at(2), 'newpass123');
          await tester.ensureVisible(submitBtn);
          await tester.tap(submitBtn);
          await tester.pumpAndSettle();

          expect(sentBody, {
            'oldPassword': 'secret123',
            'newPassword': 'newpass123',
          });
        },
        () => MockClient((request) async {
          expect(request.method, 'PATCH');
          expect(request.url.path, '/api/v1/me');
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'id': 1,
              'identifier': 'khoa_dev',
              'fullName': 'Anh Khoa',
              'currency': 'VND',
              'timezone': 'Asia/Saigon',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
    },
  );

  testWidgets(
    'ProfileSettingsScreen shows error view and retries loading profile',
    (tester) async {
      SessionManager.instance.setAuthTokens(
        accessToken: 'jwt-token',
        refreshToken: 'refresh-token',
      );
      var callCount = 0;

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const FinanceApp(initialRoute: AppRoutes.profileSettings),
          );
          await tester.pumpAndSettle();

          expect(find.text('Không thể tải hồ sơ'), findsOneWidget);
          expect(find.text('Thử lại'), findsOneWidget);

          await tester.tap(find.text('Thử lại'));
          await tester.pumpAndSettle();

          expect(callCount, 2);
          expect(find.text('Thông tin cá nhân'), findsOneWidget);
        },
        () => MockClient((request) async {
          callCount++;
          if (callCount == 1) {
            return http.Response('Server Error', 500);
          }
          return http.Response(
            jsonEncode({
              'id': 1,
              'identifier': 'khoa_dev',
              'fullName': 'Anh Khoa',
              'currency': 'VND',
              'timezone': 'Asia/Saigon',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
    },
  );
}
