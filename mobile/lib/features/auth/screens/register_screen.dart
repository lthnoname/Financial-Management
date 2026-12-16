import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../core/network/auth_api.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../widgets/auth_ui_components.dart';
import 'otp_verification_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@.]+(?:\.[^\s@.]+)+$');

  final _httpClient = http.Client();
  late final _authApi = AuthApi(_httpClient);
  final _fullNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _usernameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmPasswordFocus = FocusNode();

  String? _fullNameError;
  String? _usernameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmPasswordError;

  bool _isLoading = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _usernameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmPasswordFocus.dispose();
    _httpClient.close();
    super.dispose();
  }

  bool _validateForm() {
    bool isValid = true;
    final fullName = _fullNameController.text.trim();
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    setState(() {
      if (fullName.isEmpty) {
        _fullNameError = 'Vui lòng nhập họ và tên';
        isValid = false;
      } else if (fullName.length > 100) {
        _fullNameError = 'Họ và tên tối đa 100 ký tự';
        isValid = false;
      } else {
        _fullNameError = null;
      }

      if (username.isEmpty) {
        _usernameError = 'Vui lòng nhập tên đăng nhập';
        isValid = false;
      } else if (username.length < 3) {
        _usernameError = 'Tên đăng nhập tối thiểu 3 ký tự';
        isValid = false;
      } else if (username.length > 100) {
        _usernameError = 'Tên đăng nhập tối đa 100 ký tự';
        isValid = false;
      } else if (username.contains(' ')) {
        _usernameError = 'Tên đăng nhập không được chứa khoảng trắng';
        isValid = false;
      } else {
        _usernameError = null;
      }

      if (email.isEmpty) {
        _emailError = 'Vui lòng nhập email để nhận mã OTP';
        isValid = false;
      } else if (email.length > 254 || !_emailPattern.hasMatch(email)) {
        _emailError = 'Vui lòng nhập email hợp lệ';
        isValid = false;
      } else {
        _emailError = null;
      }

      if (password.isEmpty) {
        _passwordError = 'Vui lòng nhập mật khẩu';
        isValid = false;
      } else if (password.length < 6) {
        _passwordError = 'Mật khẩu phải từ 6 ký tự trở lên';
        isValid = false;
      } else {
        _passwordError = null;
      }

      if (confirmPassword.isEmpty) {
        _confirmPasswordError = 'Vui lòng xác nhận mật khẩu';
        isValid = false;
      } else if (confirmPassword != password) {
        _confirmPasswordError = 'Mật khẩu xác nhận không khớp';
        isValid = false;
      } else {
        _confirmPasswordError = null;
      }
    });

    return isValid;
  }

  Future<void> _handleRegister() async {
    if (_isLoading) return;
    FocusScope.of(context).unfocus();
    if (!_validateForm()) return;

    final identifier = _usernameController.text.trim();
    setState(() => _isLoading = true);

    try {
      final data = await _authApi.post(
        'register',
        {
          'identifier': identifier,
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
          'fullName': _fullNameController.text.trim(),
        },
        expectedStatus: 201,
      );

      if (!mounted) return;
      if (data['verificationRequired'] == true) {
        Navigator.of(context).pushNamed(
          AppRoutes.verifyOtp,
          arguments: OtpVerificationArgs(
            username: identifier,
            mode: OtpMode.register,
          ),
        );
      } else {
        Navigator.of(context).pushReplacementNamed(AppRoutes.login);
      }
    } on AuthApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final password = _passwordController.text;
    final confirm = _confirmPasswordController.text;

    return AuthPageShell(
      appBar: AppBar(
        title: const Text('Đăng ký tài khoản'),
        backgroundColor: Colors.transparent,
      ),
      footerWidget: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Đã có tài khoản?',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Đăng nhập'),
          ),
        ],
      ),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const AuthStepIndicator(
              currentStep: 1,
              totalSteps: 2,
              label: 'Tạo tài khoản',
            ),
            const SizedBox(height: 18),
            Text('Tạo tài khoản mới', style: AppTextStyles.h1),
            const SizedBox(height: 6),
            Text(
              'Khởi tạo ví cá nhân PocketBudget chỉ trong vài bước.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 22),

            AppTextField(
              label: 'Họ và tên',
              hintText: 'Nhập họ và tên của bạn',
              isRequired: true,
              controller: _fullNameController,
              errorText: _fullNameError,
              autofillHints: const [AutofillHints.name],
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => _usernameFocus.requestFocus(),
              prefixIcon: const Icon(Icons.badge_outlined),
              onChanged: (_) {
                if (_fullNameError != null) {
                  setState(() => _fullNameError = null);
                }
              },
            ),
            const SizedBox(height: 14),

            AppTextField(
              label: 'Tên đăng nhập',
              hintText: 'Tối thiểu 3 ký tự, không dấu cách',
              isRequired: true,
              controller: _usernameController,
              focusNode: _usernameFocus,
              errorText: _usernameError,
              autofillHints: const [AutofillHints.newUsername],
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => _emailFocus.requestFocus(),
              prefixIcon: const Icon(Icons.account_circle_outlined),
              onChanged: (_) {
                if (_usernameError != null) {
                  setState(() => _usernameError = null);
                }
              },
            ),
            const SizedBox(height: 14),

            AppTextField(
              label: 'Email nhận mã OTP',
              hintText: 'name@example.com',
              isRequired: true,
              controller: _emailController,
              focusNode: _emailFocus,
              errorText: _emailError,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => _passwordFocus.requestFocus(),
              prefixIcon: const Icon(Icons.email_outlined),
              onChanged: (_) {
                if (_emailError != null) {
                  setState(() => _emailError = null);
                }
              },
            ),
            const SizedBox(height: 18),
            const Divider(),
            const SizedBox(height: 18),

            AppTextField(
              label: 'Mật khẩu',
              hintText: 'Tối thiểu 6 ký tự',
              isRequired: true,
              controller: _passwordController,
              focusNode: _passwordFocus,
              isPassword: true,
              errorText: _passwordError,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => _confirmPasswordFocus.requestFocus(),
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              onChanged: (_) {
                setState(() {
                  if (_passwordError != null) _passwordError = null;
                });
              },
            ),
            const SizedBox(height: 12),

            PasswordStrengthMeter(
              password: password,
              requirements: [
                PasswordRequirement(
                  label: 'Tối thiểu 6 ký tự',
                  met: password.length >= 6,
                ),
                PasswordRequirement(
                  label: 'Xác nhận mật khẩu trùng khớp',
                  met: password.isNotEmpty && confirm == password,
                ),
              ],
            ),
            const SizedBox(height: 14),

            AppTextField(
              label: 'Xác nhận mật khẩu',
              hintText: 'Nhập lại mật khẩu vừa tạo',
              isRequired: true,
              controller: _confirmPasswordController,
              focusNode: _confirmPasswordFocus,
              isPassword: true,
              errorText: _confirmPasswordError,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _handleRegister(),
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
              label: 'Tạo tài khoản',
              isLoading: _isLoading,
              size: AppButtonSize.large,
              icon: Icons.person_add_alt_1_rounded,
              onPressed: _handleRegister,
            ),
          ],
        ),
      ),
    );
  }
}
