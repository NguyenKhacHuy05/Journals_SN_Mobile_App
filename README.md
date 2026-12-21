# LoginNote — Social Journaling, Notes & Messaging App

Ứng dụng **Nhật ký cá nhân, Ghi chú & Mạng xã hội nhắn tin** được xây dựng theo mô hình Full-Stack với **Flutter** (Frontend) và **Flask + PostgreSQL** (Backend), mang phong cách thiết kế **Glassmorphism Dark Mode** hiện đại và đồng bộ.

---

## Tính năng nổi bật

### 1. Xác thực & Tài khoản
- Đăng nhập bảo mật bằng **JWT** (lưu trữ an toàn với `flutter_secure_storage`).
- Quên mật khẩu & đặt lại mật khẩu qua mã **OTP**.
- Đổi mật khẩu, xem hồ sơ cá nhân và cập nhật ảnh đại diện (cắt ảnh trước khi lưu).
- Phân quyền người dùng & tạo tài khoản mới dành cho **Admin**.

### 2. Ghi chú & Nhật ký cá nhân
- **Ghi chú (Notes):** Tạo, chỉnh sửa (HTML), xóa và tìm kiếm ghi chú.
- **Nhật ký (Journals):** Lưu trữ theo ngày, tâm trạng (*Tích cực, Năng suất, Bình yên, Biết ơn, Suy tư*), đính kèm hình ảnh, bản ghi âm và danh sách việc cần làm (`todos`).
- **Quyền riêng tư linh hoạt:** `Công khai`, `Người theo dõi`, `Bạn bè` hoặc `Riêng tư`.
- **Lịch (Calendar):** Theo dõi nhật ký trực quan theo thời gian.

### 3. Cộng đồng & Tương tác xã hội
- Bảng tin công khai với bộ lọc **Tất cả / Theo dõi / Bạn bè**, lọc theo tâm trạng và tìm kiếm thành viên / bài viết.
- Theo dõi người dùng, kết bạn hai chiều (mutual friends) và xem **Hồ sơ công khai**.
- Thả tim bài viết, xem danh sách người đã thích.
- **Hệ thống thông báo:** Cập nhật tự động số lượng thông báo và tin nhắn chưa đọc.

### 4. Nhắn tin trực tiếp (Direct Messaging)
- Danh sách hội thoại với bộ lọc **Tất cả / Chưa đọc / Bạn bè** và tìm kiếm nhanh.
- Hiển thị trạng thái **Đã gửi (`✓`) / Đã xem (`✓✓`)** kèm thời điểm đối phương đọc tin.
- Hỗ trợ đa phương tiện:
  - Gửi **hình ảnh** (chọn từ thư viện / chụp camera) và xem toàn màn hình.
  - **Ghi âm thoại** trực tiếp và phát lại ngay trong khung chat.
  - Gửi **Sticker** biểu cảm cỡ lớn và ảnh động **GIF** (tìm kiếm theo từ khóa hoặc dán URL).
- Tương tác nâng cao: **Trả lời trích dẫn**, **thả cảm xúc** (`❤️ 👍 😂 😮 😢`), **chỉnh sửa tin nhắn** văn bản và **thu hồi tin nhắn**.

### 5. Bình luận nhật ký đa phương tiện
- Dùng chung `JournalCommentsSheet` cho cả **Bảng tin cộng đồng** và **Chi tiết nhật ký**.
- Hỗ trợ đầy đủ **văn bản, hình ảnh, ghi âm thoại, Sticker, GIF, trả lời trích dẫn, thả cảm xúc, chỉnh sửa và xóa bình luận** (người viết hoặc chủ bài viết).

---

## Công nghệ sử dụng

### Backend
- **Python / Flask**
- **Flask-JWT-Extended** (Xác thực JWT)
- **Flask-CORS** (Hỗ trợ kết nối Flutter Web / Mobile)
- **SQLAlchemy & PostgreSQL** (Quản lý cơ sở dữ liệu & auto-migration cột)

### Frontend
- **Flutter & Dart** (Dark Mode, Material 3, Glassmorphism)
- `http` — Gọi REST API
- `flutter_secure_storage` — Lưu trữ JWT token an toàn
- `image_picker` — Chọn và chụp ảnh
- `record` & `audioplayers` — Ghi âm và phát tin nhắn thoại / bình luận thoại
- `path_provider` — Xử lý đường dẫn file tạm cho ghi âm
- `google_fonts` — Font `Be Vietnam Pro` hỗ trợ tiếng Việt + fallback `Noto Color Emoji`

---

## Cấu trúc thư mục

```text
SN-Journals(mobile)/
├── BackEnd/                              # Flask REST API server
│   ├── .venv/                            # Môi trường ảo Python
│   ├── __pycache__/                      # Bộ nhớ đệm bytecode Python
│   ├── uploads/                          # Lưu trữ file ảnh, ghi âm tải lên
│   ├── app.py                            # Khởi tạo server, routes & API chính
│   ├── config.py                         # Cấu hình kết nối DB, JWT, mail...
│   ├── migrate_images.py                 # Script chuyển đổi/migration hình ảnh
│   ├── models.py                         # SQLAlchemy models (User, Journal, Message, JournalComment...)
│   └── requirements.txt                  # Danh sách thư viện Python
│
├── Database/                             # Cơ sở dữ liệu
│   └── schema.sql                        # File SQL cấu trúc bảng & lược đồ DB
│
└── FrontEnd/                             # Ứng dụng Flutter (Mobile / Web / Desktop)
    ├── android/                          # Cấu hình nền tảng Android
    ├── ios/                              # Cấu hình nền tảng iOS
    ├── web/                              # Cấu hình nền tảng Web
    ├── windows/                          # Cấu hình nền tảng Windows
    ├── macos/                            # Cấu hình nền tảng macOS
    ├── linux/                            # Cấu hình nền tảng Linux
    ├── test/                             # Thư mục kiểm thử (unit/widget test)
    ├── lib/
    │   ├── main.dart                     # Khởi tạo app, theme Dark Mode & font
    │   ├── screens/
    │   │   ├── login_screen.dart             # Đăng nhập
    │   │   ├── forgot_password_screen.dart   # Quên & đặt lại mật khẩu (OTP)
    │   │   ├── home_screen.dart              # Điều hướng chính (Bottom Nav Bar)
    │   │   ├── community_feed_screen.dart    # Bảng tin cộng đồng
    │   │   ├── journal_screen.dart           # Danh sách nhật ký & ghi chú
    │   │   ├── journal_editor_screen.dart    # Soạn/chỉnh sửa nhật ký
    │   │   ├── journal_detail_screen.dart    # Chi tiết nhật ký & bình luận
    │   │   ├── note_editor_screen.dart       # Soạn/chỉnh sửa ghi chú
    │   │   ├── calendar_screen.dart          # Lịch nhật ký
    │   │   ├── conversations_screen.dart     # Danh sách hội thoại tin nhắn
    │   │   ├── chat_screen.dart              # Chi tiết cuộc trò chuyện 1-1
    │   │   ├── notifications_screen.dart     # Thông báo
    │   │   └── public_profile_screen.dart    # Hồ sơ người dùng công khai
    │   ├── services/
    │   │   └── api_service.dart              # Kết nối REST API với Flask
    │   └── widgets/
    │       ├── avatar_crop_dialog.dart       # Hộp thoại cắt ảnh đại diện
    │       ├── glass_text.dart               # Text gradient Glassmorphism
    │       ├── journal_comments_sheet.dart   # Bottom sheet bình luận đa phương tiện
    │       └── journal_speed_dial_fab.dart   # Nút thao tác nhanh
    ├── analysis_options.yaml             # Cấu hình lint Dart/Flutter
    ├── login.iml                         # File dự án IDE
    ├── pubspec.yaml                      # Khai báo dependencies & assets
    ├── pubspec.lock                      # Khóa phiên bản packages
    └── README.md
```
```

---

## Hướng dẫn cài đặt & chạy dự án

### 1. Clone repository
```bash
git clone [https://github.com/](https://github.com/)<tai-khoan-cua-ban>/<ten-repo>.git
cd <ten-repo>
```

### 2. Chạy Backend (Flask + PostgreSQL)
```bash
# Tạo và kích hoạt môi trường ảo (khuyến nghị)
python -m venv venv
venv\Scripts\activate      # Windows
# source venv/bin/activate  # macOS / Linux

# Cài đặt thư viện
pip install flask flask-sqlalchemy flask-jwt-extended flask-cors psycopg2-binary

# Khởi động server (tự động tạo bảng và cập nhật cột mới)
python app.py
```
Mặc định backend chạy tại: `http://127.0.0.1:5000`

> **Lưu ý:** Đảm bảo PostgreSQL đã được khởi chạy và cấu hình đúng `SQLALCHEMY_DATABASE_URI` trong `app.py`.

### 3. Chạy Frontend (Flutter)
```bash
# Cài đặt packages
flutter pub get

# Chạy ứng dụng (Web / Chrome hoặc thiết bị đã kết nối)
flutter run -d chrome
```

> **Lưu ý cấu hình `baseUrl` trong `lib/services/api_service.dart`:**
> - **Flutter Web / Desktop:** `http://127.0.0.1:5000/api`
> - **Android Emulator:** `http://10.0.2.2:5000/api`
> - **Thiết bị thật (cùng mạng Wi-Fi):** `http://<IP-LAN-may-tinh>:5000/api`

---

## Các API chính

| Nhóm | Method | Endpoint | Mô tả |
| :--- | :--- | :--- | :--- |
| **Auth** | `POST` | `/api/login` | Đăng nhập, nhận JWT token |
| **Auth** | `POST` | `/api/auth/forgot-password` | Gửi mã OTP đặt lại mật khẩu |
| **Auth** | `POST` | `/api/auth/reset-password` | Đặt lại mật khẩu bằng OTP |
| **Profile** | `GET` | `/api/profile` | Lấy thông tin cá nhân |
| **Profile** | `PUT` | `/api/profile/avatar` | Cập nhật ảnh đại diện |
| **Notes** | `GET/POST/PUT/DELETE` | `/api/notes` | Quản lý ghi chú cá nhân |
| **Journals** | `GET/POST/PUT/DELETE` | `/api/journals` | Quản lý nhật ký cá nhân |
| **Feed** | `GET` | `/api/feed` | Bảng tin cộng đồng (phân trang, lọc) |
| **Social** | `POST` | `/api/users/<id>/follow` | Theo dõi / hủy theo dõi |
| **Social** | `POST` | `/api/journals/<id>/react` | Thả tim / bỏ thích nhật ký |
| **Comments** | `GET/POST` | `/api/journals/<id>/comments` | Lấy / đăng bình luận đa phương tiện |
| **Comments** | `PUT/DELETE` | `/api/comments/<id>` | Chỉnh sửa / xóa bình luận |
| **Comments** | `POST` | `/api/comments/<id>/react` | Thả cảm xúc cho bình luận |
| **Messages** | `GET` | `/api/messages/conversations` | Danh sách cuộc trò chuyện |
| **Messages** | `GET/POST` | `/api/messages/<partner_id>` | Lấy lịch sử & gửi tin nhắn (text/ảnh/thoại/sticker/gif) |
| **Messages** | `PUT` | `/api/messages/item/<msg_id>` | Chỉnh sửa tin nhắn |
| **Messages** | `POST` | `/api/messages/item/<msg_id>/react` | Thả cảm xúc cho tin nhắn |
| **Messages** | `POST` | `/api/messages/item/<msg_id>/recall` | Thu hồi tin nhắn |
| **Notifications** | `GET` | `/api/notifications` | Lấy danh sách thông báo |

---

## Giấy phép
Dự án được chia sẻ cho mục đích học tập và phát triển cá nhân.
