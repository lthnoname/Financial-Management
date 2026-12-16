import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/budget_models.dart';
import '../../logic/budget_styles.dart';

class BudgetProgressRingPainter extends CustomPainter {
  const BudgetProgressRingPainter({
    required this.progress,
    required this.color,
    this.trackColor = BudgetColors.line,
  });

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = trackColor);
    if (progress > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * progress.clamp(0.0, 1.0),
        false,
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant BudgetProgressRingPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      color != oldDelegate.color ||
      trackColor != oldDelegate.trackColor;
}

class BudgetSummaryCard extends StatelessWidget {
  const BudgetSummaryCard({
    super.key,
    required this.totalLimit,
    required this.totalSpent,
    required this.totalRemaining,
    required this.overallUsagePercentage,
    required this.overallStatus,
    required this.budgetCount,
    required this.nearLimitCount,
    required this.exceededCount,
    required this.safeCount,
  });

  final double totalLimit;
  final double totalSpent;
  final double totalRemaining;
  final double overallUsagePercentage;
  final BudgetWarningStatus overallStatus;
  final int budgetCount;
  final int nearLimitCount;
  final int exceededCount;
  final int safeCount;

  @override
  Widget build(BuildContext context) {
    final ringColor = budgetCount == 0
        ? BudgetColors.primary
        : BudgetStyles.statusColor(overallStatus);
    final statusBg = BudgetStyles.statusBackground(overallStatus);
    final statusColor = BudgetStyles.statusColor(overallStatus);
    final statusBorder = BudgetStyles.statusBorder(overallStatus);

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
          const Text(
            'Tổng quan ngân sách',
            style: TextStyle(
              color: BudgetColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            budgetCount == 0
                ? 'Chưa có hạn mức nào trong tháng'
                : 'Tổng hợp $budgetCount danh mục đang theo dõi',
            style: const TextStyle(color: BudgetColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 24),
          Center(
            child: SizedBox(
              width: 164,
              height: 164,
              child: CustomPaint(
                painter: BudgetProgressRingPainter(
                  progress: totalLimit > 0
                      ? (totalSpent / totalLimit).clamp(0.0, 1.0)
                      : 0.0,
                  color: ringColor,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      BudgetStyles.formatPercentage(overallUsagePercentage),
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: budgetCount == 0
                            ? BudgetColors.ink
                            : ringColor,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'đã sử dụng',
                      style: TextStyle(
                        color: BudgetColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _metricRow(
            'Tổng đã chi',
            BudgetStyles.formatMoney(totalSpent),
            ringColor,
          ),
          const SizedBox(height: 12),
          _metricRow(
            'Tổng hạn mức',
            BudgetStyles.formatMoney(totalLimit),
            BudgetColors.primary,
          ),
          const SizedBox(height: 12),
          _metricRow(
            totalRemaining < 0 ? 'Tổng vượt mức' : 'Còn lại',
            BudgetStyles.formatMoney(totalRemaining.abs()),
            totalRemaining < 0 ? BudgetColors.danger : BudgetColors.safe,
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: budgetCount == 0 ? BudgetColors.canvas : statusBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: budgetCount == 0 ? BudgetColors.line : statusBorder,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  budgetCount == 0
                      ? Icons.info_outline_rounded
                      : BudgetStyles.statusIcon(overallStatus),
                  color: budgetCount == 0 ? BudgetColors.muted : statusColor,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _summaryBannerText(),
                    style: TextStyle(
                      color: budgetCount == 0
                          ? BudgetColors.muted
                          : statusColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (budgetCount > 0) ...[
            const SizedBox(height: 16),
            const Divider(color: BudgetColors.line, height: 1),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _statusCounterPill(
                  label: 'An toàn',
                  count: safeCount,
                  color: BudgetColors.safe,
                  bg: BudgetColors.safeLight,
                ),
                _statusCounterPill(
                  label: 'Cảnh báo',
                  count: nearLimitCount,
                  color: BudgetColors.warning,
                  bg: BudgetColors.warningLight,
                ),
                _statusCounterPill(
                  label: 'Vượt mức',
                  count: exceededCount,
                  color: BudgetColors.danger,
                  bg: BudgetColors.dangerLight,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _summaryBannerText() {
    if (budgetCount == 0) {
      return 'Hãy tạo ngân sách đầu tiên để bắt đầu theo dõi.';
    }
    if (totalRemaining < 0) {
      return 'Đã vượt tổng hạn mức ${BudgetStyles.formatMoney(totalRemaining.abs())}';
    }
    if (overallStatus == BudgetWarningStatus.exceeded) {
      return 'Đã chạm 100% tổng hạn mức tháng';
    }
    if (overallStatus == BudgetWarningStatus.nearLimit) {
      return 'Gần chạm ngưỡng — còn lại ${BudgetStyles.formatMoney(totalRemaining)}';
    }
    return 'Còn lại ${BudgetStyles.formatMoney(totalRemaining)} trong kế hoạch';
  }

  Widget _metricRow(String label, String value, Color dotColor) {
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(color: BudgetColors.muted, fontSize: 12),
        ),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(
            color: BudgetColors.ink,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _statusCounterPill({
    required String label,
    required int count,
    required Color color,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$label: $count',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
