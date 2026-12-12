import 'package:material_ui/material_ui.dart';

import '../../data/category_models.dart';
import '../../logic/category_styles.dart';

enum CategoryCardAction { edit, toggleActive, delete }

class CategoryCard extends StatelessWidget {
  const CategoryCard({
    super.key,
    required this.category,
    required this.onActionSelected,
  });

  final CategoryModel category;
  final ValueChanged<CategoryCardAction> onActionSelected;

  @override
  Widget build(BuildContext context) {
    final accentColor = CategoryVisuals.colorFor(category);
    final icon = CategoryVisuals.iconFor(category);
    final statusLabel = category.isActive ? 'Đang hoạt động' : 'Đã vô hiệu hóa';

    return Opacity(
      opacity: category.isActive ? 1.0 : 0.72,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: category.isActive
              ? CategoryColors.canvas
              : CategoryColors.inactiveBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: CategoryColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: accentColor,
                    size: 20,
                  ),
                ),
                const Spacer(),
                if (category.isSystem)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: CategoryColors.line),
                    ),
                    child: const Text(
                      'Mặc định',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: CategoryColors.muted,
                      ),
                    ),
                  )
                else
                  PopupMenuButton<CategoryCardAction>(
                    tooltip: 'Tùy chọn danh mục',
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.more_horiz,
                      size: 20,
                      color: CategoryColors.muted,
                    ),
                    onSelected: onActionSelected,
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: CategoryCardAction.edit,
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 18),
                            SizedBox(width: 10),
                            Text('Chỉnh sửa tên'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: CategoryCardAction.toggleActive,
                        child: Row(
                          children: [
                            Icon(
                              category.isActive
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              category.isActive ? 'Vô hiệu hóa' : 'Mở lại',
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: CategoryCardAction.delete,
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: CategoryColors.danger,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Xóa danh mục',
                              style: TextStyle(color: CategoryColors.danger),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              category.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: category.isActive
                    ? CategoryColors.ink
                    : CategoryColors.muted,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${category.type.label} · $statusLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: CategoryColors.muted,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
