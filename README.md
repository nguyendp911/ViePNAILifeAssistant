# ViePN Shortcuts AI — 0.5.0 Mini App Platform

Ứng dụng tự động hóa native iOS bằng SwiftUI, thay thế dự án ViePN AI Life Assistant trên nhánh main.

## Build và ký
- iOS 17+, Xcode; mở ViePNShortcutsAI.xcodeproj.
- Bundle ID chính giữ nguyên **com.viepn.ailife** (Debug và Release).
- Build number 52 tiếp nối 51 của app cũ; marketing version 0.5.0 là phiên bản sản phẩm mới.
- Chọn Apple Team và provisioning profile thích hợp trong Signing & Capabilities. Không có chứng chỉ hoặc API key trong repo.
- Bản này không có Share Extension riêng, nên không cần đăng ký App ID extension mới. Không sửa App ID cũ trên Apple Developer.
- Chưa kiểm chứng build iOS, Simulator hoặc ký 7 ngày. IPA unsigned cần ký trước khi cài. Sao lưu dữ liệu app cũ trước khi cài đè; không có tính năng chuyển dữ liệu AI Life.

## Tạo và thực thi workflow
- AI Studio: mô tả bằng tiếng Việt, chọn OpenAI hoặc Gemini-compatible API và model; key lưu Keychain theo endpoint. API tính phí riêng.
- AI sinh JSON có cấu trúc; xem trước, chỉnh sửa, kiểm tra rồi lưu. Không tự động thực thi.
- 62 hành động, gồm biến, điều kiện, form, media, AI và lưu dữ liệu, 5 mẫu có sẵn. Mỗi bước nhận đầu ra bước trước; {{input}} thay thế đầu ra đó.
- Xác nhận riêng cho clipboard, mở URL, HTTP. HTTPS, giới hạn dữ liệu và không tự theo redirect.
- App Intents mở ứng dụng và chạy quy trình xử lý dữ liệu thuần; các tác vụ nhạy cảm cần mở app. Chưa xác minh discovery trên iOS.

## Plugin Bridge
- File .viepnplugin là JSON UTF-8 có format, schemaVersion, pluginID (UUID), revision, author (tự khai), workflow.
- Có thể tạo bằng AI bên ngoài: dùng Plugins/AI-PROMPT.txt, thêm yêu cầu, tải file về và chuyển sang iPhone qua Files/AirDrop.
- Thư viện → Thêm plugin từ file → xem thông tin, quyền và toàn bộ bước → xác nhận cài.
- Xuất plugin từ menu của mỗi workflow. Cập nhật giữ UUID, tăng revision, thay thế sau xác nhận. Không tự chạy khi nhập, không tự cấp quyền, không hỗ trợ mã thực thi tùy ý.
- Ba plugin mẫu trong Plugins/. Nhập và chạy không cần API key nếu các hành động được hỗ trợ.

## Kiểm thử
- Chạy swift test tại thư mục gốc (44 unit tests).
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

## V0.4.0
- Dynamic UI: plugin form schema 2 với 5 loại trường native và Form Designer, dữ liệu JSON. Schema 1 vẫn tương thích.
- File/media: UTF-8, metadata tệp, bản sao đổi tên, JPEG/PNG, resize, crop, watermark, OCR, metadata ảnh, thumbnail, cắt video, M4A. Chọn file từ Files; file đầu ra tạm và chia sẻ; không sửa tệp gốc. Ảnh tái mã hóa có thể mất metadata.
- AI action dùng provider/model đã cấu hình, xác nhận trước gửi. Gọi plugin thuần dữ liệu bằng UUID, không gọi lồng. Nhập plugin HTTPS với preview và xác nhận. Không tự cập nhật.
- Logic if/else qua jumpForward và mapLines giới hạn 1000 dòng. Optimizer đề xuất xóa bước thuần trùng liên tiếp, không sửa workflow có nhảy bước. AI Repair cũ vẫn hỗ trợ sửa theo yêu cầu.
- Chưa có vòng lặp hành động tổng quát, ZIP/unzip, marketplace, graph editor tự do, Photos library integration, hoặc iOS background automation. Build và chạy iPhone chưa xác minh.

## V0.5.0
- Mini App Design Studio: 6 theme, 8 icon, header, dashboard và form. Schema 3; schema 1/2 giữ hỗ trợ.
- Plugin Store offline 5 mẫu: sổ chi tiêu, nhật ký, sổ công việc, Photo Quick Studio, Text Lab. Preview/cài/cài lại cùng ID. Không server marketplace.
- Plugin Database riêng từng workflow: 5 action, JSON atomic, file protection, 500 bản ghi/16 collection/800 KB. Dashboard số lượng, tổng, chart 7 bản ghi và dữ liệu mới. Quản lý, xóa và chia sẻ dữ liệu. Nhân bản không copy kho. Không cloud sync; tổng Double không thay thế kế toán.
- AI Architect prompt tạo form, appearance, dashboard và steps; SDK Creator xuất .txt; repo có schema/validator. AI cần API key.
- Giữ com.viepn.ailife, build 52. Không tạo App ID widget/Share Extension. Chưa xác minh build, test iPhone hay ký IPA.

## V0.5.1 — Home Screen Launcher
- Menu từng workflow → Đưa ra màn hình chính. Hướng dẫn mở Apple Shortcuts editor, chọn App Intent Mở plugin ViePN và plugin, sau đó Add to Home Screen. Tùy chỉnh icon/tên trong Apple Shortcuts.
- Fallback URL viepnshortcuts://open/<installed-workflow-UUID>, copy từ màn hình hướng dẫn và dùng Open URLs trong Shortcuts. URL chỉ mở Runner, không tự chạy, không nhận lệnh hoặc input. File import vẫn dùng file URL.
- UUID cài đặt ổn định khi đổi tên hoặc cập nhật, không dựa trên tên. Mất ID khi xóa/cài lại hoặc nhân bản; tạo lại shortcut nếu cần.
- Không thêm widget/extension hoặc Bundle ID mới; iOS yêu cầu người dùng xác nhận thêm biểu tượng trong Apple Shortcuts. Build 53, version 0.5.1. Chưa xác minh App Intent discovery hoặc cold/warm launch trên iPhone.

## Smart Notification Automation 0.6.0
- iOS 27: tạo trigger Notification received trong Apple Shortcuts, chọn đúng app, bộ lọc; truyền Body/Message từ biến thông báo vào App Intent "Xử lý thông báo ViePN", chọn plugin thuần xử lý thông báo. Sau kết quả, thêm Speak Text, chọn tiếng Việt. Bật Automation/chạy tự động theo cài đặt iOS. Không thể tự bật automation hoặc lấy nội dung bị ẩn. Các iOS cũ: SMS/email trigger khi hỗ trợ hoặc nhập thử thủ công.
- 67 action, gồm notificationReceived: Yêu cầu nội dung sự kiện đã truyền qua Apple Shortcuts hoặc nhập thử. Không tự lắng nghe.; notificationBody: Trả nội dung gốc được truyền vào.; regexMatch: value: pattern giới hạn, extra: nhóm 0–9 (mặc định 0). Cần đúng một kết quả không rỗng.; regexReplace: value: pattern giới hạn, extra: chuỗi thay thế literal.; speakText: value: vi-VN mặc định hoặc en-US. Đọc đầu ra, giữ nguyên kết quả; chạy foreground, xác nhận..
- Automation không mở UI, chỉ cho phép một tập action text/logic/regex, không gọi mạng, AI, clipboard, DB, file hoặc speakText. Speak Text của Apple là bước sau, do người dùng cấu hình. speakText trong ViePN dùng AVSpeechSynthesizer khi chạy foreground, cần xác nhận và giọng cài trên thiết bị.
- Regex: pattern literal max 256 UTF-8 byte, input max 8192 byte, không dùng * hoặc + không escape, lặp nhóm, lookaround/backreference; dùng {n,m} max 64 và tích số lựa chọn <=4096, ? cho atom, (?i), (?:...). regexMatch cần đúng một match không rỗng, extra là capture 0–9; regexReplace extra literal, không hỗ trợ $1. Python preflight không thay thế ICU runtime.
- Ví dụ chỉ nhận mẫu có dấu + và số nguyên VND/VNĐ/đ. Không phải bộ nhận diện mọi ngân hàng; không xác minh giao dịch. Không dùng cho OTP, không ghi dữ liệu, không gửi AI. Kiểm tra mẫu thật đã ẩn thông tin riêng. Khi không match hoặc nhiều match, trả lỗi và không đọc tiếp.
- Không thêm Bundle ID, extension hay listener Notification Center.

Build 54, marketing version 0.6.0. Chưa xác minh iOS build/App Intent/giọng đọc/thông báo thật.

## V0.6.1 — Home Screen Studio
- Từ menu từng plugin → Đưa ra màn hình chính: sửa tên, theme (6), icon (8), style (gradient/solid/minimal), chọn ảnh PhotosPicker, preview PNG 180x180, AI đề xuất theme/icon qua provider text đã có. AI không sinh ảnh mới, không gửi ảnh cá nhân.
- Batch: chọn tối đa 20 plugin, tạo một file .mobileconfig chỉ chứa Web Clip có thể gỡ; icon mặc định theo plugin. Xuất/Share file; người dùng tải qua Mail hoặc Safari và xác nhận cài trong Settings. Không MDM, VPN, chứng chỉ, restrictions hay tự cài profile. Profile không ký. Deep link custom scheme từ Web Clip cài thủ công chưa xác minh; TargetApplicationBundleIdentifier chỉ dùng MDM nên cố ý không thêm. Không đảm bảo Web Clip mở app trên mọi iOS. 
- Quick Actions native: ghim tối đa 4 plugin, nhấn giữ icon ViePN; SceneDelegate xử lý cold/warm launch bằng UUID, không chạy tác vụ tự động. Không cần profile hoặc Apple Shortcuts. Giữ fallback Apple Shortcuts cũ.
- Giữ Bundle ID com.viepn.ailife, build 55, version 0.6.1. SDK vẫn 0.6.0 / 67 action. Chưa kiểm thử build hoặc thiết bị iOS.
- Apple references: https://developer.apple.com/documentation/devicemanagement/webclip ; https://support.apple.com/en-us/102400 ; https://developer.apple.com/documentation/uikit/add-home-screen-quick-actions .
