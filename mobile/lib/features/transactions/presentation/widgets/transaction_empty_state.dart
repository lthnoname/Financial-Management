import 'package:material_ui/material_ui.dart';

import '../../logic/transaction_formatters.dart';

class TransactionEmptyState extends StatelessWidget {
  const TransactionEmptyState({
    super.key,
    this.isFiltered = false,
    this.searchQuery,
    this.filterLabel,
    this.selectedMonth,
    this.onAddTransaction,
    this.onResetFilters,
  });

  final bool isFiltered;
  final String? searchQuery;
  final String? filterLabel;
  final DateTime? selectedMonth;
  final VoidCallback? onAddTransaction;
  final VoidCallback? onResetFilters;

  @override
  Widget build(BuildContext context) {
    final trimmedQuery = searchQuery?.trim() ?? '';
    final monthText = selectedMonth != null
        ? TransactionFormatters.formatMonthYear(selectedMonth!)
        : 'tháng này';

    final icon = isFiltered
        ? Icons.search_off_rounded
        : Icons.receipt_long_outlined;
    final title = isFiltered
        ? 'Không tìm thấy giao dịch phù hợp'
        : 'Chưa có giao dịch';
    final subtitle = _buildSubtitle(
      trimmedQuery: trimmedQuery,
      monthText: monthText,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _EmptyStateEmblem(
              icon: icon,
              accentColor: isFiltered
                  ? TransactionColors.muted
                  : TransactionColors.primary,
              outerColor: isFiltered
                  ? TransactionColors.canvas
                  : TransactionColors.mint,
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: TransactionColors.ink,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: TransactionColors.muted,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
            ),
            if ((isFiltered && onResetFilters != null) ||
                onAddTransaction != null) ...[
              const SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  if (isFiltered && onResetFilters != null)
                    OutlinedButton.icon(
                      onPressed: onResetFilters,
                      icon: const Icon(Icons.filter_alt_off_outlined, size: 17),
                      label: const Text('Xóa bộ lọc'),
                    ),
                  if (!isFiltered && onAddTransaction != null)
                    FilledButton.icon(
                      onPressed: onAddTransaction,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Thêm giao dịch đầu tiên'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _buildSubtitle({
    required String trimmedQuery,
    required String monthText,
  }) {
    if (!isFiltered) {
      return 'Bạn chưa ghi nhận khoản thu chi nào trong $monthText. Thêm khoản thu chi đầu tiên để bắt đầu theo dõi.';
    }
    if (trimmedQuery.isNotEmpty) {
      final scope = filterLabel != null ? ' trong mục $filterLabel' : '';
      return 'Không có giao dịch nào khớp với "$trimmedQuery"$scope. Thử đổi từ khóa hoặc xóa bộ lọc.';
    }
    if (filterLabel != null) {
      return 'Chưa có giao dịch thuộc mục $filterLabel trong $monthText.';
    }
    return 'Thử thay đổi bộ lọc để xem các giao dịch khác trong $monthText.';
  }
}

class _EmptyStateEmblem extends StatelessWidget {
  const _EmptyStateEmblem({
    required this.icon,
    required this.accentColor,
    required this.outerColor,
  });

  final IconData icon;
  final Color accentColor;
  final Color outerColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(color: outerColor, shape: BoxShape.circle),
      child: Center(
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: accentColor.withValues(alpha: 0.18)),
          ),
          child: Icon(icon, color: accentColor, size: 26),
        ),
      ),
    );
  }
}

class TransactionErrorState extends StatelessWidget {
  const TransactionErrorState({
    super.key,
    required this.message,
    required this.requiresAuth,
    required this.onRetry,
    this.onLogin,
  });

  final String message;
  final bool requiresAuth;
  final VoidCallback onRetry;
  final VoidCallback? onLogin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
      child: Center(
        child: Column(
          children: [
            Icon(
              requiresAuth
                  ? Icons.lock_outline_rounded
                  : Icons.cloud_off_outlined,
              color: TransactionColors.muted,
              size: 36,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: TransactionColors.ink,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (requiresAuth && onLogin != null)
                  FilledButton(
                    onPressed: onLogin,
                    child: const Text('Đăng nhập'),
                  ),
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Thử lại'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
