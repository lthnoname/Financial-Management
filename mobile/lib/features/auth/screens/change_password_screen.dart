import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../core/network/auth_api.dart';
import '../../../core/network/session_manager.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';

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
    final isWide = MediaQuery.of(context).size.width >= 600;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Đổi mật khẩu'),
          centerTitle: true,
          elevation: 0,
          backgroundColor: Colors.transparent,
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: isWide ? 32 : 20,
                vertical: 16,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Container(
                  decoration: isWide
                      ? BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.border),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        )
                      : null,
                  padding: EdgeInsets.all(isWide ? 32 : 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header Icon
                      Center(
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            color: AppColors.primaryContainer,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.08),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.lock_person_rounded,
                            color: AppColors.primary,
                            size: 38,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Đổi mật khẩu',
                        style: AppTextStyles.h1,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Xác nhận mật khẩu hiện tại trước khi thiết lập mật khẩu mới cho tài khoản',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 28),

                      AppTextField(
                        label: 'Mật khẩu hiện tại',
                        hintText: 'Nhập mật khẩu đang sử dụng',
                        isRequired: true,
                        controller: _oldPasswordController,
                        isPassword: true,
                        errorText: _oldPasswordError,
                        textInputAction: TextInputAction.next,
                        onSubmitted: (_) => _newPasswordFocus.requestFocus(),
                        prefixIcon: const Icon(
                          Icons.lock_clock_outlined,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        onChanged: (_) {
                          if (_oldPasswordError != null) {
                            setState(() => _oldPasswordError = null);
                          }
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
                        textInputAction: TextInputAction.next,
                        onSubmitted: (_) =>
                            _confirmPasswordFocus.requestFocus(),
                        prefixIcon: const Icon(
                          Icons.lock_outline_rounded,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        onChanged: (_) {
                          if (_newPasswordError != null) {
                            setState(() => _newPasswordError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 16),

                      AppTextField(
                        label: 'Xác nhận mật khẩu mới',
                        hintText: 'Nhập lại mật khẩu mới',
                        isRequired: true,
                        controller: _confirmPasswordController,
                        focusNode: _confirmPasswordFocus,
                        isPassword: true,
                        errorText: _confirmPasswordError,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _handleSubmit(),
                        prefixIcon: const Icon(
                          Icons.lock_reset_rounded,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        onChanged: (_) {
                          if (_confirmPasswordError != null) {
                            setState(() => _confirmPasswordError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 28),

                      AppButton(
                        label: 'Cập nhật mật khẩu',
                        isLoading: _isLoading,
                        size: AppButtonSize.large,
                        icon: Icons.check_circle_rounded,
                        onPressed: _handleSubmit,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
