import 'package:material_ui/material_ui.dart';

import '../../logic/budget_styles.dart';

class BudgetHeadingBar extends StatelessWidget {
  const BudgetHeadingBar({
    super.key,
    required this.desktop,
    required this.selectedMonth,
    required this.isBusy,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onCreateBudget,
  });

  final bool desktop;
  final DateTime selectedMonth;
  final bool isBusy;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onCreateBudget;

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
                    'Ngân sách',
                    style: TextStyle(
                      fontSize: desktop ? 28 : 24,
                      fontWeight: FontWeight.w800,
                      color: BudgetColors.ink,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Thiết lập hạn mức chi tiêu theo danh mục và theo dõi cảnh báo 80% / 100%.',
                    style: TextStyle(
                      color: BudgetColors.muted,
                      height: 1.5,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            if (desktop) ...[
              const SizedBox(width: 16),
              FilledButton.icon(
                onPressed: isBusy ? null : onCreateBudget,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Thêm ngân sách'),
              ),
            ],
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
                border: Border.all(color: BudgetColors.line),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Tháng trước',
                    onPressed: isBusy ? null : onPreviousMonth,
                    icon: const Icon(Icons.chevron_left, size: 19),
                  ),
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: BudgetColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    BudgetStyles.formatMonthLabel(selectedMonth),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: BudgetColors.ink,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tháng sau',
                    onPressed: isBusy ? null : onNextMonth,
                    icon: const Icon(Icons.chevron_right, size: 19),
                  ),
                ],
              ),
            ),
            if (!desktop)
              FilledButton.icon(
                onPressed: isBusy ? null : onCreateBudget,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Thêm ngân sách'),
              ),
          ],
        ),
      ],
    );
  }
}
