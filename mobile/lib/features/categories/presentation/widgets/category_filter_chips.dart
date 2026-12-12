import 'package:material_ui/material_ui.dart';

import '../../data/category_models.dart';
import '../../logic/category_styles.dart';

class CategoryFilterChips extends StatelessWidget {
  const CategoryFilterChips({
    super.key,
    required this.selectedFilter,
    required this.onFilterSelected,
  });

  final CategoryFilter selectedFilter;
  final ValueChanged<CategoryFilter> onFilterSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: CategoryFilter.values.map((option) {
        final isSelected = selectedFilter == option;
        return ChoiceChip(
          label: Text(
            option.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? CategoryColors.primary : CategoryColors.ink,
            ),
          ),
          selected: isSelected,
          selectedColor: CategoryColors.mint,
          backgroundColor: CategoryColors.canvas,
          showCheckmark: false,
          side: BorderSide(
            color: isSelected
                ? CategoryColors.primary.withValues(alpha: 0.25)
                : CategoryColors.line,
          ),
          onSelected: (_) => onFilterSelected(option),
        );
      }).toList(),
    );
  }
}
