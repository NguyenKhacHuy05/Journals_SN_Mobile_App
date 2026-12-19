import json
from app import app, save_image_as_png
from models import db, User, Journal


def migrate_base64_to_png():
    with app.app_context():
        migrated_avatars = 0
        migrated_journal_imgs = 0

        # 1. Chuyển đổi Avatar cũ trong bảng users
        users = User.query.all()
        for user in users:
            if user.avatar and not user.avatar.startswith(("/uploads/", "http")):
                new_url = save_image_as_png(user.avatar, subfolder="avatars")
                if new_url:
                    user.avatar = new_url
                    migrated_avatars += 1

        # 2. Chuyển đổi danh sách ảnh cũ trong bảng journals
        journals = Journal.query.all()
        for journal in journals:
            if not journal.images:
                continue

            try:
                raw_list = json.loads(journal.images)
            except Exception:
                continue

            if not isinstance(raw_list, list):
                continue

            updated_list = []
            has_changed = False

            for img_item in raw_list:
                if isinstance(img_item, str) and not img_item.startswith(
                    ("/uploads/", "http")
                ):
                    new_url = save_image_as_png(img_item, subfolder="journals")
                    if new_url:
                        updated_list.append(new_url)
                        migrated_journal_imgs += 1
                        has_changed = True
                elif isinstance(img_item, str):
                    updated_list.append(img_item)

            if has_changed:
                journal.images = json.dumps(updated_list, ensure_ascii=False)

        db.session.commit()
        print("==========================================")
        print(f"Hoàn tất! Đã chuyển {migrated_avatars} ảnh đại diện sang .png")
        print(f"Hoàn tất! Đã chuyển {migrated_journal_imgs} ảnh nhật ký sang .png")
        print("==========================================")


if __name__ == "__main__":
    migrate_base64_to_png()