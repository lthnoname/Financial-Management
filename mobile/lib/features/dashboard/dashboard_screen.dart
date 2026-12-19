import 'dart:math' as math;

import 'package:file_saver/file_saver.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../core/network/budget_api.dart';
import '../../core/network/category_api.dart';
import '../../core/network/report_api.dart';
import '../../core/network/session_manager.dart';
import '../../core/network/transaction_api.dart';
import '../../core/routing/app_routes.dart';
import '../budgets/presentation/pages/budgets_page.dart';
import '../categories/presentation/pages/categories_page.dart';
import '../transactions/presentation/pages/transactions_page.dart';
import '../transactions/presentation/widgets/transaction_empty_state.dart';

const ink = Color(0xFF15243B);
const forest = Color(0xFF3659E3);
const mint = Color(0xFFEDF1FF);
const canvas = Color(0xFFF5F7FB);
const muted = Color(0xFF68778D);
const green = Color(0xFF1B9F83);
const line = Color(0xFFEBEFF5);

ThemeData pocketTheme() => ThemeData(
  useMaterial3: true,
  scaffoldBackgroundColor: canvas,
  colorScheme: ColorScheme.fromSeed(seedColor: forest, surface: Colors.white),
  fontFamily: 'Roboto',
  textTheme: const TextTheme(
    bodyMedium: TextStyle(color: ink),
    bodyLarge: TextStyle(color: ink),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: canvas,
    contentPadding: const EdgeInsets.all(17),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: line),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: forest),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 19),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    ),
  ),
);

enum FlowType { expense, income }

class MoneyEntry {
  MoneyEntry({
    this.id,
    required this.title,
    required this.category,
    required this.amount,
    required this.date,
    required this.type,
    this.note = '',
    this.deleted = false,
  });

  final int? id;
  String title;
  String category;
  double amount;
  DateTime date;
  FlowType type;
  String note;
  bool deleted;
}

class BudgetRing extends CustomPainter {
  const BudgetRing(this.progress, this.color);
  final double progress;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(7, 7, size.width - 14, size.height - 14);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = line);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant BudgetRing oldDelegate) =>
      progress != oldDelegate.progress || color != oldDelegate.color;
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, this.fullName});

  final String? fullName;
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _session = SessionManager.instance;
  final _contentScrollController = ScrollController();
  late final http.Client _httpClient;
  late final TransactionApi _transactionApi;
  late final CategoryApi _categoryApi;
  late final BudgetApi _budgetApi;
  late final ReportApi _reportApi;
  int tab = 0;
  bool _isLoadingDashboard = false;
  bool _isExportingCsv = false;
  String? _dashboardError;

  @override
  void initState() {
    super.initState();
    _httpClient = http.Client();
    _transactionApi = TransactionApi(_httpClient);
    _categoryApi = CategoryApi(_httpClient);
    _budgetApi = BudgetApi(_httpClient);
    _reportApi = ReportApi(_httpClient);
    final passedName = widget.fullName?.trim();
    if (passedName != null && passedName.isNotEmpty) {
      _session.updateLocalProfile(fullName: passedName, notify: false);
    }
    _session.addListener(_onSessionChanged);

    if (_session.isAuthenticated) {
      _loadCategories();
      _loadTransactions();
    }
  }

  @override
  void dispose() {
    _contentScrollController.dispose();
    _session.removeListener(_onSessionChanged);
    _httpClient.close();
    super.dispose();
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadTransactions() async {
    if (mounted) {
      setState(() {
        _isLoadingDashboard = true;
        _dashboardError = null;
      });
    }
    try {
      final windowStart = DateTime(month.year, month.month - 5, 1);
      final windowEnd = DateTime(month.year, month.month + 1, 0);
      final page = await _transactionApi.listTransactions(
        from: windowStart,
        to: windowEnd,
        page: 0,
        size: 100,
      );
      final content = page['content'];

      if (content is! List) {
        throw const TransactionApiException(
          'Phản hồi lịch sử giao dịch không hợp lệ.',
        );
      }

      final loaded = content.whereType<Map>().map((item) {
        final row = Map<String, dynamic>.from(item);
        final storedNote = row['note'] as String? ?? '';
        final parts = storedNote.split(' — ');
        final rawAmount = row['amount'];
        final rawDate = row['date'] as String?;

        return MoneyEntry(
          id: (row['id'] as num?)?.toInt(),
          title: parts.first.isEmpty
              ? (row['categoryName'] as String? ?? 'Giao dịch')
              : parts.first,
          category: row['categoryName'] as String? ?? 'Khác',
          amount: rawAmount is num ? rawAmount.toDouble() : 0.0,
          date: DateTime.tryParse(rawDate ?? '') ?? DateTime.now(),
          type: row['type'] == 'INCOME'
              ? FlowType.income
              : FlowType.expense,
          note: parts.length > 1 ? parts.skip(1).join(' — ') : '',
        );
      }).toList();

      if (!mounted) return;
      setState(() {
        _isLoadingDashboard = false;
        _dashboardError = null;
        entries
          ..clear()
          ..addAll(loaded);
      });
    } on TransactionApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingDashboard = false;
        _dashboardError = error.message;
      });
      if (entries.isNotEmpty) {
        _snack(error.message);
      }
    }
  }


  Future<void> _loadCategories() async {
    try {
      final rows = await _transactionApi.listCategories();
      if (!mounted) return;

      final activeRows = rows.where((row) => row['isActive'] == true);

      setState(() {
        categories
          ..clear()
          ..addAll(
            activeRows
                .map((row) => row['name'] as String)
                .toSet(),
          );

        _categoryIdsByTypeAndName
          ..clear()
          ..addEntries(
            activeRows.map((row) {
              final type = row['type'] as String;
              final name = row['name'] as String;
              final id = row['id'] as int;

              return MapEntry(_categoryKey(type, name), id);
            }),
          );
      });
    } on TransactionApiException catch (error) {
      if (mounted) _snack(error.message);
    }
  }

  String get _displayName {
    if (_session.isAuthenticated || _session.fullName != 'Thế An') {
      return _session.fullName;
    }
    final passed = widget.fullName?.trim();
    return (passed != null && passed.isNotEmpty) ? passed : _session.fullName;
  }

  String get _shortName {
    final parts = _displayName.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.last.isEmpty ? 'bạn' : parts.last;
  }

  void _openProfileSettings() {
    Navigator.of(context).pushNamed(AppRoutes.profileSettings);
  }
  String filter = 'Tất cả';
  String search = '';
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  double monthlyBudget = 6000000;
  final categories = <String>[
    'Ăn uống',
    'Di chuyển',
    'Mua sắm',
    'Hóa đơn',
    'Lương',
    'Khác',
  ];
  final Map<String, int> _categoryIdsByTypeAndName = {};

  String _categoryKey(String type, String name) => '$type::$name';
  final entries = <MoneyEntry>[];
  final labels = const ['Tổng quan', 'Giao dịch', 'Ngân sách', 'Danh mục'];
  final navIcons = const [
    Icons.grid_view_rounded,
    Icons.swap_horiz_rounded,
    Icons.donut_large_rounded,
    Icons.widgets_outlined,
  ];

  bool _inMonth(MoneyEntry e, DateTime m) =>
      !e.deleted && e.date.year == m.year && e.date.month == m.month;
  List<MoneyEntry> get monthEntries =>
      entries.where((e) => _inMonth(e, month)).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
  List<MoneyEntry> get visibleEntries => monthEntries
      .where(
        (e) =>
            (filter == 'Tất cả' ||
                (filter == 'Chi tiêu' && e.type == FlowType.expense) ||
                (filter == 'Thu nhập' && e.type == FlowType.income)) &&
            '${e.title} ${e.category} ${e.note}'.toLowerCase().contains(
              search.toLowerCase(),
            ),
      )
      .toList();
  double _total(FlowType type, DateTime m) => entries
      .where((e) => _inMonth(e, m) && e.type == type)
      .fold(0.0, (sum, e) => sum + e.amount);
  double get spent => _total(FlowType.expense, month);
  double get earned => _total(FlowType.income, month);
  double _categoryTotal(String c) => monthEntries
      .where((e) => e.type == FlowType.expense && e.category == c)
      .fold(0.0, (sum, e) => sum + e.amount);
  String money(double amount) => _session.formatMoney(amount);
  String compact(double n) {
    if (n == 0) return '0';
    if (n >= 1000000000) return '${(n / 1000000000).toStringAsFixed(1)}tỷ';
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}tr';
    if (n >= 1000) return '${(n / 1000).round()}k';
    return n.round().toString();
  }
  void _shiftMonth(int n) {
    setState(() => month = DateTime(month.year, month.month + n));
    if (_session.isAuthenticated) {
      _loadTransactions();
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: pocketTheme(),
    child: LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final compact = width < 360;
        final desktop = width >= 1024;
        final horizontalPad = desktop
            ? 28.0
            : (width >= 600 ? 24.0 : (compact ? 12.0 : 16.0));
        final verticalPad = desktop ? 28.0 : (compact ? 14.0 : 18.0);
        return Scaffold(
          body: Row(
            children: [
              if (desktop)
                SizedBox(
                  width: 232,
                  child: SafeArea(
                    bottom: false,
                    child: _sidebar(),
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    _topBar(desktop, width),
                    Expanded(
                      child: SafeArea(
                        top: false,
                        child: SingleChildScrollView(
                          controller: _contentScrollController,
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1460),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: horizontalPad,
                                  vertical: verticalPad,
                                ),
                                child: tab == 1
                                    ? TransactionsPage(
                                        embedded: true,
                                        desktop: desktop,
                                        fullName: _displayName,
                                        api: _transactionApi,
                                        scrollController:
                                            _contentScrollController,
                                        onTransactionsChanged:
                                            _loadTransactions,
                                      )
                                    : tab == 2
                                    ? BudgetsPage(
                                        embedded: true,
                                        desktop: desktop,
                                        fullName: _displayName,
                                        api: _budgetApi,
                                        initialMonth: month,
                                      )
                                    : tab == 3
                                    ? CategoriesPage(
                                        embedded: true,
                                        desktop: desktop,
                                        fullName: _displayName,
                                        api: _categoryApi,
                                        onCategoriesChanged: () {
                                          _loadCategories();
                                          if (_session.isAuthenticated) {
                                            _loadTransactions();
                                          }
                                        },
                                      )
                                    : Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          _heading(desktop, compact),
                                          SizedBox(height: compact ? 18 : 24),
                                          _dashboard(compact),
                                          if (!_session.isAuthenticated) ...[
                                            const SizedBox(height: 22),
                                            const Row(
                                              children: [
                                                Icon(
                                                  Icons.science_outlined,
                                                  color: muted,
                                                  size: 14,
                                                ),
                                                SizedBox(width: 6),
                                                Flexible(
                                                  child: Text(
                                                    'Bản demo • Dữ liệu mẫu được lưu trong phiên sử dụng',
                                                    style: TextStyle(
                                                      color: muted,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: desktop
              ? null
              : NavigationBar(
                  backgroundColor: Colors.white,
                  indicatorColor: mint,
                  height: 72,
                  selectedIndex: tab,
                  onDestinationSelected: (v) => setState(() => tab = v),
                  destinations: List.generate(
                    4,
                    (i) => NavigationDestination(
                      icon: Icon(navIcons[i], size: 22),
                      label: labels[i],
                    ),
                  ),
                ),
        );
      },
    ),
  );

  Widget _sidebar() => Container(
    width: 232,
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(right: BorderSide(color: line)),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - 48),
          ),
          child: IntrinsicHeight(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _brand(),
          const SizedBox(height: 44),
          const Padding(
            padding: EdgeInsets.only(left: 14, bottom: 16),
            child: Text(
              'KHÔNG GIAN CỦA BẠN',
              style: TextStyle(
                color: muted,
                fontSize: 10,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ...List.generate(
            4,
            (i) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: i == tab ? mint : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => tab = i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          navIcons[i],
                          size: 21,
                          color: i == tab ? forest : muted,
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Text(
                            labels[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: i == tab ? forest : muted,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        if (i == tab) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 5,
                            height: 5,
                            decoration: const BoxDecoration(
                              color: forest,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _openProfileSettings,
                child: const Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.settings_outlined,
                        size: 21,
                        color: muted,
                      ),
                      SizedBox(width: 13),
                      Expanded(
                        child: Text(
                          'Hồ sơ & Thiết lập',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: muted,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: canvas,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.auto_awesome_rounded, color: forest, size: 26),
                const SizedBox(height: 12),
                const Text(
                  'Mỗi khoản nhỏ,\nmột mục tiêu lớn.',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Bắt đầu thói quen chi tiêu có kế hoạch ngay hôm nay.',
                  style: TextStyle(color: muted, fontSize: 12, height: 1.6),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => setState(() => tab = 2),
                  child: const Text('Xem ngân sách  →'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'PocketBudget © 2026',
            style: TextStyle(fontSize: 11, color: muted),
          ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _brand({bool compact = false}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: compact ? 34 : 38,
        height: compact ? 34 : 38,
        decoration: BoxDecoration(
          color: forest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          Icons.account_balance_wallet_rounded,
          color: Colors.white,
          size: compact ? 20 : 22,
        ),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Text(
          'PocketBudget',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: ink,
            fontWeight: FontWeight.w800,
            fontSize: compact ? 17 : 19,
            letterSpacing: -.5,
          ),
        ),
      ),
    ],
  );
  Widget _topBar(bool desktop, double width) {
    final compact = width < 360;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: line)),
      ),
      child: SafeArea(
        bottom: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: desktop ? 28 : (compact ? 12 : 16),
              vertical: 10,
            ),
            child: Row(
              children: [
                if (desktop) ...[
                  Expanded(
                    child: Row(
                      children: [
                        const Flexible(
                          child: Text(
                            'Tài chính cá nhân',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: muted, fontSize: 13),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Icon(
                            Icons.chevron_right,
                            color: muted,
                            size: 16,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            labels[tab],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Expanded(child: _brand(compact: compact)),
                  const SizedBox(width: 8),
                ],
                if (desktop && width >= 1220 && textScale <= 1.2)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 260),
                    child: const Padding(
                      padding: EdgeInsets.only(left: 12, right: 20),
                      child: Text(
                        'Theo dõi hôm nay. An tâm ngày mai.',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ),
                  ),
                Tooltip(
                  message: 'Hồ sơ & Thiết lập',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _openProfileSettings,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: _session.currentAvatar.backgroundColor,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Center(
                              child: _session.currentAvatar.icon != null
                                  ? Icon(
                                      _session.currentAvatar.icon,
                                      color:
                                          _session.currentAvatar.foregroundColor,
                                      size: 20,
                                    )
                                  : Text(
                                      _session.initials,
                                      style: TextStyle(
                                        color: _session
                                            .currentAvatar.foregroundColor,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                            ),
                          ),
                          if (desktop)
                            Padding(
                              padding: const EdgeInsets.only(left: 10),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 168),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      '${_session.currency} · ${_session.timezone}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: muted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.settings_outlined,
                            size: 18,
                            color: muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _heading(bool desktop, bool compact) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tab == 0 ? 'Chào $_shortName, một ngày tốt lành!' : labels[tab],
                  style: TextStyle(
                    fontSize: desktop ? 28 : (compact ? 21 : 24),
                    fontWeight: FontWeight.w800,
                    color: ink,
                    letterSpacing: -.6,
                    height: 1.22,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  [
                    'Cùng nhìn lại bức tranh tài chính của bạn.',
                    'Mỗi khoản thu chi đều được ghi nhớ.',
                    'Chi tiêu trong kế hoạch, tiến gần mục tiêu.',
                    'Sắp xếp khoản thu chi theo cách của bạn.',
                  ][tab],
                  style: const TextStyle(
                    color: muted,
                    height: 1.5,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          if (desktop) ...[
            const SizedBox(width: 16),
            _addButton(),
          ],
        ],
      ),
      SizedBox(height: compact ? 14 : 18),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Tháng trước',
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 44),
                  onPressed: () => _shiftMonth(-1),
                  icon: const Icon(Icons.chevron_left, size: 19),
                ),
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 15,
                  color: forest,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Tháng ${month.month}, ${month.year}',
                      maxLines: 1,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Tháng sau',
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 44),
                  onPressed: () => _shiftMonth(1),
                  icon: const Icon(Icons.chevron_right, size: 19),
                ),
              ],
            ),
          ),
          if (!desktop) _addButton(compact: true),
          if (tab == 0 && _session.isAuthenticated)
            _exportCsvButton(compact: compact),
        ],
      ),
    ],
  );

  Widget _exportCsvButton({bool compact = false}) => OutlinedButton.icon(
    onPressed: _isExportingCsv ? null : _exportCsv,
    style: OutlinedButton.styleFrom(
      foregroundColor: forest,
      backgroundColor: Colors.white,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 16,
        vertical: compact ? 13 : 16,
      ),
      side: const BorderSide(color: line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
    ),
    icon: _isExportingCsv
        ? const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.file_download_outlined, size: 18),
    label: Text(_isExportingCsv ? 'Đang xuất...' : 'Xuất CSV'),
  );

  Future<void> _exportCsv() async {
    if (!_session.isAuthenticated || _isExportingCsv) return;

    setState(() => _isExportingCsv = true);
    final from = DateTime(month.year, month.month, 1);
    final to = DateTime(month.year, month.month + 1, 0);
    final monthLabel = '${month.year}-${month.month.toString().padLeft(2, '0')}';

    try {
      final bytes = await _reportApi.exportCsv(from: from, to: to);
      await FileSaver.instance.saveFile(
        name: 'bao-cao-$monthLabel',
        bytes: bytes,
        fileExtension: 'csv',
        mimeType: MimeType.csv,
      );
      if (mounted) _snack('Đã tải báo cáo CSV tháng $monthLabel.');
    } on ReportApiException catch (error) {
      if (mounted) _snack(error.message);
    } catch (_) {
      if (mounted) _snack('Không thể lưu file CSV. Vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _isExportingCsv = false);
    }
  }

  Widget _addButton({bool compact = false}) => FilledButton.icon(
    onPressed: () => _showEntryForm(),
    icon: const Icon(Icons.add, size: 18),
    label: Text(compact ? 'Thêm' : 'Thêm giao dịch'),
  );
  Widget _panel(
    Widget child, {
    EdgeInsets? padding,
    bool compact = false,
  }) => Container(
    padding: padding ?? EdgeInsets.all(compact ? 16 : 22),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: line),
    ),
    child: child,
  );
  Widget _section(String title, String subtitle, {Widget? trailing}) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(1);
          final stackTrailing =
              trailing != null &&
              (constraints.maxWidth < 240 ||
                  (textScale >= 1.3 && constraints.maxWidth < 330));
          final header = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: muted, fontSize: 12),
              ),
            ],
          );
          if (stackTrailing) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                header,
                const SizedBox(height: 6),
                trailing,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: header),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing,
              ],
            ],
          );
        },
      );

  Widget _dashboard(bool compact) {
    if (_isLoadingDashboard && entries.isEmpty) {
      return _panel(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(strokeWidth: 3),
                SizedBox(height: 16),
                Text(
                  'Đang tải dữ liệu thống kê...',
                  style: TextStyle(color: muted, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
        compact: compact,
      );
    }

    if (_dashboardError != null && entries.isEmpty) {
      return _panel(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 12),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFEF2F2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.error_outline_rounded,
                    color: Color(0xFFDC2626),
                    size: 28,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Không thể tải dữ liệu Dashboard',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _dashboardError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: muted, fontSize: 13),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _loadTransactions,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Thử lại'),
                ),
              ],
            ),
          ),
        ),
        compact: compact,
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 760;
        final gap = compact ? 14.0 : 20.0;
        final left = Column(
          children: [
            _cashCard(compact),
            SizedBox(height: gap),
            _chart(compact),
            SizedBox(height: gap),
            _panel(
              Column(
                children: [
                  _section(
                    'Giao dịch gần đây',
                    '${monthEntries.length} giao dịch trong tháng',
                    trailing: TextButton(
                      onPressed: () => setState(() => tab = 1),
                      child: const Text('Xem tất cả  →'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (monthEntries.isEmpty)
                    _empty()
                  else
                    ...monthEntries.take(4).map((e) => _entryTile(e, compact)),
                ],
              ),
              compact: compact,
            ),
          ],
        );
        final right = Column(
          children: [
            _budgetSummary(compact),
            SizedBox(height: gap),
            _categoryBreakdown(compact),
            SizedBox(height: gap),
            _insight(compact),
          ],
        );
        final mainGrid = wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: left),
                  const SizedBox(width: 22),
                  Expanded(flex: 4, child: right),
                ],
              )
            : Column(children: [left, SizedBox(height: gap), right]);

        if (_dashboardError == null) return mainGrid;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              margin: EdgeInsets.only(bottom: gap),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Color(0xFFDC2626),
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _dashboardError!,
                      style: const TextStyle(
                        color: Color(0xFFDC2626),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _loadTransactions,
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            ),
            mainGrid,
          ],
        );
      },
    );
  }

  Widget _cashCard(bool compact) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF273C9D), Color(0xFF4C6BE8)],
      ),
    ),
    child: Stack(
      children: [
        Positioned(
          right: -70,
          top: -75,
          child: Container(
            width: 260,
            height: 260,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: .07),
                width: 40,
              ),
            ),
          ),
        ),
        Positioned(
          right: -110,
          bottom: -130,
          child: Container(
            width: 310,
            height: 310,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: .07),
                width: 50,
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.all(compact ? 18 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.account_balance_wallet_outlined,
                    color: Colors.white70,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Dòng tiền ròng',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      _session.currency,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  money(earned - spent),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: compact ? 30 : 36,
                    letterSpacing: -1,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Thu nhập − chi tiêu trong tháng đã chọn',
                style: TextStyle(color: Colors.white60, fontSize: 11),
              ),
              SizedBox(height: compact ? 18 : 24),
              Container(height: 1, color: Colors.white.withValues(alpha: .15)),
              SizedBox(height: compact ? 14 : 18),
              LayoutBuilder(
                builder: (context, cardConstraints) {
                  final textScale =
                      MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
                  final stackVertical =
                      cardConstraints.maxWidth < 300 || textScale >= 1.3;
                  if (stackVertical) {
                    return Column(
                      children: [
                        _flowStat('Thu nhập', earned, true),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Container(
                            height: 1,
                            color: Colors.white.withValues(alpha: .12),
                          ),
                        ),
                        _flowStat('Chi tiêu', spent, false),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: _flowStat('Thu nhập', earned, true)),
                      const SizedBox(width: 14),
                      Container(
                        width: 1,
                        height: 35,
                        color: Colors.white.withValues(alpha: .15),
                      ),
                      const SizedBox(width: 16),
                      Expanded(child: _flowStat('Chi tiêu', spent, false)),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    ),
  );
  Widget _flowStat(String label, double value, bool income) => Row(
    children: [
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          income ? Icons.south_west : Icons.north_east,
          color: income ? const Color(0xFF94E8CE) : const Color(0xFFFFCDA8),
          size: 16,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white60, fontSize: 11),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                money(value),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _chart(bool compact) {
    final months = List.generate(
      6,
      (i) => DateTime(month.year, month.month - 5 + i),
    );
    final incomes = months.map((m) => _total(FlowType.income, m)).toList();
    final expenses = months.map((m) => _total(FlowType.expense, m)).toList();
    final rawMax = [...incomes, ...expenses].reduce(math.max);
    final maxValue = rawMax <= 0 ? 1000000.0 : rawMax;
    final yAxisWidth = compact ? 40.0 : 48.0;
    final yAxisGap = compact ? 8.0 : 12.0;

    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _section('Nhịp tài chính', 'Thu nhập & chi tiêu trong 6 tháng'),
          const SizedBox(height: 16),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _legend('Thu nhập', forest),
              _legend('Chi tiêu', const Color(0xFF82D4C4)),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final plotWidth = math.max(
                120.0,
                constraints.maxWidth - yAxisWidth - yAxisGap,
              );
              final slotWidth = plotWidth / 6;
              final barGap = slotWidth < 36 ? 2.0 : 4.0;
              final barWidth = ((slotWidth - barGap - 6) / 2).clamp(6.0, 18.0);

              return Column(
                children: [
                  SizedBox(
                    height: 164,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: yAxisWidth,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  compactNum(maxValue),
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 10,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  compactNum(maxValue / 2),
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 10,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              const Text(
                                '0',
                                style: TextStyle(color: muted, fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: yAxisGap),
                        Expanded(
                          child: Stack(
                            children: [
                              Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: List.generate(
                                  3,
                                  (_) => Container(height: 1, color: line),
                                ),
                              ),
                              Positioned.fill(
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: List.generate(
                                    6,
                                    (i) => Expanded(
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          _bar(
                                            incomes[i],
                                            maxValue,
                                            forest,
                                            barWidth,
                                          ),
                                          SizedBox(width: barGap),
                                          _bar(
                                            expenses[i],
                                            maxValue,
                                            const Color(0xFF82D4C4),
                                            barWidth,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: EdgeInsets.only(left: yAxisWidth + yAxisGap),
                    child: Row(
                      children: months.map((m) {
                        final isSelected =
                            m.year == month.year && m.month == month.month;
                        return Expanded(
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'T${m.month}',
                                style: TextStyle(
                                  color: isSelected ? forest : muted,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  fontSize: 11,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
      compact: compact,
    );
  }

  String compactNum(double n) => compact(n);

  Widget _bar(double value, double max, Color color, double width) => Tooltip(
    message: money(value),
    child: Container(
      width: width,
      height: value == 0 ? 4 : (148 * value / max).clamp(4.0, 148.0),
      decoration: BoxDecoration(
        color: value == 0 ? line : color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
      ),
    ),
  );
  Widget _legend(String text, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 6),
      Text(text, style: const TextStyle(color: muted, fontSize: 11)),
    ],
  );

  Widget _budgetSummary(bool compact) {
    final ratio = monthlyBudget > 0 ? spent / monthlyBudget : 0.0;
    final warning = ratio >= .8;
    final ringSize = compact ? 144.0 : 162.0;
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _section(
            'Ngân sách tháng',
            'Chi tiêu trong tầm kiểm soát',
            trailing: IconButton(
              tooltip: 'Sửa hạn mức',
              onPressed: _editBudget,
              icon: const Icon(Icons.tune_rounded, size: 18, color: muted),
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: SizedBox(
              width: ringSize,
              height: ringSize,
              child: CustomPaint(
                painter: BudgetRing(
                  ratio.clamp(0.0, 1.0),
                  warning ? const Color(0xFFEF9B43) : forest,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${(ratio * 100).round()}%',
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'đã sử dụng',
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          _amountRow('Đã chi tiêu', money(spent), forest),
          const SizedBox(height: 12),
          _amountRow('Hạn mức tháng', money(monthlyBudget), muted),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: warning
                  ? const Color(0xFFFFF3E7)
                  : const Color(0xFFEFF9F5),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  warning ? Icons.info_outline : Icons.check_circle_outline,
                  color: warning ? Colors.orange : green,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ratio > 1
                        ? 'Đã vượt ${money(spent - monthlyBudget)}'
                        : 'Còn lại ${money(monthlyBudget - spent)}',
                    style: TextStyle(
                      color: warning ? const Color(0xFFB47C28) : green,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      compact: compact,
    );
  }

  Widget _amountRow(String label, String value, Color color) => Row(
    children: [
      Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: muted, fontSize: 12),
        ),
      ),
      const SizedBox(width: 10),
      Flexible(
        flex: 0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: const TextStyle(
                color: ink,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    ],
  );
  Widget _categoryBreakdown(bool compact) {
    final sortedCategories =
        monthEntries
            .where((e) => e.type == FlowType.expense)
            .map((e) => e.category)
            .toSet()
            .where((c) => _categoryTotal(c) > 0)
            .toList()
          ..sort((a, b) => _categoryTotal(b).compareTo(_categoryTotal(a)));

    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _section('Tiền đã đi đâu?', 'Chi tiêu theo danh mục'),
          const SizedBox(height: 18),
          if (spent == 0)
            const Text(
              'Chưa có chi tiêu trong tháng này.',
              style: TextStyle(color: muted, fontSize: 12),
            )
          else
            ...sortedCategories.map((c) {
              final total = _categoryTotal(c);
              final pct = ((total / spent) * 100).round();
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(_icon(c), size: 16, color: _color(c)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            c,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              '${money(total)} · $pct%',
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: total / spent,
                      backgroundColor: canvas,
                      color: _color(c),
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
      compact: compact,
    );
  }
  Widget _insight(bool compact) => Container(
    padding: EdgeInsets.all(compact ? 16 : 22),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF5E5),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFFFECD0)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.lightbulb_outline, color: Color(0xFFCA913E), size: 25),
        const SizedBox(height: 12),
        const Text(
          'Một chút mỗi ngày',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 8),
        const Text(
          'Ghi lại khoản chi ngay sau khi thanh toán. Một thói quen nhỏ giúp bạn hiểu rõ hơn về tài chính của mình.',
          style: TextStyle(fontSize: 12, color: Color(0xFFA0896B), height: 1.7),
        ),
      ],
    ),
  );

  Widget _entryTile(MoneyEntry e, bool compact) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _showEntryForm(entry: e),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 3),
        child: Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: _color(e.category).withValues(alpha: .10),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                _icon(e.category),
                color: _color(e.category),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${e.category} · ${e.date.day.toString().padLeft(2, '0')}/${e.date.month.toString().padLeft(2, '0')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: compact ? 104 : 140),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  '${e.type == FlowType.income ? '+' : '−'}${money(e.amount)}',
                  style: TextStyle(
                    color: e.type == FlowType.income ? green : ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 40, minHeight: 44),
              child: PopupMenuButton<String>(
                tooltip: 'Tùy chọn',
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.more_horiz, size: 18, color: muted),
                onSelected: (v) {
                  if (v == 'edit') {
                    _showEntryForm(entry: e);
                  } else {
                    _deleteEntry(e);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa')),
                  PopupMenuItem(value: 'delete', child: Text('Xóa giao dịch')),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _empty() => TransactionEmptyState(
    selectedMonth: month,
    onAddTransaction: () => _showEntryForm(),
  );

  Future<void> _deleteEntry(MoneyEntry entry) async {
    if (_session.isAuthenticated && entry.id != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Xóa giao dịch?'),
          content: Text(
            'Bạn có chắc muốn xóa giao dịch "${entry.title}" (${money(entry.amount)}) không?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Xóa'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;

      try {
        await _transactionApi.deleteTransaction(entry.id!);
        if (!mounted) return;
        setState(() => entries.remove(entry));
        _snack('Đã xóa giao dịch');
      } on TransactionApiException catch (error) {
        if (mounted) _snack(error.message);
      }
      return;
    }

    setState(() => entry.deleted = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Đã xóa giao dịch'),
        action: SnackBarAction(
          label: 'Hoàn tác',
          onPressed: () => setState(() => entry.deleted = false),
        ),
      ),
    );
  }

  Future<void> _editBudget() async {
    final result = await showDialog<double>(
      context: context,
      builder: (_) => _EditMonthlyBudgetDialog(
        initialValue: monthlyBudget,
        currency: _session.currency,
      ),
    );
    if (result != null && mounted) setState(() => monthlyBudget = result);
  }

  Color _color(String c) => switch (c) {
    'Ăn uống' => const Color(0xFFE3A24B),
    'Di chuyển' => forest,
    'Mua sắm' => const Color(0xFFAD81D6),
    'Hóa đơn' => const Color(0xFFDE827C),
    'Lương' => green,
    _ => const Color(0xFF68ABB1),
  };

  // Transaction editor and category dialog are retained below.
  Future<void> _showEntryForm({MoneyEntry? entry}) async {
    final formKey = GlobalKey<FormState>();
    final title = TextEditingController(text: entry?.title ?? '');
    final amount = TextEditingController(
      text: entry == null ? '' : entry.amount.toStringAsFixed(0),
    );
    final note = TextEditingController(text: entry?.note ?? '');
    var type = entry?.type ?? FlowType.expense;
    // The demo category list uses "Lương" for income and the rest for expenses.
    List<String> categoriesForType() {
      final apiType = type == FlowType.income ? 'INCOME' : 'EXPENSE';

      return categories
          .where(
            (name) => _categoryIdsByTypeAndName.containsKey(
              _categoryKey(apiType, name),
            ),
          )
          .toList();
    }

    String? category = entry?.category;
    final initialCategories = categoriesForType();
    if (category == null || !initialCategories.contains(category)) {
      category = initialCategories.isEmpty ? null : initialCategories.first;
    }
    var date = entry?.date ?? DateTime.now();

    double? parseAmount(String value) {
      final parsed = int.tryParse(value);
      if (parsed == null || parsed <= 0) return null;
      return parsed.toDouble();
    }
    var isSaving = false;

    int? savedTransactionId = entry?.id;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      showDragHandle: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 580),
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry == null ? 'Thêm giao dịch' : 'Chỉnh sửa giao dịch',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Form(
                  key: formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SegmentedButton<FlowType>(
                        segments: const [
                          ButtonSegment(
                            value: FlowType.expense,
                            label: Text('Chi tiêu'),
                            icon: Icon(Icons.north_east),
                          ),
                          ButtonSegment(
                            value: FlowType.income,
                            label: Text('Thu nhập'),
                            icon: Icon(Icons.south_west),
                          ),
                        ],
                        selected: {type},
                        onSelectionChanged: entry == null
                          ? (value) => refresh(() {
                              type = value.first;
                              final available = categoriesForType();
                              category = available.isEmpty ? null : available.first;
                            })
                          : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: title,
                        decoration: const InputDecoration(
                          labelText: 'Tên giao dịch',
                        ),
                        validator: (value) => value?.trim().isNotEmpty == true
                            ? null
                            : 'Vui lòng nhập tên giao dịch',
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: amount,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: false,
                          signed: false,
                        ),
                        inputFormatters: [
                          // Keep input digit-only, while allowing an empty field during editing.
                          TextInputFormatter.withFunction(
                            (oldValue, newValue) =>
                                RegExp(r'^\d*$').hasMatch(newValue.text)
                                ? newValue
                                : oldValue,
                          ),
                        ],
                        decoration: InputDecoration(
                          labelText: 'Số tiền (${_session.currency})',
                        ),
                        validator: (value) {
                          final parsed = parseAmount(value ?? '');
                          if (parsed == null ||
                              !parsed.isFinite ||
                              parsed <= 0) {
                            return 'Số tiền phải lớn hơn 0';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        key: ValueKey('$type-$category'),
                        initialValue: category,
                        decoration: const InputDecoration(
                          labelText: 'Danh mục',
                        ),
                        items: categoriesForType()
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ),
                            )
                            .toList(),
                        validator: (value) =>
                            value == null ? 'Vui lòng chọn danh mục' : null,
                        onChanged: (value) {
                          refresh(() => category = value);
                        },
                      ),
                      const SizedBox(height: 12),
                      InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Ngày giao dịch',
                          prefixIcon: Icon(Icons.calendar_today_outlined),
                        ),
                        child: InkWell(
                          onTap: () async {
                            final now = DateTime.now();
                            final today = DateTime(now.year, now.month, now.day);
                            final selectedDate = await showDatePicker(
                              context: context,
                              initialDate: date.isAfter(today) ? today : date,
                              firstDate: DateTime(2000),
                              lastDate: today,
                              helpText: 'Chọn ngày giao dịch',
                              cancelText: 'Hủy',
                              confirmText: 'Chọn',
                            );
                            if (selectedDate != null) {
                              refresh(() => date = selectedDate);
                            }
                          },
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${date.day.toString().padLeft(2, '0')}/'
                                  '${date.month.toString().padLeft(2, '0')}/'
                                  '${date.year}',
                                ),
                              ),
                              const Icon(
                                Icons.edit_calendar_outlined,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: note,
                        minLines: 1,
                        maxLines: 3,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Ghi chú (không bắt buộc)',
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: isSaving
                        ? null
                        : () async {
                            if (!formKey.currentState!.validate()) return;

                            final selectedCategory = category;
                            if (selectedCategory == null) return;

                            final apiType =
                                type == FlowType.income ? 'INCOME' : 'EXPENSE';

                            final categoryId = _categoryIdsByTypeAndName[
                              _categoryKey(apiType, selectedCategory)
                            ];

                            if (categoryId == null) {
                              _snack('Không tìm thấy ID danh mục. Hãy tải lại danh mục.');
                              return;
                            }

                            refresh(() => isSaving = true);

                            final titleText = title.text.trim();
                            final noteText = note.text.trim();
                            final combinedNote = noteText.isEmpty
                                ? titleText
                                : '$titleText — $noteText';

                            try {
                              final amountValue = parseAmount(amount.text)!;
                              final dateValue = date.toIso8601String().split('T').first;

                              if (entry == null) {
                                final response = await _transactionApi.createTransaction(
                                  type: apiType,
                                  amount: amountValue,
                                  categoryId: categoryId,
                                  date: dateValue,
                                  note: combinedNote,
                                );

                                final responseId = response['id'];
                                if (responseId is! int) {
                                  throw const TransactionApiException('API không trả về ID giao dịch.');
                                }
                                savedTransactionId = responseId;
                              } else {
                                final id = entry.id;
                                if (id == null) {
                                  throw const TransactionApiException('Giao dịch chưa có ID trên máy chủ.');
                                }

                                await _transactionApi.updateTransaction(id, {
                                  'amount': amountValue,
                                  'categoryId': categoryId,
                                  'date': dateValue,
                                  'note': combinedNote,
                                });
                              }

                              if (!context.mounted) return;
                              Navigator.pop(context, true);
                            } on TransactionApiException catch (error) {
                              if (!context.mounted) return;
                              refresh(() => isSaving = false);
                              _snack(error.message);
                            }
                          },
                    child: const Text('Lưu giao dịch'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved == true && mounted) {
      final parsedAmount = parseAmount(amount.text)!;
      setState(() {
        if (entry == null) {
          entries.add(
            MoneyEntry(
              id: savedTransactionId,
              title: title.text.trim(),
              amount: parsedAmount,
              category: category!,
              type: type,
              date: date,
              note: note.text.trim(),
            ),
          );
        } else {
          entry.title = title.text.trim();
          entry.amount = parsedAmount;
          entry.category = category!;
          entry.type = type;
          entry.date = date;
          entry.note = note.text.trim();
        }
      });
    }
  }

  IconData _icon(String name) => switch (name) {
    'Ăn uống' => Icons.restaurant,
    'Di chuyển' => Icons.directions_bus,
    'Mua sắm' => Icons.shopping_bag,
    'Hóa đơn' => Icons.receipt,
    'Lương' => Icons.payments,
    _ => Icons.more_horiz,
  };
  void _snack(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
}

class _EditMonthlyBudgetDialog extends StatefulWidget {
  const _EditMonthlyBudgetDialog({
    required this.initialValue,
    required this.currency,
  });

  final double initialValue;
  final String currency;

  @override
  State<_EditMonthlyBudgetDialog> createState() =>
      _EditMonthlyBudgetDialogState();
}

class _EditMonthlyBudgetDialogState extends State<_EditMonthlyBudgetDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialValue.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Hạn mức tháng'),
      content: TextField(
        controller: _controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: 'Số tiền (${widget.currency})'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () {
            final value = double.tryParse(
              _controller.text.replaceAll('.', '').replaceAll(',', ''),
            );
            if (value != null && value.isFinite && value > 0) {
              Navigator.pop(context, value);
            }
          },
          child: const Text('Lưu hạn mức'),
        ),
      ],
    );
  }
}
