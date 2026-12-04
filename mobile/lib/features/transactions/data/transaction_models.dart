enum TransactionType {
  expense,
  income;

  String get apiValue => this == TransactionType.income ? 'INCOME' : 'EXPENSE';

  String get label => this == TransactionType.income ? 'Thu nhập' : 'Chi tiêu';

  static TransactionType fromApi(String? value) {
    return value?.toUpperCase() == 'INCOME'
        ? TransactionType.income
        : TransactionType.expense;
  }
}

enum TransactionFilter {
  all,
  expense,
  income;

  String get label => switch (this) {
    TransactionFilter.all => 'Tất cả',
    TransactionFilter.expense => 'Chi tiêu',
    TransactionFilter.income => 'Thu nhập',
  };

  String? get apiType => switch (this) {
    TransactionFilter.all => null,
    TransactionFilter.expense => 'EXPENSE',
    TransactionFilter.income => 'INCOME',
  };
}

class CategoryItem {
  const CategoryItem({
    required this.id,
    required this.name,
    required this.type,
    required this.isSystem,
    required this.isActive,
  });

  final int id;
  final String name;
  final TransactionType type;
  final bool isSystem;
  final bool isActive;

  factory CategoryItem.fromJson(Map<String, dynamic> json) {
    return CategoryItem(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String?)?.trim() ?? 'Khác',
      type: TransactionType.fromApi(json['type'] as String?),
      isSystem: json['isSystem'] == true,
      isActive: json['isActive'] != false,
    );
  }
}

class TransactionItem {
  const TransactionItem({
    required this.id,
    required this.userId,
    required this.categoryId,
    required this.categoryName,
    required this.type,
    required this.amount,
    required this.date,
    required this.title,
    required this.note,
    this.createdAt,
  });

  final int id;
  final int userId;
  final int? categoryId;
  final String categoryName;
  final TransactionType type;
  final double amount;
  final DateTime date;
  final String title;
  final String note;
  final DateTime? createdAt;

  bool get isIncome => type == TransactionType.income;

  String get displayTitle =>
      title.trim().isNotEmpty ? title.trim() : categoryName;

  /// Khớp định dạng lưu `title — note` đang dùng chung trên Dashboard/main.
  static String encodeStoredNote(String title, String note) {
    final cleanTitle = title.trim();
    final cleanNote = note.trim();
    if (cleanTitle.isEmpty) return cleanNote;
    if (cleanNote.isEmpty) return cleanTitle;
    return '$cleanTitle — $cleanNote';
  }

  factory TransactionItem.fromJson(Map<String, dynamic> json) {
    final rawDate = json['date'] as String?;
    final parsedDate = rawDate != null ? DateTime.tryParse(rawDate) : null;
    final rawCreatedAt = json['createdAt'] as String?;
    final categoryName = (json['categoryName'] as String?)?.trim() ?? 'Khác';
    final storedNote = (json['note'] as String?) ?? '';
    final parts = storedNote.split(' — ');
    final parsedTitle = parts.first.trim().isEmpty
        ? categoryName
        : parts.first.trim();
    final parsedNote = parts.length > 1
        ? parts.skip(1).join(' — ').trim()
        : '';

    return TransactionItem(
      id: (json['id'] as num).toInt(),
      userId: (json['userId'] as num?)?.toInt() ?? 0,
      categoryId: (json['categoryId'] as num?)?.toInt(),
      categoryName: categoryName,
      type: TransactionType.fromApi(json['type'] as String?),
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      date: parsedDate ?? DateTime.now(),
      title: parsedTitle,
      note: parsedNote,
      createdAt: rawCreatedAt != null ? DateTime.tryParse(rawCreatedAt) : null,
    );
  }
}

class TransactionPage {
  const TransactionPage({
    required this.content,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
  });

  final List<TransactionItem> content;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;

  factory TransactionPage.fromJson(Map<String, dynamic> json) {
    final rawList = json['content'];
    final items = rawList is List
        ? rawList
            .whereType<Map<String, dynamic>>()
            .map(TransactionItem.fromJson)
            .toList()
        : <TransactionItem>[];

    return TransactionPage(
      content: items,
      page: (json['page'] as num?)?.toInt() ?? 0,
      size: (json['size'] as num?)?.toInt() ?? items.length,
      totalElements: (json['totalElements'] as num?)?.toInt() ?? items.length,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
    );
  }
}

String formatTransactionIsoDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}
