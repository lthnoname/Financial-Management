import 'package:material_ui/material_ui.dart';

import '../../../core/network/session_manager.dart';

class TransactionColors {
  TransactionColors._();

  static const Color ink = Color(0xFF15243B);
  static const Color primary = Color(0xFF3659E3);
  static const Color primaryButton = Color(0xFF4B568A);
  static const Color mint = Color(0xFFEDF1FF);
  static const Color canvas = Color(0xFFF5F7FB);
  static const Color muted = Color(0xFF68778D);
  static const Color incomeGreen = Color(0xFF1B9F83);
  static const Color line = Color(0xFFEBEFF5);
  static const Color avatarBg = Color(0xFFFFE8CC);
  static const Color avatarText = Color(0xFFB77C30);
}

class TransactionFormatters {
  TransactionFormatters._();

  static String formatMoney(double amount) {
    return SessionManager.instance.formatMoney(amount);
  }

  static String formatDayMonth(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month';
  }

  static String formatFullDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  static String formatMonthYear(DateTime month) {
    return 'Tháng ${month.month}, ${month.year}';
  }

  static Color categoryColor(String categoryName) {
    final normalized = categoryName.trim().toLowerCase();
    if (normalized.contains('ăn') || normalized.contains('uống') || normalized.contains('food')) {
      return const Color(0xFFE3A24B);
    }
    if (normalized.contains('di chuyển') || normalized.contains('xăng') || normalized.contains('transport')) {
      return TransactionColors.primary;
    }
    if (normalized.contains('mua sắm') || normalized.contains('shop')) {
      return const Color(0xFFAD81D6);
    }
    if (normalized.contains('hóa đơn') || normalized.contains('bill') || normalized.contains('điện')) {
      return const Color(0xFFDE827C);
    }
    if (normalized.contains('lương') || normalized.contains('thưởng') || normalized.contains('salary')) {
      return TransactionColors.incomeGreen;
    }
    return const Color(0xFF68ABB1);
  }

  static IconData categoryIcon(String categoryName) {
    final normalized = categoryName.trim().toLowerCase();
    if (normalized.contains('ăn') || normalized.contains('uống') || normalized.contains('food')) {
      return Icons.restaurant;
    }
    if (normalized.contains('di chuyển') || normalized.contains('xăng') || normalized.contains('transport')) {
      return Icons.directions_bus;
    }
    if (normalized.contains('mua sắm') || normalized.contains('shop')) {
      return Icons.shopping_bag;
    }
    if (normalized.contains('hóa đơn') || normalized.contains('bill') || normalized.contains('điện')) {
      return Icons.receipt;
    }
    if (normalized.contains('lương') || normalized.contains('thưởng') || normalized.contains('salary')) {
      return Icons.payments;
    }
    return Icons.more_horiz;
  }
}
