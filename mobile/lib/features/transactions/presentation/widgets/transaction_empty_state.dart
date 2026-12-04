import 'package:material_ui/material_ui.dart';

import '../../logic/transaction_formatters.dart';

class TransactionEmptyState extends StatelessWidget {
  const TransactionEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 36),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.receipt_long_outlined,
              color: TransactionColors.muted,
              size: 36,
            ),
            SizedBox(height: 12),
            Text(
              'Chưa có giao dịch',
              style: TextStyle(
                color: TransactionColors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Thêm khoản thu chi đầu tiên để bắt đầu.',
              style: TextStyle(color: TransactionColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class TransactionErrorState extends StatelessWidget {
  const TransactionErrorState({
    super.key,
    required this.message,
    required this.requiresAuth,
    required this.onRetry,
    this.onLogin,
  });

  final String message;
  final bool requiresAuth;
  final VoidCallback onRetry;
  final VoidCallback? onLogin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
      child: Center(
        child: Column(
          children: [
            Icon(
              requiresAuth
                  ? Icons.lock_outline_rounded
                  : Icons.cloud_off_outlined,
              color: TransactionColors.muted,
              size: 36,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: TransactionColors.ink,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (requiresAuth && onLogin != null)
                  FilledButton(
                    onPressed: onLogin,
                    child: const Text('Đăng nhập'),
                  ),
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Thử lại'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
