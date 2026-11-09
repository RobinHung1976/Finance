#!/usr/bin/env bash
# update64.sh — 文件:update63(分類/品項選取顯示一致化)紀錄 —— 新增 changelog-details,
#               同步 CHANGELOG / PROJECT-OVERVIEW / feature-categories / feature-tags / feature-ui-theme
# 執行位置:server 的 /root/apps(root)
set -euo pipefail

CURRENT=64

# ---------- 前置驗證(不通過不寫入任何檔案) ----------
[ -d .git ] && [ -f docs/PROJECT-OVERVIEW.md ] \
  || { echo "❌ 請在 Finance repo 根目錄執行(需有 .git、docs/PROJECT-OVERVIEW.md)" >&2; exit 1; }
if ! grep -q "selectedLeafHere" ledger-frontend/src/components/CategoryPicker.vue; then
  echo "❌ 尚未包含 update63.sh 的改動,請先確認 update63.sh 是否已成功套用" >&2; exit 1
fi
if git ls-files --error-unmatch docs/changelog-details/20261106-picker-selection-consistency.md >/dev/null 2>&1; then
  echo "❌ 已套用過本次更新,不需重跑" >&2; exit 1
fi
if ! git diff --quiet HEAD -- docs || ! git diff --cached --quiet -- docs; then
  echo "❌ docs/ 有未 commit 的修改,請先處理後再執行" >&2; exit 1
fi

cat > /tmp/update64_edits.py << 'PYEOF'
import sys
EDITS = [
 ('CHANGELOG.md', '## 2026-11\n\n',
  '## 2026-11\n\n- 11-06 fix: 分類選取顯示不一致(點沒有子分類的分類會跳進空層級);品項加「已選擇」標籤列;可在大類底下新增第一個細項 → [詳情](changelog-details/20261106-picker-selection-consistency.md)\n'),
 ('PROJECT-OVERVIEW.md', "| `20261106-add-keys-tags-page.md` |\n",
  "| `20261106-add-keys-tags-page.md` |\n| `20261106-picker-selection-consistency.md` |\n"),
 ('features/feature-categories.md',
  "| `CategoryPicker.vue` | 交易表單用,逐層鑽取 + 搜尋框(不限層級比對名稱,結果顯示完整路徑,最多 30 筆);新增同名分類會被阻擋。「新增分類」為選項下方獨立一列的立體按鍵,開啟後在右側輸入,並提示加在哪一層;搜尋中開啟會帶入搜尋字 |",
  "| `CategoryPicker.vue` | 交易表單用,逐層鑽取 + 搜尋框(不限層級比對名稱,結果顯示完整路徑,最多 30 筆)。點有子分類的分類才進入下一層,沒有子分類只選取並停在原層(按鍵亮綠);麵包屑中被選取的層級亮綠;下方「已選擇」為綠色標籤顯示完整路徑。「新增分類」為選項下方獨立一列的立體按鍵,開啟後在右側輸入,並提示加在哪一層;在最上層選取尚無細項的大類時,可選「加在『某大類』底下」建立第一個細項(只限最上層,維持兩層);同一父層重複名稱會被阻擋;搜尋中開啟會帶入搜尋字 |"),
 ('features/feature-categories.md',
  "| `CategoryFilterPicker.vue` | 交易篩選列專用,逐層鑽取麵包屑(比照 `CategoryPicker.vue`)+ 搜尋跨層級跳轉 + 「所有分類」清除按鈕 |",
  "| `CategoryFilterPicker.vue` | 交易篩選列專用,逐層鑽取麵包屑(比照 `CategoryPicker.vue`,沒有子分類的分類只選取不進入)+ 搜尋跨層級跳轉 + 「所有分類」清除按鈕 |"),
 ('features/feature-categories.md',
  "| 2026-11-06 | 「新增分類」改為醒目按鍵並顯示新增層級 | `changelog-details/20261106-add-keys-tags-page.md` |\n",
  "| 2026-11-06 | 「新增分類」改為醒目按鍵並顯示新增層級 | `changelog-details/20261106-add-keys-tags-page.md` |\n| 2026-11-06 | 修正點沒有子分類的分類會跳進空層級;「已選擇」改綠色標籤;可在大類底下新增第一個細項 | `changelog-details/20261106-picker-selection-consistency.md` |\n"),
 ('features/feature-tags.md',
  "「新增品項」為下方獨立一列的立體按鍵,開啟後在右側輸入,搜尋中開啟會帶入搜尋字 |",
  "「新增品項」為下方獨立一列的立體按鍵,開啟後在右側輸入,搜尋中開啟會帶入搜尋字;下方「已選擇」綠色標籤列(點一下取消,搜尋篩掉時也看得到),管理頁以 `hideSelectedHint` 隱藏 |"),
 ('features/feature-tags.md',
  "| 2026-11-06 | 管理頁版面改為比照分類頁(上方 TagPicker 建立、下方表格);「新增品項」改醒目按鍵 | `changelog-details/20261106-add-keys-tags-page.md` |\n",
  "| 2026-11-06 | 管理頁版面改為比照分類頁(上方 TagPicker 建立、下方表格);「新增品項」改醒目按鍵 | `changelog-details/20261106-add-keys-tags-page.md` |\n| 2026-11-06 | TagPicker 新增「已選擇」標籤列 | `changelog-details/20261106-picker-selection-consistency.md` |\n"),
 ('features/feature-ui-theme.md',
  "| `.key.add-key` + `.create-row` | 選擇器內「新增分類/新增品項」按鍵(開啟時亮綠燈) |\n",
  "| `.key.add-key` + `.create-row`、`.create-target` | 選擇器內「新增分類/新增品項」按鍵(開啟時亮綠燈)、新增位置選擇 |\n| `.crumb.selected`、`.selected-path`、`.selected-tag` | 選擇器中被選取的麵包屑層級、分類「已選擇」路徑標籤、品項「已選擇」標籤(皆為品牌綠) |\n"),
 ('features/feature-ui-theme.md',
  "| 2026-11-06 | 新增分類/品項改為醒目按鍵、消費品項頁版面比照分類頁(`update61.sh`) | `changelog-details/20261106-add-keys-tags-page.md` |\n",
  "| 2026-11-06 | 新增分類/品項改為醒目按鍵、消費品項頁版面比照分類頁(`update61.sh`) | `changelog-details/20261106-add-keys-tags-page.md` |\n| 2026-11-06 | 分類/品項選取顯示一致化(`update63.sh`) | `changelog-details/20261106-picker-selection-consistency.md` |\n"),
]
check_only = '--check' in sys.argv
contents = {}
for f, old, new in EDITS:
    p = 'docs/' + f
    s = contents.get(p) or open(p, encoding='utf-8').read()
    n = s.count(old)
    if n != 1:
        print(f'❌ {p} 比對字串出現 {n} 次(應為 1):{old[:50]!r}', file=sys.stderr)
        sys.exit(1)
    contents[p] = s.replace(old, new)
if not check_only:
    for p, s in contents.items():
        open(p, 'w', encoding='utf-8').write(s)
print('✅ 文件比對' + ('通過' if check_only else '並寫入完成'))
PYEOF
python3 /tmp/update64_edits.py --check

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

# ---------- 既有文件:精確比對修改 ----------
python3 /tmp/update64_edits.py
rm -f /tmp/update64_edits.py

# ---------- 新文件 ----------
cat > 'docs/changelog-details/20261106-picker-selection-consistency.md' << '__D64_EOF__'
# 2026-11-06 分類/品項選取顯示一致化

## 現象

在新增交易對話框選分類時,同一個分類用不同方式選取,畫面不一致:

- 用搜尋選「早餐」:停在原層,「早餐」按鍵亮綠,很明顯
- 直接點「早餐」:畫面跳到一個空的層級(麵包屑「全部 › 早餐」,下方沒有任何按鍵),只剩麵包屑文字與小字「已選擇:早餐」,很不明顯

## 原因

`CategoryPicker.vue`(與 `CategoryFilterPicker.vue`)的 `selectCategory()` 不論該分類有沒有子分類,一律 `path.push()` 進入下一層;沒有子分類的分類進去後是空的層級。搜尋選取則是停在父層(`path = 祖先鏈去掉自己`),所以兩者顯示不同。

## 修正(`update63.sh`)

**分類(`CategoryPicker.vue`、`CategoryFilterPicker.vue`)**

```ts
// 有子分類才進入下一層;沒有子分類只選取、停在原層,選取狀態直接顯示在按鍵上
function selectCategory(category: CategoryOut) {
  emit('update:modelValue', category.id)
  if (hasChildren(category.id)) path.value.push(category)
}
```

- 麵包屑中被選取的層級(點有子分類的大類時)也以品牌綠標示(`.crumb.selected`)
- `CategoryPicker` 的「已選擇」改為綠色標籤並顯示完整路徑(如「餐飲 › 晚餐」)

**副作用處理:在沒有細項的大類底下新增第一個細項**

原本靠「點進空層級 → 新增分類」達成,改版後點大類不再進入。改為:在**最上層**選取尚無細項的大類時,「新增分類」旁顯示兩個選項「加在『最上層』」「加在『早餐』底下」;選後者新增後自動進入該大類並選取新細項。

只限最上層:分類樹維持兩層(大類 › 細項,見 `features/feature-categories.md`),第三層已改用消費品項。舊版可點進細項再新增第三層,此次一併擋下。重複名稱檢查改以「實際要加入的父層」判斷。

**品項(`TagPicker.vue`)**

品項本來就是點選後原地亮綠、不跳層,沒有不一致。補強:新增「已選擇」綠色標籤列(點一下取消),搜尋時已選品項被篩掉也看得到;消費品項管理頁(`TagList.vue`)以 `hideSelectedHint` 隱藏。

## 驗證

- Playwright + 假資料:點葉節點/有子分類的大類/細項、在大類底下新增第一個細項(POST `parent_id` 為該大類)、品項搜尋中選取與取消;交易/品項回歸測試正常
- 部署後 `ledger-api` active、`/` 與 `/health` 皆 200;使用者實測(2026-11-06)全部正常
__D64_EOF__

git add docs
git commit -m "docs: 分類/品項選取顯示一致化紀錄,同步 categories/tags/ui-theme"

echo
git log --oneline -3
echo
git diff HEAD~1 --stat
echo
echo "✅ 完成。確認無誤後:git push origin main(純文件異動,不需 deploy)"
