# ViePN Shortcuts AI — 0.3.0 Studio & SDK

Ứng dụng tự động hóa native iOS bằng SwiftUI, thay thế dự án ViePN AI Life Assistant trên nhánh main.

## Build và ký
- iOS 17+, Xcode; mở ViePNShortcutsAI.xcodeproj.
- Bundle ID chính giữ nguyên **com.viepn.ailife** (Debug và Release).
- Build number 50 tiếp nối 49 của app cũ; marketing version 0.3.0 là phiên bản sản phẩm mới.
- Chọn Apple Team và provisioning profile thích hợp trong Signing & Capabilities. Không có chứng chỉ hoặc API key trong repo.
- Bản này không có Share Extension riêng, nên không cần đăng ký App ID extension mới. Không sửa App ID cũ trên Apple Developer.
- Chưa kiểm chứng build iOS, Simulator hoặc ký 7 ngày. IPA unsigned cần ký trước khi cài. Sao lưu dữ liệu app cũ trước khi cài đè; không có tính năng chuyển dữ liệu AI Life.

## Tạo và thực thi workflow
- AI Studio: mô tả bằng tiếng Việt, chọn OpenAI hoặc Gemini-compatible API và model; key lưu Keychain theo endpoint. API tính phí riêng.
- AI sinh JSON có cấu trúc; xem trước, chỉnh sửa, kiểm tra rồi lưu. Không tự động thực thi.
- 40 hành động, gồm biến và điều kiện bỏ qua bước, 5 mẫu có sẵn. Mỗi bước nhận đầu ra bước trước; {{input}} thay thế đầu ra đó.
- Xác nhận riêng cho clipboard, mở URL, HTTP. HTTPS, giới hạn dữ liệu và không tự theo redirect.
- App Intents mở ứng dụng và chạy quy trình xử lý dữ liệu thuần; các tác vụ nhạy cảm cần mở app. Chưa xác minh discovery trên iOS.

## Plugin Bridge
- File .viepnplugin là JSON UTF-8 có format, schemaVersion, pluginID (UUID), revision, author (tự khai), workflow.
- Có thể tạo bằng AI bên ngoài: dùng Plugins/AI-PROMPT.txt, thêm yêu cầu, tải file về và chuyển sang iPhone qua Files/AirDrop.
- Thư viện → Thêm plugin từ file → xem thông tin, quyền và toàn bộ bước → xác nhận cài.
- Xuất plugin từ menu của mỗi workflow. Cập nhật giữ UUID, tăng revision, thay thế sau xác nhận. Không tự chạy khi nhập, không tự cấp quyền, không hỗ trợ mã thực thi tùy ý.
- Ba plugin mẫu trong Plugins/. Nhập và chạy không cần API key nếu các hành động được hỗ trợ.

## Kiểm thử
- Chạy swift test tại thư mục gốc (24 unit tests).
- Chạy swiftc -frontend -parse App/App.swift Sources/WorkflowCore/Core.swift để kiểm tra cú pháp.
- Chưa kiểm chứng API thực, SwiftUI/App Intents với iOS SDK hoặc file association trên iPhone.

## Phạm vi
Chưa có vòng lặp tác vụ, đồ thị node tự do, đa phương tiện, chạy nền, marketplace, widget hoặc Share Extension. Không tạo file Apple .shortcut gốc. Không nhập thông tin bí mật vào prompt hoặc plugin.

## V0.3.0
- SDK JSON Schema, danh mục 40 hành động, trình kiểm tra Python offline, hai plugin ví dụ nâng cao. Xem SDK/README.md.
- Biến cục bộ, điều kiện bỏ qua bước về phía trước, thao tác số, JSON path và văn bản.
- Sơ đồ workflow dạng dọc, sắp xếp bằng nút di chuyển, kiểm tra cấu trúc và mô phỏng không có tác vụ ngoại vi.
- AI Repair gửi workflow sau xác nhận, xem bản đề xuất trước khi áp dụng vào editor. Lưu riêng sau khi duyệt. Không gửi dữ liệu đầu vào chạy thử. API cần key thật.
- Không đổi Bundle ID, không thêm extension. Phiên bản mới chưa được kiểm chứng build iOS.
