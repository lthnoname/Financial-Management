import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../core/network/auth_api.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../widgets/auth_ui_components.dart';
import 'otp_verification_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _httpClient = http.Client();
  late final _authApi = AuthApi(_httpClient);
  final _usernameController = TextEditingController();
  String? _usernameError;
  bool _isLoading = false;

  @override
  void dispose() {
    _httpClient.close();
    _usernameController.dispose();
    super.dispose();
  }

  bool _validate() {
    final username = _usernameController.text.trim();
    if (username.isEmpty) {
      setState(() => _usernameError = 'Vui lòng nhập tên đăng nhập');
      return false;
    }
    setState(() => _usernameError = null);
    return true;
  }

  Future<void> _handleSubmit() async {
    if (_isLoading) return;
    FocusScope.of(context).unfocus();
    if (!_validate()) return;

    final username = _usernameController.text.trim();
    setState(() => _isLoading = true);
    try {
      await _authApi.post('forgot-password', {'identifier': username});
      if (!mounted) return;
      Navigator.of(context).pushNamed(
        AppRoutes.verifyOtp,
        arguments: OtpVerificationArgs(
          username: username,
          mode: OtpMode.forgotPassword,
        ),
      );
    } on AuthApiException catch (error) {
      if (!mounted) return;
      setState(() => _usernameError = error.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPageShell(
      appBar: AppBar(
        title: const Text('Khôi phục mật khẩu'),
        backgroundColor: Colors.transparent,
      ),
      footerWidget: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Nhớ lại mật khẩu?',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Đăng nhập ngay'),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const AuthStepIndicator(
            currentStep: 1,
            totalSteps: 3,
            label: 'Xác định tài khoản',
          ),
          const SizedBox(height: 18),

          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.lock_reset_rounded,
                  color: AppColors.primary,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Quên mật khẩu?', style: AppTextStyles.h2),
                    const SizedBox(height: 2),
                    Text(
                      'Nhận mã OTP 6 số để đặt lại mật khẩu mới.',
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          AppTextField(
            label: 'Tên đăng nhập',
            hintText: 'Nhập tên tài khoản của bạn',
            controller: _usernameController,
            errorText: _usernameError,
            autofillHints: const [AutofillHints.username],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _handleSubmit(),
            prefixIcon: const Icon(Icons.account_circle_outlined),
            onChanged: (_) {
              if (_usernameError != null) {
                setState(() => _usernameError = null);
              }
            },
          ),
          const SizedBox(height: 24),

          AppButton(
            label: 'Gửi mã xác nhận',
            isLoading: _isLoading,
            size: AppButtonSize.large,
            icon: Icons.send_rounded,
            onPressed: _handleSubmit,
          ),
        ],
      ),
    );
  }
}
