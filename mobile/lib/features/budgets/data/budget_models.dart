enum BudgetWarningStatus {
  safe,
  nearLimit,
  exceeded;

  String get apiValue => switch (this) {
    BudgetWarningStatus.safe => 'NORMAL',
    BudgetWarningStatus.nearLimit => 'NEAR_LIMIT',
    BudgetWarningStatus.exceeded => 'EXCEEDED',
  };

  String get label => switch (this) {
    BudgetWarningStatus.safe => 'Trong hạn mức',
    BudgetWarningStatus.nearLimit => 'Sắp vượt hạn mức',
    BudgetWarningStatus.exceeded => 'Vượt hạn mức',
  };

  String get shortLabel => switch (this) {
    BudgetWarningStatus.safe => 'An toàn',
    BudgetWarningStatus.nearLimit => 'Cảnh báo ≥80%',
    BudgetWarningStatus.exceeded => 'Vượt ≥100%',
  };

  static BudgetWarningStatus fromUsagePercentage(double usagePercentage) {
    if (usagePercentage >= 100) {
      return BudgetWarningStatus.exceeded;
    }
    if (usagePercentage >= 80) {
      return BudgetWarningStatus.nearLimit;
    }
    return BudgetWarningStatus.safe;
  }

  static BudgetWarningStatus fromApi(
    String? raw, {
    required double usagePercentage,
  }) {
    final normalized = raw?.trim().toUpperCase();
    return switch (normalized) {
      'EXCEEDED' || 'OVER_LIMIT' || 'OVER' => BudgetWarningStatus.exceeded,
      'NEAR_LIMIT' || 'WARNING' || 'ALMOST_EXCEEDED' =>
        BudgetWarningStatus.nearLimit,
      'SAFE' || 'NORMAL' || 'OK' => BudgetWarningStatus.safe,
      _ => fromUsagePercentage(usagePercentage),
    };
  }
}

enum BudgetStatusFilter {
  all,
  exceeded,
  nearLimit,
  safe;

  String get label => switch (this) {
    BudgetStatusFilter.all => 'Tất cả',
    BudgetStatusFilter.exceeded => 'Vượt mức',
    BudgetStatusFilter.nearLimit => 'Cảnh báo ≥80%',
    BudgetStatusFilter.safe => 'An toàn',
  };
}

class BudgetModel {
  const BudgetModel({
    required this.id,
    required this.month,
    required this.categoryId,
    required this.categoryName,
    required this.limitAmount,
    required this.spentAmount,
    required this.remainingAmount,
    required this.usagePercentage,
    required this.warningStatus,
  });

  final int id;
  final String month;
  final int categoryId;
  final String categoryName;
  final double limitAmount;
  final double spentAmount;
  final double remainingAmount;
  final double usagePercentage;
  final BudgetWarningStatus warningStatus;

  double get progressClamped => (usagePercentage / 100).clamp(0.0, 1.0);

  double get exceededAmount =>
      spentAmount > limitAmount ? spentAmount - limitAmount : 0.0;

  bool get isExceeded =>
      warningStatus == BudgetWarningStatus.exceeded || usagePercentage >= 100;

  bool get isNearLimit => warningStatus == BudgetWarningStatus.nearLimit;

  BudgetModel copyWith({
    int? id,
    String? month,
    int? categoryId,
    String? categoryName,
    double? limitAmount,
    double? spentAmount,
    double? remainingAmount,
    double? usagePercentage,
    BudgetWarningStatus? warningStatus,
  }) {
    final nextLimit = limitAmount ?? this.limitAmount;
    final nextSpent = spentAmount ?? this.spentAmount;
    final nextRemaining = remainingAmount ?? (nextLimit - nextSpent);
    final nextUsage = usagePercentage ??
        (nextLimit > 0 ? (nextSpent / nextLimit) * 100 : 0.0);
    final nextStatus =
        warningStatus ?? BudgetWarningStatus.fromUsagePercentage(nextUsage);

    return BudgetModel(
      id: id ?? this.id,
      month: month ?? this.month,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      limitAmount: nextLimit,
      spentAmount: nextSpent,
      remainingAmount: nextRemaining,
      usagePercentage: nextUsage,
      warningStatus: nextStatus,
    );
  }

  factory BudgetModel.fromJson(Map<String, dynamic> json) {
    final limitAmount = _readDouble(json['limitAmount']);
    final spentAmount = _readDouble(json['spentAmount']);
    final remainingAmount = json['remainingAmount'] != null
        ? _readDouble(json['remainingAmount'])
        : (limitAmount - spentAmount);
    final usagePercentage = json['usagePercentage'] != null
        ? _readDouble(json['usagePercentage'])
        : (limitAmount > 0 ? (spentAmount / limitAmount) * 100 : 0.0);

    return BudgetModel(
      id: (json['id'] as num).toInt(),
      month: (json['month'] as String?)?.trim() ?? '',
      categoryId: (json['categoryId'] as num).toInt(),
      categoryName: (json['categoryName'] as String?)?.trim() ?? 'Khác',
      limitAmount: limitAmount,
      spentAmount: spentAmount,
      remainingAmount: remainingAmount,
      usagePercentage: usagePercentage,
      warningStatus: BudgetWarningStatus.fromApi(
        json['warningStatus'] as String?,
        usagePercentage: usagePercentage,
      ),
    );
  }

  static double _readDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }
}
