import json
from flask_sqlalchemy import SQLAlchemy
from datetime import datetime

# Khởi tạo đối tượng SQLAlchemy
db = SQLAlchemy()

class Role(db.Model):
    __tablename__ = "roles"
    id = db.Column(db.Integer, primary_key=True)
    name = db.Column(db.String(50), unique=True, nullable=False)
    description = db.Column(db.String(255))
    users = db.relationship("User", backref="role_info", lazy=True)

class User(db.Model):
    __tablename__ = "users"
    id = db.Column(db.Integer, primary_key=True)
    username = db.Column(db.String(50), unique=True, nullable=False)
    email = db.Column(db.String(100), unique=True, nullable=False)
    password_hash = db.Column(db.String(255), nullable=False)
    role_id = db.Column(db.Integer, db.ForeignKey("roles.id"), nullable=False)
    is_active = db.Column(db.Boolean, default=True)
    reset_otp = db.Column(db.String(6), nullable=True)
    reset_otp_expiry = db.Column(db.DateTime, nullable=True)
    avatar = db.Column(db.Text, nullable=True)
    def to_dict(self):
        return {
            "id": self.id,
            "username": self.username,
            "email": self.email,
            "role": self.role_info.name if self.role_info else "user",
            "is_active": self.is_active,
            "avatar": self.avatar,
        }

class Note(db.Model):
    __tablename__ = "notes"

    id = db.Column(db.Integer, primary_key=True)
    title = db.Column(db.String(255), nullable=False)
    content = db.Column(db.Text, nullable=False)  # Nội dung Rich Text dạng HTML
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    # Khóa ngoại liên kết với người dùng
    user_id = db.Column(db.Integer, db.ForeignKey("users.id"), nullable=False)
    user = db.relationship("User", backref=db.backref("notes", lazy=True))

    def to_dict(self):
        return {
            "id": self.id,
            "title": self.title,
            "content": self.content,
            "created_at": self.created_at.isoformat() if self.created_at else None,
            "updated_at": self.updated_at.isoformat() if self.updated_at else None,
            "user_id": self.user_id
        }

def to_dict(self):
    return {
        "id": self.id,
        "title": self.title,
        "content": self.content,
        "created_at": self.created_at.isoformat() if self.created_at else None,
        "updated_at": self.updated_at.isoformat() if self.updated_at else None,
        "user_id": self.user_id
    }

# ------------------------------------------------------------------
# Model Nhật ký (Journal)
# ------------------------------------------------------------------
class Journal(db.Model):
    __tablename__ = "journals"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id"), nullable=False)
    entry_date = db.Column(db.String(20), nullable=False)  # Định dạng YYYY-MM-DD
    title = db.Column(db.String(255), nullable=False)
    content = db.Column(db.Text, nullable=True)
    mood = db.Column(db.String(50), nullable=True)
    images = db.Column(db.Text, nullable=True)  # Lưu chuỗi JSON mảng ảnh Base64
    audios = db.Column(db.Text, default="[]")
    todos = db.Column(db.Text, nullable=True)   # Lưu chuỗi JSON mảng To-Do
    created_at = db.Column(db.DateTime, default=db.func.current_timestamp())
    updated_at = db.Column(
        db.DateTime,
        default=db.func.current_timestamp(),
        onupdate=db.func.current_timestamp(),
    )

    visibility = db.Column(db.String(20), nullable=False, default='private', server_default='private')

    user = db.relationship("User", backref=db.backref("journals", lazy=True))

    def to_dict(self):
        return {
            'id': self.id,
            'user_id': self.user_id,
            'author_name': self.user.username if self.user else 'Ẩn danh',
            'author_avatar': self.user.avatar if self.user else None,
            'entry_date': self.entry_date,
            'title': self.title,
            'content': self.content,
            'mood': self.mood,
            'visibility': self.visibility or 'private',
            'images': json.loads(self.images) if isinstance(self.images, str) and self.images else (self.images or []),
            'audios': json.loads(self.audios) if isinstance(self.audios, str) and self.audios else (self.audios or []),
            'todos': json.loads(self.todos) if isinstance(self.todos, str) and self.todos else (self.todos or []),
            'created_at': self.created_at.isoformat() if self.created_at else None,
        }
class JournalReaction(db.Model):
    __tablename__ = 'journal_reactions'
    id = db.Column(db.Integer, primary_key=True)
    journal_id = db.Column(db.Integer, db.ForeignKey('journals.id', ondelete='CASCADE'), nullable=False)
    user_id = db.Column(db.Integer, db.ForeignKey('users.id', ondelete='CASCADE'), nullable=False)
    created_at = db.Column(db.DateTime, default=datetime.utcnow)

    __table_args__ = (
        db.UniqueConstraint('journal_id', 'user_id', name='uq_journal_user_reaction'),
    )

class JournalComment(db.Model):
    __tablename__ = "journal_comments"

    id = db.Column(db.Integer, primary_key=True)
    journal_id = db.Column(db.Integer, db.ForeignKey("journals.id"), nullable=False)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id"), nullable=False)

    # text | image | audio | sticker | gif
    comment_type = db.Column(db.String(20), default="text", nullable=False)
    content = db.Column(db.Text, nullable=True, default="")
    image_url = db.Column(db.Text, nullable=True)
    audio_url = db.Column(db.Text, nullable=True)
    audio_duration = db.Column(db.Integer, default=0)

    reply_to_id = db.Column(db.Integer, db.ForeignKey("journal_comments.id"), nullable=True)
    reaction = db.Column(db.String(20), nullable=True)
    is_edited = db.Column(db.Boolean, default=False, nullable=False)
    edited_at = db.Column(db.DateTime, nullable=True)

    created_at = db.Column(db.DateTime, default=datetime.utcnow)

    user = db.relationship("User", backref="journal_comments")
    reply_to = db.relationship("JournalComment", remote_side=[id], uselist=False)

    def to_dict(self, current_user_id=None):
        reply_data = None
        if self.reply_to:
            t = self.reply_to.comment_type
            if t == "image":
                preview = "[Hình ảnh]"
            elif t == "audio":
                preview = "[Bình luận thoại]"
            elif t == "sticker":
                preview = f"[Sticker] {self.reply_to.content or ''}"
            elif t == "gif":
                preview = "[GIF]"
            else:
                preview = self.reply_to.content or ""

            reply_data = {
                "id": self.reply_to.id,
                "username": self.reply_to.user.username if self.reply_to.user else "Thành viên",
                "content": preview,
            }

        return {
            "id": self.id,
            "journal_id": self.journal_id,
            "user_id": self.user_id,
            "username": self.user.username if self.user else "Thành viên",
            "avatar": self.user.avatar if self.user else None,
            "is_mine": (self.user_id == current_user_id) if current_user_id else False,
            "comment_type": self.comment_type or "text",
            "content": self.content or "",
            "image_url": self.image_url,
            "audio_url": self.audio_url,
            "audio_duration": self.audio_duration or 0,
            "reaction": self.reaction,
            "is_edited": self.is_edited,
            "edited_at": self.edited_at.strftime("%H:%M") if self.edited_at else None,
            "reply_to": reply_data,
            "created_at": self.created_at.strftime("%H:%M %d/%m") if self.created_at else "",
        }

class UserFollow(db.Model):
    __tablename__ = 'user_follows'
    id = db.Column(db.Integer, primary_key=True)
    follower_id = db.Column(db.Integer, db.ForeignKey('users.id', ondelete='CASCADE'), nullable=False)
    following_id = db.Column(db.Integer, db.ForeignKey('users.id', ondelete='CASCADE'), nullable=False)
    created_at = db.Column(db.DateTime, default=datetime.utcnow)

    __table_args__ = (
        db.UniqueConstraint('follower_id', 'following_id', name='uq_follower_following'),
    )

class Notification(db.Model):
    __tablename__ = "notifications"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(
        db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
    )  # Người nhận thông báo
    actor_id = db.Column(
        db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )  # Người thực hiện hành động
    notif_type = db.Column(
        db.String(30), nullable=False
    )  # 'like' | 'comment' | 'follow' | 'new_post'
    journal_id = db.Column(
        db.Integer, db.ForeignKey("journals.id", ondelete="CASCADE"), nullable=True
    )
    message = db.Column(db.String(255), nullable=False)
    is_read = db.Column(db.Boolean, default=False, nullable=False)
    created_at = db.Column(db.DateTime, default=datetime.utcnow, nullable=False)


def _create_notification(user_id, actor_id, notif_type, message, journal_id=None):
    # Không tự gửi thông báo cho chính mình
    if not user_id or not actor_id or user_id == actor_id:
        return
    notif = Notification(
        user_id=user_id,
        actor_id=actor_id,
        notif_type=notif_type,
        journal_id=journal_id,
        message=message,
    )
    db.session.add(notif)

class Message(db.Model):
    __tablename__ = "messages"

    id = db.Column(db.Integer, primary_key=True)
    sender_id = db.Column(db.Integer, db.ForeignKey("users.id"), nullable=False)
    receiver_id = db.Column(db.Integer, db.ForeignKey("users.id"), nullable=False)

    # text | image | audio | sticker | gif | recalled
    msg_type = db.Column(db.String(20), default="text", nullable=False)
    content = db.Column(db.Text, nullable=True, default="")
    image_url = db.Column(db.Text, nullable=True)
    audio_url = db.Column(db.Text, nullable=True)
    audio_duration = db.Column(db.Integer, default=0)

    is_read = db.Column(db.Boolean, default=False, nullable=False)
    read_at = db.Column(db.DateTime, nullable=True)

    reply_to_id = db.Column(db.Integer, db.ForeignKey("messages.id"), nullable=True)
    reaction = db.Column(db.String(20), nullable=True)
    is_recalled = db.Column(db.Boolean, default=False, nullable=False)
    is_edited = db.Column(db.Boolean, default=False, nullable=False)
    edited_at = db.Column(db.DateTime, nullable=True)

    created_at = db.Column(db.DateTime, default=datetime.utcnow)

    reply_to = db.relationship("Message", remote_side=[id], uselist=False)

    def to_dict(self, current_user_id):
        reply_data = None
        if self.reply_to:
            t = self.reply_to.msg_type
            if self.reply_to.is_recalled:
                reply_preview = "Tin nhắn đã thu hồi"
            elif t == "image":
                reply_preview = "[Hình ảnh]"
            elif t == "audio":
                reply_preview = "[Tin nhắn thoại]"
            elif t == "sticker":
                reply_preview = f"[Sticker] {self.reply_to.content or ''}"
            elif t == "gif":
                reply_preview = "[GIF]"
            else:
                reply_preview = self.reply_to.content or ""

            reply_data = {
                "id": self.reply_to.id,
                "sender_id": self.reply_to.sender_id,
                "content": reply_preview,
            }

        return {
            "id": self.id,
            "sender_id": self.sender_id,
            "receiver_id": self.receiver_id,
            "is_mine": self.sender_id == current_user_id,
            "msg_type": "recalled" if self.is_recalled else self.msg_type,
            "content": "Tin nhắn đã bị thu hồi" if self.is_recalled else (self.content or ""),
            "image_url": None if self.is_recalled else self.image_url,
            "audio_url": None if self.is_recalled else self.audio_url,
            "audio_duration": self.audio_duration or 0,
            "is_read": self.is_read,
            "read_at": self.read_at.strftime("%H:%M") if self.read_at else None,
            "reaction": None if self.is_recalled else self.reaction,
            "is_recalled": self.is_recalled,
            "is_edited": self.is_edited,
            "edited_at": self.edited_at.strftime("%H:%M") if self.edited_at else None,
            "reply_to": reply_data,
            "created_at": self.created_at.strftime("%H:%M") if self.created_at else "",
        }