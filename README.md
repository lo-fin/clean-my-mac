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

## Build, chạy & release
```bash
make build              # Build universal build/Mac Cleaner.app (arm64 + x86_64)
make build-dmg          # Đóng gói DMG + SHA256SUMS.txt vào dist/
make build-macos-local  # Build, cài vào /Applications/Mac Cleaner.app và mở ngay
make tag-patch          # Tạo tag semver tiếp theo & push để trigger GitHub Release
make release-mac        # Build DMG tại máy & đăng trực tiếp lên GitHub Releases
```
Để quét đầy đủ (Thùng rác, Containers…): System Settings → Privacy & Security → **Full Disk Access** → thêm Mac Cleaner.
