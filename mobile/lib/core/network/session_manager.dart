import 'package:material_ui/material_ui.dart';

class CurrencyOption {
  const CurrencyOption({
    required this.code,
    required this.name,
    required this.symbol,
    required this.decimals,
    required this.symbolOnRight,
    required this.thousandsSeparator,
    required this.decimalSeparator,
  });

  final String code;
  final String name;
  final String symbol;
  final int decimals;
  final bool symbolOnRight;
  final String thousandsSeparator;
  final String decimalSeparator;

  String get displayLabel => '$code — $name';
}

class TimezoneOption {
  const TimezoneOption({
    required this.id,
    required this.label,
    this.region = '',
    this.utcOffset = 'UTC',
    this.offsetMinutes = 0,
  });

  final String id;
  final String label;
  final String region;
  final String utcOffset;
  final int offsetMinutes;

  String get displayRegion => region.isNotEmpty ? region : id;

  String formattedCurrentTime([DateTime? nowUtc]) {
    final target = (nowUtc ?? DateTime.now().toUtc())
        .add(Duration(minutes: offsetMinutes));
    final hour = target.hour.toString().padLeft(2, '0');
    final minute = target.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

class AvatarPreset {
  const AvatarPreset({
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
  });

  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;
}

class SessionManager extends ChangeNotifier {
  SessionManager._();

  static final SessionManager instance = SessionManager._();

  static const String defaultCurrency = 'VND';
  static const String defaultTimezone = 'Asia/Saigon';

  static const List<CurrencyOption> supportedCurrencies = [
    CurrencyOption(
      code: 'VND',
      name: 'Việt Nam Đồng',
      symbol: 'đ',
      decimals: 0,
      symbolOnRight: true,
      thousandsSeparator: '.',
      decimalSeparator: ',',
    ),
    CurrencyOption(
      code: 'USD',
      name: 'Đô la Mỹ',
      symbol: '\$',
      decimals: 2,
      symbolOnRight: false,
      thousandsSeparator: ',',
      decimalSeparator: '.',
    ),
    CurrencyOption(
      code: 'EUR',
      name: 'Euro',
      symbol: '€',
      decimals: 2,
      symbolOnRight: false,
      thousandsSeparator: '.',
      decimalSeparator: ',',
    ),
    CurrencyOption(
      code: 'JPY',
      name: 'Yên Nhật',
      symbol: '¥',
      decimals: 0,
      symbolOnRight: false,
      thousandsSeparator: ',',
      decimalSeparator: '.',
    ),
    CurrencyOption(
      code: 'GBP',
      name: 'Bảng Anh',
      symbol: '£',
      decimals: 2,
      symbolOnRight: false,
      thousandsSeparator: ',',
      decimalSeparator: '.',
    ),
    CurrencyOption(
      code: 'SGD',
      name: 'Đô la Singapore',
      symbol: 'S\$',
      decimals: 2,
      symbolOnRight: false,
      thousandsSeparator: ',',
      decimalSeparator: '.',
    ),
  ];

  static const List<TimezoneOption> supportedTimezones = [
    TimezoneOption(
      id: 'Asia/Saigon',
      label: 'Asia/Saigon (Việt Nam, UTC+7)',
      region: 'Việt Nam (Sài Gòn)',
      utcOffset: 'UTC+7',
      offsetMinutes: 420,
    ),
    TimezoneOption(
      id: 'Asia/Ho_Chi_Minh',
      label: 'Asia/Ho_Chi_Minh (Việt Nam, UTC+7)',
      region: 'Việt Nam (TP.HCM)',
      utcOffset: 'UTC+7',
      offsetMinutes: 420,
    ),
    TimezoneOption(
      id: 'Asia/Bangkok',
      label: 'Asia/Bangkok (Thái Lan, UTC+7)',
      region: 'Thái Lan (Bangkok)',
      utcOffset: 'UTC+7',
      offsetMinutes: 420,
    ),
    TimezoneOption(
      id: 'Asia/Singapore',
      label: 'Asia/Singapore (Singapore, UTC+8)',
      region: 'Singapore',
      utcOffset: 'UTC+8',
      offsetMinutes: 480,
    ),
    TimezoneOption(
      id: 'Asia/Tokyo',
      label: 'Asia/Tokyo (Nhật Bản, UTC+9)',
      region: 'Nhật Bản (Tokyo)',
      utcOffset: 'UTC+9',
      offsetMinutes: 540,
    ),
    TimezoneOption(
      id: 'UTC',
      label: 'UTC (Giờ phối hợp quốc tế, UTC+0)',
      region: 'Giờ phối hợp quốc tế',
      utcOffset: 'UTC+0',
      offsetMinutes: 0,
    ),
  ];

  static const List<AvatarPreset> avatarPresets = [
    AvatarPreset(
      backgroundColor: Color(0xFFFFE8CC),
      foregroundColor: Color(0xFFB77C30),
    ),
    AvatarPreset(
      backgroundColor: Color(0xFFEFF6FF),
      foregroundColor: Color(0xFF1E40AF),
    ),
    AvatarPreset(
      backgroundColor: Color(0xFFECFDF5),
      foregroundColor: Color(0xFF047857),
    ),
    AvatarPreset(
      backgroundColor: Color(0xFFF3E8FF),
      foregroundColor: Color(0xFF7E22CE),
    ),
    AvatarPreset(
      backgroundColor: Color(0xFFFEF2F2),
      foregroundColor: Color(0xFFDC2626),
    ),
    AvatarPreset(
      backgroundColor: Color(0xFFE0F2FE),
      foregroundColor: Color(0xFF0369A1),
      icon: Icons.account_balance_wallet_rounded,
    ),
    AvatarPreset(
      backgroundColor: Color(0xFFFEF9C3),
      foregroundColor: Color(0xFFA16207),
      icon: Icons.savings_rounded,
    ),
    AvatarPreset(
      backgroundColor: Color(0xFFF0FDFA),
      foregroundColor: Color(0xFF0D9488),
      icon: Icons.star_rounded,
    ),
  ];

  String? _accessToken;
  String? _refreshToken;
  int? _userId;
  String _identifier = 'demo_user';
  String _fullName = 'Thế An';
  String? _email;
  int _avatarIndex = 0;
  String _currency = defaultCurrency;
  String _timezone = defaultTimezone;
  double _openingBalance = 0;

  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;
  int? get userId => _userId;
  String get identifier => _identifier;
  String get fullName => _fullName;
  String? get email => _email;
  int get avatarIndex => _avatarIndex;
  String get currency => _currency;
  String get timezone => _timezone;
  double get openingBalance => _openingBalance;

  bool get isAuthenticated => _accessToken != null && _accessToken!.isNotEmpty;

  AvatarPreset get currentAvatar =>
      avatarPresets[_avatarIndex.clamp(0, avatarPresets.length - 1)];

  String get initials {
    final trimmed = _fullName.trim();
    if (trimmed.isEmpty) return 'U';
    final parts = trimmed.split(RegExp(r'\s+'));
    return parts.last[0].toUpperCase();
  }

  CurrencyOption get currentCurrencyOption => currencyOptionFor(_currency);

  static CurrencyOption currencyOptionFor(String code) {
    final normalized = code.trim().toUpperCase();
    return supportedCurrencies.firstWhere(
      (c) => c.code == normalized,
      orElse: () => CurrencyOption(
        code: normalized.isEmpty ? defaultCurrency : normalized,
        name: normalized,
        symbol: normalized,
        decimals: 2,
        symbolOnRight: true,
        thousandsSeparator: ',',
        decimalSeparator: '.',
      ),
    );
  }

  static TimezoneOption timezoneOptionFor(String id) {
    final trimmed = id.trim();
    return supportedTimezones.firstWhere(
      (tz) => tz.id == trimmed,
      orElse: () => TimezoneOption(
        id: trimmed.isEmpty ? defaultTimezone : trimmed,
        label: trimmed.isEmpty ? defaultTimezone : trimmed,
        region: trimmed.isEmpty ? defaultTimezone : trimmed,
        utcOffset: 'UTC',
        offsetMinutes: 0,
      ),
    );
  }

  String formatMoney(double amount, {String? currencyCode}) {
    final option = currencyOptionFor(currencyCode ?? _currency);
    final negative = amount < 0;
    final fixed = amount.abs().toStringAsFixed(option.decimals);
    final parts = fixed.split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => option.thousandsSeparator,
    );
    final formattedNumber = option.decimals > 0 && parts.length > 1
        ? '$intPart${option.decimalSeparator}${parts[1]}'
        : intPart;
    final prefix = negative ? '-' : '';
    return option.symbolOnRight
        ? '$prefix$formattedNumber ${option.symbol}'
        : '$prefix${option.symbol}$formattedNumber';
  }

  void setAuthTokens({
    required String accessToken,
    required String refreshToken,
  }) {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    notifyListeners();
  }

  void updateFromProfileJson(Map<String, dynamic> profile) {
    final idValue = profile['id'];
    if (idValue is int) _userId = idValue;

    final identifierValue = profile['identifier'];
    if (identifierValue is String && identifierValue.trim().isNotEmpty) {
      _identifier = identifierValue.trim();
    }

    final fullNameValue = profile['fullName'];
    if (fullNameValue is String && fullNameValue.trim().isNotEmpty) {
      _fullName = fullNameValue.trim();
    }

    final emailValue = profile['email'];
    if (emailValue is String && emailValue.trim().isNotEmpty) {
      _email = emailValue.trim();
    }

    final currencyValue = profile['currency'];
    if (currencyValue is String && currencyValue.trim().isNotEmpty) {
      _currency = currencyValue.trim().toUpperCase();
    }

    final timezoneValue = profile['timezone'];
    if (timezoneValue is String && timezoneValue.trim().isNotEmpty) {
      _timezone = timezoneValue.trim();
    }

    final openingBalanceValue = profile['openingBalance'];
    if (openingBalanceValue is num) {
      _openingBalance = openingBalanceValue.toDouble();
    }

    final avatarValue = profile['avatarIndex'];
    if (avatarValue is int &&
        avatarValue >= 0 &&
        avatarValue < avatarPresets.length) {
      _avatarIndex = avatarValue;
    }

    notifyListeners();
  }

  void updateLocalProfile({
    required String fullName,
    int? avatarIndex,
    bool notify = true,
  }) {
    final trimmed = fullName.trim();
    if (trimmed.isNotEmpty) {
      _fullName = trimmed;
    }
    if (avatarIndex != null &&
        avatarIndex >= 0 &&
        avatarIndex < avatarPresets.length) {
      _avatarIndex = avatarIndex;
    }
    if (notify) notifyListeners();
  }

  void updateLocalWalletSettings({
    String? currency,
    String? timezone,
  }) {
    if (currency != null && currency.trim().isNotEmpty) {
      _currency = currency.trim().toUpperCase();
    }
    if (timezone != null && timezone.trim().isNotEmpty) {
      _timezone = timezone.trim();
    }
    notifyListeners();
  }

  void clear() {
    _accessToken = null;
    _refreshToken = null;
    _userId = null;
    _identifier = 'demo_user';
    _fullName = 'Thế An';
    _email = null;
    _avatarIndex = 0;
    _currency = defaultCurrency;
    _timezone = defaultTimezone;
    _openingBalance = 0;
    notifyListeners();
  }
}
