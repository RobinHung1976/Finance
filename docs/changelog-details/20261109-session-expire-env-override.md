# 2026-11-09 fix:每天都要重新登入(`.env` 覆蓋登入效期)

## 現象

11/3 重建 server 後,每次(隔天)打開網頁都要重新輸入帳密。

## 原因

- 程式本身沒問題:前端 token 存 `localStorage`(`ledger_token`),後端 `config.py` 預設 `access_token_expire_minutes = 43200`(30 天,2026-07-07 調整)
- 但 `rebuild-server.sh` 產生 `.env` 時寫死 `ACCESS_TOKEN_EXPIRE_MINUTES=1440`(沿用舊版 `.env.example`),pydantic-settings 以 `.env` 優先 → JWT 只有 1 天效期
- 2026-07-07 延長效期時只改了 `config.py` 預設值,沒同步 `.env.example`,重建時才浮現

## 修正

| 位置 | 修改 |
|---|---|
| server `/root/apps/ledger-backend/.env`(不在版控) | `ACCESS_TOKEN_EXPIRE_MINUTES=43200`,`systemctl restart ledger-api`(2026-11-09 手動) |
| `ledger-backend/.env.example` | 1440 → 43200(`update65.sh`) |
| 本機 `Finance\Developing\rebuild-server.sh`(不在 repo) | 第 5 步產生 `.env` 改寫 43200 |

`.env` 也在 `ledger-backup` 每日備份範圍內,當晚 02:00 之後的備份即為新值。

## 目前狀態

- 修改後需**重新登入一次**,新簽發的 token 才是 30 天;舊 token 仍依原本 1 天到期
- 驗證:重新登入後於瀏覽器 DevTools 解 `ledger_token` 的 `exp`,應為登入時間 + 30 天
