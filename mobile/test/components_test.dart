import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/core/routing/routing.dart';
import 'package:mobile/core/theme/theme.dart';
import 'package:mobile/features/auth/screens/change_password_screen.dart';
import 'package:mobile/features/auth/screens/login_screen.dart';
import 'package:mobile/features/auth/screens/otp_verification_screen.dart';
import 'package:mobile/features/auth/screens/register_screen.dart';
import 'package:mobile/features/auth/widgets/auth_ui_components.dart';
import 'package:mobile/features/profile/screens/profile_settings_screen.dart';
import 'package:mobile/shared/widgets/widgets.dart';

void main() {
  group('UI Components Unit & Widget Tests', () {
    testWidgets('AppButton renders label and triggers callback on tap', (tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: AppButton(
              label: 'Test Button',
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.text('Test Button'), findsOneWidget);
      await tester.tap(find.text('Test Button'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('AppButton does not trigger callback when isLoading is true', (tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: AppButton(
              label: 'Loading Button',
              isLoading: true,
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(AppButton));
      await tester.pump();
      expect(tapped, isFalse);
    });

    testWidgets('AppTextField toggles password visibility on icon tap', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: AppTextField(
              label: 'Mật khẩu',
              isPassword: true,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);

      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pump();

      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    });

    testWidgets('AppEmptyState displays title, subtitle and action button', (tester) async {
      bool actionClicked = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: AppEmptyState(
              title: 'Không có giao dịch',
              subtitle: 'Hãy thêm giao dịch đầu tiên',
              actionLabel: 'Thêm mới',
              onAction: () => actionClicked = true,
            ),
          ),
        ),
      );

      expect(find.text('Không có giao dịch'), findsOneWidget);
      expect(find.text('Hãy thêm giao dịch đầu tiên'), findsOneWidget);
      expect(find.text('Thêm mới'), findsOneWidget);

      await tester.tap(find.text('Thêm mới'));
      await tester.pump();
      expect(actionClicked, isTrue);
    });

    testWidgets('AppErrorView displays title, error message and retry button', (tester) async {
      bool retried = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: AppErrorView(
              title: 'Lỗi tải trang',
              message: 'Mất kết nối mạng',
              onRetry: () => retried = true,
            ),
          ),
        ),
      );

      expect(find.text('Lỗi tải trang'), findsOneWidget);
      expect(find.text('Mất kết nối mạng'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);

      await tester.tap(find.text('Thử lại'));
      await tester.pump();
      expect(retried, isTrue);
    });

    testWidgets('AppLoadingIndicator displays custom message', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: AppLoadingIndicator(
              message: 'Đang tải dữ liệu...',
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Đang tải dữ liệu...'), findsOneWidget);
    });

    test('AppRouter contains initial and login route keys', () {
      final routes = AppRouter.routes;
      expect(routes.containsKey(AppRoutes.root), isTrue);
      expect(routes.containsKey(AppRoutes.login), isTrue);
    });

    testWidgets('AuthStepIndicator renders step count and label', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: AuthStepIndicator(
              currentStep: 2,
              totalSteps: 3,
              label: 'Xác thực mã OTP',
            ),
          ),
        ),
      );

      expect(find.text('Bước 2 / 3'), findsOneWidget);
      expect(find.text('Xác thực mã OTP'), findsOneWidget);
    });

    testWidgets('PasswordStrengthMeter reflects weak, medium, and strong levels', (tester) async {
      Widget buildMeter(String password) => MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: PasswordStrengthMeter(
                password: password,
                requirements: [
                  PasswordRequirement(
                    label: 'Tối thiểu 6 ký tự',
                    met: password.length >= 6,
                  ),
                ],
              ),
            ),
          );

      await tester.pumpWidget(buildMeter('123'));
      expect(find.text('Yếu'), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsOneWidget);

      await tester.pumpWidget(buildMeter('123456'));
      expect(find.text('Trung bình'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      await tester.pumpWidget(buildMeter('Secret99'));
      expect(find.text('Mạnh'), findsOneWidget);
    });

    testWidgets('OtpVerificationScreen supports pasting a 6-digit OTP', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const OtpVerificationScreen(
            args: OtpVerificationArgs(
              username: 'khoa_dev',
              mode: OtpMode.register,
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField).first, '654321');
      await tester.pump();

      const expectedDigits = ['6', '5', '4', '3', '2', '1'];
      for (var i = 0; i < expectedDigits.length; i++) {
        final field = tester.widget<TextField>(find.byType(TextField).at(i));
        expect(field.controller?.text, expectedDigits[i]);
      }
    });

    testWidgets('Auth and Profile screens render without overflow on 375x812 and 812x375', (tester) async {
      final screens = <Widget>[
        const LoginScreen(),
        const RegisterScreen(),
        const OtpVerificationScreen(
          args: OtpVerificationArgs(username: 'khoa_dev'),
        ),
        const ProfileSettingsScreen(),
        const ChangePasswordScreen(),
      ];

      for (final size in const [Size(375, 812), Size(812, 375)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        for (final screen in screens) {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.lightTheme,
              home: screen,
            ),
          );
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: '${screen.runtimeType} overflowed at $size',
          );
        }
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}
