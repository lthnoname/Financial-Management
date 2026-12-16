import 'package:material_ui/material_ui.dart';

import '../../features/auth/screens/change_password_screen.dart';
import '../../features/auth/screens/forgot_password_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/otp_verification_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/auth/screens/reset_password_screen.dart';
import '../../features/budgets/presentation/pages/budgets_page.dart';
import '../../features/categories/presentation/pages/categories_page.dart';
import '../../features/common/screens/error_screen.dart';
import '../../features/common/screens/loading_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/profile/screens/profile_settings_screen.dart';
import '../../features/transactions/presentation/pages/add_transaction_page.dart';
import '../../features/transactions/presentation/pages/transactions_page.dart';
import '../../shared/widgets/app_error_view.dart';
import 'app_routes.dart';

class AppRouter {
  AppRouter._();

  static Map<String, WidgetBuilder> get routes => {
    AppRoutes.root: (_) => const DashboardScreen(),
    AppRoutes.login: (_) => const LoginScreen(),
    AppRoutes.register: (_) => const RegisterScreen(),
    AppRoutes.forgotPassword: (_) => const ForgotPasswordScreen(),
    AppRoutes.profileSettings: (_) => const ProfileSettingsScreen(),
    AppRoutes.changePassword: (_) => const ChangePasswordScreen(),
  };

  static List<Route<dynamic>> onGenerateInitialRoutes(String initialRoute) {
    return [onGenerateRoute(RouteSettings(name: initialRoute))];
  }

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final effectiveName =
        (settings.name == null || settings.name == AppRoutes.root)
        ? AppRoutes.dashboard
        : settings.name;

    switch (effectiveName) {
      case AppRoutes.login:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const LoginScreen(),
        );

      case AppRoutes.register:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const RegisterScreen(),
        );

      case AppRoutes.forgotPassword:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const ForgotPasswordScreen(),
        );

      case AppRoutes.verifyOtp:
        final args = settings.arguments is OtpVerificationArgs
            ? settings.arguments as OtpVerificationArgs
            : const OtpVerificationArgs(username: 'demo_user');
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => OtpVerificationScreen(args: args),
        );

      case AppRoutes.resetPassword:
        final args = settings.arguments;
        if (args is! ({String username, String resetToken})) {
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => const ForgotPasswordScreen(),
          );
        }
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => ResetPasswordScreen(
            username: args.username,
            resetToken: args.resetToken,
          ),
        );

      case AppRoutes.loading:
        final message = settings.arguments is String
            ? settings.arguments as String
            : 'Đang tải dữ liệu...';
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => LoadingScreen(message: message),
        );

      case AppRoutes.error:
        final message = settings.arguments is String
            ? settings.arguments as String
            : 'Đã xảy ra sự cố trong quá trình xử lý.';
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => ErrorScreen(message: message),
        );

      case AppRoutes.dashboard:
        final fullName = settings.arguments;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) =>
              DashboardScreen(fullName: fullName is String ? fullName : null),
        );

      case AppRoutes.profileSettings:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const ProfileSettingsScreen(),
        );

      case AppRoutes.changePassword:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const ChangePasswordScreen(),
        );

      case AppRoutes.transactions:
        final fullName = settings.arguments;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => TransactionsPage(
            fullName: fullName is String ? fullName : null,
          ),
        );

      case AppRoutes.categories:
        final fullName = settings.arguments;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => CategoriesPage(
            fullName: fullName is String ? fullName : null,
          ),
        );

      case AppRoutes.budgets:
        final fullName = settings.arguments;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => BudgetsPage(
            fullName: fullName is String ? fullName : null,
          ),
        );

      case AppRoutes.addTransaction:
        final args = settings.arguments;
        if (args is AddTransactionArgs) {
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => AddTransactionPage(
              initialTransaction: args.initialTransaction,
              initialCategories: args.initialCategories,
              api: args.api,
            ),
          );
        }
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const AddTransactionPage(),
        );

      default:
        // 404 fallback
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => Scaffold(
            appBar: AppBar(title: const Text('Page Not Found')),
            body: AppErrorView(
              title: '404 - Page Not Found',
              message: 'The route "${settings.name}" does not exist.',
              retryText: 'Back to Login',
              onRetry: () {
                Navigator.of(context)
                    .pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
              },
            ),
          ),
        );
    }
  }
}
