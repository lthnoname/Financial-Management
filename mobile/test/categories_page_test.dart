import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/core/network/category_api.dart';
import 'package:mobile/core/network/session_manager.dart';
import 'package:mobile/core/routing/app_router.dart';
import 'package:mobile/features/categories/presentation/pages/categories_page.dart';
import 'package:mobile/features/dashboard/dashboard_screen.dart';

void main() {
  setUp(() {
    SessionManager.instance.clear();
    SessionManager.instance.setAuthTokens(
      accessToken: 'jwt-test-token',
      refreshToken: 'refresh-test-token',
    );
  });

  tearDown(() {
    SessionManager.instance.clear();
  });

  testWidgets('loads categories, filters by type chip, and creates new category', (
    tester,
  ) async {
    final categories = <Map<String, dynamic>>[
      {
        'id': 1,
        'name': 'Ăn uống',
        'type': 'EXPENSE',
        'isSystem': true,
        'isActive': true,
      },
      {
        'id': 2,
        'name': 'Lương',
        'type': 'INCOME',
        'isSystem': true,
        'isActive': true,
      },
      {
        'id': 3,
        'name': 'Học tập',
        'type': 'EXPENSE',
        'isSystem': false,
        'isActive': true,
      },
    ];

    final client = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer jwt-test-token');

      if (request.url.path == '/api/v1/categories' && request.method == 'GET') {
        return _jsonResponse(categories);
      }

      if (request.url.path == '/api/v1/categories' && request.method == 'POST') {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        final created = {
          'id': 4,
          'name': payload['name'],
          'type': payload['type'],
          'isSystem': false,
          'isActive': true,
        };
        categories.add(created);
        return _jsonResponse(created, statusCode: 201);
      }

      return http.Response('Not Found', 404);
    });

    final api = CategoryApi(client);

    await tester.pumpWidget(
      MaterialApp(
        theme: pocketTheme(),
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: CategoriesPage(api: api),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Danh mục của bạn'), findsOneWidget);
    expect(find.text('3 danh mục thu chi'), findsOneWidget);
    expect(find.text('Ăn uống'), findsOneWidget);
    expect(find.text('Lương'), findsOneWidget);
    expect(find.text('Học tập'), findsOneWidget);
    expect(find.text('Mặc định'), findsNWidgets(2));

    await tester.tap(find.text('Thu nhập'));
    await tester.pumpAndSettle();

    expect(find.text('1 danh mục thu chi'), findsOneWidget);
    expect(find.text('Lương'), findsOneWidget);
    expect(find.text('Ăn uống'), findsNothing);

    await tester.tap(find.byTooltip('Thêm danh mục'));
    await tester.pumpAndSettle();

    expect(find.text('Danh mục mới'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Học bổng');
    await tester.tap(find.text('Thêm'));
    await tester.pumpAndSettle();

    expect(find.text('Học bổng'), findsOneWidget);
    expect(find.text('2 danh mục thu chi'), findsOneWidget);
  });

  testWidgets('edits name, toggles status, and deletes personal category', (
    tester,
  ) async {
    final categories = <Map<String, dynamic>>[
      {
        'id': 10,
        'name': 'Tiền trọ',
        'type': 'EXPENSE',
        'isSystem': false,
        'isActive': true,
      },
    ];

    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/categories' && request.method == 'GET') {
        return _jsonResponse(categories);
      }

      if (request.url.path == '/api/v1/categories/10' &&
          request.method == 'PATCH') {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        final current = categories.first;
        if (payload.containsKey('name')) {
          current['name'] = payload['name'];
        }
        if (payload.containsKey('isActive')) {
          current['isActive'] = payload['isActive'];
        }
        return _jsonResponse(current);
      }

      if (request.url.path == '/api/v1/categories/10' &&
          request.method == 'DELETE') {
        categories.clear();
        return http.Response('', 204);
      }

      return http.Response('Not Found', 404);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: pocketTheme(),
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: CategoriesPage(api: CategoryApi(client)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Tùy chọn danh mục'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chỉnh sửa tên'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'Thuê nhà');
    await tester.tap(find.text('Lưu thay đổi'));
    await tester.pumpAndSettle();

    expect(find.text('Thuê nhà'), findsOneWidget);

    await tester.tap(find.byTooltip('Tùy chọn danh mục'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vô hiệu hóa'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Vô hiệu hóa'));
    await tester.pumpAndSettle();

    expect(find.text('Chi tiêu · Đã vô hiệu hóa'), findsOneWidget);

    await tester.tap(find.byTooltip('Tùy chọn danh mục'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mở lại'));
    await tester.pumpAndSettle();

    expect(find.text('Chi tiêu · Đang hoạt động'), findsOneWidget);

    await tester.tap(find.byTooltip('Tùy chọn danh mục'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa danh mục'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
    await tester.pumpAndSettle();

    expect(find.text('Thuê nhà'), findsNothing);
    expect(find.text('Chưa có danh mục phù hợp'), findsOneWidget);
  });

  testWidgets('offers disable fallback when delete returns 409 conflict', (
    tester,
  ) async {
    final categories = <Map<String, dynamic>>[
      {
        'id': 20,
        'name': 'Cafe',
        'type': 'EXPENSE',
        'isSystem': false,
        'isActive': true,
      },
    ];

    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/categories' && request.method == 'GET') {
        return _jsonResponse(categories);
      }

      if (request.url.path == '/api/v1/categories/20' &&
          request.method == 'DELETE') {
        return _jsonResponse(
          {
            'message':
                'Danh mục đang được sử dụng. Bạn có thể vô hiệu hóa danh mục.',
          },
          statusCode: 409,
        );
      }

      if (request.url.path == '/api/v1/categories/20' &&
          request.method == 'PATCH') {
        categories.first['isActive'] = false;
        return _jsonResponse(categories.first);
      }

      return http.Response('Not Found', 404);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: pocketTheme(),
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: CategoriesPage(api: CategoryApi(client)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Tùy chọn danh mục'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa danh mục'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
    await tester.pumpAndSettle();

    expect(find.text('Không thể xóa danh mục'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Vô hiệu hóa'));
    await tester.pumpAndSettle();

    expect(find.text('Chi tiêu · Đã vô hiệu hóa'), findsOneWidget);
  });
}

http.Response _jsonResponse(Object body, {int statusCode = 200}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    statusCode,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}
