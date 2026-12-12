enum CategoryType {
  expense,
  income;

  String get apiValue => this == CategoryType.income ? 'INCOME' : 'EXPENSE';

  String get label => this == CategoryType.income ? 'Thu nhập' : 'Chi tiêu';

  static CategoryType fromApi(String? value) {
    return value?.toUpperCase() == 'INCOME'
        ? CategoryType.income
        : CategoryType.expense;
  }
}

enum CategoryFilter {
  all,
  expense,
  income;

  String get label => switch (this) {
    CategoryFilter.all => 'Tất cả',
    CategoryFilter.expense => 'Chi tiêu',
    CategoryFilter.income => 'Thu nhập',
  };
}

class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    required this.type,
    required this.isSystem,
    required this.isActive,
  });

  final int id;
  final String name;
  final CategoryType type;
  final bool isSystem;
  final bool isActive;

  bool get isPersonal => !isSystem;

  CategoryModel copyWith({
    int? id,
    String? name,
    CategoryType? type,
    bool? isSystem,
    bool? isActive,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      isSystem: isSystem ?? this.isSystem,
      isActive: isActive ?? this.isActive,
    );
  }

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String?)?.trim() ?? 'Khác',
      type: CategoryType.fromApi(json['type'] as String?),
      isSystem: json['isSystem'] == true,
      isActive: json['isActive'] != false,
    );
  }
}
