import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/network/category_api.dart';
import '../../../core/network/session_manager.dart';
import '../data/category_models.dart';

class CategoryController extends ChangeNotifier {
  factory CategoryController({
    CategoryApi? api,
    http.Client? httpClient,
  }) {
    final ownedClient = api == null && httpClient == null ? http.Client() : null;
    final resolvedApi = api ?? CategoryApi(httpClient ?? ownedClient!);
    return CategoryController._(ownedClient, resolvedApi);
  }

  CategoryController._(this._ownedClient, this._api);

  final http.Client? _ownedClient;
  final CategoryApi _api;

  List<CategoryModel> _categories = const [];
  CategoryFilter _filter = CategoryFilter.all;
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  bool _requiresAuth = false;
  bool _disposed = false;

  List<CategoryModel> get categories => List.unmodifiable(_categories);
  CategoryFilter get filter => _filter;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  bool get requiresAuth => _requiresAuth;

  List<CategoryModel> get visibleCategories {
    return _categories.where((item) {
      return switch (_filter) {
        CategoryFilter.all => true,
        CategoryFilter.expense => item.type == CategoryType.expense,
        CategoryFilter.income => item.type == CategoryType.income,
      };
    }).toList();
  }

  int countFor(CategoryFilter option) {
    return switch (option) {
      CategoryFilter.all => _categories.length,
      CategoryFilter.expense =>
        _categories.where((c) => c.type == CategoryType.expense).length,
      CategoryFilter.income =>
        _categories.where((c) => c.type == CategoryType.income).length,
    };
  }

  bool _isUnauthorizedError(CategoryApiException error) {
    return error.statusCode == 401 || !SessionManager.instance.isAuthenticated;
  }

  Future<void> loadCategories() async {
    _isLoading = true;
    _errorMessage = null;
    _requiresAuth = false;
    _safeNotify();

    try {
      final rows = await _api.listCategories();
      _categories = rows.map(CategoryModel.fromJson).toList();
    } on CategoryApiException catch (error) {
      _errorMessage = error.message;
      _requiresAuth = _isUnauthorizedError(error);
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  void setFilter(CategoryFilter nextFilter) {
    if (_filter == nextFilter) return;
    _filter = nextFilter;
    _safeNotify();
  }

  Future<CategoryModel> createCategory({
    required String name,
    required CategoryType type,
  }) async {
    final cleaned = name.trim();
    if (cleaned.isEmpty) {
      throw const CategoryApiException('Tên danh mục không được để trống.');
    }

    _isSubmitting = true;
    _safeNotify();
    try {
      final json = await _api.createCategory(
        name: cleaned,
        type: type.apiValue,
      );
      final created = CategoryModel.fromJson(json);
      await loadCategories();
      return created;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  Future<CategoryModel> renameCategory({
    required int id,
    required String name,
  }) async {
    final cleaned = name.trim();
    if (cleaned.isEmpty) {
      throw const CategoryApiException('Tên danh mục không được để trống.');
    }

    _isSubmitting = true;
    _safeNotify();
    try {
      final json = await _api.updateCategory(id, name: cleaned);
      final updated = CategoryModel.fromJson(json);
      _replaceCategory(updated);
      return updated;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  Future<CategoryModel> toggleCategoryActive({
    required int id,
    required bool isActive,
  }) async {
    _isSubmitting = true;
    _safeNotify();
    try {
      final json = await _api.updateCategory(id, isActive: isActive);
      final updated = CategoryModel.fromJson(json);
      _replaceCategory(updated);
      return updated;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  Future<void> deleteCategory(int id) async {
    _isSubmitting = true;
    _safeNotify();
    try {
      await _api.deleteCategory(id);
      _categories = _categories.where((item) => item.id != id).toList();
      _safeNotify();
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  void _replaceCategory(CategoryModel updated) {
    _categories = _categories
        .map((item) => item.id == updated.id ? updated : item)
        .toList();
    _safeNotify();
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
