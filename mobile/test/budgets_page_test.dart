import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/core/network/budget_api.dart';
import 'package:mobile/core/network/session_manager.dart';
import 'package:mobile/core/routing/app_router.dart';
import 'package:mobile/features/budgets/presentation/pages/budgets_page.dart';
import 'package:mobile/features/dashboard/dashboard_screen.dart';

void main() {
  setUp(() {
    SessionManager.instance.clear();
    SessionManager.instance.setAuthTokens(
      accessToken: 'jwt-budget-token',
      refreshToken: 'refresh-budget-token',
    );
  });

  tearDown(() {
    SessionManager.instance.clear();
  });

  testWidgets(
    'displays budgets with warning levels (safe, >=80%, >=100%) and filters by status',
    (tester) async {
      final requestedMonths = <String>[];
      final budgets = <Map<String, dynamic>>[
        {
          'id': 1,
          'month': '2026-12',
          'categoryId': 10,
          'categoryName': 'Ăn uống',
          'limitAmount': 3000000,
          'spentAmount': 2550000,
          'remainingAmount': 450000,
          'usagePercentage': 85.0,
          'warningStatus': 'NEAR_LIMIT',
        },
        {
          'id': 2,
          'month': '2026-12',
          'categoryId': 11,
          'categoryName': 'Mua sắm',
          'limitAmount': 2000000,
          'spentAmount': 2400000,
          'remainingAmount': -400000,
          'usagePercentage': 120.0,
          'warningStatus': 'EXCEEDED',
        },
        {
          'id': 3,
          'month': '2026-12',
          'categoryId': 12,
          'categoryName': 'Di chuyển',
          'limitAmount': 1000000,
          'spentAmount': 400000,
          'remainingAmount': 600000,
          'usagePercentage': 40.0,
          'warningStatus': 'SAFE',
        },
      ];

      final client = MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer jwt-budget-token');

        if (request.url.path == '/api/v1/budgets' && request.method == 'GET') {
          requestedMonths.add(request.url.queryParameters['month'] ?? '');
          return _jsonResponse(budgets);
        }

        if (request.url.path == '/api/v1/categories' &&
            request.method == 'GET') {
          return _jsonResponse([
            {
              'id': 10,
              'name': 'Ăn uống',
              'type': 'EXPENSE',
              'isSystem': true,
              'isActive': true,
            },
            {
              'id': 11,
              'name': 'Mua sắm',
              'type': 'EXPENSE',
              'isSystem': true,
              'isActive': true,
            },
            {
              'id': 12,
              'name': 'Di chuyển',
              'type': 'EXPENSE',
              'isSystem': true,
              'isActive': true,
            },
          ]);
        }

        return http.Response('Not Found', 404);
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: pocketTheme(),
          onGenerateRoute: AppRouter.onGenerateRoute,
          home: BudgetsPage(
            api: BudgetApi(client),
            initialMonth: DateTime(2026, 12),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(requestedMonths, ['2026-12']);
      expect(find.text('Tổng quan ngân sách'), findsOneWidget);
      expect(find.text('Hạn mức theo danh mục'), findsOneWidget);

      // Alert banner displays exceeded + near-limit counts
      expect(
        find.textContaining(
          '1 danh mục đã vượt hạn mức (≥100%) và 1 danh mục sắp vượt ngưỡng (≥80%)',
        ),
        findsOneWidget,
      );

      // All 3 budgets and status badges rendered
      expect(find.text('Mua sắm'), findsOneWidget);
      expect(find.text('Vượt hạn mức'), findsOneWidget);
      expect(find.text('120%'), findsOneWidget);

      expect(find.text('Ăn uống'), findsOneWidget);
      expect(find.text('Sắp vượt hạn mức'), findsOneWidget);
      expect(find.text('85%'), findsOneWidget);

      expect(find.text('Di chuyển'), findsOneWidget);
      expect(find.text('Trong hạn mức'), findsOneWidget);
      expect(find.text('40%'), findsOneWidget);

      // Filter by Vượt mức
      await tester.ensureVisible(find.text('Vượt mức (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vượt mức (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Mua sắm'), findsOneWidget);
      expect(find.text('Ăn uống'), findsNothing);
      expect(find.text('Di chuyển'), findsNothing);

      // Filter by Cảnh báo ≥80%
      await tester.ensureVisible(find.text('Cảnh báo ≥80% (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cảnh báo ≥80% (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Ăn uống'), findsOneWidget);
      expect(find.text('Mua sắm'), findsNothing);

      // Switch to previous month
      await tester.ensureVisible(find.byTooltip('Tháng trước'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tháng trước'));
      await tester.pumpAndSettle();
      expect(requestedMonths.last, '2026-11');
      expect(find.text('Tháng 11, 2026'), findsOneWidget);
    },
  );

  testWidgets('creates, edits, and deletes a budget via API', (tester) async {
    final budgets = <Map<String, dynamic>>[];
    final categories = <Map<String, dynamic>>[
      {
        'id': 3,
        'name': 'Ăn uống',
        'type': 'EXPENSE',
        'isSystem': true,
        'isActive': true,
      },
      {
        'id': 4,
        'name': 'Lương',
        'type': 'INCOME',
        'isSystem': true,
        'isActive': true,
      },
    ];

    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/categories' && request.method == 'GET') {
        return _jsonResponse(categories);
      }

      if (request.url.path == '/api/v1/budgets' && request.method == 'GET') {
        return _jsonResponse(budgets);
      }

      if (request.url.path == '/api/v1/budgets' && request.method == 'POST') {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        expect(payload['month'], '2026-12');
        expect(payload['categoryId'], 3);
        expect(payload['limitAmount'], 3000000);

        final created = {
          'id': 10,
          'month': payload['month'],
          'categoryId': 3,
          'categoryName': 'Ăn uống',
          'limitAmount': 3000000,
          'spentAmount': 2500000,
          'remainingAmount': 500000,
          'usagePercentage': 83.33,
          'warningStatus': 'NEAR_LIMIT',
        };
        budgets.add(created);
        return _jsonResponse(created, statusCode: 201);
      }

      if (request.url.path == '/api/v1/budgets/10' &&
          request.method == 'PATCH') {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        final newLimit = (payload['limitAmount'] as num).toDouble();
        budgets[0] = {
          'id': 10,
          'month': '2026-12',
          'categoryId': 3,
          'categoryName': 'Ăn uống',
          'limitAmount': newLimit,
          'spentAmount': 2500000,
          'remainingAmount': newLimit - 2500000,
          'usagePercentage': (2500000 / newLimit) * 100,
          'warningStatus': 'SAFE',
        };
        return _jsonResponse(budgets[0]);
      }

      if (request.url.path == '/api/v1/budgets/10' &&
          request.method == 'DELETE') {
        budgets.clear();
        return http.Response('', 204);
      }

      return http.Response('Not Found', 404);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: pocketTheme(),
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: BudgetsPage(
          api: BudgetApi(client),
          initialMonth: DateTime(2026, 12),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Initially empty
    expect(find.text('Chưa có ngân sách trong tháng này'), findsOneWidget);

    // Open create dialog via CTA button
    await tester.ensureVisible(find.text('Tạo ngân sách đầu tiên'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tạo ngân sách đầu tiên'));
    await tester.pumpAndSettle();

    expect(find.text('Tạo ngân sách mới'), findsOneWidget);

    // Validation check for invalid amount
    await tester.enterText(find.byType(TextFormField), '0');
    await tester.tap(find.widgetWithText(FilledButton, 'Tạo ngân sách'));
    await tester.pumpAndSettle();
    expect(find.text('Hạn mức ngân sách phải lớn hơn 0.'), findsOneWidget);

    // Use quick preset chip 3tr and submit
    await tester.tap(find.text('3tr'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Tạo ngân sách'));
    await tester.pumpAndSettle();

    expect(find.text('Ăn uống'), findsOneWidget);
    expect(find.text('Sắp vượt hạn mức'), findsOneWidget);

    // Edit budget limit to 5000000 -> becomes SAFE (50%)
    await tester.ensureVisible(find.byTooltip('Tùy chọn ngân sách'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tùy chọn ngân sách'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chỉnh sửa hạn mức'));
    await tester.pumpAndSettle();

    expect(find.text('Chỉnh sửa ngân sách'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '5000000');
    await tester.tap(find.widgetWithText(FilledButton, 'Lưu thay đổi'));
    await tester.pumpAndSettle();

    expect(find.text('Trong hạn mức'), findsOneWidget);
    expect(find.text('50%'), findsNWidgets(2));

    // Delete budget with confirmation dialog
    await tester.ensureVisible(find.byTooltip('Tùy chọn ngân sách'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tùy chọn ngân sách'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa ngân sách'));
    await tester.pumpAndSettle();
    expect(find.text('Xóa ngân sách?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
    await tester.pumpAndSettle();

    expect(find.text('Chưa có ngân sách trong tháng này'), findsOneWidget);
  });

  testWidgets('shows login prompt when unauthenticated (401)', (tester) async {
    SessionManager.instance.clear();

    final client = MockClient((_) async => http.Response('Unauthorized', 401));

    await tester.pumpWidget(
      MaterialApp(
        theme: pocketTheme(),
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: BudgetsPage(
          api: BudgetApi(client),
          initialMonth: DateTime(2026, 12),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bạn cần đăng nhập để quản lý ngân sách.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Đăng nhập'), findsOneWidget);
  });

  testWidgets('shows status-specific empty state and resets filter', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/categories' && request.method == 'GET') {
        return _jsonResponse([
          {
            'id': 10,
            'name': 'Ăn uống',
            'type': 'EXPENSE',
            'isSystem': true,
            'isActive': true,
          },
        ]);
      }

      if (request.url.path == '/api/v1/budgets' && request.method == 'GET') {
        return _jsonResponse([
          {
            'id': 1,
            'month': '2026-12',
            'categoryId': 10,
            'categoryName': 'Ăn uống',
            'limitAmount': 3000000,
            'spentAmount': 900000,
            'remainingAmount': 2100000,
            'usagePercentage': 30.0,
            'warningStatus': 'SAFE',
          },
        ]);
      }

      return http.Response('Not Found', 404);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: pocketTheme(),
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: BudgetsPage(
          api: BudgetApi(client),
          initialMonth: DateTime(2026, 12),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Vượt mức (0)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vượt mức (0)'));
    await tester.pumpAndSettle();

    expect(find.text('Không có danh mục nào vượt hạn mức'), findsOneWidget);
    expect(find.text('Xem tất cả ngân sách'), findsOneWidget);

    await tester.ensureVisible(find.text('Xem tất cả ngân sách'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem tất cả ngân sách'));
    await tester.pumpAndSettle();

    expect(find.text('Ăn uống'), findsOneWidget);
  });
}

http.Response _jsonResponse(Object body, {int statusCode = 200}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    statusCode,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}
