import 'package:material_ui/material_ui.dart';

import '../../../../core/network/session_manager.dart';
import '../../../../core/routing/app_routes.dart';
import '../../logic/transaction_formatters.dart';

class TransactionTopBar extends StatelessWidget {
  const TransactionTopBar({
    super.key,
    this.fullName,
    this.desktop = false,
    this.showBackButton = false,
    this.title,
    this.onBack,
    this.onOpenProfile,
  });

  final String? fullName;
  final bool desktop;
  final bool showBackButton;
  final String? title;
  final VoidCallback? onBack;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final session = SessionManager.instance;
    final displayName = fullName?.trim().isNotEmpty == true
        ? fullName!.trim()
        : session.fullName;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: TransactionColors.line)),
      ),
      child: SafeArea(
        bottom: false,
        child: Container(
          color: Colors.transparent,
          height: 68,
          padding: EdgeInsets.symmetric(horizontal: desktop ? 32 : 20),
          child: Row(
            children: [
              if (showBackButton) ...[
                IconButton(
                  tooltip: 'Quay lại',
                  onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 20,
                    color: TransactionColors.ink,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    title ?? 'Giao dịch',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: TransactionColors.ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ] else ...[
                if (desktop) ...[
                  const Text(
                    'Tài chính cá nhân',
                    style: TextStyle(
                      color: TransactionColors.muted,
                      fontSize: 13,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Icon(
                      Icons.chevron_right,
                      color: TransactionColors.muted,
                      size: 16,
                    ),
                  ),
                  Text(
                    title ?? 'Giao dịch',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: TransactionColors.ink,
                    ),
                  ),
                ] else
                  _buildBrand(),
                const Spacer(),
                if (desktop)
                  const Padding(
                    padding: EdgeInsets.only(right: 24),
                    child: Text(
                      'Theo dõi hôm nay. An tâm ngày mai.',
                      style: TextStyle(
                        color: TransactionColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                Tooltip(
                  message: 'Hồ sơ & Thiết lập',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: onOpenProfile ??
                        () => Navigator.of(context)
                            .pushNamed(AppRoutes.profileSettings),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: session.currentAvatar.backgroundColor,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Center(
                              child: session.currentAvatar.icon != null
                                  ? Icon(
                                      session.currentAvatar.icon,
                                      color:
                                          session.currentAvatar.foregroundColor,
                                      size: 20,
                                    )
                                  : Text(
                                      session.initials,
                                      style: TextStyle(
                                        color: session
                                            .currentAvatar.foregroundColor,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                            ),
                          ),
                          if (desktop)
                            Padding(
                              padding: const EdgeInsets.only(left: 10),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: TransactionColors.ink,
                                    ),
                                  ),
                                  Text(
                                    '${session.currency} · ${session.timezone}',
                                    style: const TextStyle(
                                      color: TransactionColors.muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBrand() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: TransactionColors.primary,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(
          Icons.account_balance_wallet_rounded,
          color: Colors.white,
          size: 22,
        ),
      ),
      const SizedBox(width: 10),
      const Text(
        'PocketBudget',
        style: TextStyle(
          color: TransactionColors.ink,
          fontWeight: FontWeight.w800,
          fontSize: 19,
          letterSpacing: -0.5,
        ),
      ),
    ],
  );
}
