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
  late int _selectedAvatarIndex;
  late String _selectedCurrency;
  late String _selectedTimezone;

  String? _fullNameError;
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
                style: AppTextStyles.h2,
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
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => Navigator.of(ctx).pop(index),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 66,
                            height: 66,
                            decoration: BoxDecoration(
                              color: preset.backgroundColor,
                              borderRadius: BorderRadius.circular(22),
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
                                            .withValues(alpha: 0.18),
                                        blurRadius: 12,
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
                          if (selected)
                            Positioned(
                              right: -4,
                              top: -4,
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.surface,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  color: AppColors.textOnPrimary,
                                  size: 13,
                                ),
                              ),
                            ),
                        ],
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

  Future<void> _pickCurrencySheet() async {
    final items = _currencyItems;
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (ctx) {
        var query = '';
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final normalized = query.trim().toLowerCase();
            final filtered = normalized.isEmpty
                ? items
                : items.where((c) {
                    return c.code.toLowerCase().contains(normalized) ||
                        c.name.toLowerCase().contains(normalized) ||
                        c.symbol.toLowerCase().contains(normalized);
                  }).toList();

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                20 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Chọn đơn vị tiền tệ',
                      style: AppTextStyles.h2,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Áp dụng định dạng số tiền trên toàn bộ ví và báo cáo',
                      style: AppTextStyles.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      onChanged: (value) => setSheetState(() => query = value),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Tìm theo mã (USD, VND) hoặc tên...',
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        suffixIcon: query.isNotEmpty
                            ? IconButton(
                                tooltip: 'Xóa tìm kiếm',
                                onPressed: () =>
                                    setSheetState(() => query = ''),
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: AppColors.textSecondary,
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Flexible(
                      child: filtered.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 28),
                              child: Text(
                                'Không tìm thấy đơn vị tiền tệ phù hợp',
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (ctx, index) {
                                final c = filtered[index];
                                final selected = c.code == _selectedCurrency;
                                final sample = _session.formatMoney(
                                  1250000,
                                  currencyCode: c.code,
                                );
                                return Material(
                                  color: selected
                                      ? AppColors.primaryContainer
                                      : AppColors.inputFill,
                                  borderRadius: BorderRadius.circular(14),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => Navigator.of(ctx).pop(c.code),
                                    child: Container(
                                      constraints:
                                          const BoxConstraints(minHeight: 62),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: selected
                                              ? AppColors.primary
                                              : AppColors.border,
                                          width: selected ? 1.5 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 42,
                                            height: 42,
                                            decoration: BoxDecoration(
                                              color: selected
                                                  ? AppColors.primary
                                                  : AppColors.surface,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: selected
                                                  ? null
                                                  : Border.all(
                                                      color: AppColors.border,
                                                    ),
                                            ),
                                            alignment: Alignment.center,
                                            child: Text(
                                              c.symbol,
                                              style: AppTextStyles.titleLarge
                                                  .copyWith(
                                                color: selected
                                                    ? AppColors.textOnPrimary
                                                    : AppColors.primary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  c.code,
                                                  style: AppTextStyles
                                                      .titleMedium
                                                      .copyWith(
                                                    color: AppColors.textPrimary,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  c.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style:
                                                      AppTextStyles.bodySmall,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                sample,
                                                style: AppTextStyles.bodySmall
                                                    .copyWith(
                                                  color: AppColors.textPrimary,
                                                  fontWeight: FontWeight.w600,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (selected) ...[
                                            const SizedBox(width: 10),
                                            const Icon(
                                              Icons.check_circle_rounded,
                                              color: AppColors.primary,
                                              size: 20,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (picked != null && mounted) {
      setState(() => _selectedCurrency = picked);
    }
  }

  Future<void> _pickTimezoneSheet() async {
    final items = _timezoneItems;
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (ctx) {
        var query = '';
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final normalized = query.trim().toLowerCase();
            final filtered = normalized.isEmpty
                ? items
                : items.where((tz) {
                    return tz.id.toLowerCase().contains(normalized) ||
                        tz.displayRegion.toLowerCase().contains(normalized) ||
                        tz.label.toLowerCase().contains(normalized) ||
                        tz.utcOffset.toLowerCase().contains(normalized);
                  }).toList();

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                20 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Chọn múi giờ hiển thị',
                      style: AppTextStyles.h2,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Đồng bộ ngày giao dịch và thống kê theo khu vực của bạn',
                      style: AppTextStyles.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      onChanged: (value) => setSheetState(() => query = value),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Tìm theo thành phố, múi giờ (UTC+7, Tokyo)...',
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        suffixIcon: query.isNotEmpty
                            ? IconButton(
                                tooltip: 'Xóa tìm kiếm',
                                onPressed: () =>
                                    setSheetState(() => query = ''),
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: AppColors.textSecondary,
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Flexible(
                      child: filtered.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 28),
                              child: Text(
                                'Không tìm thấy múi giờ phù hợp',
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (ctx, index) {
                                final tz = filtered[index];
                                final selected = tz.id == _selectedTimezone;
                                final currentTime = tz.formattedCurrentTime();
                                return Material(
                                  color: selected
                                      ? AppColors.primaryContainer
                                      : AppColors.inputFill,
                                  borderRadius: BorderRadius.circular(14),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => Navigator.of(ctx).pop(tz.id),
                                    child: Container(
                                      constraints:
                                          const BoxConstraints(minHeight: 64),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: selected
                                              ? AppColors.primary
                                              : AppColors.border,
                                          width: selected ? 1.5 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              color: selected
                                                  ? AppColors.primary
                                                  : AppColors.surface,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: selected
                                                  ? null
                                                  : Border.all(
                                                      color: AppColors.border,
                                                    ),
                                            ),
                                            child: Icon(
                                              Icons.schedule_rounded,
                                              size: 20,
                                              color: selected
                                                  ? AppColors.textOnPrimary
                                                  : AppColors.secondary,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  tz.displayRegion,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: AppTextStyles
                                                      .titleMedium
                                                      .copyWith(
                                                    color: AppColors.textPrimary,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  tz.id,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style:
                                                      AppTextStyles.bodySmall,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                currentTime,
                                                style: AppTextStyles.titleMedium
                                                    .copyWith(
                                                  color: AppColors.textPrimary,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                              Text(
                                                tz.utcOffset,
                                                style: AppTextStyles.caption
                                                    .copyWith(
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (selected) ...[
                                            const SizedBox(width: 10),
                                            const Icon(
                                              Icons.check_circle_rounded,
                                              color: AppColors.primary,
                                              size: 20,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (picked != null && mounted) {
      setState(() => _selectedTimezone = picked);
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
        // Fallback nếu backend hiện tại chưa hỗ trợ field fullName trong PATCH /api/v1/me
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

    setState(() => _isSavingSettings = true);

    final token = _session.accessToken;
    if (token != null && token.isNotEmpty) {
      try {
        // FR-26: PATCH /api/v1/me with currency & timezone
        final updated = await _authApi.updateWalletSettings(
          token,
          currency: _selectedCurrency,
          timezone: _selectedTimezone,
        );
        if (!mounted) return;
        _session.updateFromProfileJson(updated);
        _showSnack('Đã lưu thiết lập tiền tệ và múi giờ!', isSuccess: true);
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
    );
    setState(() => _isSavingSettings = false);
    _showSnack('Đã lưu thiết lập tiền tệ và múi giờ!', isSuccess: true);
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
          scrolledUnderElevation: 0.5,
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
    final currencyOption = SessionManager.currencyOptionFor(_selectedCurrency);
    final tzOption = SessionManager.timezoneOptionFor(_selectedTimezone);
    final previewAmount = _session.formatMoney(
      1250000,
      currencyCode: _selectedCurrency,
    );
    final previewIncome = _session.formatMoney(
      5000000,
      currencyCode: _selectedCurrency,
    );
    final previewExpense = _session.formatMoney(
      150000,
      currencyCode: _selectedCurrency,
    );
    final isDefaultWallet = _selectedCurrency == SessionManager.defaultCurrency &&
        _selectedTimezone == SessionManager.defaultTimezone;
    final hasWalletChanges = _selectedCurrency != _session.currency ||
        _selectedTimezone != _session.timezone;
    final displayName = _fullNameController.text.trim().isEmpty
        ? _session.fullName
        : _fullNameController.text.trim();

    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: isWide ? 32 : 16,
          vertical: 18,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Hero Profile Banner
              Container(
                padding: EdgeInsets.all(isWide ? 24 : 20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.heroStart, AppColors.heroEnd],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.heroStart.withValues(alpha: 0.2),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: _pickAvatarPreset,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 76,
                                height: 76,
                                decoration: BoxDecoration(
                                  color: preset.backgroundColor,
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.35),
                                    width: 2,
                                  ),
                                ),
                                child: Center(
                                  child: preset.icon != null
                                      ? Icon(
                                          preset.icon,
                                          color: preset.foregroundColor,
                                          size: 34,
                                        )
                                      : Text(
                                          _initialsFrom(
                                            _fullNameController.text,
                                          ),
                                          style: TextStyle(
                                            color: preset.foregroundColor,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 28,
                                          ),
                                        ),
                                ),
                              ),
                              Positioned(
                                right: -4,
                                bottom: -4,
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: AppColors.secondary,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.heroStart,
                                      width: 2.2,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.edit_rounded,
                                    color: Colors.white,
                                    size: 14,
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
                                displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.h2.copyWith(
                                  color: AppColors.textOnPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '@${_session.identifier}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: Colors.white.withValues(alpha: 0.8),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _session.isAuthenticated
                                          ? Icons.cloud_done_outlined
                                          : Icons.laptop_mac_rounded,
                                      size: 14,
                                      color: _session.isAuthenticated
                                          ? const Color(0xFF6EE7B7)
                                          : const Color(0xFFBAE6FD),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        _session.isAuthenticated
                                            ? 'Đã đồng bộ máy chủ'
                                            : 'Chế độ Demo cục bộ',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.caption.copyWith(
                                          color: AppColors.textOnPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Material(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _pickAvatarPreset,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.palette_outlined,
                                color: AppColors.textOnPrimary,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Đổi biểu tượng Avatar',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.titleMedium.copyWith(
                                    color: AppColors.textOnPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // Section 1: Thông tin cá nhân (FR-05)
              _buildSectionLabel(
                title: 'Thông tin cá nhân',
                subtitle: 'Cập nhật họ tên và xem định danh tài khoản',
              ),
              const SizedBox(height: 10),
              _buildSurfaceCard(
                isWide: isWide,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                      label: 'Họ và tên',
                      hintText: 'Nhập họ và tên của bạn',
                      isRequired: true,
                      controller: _fullNameController,
                      errorText: _fullNameError,
                      autofillHints: const [AutofillHints.name],
                      textInputAction: TextInputAction.done,
                      prefixIcon: const Icon(Icons.badge_outlined),
                      onChanged: (_) {
                        setState(() {
                          if (_fullNameError != null) _fullNameError = null;
                        });
                      },
                    ),
                    const SizedBox(height: 14),

                    AppTextField(
                      label: 'Tên đăng nhập',
                      controller: _identifierController,
                      enabled: false,
                      readOnly: true,
                      helperText: 'Định danh tài khoản không thể thay đổi',
                      prefixIcon: const Icon(Icons.account_circle_outlined),
                    ),
                    if (_session.email != null &&
                        _session.email!.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      AppTextField(
                        label: 'Email',
                        controller: _emailController,
                        enabled: false,
                        readOnly: true,
                        prefixIcon: const Icon(Icons.email_outlined),
                      ),
                    ],
                    const SizedBox(height: 20),

                    AppButton(
                      label: 'Lưu thông tin',
                      icon: Icons.save_outlined,
                      isLoading: _isSavingProfile,
                      onPressed: _handleSaveProfile,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // Section 2: Thiết lập tiền tệ & múi giờ (FR-26)
              _buildSectionLabel(
                title: 'Thiết lập tiền tệ & múi giờ',
                subtitle: 'Áp dụng nhất quán trên Dashboard và báo cáo',
                badgeText: hasWalletChanges ? 'Chưa lưu' : null,
              ),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.textPrimary.withValues(alpha: 0.03),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Currency Settings Row
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: const Key('currency_setting_row'),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(20),
                        ),
                        onTap: _pickCurrencySheet,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 68),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryContainer,
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  currencyOption.symbol,
                                  style: AppTextStyles.titleLarge.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Đơn vị tiền tệ',
                                      style: AppTextStyles.titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      currencyOption.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceVariant,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  currencyOption.code,
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Divider(),

                    // Timezone Settings Row
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: const Key('timezone_setting_row'),
                        onTap: _pickTimezoneSheet,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 68),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AppColors.secondaryContainer,
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: const Icon(
                                  Icons.public_rounded,
                                  color: AppColors.secondary,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Múi giờ hiển thị',
                                      style: AppTextStyles.titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${tzOption.displayRegion} • ${tzOption.id}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceVariant,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  tzOption.utcOffset,
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Divider(),

                    // Live Wallet & Clock Preview Card
                    Padding(
                      padding: EdgeInsets.all(isWide ? 20 : 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.inputFill,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Xem trước trên PocketBudget',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.caption.copyWith(
                                          color: AppColors.textSecondary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.surface,
                                        borderRadius: BorderRadius.circular(8),
                                        border:
                                            Border.all(color: AppColors.border),
                                      ),
                                      child: Text(
                                        '${tzOption.formattedCurrentTime()} • ${tzOption.utcOffset}',
                                        style: AppTextStyles.caption.copyWith(
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  previewAmount,
                                  style: AppTextStyles.amountLarge.copyWith(
                                    fontSize: 22,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.incomeLight,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.arrow_downward_rounded,
                                            size: 14,
                                            color: AppColors.income,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '+$previewIncome',
                                            style:
                                                AppTextStyles.caption.copyWith(
                                              color: AppColors.income,
                                              fontWeight: FontWeight.w700,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.expenseLight,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.arrow_upward_rounded,
                                            size: 14,
                                            color: AppColors.expense,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '-$previewExpense',
                                            style:
                                                AppTextStyles.caption.copyWith(
                                              color: AppColors.expense,
                                              fontWeight: FontWeight.w700,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (!isDefaultWallet) ...[
                            const SizedBox(height: 8),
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
                                icon: const Icon(
                                  Icons.restart_alt_rounded,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Khôi phục mặc định (VND / UTC+7)',
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          AppButton(
                            label: hasWalletChanges
                                ? 'Lưu thiết lập'
                                : 'Đã lưu thiết lập',
                            icon: Icons.check_circle_outline_rounded,
                            isLoading: _isSavingSettings,
                            isDisabled: !hasWalletChanges,
                            onPressed: _handleSaveWalletSettings,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // Section 3: Bảo mật & Tài khoản (FR-05, FR-03)
              _buildSectionLabel(
                title: 'Bảo mật & Tài khoản',
                subtitle: 'Quản lý mật khẩu và phiên đăng nhập',
              ),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.textPrimary.withValues(alpha: 0.03),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(20),
                        ),
                        onTap: () {
                          Navigator.of(context)
                              .pushNamed(AppRoutes.changePassword);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 16,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryContainer,
                                  borderRadius: BorderRadius.circular(13),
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
                    const Divider(),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: OutlinedButton.icon(
                        onPressed: _isLoggingOut ? null : _handleLogout,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          backgroundColor:
                              AppColors.errorLight.withValues(alpha: 0.45),
                          side: const BorderSide(color: AppColors.dangerBorder),
                          minimumSize: const Size(double.infinity, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: _isLoggingOut
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.error,
                                ),
                              )
                            : const Icon(Icons.logout_rounded, size: 19),
                        label: const Text('Đăng xuất'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSurfaceCard({required bool isWide, required Widget child}) {
    return Container(
      padding: EdgeInsets.all(isWide ? 24 : 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.03),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildSectionLabel({
    required String title,
    required String subtitle,
    String? badgeText,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
          if (badgeText != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.warningLight,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                badgeText,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.warning,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
