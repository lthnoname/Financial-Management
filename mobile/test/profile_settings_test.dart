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
    'updates wallet settings via PATCH /api/v1/me and syncs Dashboard',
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

          // Open Currency Bottom Sheet and select USD
          final currencyRow = find.byKey(const Key('currency_setting_row'));
          await tester.ensureVisible(currencyRow);
          await tester.tap(currencyRow);
          await tester.pumpAndSettle();
          expect(find.text('Chọn đơn vị tiền tệ'), findsOneWidget);
          await tester.tap(find.text('Đô la Mỹ').last);
          await tester.pumpAndSettle();

          // Open Timezone Bottom Sheet, search Tokyo, and select Asia/Tokyo
          final timezoneRow = find.byKey(const Key('timezone_setting_row'));
          await tester.ensureVisible(timezoneRow);
          await tester.tap(timezoneRow);
          await tester.pumpAndSettle();
          expect(find.text('Chọn múi giờ hiển thị'), findsOneWidget);
          await tester.enterText(find.byType(TextField).last, 'Tokyo');
          await tester.pumpAndSettle();
          await tester.tap(find.text('Asia/Tokyo').last);
          await tester.pumpAndSettle();

          expect(find.text('Lưu thiết lập'), findsOneWidget);

          final openingBalanceField =
              find.byKey(const ValueKey('openingBalanceField'));
          await tester.ensureVisible(openingBalanceField);
          await tester.enterText(openingBalanceField, '1250.50');
          await tester.pump();
          expect(find.text('Hiển thị: \$1,250.50'), findsOneWidget);

          final saveSettingsBtn = find.text('Lưu thiết lập');
          await tester.ensureVisible(saveSettingsBtn);
          await tester.tap(saveSettingsBtn);
          await tester.pumpAndSettle();

          expect(find.text('Cập nhật số dư đầu kỳ?'), findsOneWidget);
          expect(requests, isNot(contains('PATCH /api/v1/me')));
          await tester.tap(find.text('Tiếp tục'));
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
            'openingBalance': 1250.5,
          });
          expect(SessionManager.instance.currency, 'USD');
          expect(SessionManager.instance.timezone, 'Asia/Tokyo');
          expect(SessionManager.instance.openingBalance, 1250.5);
          expect(
            tester.widget<TextFormField>(openingBalanceField).controller!.text,
            '1250.50',
          );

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
                'openingBalance': patchedBody!['openingBalance'],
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

  testWidgets('shows and validates the opening balance field', (tester) async {
    await tester.pumpWidget(
      const FinanceApp(initialRoute: AppRoutes.profileSettings),
    );
    await tester.pumpAndSettle();

    final openingBalanceField =
        find.byKey(const ValueKey('openingBalanceField'));
    expect(openingBalanceField, findsOneWidget);
    expect(find.text('Số dư đầu kỳ'), findsOneWidget);
    expect(
      tester.widget<TextFormField>(openingBalanceField).controller!.text,
      '0.00',
    );
    final openingBalanceInputDecorator = tester.widget<InputDecorator>(
      find.descendant(
        of: openingBalanceField,
        matching: find.byType(InputDecorator),
      ),
    );
    expect(openingBalanceInputDecorator.decoration.hintText, isNull);
    expect(openingBalanceInputDecorator.decoration.suffixText, 'VND');

    final currencyRow = find.byKey(const Key('currency_setting_row'));
    await tester.ensureVisible(currencyRow);
    await tester.tap(currencyRow);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đô la Mỹ').last);
    await tester.pumpAndSettle();

    await tester.enterText(openingBalanceField, '1234.50');
    await tester.pump();
    expect(find.text('Hiển thị: \$1,234.50'), findsOneWidget);

    final saveSettingsBtn =
        find.widgetWithText(ElevatedButton, 'Lưu thiết lập');
    Future<void> tapSaveSettings() async {
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tester.ensureVisible(saveSettingsBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveSettingsBtn);
      await tester.pump();
    }

    await tester.enterText(openingBalanceField, '1');
    await tester.enterText(openingBalanceField, '');
    await tapSaveSettings();
    expect(find.text('Vui lòng nhập số dư đầu kỳ'), findsOneWidget);

    await tester.enterText(openingBalanceField, '123.456');
    await tapSaveSettings();
    expect(
      find.text('Nhập số tiền hợp lệ, tối đa 2 chữ số thập phân'),
      findsOneWidget,
    );

    await tester.enterText(openingBalanceField, '10000000000000');
    await tapSaveSettings();
    expect(find.text('Số tiền vượt quá giới hạn cho phép'), findsOneWidget);
    expect(SessionManager.instance.openingBalance, 0);
  });

  testWidgets('prefills the current balance and keeps it when untouched', (
    tester,
  ) async {
    SessionManager.instance.updateFromProfileJson({'openingBalance': 500.25});

    await tester.pumpWidget(
      const FinanceApp(initialRoute: AppRoutes.profileSettings),
    );
    await tester.pumpAndSettle();

    final openingBalanceField =
        find.byKey(const ValueKey('openingBalanceField'));
    expect(
      tester.widget<TextFormField>(openingBalanceField).controller!.text,
      '500.25',
    );

    final saveSettingsBtn =
        find.widgetWithText(ElevatedButton, 'Đã lưu thiết lập');
    expect(saveSettingsBtn, findsOneWidget);
    expect(tester.widget<ElevatedButton>(saveSettingsBtn).onPressed, isNull);

    expect(find.text('Vui lòng nhập số dư đầu kỳ'), findsNothing);
    expect(find.text('Cập nhật số dư đầu kỳ?'), findsNothing);
    expect(SessionManager.instance.openingBalance, 500.25);
  });

  testWidgets('asks before changing opening balance and supports cancel', (
    tester,
  ) async {
    await tester.pumpWidget(
      const FinanceApp(initialRoute: AppRoutes.profileSettings),
    );
    await tester.pumpAndSettle();

    final openingBalanceField =
        find.byKey(const ValueKey('openingBalanceField'));
    await tester.enterText(openingBalanceField, '1250.50');
    await tester.pumpAndSettle();
    final saveSettingsBtn = find.text('Lưu thiết lập');
    await tester.ensureVisible(saveSettingsBtn);
    await tester.tap(saveSettingsBtn);
    await tester.pumpAndSettle();

    expect(find.text('Cập nhật số dư đầu kỳ?'), findsOneWidget);
    expect(
      find.textContaining('sẽ làm thay đổi số dư hiện tại được tính và các báo cáo'),
      findsOneWidget,
    );
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(find.text('Cập nhật số dư đầu kỳ?'), findsNothing);
    expect(SessionManager.instance.openingBalance, 0);

    await tester.ensureVisible(saveSettingsBtn);
    await tester.tap(saveSettingsBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect(SessionManager.instance.openingBalance, 1250.5);
    expect(find.text('Đã lưu thiết lập ví!'), findsOneWidget);
  });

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
