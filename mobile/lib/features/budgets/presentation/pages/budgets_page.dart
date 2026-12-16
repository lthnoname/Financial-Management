import 'package:material_ui/material_ui.dart';

import '../../../../core/network/budget_api.dart';
import '../../../../core/network/session_manager.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../transactions/presentation/widgets/transaction_top_bar.dart';
import '../../data/budget_models.dart';
import '../../logic/budget_controller.dart';
import '../../logic/budget_styles.dart';
import '../widgets/budget_card.dart';
import '../widgets/budget_empty_state.dart';
import '../widgets/budget_form_dialog.dart';
import '../widgets/budget_heading_bar.dart';
import '../widgets/budget_summary_card.dart';

class BudgetsPage extends StatefulWidget {
  const BudgetsPage({
    super.key,
    this.controller,
    this.api,
    this.initialMonth,
    this.fullName,
    this.embedded = false,
    this.desktop = false,
    this.onOpenProfile,
    this.onBudgetsChanged,
  });

  final BudgetController? controller;
  final BudgetApi? api;
  final DateTime? initialMonth;
  final String? fullName;
  final bool embedded;
  final bool desktop;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onBudgetsChanged;

  @override
  State<BudgetsPage> createState() => _BudgetsPageState();
}

class _BudgetsPageState extends State<BudgetsPage> {
  late final BudgetController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller =
        widget.controller ??
        BudgetController(api: widget.api, initialMonth: widget.initialMonth);
    _controller.addListener(_onStateChanged);
    SessionManager.instance.addListener(_onStateChanged);
    _controller.initialize();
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
    if (_controller.expenseCategories.isEmpty) {
      await _controller.loadCategories(silent: true);
    }
    if (!mounted) return;

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => BudgetFormDialog(
        month: _controller.selectedMonth,
        availableCategories: _controller.availableCategoriesForNewBudget,
        onSubmit: (categoryId, limitAmount) async {
          await _controller.createBudget(
            categoryId: categoryId,
            limitAmount: limitAmount,
          );
        },
      ),
    );

    if (saved == true && mounted) {
      widget.onBudgetsChanged?.call();
      _showMessage('Đã tạo ngân sách mới');
    }
  }

  Future<void> _openEditDialog(BudgetModel budget) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => BudgetFormDialog(
        month: _controller.selectedMonth,
        availableCategories: const [],
        initialBudget: budget,
        onSubmit: (_, limitAmount) async {
          await _controller.updateBudget(
            id: budget.id,
            limitAmount: limitAmount,
          );
        },
      ),
    );

    if (saved == true && mounted) {
      widget.onBudgetsChanged?.call();
      _showMessage('Đã cập nhật hạn mức ngân sách');
    }
  }

  Future<void> _confirmAndDelete(BudgetModel budget) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Xóa ngân sách?'),
        content: Text(
          'Bạn có chắc muốn xóa hạn mức cho danh mục "${budget.categoryName}" trong ${BudgetStyles.formatMonthLabel(_controller.selectedMonth)} không?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: BudgetColors.danger,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _controller.deleteBudget(budget.id);
      if (!mounted) return;
      widget.onBudgetsChanged?.call();
      _showMessage('Đã xóa ngân sách');
    } on BudgetApiException catch (error) {
      _showMessage(error.message);
    }
  }

  void _handleCardAction(BudgetModel budget, BudgetCardAction action) {
    switch (action) {
      case BudgetCardAction.edit:
        _openEditDialog(budget);
      case BudgetCardAction.delete:
        _confirmAndDelete(budget);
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
          backgroundColor: BudgetColors.canvas,
          body: Column(
            children: [
              TransactionTopBar(
                fullName: widget.fullName,
                desktop: isDesktop,
                title: 'Ngân sách',
                onOpenProfile: widget.onOpenProfile,
              ),
              Expanded(
                child: SafeArea(
                  top: false,
                  child: RefreshIndicator(
                    onRefresh: _controller.initialize,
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
    final hasAlerts =
        !_controller.isLoading &&
        _controller.errorMessage == null &&
        (_controller.exceededCount > 0 || _controller.nearLimitCount > 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BudgetHeadingBar(
          desktop: desktop,
          selectedMonth: _controller.selectedMonth,
          isBusy: _controller.isLoading || _controller.isSubmitting,
          onPreviousMonth: () => _controller.shiftMonth(-1),
          onNextMonth: () => _controller.shiftMonth(1),
          onCreateBudget: _openCreateDialog,
        ),
        const SizedBox(height: 24),
        if (hasAlerts) ...[
          _buildWarningBanner(),
          const SizedBox(height: 20),
        ],
        LayoutBuilder(
          builder: (context, box) {
            final summary = BudgetSummaryCard(
              totalLimit: _controller.totalLimit,
              totalSpent: _controller.totalSpent,
              totalRemaining: _controller.totalRemaining,
              overallUsagePercentage: _controller.overallUsagePercentage,
              overallStatus: _controller.overallWarningStatus,
              budgetCount: _controller.budgets.length,
              nearLimitCount: _controller.nearLimitCount,
              exceededCount: _controller.exceededCount,
              safeCount: _controller.safeCount,
            );
            final listPanel = _buildBudgetListPanel();

            if (box.maxWidth > 760) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 340, child: summary),
                  const SizedBox(width: 22),
                  Expanded(child: listPanel),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [summary, const SizedBox(height: 20), listPanel],
            );
          },
        ),
      ],
    );
  }

  Widget _buildWarningBanner() {
    final hasExceeded = _controller.exceededCount > 0;
    final bannerColor =
        hasExceeded ? BudgetColors.danger : BudgetColors.warning;
    final bannerBg =
        hasExceeded ? BudgetColors.dangerLight : BudgetColors.warningLight;
    final bannerBorder =
        hasExceeded ? BudgetColors.dangerBorder : BudgetColors.warningBorder;

    final parts = <String>[];
    if (_controller.exceededCount > 0) {
      parts.add('${_controller.exceededCount} danh mục đã vượt hạn mức (≥100%)');
    }
    if (_controller.nearLimitCount > 0) {
      parts.add('${_controller.nearLimitCount} danh mục sắp vượt ngưỡng (≥80%)');
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: bannerBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: bannerBorder),
      ),
      child: Row(
        children: [
          Icon(
            hasExceeded
                ? Icons.error_outline_rounded
                : Icons.warning_amber_rounded,
            color: bannerColor,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Cảnh báo chi tiêu: ${parts.join(' và ')}.',
              style: TextStyle(
                color: bannerColor,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetListPanel() {
    final visible = _controller.visibleBudgets;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: BudgetColors.line),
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
                      'Hạn mức theo danh mục',
                      style: TextStyle(
                        color: BudgetColors.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${visible.length} ngân sách đang hiển thị · Vạch dọc trên thanh biểu thị mốc 80%',
                      style: const TextStyle(
                        color: BudgetColors.muted,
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
                    : _controller.initialize,
                icon: const Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: BudgetColors.muted,
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                tooltip: 'Tạo ngân sách',
                style: IconButton.styleFrom(shape: const CircleBorder()),
                onPressed: _controller.isSubmitting ? null : _openCreateDialog,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildFilterChips(),
          const SizedBox(height: 20),
          if (_controller.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_controller.errorMessage != null)
            BudgetErrorState(
              message: _controller.errorMessage!,
              requiresAuth: _controller.requiresAuth,
              onRetry: _controller.initialize,
              onLogin: _openLogin,
            )
          else if (visible.isEmpty)
            BudgetEmptyState(
              isFiltered: _controller.filter != BudgetStatusFilter.all,
              activeFilter: _controller.filter,
              selectedMonth: _controller.selectedMonth,
              onCreateBudget: _openCreateDialog,
              onResetFilter: () =>
                  _controller.setFilter(BudgetStatusFilter.all),
            )
          else
            Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  BudgetCard(
                    budget: visible[i],
                    onActionSelected: (action) =>
                        _handleCardAction(visible[i], action),
                  ),
                  if (i < visible.length - 1) const SizedBox(height: 14),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: BudgetStatusFilter.values.map((option) {
        final isSelected = _controller.filter == option;
        final count = _controller.countFor(option);

        return ChoiceChip(
          label: Text(
            '${option.label} ($count)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? BudgetColors.primary : BudgetColors.ink,
            ),
          ),
          selected: isSelected,
          selectedColor: BudgetColors.mint,
          backgroundColor: BudgetColors.canvas,
          showCheckmark: false,
          side: BorderSide(
            color: isSelected
                ? BudgetColors.primary.withValues(alpha: 0.25)
                : BudgetColors.line,
          ),
          onSelected: (_) => _controller.setFilter(option),
        );
      }).toList(),
    );
  }
}
