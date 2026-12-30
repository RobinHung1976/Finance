#!/usr/bin/env bash
# update65.sh — fix: 登入效期被 .env 覆蓋為 1 天(重建時 rebuild-server.sh 寫死 1440)
#               修正 ledger-backend/.env.example,新增 changelog-details,同步 CHANGELOG / PROJECT-OVERVIEW / feature-auth
# 執行位置:server 的 /root/apps(root)
# 注意:server 上的 .env 已於 2026-11-09 手動改為 43200 並重啟 ledger-api(.env 不在版控)
set -euo pipefail

CURRENT=65
DETAIL=docs/changelog-details/20261109-session-expire-env-override.md

# ---------- 前置驗證(不通過不寫入任何檔案) ----------
[ -d .git ] && [ -f docs/PROJECT-OVERVIEW.md ] \
  || { echo "❌ 請在 Finance repo 根目錄執行(需有 .git、docs/PROJECT-OVERVIEW.md)" >&2; exit 1; }
if git ls-files --error-unmatch "$DETAIL" >/dev/null 2>&1; then
  echo "❌ 已套用過本次更新,不需重跑" >&2; exit 1
fi
if ! git diff --quiet HEAD -- docs ledger-backend/.env.example || ! git diff --cached --quiet; then
  echo "❌ docs/ 或 .env.example 有未 commit 的修改,請先處理後再執行" >&2; exit 1
fi
grep -q '^ACCESS_TOKEN_EXPIRE_MINUTES=43200$' ledger-backend/.env \
  || echo "⚠️  server 的 ledger-backend/.env 尚未改為 43200(本腳本不改 .env,請手動確認)"

cat > /tmp/update65_edits.py << 'PYEOF'
import sys
EDITS = [
 ('ledger-backend/.env.example',
  'ACCESS_TOKEN_EXPIRE_MINUTES=1440\n',
  'ACCESS_TOKEN_EXPIRE_MINUTES=43200\n'),
 ('docs/CHANGELOG.md', '## 2026-11\n\n',
  '## 2026-11\n\n- 11-09 fix: 每天都要重新登入 —— 重建 server 時 `.env` 寫死 `ACCESS_TOKEN_EXPIRE_MINUTES=1440`(1 天),覆蓋程式預設 30 天;改回 43200 並修正 `.env.example`、`rebuild-server.sh` → [詳情](changelog-details/20261109-session-expire-env-override.md)\n'),
 ('docs/PROJECT-OVERVIEW.md',
  "| `20261106-picker-selection-consistency.md` |\n",
  "| `20261106-picker-selection-consistency.md` |\n| `20261109-session-expire-env-override.md` |\n"),
 ('docs/features/feature-auth.md',
  "| `app/config.py` | `access_token_expire_minutes = 43200`(30 天) |",
  "| `app/config.py` | `access_token_expire_minutes = 43200`(30 天);**`.env` 的 `ACCESS_TOKEN_EXPIRE_MINUTES` 會覆蓋此預設**,server 上需維持 43200 |"),
 ('docs/features/feature-auth.md',
  "| 2026-07-07 | 登入效期由 1 天延長為 30 天 | `changelog-details/20260707-session-member-delete.md` |\n",
  "| 2026-07-07 | 登入效期由 1 天延長為 30 天 | `changelog-details/20260707-session-member-delete.md` |\n| 2026-11-09 | 修正重建後 `.env` 把效期蓋回 1 天 | `changelog-details/20261109-session-expire-env-override.md` |\n"),
]
check_only = '--check' in sys.argv
contents = {}
for p, old, new in EDITS:
    s = contents.get(p) or open(p, encoding='utf-8').read()
    n = s.count(old)
    if n != 1:
        print(f'❌ {p} 比對字串出現 {n} 次(應為 1):{old[:50]!r}', file=sys.stderr)
        sys.exit(1)
    contents[p] = s.replace(old, new)
if not check_only:
    for p, s in contents.items():
        open(p, 'w', encoding='utf-8').write(s)
print('✅ 比對' + ('通過' if check_only else '並寫入完成'))
PYEOF
python3 /tmp/update65_edits.py --check

# ---------- 自動歸檔 ----------
mkdir -p "update${CURRENT}"
for f in update*.sh; do
  [ "$f" = "update${CURRENT}.sh" ] && continue
  [ -f "$f" ] || continue
  git mv "$f" "update${CURRENT}/$f" 2>/dev/null || mv "$f" "update${CURRENT}/$f"
done
git add -A "update${CURRENT}" 2>/dev/null || true
if ! git diff --cached --quiet; then
  git commit -m "chore: 歸檔已執行的 updateN.sh 腳本"
fi

# ---------- 精確比對修改 ----------
python3 /tmp/update65_edits.py

# ---------- 新增 changelog-details ----------
cat > "$DETAIL" << '__D65_EOF__'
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
__D65_EOF__

git add docs ledger-backend/.env.example
git commit -m "fix: .env.example 登入效期改為 43200(30 天),補登入效期被 .env 覆蓋紀錄"

echo
git log --oneline -3
echo
git diff HEAD~1 --stat
echo
echo "✅ 完成。確認無誤後:git push origin main(無程式異動,不需 deploy)"
