import os
import io
import uuid
import base64
import json
import random
import string
from datetime import datetime, timedelta
from functools import wraps

from PIL import Image
from sqlalchemy import text
from flask import Flask, jsonify, request, send_from_directory
from flask_cors import CORS
from flask_jwt_extended import (
    JWTManager,
    create_access_token,
    get_jwt,
    get_jwt_identity,
    jwt_required,
)
from flask_mail import Mail, Message
from werkzeug.security import check_password_hash, generate_password_hash
from flasgger import Swagger

# Import Cấu hình, db và các Models từ file riêng
from config import Config
from models import (
    Notification,
    _create_notification,
    db,
    Role,
    User,
    Note,
    Journal,
    JournalReaction,
    JournalComment,
    UserFollow,
    Message as ChatMessage,
)


# ------------------------------------------------------------------
# Khởi tạo ứng dụng Flask & Nạp cấu hình
# ------------------------------------------------------------------
app = Flask(__name__)
app.config.from_object(Config)
CORS(
    app,
    resources={r"/*": {"origins": "*"}},
    allow_headers=["Content-Type", "Authorization"],
    methods=["GET", "POST", "PUT", "DELETE", "OPTIONS"],
)

# Tạo sẵn thư mục lưu trữ file ảnh PNG (Đặt SAU khi nạp Config)
os.makedirs(app.config["AVATAR_FOLDER"], exist_ok=True)
os.makedirs(app.config["JOURNAL_FOLDER"], exist_ok=True)
os.makedirs(app.config["AUDIO_FOLDER"], exist_ok=True)

# Cấu hình Swagger UI
swagger_config = {
    "headers": [],
    "specs": [
        {
            "endpoint": "apispec_1",
            "route": "/apispec_1.json",
            "rule_filter": lambda rule: True,
            "model_filter": lambda tag: True,
        }
    ],
    "static_url_path": "/flasgger_static",
    "swagger_ui": True,
    "specs_route": "/apidocs/",
}

template = {
    "swagger": "2.0",
    "info": {
        "title": "Flask JWT API with PostgreSQL",
        "description": "Hệ thống Quản lý Tài khoản, Ghi chú & Nhật ký",
        "version": "1.0.0",
    },
    "securityDefinitions": {
        "Bearer": {
            "type": "apiKey",
            "name": "Authorization",
            "in": "header",
            "description": "Nhập theo định dạng: Bearer <token_cua_ban>",
        }
    },
}

swagger = Swagger(app, config=swagger_config, template=template)
db.init_app(app)
jwt = JWTManager(app)

# Cấu hình Flask-Mail (Gmail SMTP)
app.config["MAIL_SERVER"] = "smtp.gmail.com"
app.config["MAIL_PORT"] = 587
app.config["MAIL_USE_TLS"] = True
app.config["MAIL_USERNAME"] = "nguyenkhuyhk123@gmail.com"
app.config["MAIL_PASSWORD"] = "agck wglb ixmd qnen"
app.config["MAIL_DEFAULT_SENDER"] = "nguyenkhuyhk123@gmail.com"

mail = Mail(app)


# ------------------------------------------------------------------
# Các hàm tiện ích xử lý lưu/xóa file ảnh PNG vật lý
# ------------------------------------------------------------------
def save_image_as_png(image_input, subfolder="journals"):
    """
    Nhận chuỗi Base64 từ Flutter, chuyển đổi qua Pillow thành file .png thực sự,
    lưu vào uploads/<subfolder>/<uuid>.png và trả về đường dẫn tương đối.
    """
    if not image_input or not isinstance(image_input, str):
        return None

    # Nếu ảnh đã là đường dẫn file lưu trước đó thì giữ nguyên
    if image_input.startswith("/uploads/") or image_input.startswith("http"):
        return image_input

    try:
        b64_data = image_input.split(",", 1)[1] if "," in image_input else image_input
        raw_bytes = base64.b64decode(b64_data)

        img = Image.open(io.BytesIO(raw_bytes))
        if img.mode not in ("RGB", "RGBA"):
            img = img.convert("RGBA")

        filename = f"{uuid.uuid4().hex}.png"
        target_dir = (
            app.config["AVATAR_FOLDER"]
            if subfolder == "avatars"
            else app.config["JOURNAL_FOLDER"]
        )
        filepath = os.path.join(target_dir, filename)
        img.save(filepath, format="PNG", optimize=True)

        return f"/uploads/{subfolder}/{filename}"
    except Exception as e:
        print(f"[Lỗi lưu file PNG]: {e}")
        return None


def delete_png_file(relative_url):
    """Xóa file .png vật lý khỏi ổ đĩa khi đổi avatar hoặc xóa ảnh/nhật ký."""
    if not relative_url or not relative_url.startswith("/uploads/"):
        return
    try:
        sub_path = relative_url.replace("/uploads/", "", 1).replace("/", os.sep)
        full_path = os.path.join(app.config["UPLOAD_FOLDER"], sub_path)
        if os.path.exists(full_path):
            os.remove(full_path)
    except Exception as e:
        print(f"[Lỗi xóa file PNG]: {e}")


# ------------------------------------------------------------------
# Decorator Phân quyền Admin
# ------------------------------------------------------------------
def admin_required():
    def wrapper(fn):
        @wraps(fn)
        def decorator(*args, **kwargs):
            claims = get_jwt()
            if claims.get("role") != "admin":
                return (
                    jsonify(
                        {
                            "message": "Truy cập bị từ chối! Chức năng này chỉ dành cho Admin."
                        }
                    ),
                    403,
                )
            return fn(*args, **kwargs)

        return decorator

    return wrapper


# ------------------------------------------------------------------
# 1. API Đăng nhập (Công khai)
# ------------------------------------------------------------------
@app.route("/api/login", methods=["POST"])
def login():
    """
    API Đăng nhập
    ---
    tags:
      - Authentication
    parameters:
      - in: body
        name: body
        required: true
        schema:
          type: object
          required:
            - username
            - password
          properties:
            username:
              type: string
              example: admin
            password:
              type: string
              example: "123456"
    responses:
      200:
        description: Đăng nhập thành công
      401:
        description: Sai tên đăng nhập hoặc mật khẩu
    """
    data = request.get_json() or {}
    username = data.get("username")
    password = data.get("password")

    user = User.query.filter_by(username=username).first()

    if user and check_password_hash(user.password_hash, password):
        if not user.is_active:
            return jsonify({"message": "Tài khoản của bạn đã bị khóa"}), 403

        access_token = create_access_token(
            identity=user.username,
            additional_claims={
                "role": user.role_info.name if user.role_info else "user"
            },
        )
        return (
            jsonify(
                {
                    "message": "Đăng nhập thành công",
                    "access_token": access_token,
                    "token_type": "Bearer",
                }
            ),
            200,
        )

    return jsonify({"message": "Username hoặc password không chính xác"}), 401


# ------------------------------------------------------------------
# 2. API Thêm tài khoản mới (Chỉ Admin)
# ------------------------------------------------------------------
@app.route("/api/users", methods=["POST"])
@jwt_required()
@admin_required()
def create_user():
    """
    API Thêm tài khoản người dùng mới (Chỉ Admin)
    ---
    tags:
      - Admin Operations
    security:
      - Bearer: []
    parameters:
      - in: body
        name: body
        required: true
        schema:
          type: object
          required:
            - username
            - email
            - password
          properties:
            username:
              type: string
              example: newuser
            email:
              type: string
              example: newuser@example.com
            password:
              type: string
              example: "user123"
            role_name:
              type: string
              example: "user"
              description: "Tên quyền: 'user' hoặc 'admin' (Mặc định: 'user')"
    responses:
      201:
        description: Tạo tài khoản thành công
      400:
        description: Dữ liệu không hợp lệ hoặc tài khoản đã tồn tại
      403:
        description: Từ chối truy cập (Không phải Admin)
    """
    data = request.get_json() or {}
    username = data.get("username")
    email = data.get("email")
    password = data.get("password")
    role_name = data.get("role_name", "user")

    if not username or not email or not password:
        return (
            jsonify({"message": "Vui lòng nhập đầy đủ username, email và password"}),
            400,
        )

    if User.query.filter((User.username == username) | (User.email == email)).first():
        return (
            jsonify({"message": "Username hoặc Email đã tồn tại trong hệ thống"}),
            400,
        )

    target_role = Role.query.filter_by(name=role_name).first()
    if not target_role:
        return (
            jsonify({"message": f"Quyền '{role_name}' không tồn tại trong hệ thống"}),
            400,
        )

    new_user = User(
        username=username,
        email=email,
        password_hash=generate_password_hash(password),
        role_id=target_role.id,
    )

    db.session.add(new_user)
    db.session.commit()

    return (
        jsonify(
            {
                "message": f"Tạo tài khoản '{username}' với quyền '{role_name}' thành công!"
            }
        ),
        201,
    )


# ------------------------------------------------------------------
# 3. API Đổi mật khẩu (Người dùng đã đăng nhập)
# ------------------------------------------------------------------
@app.route("/api/change-password", methods=["POST"])
@jwt_required()
def change_password():
    """
    API Đổi mật khẩu cá nhân
    ---
    tags:
      - User Profile
    security:
      - Bearer: []
    parameters:
      - in: body
        name: body
        required: true
        schema:
          type: object
          required:
            - old_password
            - new_password
          properties:
            old_password:
              type: string
              example: "123456"
            new_password:
              type: string
              example: "new_password_123"
    responses:
      200:
        description: Đổi mật khẩu thành công
      400:
        description: Dữ liệu không hợp lệ hoặc mật khẩu cũ không chính xác
      401:
        description: Chưa xác thực Token
    """
    data = request.get_json() or {}
    old_password = data.get("old_password")
    new_password = data.get("new_password")

    if not old_password or not new_password:
        return (
            jsonify({"message": "Vui lòng nhập đầy đủ mật khẩu cũ và mật khẩu mới"}),
            400,
        )

    current_username = get_jwt_identity()
    user = User.query.filter_by(username=current_username).first()

    if not check_password_hash(user.password_hash, old_password):
        return jsonify({"message": "Mật khẩu hiện tại không chính xác"}), 400

    user.password_hash = generate_password_hash(new_password)
    db.session.commit()

    return jsonify({"message": "Đổi mật khẩu thành công!"}), 200


# ------------------------------------------------------------------
# API Xem thông tin cá nhân (Dành cho CẢ Admin và User)
# ------------------------------------------------------------------
@app.route("/api/profile", methods=["GET"])
@jwt_required()
def get_profile():
    current_username = get_jwt_identity()
    user = User.query.filter_by(username=current_username).first()

    if not user:
        return jsonify({"message": "Không tìm thấy thông tin người dùng"}), 404

    journals_count = Journal.query.filter_by(user_id=user.id).count()
    followers_count = UserFollow.query.filter_by(following_id=user.id).count()
    following_count = UserFollow.query.filter_by(follower_id=user.id).count()

    return (
        jsonify(
            {
                "success": True,
                "data": {
                    "id": user.id,
                    "username": user.username,
                    "email": user.email,
                    "role": user.role_info.name if user.role_info else "user",
                    "avatar": user.avatar,
                    "journals_count": journals_count,
                    "followers_count": followers_count,
                    "following_count": following_count,
                },
            }
        ),
        200,
    )


# ------------------------------------------------------------------
# API Quản lý Ghi chú (Notes)
# ------------------------------------------------------------------
@app.route("/api/notes/all", methods=["GET"])
@jwt_required()
@admin_required()
def get_all_notes_admin():
    """
    API Lấy tất cả ghi chú của mọi người dùng (Chỉ Admin)
    ---
    tags:
      - Admin Operations
    security:
      - Bearer: []
    responses:
      200:
        description: Danh sách toàn bộ ghi chú trên hệ thống
      403:
        description: Từ chối truy cập (Không phải Admin)
    """
    notes = Note.query.order_by(Note.updated_at.desc()).all()

    result = []
    for note in notes:
        note_data = note.to_dict()
        note_data["created_by"] = {
            "username": note.user.username if note.user else "Unknown",
            "email": note.user.email if note.user else "N/A",
        }
        result.append(note_data)

    return jsonify({"status": "success", "data": result}), 200


@app.route("/api/notes", methods=["GET"])
@jwt_required()
def get_my_notes():
    """
    API Lấy danh sách ghi chú của cá nhân người dùng
    ---
    tags:
      - Notes
    security:
      - Bearer: []
    responses:
      200:
        description: Danh sách ghi chú riêng của tài khoản hiện tại
      401:
        description: Chưa xác thực Token
    """
    current_username = get_jwt_identity()
    user = User.query.filter_by(username=current_username).first()

    if not user:
        return jsonify({"message": "Không tìm thấy thông tin người dùng"}), 404

    notes = (
        Note.query.filter_by(user_id=user.id).order_by(Note.updated_at.desc()).all()
    )

    return (
        jsonify(
            {
                "status": "success",
                "total": len(notes),
                "data": [note.to_dict() for note in notes],
            }
        ),
        200,
    )


@app.route("/api/notes", methods=["POST"])
@jwt_required()
def create_note():
    """
    API Tạo ghi chú mới (Hỗ trợ Rich Text HTML)
    ---
    tags:
      - Notes
    security:
      - Bearer: []
    parameters:
      - in: body
        name: body
        required: true
        schema:
          type: object
          required:
            - title
            - content
          properties:
            title:
              type: string
              example: "Ghi chú công việc"
            content:
              type: string
              example: "Nội dung quan trọng: Nhiệm vụ 1"
    responses:
      201:
        description: Tạo thành công
    """
    current_username = get_jwt_identity()
    user = User.query.filter_by(username=current_username).first()

    data = request.get_json() or {}
    title = data.get("title")
    content = data.get("content")

    if not title or not content:
        return jsonify({"message": "Tiêu đề và nội dung không được để trống"}), 400

    new_note = Note(title=title, content=content, user_id=user.id)
    db.session.add(new_note)
    db.session.commit()

    return (
        jsonify({"message": "Tạo ghi chú thành công", "data": new_note.to_dict()}),
        201,
    )


@app.route("/api/notes/<int:note_id>", methods=["GET"])
@jwt_required()
def get_note_detail(note_id):
    current_username = get_jwt_identity()
    user = User.query.filter_by(username=current_username).first()

    note = Note.query.filter_by(id=note_id, user_id=user.id).first()
    if not note:
        return jsonify({"message": "Không tìm thấy ghi chú"}), 404

    return jsonify({"status": "success", "data": note.to_dict()}), 200


@app.route("/api/notes/<int:note_id>", methods=["PUT"])
@jwt_required()
def update_note(note_id):
    """
    API Cập nhật thông tin ghi chú
    ---
    tags:
      - Notes
    security:
      - Bearer: []
    parameters:
      - name: note_id
        in: path
        type: integer
        required: true
        description: ID của ghi chú cần sửa
      - in: body
        name: body
        required: true
        schema:
          type: object
          properties:
            title:
              type: string
              example: "Tiêu đề ghi chú cập nhật"
            content:
              type: string
              example: "<b>Nội dung Rich Text HTML mới</b>"
    responses:
      200:
        description: Cập nhật ghi chú thành công
      403:
        description: Không có quyền sửa ghi chú này
      404:
        description: Không tìm thấy ghi chú
    """
    current_username = get_jwt_identity()
    user = User.query.filter_by(username=current_username).first()

    note = Note.query.get(note_id)
    if not note:
        return jsonify({"message": "Không tìm thấy ghi chú"}), 404

    is_admin = user.role_info and user.role_info.name.lower() == "admin"
    if note.user_id != user.id and not is_admin:
        return jsonify({"message": "Bạn không có quyền chỉnh sửa ghi chú này"}), 403

    data = request.get_json() or {}
    if "title" in data:
        note.title = data["title"]
    if "content" in data:
        note.content = data["content"]

    db.session.commit()
    return (
        jsonify({"message": "Cập nhật ghi chú thành công", "data": note.to_dict()}),
        200,
    )


@app.route("/api/notes/<int:note_id>", methods=["DELETE"])
@jwt_required()
def delete_note(note_id):
    """
    API Xóa một ghi chú
    ---
    tags:
      - Notes
    security:
      - Bearer: []
    parameters:
      - name: note_id
        in: path
        type: integer
        required: true
        description: ID của ghi chú cần xóa
    responses:
      200:
        description: Đã xóa ghi chú thành công
      403:
        description: Không có quyền xóa ghi chú này
      404:
        description: Không tìm thấy ghi chú
    """
    current_username = get_jwt_identity()
    user = User.query.filter_by(username=current_username).first()

    note = Note.query.get(note_id)
    if not note:
        return jsonify({"message": "Không tìm thấy ghi chú"}), 404

    is_admin = user.role_info and user.role_info.name.lower() == "admin"
    if note.user_id != user.id and not is_admin:
        return jsonify({"message": "Bạn không có quyền xóa ghi chú này"}), 403

    db.session.delete(note)
    db.session.commit()
    return jsonify({"message": "Đã xóa ghi chú thành công"}), 200


@app.route("/api/notes/search", methods=["GET"])
@jwt_required()
def search_notes():
    """
    API Tìm kiếm ghi chú theo từ khóa (Tiêu đề hoặc Nội dung)
    ---
    tags:
      - Notes
    security:
      - Bearer: []
    parameters:
      - name: q
        in: query
        type: string
        required: false
        description: Từ khóa cần tìm kiếm
    responses:
      200:
        description: Danh sách ghi chú khớp với từ khóa
      401:
        description: Chưa xác thực Token
    """
    current_username = get_jwt_identity()
    user = User.query.filter_by(username=current_username).first()

    if not user:
        return jsonify({"message": "Không tìm thấy thông tin người dùng"}), 404

    keyword = request.args.get("q", "").strip()
    is_admin = user.role_info and user.role_info.name.lower() == "admin"

    query = Note.query if is_admin else Note.query.filter_by(user_id=user.id)

    if keyword:
        search_pattern = f"%{keyword}%"
        query = query.filter(
            (Note.title.ilike(search_pattern)) | (Note.content.ilike(search_pattern))
        )

    notes = query.order_by(Note.updated_at.desc()).all()

    result = []
    for note in notes:
        note_data = note.to_dict()
        if is_admin:
            note_data["created_by"] = {
                "username": note.user.username if note.user else "Unknown",
                "email": note.user.email if note.user else "N/A",
            }
        result.append(note_data)

    return jsonify({"status": "success", "total": len(result), "data": result}), 200


# ------------------------------------------------------------------
# API Quên mật khẩu & Đặt lại mật khẩu (OTP)
# ------------------------------------------------------------------
@app.route("/api/auth/forgot-password", methods=["POST"])
def forgot_password():
    """
    Gửi mã OTP khôi phục mật khẩu qua Email
    ---
    tags:
      - Authentication
    parameters:
      - name: body
        in: body
        required: true
        schema:
          type: object
          properties:
            email:
              type: string
    responses:
      200:
        description: Mã OTP đã được gửi đến email
      404:
        description: Email không tồn tại trong hệ thống
    """
    data = request.get_json() or {}
    email = data.get("email", "").strip()

    if not email:
        return jsonify({"success": False, "message": "Vui lòng nhập Email"}), 400

    user = User.query.filter_by(email=email).first()
    if not user:
        return (
            jsonify({"success": False, "message": "Email không tồn tại trong hệ thống"}),
            404,
        )

    otp = "".join(random.choices(string.digits, k=6))

    user.reset_otp = otp
    user.reset_otp_expiry = datetime.utcnow() + timedelta(minutes=10)
    db.session.commit()

    try:
        msg = Message(
            subject="[Note App] Mã xác minh khôi phục mật khẩu",
            recipients=[email],
            body=f"Xin chào {user.username},\n\nMã OTP khôi phục mật khẩu của bạn là: {otp}\n\nMã này có hiệu lực trong 10 phút. Vui lòng không chia sẻ mã này cho ai.",
        )
        mail.send(msg)
        return (
            jsonify({"success": True, "message": "Mã OTP đã được gửi về Email của bạn"}),
            200,
        )
    except Exception as e:
        return (
            jsonify({"success": False, "message": f"Không thể gửi email: {str(e)}"}),
            500,
        )


@app.route("/api/auth/reset-password", methods=["POST"])
def reset_password():
    """
    Xác thực mã OTP và đặt mật khẩu mới
    ---
    tags:
      - Authentication
    parameters:
      - name: body
        in: body
        required: true
        schema:
          type: object
          properties:
            email:
              type: string
            otp:
              type: string
            new_password:
              type: string
    responses:
      200:
        description: Cập nhật mật khẩu thành công
      400:
        description: Mã OTP không hợp lệ hoặc đã hết hạn
    """
    data = request.get_json() or {}
    email = data.get("email", "").strip()
    otp = data.get("otp", "").strip()
    new_password = data.get("new_password", "").strip()

    if not email or not otp or not new_password:
        return (
            jsonify({"success": False, "message": "Vui lòng điền đầy đủ thông tin"}),
            400,
        )

    user = User.query.filter_by(email=email).first()
    if not user:
        return jsonify({"success": False, "message": "Email không hợp lệ"}), 404

    if not user.reset_otp or user.reset_otp != otp:
        return jsonify({"success": False, "message": "Mã OTP không chính xác"}), 400

    if datetime.utcnow() > user.reset_otp_expiry:
        return (
            jsonify(
                {
                    "success": False,
                    "message": "Mã OTP đã hết hạn, vui lòng yêu cầu mã mới",
                }
            ),
            400,
        )

    user.password_hash = generate_password_hash(new_password)
    user.reset_otp = None
    user.reset_otp_expiry = None
    db.session.commit()

    return (
        jsonify(
            {
                "success": True,
                "message": "Đặt lại mật khẩu thành công. Vui lòng đăng nhập lại!",
            }
        ),
        200,
    )


# ------------------------------------------------------------------
# API Cập nhật ảnh đại diện (Lưu file PNG vào uploads/avatars)
# ------------------------------------------------------------------
@app.route("/api/profile/avatar", methods=["PUT", "POST"])
@jwt_required()
def update_avatar():
    """
    API Cập nhật ảnh đại diện người dùng sau khi cắt (Lưu dạng file PNG)
    ---
    tags:
      - User Profile
    security:
      - Bearer: []
    responses:
      200:
        description: Cập nhật ảnh đại diện thành công
      400:
        description: Dữ liệu ảnh không hợp lệ
    """
    current_username = get_jwt_identity()
    user = User.query.filter_by(username=current_username).first()
    if not user:
        return jsonify({"success": False, "message": "Không tìm thấy người dùng"}), 404

    data = request.get_json() or {}
    png_url = save_image_as_png(data.get("avatar", ""), subfolder="avatars")
    if not png_url:
        return jsonify({"success": False, "message": "Dữ liệu ảnh không hợp lệ"}), 400

    # Xóa file avatar cũ trên ổ đĩa
    if user.avatar and user.avatar != png_url:
        delete_png_file(user.avatar)

    user.avatar = png_url
    db.session.commit()

    return (
        jsonify(
            {
                "success": True,
                "message": "Cập nhật ảnh đại diện thành công",
                "avatar": png_url,
            }
        ),
        200,
    )


# ------------------------------------------------------------------
# API Quản lý Nhật ký (Journals)
# ------------------------------------------------------------------
@app.route("/api/journals", methods=["GET"])
@jwt_required()
def get_journals():
    current_username = get_jwt_identity()
    user = User.query.filter_by(username=current_username).first()
    if not user:
        return jsonify({"success": False, "message": "Không tìm thấy người dùng"}), 404

    journals = (
        Journal.query.filter_by(user_id=user.id)
        .order_by(Journal.entry_date.desc(), Journal.created_at.desc())
        .all()
    )
    return jsonify({"success": True, "data": [j.to_dict() for j in journals]}), 200

VALID_VISIBILITIES = ("private", "friends", "followers", "public")


def _is_mutual_friend(user_a_id, user_b_id):
    if not user_a_id or not user_b_id or user_a_id == user_b_id:
        return False
    a_follows_b = (
        UserFollow.query.filter_by(
            follower_id=user_a_id, following_id=user_b_id
        ).first()
        is not None
    )
    b_follows_a = (
        UserFollow.query.filter_by(
            follower_id=user_b_id, following_id=user_a_id
        ).first()
        is not None
    )
    return a_follows_b and b_follows_a

def _notify_journal_audience(author, journal):
    if journal.visibility not in ("public", "followers", "friends"):
        return
    followers = UserFollow.query.filter_by(following_id=author.id).all()
    for f in followers:
        if journal.visibility == "friends" and not _is_mutual_friend(
            author.id, f.follower_id
        ):
            continue
        _create_notification(
            user_id=f.follower_id,
            actor_id=author.id,
            notif_type="new_post",
            message=f'{author.username} vừa chia sẻ nhật ký mới: "{journal.title}".',
            journal_id=journal.id,
        )

def _can_view_journal(journal, viewer_id):
    if journal.visibility == "public":
        return True
    if not viewer_id:
        return False
    if journal.user_id == viewer_id:
        return True
    if journal.visibility == "followers":
        return (
            UserFollow.query.filter_by(
                follower_id=viewer_id, following_id=journal.user_id
            ).first()
            is not None
        )
    if journal.visibility == "friends":
        return _is_mutual_friend(viewer_id, journal.user_id)
    return False

@app.route("/api/journals", methods=["POST"])
@jwt_required()
def create_journal():
    current_username = get_jwt_identity()
    user = User.query.filter_by(username=current_username).first()
    data = request.get_json() or {}

    raw_images = data.get("images", [])
    png_urls = [
        url
        for url in (save_image_as_png(img, subfolder="journals") for img in raw_images)
        if url is not None
    ]

    raw_audios = data.get("audios", [])
    mp3_urls = [
        url
        for url in (save_audio_as_mp3(aud) for aud in raw_audios)
        if url is not None
    ]

    visibility = data.get("visibility", "private")
    if visibility not in VALID_VISIBILITIES:
        visibility = "private"

    new_journal = Journal(
        user_id=user.id,
        entry_date=data.get("entry_date"),
        title=data.get("title", "").strip(),
        content=data.get("content", ""),
        mood=data.get("mood", "Tích cực"),
        images=json.dumps(png_urls, ensure_ascii=False),
        audios=json.dumps(mp3_urls, ensure_ascii=False),
        todos=json.dumps(data.get("todos", []), ensure_ascii=False),
        visibility=visibility,
    )

    db.session.add(new_journal)
    db.session.flush()  # Lấy new_journal.id trước khi lưu thông báo

    _notify_journal_audience(user, new_journal)

    db.session.commit()

    return (
        jsonify(
            {
                "success": True,
                "message": "Lưu nhật ký thành công",
                "data": new_journal.to_dict(),
            }
        ),
        201,
    )


@app.route("/api/journals/<int:journal_id>", methods=["PUT"])
@jwt_required()
def update_journal(journal_id):
    current_username = get_jwt_identity()
    user = User.query.filter_by(username=current_username).first()
    journal = Journal.query.filter_by(id=journal_id, user_id=user.id).first()
    if not journal:
        return jsonify({"success": False, "message": "Không tìm thấy nhật ký"}), 404

    old_visibility = journal.visibility
    data = request.get_json() or {}
    journal.entry_date = data.get("entry_date", journal.entry_date)
    journal.title = data.get("title", journal.title)
    journal.content = data.get("content", journal.content)
    journal.mood = data.get("mood", journal.mood)

    if "images" in data:
        old_images = json.loads(journal.images) if journal.images else []
        new_png_urls = [
            url
            for url in (
                save_image_as_png(img, subfolder="journals") for img in data["images"]
            )
            if url is not None
        ]
        for old_url in old_images:
            if old_url not in new_png_urls:
                delete_png_file(old_url)
        journal.images = json.dumps(new_png_urls, ensure_ascii=False)

    if "audios" in data:
        old_audios = json.loads(journal.audios) if journal.audios else []
        new_mp3_urls = [
            url
            for url in (save_audio_as_mp3(aud) for aud in data["audios"])
            if url is not None
        ]
        for old_url in old_audios:
            if old_url not in new_mp3_urls:
                delete_png_file(old_url)
        journal.audios = json.dumps(new_mp3_urls, ensure_ascii=False)

    if "todos" in data:
        journal.todos = json.dumps(data["todos"], ensure_ascii=False)

    if "visibility" in data and data["visibility"] in VALID_VISIBILITIES:
        journal.visibility = data["visibility"]

    # Gửi thông báo nếu bài viết chuyển từ Riêng tư sang chế độ chia sẻ
    if old_visibility == "private" and journal.visibility in (
        "public",
        "followers",
        "friends",
    ):
        _notify_journal_audience(user, journal)

    db.session.commit()
    return (
        jsonify(
            {
                "success": True,
                "message": "Cập nhật nhật ký thành công",
                "data": journal.to_dict(),
            }
        ),
        200,
    )


@app.route("/api/journals/<int:journal_id>", methods=["DELETE"])
@jwt_required()
def delete_journal(journal_id):
    current_username = get_jwt_identity()
    user = User.query.filter_by(username=current_username).first()
    journal = Journal.query.filter_by(id=journal_id, user_id=user.id).first()
    if not journal:
        return jsonify({"success": False, "message": "Không tìm thấy nhật ký"}), 404

    old_images = json.loads(journal.images) if journal.images else []
    for old_url in old_images:
        delete_png_file(old_url)

    old_audios = json.loads(journal.audios) if journal.audios else []
    for old_url in old_audios:
        delete_png_file(old_url)

    db.session.delete(journal)
    db.session.commit()
    return jsonify({"success": True, "message": "Đã xóa nhật ký"}), 200


# ------------------------------------------------------------------
# Route phục vụ file tĩnh & Hàm tiện ích Social Journaling
# ------------------------------------------------------------------
@app.route("/uploads/<path:filename>", methods=["GET"])
def serve_uploaded_file(filename):
    return send_from_directory(app.config["UPLOAD_FOLDER"], filename)


def save_audio_as_mp3(audio_input):
    if not audio_input or not isinstance(audio_input, str):
        return None

    if audio_input.startswith("/uploads/") or audio_input.startswith("http"):
        return audio_input

    try:
        b64_data = audio_input.split(",", 1)[1] if "," in audio_input else audio_input
        raw_bytes = base64.b64decode(b64_data)

        filename = f"{uuid.uuid4().hex}.mp3"
        filepath = os.path.join(app.config["AUDIO_FOLDER"], filename)

        with open(filepath, "wb") as f:
            f.write(raw_bytes)

        return f"/uploads/audios/{filename}"
    except Exception as e:
        print(f"[Lỗi lưu file MP3]: {e}")
        return None


def _get_current_user_id():
    identity = get_jwt_identity()
    if not identity:
        return None
    user = User.query.filter_by(username=identity).first()
    return user.id if user else None


def _parse_json_list(raw_val):
    if not raw_val:
        return []
    if isinstance(raw_val, list):
        return raw_val
    try:
        parsed = json.loads(raw_val)
        return parsed if isinstance(parsed, list) else []
    except Exception:
        return []


def serialize_feed_item(journal, current_user_id):
    author = User.query.get(journal.user_id)
    likes_count = JournalReaction.query.filter_by(journal_id=journal.id).count()
    comments_count = JournalComment.query.filter_by(journal_id=journal.id).count()
    is_liked = False
    if current_user_id:
        is_liked = (
            JournalReaction.query.filter_by(
                journal_id=journal.id, user_id=current_user_id
            ).first()
            is not None
        )

    return {
        "id": journal.id,
        "entry_date": journal.entry_date,
        "title": journal.title,
        "content": journal.content,
        "mood": journal.mood,
        "images": _parse_json_list(journal.images),
        "audios": _parse_json_list(journal.audios),
        "todos": _parse_json_list(journal.todos),
        "visibility": journal.visibility,
        "author": {
            "id": author.id if author else None,
            "username": author.username if author else "Ẩn danh",
            "avatar": author.avatar if author else None,
        },
        "likes_count": likes_count,
        "comments_count": comments_count,
        "is_liked": is_liked,
    }


# ------------------------------------------------------------------
# API Bảng tin Cộng đồng, Hồ sơ Công khai & Tương tác Xã hội
# ------------------------------------------------------------------
@app.route("/api/feed", methods=["GET"])
@jwt_required(optional=True)
def get_public_feed():
    current_user_id = _get_current_user_id()

    page = request.args.get("page", 1, type=int)
    limit = request.args.get("limit", 15, type=int)
    feed_filter = request.args.get("filter", "all")
    mood_filter = request.args.get("mood", "").strip()
    search_q = request.args.get("q", "").strip()

    following_ids = set()
    follower_ids = set()
    friend_ids = set()

    if current_user_id:
        following_ids = {
            f.following_id
            for f in UserFollow.query.filter_by(follower_id=current_user_id).all()
        }
        follower_ids = {
            f.follower_id
            for f in UserFollow.query.filter_by(following_id=current_user_id).all()
        }
        friend_ids = following_ids & follower_ids

    if not current_user_id:
        if feed_filter in ("following", "friends"):
            query = Journal.query.filter(False)
        else:
            query = Journal.query.filter_by(visibility="public")
    else:
        if feed_filter == "following":
            if not following_ids:
                query = Journal.query.filter(False)
            else:
                query = Journal.query.filter(
                    db.or_(
                        db.and_(
                            Journal.user_id.in_(following_ids),
                            Journal.visibility.in_(["public", "followers"]),
                        ),
                        db.and_(
                            Journal.user_id.in_(friend_ids),
                            Journal.visibility == "friends",
                        ),
                    )
                )
        elif feed_filter == "friends":
            if not friend_ids:
                query = Journal.query.filter(False)
            else:
                query = Journal.query.filter(
                    Journal.user_id.in_(friend_ids),
                    Journal.visibility.in_(["public", "followers", "friends"]),
                )
        else:  # 'all'
            query = Journal.query.filter(
                db.or_(
                    Journal.visibility == "public",
                    Journal.user_id == current_user_id,
                    db.and_(
                        Journal.user_id.in_(following_ids),
                        Journal.visibility == "followers",
                    ),
                    db.and_(
                        Journal.user_id.in_(friend_ids),
                        Journal.visibility == "friends",
                    ),
                )
            )

    if mood_filter and mood_filter != "Tất cả":
        query = query.filter(Journal.mood == mood_filter)

    matched_users = []
    if search_q:
        like_pattern = f"%{search_q}%"
        # 1. Tìm kiếm hồ sơ người dùng khớp tên
        user_query = User.query.filter(User.username.ilike(like_pattern))
        if feed_filter == "following":
            user_query = user_query.filter(User.id.in_(following_ids))
        elif feed_filter == "friends":
            user_query = user_query.filter(User.id.in_(friend_ids))

        found_users = user_query.limit(12).all()
        matched_user_ids = [u.id for u in found_users]

        for u in found_users:
            followers_cnt = UserFollow.query.filter_by(following_id=u.id).count()
            matched_users.append(
                {
                    "id": u.id,
                    "username": u.username,
                    "avatar": u.avatar,
                    "followers_count": followers_cnt,
                    "is_following": u.id in following_ids,
                    "is_friend": u.id in friend_ids,
                    "is_me": u.id == current_user_id,
                }
            )

        # 2. Tìm nhật ký khớp tiêu đề, nội dung hoặc của tác giả khớp từ khóa
        query = query.filter(
            db.or_(
                Journal.title.ilike(like_pattern),
                Journal.content.ilike(like_pattern),
                Journal.user_id.in_(matched_user_ids) if matched_user_ids else False,
            )
        )

    journals = (
        query.order_by(Journal.entry_date.desc(), Journal.id.desc())
        .paginate(page=page, per_page=limit, error_out=False)
        .items
    )

    data = [serialize_feed_item(j, current_user_id) for j in journals]
    return (
        jsonify(
            {
                "success": True,
                "data": data,
                "users": matched_users,
            }
        ),
        200,
    )

@app.route("/api/users/<int:user_id>/public-profile", methods=["GET"])
@jwt_required()
def get_user_public_profile(user_id):
    current_user_id = _get_current_user_id()
    if not current_user_id:
        return jsonify({"success": False, "message": "Không tìm thấy người dùng"}), 404

    target_user = User.query.get_or_404(user_id)

    followers_count = UserFollow.query.filter_by(following_id=user_id).count()
    following_count = UserFollow.query.filter_by(follower_id=user_id).count()
    is_following = (
        UserFollow.query.filter_by(
            follower_id=current_user_id, following_id=user_id
        ).first()
        is not None
    )

    if current_user_id == user_id:
        allowed_visibilities = list(VALID_VISIBILITIES)
    elif _is_mutual_friend(current_user_id, user_id):
        allowed_visibilities = ["public", "followers", "friends"]
    elif is_following:
        allowed_visibilities = ["public", "followers"]
    else:
        allowed_visibilities = ["public"]

    visible_journals = (
        Journal.query.filter(
            Journal.user_id == user_id,
            Journal.visibility.in_(allowed_visibilities),
        )
        .order_by(Journal.entry_date.desc(), Journal.id.desc())
        .all()
    )

    return (
        jsonify(
            {
                "success": True,
                "user": {
                    "id": target_user.id,
                    "username": target_user.username,
                    "avatar": target_user.avatar,
                    "followers_count": followers_count,
                    "following_count": following_count,
                    "public_posts_count": len(visible_journals),
                    "is_following": is_following,
                    "is_me": current_user_id == user_id,
                },
                "journals": [
                    serialize_feed_item(j, current_user_id) for j in visible_journals
                ],
            }
        ),
        200,
    )


@app.route("/api/users/<int:user_id>/follow", methods=["POST"])
@jwt_required()
def toggle_user_follow(user_id):
    current_user_id = _get_current_user_id()
    if not current_user_id:
        return jsonify({"success": False, "message": "Không tìm thấy người dùng"}), 404

    if current_user_id == user_id:
        return (
            jsonify({"success": False, "message": "Không thể tự theo dõi chính mình"}),
            400,
        )

    User.query.get_or_404(user_id)
    existing = UserFollow.query.filter_by(
        follower_id=current_user_id, following_id=user_id
    ).first()

    if existing:
        db.session.delete(existing)
        is_following = False
    else:
        db.session.add(UserFollow(follower_id=current_user_id, following_id=user_id))
        is_following = True

        actor = User.query.get(current_user_id)
        actor_name = actor.username if actor else "Ai đó"
        _create_notification(
            user_id=user_id,
            actor_id=current_user_id,
            notif_type="follow",
            message=f"{actor_name} đã bắt đầu theo dõi hồ sơ của bạn.",
            journal_id=None,
        )

    db.session.commit()
    followers_count = UserFollow.query.filter_by(following_id=user_id).count()

    return (
        jsonify(
            {
                "success": True,
                "is_following": is_following,
                "followers_count": followers_count,
            }
        ),
        200,
    )


@app.route("/api/journals/<int:journal_id>/react", methods=["POST"])
@jwt_required()
def toggle_journal_reaction(journal_id):
    current_user_id = _get_current_user_id()
    if not current_user_id:
        return jsonify({"success": False, "message": "Không tìm thấy người dùng"}), 404

    journal = Journal.query.get_or_404(journal_id)

    if not _can_view_journal(journal, current_user_id):
        return (
            jsonify({"success": False, "message": "Không thể tương tác bài viết riêng tư"}),
            403,
        )

    existing = JournalReaction.query.filter_by(
        journal_id=journal_id, user_id=current_user_id
    ).first()

    if existing:
        db.session.delete(existing)
        is_liked = False
    else:
        db.session.add(
            JournalReaction(journal_id=journal_id, user_id=current_user_id)
        )
        is_liked = True

        # Tạo thông báo cho chủ bài viết (hàm tự bỏ qua nếu tự thích bài của mình)
        actor = User.query.get(current_user_id)
        actor_name = actor.username if actor else "Ai đó"
        _create_notification(
            user_id=journal.user_id,
            actor_id=current_user_id,
            notif_type="like",
            message=f'{actor_name} đã thích nhật ký "{journal.title}" của bạn.',
            journal_id=journal.id,
        )

    db.session.commit()
    likes_count = JournalReaction.query.filter_by(journal_id=journal_id).count()

    return (
        jsonify(
            {
                "success": True,
                "is_liked": is_liked,
                "likes_count": likes_count,
            }
        ),
        200,
    )


@app.route("/api/journals/<int:journal_id>/comments", methods=["GET"])
@jwt_required()
def get_journal_comments(journal_id):
    current_user_id = _get_current_user_id()
    Journal.query.get_or_404(journal_id)
    comments = (
        JournalComment.query.filter_by(journal_id=journal_id)
        .order_by(JournalComment.id.asc())
        .all()
    )
    return jsonify({
        "success": True,
        "data": [c.to_dict(current_user_id) for c in comments],
    }), 200


@app.route("/api/journals/<int:journal_id>/comments", methods=["POST"])
@jwt_required()
def add_journal_comment(journal_id):
    current_user_id = _get_current_user_id()
    journal = Journal.query.get_or_404(journal_id)
    data = request.get_json() or {}

    comment_type = (data.get("comment_type") or "text").strip()
    content = (data.get("content") or "").strip()
    image_base64 = data.get("image")
    audio_base64 = data.get("audio")
    gif_url = (data.get("gif_url") or "").strip()
    audio_duration = int(data.get("audio_duration") or 0)
    reply_to_id = data.get("reply_to_id")

    image_url = _save_chat_media(image_base64, "comment_images", "jpg") if image_base64 else None
    audio_url = _save_chat_media(audio_base64, "comment_audios", "m4a") if audio_base64 else None

    if image_url:
        comment_type = "image"
    elif audio_url:
        comment_type = "audio"
    elif gif_url:
        comment_type = "gif"
        image_url = gif_url
    elif comment_type == "sticker":
        if not content:
            return jsonify({"success": False, "message": "Sticker không hợp lệ"}), 400
    else:
        comment_type = "text"
        if not content:
            return jsonify({"success": False, "message": "Nội dung bình luận không được trống"}), 400

    comment = JournalComment(
        journal_id=journal_id,
        user_id=current_user_id,
        comment_type=comment_type,
        content=content,
        image_url=image_url,
        audio_url=audio_url,
        audio_duration=audio_duration,
        reply_to_id=reply_to_id,
    )
    db.session.add(comment)
    db.session.commit()

    return jsonify({
        "success": True,
        "message": "Đã đăng bình luận",
        "data": comment.to_dict(current_user_id),
    }), 201


@app.route("/api/comments/<int:comment_id>", methods=["PUT"])
@jwt_required()
def update_comment(comment_id):
    current_user_id = _get_current_user_id()
    comment = JournalComment.query.get_or_404(comment_id)

    if comment.user_id != current_user_id:
        return jsonify({"success": False, "message": "Bạn không có quyền sửa bình luận này"}), 403
    if comment.comment_type != "text":
        return jsonify({"success": False, "message": "Chỉ hỗ trợ chỉnh sửa bình luận văn bản"}), 400

    data = request.get_json() or {}
    new_content = (data.get("content") or "").strip()
    if not new_content:
        return jsonify({"success": False, "message": "Nội dung không được để trống"}), 400

    comment.content = new_content
    comment.is_edited = True
    comment.edited_at = datetime.utcnow()
    db.session.commit()

    return jsonify({
        "success": True,
        "message": "Đã cập nhật bình luận",
        "data": comment.to_dict(current_user_id),
    }), 200


@app.route("/api/comments/<int:comment_id>/react", methods=["POST"])
@jwt_required()
def react_comment(comment_id):
    current_user_id = _get_current_user_id()
    comment = JournalComment.query.get_or_404(comment_id)
    data = request.get_json() or {}
    emoji = data.get("reaction")

    comment.reaction = None if comment.reaction == emoji else emoji
    db.session.commit()

    return jsonify({
        "success": True,
        "data": comment.to_dict(current_user_id),
    }), 200

# 1. Lấy chi tiết 1 trang nhật ký (kèm trạng thái chủ sở hữu & tương tác)
@app.route("/api/journals/<int:journal_id>", methods=["GET"])
@jwt_required()
def get_journal_detail(journal_id):
    current_user_id = _get_current_user_id()
    journal = Journal.query.get_or_404(journal_id)

    if not _can_view_journal(journal, current_user_id):
        return jsonify({"success": False, "message": "Bạn không có quyền xem nhật ký này"}), 403

    data = serialize_feed_item(journal, current_user_id)
    data["is_owner"] = journal.user_id == current_user_id
    return jsonify({"success": True, "data": data}), 200


# 2. Lấy danh sách các tài khoản đã thích bài viết
@app.route("/api/journals/<int:journal_id>/likers", methods=["GET"])
@jwt_required()
def get_journal_likers(journal_id):
    current_user_id = _get_current_user_id()
    journal = Journal.query.get_or_404(journal_id)

    if not _can_view_journal(journal, current_user_id):
        return jsonify({"success": False, "message": "Bài viết không công khai"}), 403

    reactions = (
        JournalReaction.query.filter_by(journal_id=journal_id)
        .order_by(JournalReaction.created_at.desc())
        .all()
    )

    likers = []
    for r in reactions:
        u = User.query.get(r.user_id)
        if u:
            likers.append(
                {
                    "id": u.id,
                    "username": u.username,
                    "avatar": u.avatar,
                    "is_me": u.id == current_user_id,
                }
            )

    return jsonify({"success": True, "data": likers}), 200


# 3. Chỉnh sửa bình luận (Chỉ chủ nhân của bình luận mới được sửa)
@app.route("/api/comments/<int:comment_id>", methods=["PUT"])
@jwt_required()
def update_journal_comment(comment_id):
    current_user_id = _get_current_user_id()
    comment = JournalComment.query.get_or_404(comment_id)

    if comment.user_id != current_user_id:
        return jsonify({"success": False, "message": "Bạn chỉ có thể sửa bình luận của chính mình"}), 403

    data = request.get_json() or {}
    content = (data.get("content") or "").strip()
    if not content:
        return jsonify({"success": False, "message": "Nội dung bình luận không được để trống"}), 400

    comment.content = content
    db.session.commit()

    return jsonify({
        "success": True,
        "message": "Đã cập nhật bình luận",
        "data": {
            "id": comment.id,
            "content": comment.content,
        },
    }), 200


# 4. Xóa bình luận (Người viết bình luận HOẶC Chủ sở hữu nhật ký đều xóa được)
@app.route("/api/comments/<int:comment_id>", methods=["DELETE"])
@jwt_required()
def delete_journal_comment(comment_id):
    current_user_id = _get_current_user_id()
    comment = JournalComment.query.get_or_404(comment_id)
    journal = Journal.query.get(comment.journal_id)

    is_comment_owner = comment.user_id == current_user_id
    is_journal_owner = journal is not None and journal.user_id == current_user_id

    if not is_comment_owner and not is_journal_owner:
        return jsonify({"success": False, "message": "Bạn không có quyền xóa bình luận này"}), 403

    journal_id = comment.journal_id
    db.session.delete(comment)
    db.session.commit()

    comments_count = JournalComment.query.filter_by(journal_id=journal_id).count()
    return jsonify({
        "success": True,
        "message": "Đã xóa bình luận",
        "comments_count": comments_count,
    }), 200

@app.route("/api/users/friends", methods=["GET"])
@jwt_required()
def get_mutual_friends():
    current_user_id = _get_current_user_id()

    following_ids = {
        f.following_id
        for f in UserFollow.query.filter_by(follower_id=current_user_id).all()
    }
    follower_ids = {
        f.follower_id
        for f in UserFollow.query.filter_by(following_id=current_user_id).all()
    }
    friend_ids = list(following_ids & follower_ids)

    if not friend_ids:
        return jsonify({"success": True, "data": []}), 200

    friends = User.query.filter(User.id.in_(friend_ids)).all()
    result = [
        {
            "id": u.id,
            "username": u.username,
            "avatar": u.avatar,
        }
        for u in friends
    ]
    return jsonify({"success": True, "data": result}), 200

@app.route("/api/notifications", methods=["GET"])
@jwt_required()
def get_notifications():
    current_user_id = _get_current_user_id()
    notifs = (
        Notification.query.filter_by(user_id=current_user_id)
        .order_by(Notification.created_at.desc())
        .limit(50)
        .all()
    )

    unread_count = Notification.query.filter_by(
        user_id=current_user_id, is_read=False
    ).count()

    data = []
    for n in notifs:
        actor = User.query.get(n.actor_id)
        data.append(
            {
                "id": n.id,
                "type": n.notif_type,
                "message": n.message,
                "journal_id": n.journal_id,
                "is_read": n.is_read,
                "created_at": (
                    n.created_at.strftime("%H:%M • %d/%m/%Y") if n.created_at else ""
                ),
                "actor": {
                    "id": actor.id if actor else None,
                    "username": actor.username if actor else "Thành viên",
                    "avatar": actor.avatar if actor else None,
                },
            }
        )

    return jsonify(
        {"success": True, "unread_count": unread_count, "data": data}
    ), 200


@app.route("/api/notifications/<int:notif_id>/read", methods=["PUT"])
@jwt_required()
def mark_notification_read(notif_id):
    current_user_id = _get_current_user_id()
    notif = Notification.query.filter_by(
        id=notif_id, user_id=current_user_id
    ).first_or_404()
    notif.is_read = True
    db.session.commit()
    return jsonify({"success": True}), 200


@app.route("/api/notifications/read-all", methods=["PUT"])
@jwt_required()
def mark_all_notifications_read():
    current_user_id = _get_current_user_id()
    Notification.query.filter_by(
        user_id=current_user_id, is_read=False
    ).update({"is_read": True})
    db.session.commit()
    return jsonify({"success": True}), 200

def _save_chat_media(raw_data, subfolder="chat", default_ext="png"):
    """Lưu chuỗi Base64 (data:image/...;base64,... hoặc data:audio/...;base64,...) thành file trong uploads/"""
    if not raw_data:
        return None
    if raw_data.startswith("/uploads/") or raw_data.startswith("http"):
        return raw_data
    try:
        header, b64_body = (
            raw_data.split(",", 1) if "," in raw_data else ("", raw_data)
        )
        ext = default_ext
        if "image/jpeg" in header or "image/jpg" in header:
            ext = "jpg"
        elif "image/png" in header:
            ext = "png"
        elif "audio/m4a" in header or "audio/mp4" in header:
            ext = "m4a"
        elif "audio/aac" in header:
            ext = "aac"
        elif "audio/wav" in header:
            ext = "wav"
        elif "audio/mpeg" in header or "audio/mp3" in header:
            ext = "mp3"

        upload_dir = os.path.join(app.root_path, "uploads", subfolder)
        os.makedirs(upload_dir, exist_ok=True)
        filename = f"{uuid.uuid4().hex}.{ext}"
        filepath = os.path.join(upload_dir, filename)
        with open(filepath, "wb") as f:
            f.write(base64.b64decode(b64_body))
        return f"/uploads/{subfolder}/{filename}"
    except Exception as e:
        print("Lỗi lưu media chat:", e)
        return None


@app.route("/api/messages/conversations", methods=["GET"])
@jwt_required()
def get_conversations():
    try:
        current_user_id = _get_current_user_id()
        if not current_user_id:
            return jsonify({"success": False, "message": "Không tìm thấy người dùng"}), 404

        following_ids = {
            f.following_id
            for f in UserFollow.query.filter_by(follower_id=current_user_id).all()
        }
        follower_ids = {
            f.follower_id
            for f in UserFollow.query.filter_by(following_id=current_user_id).all()
        }
        friend_ids = following_ids & follower_ids

        all_msgs = (
            ChatMessage.query.filter(
                db.or_(
                    ChatMessage.sender_id == current_user_id,
                    ChatMessage.receiver_id == current_user_id,
                )
            )
            .order_by(ChatMessage.id.desc())
            .all()
        )

        conversations = []
        seen_partner_ids = set()
        total_unread = 0

        for m in all_msgs:
            partner_id = m.receiver_id if m.sender_id == current_user_id else m.sender_id
            if m.receiver_id == current_user_id and not m.is_read:
                total_unread += 1

            if partner_id in seen_partner_ids:
                continue
            seen_partner_ids.add(partner_id)

            partner = User.query.get(partner_id)
            if not partner:
                continue

            unread_from_partner = ChatMessage.query.filter_by(
                sender_id=partner_id,
                receiver_id=current_user_id,
                is_read=False,
            ).count()

            # Hiển thị xem trước phù hợp với loại tin nhắn
            if m.is_recalled:
                preview_text = "Tin nhắn đã bị thu hồi"
            elif m.msg_type == "image":
                preview_text = "📷 [Hình ảnh]" if not m.content else f"📷 {m.content}"
            elif m.msg_type == "audio":
                preview_text = f"🎤 [Tin nhắn thoại {m.audio_duration or 0}s]"
            elif m.msg_type == "sticker":
                preview_text = f"🎨 [Nhãn dán] {m.content or ''}"
            elif m.msg_type == "gif":
                preview_text = "🎞️ [GIF]"
            else:
                preview_text = m.content or ""

            conversations.append(
                {
                    "partner": {
                        "id": partner.id,
                        "username": partner.username,
                        "avatar": partner.avatar,
                        "is_friend": partner.id in friend_ids,
                    },
                    "last_message": preview_text,
                    "last_time": m.created_at.strftime("%H:%M %d/%m") if m.created_at else "",
                    "is_last_mine": m.sender_id == current_user_id,
                    "is_last_read": m.is_read,
                    "unread_count": unread_from_partner,
                }
            )

        return jsonify({"success": True, "data": conversations, "total_unread": total_unread}), 200
    except Exception as e:
        return jsonify({"success": False, "message": f"Lỗi server: {str(e)}"}), 500


@app.route("/api/messages/<int:partner_id>", methods=["GET"])
@jwt_required()
def get_chat_messages(partner_id):
    current_user_id = _get_current_user_id()
    if not current_user_id:
        return jsonify({"success": False, "message": "Không tìm thấy người dùng"}), 404

    partner = User.query.get_or_404(partner_id)

    # Đánh dấu các tin nhắn đối phương gửi là đã đọc & ghi nhận thời điểm xem
    unread_msgs = ChatMessage.query.filter_by(
        sender_id=partner_id, receiver_id=current_user_id, is_read=False
    ).all()
    if unread_msgs:
        now = datetime.utcnow()
        for um in unread_msgs:
            um.is_read = True
            um.read_at = now
        db.session.commit()

    msgs = (
        ChatMessage.query.filter(
            db.or_(
                db.and_(
                    ChatMessage.sender_id == current_user_id,
                    ChatMessage.receiver_id == partner_id,
                ),
                db.and_(
                    ChatMessage.sender_id == partner_id,
                    ChatMessage.receiver_id == current_user_id,
                ),
            )
        )
        .order_by(ChatMessage.id.asc())
        .limit(150)
        .all()
    )

    return jsonify(
        {
            "success": True,
            "partner": {
                "id": partner.id,
                "username": partner.username,
                "avatar": partner.avatar,
            },
            "data": [m.to_dict(current_user_id) for m in msgs],
        }
    ), 200


@app.route("/api/messages/<int:partner_id>", methods=["POST"])
@jwt_required()
def send_chat_message(partner_id):
    current_user_id = _get_current_user_id()
    if not current_user_id:
        return jsonify({"success": False, "message": "Không tìm thấy người dùng"}), 404

    if current_user_id == partner_id:
        return jsonify({"success": False, "message": "Không thể tự nhắn tin cho chính mình"}), 400

    User.query.get_or_404(partner_id)
    data = request.get_json() or {}

    msg_type = (data.get("msg_type") or "text").strip()
    content = (data.get("content") or "").strip()
    image_base64 = data.get("image")
    audio_base64 = data.get("audio")
    gif_url = (data.get("gif_url") or "").strip()
    audio_duration = int(data.get("audio_duration") or 0)
    reply_to_id = data.get("reply_to_id")

    image_url = _save_chat_media(image_base64, "chat_images", "jpg") if image_base64 else None
    audio_url = _save_chat_media(audio_base64, "chat_audios", "m4a") if audio_base64 else None

    if image_url:
        msg_type = "image"
    elif audio_url:
        msg_type = "audio"
    elif gif_url:
        msg_type = "gif"
        image_url = gif_url
    elif msg_type == "sticker":
        if not content:
            return jsonify({"success": False, "message": "Sticker không hợp lệ"}), 400
    else:
        msg_type = "text"
        if not content:
            return jsonify({"success": False, "message": "Tin nhắn không được trống"}), 400

    msg = ChatMessage(
        sender_id=current_user_id,
        receiver_id=partner_id,
        msg_type=msg_type,
        content=content,
        image_url=image_url,
        audio_url=audio_url,
        audio_duration=audio_duration,
        reply_to_id=reply_to_id,
    )
    db.session.add(msg)
    db.session.commit()

    return jsonify({"success": True, "data": msg.to_dict(current_user_id)}), 201


@app.route("/api/messages/item/<int:msg_id>/react", methods=["POST"])
@jwt_required()
def react_chat_message(msg_id):
    current_user_id = _get_current_user_id()
    msg = ChatMessage.query.get_or_404(msg_id)
    if current_user_id not in (msg.sender_id, msg.receiver_id):
        return jsonify({"success": False, "message": "Không có quyền thao tác"}), 403

    data = request.get_json() or {}
    emoji = data.get("reaction")
    msg.reaction = None if msg.reaction == emoji else emoji
    db.session.commit()
    return jsonify({"success": True, "data": msg.to_dict(current_user_id)}), 200


@app.route("/api/messages/item/<int:msg_id>/recall", methods=["POST"])
@jwt_required()
def recall_chat_message(msg_id):
    current_user_id = _get_current_user_id()
    msg = ChatMessage.query.get_or_404(msg_id)
    if msg.sender_id != current_user_id:
        return jsonify({"success": False, "message": "Chỉ có thể thu hồi tin nhắn của bạn"}), 403

    msg.is_recalled = True
    db.session.commit()
    return jsonify({"success": True, "data": msg.to_dict(current_user_id)}), 200

@app.route("/api/messages/item/<int:msg_id>", methods=["PUT"])
@jwt_required()
def edit_chat_message(msg_id):
    current_user_id = _get_current_user_id()
    msg = ChatMessage.query.get_or_404(msg_id)

    if msg.sender_id != current_user_id:
        return jsonify({"success": False, "message": "Chỉ có thể chỉnh sửa tin nhắn của bạn"}), 403
    if msg.is_recalled:
        return jsonify({"success": False, "message": "Không thể sửa tin nhắn đã thu hồi"}), 400
    if msg.msg_type != "text":
        return jsonify({"success": False, "message": "Chỉ hỗ trợ chỉnh sửa tin nhắn văn bản"}), 400

    data = request.get_json() or {}
    new_content = (data.get("content") or "").strip()
    if not new_content:
        return jsonify({"success": False, "message": "Nội dung tin nhắn không được để trống"}), 400

    msg.content = new_content
    msg.is_edited = True
    msg.edited_at = datetime.utcnow()
    db.session.commit()

    return jsonify({"success": True, "data": msg.to_dict(current_user_id)}), 200

if __name__ == "__main__":
    with app.app_context():
        db.create_all()
        # Tự động bổ sung các cột mới cho bảng messages nếu bảng đã tồn tại từ trước
        alter_queries = [
            "ALTER TABLE messages ADD COLUMN IF NOT EXISTS msg_type VARCHAR(20) NOT NULL DEFAULT 'text';",
            "ALTER TABLE messages ADD COLUMN IF NOT EXISTS image_url TEXT;",
            "ALTER TABLE messages ADD COLUMN IF NOT EXISTS audio_url TEXT;",
            "ALTER TABLE messages ADD COLUMN IF NOT EXISTS audio_duration INTEGER DEFAULT 0;",
            "ALTER TABLE messages ADD COLUMN IF NOT EXISTS read_at TIMESTAMP;",
            "ALTER TABLE messages ADD COLUMN IF NOT EXISTS reply_to_id INTEGER REFERENCES messages(id);",
            "ALTER TABLE messages ADD COLUMN IF NOT EXISTS reaction VARCHAR(20);",
            "ALTER TABLE messages ADD COLUMN IF NOT EXISTS is_recalled BOOLEAN NOT NULL DEFAULT FALSE;",
            "ALTER TABLE messages ADD COLUMN IF NOT EXISTS is_edited BOOLEAN NOT NULL DEFAULT FALSE;",
            "ALTER TABLE messages ADD COLUMN IF NOT EXISTS edited_at TIMESTAMP;",
        ]
        comment_alter_queries = [
            "ALTER TABLE journal_comments ADD COLUMN IF NOT EXISTS comment_type VARCHAR(20) NOT NULL DEFAULT 'text';",
            "ALTER TABLE journal_comments ADD COLUMN IF NOT EXISTS image_url TEXT;",
            "ALTER TABLE journal_comments ADD COLUMN IF NOT EXISTS audio_url TEXT;",
            "ALTER TABLE journal_comments ADD COLUMN IF NOT EXISTS audio_duration INTEGER DEFAULT 0;",
            "ALTER TABLE journal_comments ADD COLUMN IF NOT EXISTS reply_to_id INTEGER REFERENCES journal_comments(id) ON DELETE SET NULL;",
            "ALTER TABLE journal_comments ADD COLUMN IF NOT EXISTS reaction VARCHAR(20);",
            "ALTER TABLE journal_comments ADD COLUMN IF NOT EXISTS is_edited BOOLEAN NOT NULL DEFAULT FALSE;",
            "ALTER TABLE journal_comments ADD COLUMN IF NOT EXISTS edited_at TIMESTAMP;",
        ]
        for q in comment_alter_queries:
            try:
                db.session.execute(text(q))
            except Exception as e:
                db.session.rollback()
                print("Comment migration note:", e)
        db.session.commit()
    app.run(debug=True, port=5000)