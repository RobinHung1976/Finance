# 功能現況:統計報表(Stats)

## 一、已完成項目

| 項目 | 說明 |
|---|---|
| A1 月收支趨勢 | `GET /stats/monthly-trend`;`start_date`/`end_date` 選填,預設今年 1/1 ~ 今天(**非** `months=12`,文件先前寫錯);DB 層 `date_trunc('month',...)` + `group by` 彙總,缺資料月份補 0 避免斷點;前端 `MonthlyTrendChart.vue`(Chart.js 折線圖) |
| A2 結餘計算 | 內含在 A1 同一支 API 回應(`total_balance`),未另開 endpoint |
| A3 分類統計 | Recursive CTE 撈樹 + 金額彙總(`category_id` 需顯式 `str()` 轉換);前端圓餅/甜甜圈圖,固定高度 `320px`(避免 flex 無界延伸)。下鑽某分類(`parent_id` 不為 `None`)時,若該分類本身有直接掛帳(未再歸類到任何子分類)的交易,額外補一項 `is_self=true` 的「`<分類名稱>(直接歸類,未再細分)`」項目(固定灰色 `#9CA3AF`、`has_children=false`),確保下鑽畫面加總 = 頂層總額,不會出現子分類加總對不起來的落差。點圖例可暫時排除分類:「總計」與 tooltip 百分比只計算顯示中的項目,並註明「已排除 N 項,全部 $X」;切換層級/日期或重新載入後恢復全部顯示,不影響交易資料 |
| 消費品項排行 | `GET /stats/tag-breakdown`;`start_date`/`end_date` 選填,預設今年 1/1 ~ 今天,與 A1/A3 行為一致(`update49.sh` 修正,原本必填、沒帶會 422);`Tag → TransactionTag → Transaction` join + `func.sum`/`func.count` 依金額排序,`limit` 預設 15、上限 50;前端 `TagBreakdownChart.vue`,長條圖(非圓餅圖,因消費品項多對多、加總可能超過支出總額),明確標註「總和不等於支出總額」 |
| A10 自訂區間統計 | 三個統計子分頁(月收支趨勢/支出分類統計/消費品項排行)共用同一組 `DateRangePicker.vue`,兩個 `<input type="date">` 自由選任意起訖日(無固定選項限制),外加 本月/上月/近 3 個月/今年 快選按鈕(目前區間的按鈕呈按下狀態;日期一律以本地時區計算,見 `feature-ui-theme.md` 第四節);後端三支統計 API 皆支援任意 `start_date`/`end_date`。**原本誤列在「尚未開始」,實際上已經做完,純粹是文件沒同步** |
| A9 最大單筆排行 | `GET /stats/top-transactions`;`start_date`/`end_date`/`type` 選填(預設今年區間+`expense`),`limit` 預設 5、上限 20;直接 join `Account`/`Category` 回傳名稱,不接進階篩選(帳戶/分類/消費品項篩選);前端 `TopTransactionsList.vue`,長條圖列表(排名/分類/帳戶/金額/日期),統計頁第四個子分頁 |

四個統計子分頁(月收支趨勢/支出分類統計/消費品項排行/最大單筆排行)位於統計頁 `/stats`(`StatsView.vue`),以 LED 按鍵切換,共用同一組 `DateRangePicker`;子分頁與日期區間存在 Pinia store `statsFilter`,切到其他頁再回來會保留。預設區間今年 1/1 ~ 今天。

## 二、消費品項排行的設計取捨

金額計算**不**依掛載品項數量分攤(掛 2 個品項不會各算一半),因為使用者對「某品項花了多少」的直覺是該筆交易全額。此設計刻意記錄,避免日後誤認為 bug。

## 三、技術重點(共通做法)

彙總類 API 一律在 DB 層用 `group by`/`func.sum`/`func.count` 完成,不把交易全部拉回 Python 迭代(`stats.py`、`tags.py` 的 `usage_count`、`recalc_account_balances.py` 皆遵循同一模式)。

前端圖表配色統一由 `utils/chartTheme.ts` 提供:趨勢圖收入綠/支出紅(`CHART_COLORS`),分類圓餅用 10 色 `CATEGORY_PALETTE`,「直接歸類」固定灰 `#9CA3AF`;消費品項排行、最大單筆排行的長條依收支上色,支出/收入以 LED 小按鍵切換。

## 四、尚未開始的項目(第二期任務清單延續)

| # | 項目 | 依賴 |
|---|---|---|
| A4 | 分類趨勢比較(折線圖) | A3 |
| A5 | 同期比較(MoM/YoY) | A1 |
| A6 | 成員別統計 | 無 |
| A7 | 帳戶別統計 | 無 |
| A8 | 月底預估(前半月花費速度 × 天數比例) | A1 |
| B | 預算功能(`Budget` model 已存在,尚缺 API/前端頁面/達成率進度條) | B3 依賴 A1 |
| C | CSV 匯入/匯出(獨立模組,不與統計耦合) | 無 |
| D | 報表匯出(截圖或 PDF) | 依賴統計圖表穩定 |

## 五、已知限制 / 後續可考慮

- 目前無「某分類底下有哪些常見消費品項」的交叉統計,需另外設計 API

## 六、沿革

| 日期 | 內容 | 詳情 |
|---|---|---|
| 2026-07-07 | A1+A2 月收支趨勢圖 + 結餘計算上線,連帶完成部署架構轉正式環境(見 `ops/ops-infra-public-access.md`) | `changelog-details/20260707-monthly-trend-balance.md` |
| 2026-07-07 | A3 分類統計相關 bug 修復(UUID 型別、flex 無界延伸) | `changelog-details/20260707-bug-fix-batch.md` |
| 2026-07-08 | 消費品項排行統計上線(含部署中斷 bug:`TransactionType`/`date` import) | `changelog-details/20260708-tag-breakdown-stats.md` |
| 2026-07-13 | A3 分類統計下鑽補「本分類直接交易」項目,修正頂層/下鑽 CTE 起點不一致導致金額對不起來的問題 | `changelog-details/20260713-category-breakdown-self-amount.md` |
| 2026-08-10 | 釐清 A10 自訂區間統計實際已完成(文件先前誤列尚未開始);修正 tag-breakdown 的 start_date/end_date 為選填+預設,與 A1/A3 一致;修正 A1 文件描述的錯誤參數(`months=12` 不存在) | `changelog-details/20260810-a10-clarify-tag-breakdown-fix.md` |
| 2026-08-10 | A9 最大單筆排行上線,統計頁新增第四個子分頁 | `changelog-details/20260810-a9-top-transactions.md` |
| 2026-11-06 | 統計頁改為 `/stats` 子路由、子分頁改 LED 按鍵、日期快選增加本月/上月/近 3 個月;修正「今天」UTC 偏移 | `changelog-details/20261106-ui-metal-theme-layout.md` |
| 2026-11-06 | 圖表配色統一(`chartTheme.ts`),趨勢圖改統計卡片,排行改 LED 收支按鍵 | `changelog-details/20261106-e25-e3-theme-completion.md` |
| 2026-12-30 | 分類圓餅點圖例隱藏分類後,總計與百分比跟著重算 | `changelog-details/20261230-category-legend-total.md` |
