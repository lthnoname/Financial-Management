import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/session_manager.dart';
import '../../../../core/network/transaction_api.dart';
import '../../../../core/routing/app_routes.dart';
import '../../data/transaction_models.dart';
import '../../logic/transaction_formatters.dart';
import '../widgets/transaction_top_bar.dart';

class AddTransactionArgs {
  const AddTransactionArgs({
    this.initialTransaction,
    this.initialCategories = const [],
    this.api,
  });

  final TransactionItem? initialTransaction;
  final List<CategoryItem> initialCategories;
  final TransactionApi? api;
}

class AddTransactionPage extends StatefulWidget {
  const AddTransactionPage({
    super.key,
    this.initialTransaction,
    this.initialCategories = const [],
    this.api,
  });

  final TransactionItem? initialTransaction;
  final List<CategoryItem> initialCategories;
  final TransactionApi? api;

  @override
  State<AddTransactionPage> createState() => _AddTransactionPageState();
}

class _AddTransactionPageState extends State<AddTransactionPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  http.Client? _ownedClient;
  late final TransactionApi _api;

  late TransactionType _type;
  late DateTime _selectedDate;
  int? _selectedCategoryId;

  List<CategoryItem> _categories = const [];
  bool _isLoadingCategories = false;
  bool _isSubmitting = false;
  String? _categoryError;
  bool _requiresAuth = false;

  bool get _isEditing => widget.initialTransaction != null;

  @override
  void initState() {
    super.initState();
    if (widget.api != null) {
      _api = widget.api!;
    } else {
      _ownedClient = http.Client();
      _api = TransactionApi(_ownedClient!);
    }

    final existing = widget.initialTransaction;
    _type = existing?.type ?? TransactionType.expense;
    _selectedDate = existing?.date ?? DateTime.now();
    _selectedCategoryId = existing?.categoryId;
    if (existing != null) {
      _titleController.text = existing.title;
      _amountController.text = _formatInitialAmount(existing.amount);
      _noteController.text = existing.note;
    }

    if (widget.initialCategories.isNotEmpty) {
      _categories = List<CategoryItem>.from(widget.initialCategories);
      _syncCategorySelection();
    } else {
      _loadCategories();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    _ownedClient?.close();
    super.dispose();
  }

  List<CategoryItem> get _availableCategories {
    final existingCategoryId = widget.initialTransaction?.categoryId;
    return _categories
        .where(
          (item) =>
              item.type == _type &&
              (item.isActive ||
                  (_isEditing && item.id == existingCategoryId)),
        )
        .toList();
  }

  void _syncCategorySelection() {
    final available = _availableCategories;
    if (available.isEmpty) {
      _selectedCategoryId = null;
      return;
    }
    final exists = available.any((item) => item.id == _selectedCategoryId);
    if (!exists) {
      _selectedCategoryId = available.first.id;
    }
  }

  Future<void> _loadCategories() async {
    setState(() {
      _isLoadingCategories = true;
      _categoryError = null;
      _requiresAuth = false;
    });

    try {
      final rows = await _api.listCategories();
      if (!mounted) return;
      setState(() {
        _categories = rows.map(CategoryItem.fromJson).toList();
        _syncCategorySelection();
      });
    } on TransactionApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _categoryError = error.message;
        _requiresAuth =
            error.statusCode == 401 || !SessionManager.instance.isAuthenticated;
      });
    } finally {
      if (mounted) {
        setState(() => _isLoadingCategories = false);
      }
    }
  }

  String _formatInitialAmount(double value) {
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
  }

  String _normalizeNumericString(String value) {
    final hasDot = value.contains('.');
    final hasComma = value.contains(',');

    if (hasDot && hasComma) {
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

  double? _parseAmount(String raw) {
    final trimmed = raw.trim().replaceAll(' ', '');
    if (trimmed.isEmpty) return null;
    final normalized = _normalizeNumericString(trimmed);
    final dotIndex = normalized.indexOf('.');
    if (dotIndex >= 0 && normalized.length - dotIndex - 1 > 2) return null;
    final parsed = double.tryParse(normalized);
    if (parsed == null || !parsed.isFinite || parsed < 0.01) return null;
    return parsed;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = _selectedDate.isAfter(today) ? today : _selectedDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: today,
      helpText: 'Chọn ngày giao dịch',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );

    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;
    final amount = _parseAmount(_amountController.text);
    final categoryId = _selectedCategoryId;
    if (amount == null || categoryId == null) return;

    setState(() => _isSubmitting = true);

    try {
      final storedNote = TransactionItem.encodeStoredNote(
        _titleController.text,
        _noteController.text,
      );

      if (_isEditing) {
        await _api.updateTransaction(
          widget.initialTransaction!.id,
          {
            'amount': amount,
            'categoryId': categoryId,
            'date': formatTransactionIsoDate(_selectedDate),
            'note': storedNote,
          },
        );
      } else {
        await _api.createTransaction(
          type: _type.apiValue,
          amount: amount,
          categoryId: categoryId,
          date: formatTransactionIsoDate(_selectedDate),
          note: storedNote.isEmpty ? null : storedNote,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on TransactionApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyCode = SessionManager.instance.currency;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: TransactionColors.canvas,
        body: Column(
          children: [
            TransactionTopBar(
              showBackButton: true,
              title: _isEditing ? 'Chỉnh sửa giao dịch' : 'Thêm giao dịch',
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final desktop = constraints.maxWidth >= 700;
                    return SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        desktop ? 32 : 20,
                        20,
                        desktop ? 32 : 20,
                        MediaQuery.of(context).viewInsets.bottom + 24,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 580),
                          child: Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: TransactionColors.line),
                            ),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Text(
                                    'Loại giao dịch',
                                    style: TextStyle(
                                      color: TransactionColors.muted,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SegmentedButton<TransactionType>(
                                    segments: const [
                                      ButtonSegment(
                                        value: TransactionType.expense,
                                        label: Text('Chi tiêu'),
                                        icon: Icon(Icons.north_east),
                                      ),
                                      ButtonSegment(
                                        value: TransactionType.income,
                                        label: Text('Thu nhập'),
                                        icon: Icon(Icons.south_west),
                                      ),
                                    ],
                                    selected: {_type},
                                    onSelectionChanged: _isEditing
                                        ? null
                                        : (selection) {
                                            setState(() {
                                              _type = selection.first;
                                              _syncCategorySelection();
                                            });
                                          },
                                  ),
                                  if (_isEditing) ...[
                                    const SizedBox(height: 6),
                                    const Text(
                                      'Loại giao dịch được giữ nguyên khi chỉnh sửa.',
                                      style: TextStyle(
                                        color: TransactionColors.muted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 16),
                                  TextFormField(
                                    controller: _titleController,
                                    maxLength: 100,
                                    textCapitalization:
                                        TextCapitalization.sentences,
                                    decoration: const InputDecoration(
                                      labelText: 'Tên giao dịch',
                                      hintText: 'Ví dụ: Cà phê sáng, Đi làm...',
                                      counterText: '',
                                      prefixIcon: Icon(
                                        Icons.edit_note_rounded,
                                        color: TransactionColors.muted,
                                      ),
                                    ),
                                    validator: (value) {
                                      final trimmed = value?.trim() ?? '';
                                      if (trimmed.isEmpty) {
                                        return 'Vui lòng nhập tên giao dịch';
                                      }
                                      if (trimmed.length > 100) {
                                        return 'Tên giao dịch tối đa 100 ký tự';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 16),
                                  TextFormField(
                                    controller: _amountController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                      signed: false,
                                    ),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'[0-9.,]'),
                                      ),
                                    ],
                                    decoration: InputDecoration(
                                      labelText: 'Số tiền ($currencyCode)',
                                      hintText: 'Nhập số tiền giao dịch',
                                      prefixIcon: const Icon(
                                        Icons.payments_outlined,
                                        color: TransactionColors.muted,
                                      ),
                                    ),
                                    validator: (value) {
                                      if (_parseAmount(value ?? '') == null) {
                                        return 'Số tiền phải lớn hơn 0 (tối đa 2 số thập phân)';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 16),
                                  _buildCategoryField(),
                                  const SizedBox(height: 16),
                                  InputDecorator(
                                    decoration: const InputDecoration(
                                      labelText: 'Ngày giao dịch',
                                      prefixIcon: Icon(
                                        Icons.calendar_today_outlined,
                                        color: TransactionColors.muted,
                                      ),
                                    ),
                                    child: InkWell(
                                      onTap: _pickDate,
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              TransactionFormatters
                                                  .formatFullDate(
                                                _selectedDate,
                                              ),
                                              style: const TextStyle(
                                                color: TransactionColors.ink,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                          const Icon(
                                            Icons.edit_calendar_outlined,
                                            size: 20,
                                            color: TransactionColors.muted,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  TextFormField(
                                    controller: _noteController,
                                    minLines: 2,
                                    maxLines: 4,
                                    maxLength: 395,
                                    textCapitalization:
                                        TextCapitalization.sentences,
                                    decoration: const InputDecoration(
                                      labelText: 'Ghi chú (không bắt buộc)',
                                      alignLabelWithHint: true,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  FilledButton(
                                    onPressed: _isSubmitting ||
                                            _isLoadingCategories ||
                                            _availableCategories.isEmpty
                                        ? null
                                        : _handleSubmit,
                                    child: _isSubmitting
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Text(
                                            _isEditing
                                                ? 'Cập nhật giao dịch'
                                                : 'Lưu giao dịch',
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryField() {
    if (_isLoadingCategories) {
      return const InputDecorator(
        decoration: InputDecoration(labelText: 'Danh mục'),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text(
              'Đang tải danh mục...',
              style: TextStyle(color: TransactionColors.muted, fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (_categoryError != null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: TransactionColors.canvas,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: TransactionColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _categoryError!,
              style: const TextStyle(
                color: TransactionColors.ink,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (_requiresAuth)
                  FilledButton(
                    onPressed: () {
                      Navigator.of(context).pushNamedAndRemoveUntil(
                        AppRoutes.login,
                        (_) => false,
                      );
                    },
                    child: const Text('Đăng nhập'),
                  ),
                OutlinedButton(
                  onPressed: _loadCategories,
                  child: const Text('Tải lại danh mục'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final available = _availableCategories;
    if (available.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: TransactionColors.canvas,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: TransactionColors.line),
        ),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'Chưa có danh mục hoạt động cho loại giao dịch này.',
                style: TextStyle(color: TransactionColors.muted, fontSize: 12),
              ),
            ),
            TextButton(
              onPressed: _loadCategories,
              child: const Text('Tải lại'),
            ),
          ],
        ),
      );
    }

    return DropdownButtonFormField<int>(
      key: ValueKey('${_type.apiValue}-$_selectedCategoryId'),
      initialValue: _selectedCategoryId,
      decoration: const InputDecoration(
        labelText: 'Danh mục',
        prefixIcon: Icon(
          Icons.category_outlined,
          color: TransactionColors.muted,
        ),
      ),
      items: available
          .map(
            (category) => DropdownMenuItem<int>(
              value: category.id,
              child: Text(category.name),
            ),
          )
          .toList(),
      validator: (value) => value == null ? 'Vui lòng chọn danh mục' : null,
      onChanged: (value) => setState(() => _selectedCategoryId = value),
    );
  }
}
