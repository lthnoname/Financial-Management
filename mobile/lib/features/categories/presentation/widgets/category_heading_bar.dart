import 'package:material_ui/material_ui.dart';

import '../../logic/category_styles.dart';

class CategoryHeadingBar extends StatelessWidget {
  const CategoryHeadingBar({
    super.key,
    required this.desktop,
  });

  final bool desktop;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Danh mục',
          style: TextStyle(
            fontSize: desktop ? 28 : 24,
            fontWeight: FontWeight.w800,
            color: CategoryColors.ink,
            letterSpacing: -0.7,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Sắp xếp khoản thu chi theo cách của bạn.',
          style: TextStyle(
            color: CategoryColors.muted,
            height: 1.5,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}
