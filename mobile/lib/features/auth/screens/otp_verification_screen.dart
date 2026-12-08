import 'dart:async';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../core/network/auth_api.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../widgets/auth_ui_components.dart';

enum OtpMode { register, forgotPassword }

class OtpVerificationArgs {
  const OtpVerificationArgs({
    required this.username,
    this.mode = OtpMode.register,
  });

  final String username;
  final OtpMode mode;
}

class OtpVerificationScreen extends StatefulWidget {
  const OtpVerificationScreen({super.key, required this.args});

  final OtpVerificationArgs args;

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  final _httpClient = http.Client();
  late final _authApi = AuthApi(_httpClient);
  static const int _otpLength = 6;

  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _focusNodes;

  int _resendCountdown = 60;
  Timer? _countdownTimer;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(_otpLength, (_) => TextEditingController());
    _focusNodes = List.generate(
      _otpLength,
      (index) => FocusNode(
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.backspace) {
            if (_controllers[index].text.isEmpty && index > 0) {
              _controllers[index - 1].clear();
              _focusNodes[index - 1].requestFocus();
              setState(() {});
              return KeyEventResult.handled;
            }
          }
          return KeyEventResult.ignored;
        },
      ),
    );
    for (final node in _focusNodes) {
      node.addListener(() {
        if (mounted) setState(() {});
      });
    }
    if (widget.args.mode == OtpMode.forgotPassword) _startCountdown();
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    setState(() => _resendCountdown = 60);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendCountdown > 0) {
        setState(() => _resendCountdown--);
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    _httpClient.close();
    super.dispose();
  }

  String get _currentOtp => _controllers.map((c) => c.text).join();

  void _setDigit(int index, String digit) {
    _controllers[index].value = TextEditingValue(
      text: digit,
      selection: TextSelection.collapsed(offset: digit.length),
    );
  }

  void _onDigitChanged(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');

    if (digits.length > 1) {
      final start = digits.length >= _otpLength ? 0 : index;
      var filledLast = start;
      for (int offset = 0;
          offset < digits.length && start + offset < _otpLength;
          offset++) {
        filledLast = start + offset;
        _setDigit(filledLast, digits[offset]);
      }
      if (filledLast < _otpLength - 1) {
        _focusNodes[filledLast + 1].requestFocus();
      } else {
        _focusNodes[filledLast].unfocus();
      }
      setState(() => _errorMessage = null);
      return;
    }

    if (digits.isNotEmpty) {
      if (_controllers[index].text != digits) {
        _setDigit(index, digits);
      }
      if (index < _otpLength - 1) {
        _focusNodes[index + 1].requestFocus();
      } else {
        _focusNodes[index].unfocus();
      }
    }

    setState(() => _errorMessage = null);
  }

  Future<void> _handleVerify() async {
    if (_isLoading) return;
    FocusScope.of(context).unfocus();

    final code = _currentOtp;
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _errorMessage = 'Vui lòng nhập đủ 6 chữ số OTP');
      return;
    }

    if (widget.args.mode == OtpMode.forgotPassword) {
      Navigator.of(context).pushNamed(
        AppRoutes.resetPassword,
        arguments: (username: widget.args.username, resetToken: code),
      );
      return;
    }

    setState(() {
      _errorMessage = null;
      _isLoading = true;
    });

    try {
      final data = await _authApi.post('verify-otp', {
        'identifier': widget.args.username,
        'otp': code,
      });

      if (!mounted) return;
      if (data['verified'] != true) {
        setState(() => _errorMessage = 'Xác thực OTP chưa thành công.');
        return;
      }

      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
    } on AuthApiException catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleResend() async {
    if (_isLoading || _resendCountdown > 0) return;
    setState(() {
      _errorMessage = null;
      _isLoading = true;
    });
    try {
      await _authApi.post('forgot-password', {
        'identifier': widget.args.username,
      });
      if (!mounted) return;
      for (final controller in _controllers) {
        controller.clear();
      }
      _focusNodes.first.requestFocus();
      _startCountdown();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã yêu cầu gửi lại mã khôi phục.')),
      );
    } on AuthApiException catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildOtpCell(int index, double boxWidth) {
    final hasText = _controllers[index].text.isNotEmpty;
    final hasFocus = _focusNodes[index].hasFocus;
    final hasError = _errorMessage != null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      width: boxWidth,
      height: (boxWidth * 1.18).clamp(48.0, 58.0),
      decoration: BoxDecoration(
        color: hasError
            ? AppColors.errorLight.withValues(alpha: 0.45)
            : (hasText ? AppColors.primaryContainer : AppColors.inputFill),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: hasError
              ? AppColors.error
              : (hasFocus
                  ? AppColors.primary
                  : (hasText
                      ? AppColors.primary.withValues(alpha: 0.45)
                      : AppColors.border)),
          width: hasFocus ? 2 : 1.4,
        ),
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: _controllers[index],
        focusNode: _focusNodes[index],
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        autofillHints: index == 0 ? const [AutofillHints.oneTimeCode] : null,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: AppTextStyles.otpDigit,
        decoration: const InputDecoration(
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          contentPadding: EdgeInsets.zero,
          isCollapsed: true,
        ),
        onChanged: (val) => _onDigitChanged(index, val),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isForgot = widget.args.mode == OtpMode.forgotPassword;

    return AuthPageShell(
      appBar: AppBar(
        title: const Text('Xác thực OTP'),
        backgroundColor: Colors.transparent,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AuthStepIndicator(
            currentStep: 2,
            totalSteps: isForgot ? 3 : 2,
            label: 'Xác thực mã OTP',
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
                  Icons.mark_email_read_outlined,
                  color: AppColors.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nhập mã xác thực', style: AppTextStyles.h2),
                    const SizedBox(height: 2),
                    Text(
                      'Mã 6 chữ số đã gửi cho tài khoản:',
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                      widget.args.username,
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
          const SizedBox(height: 26),

          // 3-3 Grouped Responsive OTP Input Boxes (paste-friendly)
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 6.0;
              const groupDividerWidth = 14.0;
              final available = constraints.maxWidth -
                  (gap * (_otpLength - 2)) -
                  groupDividerWidth;
              final boxWidth = (available / _otpLength).clamp(38.0, 48.0);

              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (int i = 0; i < 3; i++) ...[
                    _buildOtpCell(i, boxWidth),
                    if (i < 2) const SizedBox(width: gap),
                  ],
                  SizedBox(
                    width: groupDividerWidth,
                    child: Center(
                      child: Container(
                        width: 6,
                        height: 2,
                        decoration: BoxDecoration(
                          color: AppColors.textTertiary,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                  for (int i = 3; i < _otpLength; i++) ...[
                    _buildOtpCell(i, boxWidth),
                    if (i < _otpLength - 1) const SizedBox(width: gap),
                  ],
                ],
              );
            },
          ),

          if (_errorMessage != null) ...[
            const SizedBox(height: 14),
            AppErrorBanner(message: _errorMessage!),
          ],

          const SizedBox(height: 22),

          if (isForgot) ...[
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _resendCountdown > 0
                      ? 'Gửi lại mã sau (${_resendCountdown}s)'
                      : 'Chưa nhận được mã?',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (_resendCountdown == 0)
                  TextButton(
                    onPressed: _handleResend,
                    child: const Text('Gửi lại ngay'),
                  ),
              ],
            ),
            const SizedBox(height: 16),
          ],

          AppButton(
            label: isForgot ? 'Tiếp tục' : 'Xác thực OTP',
            isLoading: _isLoading,
            size: AppButtonSize.large,
            icon: Icons.verified_user_outlined,
            onPressed: _handleVerify,
          ),
        ],
      ),
    );
  }
}
