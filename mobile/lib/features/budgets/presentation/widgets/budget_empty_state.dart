import 'package:material_ui/material_ui.dart';

import '../../data/budget_models.dart';
import '../../logic/budget_styles.dart';

class BudgetEmptyState extends StatelessWidget {
  const BudgetEmptyState({
    super.key,
    required this.isFiltered,
    required this.onCreateBudget,
    this.activeFilter = BudgetStatusFilter.all,
    this.selectedMonth,
    this.onResetFilter,
  });

  final bool isFiltered;
  final BudgetStatusFilter activeFilter;
  final DateTime? selectedMonth;
  final VoidCallback onCreateBudget;
  final VoidCallback? onResetFilter;

  @override
  Widget build(BuildContext context) {
    final config = _resolveCopy();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: config.outerColor,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: config.accentColor.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Icon(config.icon, color: config.accentColor, size: 26),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              config.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: BudgetColors.ink,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Text(
                config.subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: BudgetColors.muted,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (isFiltered && onResetFilter != null)
              OutlinedButton.icon(
                onPressed: onResetFilter,
                icon: const Icon(Icons.filter_alt_off_outlined, size: 17),
                label: const Text('Xem tất cả ngân sách'),
              )
            else
              FilledButton.icon(
                onPressed: onCreateBudget,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tạo ngân sách đầu tiên'),
              ),
          ],
        ),
      ),
    );
  }

  _BudgetEmptyVisual _resolveCopy() {
    if (!isFiltered) {
      final monthText = selectedMonth != null
          ? BudgetStyles.formatMonthLabel(selectedMonth!)
          : 'tháng này';
      return _BudgetEmptyVisual(
        icon: Icons.donut_large_rounded,
        accentColor: BudgetColors.primary,
        outerColor: BudgetColors.mint,
        title: 'Chưa có ngân sách trong tháng này',
        subtitle:
            'Bạn chưa thiết lập hạn mức cho $monthText. Đặt hạn mức theo từng danh mục chi tiêu để nhận cảnh báo sớm khi đạt 80% và 100%.',
      );
    }

    return switch (activeFilter) {
      BudgetStatusFilter.exceeded => const _BudgetEmptyVisual(
        icon: Icons.verified_outlined,
        accentColor: BudgetColors.safe,
        outerColor: BudgetColors.safeLight,
        title: 'Không có danh mục nào vượt hạn mức',
        subtitle:
            'Tuyệt vời! Tất cả ngân sách hiện tại đều chưa vượt quá 100% hạn mức.',
      ),
      BudgetStatusFilter.nearLimit => const _BudgetEmptyVisual(
        icon: Icons.check_circle_outline_rounded,
        accentColor: BudgetColors.safe,
        outerColor: BudgetColors.safeLight,
        title: 'Không có danh mục nào sắp vượt ngưỡng',
        subtitle:
            'Chưa có danh mục nào nằm trong vùng cảnh báo từ 80% đến dưới 100% hạn mức.',
      ),
      BudgetStatusFilter.safe => const _BudgetEmptyVisual(
        icon: Icons.warning_amber_rounded,
        accentColor: BudgetColors.warning,
        outerColor: BudgetColors.warningLight,
        title: 'Không có ngân sách nào ở mức an toàn',
        subtitle:
            'Các danh mục hiện tại đều đã chạm ngưỡng cảnh báo hoặc vượt hạn mức.',
      ),
      BudgetStatusFilter.all => const _BudgetEmptyVisual(
        icon: Icons.donut_large_rounded,
        accentColor: BudgetColors.muted,
        outerColor: BudgetColors.canvas,
        title: 'Không có ngân sách nào khớp bộ lọc',
        subtitle:
            'Thử chuyển sang trạng thái khác để xem toàn bộ ngân sách.',
      ),
    };
  }
}

class _BudgetEmptyVisual {
  const _BudgetEmptyVisual({
    required this.icon,
    required this.accentColor,
    required this.outerColor,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color accentColor;
  final Color outerColor;
  final String title;
  final String subtitle;
}

class BudgetErrorState extends StatelessWidget {
  const BudgetErrorState({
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
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 12),
      child: Center(
        child: Column(
          children: [
            Icon(
              requiresAuth
                  ? Icons.lock_outline_rounded
                  : Icons.cloud_off_outlined,
              color: BudgetColors.muted,
              size: 36,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: BudgetColors.ink,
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
