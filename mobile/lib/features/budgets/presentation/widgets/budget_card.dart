import 'package:material_ui/material_ui.dart';

import '../../../transactions/logic/transaction_formatters.dart';
import '../../data/budget_models.dart';
import '../../logic/budget_styles.dart';

enum BudgetCardAction { edit, delete }

class BudgetCard extends StatelessWidget {
  const BudgetCard({
    super.key,
    required this.budget,
    required this.onActionSelected,
  });

  final BudgetModel budget;
  final ValueChanged<BudgetCardAction> onActionSelected;

  @override
  Widget build(BuildContext context) {
    final statusColor = BudgetStyles.statusColor(budget.warningStatus);
    final statusBg = BudgetStyles.statusBackground(budget.warningStatus);
    final statusBorder = BudgetStyles.statusBorder(budget.warningStatus);
    final statusIcon = BudgetStyles.statusIcon(budget.warningStatus);

    final categoryColor = TransactionFormatters.categoryColor(
      budget.categoryName,
    );
    final categoryIcon = TransactionFormatters.categoryIcon(
      budget.categoryName,
    );

    final cardBorderColor = budget.warningStatus == BudgetWarningStatus.safe
        ? BudgetColors.line
        : statusBorder;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: BudgetColors.canvas,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: categoryColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(categoryIcon, color: categoryColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      budget.categoryName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: BudgetColors.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: statusBg,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: statusBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(statusIcon, size: 13, color: statusColor),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    budget.warningStatus.label,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: statusColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                BudgetStyles.formatPercentage(budget.usagePercentage),
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              PopupMenuButton<BudgetCardAction>(
                tooltip: 'Tùy chọn ngân sách',
                padding: EdgeInsets.zero,
                icon: const Icon(
                  Icons.more_horiz,
                  size: 20,
                  color: BudgetColors.muted,
                ),
                onSelected: onActionSelected,
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: BudgetCardAction.edit,
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 18),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Chỉnh sửa hạn mức',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: BudgetCardAction.delete,
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: BudgetColors.danger,
                        ),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Xóa ngân sách',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: BudgetColors.danger),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          _BudgetThresholdProgressBar(
            progress: budget.progressClamped,
            barColor: statusColor,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      fontSize: 12,
                      color: BudgetColors.muted,
                    ),
                    children: [
                      const TextSpan(text: 'Đã chi '),
                      TextSpan(
                        text: BudgetStyles.formatMoney(budget.spentAmount),
                        style: const TextStyle(
                          color: BudgetColors.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(
                        text:
                            ' / ${BudgetStyles.formatMoney(budget.limitAmount)}',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                budget.isExceeded
                    ? (budget.exceededAmount > 0
                          ? 'Vượt ${BudgetStyles.formatMoney(budget.exceededAmount)}'
                          : 'Đạt 100% hạn mức')
                    : 'Còn ${BudgetStyles.formatMoney(budget.remainingAmount < 0 ? 0 : budget.remainingAmount)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: budget.isExceeded
                      ? BudgetColors.danger
                      : budget.isNearLimit
                      ? BudgetColors.warning
                      : BudgetColors.safe,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Horizontal progress bar with a subtle 80% warning threshold marker.
class _BudgetThresholdProgressBar extends StatelessWidget {
  const _BudgetThresholdProgressBar({
    required this.progress,
    required this.barColor,
  });

  final double progress;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final markerLeft = (constraints.maxWidth * 0.8) - 1;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 10,
                backgroundColor: Colors.white,
                color: barColor,
              ),
            ),
            if (constraints.maxWidth > 40)
              Positioned(
                left: markerLeft,
                top: 0,
                bottom: 0,
                child: Tooltip(
                  message: 'Ngưỡng cảnh báo 80%',
                  child: Container(
                    width: 2,
                    color: BudgetColors.warning.withValues(alpha: 0.65),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
