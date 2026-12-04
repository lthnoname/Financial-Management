import 'package:material_ui/material_ui.dart';

import '../../data/transaction_models.dart';
import '../../logic/transaction_formatters.dart';

class TransactionListItem extends StatelessWidget {
  const TransactionListItem({
    super.key,
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  final TransactionItem item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final categoryColor = TransactionFormatters.categoryColor(item.categoryName);
    final categoryIcon = TransactionFormatters.categoryIcon(item.categoryName);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 3),
          child: Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: categoryColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  categoryIcon,
                  color: categoryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.displayTitle,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: TransactionColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${item.categoryName} · ${TransactionFormatters.formatDayMonth(item.date)}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: TransactionColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${item.isIncome ? '+' : '−'}${TransactionFormatters.formatMoney(item.amount)}',
                style: TextStyle(
                  color: item.isIncome
                      ? TransactionColors.incomeGreen
                      : TransactionColors.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              SizedBox(
                width: 30,
                child: PopupMenuButton<String>(
                  tooltip: 'Tùy chọn',
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.more_horiz,
                    size: 18,
                    color: TransactionColors.muted,
                  ),
                  onSelected: (value) {
                    if (value == 'edit') {
                      onEdit();
                    } else if (value == 'delete') {
                      onDelete();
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
  }
}
