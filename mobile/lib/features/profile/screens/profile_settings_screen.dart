import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../core/network/auth_api.dart';
import '../../../core/network/session_manager.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../shared/widgets/widgets.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({super.key});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  final _httpClient = http.Client();
  late final _authApi = AuthApi(_httpClient);
  final _session = SessionManager.instance;

  late final TextEditingController _fullNameController;
  late final TextEditingController _identifierController;
  late final TextEditingController _emailController;
  late final TextEditingController _openingBalanceController;
  late int _selectedAvatarIndex;
  late String _selectedCurrency;
  late String _selectedTimezone;

  String? _fullNameError;
  String? _openingBalanceError;
  bool _openingBalanceTouched = false;
  bool _isInitialLoading = false;
  String? _initialLoadError;
  bool _isSavingProfile = false;
  bool _isSavingSettings = false;
  bool _isLoggingOut = false;

  @override
  void initState() {
    super.initState();
    _fullNameController = TextEditingController(text: _session.fullName);
    _identifierController = TextEditingController(text: _session.identifier);
    _emailController = TextEditingController(text: _session.email ?? '');
    _openingBalanceController = TextEditingController(
      text: _session.openingBalance.toStringAsFixed(2),
    );
    _selectedAvatarIndex = _session.avatarIndex;
    _selectedCurrency = _session.currency;
    _selectedTimezone = _session.timezone;

    if (_session.isAuthenticated) {
      _loadProfileFromServer();
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _identifierController.dispose();
    _emailController.dispose();
    _openingBalanceController.dispose();
    _httpClient.close();
    super.dispose();
  }

  Future<void> _loadProfileFromServer() async {
    final token = _session.accessToken;
    if (token == null || token.isEmpty) return;

    setState(() {
      _isInitialLoading = true;
      _initialLoadError = null;
    });

    try {
      final profile = await _authApi.getProfile(token);
      if (!mounted) return;
      _session.updateFromProfileJson(profile);
      setState(() {
        _fullNameController.text = _session.fullName;
        _identifierController.text = _session.identifier;
        _emailController.text = _session.email ?? '';
        _selectedAvatarIndex = _session.avatarIndex;
        _selectedCurrency = _session.currency;
        _selectedTimezone = _session.timezone;
        _openingBalanceController.text =
            _session.openingBalance.toStringAsFixed(2);
        _openingBalanceTouched = false;
        _isInitialLoading = false;
      });
    } on AuthApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isInitialLoading = false;
        _initialLoadError = error.message;
      });
    }
  }

  Future<void> _pickAvatarPreset() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 480),
      builder: (ctx) {
        final initials = _initialsFrom(_fullNameController.text);
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Chọn ảnh đại diện',
                style: AppTextStyles.h3,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Chọn phong cách hiển thị trên hồ sơ và thanh điều hướng',
                style: AppTextStyles.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                alignment: WrapAlignment.center,
                children: List.generate(
                  SessionManager.avatarPresets.length,
                  (index) {
                    final preset = SessionManager.avatarPresets[index];
                    final selected = index == _selectedAvatarIndex;
                    return InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => Navigator.of(ctx).pop(index),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: preset.backgroundColor,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: selected
                                ? AppColors.primary
                                : AppColors.border,
                            width: selected ? 2.5 : 1,
                          ),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: AppColors.primary
                                        .withValues(alpha: 0.16),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        child: Center(
                          child: preset.icon != null
                              ? Icon(
                                  preset.icon,
                                  color: preset.foregroundColor,
                                  size: 28,
                                )
                              : Text(
                                  initials,
                                  style: TextStyle(
                                    color: preset.foregroundColor,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 22,
                                  ),
                                ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    if (picked != null && mounted) {
      setState(() => _selectedAvatarIndex = picked);
    }
  }

  String _initialsFrom(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return _session.initials;
    final parts = trimmed.split(RegExp(r'\s+'));
    return parts.last[0].toUpperCase();
  }

  Future<void> _handleSaveProfile() async {
    if (_isSavingProfile) return;
    FocusScope.of(context).unfocus();

    final fullName = _fullNameController.text.trim();
    setState(() {
      if (fullName.isEmpty) {
        _fullNameError = 'Vui lòng nhập họ và tên';
      } else if (fullName.length > 100) {
        _fullNameError = 'Họ và tên tối đa 100 ký tự';
      } else {
        _fullNameError = null;
      }
    });
    if (_fullNameError != null) return;

    setState(() => _isSavingProfile = true);

    final token = _session.accessToken;
    if (token != null && token.isNotEmpty) {
      try {
        // FR-05 API contract per docs/api-spec.md: PATCH /api/v1/me
        final updated = await _authApi.updateProfile(
          token,
          fullName: fullName,
          avatarIndex: _selectedAvatarIndex,
        );
        if (!mounted) return;
        _session.updateFromProfileJson(updated);
        _session.updateLocalProfile(
          fullName: fullName,
          avatarIndex: _selectedAvatarIndex,
        );
        _showSnack('Cập nhật thông tin cá nhân thành công!', isSuccess: true);
      } on AuthApiException catch (error) {
        if (!mounted) return;
        // Fallback nếu backend hiện tại (Sprint 2) chưa hỗ trợ field fullName trong PATCH /api/v1/me
        if (error.statusCode == 422 &&
            error.message.contains('thiết lập ví')) {
          _session.updateLocalProfile(
            fullName: fullName,
            avatarIndex: _selectedAvatarIndex,
          );
          _showSnack(
            'Đã cập nhật trên thiết bị (API hồ sơ backend đang chờ bổ sung).',
          );
        } else {
          _showSnack(error.message);
        }
      } finally {
        if (mounted) setState(() => _isSavingProfile = false);
      }
      return;
    }

    // Demo mode (không có JWT token)
    await Future.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    _session.updateLocalProfile(
      fullName: fullName,
      avatarIndex: _selectedAvatarIndex,
    );
    setState(() => _isSavingProfile = false);
    _showSnack('Cập nhật thông tin cá nhân thành công!', isSuccess: true);
  }

  Future<void> _handleSaveWalletSettings() async {
    if (_isSavingSettings) return;
    FocusScope.of(context).unfocus();

    final amountText = _openingBalanceController.text.trim();
    final normalizedAmount = amountText.replaceAll(',', '.');
    final openingBalance = amountText.isEmpty && !_openingBalanceTouched
        ? _session.openingBalance
        : double.tryParse(normalizedAmount);
    final hasValidFormat =
        RegExp(r'^\d+(?:[.,]\d{1,2})?$').hasMatch(amountText);
    const maxOpeningBalance = 9999999999999.99;

    setState(() {
      if (amountText.isEmpty) {
        _openingBalanceError = _openingBalanceTouched
            ? 'Vui lòng nhập số dư đầu kỳ'
            : null;
      } else if (!hasValidFormat || openingBalance == null) {
        _openingBalanceError = 'Nhập số tiền hợp lệ, tối đa 2 chữ số thập phân';
      } else if (openingBalance > maxOpeningBalance) {
        _openingBalanceError = 'Số tiền vượt quá giới hạn cho phép';
      } else {
        _openingBalanceError = null;
      }
    });
    if (_openingBalanceError != null || openingBalance == null) return;

    final balanceChanged = openingBalance.toStringAsFixed(2) !=
        _session.openingBalance.toStringAsFixed(2);
    if (balanceChanged) {
      final confirmed = await AppDialog.showConfirm(
        context,
        title: 'Cập nhật số dư đầu kỳ?',
        message:
            'Thay đổi số dư đầu kỳ sẽ làm thay đổi số dư hiện tại được tính và các báo cáo. Bạn có muốn tiếp tục không?',
        confirmText: 'Tiếp tục',
        cancelText: 'Hủy',
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _isSavingSettings = true);

    final token = _session.accessToken;
    if (token != null && token.isNotEmpty) {
      try {
        // FR-26/FR-27: PATCH /api/v1/me with wallet settings.
        final updated = await _authApi.updateWalletSettings(
          token,
          currency: _selectedCurrency,
          timezone: _selectedTimezone,
          openingBalance: openingBalance,
        );
        if (!mounted) return;
        _session.updateFromProfileJson(updated);
        _openingBalanceController.text =
            _session.openingBalance.toStringAsFixed(2);
        _openingBalanceTouched = false;
        _showSnack('Đã lưu thiết lập ví!', isSuccess: true);
      } on AuthApiException catch (error) {
        if (!mounted) return;
        _showSnack(error.message);
      } finally {
        if (mounted) setState(() => _isSavingSettings = false);
      }
      return;
    }

    // Demo mode
    await Future.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    _session.updateLocalWalletSettings(
      currency: _selectedCurrency,
      timezone: _selectedTimezone,
      openingBalance: openingBalance,
    );
    _openingBalanceController.text =
        _session.openingBalance.toStringAsFixed(2);
    _openingBalanceTouched = false;
    setState(() => _isSavingSettings = false);
    _showSnack('Đã lưu thiết lập ví!', isSuccess: true);
  }

  Future<void> _handleLogout() async {
    if (_isLoggingOut) return;

    final confirmed = await AppDialog.showConfirm(
      context,
      title: 'Đăng xuất',
      message: 'Bạn có chắc chắn muốn đăng xuất khỏi tài khoản hiện tại?',
      confirmText: 'Đăng xuất',
      cancelText: 'Ở lại',
      isDestructive: true,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isLoggingOut = true);

    final accessToken = _session.accessToken;
    final refreshToken = _session.refreshToken;
    if (accessToken != null &&
        accessToken.isNotEmpty &&
        refreshToken != null &&
        refreshToken.isNotEmpty) {
      try {
        await _authApi.logout(accessToken, refreshToken);
      } on AuthApiException {
        // Vẫn xóa phiên cục bộ nếu token đã hết hạn hoặc mất kết nối
      }
    }

    if (!mounted) return;
    _session.clear();
    setState(() => _isLoggingOut = false);
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      (route) => false,
    );
  }

  void _showSnack(String message, {bool isSuccess = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isSuccess ? AppColors.success : null,
        content: Text(message),
      ),
    );
  }

  List<CurrencyOption> get _currencyItems {
    final exists = SessionManager.supportedCurrencies
        .any((c) => c.code == _selectedCurrency);
    if (exists) return SessionManager.supportedCurrencies;
    return [
      ...SessionManager.supportedCurrencies,
      SessionManager.currencyOptionFor(_selectedCurrency),
    ];
  }

  List<TimezoneOption> get _timezoneItems {
    final exists = SessionManager.supportedTimezones
        .any((t) => t.id == _selectedTimezone);
    if (exists) return SessionManager.supportedTimezones;
    return [
      ...SessionManager.supportedTimezones,
      TimezoneOption(id: _selectedTimezone, label: _selectedTimezone),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isWide = width >= 600;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Hồ sơ & Thiết lập'),
          centerTitle: true,
          elevation: 0,
          scrolledUnderElevation: 1,
        ),
        body: SafeArea(
          child: _buildBody(isWide),
        ),
      ),
    );
  }

  Widget _buildBody(bool isWide) {
    if (_isInitialLoading) {
      return const AppLoadingIndicator(
        message: 'Đang tải thông tin tài khoản...',
      );
    }

    if (_initialLoadError != null) {
      return AppErrorView(
        title: 'Không thể tải hồ sơ',
        message: _initialLoadError!,
        retryText: 'Thử lại',
        onRetry: _loadProfileFromServer,
      );
    }

    final preset = SessionManager.avatarPresets[
        _selectedAvatarIndex.clamp(0, SessionManager.avatarPresets.length - 1)];
    final previewAmount = _session.formatMoney(
      1250000,
      currencyCode: _selectedCurrency,
    );
    final isDefaultWallet = _selectedCurrency == SessionManager.defaultCurrency &&
        _selectedTimezone == SessionManager.defaultTimezone;

    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: isWide ? 32 : 16,
          vertical: 20,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_session.isAuthenticated) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.infoLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.info.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        color: AppColors.info,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Chế độ Demo: Thay đổi được lưu tạm trong phiên hiện tại. Đăng nhập để đồng bộ máy chủ.',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textPrimary,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Card 1: Thông tin cá nhân (FR-05)
              _buildCard(
                isWide: isWide,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSectionHeader(
                      icon: Icons.person_outline_rounded,
                      title: 'Thông tin cá nhân',
                      subtitle: 'Cập nhật họ tên và ảnh đại diện của bạn',
                    ),
                    const SizedBox(height: 20),

                    // Avatar & Account Summary
                    Row(
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(22),
                          onTap: _pickAvatarPreset,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  color: preset.backgroundColor,
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color: preset.foregroundColor
                                        .withValues(alpha: 0.2),
                                    width: 1.5,
                                  ),
                                ),
                                child: Center(
                                  child: preset.icon != null
                                      ? Icon(
                                          preset.icon,
                                          color: preset.foregroundColor,
                                          size: 32,
                                        )
                                      : Text(
                                          _initialsFrom(
                                            _fullNameController.text,
                                          ),
                                          style: TextStyle(
                                            color: preset.foregroundColor,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 26,
                                          ),
                                        ),
                                ),
                              ),
                              Positioned(
                                right: -4,
                                bottom: -4,
                                child: Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.surface,
                                      width: 2,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.edit_rounded,
                                    color: Colors.white,
                                    size: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _fullNameController.text.trim().isEmpty
                                    ? _session.fullName
                                    : _fullNameController.text.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.titleLarge,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '@${_session.identifier}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: _pickAvatarPreset,
                                child: Text(
                                  'Đổi biểu tượng Avatar',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    AppTextField(
                      label: 'Họ và tên',
                      hintText: 'Nhập họ và tên của bạn',
                      isRequired: true,
                      controller: _fullNameController,
                      errorText: _fullNameError,
                      textInputAction: TextInputAction.done,
                      prefixIcon: const Icon(
                        Icons.badge_outlined,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                      onChanged: (_) {
                        setState(() {
                          if (_fullNameError != null) _fullNameError = null;
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    AppTextField(
                      label: 'Tên đăng nhập',
                      controller: _identifierController,
                      enabled: false,
                      readOnly: true,
                      helperText: 'Định danh tài khoản không thể thay đổi',
                      prefixIcon: const Icon(
                        Icons.account_circle_outlined,
                        color: AppColors.disabledText,
                        size: 20,
                      ),
                    ),
                    if (_session.email != null &&
                        _session.email!.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      AppTextField(
                        label: 'Email',
                        controller: _emailController,
                        enabled: false,
                        readOnly: true,
                        prefixIcon: const Icon(
                          Icons.email_outlined,
                          color: AppColors.disabledText,
                          size: 20,
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),

                    AppButton(
                      label: 'Lưu thông tin',
                      icon: Icons.save_outlined,
                      isLoading: _isSavingProfile,
                      onPressed: _handleSaveProfile,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Card 2: Thiết lập ví (FR-26, FR-27)
              _buildCard(
                isWide: isWide,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSectionHeader(
                      icon: Icons.public_rounded,
                      title: 'Thiết lập ví',
                      subtitle:
                          'Tiền tệ, múi giờ và số dư đầu kỳ cho Dashboard và báo cáo',
                    ),
                    const SizedBox(height: 20),

                    Text(
                      'Đơn vị tiền tệ mặc định',
                      style: AppTextStyles.label.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedCurrency,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(
                          Icons.payments_outlined,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                      ),
                      items: _currencyItems
                          .map(
                            (currency) => DropdownMenuItem<String>(
                              value: currency.code,
                              child: Text(
                                currency.displayLabel,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _selectedCurrency = value);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.visibility_outlined,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Xem trước hiển thị: $previewAmount',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    Text(
                      'Số dư đầu kỳ',
                      style: AppTextStyles.label.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      key: const ValueKey('openingBalanceField'),
                      controller: _openingBalanceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(
                          Icons.account_balance_wallet_outlined,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        suffixText: _selectedCurrency,
                        helperText: 'Tối đa 2 chữ số thập phân',
                        errorText: _openingBalanceError,
                      ),
                      onChanged: (_) {
                        setState(() {
                          _openingBalanceTouched = true;
                          _openingBalanceError = null;
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    Builder(
                      builder: (context) {
                        final entered = double.tryParse(
                          _openingBalanceController.text
                              .trim()
                              .replaceAll(',', '.'),
                        );
                        return Text(
                          entered == null
                              ? 'Số dư hiện tại và báo cáo sẽ được tính từ số tiền này.'
                              : 'Hiển thị: ${_session.formatMoney(entered, currencyCode: _selectedCurrency)}',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 18),

                    Text(
                      'Múi giờ hiển thị',
                      style: AppTextStyles.label.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedTimezone,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(
                          Icons.schedule_rounded,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                      ),
                      items: _timezoneItems
                          .map(
                            (tz) => DropdownMenuItem<String>(
                              value: tz.id,
                              child: Text(
                                tz.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _selectedTimezone = value);
                        }
                      },
                    ),

                    if (!isDefaultWallet) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _selectedCurrency =
                                  SessionManager.defaultCurrency;
                              _selectedTimezone =
                                  SessionManager.defaultTimezone;
                            });
                          },
                          icon: const Icon(Icons.restart_alt_rounded, size: 18),
                          label: const Text('Khôi phục mặc định (VND / UTC+7)'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),

                    AppButton(
                      label: 'Lưu thiết lập',
                      icon: Icons.check_circle_outline_rounded,
                      isLoading: _isSavingSettings,
                      onPressed: _handleSaveWalletSettings,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Card 3: Bảo mật & Phiên đăng nhập (FR-05, FR-03)
              _buildCard(
                isWide: isWide,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSectionHeader(
                      icon: Icons.security_rounded,
                      title: 'Bảo mật & Tài khoản',
                      subtitle: 'Quản lý mật khẩu và phiên đăng nhập',
                    ),
                    const SizedBox(height: 16),

                    Material(
                      color: AppColors.surfaceVariant.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          Navigator.of(context)
                              .pushNamed(AppRoutes.changePassword);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.lock_outline_rounded,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Đổi mật khẩu',
                                      style: AppTextStyles.titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Xác nhận mật khẩu cũ và cập nhật mật khẩu mới',
                                      style: AppTextStyles.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    AppButton(
                      label: 'Đăng xuất',
                      variant: AppButtonVariant.outlined,
                      icon: Icons.logout_rounded,
                      isLoading: _isLoggingOut,
                      onPressed: _handleLogout,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard({required bool isWide, required Widget child}) {
    return Container(
      padding: EdgeInsets.all(isWide ? 24 : 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextStyles.h3),
              const SizedBox(height: 2),
              Text(subtitle, style: AppTextStyles.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
