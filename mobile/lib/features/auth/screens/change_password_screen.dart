import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../core/network/auth_api.dart';
import '../../../core/network/session_manager.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../widgets/auth_ui_components.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _httpClient = http.Client();
  late final _authApi = AuthApi(_httpClient);
  final _session = SessionManager.instance;

  final _oldPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _newPasswordFocus = FocusNode();
  final _confirmPasswordFocus = FocusNode();

  String? _oldPasswordError;
  String? _newPasswordError;
  String? _confirmPasswordError;
  bool _isLoading = false;

  @override
  void dispose() {
    _httpClient.close();
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _newPasswordFocus.dispose();
    _confirmPasswordFocus.dispose();
    super.dispose();
  }

  bool _validateForm() {
    bool isValid = true;
    final oldPassword = _oldPasswordController.text;
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    setState(() {
      if (oldPassword.isEmpty) {
        _oldPasswordError = 'Vui lòng nhập mật khẩu hiện tại';
        isValid = false;
      } else {
        _oldPasswordError = null;
      }

      if (newPassword.isEmpty) {
        _newPasswordError = 'Vui lòng nhập mật khẩu mới';
        isValid = false;
      } else if (newPassword.length < 6) {
        _newPasswordError = 'Mật khẩu mới phải có ít nhất 6 ký tự';
        isValid = false;
      } else if (oldPassword.isNotEmpty && newPassword == oldPassword) {
        _newPasswordError = 'Mật khẩu mới phải khác mật khẩu hiện tại';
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
    if (!_validateForm()) return;

    final oldPassword = _oldPasswordController.text;
    final newPassword = _newPasswordController.text;

    setState(() => _isLoading = true);

    final token = _session.accessToken;
    if (token != null && token.isNotEmpty) {
      try {
        // FR-05 API contract per docs/api-spec.md: PATCH /api/v1/me
        await _authApi.changePassword(
          token,
          oldPassword: oldPassword,
          newPassword: newPassword,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.success,
            content: Text('Đổi mật khẩu thành công!'),
          ),
        );
        Navigator.of(context).pop();
      } on AuthApiException catch (error) {
        if (!mounted) return;
        if (error.statusCode == 422 &&
            error.message.toLowerCase().contains('mật khẩu')) {
          setState(() => _oldPasswordError = error.message);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
      return;
    }

    // Demo mode (không có JWT token)
    await Future.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    setState(() => _isLoading = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.success,
        content: Text('Đổi mật khẩu thành công (Chế độ Demo)!'),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final oldPassword = _oldPasswordController.text;
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    return AuthPageShell(
      appBar: AppBar(
        title: const Text('Đổi mật khẩu'),
        backgroundColor: Colors.transparent,
      ),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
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
                    Icons.lock_person_rounded,
                    color: AppColors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Bảo mật tài khoản', style: AppTextStyles.h2),
                      const SizedBox(height: 2),
                      Text(
                        'Xác nhận mật khẩu hiện tại trước khi đặt mật khẩu mới.',
                        style: AppTextStyles.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            AppTextField(
              label: 'Mật khẩu hiện tại',
              hintText: 'Nhập mật khẩu đang sử dụng',
              isRequired: true,
              controller: _oldPasswordController,
              isPassword: true,
              errorText: _oldPasswordError,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => _newPasswordFocus.requestFocus(),
              prefixIcon: const Icon(Icons.lock_clock_outlined),
              onChanged: (_) {
                setState(() {
                  if (_oldPasswordError != null) _oldPasswordError = null;
                });
              },
            ),
            const SizedBox(height: 16),

            AppTextField(
              label: 'Mật khẩu mới',
              hintText: 'Tối thiểu 6 ký tự',
              isRequired: true,
              controller: _newPasswordController,
              focusNode: _newPasswordFocus,
              isPassword: true,
              errorText: _newPasswordError,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => _confirmPasswordFocus.requestFocus(),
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
                  label: 'Khác mật khẩu hiện tại',
                  met: newPassword.isNotEmpty && newPassword != oldPassword,
                ),
                PasswordRequirement(
                  label: 'Khớp mật khẩu xác nhận',
                  met: newPassword.isNotEmpty &&
                      confirmPassword == newPassword,
                ),
              ],
            ),
            const SizedBox(height: 14),

            AppTextField(
              label: 'Xác nhận mật khẩu mới',
              hintText: 'Nhập lại mật khẩu mới',
              isRequired: true,
              controller: _confirmPasswordController,
              focusNode: _confirmPasswordFocus,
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
              icon: Icons.verified_user_outlined,
              isLoading: _isLoading,
              size: AppButtonSize.large,
              onPressed: _handleSubmit,
            ),
          ],
        ),
      ),
    );
  }
}
