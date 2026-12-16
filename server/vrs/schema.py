"""資料表定義（唯一來源）：建表 SQL 與欄位中文說明。

資料庫 zms_eyetrack：單位設定（單一公司）、使用者、功能權限、登入工作階段、頭盔裝置、使用紀錄、眼動校正、注視熱點、操作紀錄。
"""

# 功能代號：眼動追蹤空間介面的各 App 與管理功能。等級 0 無、1 使用、2 維護
FUNCS = [
    ("HOME", "空間主畫面與語音教學", "環形 App 主畫面、側邊分頁、語音動態教學"),
    ("CALIB", "眼動校正", "1 校正自己的眼動；2 查看全部使用者的校正紀錄"),
    ("PRAC", "注視練習", "注視泡泡、找找看、注視追蹤、眼控貪吃蛇等練習遊戲"),
    ("HEAT", "注視熱點分析", "1 錄製與查看自己的熱點；2 查看全部使用者熱點"),
    ("DEMO", "控制元件示範", "開關、滑桿、環形量表、拖曳縮放、主題切換"),
    ("MEDIA", "相簿與音樂", "內建範例相簿、音樂播放"),
    ("MEMO", "備忘錄與眼控鍵盤", "常用語、眼控打字、備忘錄"),
    ("REPT", "使用報表", "1 查看全部使用者紀錄；2 匯出與刪除紀錄"),
    ("USER", "帳號與權限管理", "2 新增、修改帳號與權限"),
]
FUNC_NAMES = {f[0]: f[1] for f in FUNCS}
LEVEL_NAMES = {0: "無", 1: "使用", 2: "維護"}

# 角色範本（新增帳號時套用，之後可逐項調整）
ROLES = {
    "admin": ("管理員", {f[0]: 2 for f in FUNCS}),
    "teacher": ("指導員", {"HOME": 1, "CALIB": 2, "PRAC": 1, "HEAT": 2, "DEMO": 1, "MEDIA": 1, "MEMO": 1, "REPT": 1, "USER": 0}),
    "student": ("使用者", {"HOME": 1, "CALIB": 1, "PRAC": 1, "HEAT": 1, "DEMO": 1, "MEDIA": 1, "MEMO": 1, "REPT": 0, "USER": 0}),
    "guest": ("訪客", {"HOME": 1, "CALIB": 1, "PRAC": 1, "HEAT": 1, "DEMO": 1, "MEDIA": 1, "MEMO": 1, "REPT": 0, "USER": 0}),
}

# (表名, 中文名稱, [(欄位, SQL 型別與屬性, 中文說明)], 其他限制)
TABLES = [
    ("sys_meta", "系統參數", [
        ("k", "VARCHAR(40) NOT NULL PRIMARY KEY", "參數代號"),
        ("v", "TEXT", "參數值")], []),
    ("sys_company", "單位設定（單一公司／機構）", [
        ("id", "INT NOT NULL PRIMARY KEY", "固定 1"),
        ("name", "VARCHAR(120) NOT NULL DEFAULT ''", "機構名稱（VR 裡入口與報表顯示）"),
        ("phone", "VARCHAR(40) NOT NULL DEFAULT ''", "電話"),
        ("address", "VARCHAR(200) NOT NULL DEFAULT ''", "地址"),
        ("contact", "VARCHAR(60) NOT NULL DEFAULT ''", "聯絡人"),
        ("show_users", "TINYINT NOT NULL DEFAULT 1", "VR 登入時顯示帳號清單（點名字＋輸入 PIN 碼）"),
        ("pass_score", "INT NOT NULL DEFAULT 60", "及格分數（使用報表標示）")], []),
    ("sys_user", "使用者", [
        ("uid", "VARCHAR(30) NOT NULL PRIMARY KEY", "帳號"),
        ("name", "VARCHAR(60) NOT NULL", "姓名"),
        ("pw_hash", "VARCHAR(200) NOT NULL", "密碼雜湊（PBKDF2；管理網頁登入用）"),
        ("pin_hash", "VARCHAR(200) NOT NULL DEFAULT ''", "VR 登入 PIN 碼雜湊（4～6 位數字，VR 裡用數字鍵盤輸入）"),
        ("role", "VARCHAR(20) NOT NULL DEFAULT 'student'", "角色範本"),
        ("dept", "VARCHAR(40) NOT NULL DEFAULT ''", "單位／單位"),
        ("active", "TINYINT NOT NULL DEFAULT 1", "啟用"),
        ("demo", "TINYINT NOT NULL DEFAULT 0", "虛擬範例帳號（可一鍵清除）"),
        ("last_login", "DATETIME NULL", "最近登入"),
        ("created_at", "DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP", "建立時間")], []),
    ("sys_user_perm", "使用者功能權限", [
        ("uid", "VARCHAR(30) NOT NULL", "帳號"),
        ("func", "VARCHAR(10) NOT NULL", "功能代號"),
        ("lvl", "TINYINT NOT NULL DEFAULT 0", "等級 0 無、1 使用、2 維護")], ["PRIMARY KEY (uid, func)"]),
    ("sys_session", "登入工作階段", [
        ("token", "VARCHAR(64) NOT NULL PRIMARY KEY", "權杖"),
        ("uid", "VARCHAR(30) NOT NULL", "帳號"),
        ("device_id", "VARCHAR(64) NOT NULL DEFAULT ''", "裝置"),
        ("created_at", "DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP", "登入時間"),
        ("last_seen", "DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP", "最近使用")], ["KEY ix_uid (uid)"]),
    ("vr_device", "頭盔裝置", [
        ("device_id", "VARCHAR(64) NOT NULL PRIMARY KEY", "裝置代號（程式第一次開啟時產生）"),
        ("name", "VARCHAR(80) NOT NULL DEFAULT ''", "裝置名稱（可改，例如 Quest Pro 1 號機）"),
        ("platform", "VARCHAR(40) NOT NULL DEFAULT ''", "平台（Quest／Windows…）"),
        ("version", "VARCHAR(20) NOT NULL DEFAULT ''", "程式版本"),
        ("ip", "VARCHAR(45) NOT NULL DEFAULT ''", "最近連線位址"),
        ("uid", "VARCHAR(30) NOT NULL DEFAULT ''", "最近登入帳號"),
        ("allowed", "TINYINT NOT NULL DEFAULT 1", "允許連線"),
        ("last_seen", "DATETIME NULL", "最近連線")], []),
    ("vr_record", "使用紀錄", [
        ("id", "BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY", "流水號"),
        ("rid", "VARCHAR(48) NOT NULL", "紀錄代號（頭盔端產生，重送不會重複）"),
        ("uid", "VARCHAR(30) NOT NULL", "帳號"),
        ("kind", "VARCHAR(20) NOT NULL", "類別（calib 校正、practice 練習、heat 熱點、demo 範例）"),
        ("item", "VARCHAR(120) NOT NULL", "項目"),
        ("score", "INT NOT NULL DEFAULT 0", "得分"),
        ("total", "INT NOT NULL DEFAULT 0", "滿分"),
        ("at", "DATETIME NOT NULL", "完成時間"),
        ("device_id", "VARCHAR(64) NOT NULL DEFAULT ''", "裝置"),
        ("created_at", "DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP", "上傳時間")],
     ["UNIQUE KEY ux_rid (rid)", "KEY ix_uid_at (uid, at)"]),
    ("eye_calib", "眼動校正紀錄", [
        ("id", "BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY", "流水號"),
        ("rid", "VARCHAR(48) NOT NULL", "紀錄代號（頭盔端產生，重送不會重複）"),
        ("uid", "VARCHAR(30) NOT NULL", "帳號"),
        ("at", "DATETIME NOT NULL", "校正時間"),
        ("points", "INT NOT NULL DEFAULT 0", "校正點數"),
        ("err_deg", "DECIMAL(6,2) NOT NULL DEFAULT 0", "平均誤差（度，越小越準）"),
        ("max_deg", "DECIMAL(6,2) NOT NULL DEFAULT 0", "最大誤差（度）"),
        ("source", "VARCHAR(20) NOT NULL DEFAULT ''", "眼動來源（eyes 真實眼動、head 頭部方向、mouse 滑鼠、sim 模擬）"),
        ("detail", "TEXT", "各點誤差 JSON"),
        ("device_id", "VARCHAR(64) NOT NULL DEFAULT ''", "裝置")],
     ["UNIQUE KEY ux_rid (rid)", "KEY ix_uid_at (uid, at)"]),
    ("eye_gaze", "注視熱點錄製", [
        ("id", "BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY", "流水號"),
        ("rid", "VARCHAR(48) NOT NULL", "紀錄代號"),
        ("uid", "VARCHAR(30) NOT NULL", "帳號"),
        ("at", "DATETIME NOT NULL", "錄製時間"),
        ("scene", "VARCHAR(60) NOT NULL DEFAULT ''", "觀看的畫面（範例圖片名稱）"),
        ("secs", "DECIMAL(7,1) NOT NULL DEFAULT 0", "錄製秒數"),
        ("n", "INT NOT NULL DEFAULT 0", "注視點數"),
        ("fixations", "INT NOT NULL DEFAULT 0", "凝視次數（停留 ≥ 0.1 秒）"),
        ("points", "MEDIUMTEXT", "注視點 JSON [[x,y,t]…]，x、y 為 0～1"),
        ("source", "VARCHAR(20) NOT NULL DEFAULT ''", "眼動來源"),
        ("device_id", "VARCHAR(64) NOT NULL DEFAULT ''", "裝置")],
     ["UNIQUE KEY ux_rid (rid)", "KEY ix_uid_at (uid, at)"]),
    ("sys_audit_log", "操作紀錄", [
        ("id", "BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY", "流水號"),
        ("at", "DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP", "時間"),
        ("uid", "VARCHAR(30) NOT NULL DEFAULT ''", "使用者"),
        ("action", "VARCHAR(30) NOT NULL", "動作"),
        ("target", "VARCHAR(80) NOT NULL DEFAULT ''", "對象"),
        ("detail", "TEXT", "內容")], ["KEY ix_at (at)"]),
]


def ddl():
    out = []
    for name, _cn, cols, extra in TABLES:
        body = ",\n  ".join(["`%s` %s" % (c, t) for c, t, _ in cols] + list(extra))
        out.append("CREATE TABLE IF NOT EXISTS `%s` (\n  %s\n) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4" % (name, body))
    return out
