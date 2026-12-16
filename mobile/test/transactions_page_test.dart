import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/core/network/session_manager.dart';
import 'package:mobile/core/network/transaction_api.dart';
import 'package:mobile/core/routing/app_router.dart';
import 'package:mobile/features/dashboard/dashboard_screen.dart';
import 'package:mobile/features/transactions/presentation/pages/add_transaction_page.dart';
import 'package:mobile/features/transactions/presentation/pages/transactions_page.dart';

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

  testWidgets('loads transactions from core TransactionApi, filters, and searches', (
    tester,
  ) async {
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      expect(request.headers['Authorization'], 'Bearer jwt-test-token');

      if (request.url.path == '/api/v1/categories') {
        return _jsonResponse([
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
        ]);
      }

      if (request.url.path == '/api/v1/transactions') {
        final type = request.url.queryParameters['type'];
        final allItems = [
          {
            'id': 10,
            'userId': 1,
            'categoryId': 1,
            'categoryName': 'Ăn uống',
            'type': 'EXPENSE',
            'amount': 45000,
            'date': '2026-12-04',
            'note': 'Cà phê sáng — Highlands',
          },
          {
            'id': 11,
            'userId': 1,
            'categoryId': 2,
            'categoryName': 'Lương',
            'type': 'INCOME',
            'amount': 12000000,
            'date': '2026-12-03',
            'note': 'Lương tháng',
          },
        ];
        final filtered = type == null
            ? allItems
            : allItems.where((item) => item['type'] == type).toList();
        return _jsonResponse({
          'content': filtered,
          'page': 0,
          'size': 100,
          'totalElements': filtered.length,
          'totalPages': 1,
        });
      }

      return http.Response('Not Found', 404);
    });

    final api = TransactionApi(client);

    await tester.pumpWidget(
      MaterialApp(
        theme: pocketTheme(),
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: TransactionsPage(api: api),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sổ giao dịch'), findsOneWidget);
    expect(find.text('2 kết quả trong tháng đã chọn'), findsOneWidget);
    expect(find.text('Cà phê sáng'), findsOneWidget);
    expect(find.text('Lương tháng'), findsOneWidget);

    await tester.tap(find.text('Chi tiêu'));
    await tester.pumpAndSettle();

    expect(find.text('1 kết quả trong tháng đã chọn'), findsOneWidget);
    expect(find.text('Cà phê sáng'), findsOneWidget);
    expect(find.text('Lương tháng'), findsNothing);
    expect(
      requests.any(
        (uri) =>
            uri.path == '/api/v1/transactions' &&
            uri.queryParameters['type'] == 'EXPENSE',
      ),
      isTrue,
    );

    await tester.enterText(find.byType(TextField), 'không tồn tại');
    await tester.pumpAndSettle();
    expect(find.text('Không tìm thấy giao dịch phù hợp'), findsOneWidget);
    expect(find.text('Xóa bộ lọc'), findsOneWidget);

    await tester.ensureVisible(find.text('Xóa bộ lọc'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa bộ lọc'));
    await tester.pumpAndSettle();
    expect(find.text('Cà phê sáng'), findsOneWidget);
    expect(find.text('Lương tháng'), findsOneWidget);
  });

  testWidgets('shows empty state with CTA when month has no transactions', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/categories') {
        return _jsonResponse([
          {
            'id': 1,
            'name': 'Ăn uống',
            'type': 'EXPENSE',
            'isSystem': true,
            'isActive': true,
          },
        ]);
      }

      if (request.url.path == '/api/v1/transactions') {
        return _jsonResponse({
          'content': <Map<String, dynamic>>[],
          'page': 0,
          'size': 20,
          'totalElements': 0,
          'totalPages': 0,
        });
      }

      return http.Response('Not Found', 404);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: pocketTheme(),
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: TransactionsPage(api: TransactionApi(client)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Chưa có giao dịch'), findsOneWidget);
    expect(find.text('Thêm giao dịch đầu tiên'), findsOneWidget);

    await tester.ensureVisible(find.text('Thêm giao dịch đầu tiên'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thêm giao dịch đầu tiên'));
    await tester.pumpAndSettle();

    expect(find.byType(AddTransactionPage), findsOneWidget);
  });

  testWidgets('navigates to AddTransactionPage with SafeArea and creates transaction', (
    tester,
  ) async {
    Map<String, dynamic>? createdBody;

    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/categories') {
        return _jsonResponse([
          {
            'id': 1,
            'name': 'Ăn uống',
            'type': 'EXPENSE',
            'isSystem': true,
            'isActive': true,
          },
        ]);
      }

      if (request.method == 'POST' &&
          request.url.path == '/api/v1/transactions') {
        createdBody = jsonDecode(request.body) as Map<String, dynamic>;
        return _jsonResponse({
          'id': 99,
          'userId': 1,
          'categoryId': createdBody!['categoryId'],
          'categoryName': 'Ăn uống',
          'type': createdBody!['type'],
          'amount': createdBody!['amount'],
          'date': createdBody!['date'],
          'note': createdBody!['note'] ?? '',
        }, statusCode: 201);
      }

      if (request.method == 'GET' &&
          request.url.path == '/api/v1/transactions') {
        final items = createdBody == null
            ? <Map<String, dynamic>>[]
            : [
                {
                  'id': 99,
                  'userId': 1,
                  'categoryId': 1,
                  'categoryName': 'Ăn uống',
                  'type': 'EXPENSE',
                  'amount': 55000,
                  'date': createdBody!['date'],
                  'note': createdBody!['note'] ?? '',
                },
              ];
        return _jsonResponse({
          'content': items,
          'page': 0,
          'size': 100,
          'totalElements': items.length,
          'totalPages': 1,
        });
      }

      return http.Response('Not Found', 404);
    });

    final api = TransactionApi(client);

    await tester.pumpWidget(
      MaterialApp(
        theme: pocketTheme(),
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: TransactionsPage(api: api),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Thêm'));
    await tester.pumpAndSettle();

    expect(find.byType(AddTransactionPage), findsOneWidget);
    expect(find.byType(SafeArea), findsWidgets);

    await tester.enterText(find.byType(TextFormField).at(0), 'Bún bò Huế');
    await tester.enterText(find.byType(TextFormField).at(1), '55000');
    await tester.enterText(find.byType(TextFormField).at(2), 'Quán quen');

    final saveBtn = find.text('Lưu giao dịch');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(createdBody, isNotNull);
    expect(createdBody!['type'], 'EXPENSE');
    expect(createdBody!['amount'], 55000.0);
    expect(createdBody!['categoryId'], 1);
    expect(createdBody!['note'], 'Bún bò Huế — Quán quen');
    expect(find.text('Bún bò Huế'), findsOneWidget);
  });

  testWidgets('loads next page automatically on scroll (infinite scroll)', (
    tester,
  ) async {
    final requestedPages = <String>[];

    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/categories') {
        return _jsonResponse([]);
      }

      if (request.url.path == '/api/v1/transactions') {
        final page = request.url.queryParameters['page'] ?? '0';
        requestedPages.add(page);
        if (page == '0') {
          final items = List.generate(
            20,
            (i) => {
              'id': i + 1,
              'userId': 1,
              'categoryId': 1,
              'categoryName': 'Ăn uống',
              'type': 'EXPENSE',
              'amount': 10000 * (i + 1),
              'date': '2026-12-04',
              'note': 'Giao dịch trang 1 #${i + 1}',
            },
          );
          return _jsonResponse({
            'content': items,
            'page': 0,
            'size': 20,
            'totalElements': 22,
            'totalPages': 2,
          });
        }

        return _jsonResponse({
          'content': [
            {
              'id': 21,
              'userId': 1,
              'categoryId': 1,
              'categoryName': 'Ăn uống',
              'type': 'EXPENSE',
              'amount': 210000,
              'date': '2026-12-02',
              'note': 'Giao dịch trang 2 #21',
            },
            {
              'id': 22,
              'userId': 1,
              'categoryId': 1,
              'categoryName': 'Ăn uống',
              'type': 'EXPENSE',
              'amount': 220000,
              'date': '2026-12-01',
              'note': 'Giao dịch trang 2 #22',
            },
          ],
          'page': 1,
          'size': 20,
          'totalElements': 22,
          'totalPages': 2,
        });
      }

      return http.Response('Not Found', 404);
    });

    final api = TransactionApi(client);

    await tester.pumpWidget(
      MaterialApp(
        theme: pocketTheme(),
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: TransactionsPage(api: api),
      ),
    );
    await tester.pumpAndSettle();

    expect(requestedPages, ['0']);
    expect(find.text('22 kết quả trong tháng đã chọn'), findsOneWidget);

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -3000));
    await tester.pumpAndSettle();

    expect(requestedPages, ['0', '1']);
    expect(find.text('Giao dịch trang 2 #22'), findsOneWidget);
  });

  testWidgets('tapping a transaction opens edit mode via AppRouter and sends PATCH', (
    tester,
  ) async {
    Map<String, dynamic>? updatedBody;
    int? updatedId;

    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/categories') {
        return _jsonResponse([
          {
            'id': 1,
            'name': 'Ăn uống',
            'type': 'EXPENSE',
            'isSystem': true,
            'isActive': true,
          },
        ]);
      }

      if (request.method == 'PATCH' &&
          request.url.path == '/api/v1/transactions/10') {
        updatedId = 10;
        updatedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return _jsonResponse({
          'id': 10,
          'userId': 1,
          'categoryId': 1,
          'categoryName': 'Ăn uống',
          'type': 'EXPENSE',
          'amount': updatedBody!['amount'],
          'date': updatedBody!['date'],
          'note': updatedBody!['note'],
        });
      }

      if (request.method == 'GET' &&
          request.url.path == '/api/v1/transactions') {
        return _jsonResponse({
          'content': [
            {
              'id': 10,
              'userId': 1,
              'categoryId': 1,
              'categoryName': 'Ăn uống',
              'type': 'EXPENSE',
              'amount': updatedBody?['amount'] ?? 45000,
              'date': '2026-12-04',
              'note': updatedBody?['note'] ?? 'Cà phê sáng',
            },
          ],
          'page': 0,
          'size': 20,
          'totalElements': 1,
          'totalPages': 1,
        });
      }

      return http.Response('Not Found', 404);
    });

    final api = TransactionApi(client);

    final routesWithoutRoot = Map<String, WidgetBuilder>.of(AppRouter.routes)
      ..remove('/');

    await tester.pumpWidget(
      MaterialApp(
        theme: pocketTheme(),
        routes: routesWithoutRoot,
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: TransactionsPage(api: api),
      ),
    );
    await tester.pumpAndSettle();

    // Tap existing transaction item
    await tester.tap(find.text('Cà phê sáng'));
    await tester.pumpAndSettle();

    expect(find.text('Chỉnh sửa giao dịch'), findsOneWidget);
    expect(find.text('Cập nhật giao dịch'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Cà phê sữa đá');
    await tester.enterText(find.byType(TextFormField).at(1), '50000');

    final updateBtn = find.text('Cập nhật giao dịch');
    await tester.ensureVisible(updateBtn);
    await tester.tap(updateBtn);
    await tester.pumpAndSettle();

    expect(updatedId, 10);
    expect(updatedBody, isNotNull);
    expect(updatedBody!['amount'], 50000.0);
    expect(updatedBody!['note'], 'Cà phê sữa đá');
    expect(find.text('Cà phê sữa đá'), findsOneWidget);
  });
}

http.Response _jsonResponse(Object body, {int statusCode = 200}) =>
    http.Response(
      jsonEncode(body),
      statusCode,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
