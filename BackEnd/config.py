import os
from datetime import timedelta

BASE_DIR = os.path.abspath(os.path.dirname(__file__))

class Config:
    # Thay 'mat_khau_dung' bằng mật khẩu Postgres thực tế của bạn
    SQLALCHEMY_DATABASE_URI = os.getenv(
        "DATABASE_URL", 
        "postgresql://postgres:123@localhost:5432/product_db"
    )
    SQLALCHEMY_TRACK_MODIFICATIONS = False
    
    JWT_SECRET_KEY = os.getenv("JWT_SECRET_KEY", "super-secret-key-change-this-in-production")
    JWT_ACCESS_TOKEN_EXPIRES = timedelta(hours=1)

    UPLOAD_FOLDER = os.path.join(BASE_DIR, "uploads")
    AVATAR_FOLDER = os.path.join(UPLOAD_FOLDER, "avatars")
    JOURNAL_FOLDER = os.path.join(UPLOAD_FOLDER, "journals")
    AUDIO_FOLDER = os.path.join(UPLOAD_FOLDER, "audios")