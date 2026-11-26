# 給 Claude 的專案規則（ㄅㄆㄇ小火車）

這份是這個專案的「記憶」。每個在這個專案裡工作的 Claude 都要照著做。它是「畫畫小鎮」（https://github.com/yaufan/APP_Kids_Paint）、「字母寵物」（https://github.com/yaufan/APP_Kids_Paint_for_learning_writing）、「動物小餐廳」（https://github.com/yaufan/APP_Kids_Cook）、「小卡認天下」（https://github.com/yaufan/APP_Kids_Card_Game）、「想一想樂園」（https://github.com/yaufan/APP_Kids_Brainstorming）、「眼尖尖大挑戰」（https://github.com/yaufan/APP_Kids_FalseCharge）、「迷宮小冒險」（https://github.com/yaufan/APP_Kids_maze）和「小小生活家」（https://github.com/yaufan/APP_Kids_live_circ）的兄弟 APP，技術和流程照那邊（畫風不同），這裡寫這個專案自己的事。程式的架構最接近小小生活家（Python 畫 SVG、ParentPass、休息時間），有疑問先看那邊怎麼做。

## 和使用者合作
- **一律用繁體中文回覆**，用白話說明，少用技術名詞；要用的話順便解釋。
- 使用者用手機上的 Claude App 看對話，**打不開 artifact 連結**。圖片、影片、聲音、QR code 都用傳檔案的方式（SendUserFile）給。
- 設計階段：每個想法都畫成草圖（`docs/mockups/`）傳給使用者看，再問。
- 之後每做完一版：給示範影片片段、手機截圖、下載 QR code（和畫畫小鎮一樣）。
- 有要使用者決定的事，列出選項和我的建議，再問。
- 不要開 pull request，除非使用者要求。用了網路搜尋，回覆最後附「Sources:」和連結。

## 這個 APP
- 給 **4～6 歲**的小朋友，在台灣，國語為主：學注音符號。一列小火車，每個符號是一節車廂，學會就掛上去；火車沿台灣地圖七站開（台北→高雄）。
- 玩法：認符號、聽聽找找、寫寫看（筆順照教育部手冊，引擎參考字母寵物）、押韻接龍、家裡找找（離開螢幕的任務）；拼拼看和四聲旗子 0.2 才做。
- 符號順序：七站常用的先（ㄚㄧㄨㄛㄜ → ㄅㄆㄇㄈ → …… → 捲舌音最後），家長模式可以切成課本順序。
- 語音：手機國語語音不會念單獨的符號，所以每個符號用同音國字給語音念（ㄅ播、ㄆ坡、ㄇ摸……），永遠接著念詞（「播，爸爸」）；不用麥克風。0.1 要在使用者手機上試聽整張表。
- 兩個難度：小火車（4～5 歲）、大火車（5～6 歲）。司機小動物只選外表，不取名字。
- 設計在 [docs/design.md](docs/design.md)，改設計時一起改它；草圖在 `docs/mockups/`。
- 畫風：**軟膠公仔風**，只做一種（圓滾滾亮亮的軟膠玩具：飽和色、大反光、深色邊）。要和兄弟 APP 的畫風**不一樣**。
- 不會失敗：點錯不扣分，只念一次正確的；沒有倒數和排名。
- 每次玩多久由家長設定（預設 15 分鐘），時間到了溫柔地休息，說「換你去做了！」。
- 免費版：第 1、2 站＋認符號、聽聽找找、寫寫看；完整版：全部七站和其他玩法。購買只在家長模式。
- 技術名稱：Flutter 專案 `bopomofo_train`、applicationId `com.yaufan.bopomofotrain`、APK `bopomofo-train-版本-arm64.apk`、簽章環境變數 `BOPOMOFO_TRAIN_KEYSTORE`。
- 資安：不接受別的 APP 傳來的頁面（`flutter_deeplinking_enabled` 關掉、`overridePlatformDefaultLocation`），家長模式只能從家長關卡進去（`ParentPass`），不要任何權限。
- 不連網、不定位、沒有廣告、沒有帳號。以後上架要收費：免費下載一部分，一次買斷完整版，購買只在家長模式（要過家長關卡）。
- 每個動作都要有音效，全部用程式合成。
- 授權：非商業使用（`LICENSE`），中英文版本；別人做的部分（字型）在 `NOTICE.md`。
- 名稱：ㄅㄆㄇ小火車。GitHub：https://github.com/yaufan/APP_Kids_Bopomofo

## GitHub Actions
- 工作流程（照小小生活家；第一次放上 main 前要先問）：
  - `app.yml`（App）：推到 `main` 而且改到 `app/**` 時跑分析、全部測試（含完整流程）、打包 APK，約 15～20 分鐘。
  - `release.yml`（Release）：推到 `main` 而且改到 `app/pubspec.yaml`、`CHANGELOG.md` 或它自己時，版本還沒發布過就打包三個 APK 放上 Releases，約 20 分鐘；版本沒變約 1 分鐘。
  - `cleanup.yml`：手動，刪舊的建置檔案，約 1 分鐘。
- 推工作分支（`claude/...`）不會啟動任何工作流程。
- 簽章：和畫畫小鎮用**同一把測試金鑰**（別名 `kidspaint`），Secrets 名稱一樣：`ANDROID_KEYSTORE_BASE64`、`ANDROID_KEYSTORE_PASSWORD`，要放在這個專案的 Actions → Secrets → Repository secrets。指紋 `TEST_KEY_SHA256` 寫在工作流程裡。以後上架要換成正式的上傳金鑰。
- 發新版本：`app/pubspec.yaml` 的 `version`、`app/lib/app/version.dart` 的預設值、`CHANGELOG.md` 最上面一段（`## 版本 …`）三個要一致（`test/version_test.dart` 檢查）。
- **任何會啟動 Actions 的動作，都要先問使用者，等使用者同意才做**，問的時候說清楚四件事：
  1. 會跑哪些工作流程。
  2. 這次大約用掉幾分鐘。
  3. 這個月目前用了多少。
  4. 跑完大約還剩多少。

  規則和畫畫小鎮的 `CLAUDE.md` 一樣；那個帳號每月 2,000 分鐘是所有私有專案共用的，Mac 主機的 1 分鐘算 10 分鐘。

## Git
- **發布新版本、做成可以安裝的 APK、給下載 QR code**：照 skill `release-kids-app`（`.claude/skills/release-kids-app/SKILL.md`），兄弟 APP 共用同一份。
- 在系統指定的 `claude/...` 工作分支上開發，commit 完就推這個分支。
- commit 訊息用英文寫清楚改了什麼和為什麼，結尾加系統要求的署名行。不要寫模型名稱。
- 不能 commit：金鑰、密碼、不公開的文件、`__pycache__`。

## 和畫畫小鎮共用的做法（開始寫程式時照著做）
- Flutter 3.47.8、Riverpod、flutter_svg、audioplayers、flutter_tts。存檔是一個 JSON 檔（`app/lib/core/store.dart`），沒有用 drift，所以本機跑測試**不用** sqlite 那段，直接 `flutter test`。
- 觸控：用原始的手指事件（`Listener`），手指一碰就畫。不要用拖曳手勢，它要移動 36 點才開始，小朋友短短的一筆會不見。
- 圖和聲音都用程式產生（SVG 用 Python 畫；聲音用 numpy 合成），不用別人的素材。
- 本機測試：在 `app/` 裡 `flutter test`（不含 `test/flow_test.dart`），`flutter analyze` 要零問題。以後加了 drift，才照畫畫小鎮的 `tools/run_tests.sh`（pubspec 的 sqlite 那段不能 commit）。
- 完整流程和截圖：`flutter test test/flow_test.dart`，截圖在 `app/build/screenshots/`。
- 示範影片（每一版都要給使用者）：在 `app/` 裡 `flutter test test/demo/demo_video_test.dart --dart-define=DEMO=true`（約 5～10 分鐘，要 ffmpeg），再在專案根目錄 `python3 tools/demo_audio.py` 把背景音樂和音效混進去。輸出 `app/build/demo/demo.mp4`；`chapters.txt` 是每一段開始的格數（每秒 10 格），用來剪新功能的片段。

## 程式在哪裡
- `design/bopomofo.py`：37 個符號（兩種順序的七站、聲母韻母、例詞、大火車的形狀小故事、家裡找找的提示）、92 個有圖的詞（不標聲調的注音、在家找得到嗎）、每個符號的筆順，寫成 `app/assets/bopomofo.json`；`preview` 把筆順疊在字型上畫出來。說明和**還沒對照教育部手冊確認的筆順**在 `docs/bopomofo.md`。
- `app/lib/core/`：`book.dart`（讀 json：符號、詞的開頭和尾巴、押韻、很像的音）、`voice.dart`（**同音國字表**，`speakable()` 把符號換成國字，語音永遠拿不到符號；只念最新的一句、背景不念）、`lines.dart`（「ㄅ，爸爸。」「ㄠ，貓，ㄇ、ㄠ，貓。」）、`quiz.dart`（聽聽找找和押韻接龍的出題規則）、`game.dart`（設定、每個符號的進度、哪一站走完、今天的任務、休息、`Sitting` 這次玩了多久、`GateLock` 家長關卡連錯的鎖 1／5／15 分鐘）、`writing.dart`（字母寵物的描字引擎，小路寬 20）、存檔、聲音、providers。
- `app/lib/app/`：router 和休息時間（`app.dart`：`RestGuard` 家長關卡、家長模式、家裡找找和背景的時間不算玩的時間，在背景不檢查；玩到哪裡存成 `Sitting`，關掉 10 分鐘內再打開接著算；手機時間往回調不多玩、不提早結束休息；休息時只能去家裡找找；切到背景時關掉家長模式）、火車（`train.dart`：車廂、火車頭、轉的輪子和煙）、共用元件（`widgets.dart`：`SystemBack` 手機的返回鍵、`IdleClose` 家長模式 5 分鐘沒碰就關、`HushOnLeave`、`Later`）、文字（`strings.dart`）、`map_layout.dart`（`design/art/mapart.py` 產生的車站位置）。
- `app/lib/features/`：選司機（`driver`）、火車站和地圖（`home`：`StationFit` 依螢幕高度排地圖、火車和按鈕）、認符號（`see`）、聽聽找找（`listen`）、寫寫看（`write`）、押韻接龍（`rhyme`）、家裡找找（`find`；`/find?found=1` 從休息的「找到了」直接選貼紙）、休息（`rest`）、家長關卡和家長模式（`parent`）；`common.dart` 是每輪結束的按鈕和下面那排小車廂。
- 圖：`design/art/`（`kit.py` 軟膠公仔畫法、`train.py`、`mapart.py`、`words.py`、`ui.py`、`icon.py`；`build.py all` 產生和檢查，`fluttercheck` 用真的 flutter_svg 比對）；約定在 `docs/art.md`。聲音：`design/sounds/make_sounds.py`（README 有每個檔案）。
- 測試：`rules_test`、`strokes_test`、`art_test`、`safety_test`、`version_test`、`screens_test`（玩的時間、換畫面時的語音、寫寫看快點、家裡找找過午夜；0.1.2 的幾組：背景、關掉再打開、時間往回調、休息的找到了、返回鍵、家長模式自己關、家長關卡的鎖、語音）、`layout_test`（360×640 到平板，火車站都排得下，截圖在 `app/build/screenshots/small/`）、`flow_test`（手機和平板走完全部玩法，截圖在 `app/build/screenshots/`）、`demo/demo_video_test.dart`（`--dart-define=DEMO=true`，再 `python3 tools/demo_audio.py`）。

## 目前的狀態（2026-11-26）
- 0.1.1 已發布（2026-11-15）：Releases 有三個 APK，App 和 Release 都成功（0.1.0 同一天發布；第一次 Secrets 密碼貼錯，重貼後才成功）。
- **0.1.2 做好了、還沒發布**（在 `claude/relaxed-albattani-6mbwpz` 分支；推 `main` 要先問使用者）。本機分析、單元和畫面測試、手機和平板的完整流程都過了。修的問題：
  - 玩的時間：背景的時間不算進這次可以玩的時間（0.1.1 只修了今天的統計）、在背景不會開始休息；關掉 10 分鐘內再打開接著算（存在存檔）；家長關卡上的時間不算；手機時間往回調不會提早結束休息；休息關掉 APP 也還在。
  - 家裡找找的時間不算玩的時間；休息畫面有「找到了！」，可以貼貼紙。
  - 火車站在 360×640 的小手機上排得下（以前大約多出 80～130 點，最下面的司機被切掉）。
  - 手機的返回鍵不會關掉 APP；家長關卡和家長模式切到背景或 5 分鐘沒碰就回到火車站；家長關卡連錯的鎖 1／5／15 分鐘，存在存檔裡。
  - 聲音用媒體音量、不搶聲音（震動和靜音也聽得到）；音樂開和停照順序。Android 11 以上找得到手機的語音；語音一開始連著兩句不會互相打斷、背景不念、只念最新的一句。
  - 不備份、不搬到新手機；打包時多檢查相機、麥克風、聯絡人、照片的權限。
- 還沒修的小問題：時間到時正在玩的那一輪直接被中斷（兄弟 APP 讓那一輪先玩完）。
- 還沒在真手機上試：**第一件事是用家長模式的「語音試聽」把 37 個同音字聽一遍**（ㄥ 先用「鞥」），念不好的換字（`app/lib/core/voice.dart`）；聲音也還沒用耳朵聽過（靜音和震動模式下也要聽）。筆順有 15 個還沒對照教育部手冊（`docs/bopomofo.md`）。小手機上的火車站要用真的 360×640 手機看一次。
