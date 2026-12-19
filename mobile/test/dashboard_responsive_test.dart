import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/app.dart';
import 'package:mobile/core/network/session_manager.dart';

void main() {
  setUp(() {
    SessionManager.instance.clear();
  });

  List<Map<String, dynamic>> sampleTransactions() {
    final now = DateTime.now();
    String iso(int monthsAgo, int day) {
      final d = DateTime(now.year, now.month - monthsAgo, day);
      return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    }

    return [
      {
        'id': 1,
        'type': 'INCOME',
        'amount': 125000000,
        'categoryName': 'Lương',
        'date': iso(0, 5),
        'note': 'Lương tháng hiện tại và thưởng quý rất dài để kiểm tra cắt chữ',
      },
      {
        'id': 2,
        'type': 'EXPENSE',
        'amount': 4850000,
        'categoryName': 'Tiền thuê nhà và điện nước sinh hoạt tháng 12',
        'date': iso(0, 8),
        'note': 'Thanh toán tiền phòng và dịch vụ chung cư',
      },
      {
        'id': 3,
        'type': 'EXPENSE',
        'amount': 950000,
        'categoryName': 'Ăn uống',
        'date': iso(0, 12),
        'note': 'Ăn trưa cùng nhóm dự án PocketBudget',
      },
      {
        'id': 4,
        'type': 'INCOME',
        'amount': 32000000,
        'categoryName': 'Lương',
        'date': iso(2, 5),
        'note': 'Thu nhập tháng trước',
      },
      {
        'id': 5,
        'type': 'EXPENSE',
        'amount': 11500000,
        'categoryName': 'Mua sắm',
        'date': iso(2, 14),
        'note': 'Mua thiết bị làm việc',
      },
      {
        'id': 6,
        'type': 'EXPENSE',
        'amount': 6400000,
        'categoryName': 'Di chuyển',
        'date': iso(4, 18),
        'note': 'Vé máy bay công tác',
      },
    ];
  }

  MockClient mockDashboardClient({
    bool Function()? shouldFailTransactions,
  }) {
    return MockClient((request) async {
      if (request.url.path == '/api/v1/categories') {
        return http.Response(
          jsonEncode([
            {'id': 1, 'name': 'Ăn uống', 'type': 'EXPENSE', 'isActive': true},
            {'id': 2, 'name': 'Lương', 'type': 'INCOME', 'isActive': true},
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/transactions') {
        if (shouldFailTransactions?.call() ?? false) {
          return http.Response(
            jsonEncode({'message': 'Không thể kết nối máy chủ.'}),
            500,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(
          jsonEncode({'content': sampleTransactions()}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('{}', 200);
    });
  }

  testWidgets(
    'Dashboard renders without overflow across 7 device sizes (Demo & populated)',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const viewports = [
        Size(320, 568),
        Size(360, 800),
        Size(375, 812),
        Size(430, 932),
        Size(812, 375),
        Size(768, 1024),
        Size(1280, 800),
      ];

      for (final size in viewports) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        // 1. Demo / Empty state
        SessionManager.instance.clear();
        await tester.pumpWidget(const FinanceApp());
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Demo Dashboard overflowed at $size',
        );
        expect(find.text('Dòng tiền ròng'), findsOneWidget);

        // 2. Populated authenticated state with long category names & large amounts
        SessionManager.instance.setAuthTokens(
          accessToken: 'jwt-test',
          refreshToken: 'refresh-test',
        );
        SessionManager.instance.updateFromProfileJson({
          'identifier': 'khoa_nfr09',
          'fullName': 'Trần Lê Anh Khoa Nguyễn Hoàng Long',
          'currency': 'VND',
          'timezone': 'Asia/Ho_Chi_Minh',
        });

        await http.runWithClient(
          () async {
            await tester.pumpWidget(const FinanceApp());
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Populated Dashboard overflowed at $size',
            );
            expect(find.text('Dòng tiền ròng'), findsOneWidget);
            expect(find.text('Nhịp tài chính'), findsOneWidget);
            expect(find.text('Ngân sách tháng'), findsOneWidget);
          },
          () => mockDashboardClient(),
        );
      }
    },
  );

  testWidgets(
    'Dashboard remains readable without overflow at 1.4x accessibility text scale',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SessionManager.instance.setAuthTokens(
        accessToken: 'jwt-test',
        refreshToken: 'refresh-test',
      );
      SessionManager.instance.updateFromProfileJson({
        'identifier': 'khoa_nfr09',
        'fullName': 'Trần Lê Anh Khoa',
      });

      for (final size in const [
        Size(360, 800),
        Size(375, 812),
        Size(1280, 800),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await http.runWithClient(
          () async {
            await tester.pumpWidget(
              MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: const TextScaler.linear(1.4),
                ),
                child: const FinanceApp(),
              ),
            );
            await tester.pumpAndSettle();
            final err = tester.takeException();
            expect(
              err,
              isNull,
              reason: 'Dashboard overflowed at $size with 1.4x text scale: $err',
            );
          },
          () => mockDashboardClient(),
        );
      }
    },
  );

  testWidgets(
    'Dashboard shows error state when API fails and recovers on retry',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;

      SessionManager.instance.setAuthTokens(
        accessToken: 'jwt-test',
        refreshToken: 'refresh-test',
      );

      var fail = true;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(const FinanceApp());
          await tester.pumpAndSettle();

          expect(find.text('Không thể tải dữ liệu Dashboard'), findsOneWidget);
          expect(find.text('Thử lại'), findsOneWidget);

          fail = false;
          await tester.tap(find.text('Thử lại'));
          await tester.pumpAndSettle();

          expect(find.text('Dòng tiền ròng'), findsOneWidget);
          expect(find.text('Không thể tải dữ liệu Dashboard'), findsNothing);
        },
        () => mockDashboardClient(shouldFailTransactions: () => fail),
      );
    },
  );
}
