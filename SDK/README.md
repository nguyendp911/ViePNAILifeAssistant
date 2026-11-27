# ViePN Plugin SDK 0.3.0

Dành cho AI bên ngoài và lập trình viên. Plugin là JSON khai báo; không chạy Python, JS hoặc Swift tải từ file.

1. Gửi Plugins/AI-PROMPT.txt và SDK/actions.json cho AI cùng yêu cầu.
2. Yêu cầu AI xuất file .viepnplugin (JSON UTF-8, schema 1).
3. Trên Windows/macOS/Linux có Python 3, chạy: python SDK/validate_plugin.py file.viepnplugin
4. Chuyển file sang iPhone, vào Thư viện → Thêm plugin từ file → xem trước → cài.

Schema: SDK/plugin.schema.json; danh mục action: SDK/actions.json. Validator kiểm tra tĩnh trước khi nhập, không thay thế kiểm tra runtime của app; quy tắc độ dài Unicode hoặc URL có thể khác Swift. Ví dụ tại SDK/examples. UUID plugin giữ nguyên khi cập nhật; tăng revision. Plugin sử dụng action mới cần app 0.3.0; plugin 0.2.0 vẫn dùng schema 1.

## Luồng dữ liệu
Mỗi action nhận đầu ra chuỗi từ bước trước. {{input}} và {{var:name}} là tham số chèn, không đánh giá mã. setVariable lưu đầu ra, getVariable đọc; biến chỉ tồn tại trong lần chạy. ifContainsSkip/ifEqualsSkip bỏ qua extra bước kế tiếp khi điều kiện sai, không nhảy lùi. Khi sắp xếp lại bước phải kiểm tra lại số bước bỏ qua. repeatText lặp văn bản, không lặp hành động. Giới hạn 50 bước, 1 MB đầu ra và bộ nhớ biến, 2 MB file. Clipboard, mạng, mở URL luôn yêu cầu xác nhận. Mô phỏng không thực hiện tác vụ bên ngoài.
