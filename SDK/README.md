# ViePN Plugin SDK 0.6.0

Dành cho AI bên ngoài và lập trình viên. Plugin là JSON khai báo; không chạy Python, JS hoặc Swift tải từ file.

1. Gửi Plugins/AI-PROMPT.txt và SDK/actions.json cho AI cùng yêu cầu.
2. Yêu cầu AI xuất file .viepnplugin (JSON UTF-8, schema 1).
3. Trên Windows/macOS/Linux có Python 3, chạy: python SDK/validate_plugin.py file.viepnplugin
4. Chuyển file sang iPhone, vào Thư viện → Thêm plugin từ file → xem trước → cài.

Schema: SDK/plugin.schema.json; danh mục action: SDK/actions.json. Validator kiểm tra tĩnh trước khi nhập, không thay thế kiểm tra runtime của app; quy tắc độ dài Unicode hoặc URL có thể khác Swift. Ví dụ tại SDK/examples. UUID plugin giữ nguyên khi cập nhật; tăng revision. Plugin sử dụng action mới cần app 0.3.0; plugin 0.2.0 vẫn dùng schema 1.

## Luồng dữ liệu
Mỗi action nhận đầu ra chuỗi từ bước trước. {{input}} và {{var:name}} là tham số chèn, không đánh giá mã. setVariable lưu đầu ra, getVariable đọc; biến chỉ tồn tại trong lần chạy. ifContainsSkip/ifEqualsSkip bỏ qua extra bước kế tiếp khi điều kiện sai, không nhảy lùi. Khi sắp xếp lại bước phải kiểm tra lại số bước bỏ qua. repeatText lặp văn bản, không lặp hành động. Giới hạn 50 bước, 1 MB đầu ra và bộ nhớ biến, 2 MB file. Clipboard, mạng, mở URL luôn yêu cầu xác nhận. Mô phỏng không thực hiện tác vụ bên ngoài.

## Schema 2 và media
- Schema 1 vẫn dùng được; workflow.form phải dùng schema 2. App 0.4.0 mới hỗ trợ schema 2. Xem examples/greeting-form.viepnplugin. 5 kiểu trường: text, multiline, number, toggle, choice; 1–12 trường. Form tạo JSON giá trị chuỗi.
- Tệp do người dùng chọn, copy vào thư mục tạm. Media sử dụng file đầu ra mới nhất nếu có. File gốc không sửa. Có thể chia sẻ file cuối trong Runner; không tự lưu vào Photos. Resize/crop/watermark/convert tái mã hóa ảnh, không giữ mọi EXIF.
- jumpForward hỗ trợ if/else bằng nhảy tới trước; mapLines chỉ lặp thao tác văn bản có giới hạn. callPlugin chỉ gọi plugin thuần không có form, không lồng.
- Tất cả tác vụ file/media/AI/callPlugin cần xác nhận; không thực hiện trong mô phỏng offline. Không có ZIP/unzip, vòng lặp tùy ý hay marketplace từ xa.

## Mini Apps — schema 3
Schema 1/2 giữ hỗ trợ; appearance/database yêu cầu schema 3. 62 action. Theme/icon/subtitle/dashboard, số lượng, tổng tùy chọn, biểu đồ nhỏ, bản ghi. dbAppend/list/count/sum/latest dùng local JSON theo ID cài đặt. Xác nhận từng tác vụ, 500 bản ghi/16 collection/800 KB, atomic write. Không cloud sync; tổng Double không thay thế kế toán chính xác. Xóa riêng hoặc toàn bộ qua UI; cập nhật giữ kho, nhân bản tạo kho mới. SDK Creator xuất prompt .txt; repo chứa schema và validator. Kho offline, không có widget extension hoặc marketplace online.

## Smart Notification Automation 0.6.0
- iOS 27: tạo trigger Notification received trong Apple Shortcuts, chọn đúng app, bộ lọc; truyền Body/Message từ biến thông báo vào App Intent "Xử lý thông báo ViePN", chọn plugin thuần xử lý thông báo. Sau kết quả, thêm Speak Text, chọn tiếng Việt. Bật Automation/chạy tự động theo cài đặt iOS. Không thể tự bật automation hoặc lấy nội dung bị ẩn. Các iOS cũ: SMS/email trigger khi hỗ trợ hoặc nhập thử thủ công.
- 67 action, gồm notificationReceived: Yêu cầu nội dung sự kiện đã truyền qua Apple Shortcuts hoặc nhập thử. Không tự lắng nghe.; notificationBody: Trả nội dung gốc được truyền vào.; regexMatch: value: pattern giới hạn, extra: nhóm 0–9 (mặc định 0). Cần đúng một kết quả không rỗng.; regexReplace: value: pattern giới hạn, extra: chuỗi thay thế literal.; speakText: value: vi-VN mặc định hoặc en-US. Đọc đầu ra, giữ nguyên kết quả; chạy foreground, xác nhận..
- Automation không mở UI, chỉ cho phép một tập action text/logic/regex, không gọi mạng, AI, clipboard, DB, file hoặc speakText. Speak Text của Apple là bước sau, do người dùng cấu hình. speakText trong ViePN dùng AVSpeechSynthesizer khi chạy foreground, cần xác nhận và giọng cài trên thiết bị.
- Regex: pattern literal max 256 UTF-8 byte, input max 8192 byte, không dùng * hoặc + không escape, lặp nhóm, lookaround/backreference; dùng {n,m} max 64 và tích số lựa chọn <=4096, ? cho atom, (?i), (?:...). regexMatch cần đúng một match không rỗng, extra là capture 0–9; regexReplace extra literal, không hỗ trợ $1. Python preflight không thay thế ICU runtime.
- Ví dụ chỉ nhận mẫu có dấu + và số nguyên VND/VNĐ/đ. Không phải bộ nhận diện mọi ngân hàng; không xác minh giao dịch. Không dùng cho OTP, không ghi dữ liệu, không gửi AI. Kiểm tra mẫu thật đã ẩn thông tin riêng. Khi không match hoặc nhiều match, trả lỗi và không đọc tiếp.
- Không thêm Bundle ID, extension hay listener Notification Center.
