import 'package:material_ui/material_ui.dart';

import '../../../../core/network/session_manager.dart';
import '../../../../core/network/transaction_api.dart';
import '../../../../core/routing/app_routes.dart';
import '../../data/transaction_models.dart';
import '../../logic/transaction_controller.dart';
import '../../logic/transaction_formatters.dart';
import '../widgets/transaction_empty_state.dart';
import '../widgets/transaction_filter_bar.dart';
import '../widgets/transaction_heading_bar.dart';
import '../widgets/transaction_list_item.dart';
import '../widgets/transaction_top_bar.dart';
import 'add_transaction_page.dart';

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({
    super.key,
    this.controller,
    this.api,
    this.fullName,
    this.embedded = false,
    this.desktop = false,
    this.scrollController,
    this.onOpenProfile,
    this.onTransactionsChanged,
  });

  final TransactionController? controller;
  final TransactionApi? api;
  final String? fullName;

  /// `true` khi nhúng trong tab Giao dịch của DashboardScreen (không tạo Scaffold/TopBar trùng lặp).
  final bool embedded;
  final bool desktop;
  final ScrollController? scrollController;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onTransactionsChanged;

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  static const double _loadMoreThreshold = 200;

  late final TransactionController _controller;
  late final bool _ownsController;
  final _searchController = TextEditingController();
  ScrollController? _ownedScrollController;

  ScrollController? get _activeScrollController =>
      widget.scrollController ?? _ownedScrollController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? TransactionController(api: widget.api);
    _controller.addListener(_onStateChanged);
    SessionManager.instance.addListener(_onStateChanged);

    if (widget.scrollController == null && !widget.embedded) {
      _ownedScrollController = ScrollController();
    }
    _activeScrollController?.addListener(_onScroll);
    _controller.initialize();
  }

  @override
  void didUpdateWidget(covariant TransactionsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    _activeScrollController?.removeListener(_onScroll);
    _ownedScrollController?.dispose();
    SessionManager.instance.removeListener(_onStateChanged);
    _controller.removeListener(_onStateChanged);
    if (_ownsController) {
      _controller.dispose();
    }
    _searchController.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  void _onScroll() {
    final controller = _activeScrollController;
    if (controller == null || !controller.hasClients) return;
    final position = controller.position;
    if (position.pixels >= position.maxScrollExtent - _loadMoreThreshold) {
      _controller.loadMoreTransactions();
    }
  }

  Future<void> _openTransactionForm({TransactionItem? item}) async {
    final result = await Navigator.of(context).pushNamed(
      AppRoutes.addTransaction,
      arguments: AddTransactionArgs(
        initialTransaction: item,
        initialCategories: _controller.categories,
        api: widget.api,
      ),
    );

    if (result == true && mounted) {
      await _controller.initialize();
      widget.onTransactionsChanged?.call();
    }
  }

  Future<void> _confirmAndDelete(TransactionItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa giao dịch?'),
        content: Text(
          'Bạn có chắc muốn xóa giao dịch "${item.displayTitle}" (${TransactionFormatters.formatMoney(item.amount)}) không?',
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
      await _controller.deleteTransaction(item.id);
      widget.onTransactionsChanged?.call();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã xóa giao dịch')),
      );
    } on TransactionApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    }
  }

  void _openLogin() {
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      (_) => false,
    );
  }

  void _resetFilters() {
    _searchController.clear();
    _controller.setSearchQuery('');
    if (_controller.filter != TransactionFilter.all) {
      _controller.setFilter(TransactionFilter.all);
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
          backgroundColor: TransactionColors.canvas,
          body: Column(
            children: [
              TransactionTopBar(
                fullName: widget.fullName,
                desktop: isDesktop,
                onOpenProfile: widget.onOpenProfile,
              ),
              Expanded(
                child: SafeArea(
                  top: false,
                  child: RefreshIndicator(
                    onRefresh: _controller.initialize,
                    child: SingleChildScrollView(
                      controller: _activeScrollController,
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
    final visible = _controller.visibleTransactions;
    final hasSearch = _controller.searchQuery.trim().isNotEmpty;
    final countLabel = hasSearch || _controller.totalElements == 0
        ? '${visible.length} kết quả trong tháng đã chọn'
        : '${_controller.totalElements} kết quả trong tháng đã chọn';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TransactionHeadingBar(
          selectedMonth: _controller.selectedMonth,
          desktop: desktop,
          onPreviousMonth: () => _controller.shiftMonth(-1),
          onNextMonth: () => _controller.shiftMonth(1),
          onAddPressed: () => _openTransactionForm(),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: TransactionColors.line),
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
                          'Sổ giao dịch',
                          style: TextStyle(
                            color: TransactionColors.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          countLabel,
                          style: const TextStyle(
                            color: TransactionColors.muted,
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
                      color: TransactionColors.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              TransactionFilterBar(
                searchController: _searchController,
                selectedFilter: _controller.filter,
                onSearchChanged: _controller.setSearchQuery,
                onFilterSelected: _controller.setFilter,
              ),
              const SizedBox(height: 20),
              if (_controller.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_controller.errorMessage != null)
                TransactionErrorState(
                  message: _controller.errorMessage!,
                  requiresAuth: _controller.requiresAuth,
                  onRetry: _controller.initialize,
                  onLogin: _openLogin,
                )
              else if (visible.isEmpty)
                TransactionEmptyState(
                  isFiltered:
                      hasSearch || _controller.filter != TransactionFilter.all,
                  searchQuery: _controller.searchQuery,
                  filterLabel: _controller.filter == TransactionFilter.all
                      ? null
                      : _controller.filter.label,
                  selectedMonth: _controller.selectedMonth,
                  onAddTransaction: () => _openTransactionForm(),
                  onResetFilters: _resetFilters,
                )
              else ...[
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: visible.length,
                  itemBuilder: (_, index) {
                    final item = visible[index];
                    return TransactionListItem(
                      item: item,
                      onEdit: () => _openTransactionForm(item: item),
                      onDelete: () => _confirmAndDelete(item),
                    );
                  },
                ),
                if (_controller.isLoadingMore)
                  const Padding(
                    padding: EdgeInsets.only(top: 16, bottom: 4),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                    ),
                  )
                else if (_controller.hasMore)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Center(
                      child: TextButton(
                        onPressed: _controller.loadMoreTransactions,
                        child: const Text('Tải thêm giao dịch'),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
