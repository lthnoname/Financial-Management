import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/network/session_manager.dart';
import '../../../core/network/transaction_api.dart';
import '../data/transaction_models.dart';

class TransactionController extends ChangeNotifier {
  factory TransactionController({
    TransactionApi? api,
    http.Client? httpClient,
    DateTime? initialMonth,
    int pageSize = 20,
  }) {
    final ownedClient = api == null && httpClient == null ? http.Client() : null;
    final resolvedApi = api ?? TransactionApi(httpClient ?? ownedClient!);
    return TransactionController._(
      ownedClient,
      resolvedApi,
      initialMonth: initialMonth,
      pageSize: pageSize,
    );
  }

  TransactionController._(
    this._ownedClient,
    this._api, {
    DateTime? initialMonth,
    required this.pageSize,
  }) : _selectedMonth = DateTime(
         (initialMonth ?? DateTime.now()).year,
         (initialMonth ?? DateTime.now()).month,
       );

  final http.Client? _ownedClient;
  final TransactionApi _api;
  final int pageSize;

  DateTime _selectedMonth;
  TransactionFilter _filter = TransactionFilter.all;
  String _searchQuery = '';

  List<TransactionItem> _transactions = const [];
  List<CategoryItem> _categories = const [];
  int _currentPage = 0;
  int _totalPages = 1;
  int _totalElements = 0;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  bool _requiresAuth = false;
  bool _disposed = false;
  int _loadSeq = 0;

  DateTime get selectedMonth => _selectedMonth;
  TransactionFilter get filter => _filter;
  String get searchQuery => _searchQuery;
  List<TransactionItem> get transactions => List.unmodifiable(_transactions);
  List<CategoryItem> get categories => List.unmodifiable(_categories);
  int get currentPage => _currentPage;
  int get totalPages => _totalPages;
  int get totalElements => _totalElements;
  bool get hasMore => _currentPage + 1 < _totalPages;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  bool get requiresAuth => _requiresAuth;

  List<CategoryItem> activeCategoriesFor(TransactionType type) => _categories
      .where((category) => category.isActive && category.type == type)
      .toList();

  List<TransactionItem> get visibleTransactions {
    final query = _searchQuery.trim().toLowerCase();
    return _transactions.where((item) {
      final matchesFilter = switch (_filter) {
        TransactionFilter.all => true,
        TransactionFilter.expense => item.type == TransactionType.expense,
        TransactionFilter.income => item.type == TransactionType.income,
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      final haystack = '${item.displayTitle} ${item.categoryName} ${item.note}'
          .toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  DateTime get _monthStart =>
      DateTime(_selectedMonth.year, _selectedMonth.month, 1);

  DateTime get _monthEnd =>
      DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0);

  bool _isUnauthorizedError(TransactionApiException error) {
    return error.statusCode == 401 || !SessionManager.instance.isAuthenticated;
  }

  Future<void> initialize() async {
    await Future.wait([loadCategories(silent: true), loadTransactions()]);
  }

  Future<void> loadTransactions() async {
    final requestSeq = ++_loadSeq;
    _isLoading = true;
    _isLoadingMore = false;
    _errorMessage = null;
    _requiresAuth = false;
    _safeNotify();

    try {
      final json = await _api.listTransactions(
        from: _monthStart,
        to: _monthEnd,
        type: _filter.apiType,
        page: 0,
        size: pageSize,
      );
      if (requestSeq != _loadSeq) return;
      final page = TransactionPage.fromJson(json);
      _transactions = page.content;
      _currentPage = page.page;
      _totalPages = page.totalPages;
      _totalElements = page.totalElements;
    } on TransactionApiException catch (error) {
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

  Future<void> loadMoreTransactions() async {
    if (_isLoading || _isLoadingMore || !hasMore) return;

    _isLoadingMore = true;
    _safeNotify();

    try {
      final json = await _api.listTransactions(
        from: _monthStart,
        to: _monthEnd,
        type: _filter.apiType,
        page: _currentPage + 1,
        size: pageSize,
      );
      final page = TransactionPage.fromJson(json);
      final existingIds = _transactions.map((item) => item.id).toSet();
      final nextItems = page.content
          .where((item) => !existingIds.contains(item.id))
          .toList();

      _transactions = [..._transactions, ...nextItems];
      _currentPage = page.page;
      _totalPages = page.totalPages;
      _totalElements = page.totalElements;
    } on TransactionApiException {
      // Giữ nguyên dữ liệu đang có; người dùng có thể cuộn lại để thử tải tiếp.
    } finally {
      _isLoadingMore = false;
      _safeNotify();
    }
  }

  Future<void> loadCategories({bool silent = false}) async {
    try {
      final rows = await _api.listCategories();
      _categories = rows.map(CategoryItem.fromJson).toList();
      _safeNotify();
    } on TransactionApiException catch (error) {
      if (!silent) {
        _errorMessage = error.message;
        _requiresAuth = _isUnauthorizedError(error);
        _safeNotify();
      }
    }
  }

  Future<void> shiftMonth(int delta) async {
    _selectedMonth = DateTime(
      _selectedMonth.year,
      _selectedMonth.month + delta,
    );
    _safeNotify();
    await loadTransactions();
  }

  Future<void> setFilter(TransactionFilter nextFilter) async {
    if (_filter == nextFilter) return;
    _filter = nextFilter;
    _safeNotify();
    await loadTransactions();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _safeNotify();
  }

  Future<TransactionItem> createTransaction({
    required TransactionType type,
    required double amount,
    required int categoryId,
    required DateTime date,
    required String title,
    String note = '',
  }) async {
    _isSubmitting = true;
    _safeNotify();
    try {
      final storedNote = TransactionItem.encodeStoredNote(title, note);
      final json = await _api.createTransaction(
        type: type.apiValue,
        amount: amount,
        categoryId: categoryId,
        date: formatTransactionIsoDate(date),
        note: storedNote.isEmpty ? null : storedNote,
      );
      final created = TransactionItem.fromJson(json);
      await loadTransactions();
      return created;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  Future<TransactionItem> updateTransaction({
    required int id,
    required double amount,
    required int categoryId,
    required DateTime date,
    required String title,
    String note = '',
  }) async {
    _isSubmitting = true;
    _safeNotify();
    try {
      final storedNote = TransactionItem.encodeStoredNote(title, note);
      final json = await _api.updateTransaction(id, {
        'amount': amount,
        'categoryId': categoryId,
        'date': formatTransactionIsoDate(date),
        'note': storedNote,
      });
      final updated = TransactionItem.fromJson(json);
      await loadTransactions();
      return updated;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  Future<void> deleteTransaction(int id) async {
    _isSubmitting = true;
    _safeNotify();
    try {
      await _api.deleteTransaction(id);
      _transactions = _transactions.where((item) => item.id != id).toList();
      if (_totalElements > 0) _totalElements -= 1;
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
