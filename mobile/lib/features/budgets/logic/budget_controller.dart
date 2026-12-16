import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/network/budget_api.dart';
import '../../../core/network/session_manager.dart';
import '../../categories/data/category_models.dart';
import '../data/budget_models.dart';
import 'budget_styles.dart';

class BudgetController extends ChangeNotifier {
  factory BudgetController({
    BudgetApi? api,
    http.Client? httpClient,
    DateTime? initialMonth,
  }) {
    final ownedClient = api == null && httpClient == null ? http.Client() : null;
    final resolvedApi = api ?? BudgetApi(httpClient ?? ownedClient!);
    return BudgetController._(
      ownedClient,
      resolvedApi,
      initialMonth: initialMonth,
    );
  }

  BudgetController._(
    this._ownedClient,
    this._api, {
    DateTime? initialMonth,
  }) : _selectedMonth = DateTime(
         (initialMonth ?? DateTime.now()).year,
         (initialMonth ?? DateTime.now()).month,
       );

  final http.Client? _ownedClient;
  final BudgetApi _api;

  DateTime _selectedMonth;
  BudgetStatusFilter _filter = BudgetStatusFilter.all;
  List<BudgetModel> _budgets = const [];
  List<CategoryModel> _categories = const [];
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  bool _requiresAuth = false;
  bool _disposed = false;
  int _loadSeq = 0;

  DateTime get selectedMonth => _selectedMonth;
  String get monthKey => BudgetStyles.formatMonthKey(_selectedMonth);
  BudgetStatusFilter get filter => _filter;
  List<BudgetModel> get budgets => List.unmodifiable(_budgets);
  List<CategoryModel> get expenseCategories => _categories
      .where((c) => c.isActive && c.type == CategoryType.expense)
      .toList();

  List<CategoryModel> get availableCategoriesForNewBudget {
    final usedIds = _budgets.map((b) => b.categoryId).toSet();
    return expenseCategories
        .where((category) => !usedIds.contains(category.id))
        .toList();
  }

  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  bool get requiresAuth => _requiresAuth;

  List<BudgetModel> get visibleBudgets {
    final filtered = _budgets.where((item) {
      return switch (_filter) {
        BudgetStatusFilter.all => true,
        BudgetStatusFilter.exceeded =>
          item.warningStatus == BudgetWarningStatus.exceeded,
        BudgetStatusFilter.nearLimit =>
          item.warningStatus == BudgetWarningStatus.nearLimit,
        BudgetStatusFilter.safe =>
          item.warningStatus == BudgetWarningStatus.safe,
      };
    }).toList();

    // Sort highest usage first so critical alerts appear at the top.
    filtered.sort((a, b) => b.usagePercentage.compareTo(a.usagePercentage));
    return filtered;
  }

  int countFor(BudgetStatusFilter option) => switch (option) {
    BudgetStatusFilter.all => _budgets.length,
    BudgetStatusFilter.exceeded => exceededCount,
    BudgetStatusFilter.nearLimit => nearLimitCount,
    BudgetStatusFilter.safe => safeCount,
  };

  double get totalLimit =>
      _budgets.fold(0.0, (sum, item) => sum + item.limitAmount);

  double get totalSpent =>
      _budgets.fold(0.0, (sum, item) => sum + item.spentAmount);

  double get totalRemaining => totalLimit - totalSpent;

  double get overallUsagePercentage =>
      totalLimit > 0 ? (totalSpent / totalLimit) * 100 : 0.0;

  BudgetWarningStatus get overallWarningStatus =>
      BudgetWarningStatus.fromUsagePercentage(overallUsagePercentage);

  int get exceededCount => _budgets
      .where((item) => item.warningStatus == BudgetWarningStatus.exceeded)
      .length;

  int get nearLimitCount => _budgets
      .where((item) => item.warningStatus == BudgetWarningStatus.nearLimit)
      .length;

  int get safeCount => _budgets
      .where((item) => item.warningStatus == BudgetWarningStatus.safe)
      .length;

  bool _isUnauthorizedError(BudgetApiException error) {
    return error.statusCode == 401 || !SessionManager.instance.isAuthenticated;
  }

  Future<void> initialize() async {
    await Future.wait([loadCategories(silent: true), loadBudgets()]);
  }

  Future<void> loadBudgets() async {
    final requestSeq = ++_loadSeq;
    _isLoading = true;
    _errorMessage = null;
    _requiresAuth = false;
    _safeNotify();

    try {
      final rows = await _api.listBudgets(month: monthKey);
      if (requestSeq != _loadSeq) return;
      _budgets = rows.map(BudgetModel.fromJson).toList();
    } on BudgetApiException catch (error) {
      if (requestSeq != _loadSeq) return;
      _errorMessage = error.message;
      _requiresAuth = _isUnauthorizedError(error);
    } finally {
      if (requestSeq == _loadSeq) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<void> loadCategories({bool silent = false}) async {
    try {
      final rows = await _api.listCategories();
      _categories = rows.map(CategoryModel.fromJson).toList();
      _safeNotify();
    } on BudgetApiException {
      if (!silent) rethrow;
    }
  }

  Future<void> shiftMonth(int delta) async {
    _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + delta);
    _safeNotify();
    await loadBudgets();
  }

  Future<void> setMonth(DateTime nextMonth) async {
    final normalized = DateTime(nextMonth.year, nextMonth.month);
    if (normalized.year == _selectedMonth.year &&
        normalized.month == _selectedMonth.month) {
      return;
    }
    _selectedMonth = normalized;
    _safeNotify();
    await loadBudgets();
  }

  void setFilter(BudgetStatusFilter nextFilter) {
    if (_filter == nextFilter) return;
    _filter = nextFilter;
    _safeNotify();
  }

  Future<BudgetModel> createBudget({
    required int categoryId,
    required double limitAmount,
  }) async {
    if (!limitAmount.isFinite || limitAmount <= 0) {
      throw const BudgetApiException('Hạn mức ngân sách phải lớn hơn 0.');
    }

    _isSubmitting = true;
    _safeNotify();
    try {
      final json = await _api.createBudget(
        month: monthKey,
        categoryId: categoryId,
        limitAmount: limitAmount,
      );
      final created = BudgetModel.fromJson(json);
      await loadBudgets();
      return created;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  Future<BudgetModel> updateBudget({
    required int id,
    required double limitAmount,
  }) async {
    if (!limitAmount.isFinite || limitAmount <= 0) {
      throw const BudgetApiException('Hạn mức ngân sách phải lớn hơn 0.');
    }

    _isSubmitting = true;
    _safeNotify();
    try {
      final json = await _api.updateBudget(id, limitAmount: limitAmount);
      final updated = BudgetModel.fromJson(json);
      _budgets = _budgets
          .map((item) => item.id == updated.id ? updated : item)
          .toList();
      _safeNotify();
      return updated;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  Future<void> deleteBudget(int id) async {
    _isSubmitting = true;
    _safeNotify();
    try {
      await _api.deleteBudget(id);
      _budgets = _budgets.where((item) => item.id != id).toList();
      _safeNotify();
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ownedClient?.close();
    super.dispose();
  }
}
