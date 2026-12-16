import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/budget_api.dart';
import '../../../categories/data/category_models.dart';
import '../../data/budget_models.dart';
import '../../logic/budget_styles.dart';

class BudgetFormDialog extends StatefulWidget {
  const BudgetFormDialog({
    super.key,
    required this.month,
    required this.availableCategories,
    this.initialBudget,
    required this.onSubmit,
  });

  final DateTime month;
  final List<CategoryModel> availableCategories;
  final BudgetModel? initialBudget;
  final Future<void> Function(int categoryId, double limitAmount) onSubmit;

  bool get isEditing => initialBudget != null;

  @override
  State<BudgetFormDialog> createState() => _BudgetFormDialogState();
}

class _BudgetFormDialogState extends State<BudgetFormDialog> {
  static const List<double> _quickPresets = [
    1000000,
    2000000,
    3000000,
    5000000,
  ];
  static const double _maxLimitAmount = 9999999999999.99;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _limitController;
  int? _selectedCategoryId;
  bool _isSubmitting = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _limitController = TextEditingController(
      text: widget.initialBudget != null
          ? _formatInitialInput(widget.initialBudget!.limitAmount)
          : '',
    );
    _selectedCategoryId = widget.initialBudget?.categoryId ??
        (widget.availableCategories.isNotEmpty
            ? widget.availableCategories.first.id
            : null);
  }

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  String _formatInitialInput(double value) {
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
  }

  double? _parseAmount(String raw) {
    final trimmed = raw.trim().replaceAll(' ', '');
    if (trimmed.isEmpty) return null;

    final normalized = _normalizeNumericString(trimmed);
    final parsed = double.tryParse(normalized);
    if (parsed == null || !parsed.isFinite) return null;
    return parsed;
  }

  String _normalizeNumericString(String value) {
    final hasDot = value.contains('.');
    final hasComma = value.contains(',');

    if (hasDot && hasComma) {
      // Whichever separator appears last is the decimal point.
      if (value.lastIndexOf(',') > value.lastIndexOf('.')) {
        return value.replaceAll('.', '').replaceAll(',', '.');
      }
      return value.replaceAll(',', '');
    }

    if (hasComma) {
      final parts = value.split(',');
      if (parts.length == 2 && parts[1].length <= 2) {
        return '${parts[0]}.${parts[1]}';
      }
      return value.replaceAll(',', '');
    }

    if (hasDot) {
      final parts = value.split('.');
      if (parts.length == 2 && parts[1].length <= 2) {
        return value;
      }
      return value.replaceAll('.', '');
    }

    return value;
  }

  bool _hasAtMostTwoDecimals(String raw) {
    final normalized = _normalizeNumericString(raw.trim().replaceAll(' ', ''));
    final dotIndex = normalized.indexOf('.');
    if (dotIndex < 0) return true;
    return normalized.length - dotIndex - 1 <= 2;
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    final categoryId = _selectedCategoryId;
    if (categoryId == null) {
      setState(() {
        _submitError = 'Vui lòng chọn danh mục chi tiêu.';
      });
      return;
    }

    final amount = _parseAmount(_limitController.text);
    if (amount == null || !amount.isFinite || amount <= 0) {
      setState(() {
        _submitError = 'Hạn mức ngân sách phải lớn hơn 0.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    try {
      await widget.onSubmit(categoryId, amount);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on BudgetApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitError = error.message;
        _isSubmitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitError = 'Không thể lưu ngân sách. Vui lòng thử lại.';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasNoAvailableCategory =
        !widget.isEditing && widget.availableCategories.isEmpty;

    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        widget.isEditing ? 'Chỉnh sửa ngân sách' : 'Tạo ngân sách mới',
        style: const TextStyle(
          color: BudgetColors.ink,
          fontWeight: FontWeight.w700,
          fontSize: 18,
        ),
      ),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: BudgetColors.canvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: BudgetColors.line),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_month_outlined,
                        size: 16,
                        color: BudgetColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Kỳ ngân sách: ${BudgetStyles.formatMonthLabel(widget.month)}',
                          style: const TextStyle(
                            color: BudgetColors.ink,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (widget.isEditing) ...[
                  const Text(
                    'Danh mục',
                    style: TextStyle(
                      color: BudgetColors.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: BudgetColors.canvas,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: BudgetColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.initialBudget!.categoryName,
                          style: const TextStyle(
                            color: BudgetColors.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Đã chi hiện tại: ${BudgetStyles.formatMoney(widget.initialBudget!.spentAmount)}',
                          style: const TextStyle(
                            color: BudgetColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (hasNoAvailableCategory) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: BudgetColors.warningLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: BudgetColors.warningBorder),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: BudgetColors.warning,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Tất cả danh mục chi tiêu đang hoạt động đều đã có ngân sách trong tháng này.',
                            style: TextStyle(
                              color: BudgetColors.warning,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  DropdownButtonFormField<int>(
                    initialValue: _selectedCategoryId,
                    decoration: const InputDecoration(
                      labelText: 'Danh mục chi tiêu',
                    ),
                    items: widget.availableCategories
                        .map(
                          (category) => DropdownMenuItem<int>(
                            value: category.id,
                            child: Text(category.name),
                          ),
                        )
                        .toList(),
                    onChanged: _isSubmitting
                        ? null
                        : (value) =>
                              setState(() => _selectedCategoryId = value),
                    validator: (value) => value == null
                        ? 'Vui lòng chọn danh mục chi tiêu.'
                        : null,
                  ),
                ],
                const SizedBox(height: 16),
                TextFormField(
                  controller: _limitController,
                  enabled: !hasNoAvailableCategory && !_isSubmitting,
                  autofocus: widget.isEditing,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _handleSubmit(),
                  decoration: const InputDecoration(
                    labelText: 'Hạn mức chi tiêu',
                    hintText: 'Ví dụ: 3000000',
                  ),
                  validator: (value) {
                    final raw = value ?? '';
                    final parsed = _parseAmount(raw);
                    if (parsed == null || !parsed.isFinite || parsed < 0.01) {
                      return 'Hạn mức ngân sách phải lớn hơn 0.';
                    }
                    if (!_hasAtMostTwoDecimals(raw)) {
                      return 'Hạn mức tối đa 2 chữ số thập phân.';
                    }
                    if (parsed > _maxLimitAmount) {
                      return 'Hạn mức vượt quá giới hạn cho phép.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _quickPresets.map((preset) {
                    final label = '${(preset / 1000000).round()}tr';
                    return ActionChip(
                      label: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: BudgetColors.primary,
                        ),
                      ),
                      backgroundColor: BudgetColors.mint,
                      side: BorderSide(
                        color: BudgetColors.primary.withValues(alpha: 0.2),
                      ),
                      onPressed: hasNoAvailableCategory || _isSubmitting
                          ? null
                          : () {
                              _limitController.text = preset.toStringAsFixed(0);
                              setState(() => _submitError = null);
                            },
                    );
                  }).toList(),
                ),
                if (_submitError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _submitError!,
                    style: const TextStyle(
                      color: BudgetColors.danger,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _isSubmitting || hasNoAvailableCategory
              ? null
              : _handleSubmit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(widget.isEditing ? 'Lưu thay đổi' : 'Tạo ngân sách'),
        ),
      ],
    );
  }
}
