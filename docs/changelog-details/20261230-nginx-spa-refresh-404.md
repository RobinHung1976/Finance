# 2026-12-30 fix:重新整理統計等頁面出現 `{"detail":"Not Found"}`

## 現象

在 `/stats` 按重新整理(F5 / Ctrl+Shift+R)或直接開網址,畫面只有 `{"detail":"Not Found"}`。從首頁 `/` 進入再點選單則正常。

## 原因

2026-11-06 分頁改子路由後,`/stats`、`/transactions`、`/accounts`、`/categories`、`/tags` 與後端 API 前綴同名。站內切頁由 vue-router 處理,不經過 Nginx;重新整理時則由瀏覽器向 Nginx 要該網址,被 API 規則轉給 FastAPI,回傳 JSON。

## 修正(server `/etc/nginx/sites-available/ledger`,不在版控)

- API location 內:`Accept` 含 `text/html`(瀏覽器開頁面)改回 `index.html`;axios 的 `Accept` 為 `application/json, text/plain, */*`,照舊轉後端
- `index.html` 加 `Cache-Control: no-store`,API 回應加 `Vary: Accept`:同一網址會回兩種內容,避免瀏覽器快取互相誤用

未採用「API 全部改到 `/api` 前綴」:較乾淨,但前後端與 Nginx 要同時改,範圍大。

## 目前狀態

- 上述五頁可重新整理、可直接開網址
- 用瀏覽器直接開 API 網址會得到前端頁面,測試 API 請用 `curl`
- 重建 server 用的 `rebuild-server.sh`(不在 repo)內含同一份 Nginx 設定,需同步修改,否則重建後會復發
