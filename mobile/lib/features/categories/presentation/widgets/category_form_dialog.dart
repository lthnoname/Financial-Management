import 'package:material_ui/material_ui.dart';

import '../../../../core/network/category_api.dart';
import '../../data/category_models.dart';
import '../../logic/category_styles.dart';

class CategoryFormDialog extends StatefulWidget {
  const CategoryFormDialog({
    super.key,
    this.initialCategory,
    this.defaultType = CategoryType.expense,
    required this.onSubmit,
  });

  final CategoryModel? initialCategory;
  final CategoryType defaultType;
  final Future<void> Function(String name, CategoryType type) onSubmit;

  bool get isEditing => initialCategory != null;

  @override
  State<CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<CategoryFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late CategoryType _selectedType;
  bool _isSubmitting = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.initialCategory?.name ?? '',
    );
    _selectedType = widget.initialCategory?.type ?? widget.defaultType;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    try {
      await widget.onSubmit(_nameController.text.trim(), _selectedType);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on CategoryApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitError = error.message;
        _isSubmitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitError = 'Không thể lưu danh mục. Vui lòng thử lại.';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        widget.isEditing ? 'Chỉnh sửa danh mục' : 'Danh mục mới',
        style: const TextStyle(
          color: CategoryColors.ink,
          fontWeight: FontWeight.w700,
          fontSize: 18,
        ),
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Loại danh mục',
                  style: TextStyle(
                    color: CategoryColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: CategoryType.values.map((typeOption) {
                    final isSelected = _selectedType == typeOption;
                    return ChoiceChip(
                      label: Text(
                        typeOption.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected
                              ? CategoryColors.primary
                              : CategoryColors.ink,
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
                      onSelected: widget.isEditing || _isSubmitting
                          ? null
                          : (_) => setState(() => _selectedType = typeOption),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameController,
                  autofocus: true,
                  maxLength: 100,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _handleSubmit(),
                  decoration: const InputDecoration(
                    labelText: 'Tên danh mục',
                    hintText: 'Ví dụ: Học tập',
                    counterText: '',
                  ),
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) {
                      return 'Tên danh mục không được để trống.';
                    }
                    if (trimmed.length > 100) {
                      return 'Tên danh mục tối đa 100 ký tự.';
                    }
                    return null;
                  },
                ),
                if (_submitError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _submitError!,
                    style: const TextStyle(
                      color: CategoryColors.danger,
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
          onPressed: _isSubmitting ? null : _handleSubmit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(widget.isEditing ? 'Lưu thay đổi' : 'Thêm'),
        ),
      ],
    );
  }
}
