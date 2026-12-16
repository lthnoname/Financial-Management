import 'package:material_ui/material_ui.dart';

import '../../../../core/network/category_api.dart';
import '../../../../core/network/session_manager.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../transactions/presentation/widgets/transaction_top_bar.dart';
import '../../data/category_models.dart';
import '../../logic/category_controller.dart';
import '../../logic/category_styles.dart';
import '../widgets/category_card.dart';
import '../widgets/category_empty_state.dart';
import '../widgets/category_filter_chips.dart';
import '../widgets/category_form_dialog.dart';
import '../widgets/category_heading_bar.dart';

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({
    super.key,
    this.controller,
    this.api,
    this.fullName,
    this.embedded = false,
    this.desktop = false,
    this.onOpenProfile,
    this.onCategoriesChanged,
  });

  final CategoryController? controller;
  final CategoryApi? api;
  final String? fullName;
  final bool embedded;
  final bool desktop;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onCategoriesChanged;

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  late final CategoryController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? CategoryController(api: widget.api);
    _controller.addListener(_onStateChanged);
    SessionManager.instance.addListener(_onStateChanged);
    _controller.loadCategories();
  }

  @override
  void dispose() {
    SessionManager.instance.removeListener(_onStateChanged);
    _controller.removeListener(_onStateChanged);
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _openLogin() {
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      (_) => false,
    );
  }

  Future<void> _openCreateDialog() async {
    final defaultType = _controller.filter == CategoryFilter.income
        ? CategoryType.income
        : CategoryType.expense;

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => CategoryFormDialog(
        defaultType: defaultType,
        onSubmit: (name, type) async {
          await _controller.createCategory(name: name, type: type);
        },
      ),
    );

    if (saved == true && mounted) {
      widget.onCategoriesChanged?.call();
      _showMessage('Đã thêm danh mục mới');
    }
  }

  Future<void> _openEditDialog(CategoryModel category) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => CategoryFormDialog(
        initialCategory: category,
        onSubmit: (name, _) async {
          await _controller.renameCategory(id: category.id, name: name);
        },
      ),
    );

    if (saved == true && mounted) {
      widget.onCategoriesChanged?.call();
      _showMessage('Đã cập nhật tên danh mục');
    }
  }

  Future<void> _toggleActive(CategoryModel category) async {
    final nextActive = !category.isActive;

    if (!nextActive) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Vô hiệu hóa danh mục?'),
          content: Text(
            'Danh mục "${category.name}" sẽ không thể chọn cho giao dịch hoặc ngân sách mới, nhưng dữ liệu lịch sử vẫn được giữ nguyên.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Vô hiệu hóa'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    await _applyActiveStatus(category, nextActive);
  }

  Future<void> _applyActiveStatus(
    CategoryModel category,
    bool nextActive,
  ) async {
    try {
      await _controller.toggleCategoryActive(
        id: category.id,
        isActive: nextActive,
      );
      if (!mounted) return;
      widget.onCategoriesChanged?.call();
      _showMessage(
        nextActive ? 'Đã mở lại danh mục' : 'Đã vô hiệu hóa danh mục',
      );
    } on CategoryApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _confirmAndDelete(CategoryModel category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Xóa danh mục?'),
        content: Text(
          'Bạn có chắc muốn xóa danh mục "${category.name}" không? Chỉ danh mục chưa có giao dịch hoặc ngân sách mới có thể xóa.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: CategoryColors.danger,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _controller.deleteCategory(category.id);
      if (!mounted) return;
      widget.onCategoriesChanged?.call();
      _showMessage('Đã xóa danh mục');
    } on CategoryApiException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 409 && category.isActive) {
        final shouldDisable = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text('Không thể xóa danh mục'),
            content: Text(error.message),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Đóng'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Vô hiệu hóa'),
              ),
            ],
          ),
        );
        if (shouldDisable == true && mounted) {
          await _applyActiveStatus(category, false);
        }
      } else {
        _showMessage(error.message);
      }
    }
  }

  void _handleCardAction(CategoryModel category, CategoryCardAction action) {
    switch (action) {
      case CategoryCardAction.edit:
        _openEditDialog(category);
      case CategoryCardAction.toggleActive:
        _toggleActive(category);
      case CategoryCardAction.delete:
        _confirmAndDelete(category);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) {
      return _buildBody(desktop: widget.desktop);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 1000;
        return Scaffold(
          backgroundColor: CategoryColors.canvas,
          body: Column(
            children: [
              TransactionTopBar(
                fullName: widget.fullName,
                desktop: isDesktop,
                title: 'Danh mục',
                onOpenProfile: widget.onOpenProfile,
              ),
              Expanded(
                child: SafeArea(
                  top: false,
                  child: RefreshIndicator(
                    onRefresh: _controller.loadCategories,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1460),
                          child: Padding(
                            padding: EdgeInsets.all(isDesktop ? 32 : 20),
                            child: _buildBody(desktop: isDesktop),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBody({required bool desktop}) {
    final visible = _controller.visibleCategories;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CategoryHeadingBar(desktop: desktop),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: CategoryColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Danh mục của bạn',
                          style: TextStyle(
                            color: CategoryColors.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${visible.length} danh mục thu chi',
                          style: const TextStyle(
                            color: CategoryColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tải lại',
                    onPressed: _controller.isLoading
                        ? null
                        : _controller.loadCategories,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      size: 18,
                      color: CategoryColors.muted,
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filledTonal(
                    tooltip: 'Thêm danh mục',
                    style: IconButton.styleFrom(
                      shape: const CircleBorder(),
                    ),
                    onPressed: _controller.isSubmitting
                        ? null
                        : _openCreateDialog,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              CategoryFilterChips(
                selectedFilter: _controller.filter,
                onFilterSelected: _controller.setFilter,
              ),
              const SizedBox(height: 20),
              if (_controller.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_controller.errorMessage != null)
                CategoryErrorState(
                  message: _controller.errorMessage!,
                  requiresAuth: _controller.requiresAuth,
                  onRetry: _controller.loadCategories,
                  onLogin: _openLogin,
                )
              else if (visible.isEmpty)
                const CategoryEmptyState()
              else
                LayoutBuilder(
                  builder: (context, box) {
                    final columns = box.maxWidth > 750
                        ? 3
                        : box.maxWidth > 400
                        ? 2
                        : 1;
                    final width =
                        (box.maxWidth - 14 * (columns - 1)) / columns;
                    return Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: visible
                          .map(
                            (category) => SizedBox(
                              width: width,
                              child: CategoryCard(
                                category: category,
                                onActionSelected: (action) =>
                                    _handleCardAction(category, action),
                              ),
                            ),
                          )
                          .toList(),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}
