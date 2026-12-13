import 'package:material_ui/material_ui.dart';

import '../../logic/category_styles.dart';

class CategoryEmptyState extends StatelessWidget {
  const CategoryEmptyState({
    super.key,
    this.message = 'Chưa có danh mục phù hợp',
    this.subtitle = 'Nhấn nút dấu cộng để tạo danh mục cá nhân mới.',
  });

  final String message;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Center(
        child: Column(
          children: [
            const Icon(
              Icons.widgets_outlined,
              color: CategoryColors.muted,
              size: 36,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: const TextStyle(
                color: CategoryColors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: CategoryColors.muted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CategoryErrorState extends StatelessWidget {
  const CategoryErrorState({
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
              color: CategoryColors.muted,
              size: 36,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: CategoryColors.ink,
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
