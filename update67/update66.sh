#!/usr/bin/env bash
# update66.sh — fix: 支出分類統計點圖例隱藏分類後,「總計」與 tooltip 百分比沒有跟著重算
#               修改 CategoryBreakdownChart.vue,新增 changelog-details,同步 CHANGELOG / PROJECT-OVERVIEW / feature-stats
# 執行位置:server 的 /root/apps(root)
set -euo pipefail

CURRENT=66
VUE=ledger-frontend/src/components/CategoryBreakdownChart.vue
VUE_SHA=418efe85f06e380dc7d302a99799b7eb2f13bc80af4dc0f7f71f36a32a9bc1c5
DETAIL=docs/changelog-details/20261230-category-legend-total.md

# ---------- 前置驗證(不通過不寫入任何檔案) ----------
[ -d .git ] && [ -f "$VUE" ] && [ -f docs/PROJECT-OVERVIEW.md ] \
  || { echo "❌ 請在 Finance repo 根目錄執行(需有 .git、$VUE、docs/PROJECT-OVERVIEW.md)" >&2; exit 1; }
if git ls-files --error-unmatch "$DETAIL" >/dev/null 2>&1; then
  echo "❌ 已套用過本次更新,不需重跑" >&2; exit 1
fi
if ! git ls-files --error-unmatch docs/changelog-details/20261109-session-expire-env-override.md >/dev/null 2>&1; then
  echo "❌ 尚未包含 update65.sh 的改動,請先確認 update65.sh 是否已成功套用" >&2; exit 1
fi
if ! git diff --quiet HEAD -- docs "$VUE" || ! git diff --cached --quiet; then
  echo "❌ docs/ 或 $VUE 有未 commit 的修改,請先處理後再執行" >&2; exit 1
fi
[ "$(sha256sum "$VUE" | cut -d' ' -f1)" = "$VUE_SHA" ] \
  || { echo "❌ $VUE 內容與預期版本(update60)不符,中止" >&2; exit 1; }

EDITS_PY=$(mktemp)
trap 'rm -f "$EDITS_PY"' EXIT
cat > "$EDITS_PY" << 'PYEOF'
import sys
VUE = 'ledger-frontend/src/components/CategoryBreakdownChart.vue'
EDITS = [
 (VUE, "import { ref, nextTick, onMounted, onBeforeUnmount, watch } from 'vue'\n",
  "import { computed, ref, nextTick, onMounted, onBeforeUnmount, watch } from 'vue'\n"),
 (VUE, "let chartInstance: Chart | null = null\n",
  """let chartInstance: Chart | null = null

// 點圖例隱藏的項目(index);總計與百分比只計算仍顯示的項目
const hiddenIndexes = ref<Set<number>>(new Set())
const visibleTotal = computed(() => {
  if (!data.value) return 0
  if (hiddenIndexes.value.size === 0) return data.value.total
  return data.value.items.reduce((sum, item, idx) => (hiddenIndexes.value.has(idx) ? sum : sum + Number(item.amount)), 0)
})
"""),
 (VUE, "    data.value = await fetchCategoryBreakdown(props.type, props.startDate, props.endDate, currentParentId())\n",
  """    data.value = await fetchCategoryBreakdown(props.type, props.startDate, props.endDate, currentParentId())
    hiddenIndexes.value = new Set() // 圖表會重建並全部顯示,隱藏狀態一併重置
"""),
 (VUE, "function renderChart() {\n",
  """function toggleItem(index: number) {
  if (!chartInstance) return
  chartInstance.toggleDataVisibility(index)
  chartInstance.update()
  const next = new Set(hiddenIndexes.value)
  if (!next.delete(index)) next.add(index)
  hiddenIndexes.value = next
}

function visiblePercentage(index: number): number {
  const item = data.value?.items[index]
  if (!item) return 0
  if (hiddenIndexes.value.size === 0 || visibleTotal.value === 0) return item.percentage
  return Math.round((Number(item.amount) / visibleTotal.value) * 1000) / 10
}

function renderChart() {
"""),
 (VUE, "        legend: { position: 'bottom' },\n",
  """        legend: {
          position: 'bottom',
          onClick: (_evt, legendItem) => {
            if (legendItem.index !== undefined) toggleItem(legendItem.index)
          },
        },
"""),
 (VUE, "(${item.percentage}%)", "(${visiblePercentage(ctx.dataIndex)}%)"),
 (VUE, """    <p v-if="data && data.items.length > 0" class="total">總計 <span class="amount expense">{{ formatCurrency(data.total) }}</span></p>
""",
  """    <p v-if="data && data.items.length > 0" class="total">
      總計 <span class="amount expense">{{ formatCurrency(visibleTotal) }}</span>
      <span v-if="hiddenIndexes.size > 0" class="hint">(已排除 {{ hiddenIndexes.size }} 項,全部 {{ formatCurrency(data.total) }})</span>
    </p>
"""),
 ('docs/CHANGELOG.md', '## 2026-11\n\n',
  '## 2026-12\n\n- 12-30 fix: 支出分類統計點圖例隱藏分類後,總計與 tooltip 百分比改為只計算顯示中的分類 → [詳情](changelog-details/20261230-category-legend-total.md)\n\n## 2026-11\n\n'),
 ('docs/PROJECT-OVERVIEW.md',
  "| `20261109-session-expire-env-override.md` |\n",
  "| `20261109-session-expire-env-override.md` |\n| `20261230-category-legend-total.md` |\n"),
 ('docs/features/feature-stats.md',
  "確保下鑽畫面加總 = 頂層總額,不會出現子分類加總對不起來的落差 |",
  "確保下鑽畫面加總 = 頂層總額,不會出現子分類加總對不起來的落差。點圖例可暫時排除分類:「總計」與 tooltip 百分比只計算顯示中的項目,並註明「已排除 N 項,全部 $X」;切換層級/日期或重新載入後恢復全部顯示,不影響交易資料 |"),
 ('docs/features/feature-stats.md',
  "| 2026-11-06 | 圖表配色統一(`chartTheme.ts`),趨勢圖改統計卡片,排行改 LED 收支按鍵 | `changelog-details/20261106-e25-e3-theme-completion.md` |\n",
  "| 2026-11-06 | 圖表配色統一(`chartTheme.ts`),趨勢圖改統計卡片,排行改 LED 收支按鍵 | `changelog-details/20261106-e25-e3-theme-completion.md` |\n| 2026-12-30 | 分類圓餅點圖例隱藏分類後,總計與百分比跟著重算 | `changelog-details/20261230-category-legend-total.md` |\n"),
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
python3 "$EDITS_PY" --check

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
python3 "$EDITS_PY"

# ---------- 新增 changelog-details ----------
cat > "$DETAIL" << '__D66_EOF__'
# 2026-12-30 fix:支出分類統計點圖例隱藏分類後,總計沒有減少

## 現象

統計頁「支出分類統計」點圖例隱藏某分類(例:公會勞健保)後,圓餅圖重新分配,但下方「總計」仍是全部金額。

## 原因

點圖例是 Chart.js 內建行為,只在 canvas 上隱藏該區塊;「總計」直接顯示後端回傳的 `data.total`,兩者沒有連動。tooltip 百分比同樣固定用後端的 `percentage`。

## 修正(`CategoryBreakdownChart.vue`,僅前端)

- 自訂 legend `onClick`:切換顯示的同時記錄被隱藏的項目(`hiddenIndexes`)
- 「總計」改為顯示中項目的加總(`visibleTotal`),有隱藏時註明「已排除 N 項,全部 $X」
- tooltip 百分比改以顯示中項目的總額為分母,與圓餅比例一致

## 目前狀態

- 隱藏只是檢視用,不影響交易資料;切換層級、日期或重新載入後恢復全部顯示
- 未隱藏任何項目時,總計與百分比沿用後端數值,與修正前相同
__D66_EOF__

git add docs "$VUE"
git commit -m "fix: 分類統計點圖例隱藏分類後,總計與百分比跟著重算"

echo
git log --oneline -3
echo
git diff HEAD~1 --stat
echo
echo "✅ 完成。確認無誤後:git push origin main && ./deploy.sh"
