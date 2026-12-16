import 'package:material_ui/material_ui.dart';

import '../../../core/network/session_manager.dart';
import '../data/budget_models.dart';

class BudgetColors {
  BudgetColors._();

  static const Color ink = Color(0xFF15243B);
  static const Color primary = Color(0xFF3659E3);
  static const Color mint = Color(0xFFEDF1FF);
  static const Color canvas = Color(0xFFF5F7FB);
  static const Color muted = Color(0xFF68778D);
  static const Color line = Color(0xFFEBEFF5);

  static const Color safe = Color(0xFF1B9F83);
  static const Color safeLight = Color(0xFFEAF8F4);
  static const Color safeBorder = Color(0xFFC7EFE4);

  static const Color warning = Color(0xFFD97706);
  static const Color warningLight = Color(0xFFFEF3C7);
  static const Color warningBorder = Color(0xFFFDE68A);

  static const Color danger = Color(0xFFDC2626);
  static const Color dangerLight = Color(0xFFFEF2F2);
  static const Color dangerBorder = Color(0xFFFECACA);
}

class BudgetStyles {
  BudgetStyles._();

  static Color statusColor(BudgetWarningStatus status) => switch (status) {
    BudgetWarningStatus.safe => BudgetColors.safe,
    BudgetWarningStatus.nearLimit => BudgetColors.warning,
    BudgetWarningStatus.exceeded => BudgetColors.danger,
  };

  static Color statusBackground(BudgetWarningStatus status) => switch (status) {
    BudgetWarningStatus.safe => BudgetColors.safeLight,
    BudgetWarningStatus.nearLimit => BudgetColors.warningLight,
    BudgetWarningStatus.exceeded => BudgetColors.dangerLight,
  };

  static Color statusBorder(BudgetWarningStatus status) => switch (status) {
    BudgetWarningStatus.safe => BudgetColors.safeBorder,
    BudgetWarningStatus.nearLimit => BudgetColors.warningBorder,
    BudgetWarningStatus.exceeded => BudgetColors.dangerBorder,
  };

  static IconData statusIcon(BudgetWarningStatus status) => switch (status) {
    BudgetWarningStatus.safe => Icons.check_circle_outline_rounded,
    BudgetWarningStatus.nearLimit => Icons.warning_amber_rounded,
    BudgetWarningStatus.exceeded => Icons.error_outline_rounded,
  };

  static String formatMonthKey(DateTime month) {
    final mm = month.month.toString().padLeft(2, '0');
    return '${month.year}-$mm';
  }

  static String formatMonthLabel(DateTime month) {
    return 'Tháng ${month.month}, ${month.year}';
  }

  static String formatMoney(double amount) {
    return SessionManager.instance.formatMoney(amount);
  }

  static String formatPercentage(double percentage) {
    if (percentage == percentage.roundToDouble()) {
      return '${percentage.round()}%';
    }
    return '${percentage.toStringAsFixed(1)}%';
  }
}
