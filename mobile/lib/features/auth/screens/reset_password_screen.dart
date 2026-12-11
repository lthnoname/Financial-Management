import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../core/network/auth_api.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../widgets/auth_ui_components.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({
    super.key,
    required this.username,
    required this.resetToken,
  });

  final String username;
  final String resetToken;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _httpClient = http.Client();
  late final _authApi = AuthApi(_httpClient);
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _confirmFocus = FocusNode();

  String? _newPasswordError;
  String? _confirmPasswordError;
  bool _isLoading = false;

  @override
  void dispose() {
    _httpClient.close();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  bool _validate() {
    bool isValid = true;
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    setState(() {
      if (newPassword.isEmpty) {
        _newPasswordError = 'Vui lòng nhập mật khẩu mới';
        isValid = false;
      } else if (newPassword.length < 6) {
        _newPasswordError = 'Mật khẩu phải có ít nhất 6 ký tự';
        isValid = false;
      } else {
        _newPasswordError = null;
      }

      if (confirmPassword.isEmpty) {
        _confirmPasswordError = 'Vui lòng xác nhận lại mật khẩu mới';
        isValid = false;
      } else if (confirmPassword != newPassword) {
        _confirmPasswordError = 'Mật khẩu xác nhận không khớp';
        isValid = false;
      } else {
        _confirmPasswordError = null;
      }
    });

    return isValid;
  }

  Future<void> _handleSubmit() async {
    if (_isLoading) return;
    FocusScope.of(context).unfocus();
    if (!_validate()) return;

    setState(() => _isLoading = true);
    try {
      await _authApi.post('reset-password', {
        'identifier': widget.username,
        'resetToken': widget.resetToken,
        'newPassword': _newPasswordController.text,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.success,
          content: Text('Đặt lại mật khẩu thành công! Vui lòng đăng nhập lại.'),
        ),
      );
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
    } on AuthApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    return AuthPageShell(
      appBar: AppBar(
        title: const Text('Đặt lại mật khẩu'),
        backgroundColor: Colors.transparent,
      ),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const AuthStepIndicator(
              currentStep: 3,
              totalSteps: 3,
              label: 'Tạo mật khẩu mới',
            ),
            const SizedBox(height: 18),

            Text('Tạo mật khẩu mới', style: AppTextStyles.h2),
            const SizedBox(height: 6),
            Text(
              'Thiết lập mật khẩu an toàn mới cho tài khoản:',
              style: AppTextStyles.bodySmall,
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.person_outline_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        widget.username,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleMedium.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),

            AppTextField(
              label: 'Mật khẩu mới',
              hintText: 'Tối thiểu 6 ký tự',
              controller: _newPasswordController,
              isPassword: true,
              errorText: _newPasswordError,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => _confirmFocus.requestFocus(),
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              onChanged: (_) {
                setState(() {
                  if (_newPasswordError != null) _newPasswordError = null;
                });
              },
            ),
            const SizedBox(height: 12),

            PasswordStrengthMeter(
              password: newPassword,
              requirements: [
                PasswordRequirement(
                  label: 'Tối thiểu 6 ký tự',
                  met: newPassword.length >= 6,
                ),
                PasswordRequirement(
                  label: 'Khớp với mật khẩu xác nhận',
                  met: newPassword.isNotEmpty &&
                      confirmPassword == newPassword,
                ),
              ],
            ),
            const SizedBox(height: 14),

            AppTextField(
              label: 'Xác nhận mật khẩu mới',
              hintText: 'Nhập lại mật khẩu mới vừa nhập',
              controller: _confirmPasswordController,
              focusNode: _confirmFocus,
              isPassword: true,
              errorText: _confirmPasswordError,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _handleSubmit(),
              prefixIcon: const Icon(Icons.lock_reset_rounded),
              onChanged: (_) {
                setState(() {
                  if (_confirmPasswordError != null) {
                    _confirmPasswordError = null;
                  }
                });
              },
            ),
            const SizedBox(height: 24),

            AppButton(
              label: 'Cập nhật mật khẩu',
              isLoading: _isLoading,
              size: AppButtonSize.large,
              icon: Icons.check_circle_outline_rounded,
              onPressed: _handleSubmit,
            ),
          ],
        ),
      ),
    );
  }
}
