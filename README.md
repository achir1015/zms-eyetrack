# 資料助秘眼動追蹤
<img width="1920" height="1005" alt="image" src="https://github.com/user-attachments/assets/1103a3d3-4ebd-49ad-8a74-67060a70cff4" />
說明


https://github.com/user-attachments/assets/a403d254-7f10-4783-a5f8-c3644b0a437c


用 **Meta Quest Pro** 的眼動追蹤＋手勢捏合，體驗空間運算介面：**看著就選取、捏一下就點選**。
Quest Pro 預設顯示彩色真實房間（透視），App 圖示排成可左右翻頁的弧形主畫面，視窗可搬移、縮放、關閉。
所有圖示與介面皆為原創設計。

開發：吳玉柱 先生 與 Claude AI Opus 5.5

## 下載

- Meta Quest Pro：[ZMSEyeTrack-Quest.apk](https://github.com/achir1015/zms-eyetrack/releases/latest/download/ZMSEyeTrack-Quest.apk)
- Windows（含管理伺服器）：[ZMSEyeTrack-Setup.exe](https://github.com/achir1015/zms-eyetrack/releases/latest/download/ZMSEyeTrack-Setup.exe)
- macOS（Apple 公證）：[ZMSEyeTrack-macOS.dmg](https://github.com/achir1015/zms-eyetrack/releases/latest/download/ZMSEyeTrack-macOS.dmg)

## 功能

| 類別 | App |
|---|---|
| 入門 | 使用教學（真人語音動態教學 12 步）、眼動校正（9 點，算角度誤差並套用修正） |
| 注視練習 | 注視泡泡、注視追蹤（平滑追視）、找找看（視覺搜尋）、**眼控貪吃蛇（VR 立體版）** |
| 寫實 VR 眼控遊戲 | **眼瞄星際**（太空射擊，盯著目標鎖定發射）、**眼控賽車**（左駕跑車跑台灣山區公路，看哪裡開哪裡）、**眼控飛行**（飛越峽谷與山中湖泊穿光圈）、**卡車巡檢**（大卡車自動行駛，用眼睛巡檢即時後照鏡、儀表警示燈、路旁標誌）、**駕照筆試**（交通部公路局機車 808 題／汽車 1090 題筆試題庫，在台灣街景中停車作答） |
| 分析 | 注視熱點（範例圖片＋I-DT 凝視偵測＋路徑重播）、眼動紀錄器（每秒 30 筆，CSV 匯出；自由觀看／世界固定／頭部固定／移動球四種條件） |
| 示範 | 控制元件（主題分頁、開關、環形量表、滑桿、拖曳與縮放） |
| 生活 | 範例相簿、音樂、常用語備忘、眼控鍵盤（注音／英數／常用詞）、時鐘 |
| 系統 | 我的紀錄、帳號（PIN 登入、虛擬測試帳號）、環境（透視／虛擬客廳／星空）、設定、關於與更新 |

點選方式：捏合、手把板機、**注視停留**、**刻意眨眼**（Quest Pro 臉部追蹤），可同時開啟。

**完全不用手**：雙手放下 3 秒會自動改用注視停留（看著約 1.5 秒點選，圖示外圈光圈縮小表示進度）；
正前方下方的「✋ 暫停偵測雙手」按鈕可隨時用眼睛點選，暫停後手在鏡頭前也不理會，一律用眼睛操作。

電腦版（沒有頭盔時測試用）：滑鼠＝眼睛、左鍵＝捏、右鍵拖曳轉頭、Esc 回主畫面；
也可切換「模擬眼動」示範，或連接眼動鼠的 Tobii 眼動儀（127.0.0.1:47961）。

## 眼動管理伺服器（電腦）

Python＋pywebview＋內附 MariaDB（埠 3918、網頁 47941、區網探索 UDP 47942）。
帳號與權限（管理員／指導員／使用者／訪客，9 項功能各自設定無／使用／維護）、使用紀錄、眼動校正、注視熱點圖、報表匯出。
內建虛擬測試範例：示範單位、5 個帳號（網頁密碼 demo123、PIN 1234）、每位範例使用者的校正與熱點資料，可一鍵移除。

## 建置

```
bash tools/build_quest.sh     # Quest APK（金鑰在專案外 ../keystore，不進 git）
python server/tools/build_server.py
bash tools/build_win.sh       # Windows 安裝程式＋免安裝 zip
bash platform/macos/build-dmg.sh   # 在 Mac 上：匯出、簽章、公證、DMG
python tools/make_voice.py    # 真人語音（IndexTTS，權杖放 data/hf_token.txt）
python tools/make_art.py      # 圖示與範例圖片
```

隱私：眼動資料只存在本機；連線自己單位的管理伺服器時才上傳到該電腦。


## 素材來源

- 駕照筆試題目與標誌圖：交通部公路局「汽車／機車駕照筆試題庫」公開 PDF（依著作權法第 9 條，依法令舉行之考試試題不受著作權保護），由 `tools/make_drivequiz.py` 轉出。
- 天空 HDRI 與照片材質：Poly Haven（CC0），清單見 `assets/CREDITS-polyhaven.txt`。
- 車輛、機車、電線桿、水塔、檳榔樹等寫實模型：本系列自行以 TRELLIS 產生。
- 街景、透天厝、騎樓、山路、峽谷、座艙全部以程式產生（原創造型，招牌只用一般店名，沒有任何品牌）。
