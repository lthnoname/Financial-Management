import 'package:material_ui/material_ui.dart';

import '../../data/transaction_models.dart';
import '../../logic/transaction_formatters.dart';

class TransactionFilterBar extends StatelessWidget {
  const TransactionFilterBar({
    super.key,
    required this.searchController,
    required this.selectedFilter,
    required this.onSearchChanged,
    required this.onFilterSelected,
  });

  final TextEditingController searchController;
  final TransactionFilter selectedFilter;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<TransactionFilter> onFilterSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: searchController,
          onChanged: onSearchChanged,
          decoration: const InputDecoration(
            hintText: 'Tìm theo tên, danh mục hoặc ghi chú...',
            prefixIcon: Icon(
              Icons.search_rounded,
              color: TransactionColors.muted,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: TransactionFilter.values.map((filterOption) {
            final isSelected = selectedFilter == filterOption;
            return ChoiceChip(
              label: Text(
                filterOption.label,
                style: const TextStyle(fontSize: 12),
              ),
              selected: isSelected,
              selectedColor: TransactionColors.mint,
              showCheckmark: false,
              side: BorderSide(
                color: isSelected
                    ? TransactionColors.primary.withValues(alpha: 0.2)
                    : TransactionColors.line,
              ),
              onSelected: (_) => onFilterSelected(filterOption),
            );
          }).toList(),
        ),
      ],
    );
  }
}
