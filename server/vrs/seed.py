"""第一次建立資料庫時寫入：單位設定、虛擬測試用範例帳號（與 頭盔端內建的範例帳號相同）、範例使用紀錄。"""
import random

from . import passwords
from .schema import ROLES

# 範例帳號：網頁密碼 demo123、頭盔 PIN 碼 1234（學習與測試用，管理網頁可一鍵清除）
DEMO_USERS = [
    ("demo_admin", "示範管理員", "admin", "示範"),
    ("demo_teacher", "林曉晴 職能治療師（示範指導員）", "teacher", "復健科"),
    ("demo_s1", "王建民（示範使用者）", "student", "眼控體驗 A 組"),
    ("demo_s2", "黃美玲（示範使用者）", "student", "眼控體驗 A 組"),
    ("demo_s3", "陳志豪（示範使用者）", "student", "眼控體驗 B 組"),
    ("guest", "訪客", "guest", ""),
]
DEMO_ITEMS = [("practice", "注視泡泡（60 秒）", 30), ("practice", "找找看（10 題）", 10), ("practice", "注視追蹤（30 秒）", 100),
              ("demo", "控制元件示範操作", 10)]
SCENES = ["客廳照片", "海報設計", "網頁畫面"]


def _demo_points(rng, scene):
    """產生一段看起來像真人的注視資料：在幾個興趣區之間跳視、停留時微小抖動。"""
    hot = {"客廳照片": [(0.3, 0.45), (0.7, 0.4), (0.5, 0.75)], "海報設計": [(0.5, 0.2), (0.5, 0.55), (0.25, 0.85)],
           "網頁畫面": [(0.15, 0.1), (0.5, 0.35), (0.8, 0.2), (0.3, 0.7)]}[scene]
    pts, t = [], 0.0
    while t < 12.0:
        cx, cy = rng.choice(hot)
        cx += rng.gauss(0, 0.05)
        cy += rng.gauss(0, 0.05)
        for _ in range(rng.randint(6, 25)):            # 一次凝視 0.2～0.8 秒（每 1/30 秒一點）
            pts.append([round(min(1, max(0, cx + rng.gauss(0, 0.008))), 3), round(min(1, max(0, cy + rng.gauss(0, 0.008))), 3), round(t, 2)])
            t += 1 / 30
    return pts


def write_perms(db, uid, perms):
    db.exec("DELETE FROM sys_user_perm WHERE uid=%s", (uid,))
    db.exec_many("INSERT INTO sys_user_perm (uid, func, lvl) VALUES (%s,%s,%s)",
                 [(uid, f, int(l)) for f, l in perms.items()])


def seed_demo(db):
    pw = passwords.make("demo123")
    pin = passwords.make("1234")
    for uid, name, role, dept in DEMO_USERS:
        if db.value("SELECT COUNT(*) FROM sys_user WHERE uid=%s", (uid,)):
            continue
        db.exec("INSERT INTO sys_user (uid, name, pw_hash, pin_hash, role, dept, demo) VALUES (%s,%s,%s,%s,%s,%s,1)",
                (uid, name, pw if uid != "guest" else "", pin if uid != "guest" else "", role, dept))
        write_perms(db, uid, ROLES[role][1])
    rng = random.Random(2026)
    rows = []
    for uid in ("demo_s1", "demo_s2", "demo_s3"):
        for d in range(8):
            kind, item, total = rng.choice(DEMO_ITEMS)
            rows.append(("demo-%s-%d" % (uid, d), uid, kind, item, rng.randint(total // 2, total), total,
                         "2026-12-%02d %02d:%02d:00" % (1 + d, 9 + rng.randint(0, 7), rng.randint(0, 59))))
    db.exec_many("INSERT IGNORE INTO vr_record (rid, uid, kind, item, score, total, at, device_id) "
                 "VALUES (%s,%s,%s,%s,%s,%s,%s,'demo')", rows)


    import json
    for uid in ("demo_s1", "demo_s2", "demo_s3"):
        for d in range(3):
            errs = [round(abs(rng.gauss(1.2, 0.5)), 2) for _ in range(9)]
            db.exec("INSERT IGNORE INTO eye_calib (rid, uid, at, points, err_deg, max_deg, source, detail, device_id) "
                    "VALUES (%s,%s,%s,9,%s,%s,'sim',%s,'demo')",
                    ("demo-c-%s-%d" % (uid, d), uid, "2026-12-%02d 09:%02d:00" % (2 + d * 3, rng.randint(0, 59)),
                     round(sum(errs) / 9, 2), max(errs), json.dumps(errs)))
            scene = SCENES[d % 3]
            pts = _demo_points(rng, scene)
            db.exec("INSERT IGNORE INTO eye_gaze (rid, uid, at, scene, secs, n, fixations, points, source, device_id) "
                    "VALUES (%s,%s,%s,%s,%s,%s,%s,%s,'sim','demo')",
                    ("demo-g-%s-%d" % (uid, d), uid, "2026-12-%02d 10:%02d:00" % (2 + d * 3, rng.randint(0, 59)), scene,
                     round(pts[-1][2], 1), len(pts), rng.randint(14, 26), json.dumps(pts)))


def remove_demo(db):
    uids = [r["uid"] for r in db.rows("SELECT uid FROM sys_user WHERE demo=1")]
    for uid in uids:
        db.exec("DELETE FROM sys_user_perm WHERE uid=%s", (uid,))
        db.exec("DELETE FROM sys_session WHERE uid=%s", (uid,))
    db.exec("DELETE FROM vr_record WHERE kind='demo' OR device_id='demo'")
    db.exec("DELETE FROM eye_calib WHERE device_id='demo'")
    db.exec("DELETE FROM eye_gaze WHERE device_id='demo'")
    db.exec("DELETE FROM sys_user WHERE demo=1")
    return len(uids)


def seed_all(db, first=False):
    if not db.value("SELECT COUNT(*) FROM sys_company"):
        db.exec("INSERT INTO sys_company (id, name) VALUES (1, '資料助秘眼動體驗中心（範例）')")
    if first:
        seed_demo(db)
