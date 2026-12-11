import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../core/network/auth_api.dart';
import '../../../core/network/session_manager.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../widgets/auth_ui_components.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _httpClient = http.Client();
  late final _authApi = AuthApi(_httpClient);
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocusNode = FocusNode();

  String? _usernameError;
  String? _passwordError;
  bool _isLoading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _passwordFocusNode.dispose();
    _httpClient.close();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (_isLoading) return;
    FocusScope.of(context).unfocus();

    final identifier = _usernameController.text.trim();
    final password = _passwordController.text;

    setState(() {
      _usernameError = identifier.isEmpty ? 'Vui lòng nhập tài khoản' : null;
      _passwordError = password.isEmpty ? 'Vui lòng nhập mật khẩu' : null;
    });
    if (_usernameError != null || _passwordError != null) return;

    setState(() => _isLoading = true);

    try {
      final data = await _authApi.post('login', {
        'identifier': identifier,
        'password': password,
      });

      final accessToken = data['accessToken'];
      final refreshToken = data['refreshToken'];
      if (accessToken is! String ||
          accessToken.isEmpty ||
          refreshToken is! String ||
          refreshToken.isEmpty) {
        throw const AuthApiException('Phản hồi đăng nhập thiếu token.');
      }

      if (!mounted) return;
      final profile = await _authApi.getProfile(accessToken);
      final fullName = profile['fullName'];
      if (fullName is! String || fullName.trim().isEmpty) {
        throw const AuthApiException('Phản hồi hồ sơ thiếu tên tài khoản.');
      }

      final session = SessionManager.instance;
      session.clear();
      session.setAuthTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
      session.updateFromProfileJson({
        'identifier': identifier,
        ...profile,
      });

      if (!mounted) return;
      Navigator.of(context)
          .pushReplacementNamed(AppRoutes.dashboard, arguments: fullName);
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
    return AuthPageShell(
      topWidget: const PocketBudgetBrandHeader(),
      footerWidget: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Chưa có tài khoản?',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pushNamed(AppRoutes.register);
            },
            child: const Text('Đăng ký ngay'),
          ),
        ],
      ),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Chào mừng trở lại', style: AppTextStyles.h1),
            const SizedBox(height: 6),
            Text(
              'Đăng nhập để theo dõi thu chi và ngân sách hằng tháng của bạn.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 24),

            AppTextField(
              label: 'Tên đăng nhập',
              hintText: 'Nhập tên đăng nhập hoặc email',
              controller: _usernameController,
              errorText: _usernameError,
              autofillHints: const [AutofillHints.username],
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => _passwordFocusNode.requestFocus(),
              prefixIcon: const Icon(Icons.account_circle_outlined),
              onChanged: (_) {
                if (_usernameError != null) {
                  setState(() => _usernameError = null);
                }
              },
            ),
            const SizedBox(height: 16),

            AppTextField(
              label: 'Mật khẩu',
              hintText: 'Nhập mật khẩu của bạn',
              controller: _passwordController,
              focusNode: _passwordFocusNode,
              isPassword: true,
              errorText: _passwordError,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _handleLogin(),
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              onChanged: (_) {
                if (_passwordError != null) {
                  setState(() => _passwordError = null);
                }
              },
            ),
            const SizedBox(height: 8),

            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  Navigator.of(context).pushNamed(AppRoutes.forgotPassword);
                },
                child: const Text('Quên mật khẩu?'),
              ),
            ),
            const SizedBox(height: 14),

            AppButton(
              label: 'Đăng nhập',
              isLoading: _isLoading,
              size: AppButtonSize.large,
              icon: Icons.login_rounded,
              onPressed: _handleLogin,
            ),
          ],
        ),
      ),
    );
  }
}
