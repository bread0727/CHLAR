# 手機／iPad 雲端一鍵同步設定指南（約 2 分鐘，只需做 1 次）

設定好之後，你喺 **iPhone / iPad** 打開 [https://bread0727.github.io/CHLAR/](https://bread0727.github.io/CHLAR/)（可以按分享 →「加入主畫面」當 App 用），**只需要輸入密碼 `081220`**，就唔使開電腦都可以一鍵：
- 同步最新資料庫並觸發 GitHub 雲端重新畫牌
- 即時睇雲端 Build 進度與最新 12 位 Commit SHA
- 手機改站名牌底色／平假名並自動上傳 GitHub

---

## 步驟 1：喺 GitHub 加兩個 Secrets（令 GitHub Actions 自動運作）
打開 `https://github.com/bread0727/CHLAR/settings/secrets/actions` → 按 **New repository secret**，新增：
1. `AR_SUPABASE_URL`：你本機 `.env.local` 內嘅 Supabase Project URL
2. `AR_SUPABASE_ANON_KEY`：你本機 `.env.local` 內嘅 Supabase Anon Key

> 完成後，就算唔用 Worker，GitHub Actions 都會**每 6 小時自動**幫你檢查同更新所有指示牌！

---

## 步驟 2：建立 GitHub Fine-Grained Token（俾 Worker 代你觸發雲端 Sync）
打開 `https://github.com/settings/personal-access-tokens/new`：
- **Token name**：`AR-Cloud-Sync`
- **Repository access**：Only select repositories → 揀 **`bread0727/CHLAR`**
- **Permissions → Repository permissions**：
  - **Actions**：`Read and write`
  - **Contents**：`Read and write`
- 按 **Generate token** 並複製（`github_pat_...`）。

---

## 步驟 3：部署 Cloudflare Worker（免費）
1. 登入 [https://dash.cloudflare.com](https://dash.cloudflare.com) → **Workers & Pages** → **Create** → **Create Worker**，改名 `ar-signage-sync` → 按 **Deploy**。
2. 按 **Edit code**，將 [ar-sync-worker.js](./ar-sync-worker.js) 嘅內容全選貼入覆蓋 → 按 **Deploy**。
3. 入 **Settings → Variables and Secrets**，新增兩個 **Secret**（記得揀 **Encrypt / Secret**）：
   - `AR_PASSCODE` = `081220`
   - `GITHUB_TOKEN` = 步驟 2 複製嘅 `github_pat_...`
4. 複製頂部你嘅 Worker 網址（例如 `https://ar-signage-sync.你的帳號.workers.dev`）。

---

## 步驟 4：貼入控制面板（每部手機／iPad 只貼 1 次網址）
打開 [https://bread0727.github.io/CHLAR/](https://bread0727.github.io/CHLAR/) → 輸入密碼 **`081220`** → 去「**資料庫檢查與編輯器**」分頁 → 貼入 Worker 網址並按「**連線並儲存**」。

之後每次撳「**⚡ 雲端快速同步**」就會自動叫 GitHub 重新渲染，**`ARSignage v2.4.0`** 插件會喺 120 秒內自動偵測到新 Commit SHA 並刷新伺服器上所有告示牌！
