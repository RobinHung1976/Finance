# 對外連線基礎建設:FortiGate + Nginx

## 一、決策

原規劃用 Cloudflare Tunnel 對外連線,目前**暫停**,改用 **FortiGate 防火牆 + 固定 public IP**。

| 項目 | 決定 |
|---|---|
| Public IP | 固定 |
| 網域 | 暫不使用,先用 public IP:port(見下方 SSL 限制) |
| 對外 port | `17756`(避開已被佔用的 80/443) |
| 前端服務型態 | `vite build` 靜態檔,由 Nginx serve(不再是獨立 dev server process) |

## 二、FortiGate 設定

```
# VIP:外部 17756 -> 內部 192.168.100.205:17756
config firewall vip
    edit "ledger-vip"
        set extip <PUBLIC_IP>
        set extintf "wan1"
        set portforward enable
        set mappedip "192.168.100.205"
        set extport 17756
        set mappedport 17756
        set protocol tcp
    next
end

config firewall service custom
    edit "tcp-17756"
        set tcp-portrange 17756
    next
end

config firewall policy
    edit 0
        set name "ledger-inbound"
        set srcintf "wan1"
        set dstintf "internal"
        set srcaddr "all"
        set dstaddr "ledger-vip"
        set action accept
        set schedule "always"
        set service "tcp-17756"
        set logtraffic all
        set nat disable
    next
end
```

## 三、Nginx 設定(單一入口,靜態檔 + API reverse proxy)

```nginx
# /etc/nginx/sites-available/ledger
server {
    listen 17756;
    server_name _;

    root /var/www/ledger-frontend;
    index index.html;

    location ~ ^/(auth|households|accounts|categories|transactions|stats|tags)(/|$) {
        # 前端路由與 API 前綴同名:瀏覽器開頁面(Accept 含 text/html)回 SPA,axios 呼叫才轉後端
        if ($http_accept ~* "text/html") {
            rewrite ^ /index.html last;
        }
        add_header Vary Accept always;

        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    location = /health {
        proxy_pass http://127.0.0.1:8000;
    }

    # 同一網址可能回 HTML 或 JSON,HTML 不可快取,否則 API 會讀到快取的 HTML
    location = /index.html {
        add_header Cache-Control "no-store";
        add_header Vary Accept;
    }

    location / {
        try_files $uri $uri/ /index.html;
    }

    location /assets/ {
        expires 1y;
        add_header Cache-Control "public, immutable";
    }
}
```

```bash
sudo ln -sf /etc/nginx/sites-available/ledger /etc/nginx/sites-enabled/ledger
sudo rm -f /etc/nginx/sites-enabled/default
sudo ufw allow 17756/tcp comment 'ledger public via fortigate'
```

**好處**:前端呼叫 API 改用相對路徑(`VITE_API_BASE_URL=` 空字串),同源請求,不需要 CORS 設定。

> ⚠️ **白名單路徑務必同步新增 router 前綴**:`tags` 路徑曾一度遺漏於白名單之外,導致該路徑被 SPA catch-all(`try_files ... /index.html`)接住,回傳 HTML 而非 JSON,前端誤把 HTML 字串當陣列逐字元渲染(見 `changelog-details/20260707-tag-feature-launch.md`)。新增 router 時記得同步檢查此規則。

> ⚠️ **前端路由與 API 前綴同名**(`/stats`、`/transactions`、`/accounts`、`/categories`、`/tags`):靠 `Accept` 是否含 `text/html` 區分開頁面與呼叫 API,見 `changelog-details/20261230-nginx-spa-refresh-404.md`。因此用瀏覽器直接開 API 網址會得到前端頁面,測試 API 請用 `curl`。

## 四、已知限制 / 風險

- **無域名 = 無 HTTPS**:Let's Encrypt 需要域名做驗證,純 public IP 無法申請受信任憑證
- **目前是明文 HTTP 對外**:JWT token 在網路上可被側錄,僅適合短期測試,不建議放正式資料/密碼
- **前端 PWA 設定目前形同虛設**:`ledger-frontend/vite.config.ts` 有裝 `vite-plugin-pwa`(`registerType: 'autoUpdate'`,manifest 設定「家庭理財」App 名稱、icons、`standalone` 顯示模式),但 Service Worker 是瀏覽器規範層級要求 HTTPS 才能註冊(`localhost` 例外)。部署到目前的 `http://<public_ip>:17756` 環境,瀏覽器大概率不會註冊這個 Service Worker,離線快取/可安裝成 App 等功能實際上不會生效——跟本節同一個根因(無 HTTPS)。`deploy.sh` 的 `npm run build` 仍會照常產出 `sw.js`/`workbox-*.js`(約 442KB precache),在生產環境是死的,不影響現有功能運作,純粹是無效的 build 產出。截至 2026-08-10,決定維持現狀不處理(不移除 PWA plugin,也暫不特別解決),待 HTTPS 問題解決後可一併回頭檢視此項是否要啟用
- 緩解方案(擇一,尚未執行):FortiGate policy 的 `srcaddr` 收斂成白名單;或申請免費動態域名(如 DuckDNS)接 Let's Encrypt

## 五、後續建議

1. 若要長期對外使用,建議至少做上述緩解方案其中一項
2. `frontend_base_url`(`config.py`)目前是內網位址,Postfix 恢復時記得改成對外 public IP:port
