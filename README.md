# 相簿整理 PhotoCleaner — 管道驗證版

這是第一階段：只驗證「Windows 寫程式 → GitHub 雲端編譯 → 下載 IPA → 安裝到 iPhone」這條路能跑通。
功能只有一個：請求相簿權限、顯示照片張數。

## 檔案結構

```
PhotoCleaner/
├── project.yml                        # XcodeGen 專案描述（不是 Xcode 專案檔）
├── Sources/
│   ├── PhotoCleanerApp.swift
│   └── ContentView.swift
├── Support/                           # Info.plist 由 XcodeGen 自動生成，不需要手動寫
├── .github/workflows/build-ios.yml    # 雲端編譯腳本
└── .gitignore
```

關鍵設計：**不在本機放 .xcodeproj**。GitHub 的 macOS 機器每次建置時用 XcodeGen 生成專案檔，
所以在 Windows 上完全不需要 Xcode，也不會出現「專案檔損壞」這種問題。

---

## 一次性的準備工作

### 1. 註冊一個專用的 Apple ID
只用來簽名，不要用你日常的主帳號。註冊時就開啟雙因素認證（2FA），後面簽名必須要。

### 2. 安裝 Git
下載 <https://git-scm.com/download/win>，一路下一步安裝完成。
裝完開 PowerShell 輸入 `git --version`，有版本號就成功。

### 3. 安裝 GitHub Desktop（可選，比較好上手）
<https://desktop.github.com>。不想打指令就用它，功能一樣。

### 4. Windows 端安裝簽名所需的環境
- iTunes：**必須從 apple.com 下載**，不要用 Microsoft Store 版本（Store 版沒有 Sideloadly 需要的驅動）
  <https://www.apple.com/itunes/download/win64>
- iCloud for Windows（同樣從 apple.com 下載）
- Sideloadly：<https://sideloadly.io>

### 5. iPhone 端
- 設定 → 隱私權與安全性 → **開發者模式** → 開啟 → 重開機 → 開機後再確認一次
- 用 USB 連電腦，手機上點「信任這部電腦」

---

## 步驟一：把專案推上 GitHub

1. 用瀏覽器登入 GitHub，右上角 **＋ → New repository**
2. Repository name 填 `photo-cleaner`
3. 選 **Private**（私有，不會有人看到你的程式）
4. **不要**勾選 Add a README / .gitignore / license，保持空白
5. 點 Create repository

接著開 PowerShell，逐行貼上（把 `你的帳號` 換成你的 GitHub 使用者名稱）：

```powershell
cd "C:\Users\User\Doubao\chats\2026-12-07\new-chat-1\PhotoCleaner"
git init -b main
git add .
git commit -m "init pipeline test"
git remote add origin https://github.com/你的帳號/photo-cleaner.git
git push -u origin main
```

執行 `git push` 時會跳出瀏覽器要你登入 GitHub，按授權即可。

用 GitHub Desktop 的話：File → Add local repository → 選 `PhotoCleaner` 資料夾 → Publish repository → 取消勾選 Keep this code private 之外的選項維持預設 → Publish。

---

## 步驟二：等雲端編譯

1. 打開 `https://github.com/你的帳號/photo-cleaner/actions`
2. 會看到一個叫 **Build unsigned IPA** 的任務在跑，黃色圓點代表進行中
3. 大約 5 到 10 分鐘，變成綠色勾勾代表成功
4. 點進那次執行，頁面最下方 **Artifacts** 區塊，點 `PhotoCleaner-unsigned-ipa` 下載
5. 解壓下載的 zip，裡面是 `PhotoCleaner-unsigned.ipa`

如果變成紅色叉叉，點進去看哪一步失敗，把錯誤訊息貼給我。

---

## 步驟三：安裝到 iPhone

1. iPhone 用 USB 連上電腦，解鎖並點「信任」
2. 打開 Sideloadly
3. 把 `PhotoCleaner-unsigned.ipa` 拖進左上角的 IPA 框
4. `Apple account` 填你**專用的那個 Apple ID**
5. 點 **Start**
6. 跳出視窗要密碼 → 輸入；如果要驗證碼 → 從手機或信箱拿六位數填入
7. 等它顯示 Done，手機桌面會出現「相簿整理」

**第一次開啟前必須做這一步**：到 設定 → 一般 → VPN 與裝置管理 → 開發者 App → 點你的 Apple ID → 信任。
沒做這步，App 一開就閃退。

再開 App，按「允許存取相簿」，畫面上出現照片張數 = 整條管道打通。

---

## 之後每次改版

改完程式碼後：

```powershell
cd "C:\Users\User\Doubao\chats\2026-12-07\new-chat-1\PhotoCleaner"
git add .
git commit -m "update"
git push
```

等 Actions 跑完、重新下載 IPA、用 Sideloadly 覆蓋安裝。免費帳號簽名的 App **7 天後失效**，
到期前重跑一次 Sideloadly 就好（用同一個 Apple ID 重裝，資料會保留）。

---

## 常見錯誤對照

| 現象 | 原因 | 處理 |
|---|---|---|
| Actions 紅叉在 `xcodegen generate` | project.yml 縮排錯 | 貼錯誤訊息給我 |
| Actions 紅叉在 build | Swift 語法錯誤 | 看 log 最後 20 行 |
| Sideloadly 卡在 Connecting | iTunes 是 Store 版 | 移除後裝 apple.com 版 |
| 安裝成功但一開就閃退 | 沒開開發者模式 | 設定裡開啟後重開機 |
| 提示 Unable to install / 重複 bundle id | 舊版還裝著 | 先刪掉舊 App 再裝 |
| 提示 Maximum App IDs reached | 免費帳號一週上限 | 等七天或改用付費帳號 |