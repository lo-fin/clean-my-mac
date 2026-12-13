# Mac Cleaner

Ứng dụng SwiftUI dọn rác cho macOS 13+.

## Tính năng
- **Dọn rác hệ thống**: Caches, Logs, Xcode DerivedData/Archives/DeviceSupport, Simulator caches,
  cache npm/gradle/pip…, Saved Application State, Downloads, Thùng rác — xem **từng thư mục con**, chọn và xóa.
- **Ứng dụng**: liệt kê app trong /Applications và ~/Applications kèm dung lượng; chọn 1 app để xem
  file còn sót (Application Support, Caches, Preferences, Containers, LaunchAgents…) và gỡ từng phần;
  hoặc đánh dấu nhiều app để gỡ hàng loạt. App đang chạy sẽ được tắt trước khi gỡ.
- **Phân tích thư mục**: duyệt bất kỳ thư mục nào, sắp xếp theo dung lượng, chọn và xóa.

## An toàn
- Mặc định **chuyển vào Thùng rác** (có thể khôi phục). Tick "Xóa vĩnh viễn" nếu muốn xóa hẳn.
- Luôn có hộp thoại xác nhận. Các thư mục hệ thống/quan trọng bị chặn xóa.
- Mục cần quyền admin sẽ hỏi mật khẩu.

## Build & chạy
```bash
./build-app.sh
open "build/Mac Cleaner.app"
# (tuỳ chọn) cp -R "build/Mac Cleaner.app" /Applications/
```
Để quét đầy đủ (Thùng rác, Containers…): System Settings → Privacy & Security → **Full Disk Access** → thêm Mac Cleaner.
