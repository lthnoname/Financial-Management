# Sprint 4 — TV4 — Lý Thế An

Theo [tab Sprint 4](https://docs.google.com/spreadsheets/d/1Q0_X644qW-SgJUHJzzE2laDw08SsSjj-jvhWLcbZ2qM/edit?gid=1691193422), phần TV4 là API Ngân sách (FR-15, FR-16, FR-17). Code được phát triển trên nhánh `An`, sau khi cập nhật `main` tại `0d72161` ngày 09/12/2026.

## API cho giao diện Ngân sách

Các API yêu cầu `Authorization: Bearer <accessToken>`. Tài khoản lấy từ JWT; `X-User-Id` không thể thay đổi chủ sở hữu.

| Method | Endpoint | Kết quả |
| --- | --- | --- |
| GET | `/api/v1/budgets` | Toàn bộ ngân sách của tài khoản, tháng mới nhất trước |
| GET | `/api/v1/budgets?month=2026-12` | Ngân sách của một tháng, trả mảng rỗng khi chưa có |
| GET | `/api/v1/budgets/{id}` | Chi tiết và tiến độ ngân sách |
| POST | `/api/v1/budgets` | Tạo mới, trả `201` cùng tiến độ |
| PATCH | `/api/v1/budgets/{id}` | Sửa hạn mức và trả tiến độ mới |
| DELETE | `/api/v1/budgets/{id}` | Xóa ngân sách, trả `204`, giữ nguyên giao dịch |

POST:

```json
{"month":"2026-12","categoryId":3,"limitAmount":3000000}
```

PATCH chỉ cập nhật hạn mức:

```json
{"limitAmount":3500000}
```

Ví dụ response khi đã chi 2.500.000 trên hạn mức 3.000.000:

```json
{
  "id": 10,
  "month": "2026-12",
  "categoryId": 3,
  "categoryName": "Ăn uống",
  "limitAmount": 3000000.00,
  "spentAmount": 2500000.00,
  "remainingAmount": 500000.00,
  "usagePercentage": 83.33,
  "warningStatus": "NEAR_LIMIT"
}
```

- `spentAmount`: tổng giao dịch chi của cùng tài khoản, danh mục và tháng, gồm ngày đầu/cuối tháng; bỏ qua giao dịch đã xóa mềm.
- `remainingAmount = limitAmount - spentAmount`; giá trị âm cho biết vượt bao nhiêu.
- `usagePercentage = spentAmount / limitAmount * 100`, làm tròn 2 chữ số thập phân, có thể vượt 100%.
- `warningStatus`: `NORMAL` dưới 80%, `NEAR_LIMIT` từ 80% đến dưới 100%, `EXCEEDED` từ 100% trở lên. Giao diện có thể dùng các trạng thái này để tô màu thanh tiến độ.
- Sau khi thêm/sửa/đổi ngày/đổi danh mục/xóa mềm giao dịch, gọi lại GET để nhận số liệu hiện tại. Không có tổng chi lưu đệm cần cập nhật thủ công.

## Quy tắc và mã lỗi

- Ngân sách dành cho danh mục `EXPENSE` đang hoạt động, thuộc tài khoản đăng nhập. Danh mục mặc định của tài khoản cũng dùng được.
- Mỗi tài khoản/danh mục/tháng có một ngân sách. Trùng kỳ trả `409`, kể cả hai yêu cầu tạo đồng thời; ràng buộc unique trong database bảo vệ quy tắc này.
- Hạn mức từ `0.01` đến `9999999999999.99`, tối đa 2 chữ số thập phân. Dữ liệu thiếu/sai trả `400`.
- Tháng định dạng `YYYY-MM`, năm `0001`–`9999`. Ngày đầu/cuối tháng tự tính, có hỗ trợ tháng 2 năm nhuận.
- Ngân sách có sẵn vẫn xem/sửa hạn mức/xóa được khi danh mục bị vô hiệu hóa; không tạo thêm ngân sách cho danh mục đó.
- Thiếu/sai token: `401`. Ngân sách/danh mục của tài khoản khác: `403`. ID không tồn tại: `404`.
- Danh mục đang có ngân sách không được xóa (`409`); xóa ngân sách không xóa giao dịch hoặc danh mục.

## Database và truy vấn

Migration `V8__enforce_monthly_budget_uniqueness.sql` bổ sung unique index theo tài khoản/danh mục/ngày đầu tháng và kiểm tra kỳ trọn tháng. Không sửa migration V1–V7. Nếu database cũ có ngân sách trùng hoặc kỳ không theo tháng, cần xử lý các bản ghi đó trước khi chạy V8; migration không tự xóa hay gộp dữ liệu.

GET danh sách lấy ngân sách và tổng chi trong **một truy vấn SQL**, dùng lateral aggregate với điều kiện `user_id`, `category_id`, khoảng ngày, `is_deleted = FALSE`. Truy vấn tận dụng partial index `idx_transactions_user_category_date_active` đã có từ V6, tránh gọi thêm một API/truy vấn từ ứng dụng cho từng ngân sách.

## Chạy thử từng bước

1. Chạy PostgreSQL và cấu hình các biến `SPRING_DATASOURCE_URL`, `SPRING_DATASOURCE_USERNAME`, `SPRING_DATASOURCE_PASSWORD` cho database của bạn.
2. Vào thư mục `backend`, chạy `./mvnw.cmd spring-boot:run`; Flyway tự chạy V8.
3. Mở `http://localhost:8080/swagger-ui.html`, đăng nhập bằng tài khoản đã xác minh, sao chép access token vào **Authorize**.
4. Gọi `GET /api/v1/categories`, chọn ID danh mục `EXPENSE` có `isActive: true`.
5. Tạo ngân sách bằng POST; gọi lại POST với cùng tháng/danh mục để thấy `409`.
6. Tạo giao dịch chi trong tháng đó, gọi GET ngân sách để kiểm tra số đã chi/còn lại/phần trăm.
7. PATCH hạn mức, sau đó sửa/xóa mềm giao dịch và gọi lại GET; số liệu phải thay đổi tương ứng.
8. DELETE ngân sách; GET chi tiết trả `404`, giao dịch vẫn còn.

`Sprint4BudgetIntegrationTest` dùng PostgreSQL và JWT thật để kiểm tra CRUD, trùng kỳ đồng thời, quyền sở hữu, validation, tháng nhuận, các mốc cảnh báo, tính lại sau sửa/xóa giao dịch và bảo vệ danh mục đang dùng.

Kiểm tra cục bộ ngày 11/12/2026:

- Biên dịch backend và toàn bộ test thành công.
- 13 test không cần database đạt: `BudgetResponseTest`, `TransactionServiceTest`, `ApiAuthorizationTest`.
- PostgreSQL nhúng (PGlite/WASM) chạy được V1–V8, giữ ngân sách có sẵn, chặn trùng/sai kỳ, và đối chiếu tổng chi chính xác với 10.000 giao dịch, gồm lọc tài khoản/ngày/xóa mềm.
- Docker/PostgreSQL server cục bộ bị môi trường chạy chặn; kiểm thử tích hợp HTTP/database đầy đủ cần PostgreSQL server. Workflow CI hiện có cung cấp PostgreSQL 16 và chạy `./mvnw -B test`.

Phần TV4 cung cấp backend và hợp đồng API. UI Ngân sách thuộc phần TV3; module báo cáo/CSV/PDF không nằm trong phần việc này.
