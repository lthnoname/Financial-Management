import 'package:material_ui/material_ui.dart';

import '../data/category_models.dart';

class CategoryColors {
  CategoryColors._();

  static const Color ink = Color(0xFF15243B);
  static const Color primary = Color(0xFF3659E3);
  static const Color mint = Color(0xFFEDF1FF);
  static const Color canvas = Color(0xFFF5F7FB);
  static const Color muted = Color(0xFF68778D);
  static const Color incomeGreen = Color(0xFF1B9F83);
  static const Color line = Color(0xFFEBEFF5);
  static const Color danger = Color(0xFFD94B4B);
  static const Color inactiveBg = Color(0xFFEEF1F6);
}

class _CategoryVisualRule {
  const _CategoryVisualRule({
    required this.keywords,
    required this.icon,
    this.color,
  });

  final List<String> keywords;
  final IconData icon;
  final Color? color;

  bool matches(String normalizedName) {
    return keywords.any(normalizedName.contains);
  }
}

class CategoryVisuals {
  CategoryVisuals._();

  static const Color _defaultExpenseColor = Color(0xFF68ABB1);

  static const List<_CategoryVisualRule> _rules = [
    _CategoryVisualRule(
      keywords: ['ăn', 'uống', 'food'],
      color: Color(0xFFE3A24B),
      icon: Icons.restaurant,
    ),
    _CategoryVisualRule(
      keywords: ['di chuyển', 'xăng', 'transport'],
      color: CategoryColors.primary,
      icon: Icons.directions_bus,
    ),
    _CategoryVisualRule(
      keywords: ['mua sắm', 'shop'],
      color: Color(0xFFAD81D6),
      icon: Icons.shopping_bag,
    ),
    _CategoryVisualRule(
      keywords: ['hóa đơn', 'bill', 'điện'],
      color: Color(0xFFDE827C),
      icon: Icons.receipt,
    ),
    _CategoryVisualRule(
      keywords: ['lương', 'thưởng', 'salary'],
      color: CategoryColors.incomeGreen,
      icon: Icons.payments,
    ),
    _CategoryVisualRule(
      keywords: ['học', 'sách'],
      icon: Icons.school_outlined,
    ),
    _CategoryVisualRule(
      keywords: ['sức khỏe', 'y tế'],
      icon: Icons.favorite_outline_rounded,
    ),
    _CategoryVisualRule(
      keywords: ['giải trí', 'phim'],
      icon: Icons.movie_outlined,
    ),
  ];

  static _CategoryVisualRule? _matchRule(CategoryModel category) {
    final normalized = category.name.trim().toLowerCase();
    for (final rule in _rules) {
      if (rule.matches(normalized)) {
        return rule;
      }
    }
    return null;
  }

  static Color colorFor(CategoryModel category) {
    if (!category.isActive) {
      return CategoryColors.muted;
    }

    final matchedColor = _matchRule(category)?.color;
    if (matchedColor != null) {
      return matchedColor;
    }

    return category.type == CategoryType.income
        ? CategoryColors.incomeGreen
        : _defaultExpenseColor;
  }

  static IconData iconFor(CategoryModel category) {
    final matchedIcon = _matchRule(category)?.icon;
    if (matchedIcon != null) {
      return matchedIcon;
    }

    return category.type == CategoryType.income
        ? Icons.south_west_rounded
        : Icons.more_horiz;
  }
}
