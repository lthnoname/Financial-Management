import 'package:material_ui/material_ui.dart';

import '../../logic/transaction_formatters.dart';

class TransactionHeadingBar extends StatelessWidget {
  const TransactionHeadingBar({
    super.key,
    required this.selectedMonth,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onAddPressed,
    this.desktop = false,
  });

  final DateTime selectedMonth;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onAddPressed;
  final bool desktop;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Giao dịch',
                    style: TextStyle(
                      fontSize: desktop ? 28 : 24,
                      fontWeight: FontWeight.w800,
                      color: TransactionColors.ink,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Mỗi khoản thu chi đều được ghi nhớ.',
                    style: TextStyle(
                      color: TransactionColors.muted,
                      height: 1.5,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            if (desktop) _buildAddButton(compact: false),
          ],
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: TransactionColors.line),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Tháng trước',
                    onPressed: onPreviousMonth,
                    icon: const Icon(Icons.chevron_left, size: 19),
                  ),
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: TransactionColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    TransactionFormatters.formatMonthYear(selectedMonth),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: TransactionColors.ink,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tháng sau',
                    onPressed: onNextMonth,
                    icon: const Icon(Icons.chevron_right, size: 19),
                  ),
                ],
              ),
            ),
            if (!desktop) _buildAddButton(compact: true),
          ],
        ),
      ],
    );
  }

  Widget _buildAddButton({required bool compact}) => FilledButton.icon(
    onPressed: onAddPressed,
    icon: const Icon(Icons.add, size: 18),
    label: Text(compact ? 'Thêm' : 'Thêm giao dịch'),
  );
}
