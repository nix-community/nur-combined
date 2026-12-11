# sasso 0.22.2 編譯效能與記憶體實測

**12 月 10 日的普通 release** 在 flagship 編譯 Bulma 為 **108.91 ms、121.91 MiB 峰值 RSS**，USWDS 為 **156.38 ms、145.11 MiB**。實際寫入 USWDS 的 CSS 與外部 source map，峰值 RSS 由 216.13 降至 172.11 MiB。16 個獨立 Bulma 入口用 16 個 worker，每批 186.77 ms、峰值 1.85 GiB。[本輪量測](#短參數呼叫變數賦值與跨模組-source-map)

12 月 11 日續測記錄了轉匯變數的配置、USWDS 外部 source map 和 16 個獨立入口的寫檔時間。[後續量測](perf_audit_2026-12-11.md)

2026-12-10，commit `8d7658a`。以 flagship 的 Linux release CLI 為主，在 Apple M2 Max 上交叉檢查演算法與記憶體行為。所有原型分開在暫存 checkout 建置。

**優先改大型 map literal 的建構。** Font Awesome 單次暖編譯從 13.25 降到 4.36 ms，退休指令從 281.5M 降到 67.2M。若目標是讓不同框架普遍加速，第二條路是 profile-guided optimization（PGO）。只用 repo 的合成語料訓練，四個未參與訓練的 Linux 框架各快了 7.9–19.0%。若瓶頸是記憶體，則應以 USWDS 和 Bulma 當基準。兩者 CSS 大小相近，單次峰值 RSS 卻相差一倍。

## 現行架構的成本

SCSS parser 產生 AST，驗證 declaration 後，`Evaluator` 執行語句、載入模組、展開 callable 和巢狀規則，累積扁平的 `OutNode`。等整個 entry 求值完畢，才依模組可見性套用 `@extend`、整理 CSS import，再序列化。其中模組的讀取、解析和求值發生在 entry 的執行階段。CLI 的平行度來自獨立 entry；單一大型 entry 的求值維持順序執行。[編譯流程](../core/src/lib.rs) · [求值與擴展](../core/src/eval/mod.rs) · [CLI 工作分派](../src/main.rs)

CLI 安裝 `ScopedAlloc`。每個使用中的 native arena 預留 2 GiB 虛擬位址，第一次寫入頁面才消耗實體記憶體。在 scope 內，一般釋放不回收個別物件；最外層編譯結束時，CSS 或 map 複製到系統配置器，再重設游標、交回可重用的 region。因此 RSS、游標累計用量、仍被程式引用的資料量是三種不同指標。Rust 嵌入端選用的全域配置器會改變結果，Wasm 也有自己的容量設定。[arena 實作](../core/src/arena.rs) · [編譯結果的所有權](../core/src/lib.rs)

### 代表性輸入基線

flagship，AMD Ryzen AI MAX+ 395，16 個實體核心、32 個硬體執行緒、125 GiB RAM。Linux x86-64，rustc 1.99.1。每列是原版，預設 expanded，除非另外註明。暖編譯是 CLI 在同一程序反覆編譯的中位數，RSS 是另起一個程序編譯一次的峰值。CSS 位元組包含 CLI 尾端換行。

| 輸入 | 暖編譯 ms | 指令 M/compile | 峰值 RSS MiB | CSS bytes |
|---|---:|---:|---:|---:|
| Font Awesome | 13.25 | 281.52 | 21.65 | 104,579 |
| Bootstrap | 43.18 | 676.18 | 60.15 | 276,927 |
| Bulma | 120.54 | 1,886.91 | 229.41 | 763,799 |
| USWDS | 218.01 | 2,773.18 | 460.30 | 726,589 |
| `generated/large` | 6.08 | 94.59 | 20.80 | 521,029 |
| 同一輸入，compressed | 6.79 | 106.77 | 20.35 | 430,731 |
| `extend_heavy` | 3.07 | 48.14 | 17.61 | 13,530 |
| `extend_modules` | 2.34 | 43.70 | 15.52 | 6,623 |
| `user_functions` | 1.28 | 21.02 | 9.88 | 44,528 |
| `module_calls` | 1.55 | 25.09 | 9.75 | 106,334 |
| `use_graph` | 0.94 | 10.69 | 9.60 | 19,470 |

### 各階段的時間與 arena 用量

每格為「該階段毫秒 / 階段結束時 arena 游標 MiB」。獨立的探針版在同一程序暖機後量 10 次。最後一欄在結果複製出 arena 之前取樣；編譯器解構、結果複製、CLI 報告與啟動時間都在表外。入口解析欄只包含 entry 本身及其驗證。

| 輸入 | 入口解析 | 執行語句及載入模組 | 套用 extend、整理 import 與診斷結尾 | 輸出 CSS |
|---|---:|---:|---:|---:|
| `large` | 0.17 / 0.68 | 5.49 / 12.99 | 0.06 / 12.99 | 0.26 / 13.49 |
| `extend_heavy` | 0.14 / 0.68 | 0.12 / 1.17 | 2.82 / 11.45 | 0.05 / 11.51 |
| `extend_modules` | 0.02 / 0.03 | 0.45 / 1.42 | 1.92 / 8.39 | 0.04 / 8.43 |
| Bootstrap | 0.03 / 0.07 | 37.06 / 35.06 | 5.82 / 52.13 | 0.89 / 53.41 |
| Bulma | 0.02 / <0.01 | 112.99 / 199.30 | 6.03 / 219.21 | 1.18 / 221.84 |
| USWDS | 0.03 / <0.01 | 171.40 / 264.67 | 42.71 / 449.12 | 2.86 / 451.65 |

Bulma 的 221.84 MiB 中，199.30 MiB 在第一條 CSS 開始序列化之前、進入擴展階段時就已經消耗。USWDS 則在擴展與 import 整理階段再增加 **184.45 MiB**。單看輸出大小或只跑 `large.scss`，兩者都無法解釋。CPU 取樣也指向不同路徑。Bootstrap 有 21.5% 的使用者態 cycles 樣本落在 `eval_expr_inner` 本身，Bulma 為 15.4%，USWDS 只有 5.4%。這些是獨立符號版的 self samples，適合定位，不能當成某個改動能省下的百分比。

## 可實作的改善

### 1. 消除大型字串 map 建構時的重複搜尋

`Expr::Map` 對每個 key 先用 `Map::get` 查重，再用會重新查找 key 的 `Map::insert` 加入。對 n 個互異 key，兩次順序搜尋合計 n(n−1) 次相等比較。Font Awesome 的圖示表正好會走這條路，48.4% 的 cycles self samples 落在 `Value::sass_eq`。[map literal 求值](../core/src/eval/expr.rs) · [map 儲存與 Sass 相等規則](../core/src/value.rs)

實驗版保留輸入順序、預留向量容量、查重後直接 push。字串 key 在至少 32 項的 literal 用暫時的文字集合查重；引號不參與 Sass 字串相等判斷，其他型別仍走 `sass_eq`。集合只在建構期間使用，map 的公開行為與後續 lookup 路徑沿用現行設計。32 是實驗門檻。

- **真實專案。** Font Awesome 的時間降 67.1%，指令降 76.1%，RSS 約 22 MiB。Bootstrap、Bulma、USWDS 的指令變化各不到 1%，`large` 約持平。
- **大小曲線。** M2 Max 測 128、512、2,048 個互異字串 key，原版為 0.133、2.004、21.579 ms，原型為 0.047、0.183、0.750 ms。三種大小均輸出 35 bytes。這組固定輸出把成長成本定位到 map 建構。
- **落地驗收。** 加入大字串 map 的 CodSpeed case，另留小 map 與混合 key 控制組。發布前核對重複 key 的錯誤位置、帶單位數字、空 list/map 相等、求值與警告順序。原型已比對下述完整 sass-spec；永久 lookup index 的建構、更新與記憶體成本應另行計量。

### 2. 用 PGO 改善通用的 release binary

Linux 的 profile 來自 `large`（兩種 style）、`extend_heavy`、`extend_modules`、`module_calls`、`user_functions`、`use_graph`。四個真實框架全部留作測試。兩個 Linux 版本使用相同 rustc、release 設定及明定的 `x86_64-unknown-linux-gnu` target。以下為四輪交錯量測的中位數。

| 未參與訓練的專案 | 一般版 ms | PGO ms | 時間變化 | 指令 M，原版 → PGO |
|---|---:|---:|---:|---:|
| Font Awesome | 13.22 | 10.71 | −19.0% | 281.5 → 254.2 |
| Bootstrap | 43.42 | 36.46 | −16.0% | 676.2 → 573.5 |
| Bulma | 121.58 | 106.29 | −12.6% | 1,886.9 → 1,599.1 |
| USWDS | 219.31 | 202.07 | −7.9% | 2,773.2 → 2,518.7 |

M2 Max 以相同訓練權重重新產生 arm64 profile，再對同一組留出的 Bootstrap 和 Bulma 做交錯測試。每臂四次、每次 12 圈的暖編譯中位數分別為 **55.43 → 49.34 ms（−11.0%）** 與 **144.94 → 123.18 ms（−15.0%）**。兩種 style 的 CSS 和 stderr 逐位元相同。這是另一種架構上的獨立訓練。

Linux 訓練內的 `large` 為 6.04 → 4.58 ms（−24.2%）。stripped Linux CLI 從 3,360,616 增到 3,969,368 bytes（+18.1%）。PGO 值得做 release 工程實驗，需決定訓練集版本、profile 的產生或保存方式、產物大小預算，並用實際出貨的各 target 量測。四個框架上的 CSS 和 stderr 在兩種 style 均逐位元相同。此表與其他原型都是獨立 A/B，合併後須重新訓練與量測。

### 3. 在模組作用域內重用排序後的 extension store

現行 `ExtendPlan` 已按 scope 建構，但同一 scope 的規則在特定 foreign-extension 分支仍逐條排序、深複製同一份資料。實驗版用 `OnceCell` 延遲建構一次，沿用現有排序、每條規則自己的滿足條件快照與工作預算。[ExtendPlan 與 foreign store](../core/src/selector/mod.rs)

Linux `extend_modules` 由 **2.337 → 1.821 ms（−22.1%）**，43.70M → 33.02M 指令，RSS 15.66 → 13.36 MiB。M2 Max 用相同游標探針做 A/B，時間降 16.6%，最終游標減少 12.2%。在 Bootstrap、Bulma、USWDS，此改動的 Linux 指令差異各不到 0.3%。這項改善有明確的 gate 收益，USWDS 的 184 MiB 仍須獨立歸因。

## 記憶體與多入口吞吐量

### 原生 arena 容量的速度取捨

診斷版本只把 native arena 容量由 2 GiB 改為 32 MiB，超額請求沿用現有的系統配置器。下表是同一窗口交錯量測。32 MiB 限制單一 arena 的容量，程序仍可能使用更多記憶體。

| 輸入 | 單次 RSS MiB，原版 → 32 MiB | 暖編譯 ms，原版 → 32 MiB | 時間變化 |
|---|---:|---:|---:|
| `large` | 20.79 → 20.77 | 6.05 → 6.08 | +0.5% |
| Bootstrap | 60.30 → 40.04 | 43.32 → 44.81 | +3.5% |
| Bulma | 229.47 → 53.53 | 120.75 → 131.03 | +8.5% |
| USWDS | 460.12 → 85.41 | 220.16 → 272.98 | +24.0% |

USWDS 的 RSS 少 81.4%，代價是每次暖編譯多 53 ms；包含程序啟動的七輪交錯量測也得到 223.46 → 275.02 ms（檔案系統快取已暖）。因此容量適合作為有記憶體限制的部署選項來評估。追求一般使用者的預設速度，優先減少求值與擴展時實際建立的暫存資料。

### `-j` 的實測工作量

同一組 10 個 `bench/corpus/modular/entry_*.scss`，使用其 vendor load path、一般 CLI、無 source map、丟棄 CSS。每個程序可用 16 個實體核心，各取 7 次中位數，含程序啟動與檔案讀取。

| workers | 批次時間 ms | 峰值 RSS MiB |
|---:|---:|---:|
| 1 | 25.55 | 13.33 |
| 2 | 15.40 | 21.51 |
| 4 | 10.26 | 35.75 |
| 8 | 8.37 | 61.84 |
| 10 | 6.89 | 74.00 |

這批工作從 1 到 10 個 workers 得到 3.71 倍吞吐量，峰值增加 5.55 倍。記憶體預算接近 40 MiB 時，這組 entry 以 `-j 4` 完成約 10 ms；含 USWDS 的批次需要按自己的峰值重測。

### `list.append` 的二次方記憶體成長

反覆執行 `$l: list.append($l, $i)`，只在結尾輸出長度。每次新建一份 `Rc<[Value]>`，舊 buffer 在 arena 中留到編譯結束。M2 Max 測 250、500、1,000、1,500 次 append，最終游標分別為 1.96、7.73、30.71、68.95 MiB，CSS 僅 16–17 bytes。將長度至少 64 的新 buffer 改在系統配置器上建構，1,500 次的 RSS 從 72.05 降到 4.39 MiB。元素複製的 CPU 成本仍隨長度平方成長，64 的門檻、其他有生存期重疊的列表以及 Wasm 成本尚待驗證；目前證據限於合成輸入。[list.append](../core/src/builtins/list.rs)

### Source map 的中間資料

`SmCollector::finalize` 已把 mapping 依產生位置排序並依序走訪。現行實作先按行存入 `Vec<Vec<Segment>>`，接著再走一次以產生 VLQ。expanded `large.scss` 有 20,800 個 segment，分布在 19,200 個非空 mapping 行。實驗版保留排序、UTF-16 欄位與 source id 初次出現順序，在同一輪直接寫 VLQ。M2 Max 透過 library API 編譯並序列化 map JSON，四次取中位數，峰值 RSS 從 **23.14 → 20.61 MiB**；compressed 則是 20.85 → 20.55 MiB。四個輸入在兩種 style 的 CSS 與 map JSON 均與原版相同，包含非 ASCII 與非 BMP 字元。不同語料的時間變化方向不一致，目前把它列為 expanded source map 的記憶體改善。[source map 產生器](../core/src/sourcemap.rs)

## 量測方式與重現

- **硬體與版本。** Linux 單入口 A/B 綁在 logical CPU 4，stock 與候選使用同一份 commit 和 lockfile。release 使用 thin LTO、單一 codegen unit、panic abort，沿用發行的 CPU 相容設定。實際框架版本分別是 Font Awesome `70fb2dd`、Bootstrap `d35950e`、Bulma `741da22`、USWDS `95717ff`，使用 manifest 的 entry 和 load path。[固定版本與入口](real-world/projects.json)
- **每次編譯。** `--loop` 先做一次暖機，entry 原始碼只讀一次，計時圈共用 importer、使用 silent warning handler，編譯器仍執行正常有 URL 的診斷路徑。程序層的 `perf stat` 計數含啟動與暖機，故用 `(高次數計數 − 低次數計數) / 次數差` 得到每次 user-mode 指令與 cycles。map 原型用三輪交錯 A/B，框架取 2/7 次，gate 取 8/24 次；其他 Linux 原型用四輪、2/8 或 8/32 次。表中的暖編譯 ms 取各輪高次數的 CLI 內部時間中位數。接近 1% 的 wall 變化只供參考。
- **記憶體與剖析。** Linux RSS 由小型 C 程序 fork/exec 並以 `wait4` 讀取子程序峰值；MiB = KiB / 1024。階段探針只讀取 arena 游標與時鐘。CPU 熱點另用同一原始碼、保留符號的 release 版，以 `perf record -e cycles:u -F 1997` 取樣。這些數據分別回答程序峰值、arena 用量歸屬與 CPU 時間歸屬。
- **正確性範圍。** stock、map 與跨模組 extend 原型各跑完整 pinned sass-spec 兩種 style。三者 expanded 都是 14,114/14,258；compressed 都是 14,052/14,258（使用 `COMPRESSED_EXPECT.txt`）。`regress.py` 逐案例比較，兩個原型、兩種 style 均 0 gained、0 regressed。錯誤案例在這個指標檢查是否正確拒絕，完整 stderr 仍須另做 live parity。Linux 各 A/B 的受測 corpus 另行檢查成功結束、stdout 與 stderr 逐位元一致。這次量測聚焦 native CLI 與列出的 library API，npm、Wasm、watch 的使用成本需要分開量。
- **既有工作的界線。** 九月報告的 deprecation、selector 和配置次數已有多輪修正。這裡以 0.22.2 的兩臂比較評估收益。另試過在沒有外部 extension 可見時跳過模組排序，USWDS 僅少 0.17% 指令，約 460 MiB 的峰值不動，可以降低這個方向的優先度。[先前評估與已落地項目](../docs/PERF_PLAN_2026-09-16.md)

以下命令可在獨立 checkout 重現 flagship 基線，CPU 編號可依機器調整。

```sh
cargo build --release --locked --bin sasso
node bench/real-world/run.mjs setup --only=font-awesome,bootstrap,bulma,uswds
entry=bench/real-world/repos/font-awesome/scss/fontawesome.scss
for n in 2 7; do
  taskset -c 4 perf stat -e instructions:u,cycles:u -- \
    target/release/sasso --no-source-map --no-css --loop "$n" "$entry"
done
```

重現 PGO 的順序是以指定 target 建 release 控制組，再以 `-Cprofile-generate=<絕對目錄>` 建訓練版。對七個訓練 workload 各執行 `--loop 8`（compressed large 為 4）。用同 LLVM 主版本的 `llvm-profdata merge` 合併資料，再用 `-Cprofile-use=<絕對路徑>` 及另一個 target-dir 重建。每次只改一個因素，最後用原本留出的框架重跑兩臂。若採用 map 最佳化，應從有該變更的 commit 重訓。

就開發次序而言，先把大 map case 加進 CodSpeed 並落地建構修正；發行流程可平行驗證 PGO。對低記憶體使用情境，以單入口 USWDS 峰值和多入口每批時間做雙指標，優先追查擴展的 184 MiB，以及 Bulma 求值的 199 MiB。這兩個指標能區分真正減少暫存資料的改動，以及單純把工作轉移到系統配置器的改動。

## 大型 map 修正與 PGO 合併量測

2026-12-10，`e46b338` 將大型 map literal 修正、離線測試和 CodSpeed case 納入分支。flagship 重新比較三個 release CLI，並用修正後的程式碼重新訓練 PGO。訓練仍採前述七個 workload 與相同權重。四個真實框架及新 map gate 均未參與訓練。三個版本輪替六種執行次序，每臂六個樣本，下表為暖編譯中位數。

| 輸入 | 0.22.2 ms | map 修正 ms | map 修正 + PGO ms |
|---|---:|---:|---:|
| 新的 2,048 鍵 map gate | 10.126 | 0.655 | 0.498 |
| Font Awesome | 13.204 | 4.329 | 3.438 |
| Bootstrap | 43.200 | 42.956 | 36.248 |
| Bulma | 120.721 | 123.316 | 106.382 |
| USWDS | 225.999 | 223.887 | 208.516 |
| `large` | 6.215 | 6.204 | 4.790 |
| `module_calls` | 1.568 | 1.535 | 1.321 |

Font Awesome 單靠 map 修正少做 76.1% 指令（281.52M → 67.22M），重訓 PGO 後降到 56.81M。以修正版為起點，PGO 在四個框架另省 6.9–20.6% 暖編譯時間。Linux CLI 因 PGO 由 3,365,344 增至 3,964,032 bytes（+17.8%）。目前 PGO 仍為獨立的發行實驗。

Bulma 第一輪 map 修正版慢 2.2%，指令則少 0.6%。為檢查這項差異，用同一原始碼目錄、同一個 target triple 與相同 release 設定重建原版和修正版，再做六輪交錯量測。Bulma 為 **120.460 → 120.308 ms**，Font Awesome 為 **13.045 → 4.283 ms**。另試把建構 map 的程式獨立成函式，Bulma 得到 120.938 ms。Bulma 的時間差異沒有穩定方向，分支保留直接在求值分支內處理的版本。

記憶體另以各六個獨立程序量峰值 RSS。原版 → map 修正版，2,048 鍵 gate 為 9.31 → 9.31 MiB、Font Awesome 21.63 → 21.67 MiB、Bulma 227.88 → 216.07 MiB、USWDS 460.97 → 458.90 MiB。Font Awesome 的加速幾乎沒有改變程序峰值。USWDS 仍有接近 460 MiB 的記憶體熱點。

32 個鍵的門檻也單獨驗證過。M2 Max 上，控制組與索引組均使用預配置的向量、單次查重，在同一個 release binary 切換是否啟用索引。32 個互異字串鍵時，12 組交錯測試各執行 15,000 次編譯，15.85 → 13.83 µs，12 組都較快。8 個鍵的另一組 sweep 未量到穩定收益。

### 相容性與涵蓋範圍

- 修正版與 stock 在 **28,516 次 sass-spec 編譯**的原始 stdout、stderr 及退出狀態逐一相同。另自乾淨的 `e46b338` 重建後重跑，以及用重訓 PGO 版本分別跑同一套比對，兩者仍為零差異。兩種 style 各 14,258 案，包含預期失敗的案例。expanded、compressed 的既有通過數分別維持 14,114、14,052。
- 對 pinned dart-sass 1.104.1 另跑 502 個 live parity 測試，全數通過。新增離線測試覆蓋字串引號與插值、單位換算、巢狀 map key、插入順序與錯誤優先順序。新 gate 在 expanded / compressed 均與 dart-sass 逐位元相同。[離線 regression](../tests/integration.rs) · [gate 產生器](scripts/gen_gate_corpora.py)
- 表中七個 workload 另比較三版本在兩種 style、無 map 與內嵌 map 並帶來源內容時的 stdout、stderr 及成功狀態，全部相同。
- 本機 release benchmark 可執行新增的 `large_map_literal_with_url_silent`。另用 debug 跑 benchmark 時，舊版的 selector preflight 已會卡住，變更版在該處收到 SIGSEGV。上表一律量 release。遠端 PR 的 CodSpeed gate 仍需在發布分支後執行。

## USWDS 的模組記憶體與平行編譯

2026-12-10，從含有大型 map 修正的 `c5eee80` 比到 `4edab75`。兩個一般 release CLI 都安裝相同的 scoped allocator，採預設功能與 expanded 輸出。下表用乾淨 commit 重建後的獨立量測窗口。flagship 單入口固定在 CPU 4，檔案快取已暖，各版本輪替六輪。時間取較長的 CLI 迴圈，指令取長短迴圈的差，峰值 RSS 每次另起程序編譯一次。

| 輸入 | 暖編譯 ms，修改前 → 後 | 時間變化 | 指令 M/compile，前 → 後 | 峰值 RSS MiB，前 → 後 |
|---|---:|---:|---:|---:|
| USWDS | 219.21 → 169.01 | -22.9% | 2,756.68 → 2,155.98 | 457.06 → 255.05 |
| 新的無規則模組 `@extend` gate | 0.85 → 0.51 | -39.9% | 12.43 → 7.87 | 11.57 → 9.53 |
| `star_forward` | 0.96 → 0.89 | -7.5% | 17.99 → 16.93 | 11.32 → 9.31 |
| Bootstrap | 42.94 → 43.17 | +0.5% | 674.93 → 674.91 | 59.83 → 59.84 |
| Bulma | 119.54 → 121.48 | +1.6% | 1,875.61 → 1,868.75 | 215.96 → 211.96 |
| `extend_heavy` | 3.09 → 3.10 | +0.3% | 48.14 → 48.15 | 17.69 → 17.68 |
| `extend_modules` | 2.33 → 2.31 | -0.7% | 43.37 → 43.34 | 15.52 → 15.51 |
| `use_graph` | 0.97 → 0.96 | -1.4% | 10.67 → 10.51 | 9.59 → 7.51 |
| 2,048 鍵 map | 0.65 → 0.64 | -0.8% | 10.34 → 10.34 | 9.33 → 9.32 |

USWDS 單次峰值省下 202 MiB。另一輪獨立交錯量測得到 218.59 → 171.15 ms、457.01 → 254.98 MiB。Bulma 的兩個窗口分別慢 1.6% 與 1.1%，峰值約少 4 MiB。Bootstrap 的時間差小於 1%。

### 配置發生在哪裡

| USWDS arena 游標指標，MiB | 修改前 | 修改後 |
|---|---:|---:|
| 進入 `apply_extends` 時已使用 | 263.02 | 226.46 |
| `apply_extends` 新增 | 184.15 | 18.35 |
| `hoist_css_imports` 新增 | 0.00 | 0.00 |
| 上述兩階段結束時已使用 | 447.17 | 244.80 |

這四列來自以相同命令、相同來源路徑執行的階段探針。專案路徑也會被記錄及複製，另一次使用較長絕對路徑取得的擴展用量為 184.45 MiB。單次程序的峰值 RSS 另外包含後續 CSS 序列化、程式碼與其他實體頁面。

- **模組擴展。** 基線的 553 個 scope 只有 13 種不同的可見註冊序列。有 269 個不含自身規則的 scope 重複處理同一組 27 個 `@extend`。細分探針把 163.37 MiB 歸到建立各 scope 的 plan，包含推導擴展的 130.61 MiB 及計算模組合併順位的 29.52 MiB。修正保留上一個無規則 scope 的註冊序列。遇到相同序列就沿用先前已完成的配對，繼續走訪子模組。只有外部擴展需要排序時才計算順位。第一次推導仍會設定共用的配對旗標，像 `.a { @extend .b; } :is(.b) { @extend .missing !optional; }` 在 dart-sass 1.104.1 會成功產生空 CSS，直接省略第一次會誤報找不到 `.b`。[scope 與配對](../core/src/eval/mod.rs) · [離線案例](../tests/integration.rs)
- **模組轉發。** `932a1c9` 直接讀取模組的成員表，以表內現有的定義模組身分檢查衝突，省去轉發快照與三份身分索引。在沒有本地變數、轉發鍵全部採標準拼法的模組，讀取與賦值可共用同一張來源表。本地遮蔽與非標準拼法保留舊查找規則。單獨套用時，另一份 checkout 的 USWDS 實測為 218.94 → 207.45 ms、462.28 → 426.25 MiB。[模組轉發](../core/src/eval/modules.rs)

### 八個獨立入口的吞吐量

每個入口都是一個獨立的 SCSS 檔，各自載入同一份完整 USWDS。用 CLI 的 `-j` 編譯八個 `in:out` 配對，產生 CSS 後用 `--no-css` 丟棄。允許使用旗艦機的 16 個實體核心，兩個 release 各跑六輪，輪替先後，取每批含啟動與輸入讀取時間的中位數。

| workers | 每批 ms，修改前 → 後 | 時間變化 | 整個程序峰值 RSS GiB，前 → 後 |
|---:|---:|---:|---:|
| 1 | 1,770.85 → 1,373.30 | -22.4% | 0.45 → 0.25 |
| 4 | 549.71 → 385.53 | -29.9% | 1.77 → 0.98 |
| 8 | 389.41 → 268.76 | -31.0% | 3.50 → 1.92 |

### 驗證與剩餘熱點

- 從乾淨的 `4edab75` 重建，在相同輸入路徑下對照修改前二進位檔，expanded、compressed 各 14,258 次 sass-spec 編譯的 stdout、stderr 與退出狀態完全一致。兩種輸出格式的 ratchet 分別保持 14,114、14,052 通過，逐案回歸與新增通過均為零。
- 502 個 opt-in parity 測試通過。使用相同的 dart-sass 1.104.1 再跑 source map 與 CLI 相容性三個套件，共 121 項通過。十組輸入在兩種 style 與兩種 source map 選項的 40 組對照中，修改前後的 CSS 與診斷皆一致。新的 gate 在兩種 style 都與 dart-sass 逐位元相同。[CodSpeed case](../benches/compile.rs) · [gate 產生器](scripts/gen_gate_corpora.py)
- 通過 Rust 1.74、rustfmt、Clippy 與 `cargo test --all-features`。本機 CodSpeed walltime benchmark 可執行，託管的 PR 效能 gate 尚待送出分支。
- 現在 USWDS 在擴展前已使用約 226 MiB。以修正版每跨 64 KiB arena 游標取一次呼叫堆疊，最大單一配置點是 `eval_call_args_inner` 為顯式位置參數預留的向量，估計約 30.7 MiB。接下來可量每次呼叫實際填入的位置參數數量，並追蹤 `meta` 轉呼叫是否再次建立向量。這個估計值包含必要的參數儲存空間，可節省的比例仍需實測。[參數求值](../core/src/eval/control_flow.rs)

## 短參數呼叫與跨檔案執行環境

2026-12-10。這一輪比較上一輪的 `a1d3ac6` 和新提交 `abb7448`，沿用相同 allocator、預設功能及四個框架版本。flagship 上，對每個框架輪替執行四個 release binary，各取八個樣本。單入口固定 CPU 4，暖編譯時間取同程序長迴圈，指令數取長短迴圈之差。峰值 RSS 每次另起程序量測。下表兩端都是一般的 `cargo build --release` 版本。

| 輸入 | 暖編譯 ms，前 → 後 | 時間變化 | 指令 M/compile，前 → 後 | 峰值 RSS MiB，前 → 後 |
|---|---:|---:|---:|---:|
| USWDS | 171.57 → 167.47 | -2.4% | 2,155.43 → 2,077.51 | 254.98 → 201.05 |
| Bulma | 119.36 → 121.10 | +1.5% | 1,868.66 → 1,785.44 | 211.87 → 157.96 |
| Bootstrap | 42.72 → 42.35 | -0.9% | 674.88 → 668.09 | 59.81 → 55.74 |
| Font Awesome | 4.20 → 4.33 | +3.2% | 67.17 → 66.81 | 21.61 → 21.62 |

普通 release 的四個框架都減少了指令數。Bulma 與 Font Awesome 的暖編譯分別增加 1.5% 與 3.2%，八輪配對的方向一致。

### 呼叫參數與跨檔路徑的配置

- USWDS 原版每次編譯求值 274,761 組呼叫參數。`Value` 在 x86-64 占 64 bytes，初始預留的 475,578 個位置中，只有 2,095 個沒有填入顯式位置參數，折合 0.13 MiB。部分位置隨後還會容納展開的參數。開啟 source map 得到相同的呼叫分布，另有 79,614 次會收集定義位置。
- 194,354 次直接呼叫內建 Sass 模組的紀錄中，有 194,341 次只傳 1–3 個位置參數。呼叫最多的是 `map.get`、`meta.type-of` 和 `map.has-key`，實際 `meta.call` 次數為零。Bulma 還有 49,581 次帶關鍵字的模組呼叫。編譯器現在把最多三個位置值與一個結尾具名值暫存在堆疊上，交給同一套內建函式驗證與執行程式。展開參數及其他呼叫形狀繼續走完整綁定流程。專用函式把這段緩衝區限制在內建模組的執行框架。[內建模組呼叫](../core/src/eval/meta.rs)
- USWDS 的 33,164 次舊式 `if()` 全部是三個普通位置參數。直接求值條件與選中的分支，單項交錯測試省約 8 MiB RSS。另一個獨立修改讓跨檔案的函式、mixin 和 `@content` 共用定義處的路徑資訊。診斷顯示名稱、實際解析目錄、來源內容與 canonical URL 各自保留。單獨在 flagship 上少用 26.69 MiB RSS。[惰性分支](../core/src/eval/control_flow.rs) · [定義檔案切換](../core/src/eval/modules.rs)
- 獨立探針在相同相對路徑量到 USWDS 進入 `apply_extends` 前的 arena 用量從 225.80 降到 171.97 MiB，Bulma 從 184.66 降到 131.01 MiB。兩者的擴展階段增量在修改前後分別相同。探針版與計時版分開建置。
- 也測了在 evaluator 保留一個可重用的參數向量。它使 USWDS 峰值約少 23 MiB，但指令略增，Bulma 暖編譯由 121.91 增到 127.13 ms。另一個原型只調整尾端關鍵字向量的容量，Bulma 仍能少用約 14 MiB，但時間亦增加。這兩個原型僅留在實驗紀錄。

### 其他工作量與平行性

下列 gate 的一般 release 二進位檔各量六輪。時間小於兩毫秒的呼叫密集控制組，每輪取 128 次編譯的時間。

| 輸入 | 暖編譯 ms，前 → 後 | 指令 M/compile，前 → 後 |
|---|---:|---:|
| `module-calls` | 1.53 → 1.52 | 25.08 → 23.65 |
| `user-functions` | 1.27 → 1.30 | 21.02 → 20.12 |
| `extend-heavy` | 3.07 → 3.06 | 48.15 → 48.15 |
| `extend-modules` | 2.26 → 2.26 | 42.72 → 42.71 |
| `use-graph` | 0.97 → 0.99 | 10.49 → 10.34 |
| `large` | 5.94 → 6.08 | 94.55 → 93.12 |
| `large-map` | 0.64 → 0.64 | 10.34 → 10.34 |
| `star-forward` | 0.88 → 0.88 | 16.92 → 16.92 |
| `rule-free-extend` | 0.51 → 0.51 | 7.86 → 7.86 |

同一個 CLI 程序載入八個獨立 USWDS 入口，使用 16 個實體核心的 CPU affinity，依序比較 worker 數。每個版本六輪交錯，時間包含程序啟動與讀取入口檔。

| workers | 每批 ms，前 → 後 | 整個程序峰值 GiB，前 → 後 |
|---:|---:|---:|
| 1 | 1,388.38 → 1,348.83 | 0.25 → 0.20 |
| 4 | 389.38 → 376.14 | 0.98 → 0.77 |
| 8 | 273.93 → 237.85 | 1.92 → 1.52 |

Apple M2 Max 以修改前後的原始碼各建置一份普通 release CLI，另做六輪交錯量測，兩個版本的 CSS 與 stderr 逐位元一致。兩個框架均少用約 54 MiB。這個窗口的耗時波動較大，Bulma 個別配對的時間變化從 −26% 到 +58%。

| 輸入 | 暖編譯 ms，前 → 後 | 峰值 RSS MiB，前 → 後 |
|---|---:|---:|
| USWDS | 267.50 → 235.76 | 252.66 → 198.43 |
| Bulma | 188.09 → 196.13 | 210.88 → 156.98 |

### Linux PGO 重訓

使用 `abb7448` 重新收集 profile。訓練仍只用七個 repo gate／合成工作量，包含 `large` 的兩種 style。下表的普通版與 PGO 版都明訂 `--target x86_64-unknown-linux-gnu`，以控制 target 對程式碼佈局的影響。四個框架都留作驗證。普通版 CLI 大小為 3,359,216 bytes，PGO 版為 3,884,992 bytes。

| 留出框架 | 普通版 ms | PGO ms | PGO 時間變化 |
|---|---:|---:|---:|
| USWDS | 169.98 | 147.01 | -13.5% |
| Bulma | 118.90 | 96.14 | -19.1% |
| Bootstrap | 42.55 | 35.48 | -16.6% |
| Font Awesome | 4.27 | 3.26 | -23.7% |

再用同一套八入口批次比較明訂 target 的普通版與 PGO 版。在 `-j8` 下，每批從 241.22 降到 222.97 ms，兩者的程序峰值均約 1.52 GiB。

### 驗證與下一個熱點

從乾淨提交建置的一般版與實驗性 PGO 版，分別對上一輪的一般版做全套 raw 比對。兩個版本的 expanded、compressed 各 14,258 次編譯都得到相同的 stdout、stderr 與退出狀態。正式 ratchet 維持 14,114 與 14,052 通過，逐案回歸與新增通過均為零。十三組工作量、兩種格式，以及關閉或內嵌含原始碼的 source map，共 52 組輸出與診斷也相同。

Rust 1.74、rustfmt、Clippy、全功能測試均通過。用 dart-sass 1.104.1 啟用的 502 項 live parity，以及 source map、CLI 相容性三個套件的 121 項測試通過。新增的回歸案例檢查有副作用的參數求值順序、惰性分支，以及 1 MiB 執行緒上巢狀內建呼叫的 stack guard。本機已執行 CodSpeed walltime 套件，託管的 PR gate 仍待送出分支。[參數順序測試](../tests/integration.rs) · [堆疊測試](../tests/stack_overflow.rs)

修正版以 64 KiB arena 游標跨界取樣，USWDS 的一般位置參數向量仍約占 11.75 MiB。最大兩個單一配置點已移到 `exec_forward` 填入轉發變數表（約 16.9 MiB），及 `eval_module` 把轉發變數合入模組成員表（約 14.8 MiB）。後續可量每個成員跨了幾層純轉發、最終有沒有被讀取，再評估是否值得改變成員表的表示。這些數字含必要的成員資料。[模組成員建立](../core/src/eval/modules.rs)

## 轉發變數表、map 操作與表達式解析

基準是 `7c0ea8e` 的編譯器，與 `abb7448` 的程式碼相同。修改為 `05e736e`、`0f35a31`、`f7199ea`，測試至 `6109155`。以下為 flagship 的普通 Linux release，同一顆實體核心、兩版交錯八輪。暖編譯在同一程序內重複執行，RSS 來自另外啟動的單次編譯程序。指令數以長、短兩組迴圈相減，扣掉程序啟動成本。

| 框架 | 暖編譯 ms，前 → 後 | 時間變化 | 峰值 RSS MiB，前 → 後 | 指令 M/compile，前 → 後 |
|---|---:|---:|---:|---:|
| USWDS | 167.37 → 158.34 | −5.4% | 200.21 → 165.12 | 2,077.21 → 1,950.27 |
| Bulma | 119.52 → 115.58 | −3.3% | 157.97 → 153.96 | 1,785.26 → 1,763.72 |
| Bootstrap | 43.05 → 41.69 | −3.2% | 55.86 → 53.81 | 668.08 → 659.65 |
| Font Awesome | 4.29 → 3.77 | −12.2% | 21.63 → 21.60 | 66.81 → 59.71 |

再把曾出現耗時上升的兩個框架直接對照上一輪修改之前的 `a1d3ac6`，以相同窗口交錯六輪。Bulma 的暖編譯 122.47 → 114.25 ms（−6.7%），Font Awesome 4.25 → 3.68 ms（−13.2%），兩者均為六輪全數較快。

### 轉發圖與模組作用域

USWDS 的 570 條使用者模組 `@forward` 邊合計轉發 110,608 次變數，有 61,321 次遇到收集表裡已有的名稱。模組完成求值時，78 個模組共留下 47,985 個轉發別名，這些模組都沒有本地變數。實際執行只查過其中 1,170 個不同別名，合計 23,124 次查詢，另有兩次透過 `@use … as *` 的寫入。Bulma 有 1,283 次變數轉發，Bootstrap 與 Font Awesome 在這份輸入都沒有使用者模組變數轉發。

舊版在 USWDS 上的 110,608 次轉發值複製合計讓 arena 游標增加 0 bytes。主要空間花在雜湊表的桶，以及重新建表時尚未釋放的舊桶。現在每個轉發名稱暫存在一張表裡，同時帶入舊式 `@import` 需要的值快照，以及 namespaced 讀寫需要的來源模組和原始名稱。重複轉發更新快照。兩條路徑若從同一模組匯出同名但對應不同原始變數，新的來源名稱也會取代舊的。暫存表擴容時，桶交由系統配置器管理，舊桶可在本次編譯內釋放。實驗分支上單獨套用此變更，USWDS 使用者態指令減少 4.7%，峰值 RSS 減少 25 MiB。[變數轉發與作用域合併](../core/src/eval/modules.rs) · [快照與寫入測試](../tests/integration.rs)

直接搬用暫存表的原型會改變雜湊巡訪順序，260 個同時含多個衝突變數的輸入有 44 個先回報不同名稱。採用的版本照舊建立成員作用域，260 組與原版都一致。以三個衝突變數縮小重現後，dart-sass 1.104.1 與採用版本都先回報 `$a`，直接搬表則先回報 `$e`。另以 oracle 確認一項既有差異，模組內的函式能在 sasso 讀到只經 `@forward` 匯出的詞法變數，dart-sass 對同一存取回報未定義。[差異紀錄](../docs/dart-sass-divergences.md)

### Map 與 parser

`map.get`、`map.has-key`、`map.deep-remove` 借用位置參數中的鍵路徑，單一具名鍵也可直接借用。巢狀更新沿路回傳各層的 map，淺合併把左表一次複製到可容納新條目的結果向量。以普通 release 分別套用讀取與更新變更後，後者額外節省 USWDS 約 5.9 MiB、Bulma 約 3.8 MiB 的 RSS。含 NaN 的 map 可以透過相等比較觀察複製行為。針對空輸入的深合併、缺鍵的深移除及淺合併，已按 dart-sass 1.104.1 實測結果加入回歸測試。[Map 操作](../core/src/builtins/map.rs)

parser 現在讀完第一個運算元遇到緊鄰的分隔符就能結束該表達式。真正出現二元運算子時，仍按既有優先順序組合左右運算元，並繼承已建好子樹的深度。單獨量測這個變更，Font Awesome 的指令數降低 10.5%，2,048 個鍵的大型 map gate 降低 29.1%。回歸測試覆蓋相鄰的五組優先順序，以及深子樹出現在左側或右側的情況。[表達式解析](../core/src/parser/value.rs) · [堆疊深度測試](../tests/stack_overflow.rs)

九組合成或模組控制工作量各測六輪。大型 map 的暖編譯從 0.64 降至 0.41 ms（−35.4%），`star-forward` 從 0.88 降至 0.81 ms（−8.1%）。另六組暖編譯降低 0.8% 至 3.5%。`extend-heavy` 的中位數 3.08 → 3.09 ms（+0.2%），峰值 RSS 17.57 → 17.76 MiB。

### 多入口與旗艦機的核心數

先沿用八個獨立 USWDS 入口的 A/B，允許 16 個實體核心，每種 worker 數交錯六輪。普通 release 的 `-j1` 每批 1,347.50 → 1,270.38 ms，`-j4` 為 420.18 → 387.87 ms，`-j8` 為 276.18 → 257.56 ms。八個 worker 的整個程序峰值 1.50 → 1.23 GiB。

再用新版普通 release 跑 32 個獨立入口，每個入口都會重新載入完整 USWDS，允許全部 32 個硬體執行緒，輪替 worker 數、每種各跑五批。包含啟動、讀檔和 CSS 產生，略過最終寫檔。

| workers | 32 個入口每批 ms | 每秒入口數 | 程序峰值 GiB |
|---:|---:|---:|---:|
| 1 | 5,036.00 | 6.35 | 0.17 |
| 4 | 1,421.77 | 22.51 | 0.63 |
| 8 | 843.34 | 37.94 | 1.24 |
| 16 | 539.99 | 59.26 | 2.47 |
| 32 | 530.08 | 60.37 | 4.91 |

這批工作的主要收益到 `-j16`，對單 worker 約有 9.3 倍吞吐量。從 16 加到 32 個 worker 只增加 1.9% 吞吐量，峰值多用 2.44 GiB。若在這台機器併行多個建置，16 個 worker 是這份語料較合適的起點。單入口的編譯延遲見上一張單核心表。

### Linux PGO、Apple 與 Wasm

以相同的七組 repo 合成輸入和輸出選項重訓 Linux PGO，四個框架均未參與訓練。以下兩個版本都明訂同一 x86-64 target，各量六輪，避免把一般建置與明訂 target 的程式碼佈局差異算成 PGO 的效果。普通 CLI 為 3,360,960 bytes，PGO 為 3,838,184 bytes。

| 框架 | 明訂 target 的普通版 ms | PGO ms | PGO 時間變化 |
|---|---:|---:|---:|
| USWDS | 155.87 | 139.15 | −10.7% |
| Bulma | 114.78 | 98.33 | −14.3% |
| Bootstrap | 41.84 | 36.24 | −13.4% |
| Font Awesome | 3.63 | 3.09 | −15.0% |

另以相同窗口直接對照前一輪 PGO 二進位檔，各交錯六輪。USWDS 148.62 → 139.21 ms、Font Awesome 3.30 → 3.09 ms、Bootstrap 36.70 → 36.35 ms。Bulma 為 97.54 → 98.45 ms（+0.9%），峰值 RSS 158.47 → 154.38 MiB。此 PGO 版本供 Linux x86-64 實驗使用。

Apple M2 Max 的普通 release 各跑六輪，從同一條路徑讀取語料。USWDS 的峰值 RSS 198.44 → 165.04 MiB、暖編譯 235.68 → 226.69 ms。Bulma 的峰值 RSS 156.98 → 151.82 MiB、暖編譯 132.09 → 131.69 ms。兩個框架都只有四輪耗時下降，Apple 的 Bulma 結果以記憶體改善最明確。

以 Node.js 的同步 `sasso/speed` 公開 API 驗證同一個 Wasm instance 連續編譯兩次的線性記憶體大小。每個入口獨立啟動 Node 22，初始均為 66 頁，預設 arena 為 32 MiB，每頁 64 KiB。USWDS 兩次編譯後分別由 958 → 917 頁、985 → 932 頁，節省 2.56 與 3.31 MiB。Bulma 維持 763、779 頁。兩個 `star_forward` 入口各維持 580 頁。四個入口的 CSS 皆逐位元一致。這裡量的是 Wasm 線性記憶體容量。

### 驗證與仍占空間的位置

普通 release 與 PGO 各自對照上一輪普通版，expanded、compressed 各 14,258 次 sass-spec 編譯的 stdout、stderr、退出狀態均相同。正式 ratchet 維持 expanded 14,114、compressed 14,052 通過，逐案回歸與新增通過均為零。13 組工作量各自測 expanded、compressed 及開關內嵌 source map，共 52 組 CSS 與診斷相同。Rust 1.74 的 lib 與 bin、rustfmt、Clippy、全功能測試通過。以 dart-sass 1.104.1 啟用的 live parity 為 502 項，另有 121 項來源對應與 CLI 相容性測試。本機 CodSpeed walltime 套件已執行。

逐階段讀取 arena 游標，USWDS 進入 `@extend` 前由 171.97 降至 135.81 MiB，Bulma 由 131.01 降至 125.50 MiB。在新版，兩者的 `@extend` 分別增加 18.43、18.32 MiB，輸出後的總量分別為 156.80、146.45 MiB。游標只記 arena 內的配置，包含程序其他記憶體的 RSS 另見表格。

64 KiB 游標取樣顯示，USWDS 剩下最大的單一位置是最終模組成員表，約 14.94 MiB，其次為位置參數向量 11.06 MiB。Bulma 的淺 map 合併約 14.94 MiB，位置參數向量約 13.56 MiB。對 map 使用 `@each` 時，建立每筆鍵值對的兩元素 list 約 13.38 MiB，複製原始 entries 另占約 6.31 MiB。後續適合先測 `@each` 能否逐筆從同一份不可變輸入綁定迴圈變數，保留單變數接收鍵值對、雙變數解構、迴圈重新指派來源變數與 source map 的行為。[Map 迭代與參數求值](../core/src/eval/control_flow.rs)

## 直接迭代 Sass map

本輪基準為 `3a3074e`，新版為 `8817cbf`。使用同一份 lockfile、flagship 工具鏈與四個框架輸入。普通 release 綁 CPU 4，每個框架交錯八輪，以 CLI 同一程序重複編譯的中位數計時，每輪另起程序量一次峰值 RSS。預設 expanded，關閉 source map，仍執行 CSS 序列化。

| 框架 | 暖編譯 ms，前 → 後 | 耗時變化 | 峰值 RSS MiB，前 → 後 | 指令 M/compile，前 → 後 |
|---|---:|---:|---:|---:|
| Bulma | 116.00 → 112.38 | −3.1% | 151.86 → 131.87 | 1,763.48 → 1,726.31 |
| USWDS | 159.93 → 157.83 | −1.3% | 162.71 → 158.92 | 1,950.10 → 1,942.59 |
| Bootstrap | 41.64 → 41.01 | −1.5% | 53.86 → 53.76 | 659.62 → 656.53 |
| Font Awesome | 3.61 → 3.58 | −0.9% | 21.57 → 21.58 | 59.71 → 58.40 |

### 迴圈求值與記憶體

Bulma 執行 11,474 個 map 迴圈，遍歷 52,115 筆。其中 10,055 個迴圈在函式內，各讀一張三筆的 map，另 1,419 個在一般樣式陳述式內。USWDS 執行 2,709 個 map 迴圈，遍歷 8,567 筆。兩者所有 map 迴圈都用兩個變數接收鍵和值。

舊版在跑迴圈體之前先複製整張 map 的 entries，接著把每筆轉成一個兩元素的 Sass list，再從 list 取出鍵和值。新版只求值集合一次，整個迴圈持有原始 Sass 值，依插入順序直接把鍵和值綁進作用域。單一變數接收一整筆時，才為該筆建立空格分隔的 list。函式提早 `@return` 時，後面的條目也省去這些配置。迴圈體改寫原變數，仍會走 Sass map 的 copy-on-write，當次迴圈繼續讀取原始集合。一般陳述式與函式內迴圈共用同一個綁定實作。[迴圈求值](../core/src/eval/control_flow.rs) · [陳述式執行](../core/src/eval/mod.rs)

同一路徑的獨立探針在三個階段直接讀取 arena 游標。Bulma 進入 `@extend` 前由 125.45 降至 105.48 MiB，輸出後由 146.36 降至 126.39 MiB，省下 19.97 MiB。USWDS 在求值與輸出後均省 3.79 MiB。兩者後續擴展與輸出階段的增量均與舊版相同。

### 迭代基準與真實入口

| 情境 | 暖編譯 ms，前 → 後 | 指令 M/compile，前 → 後 |
|---|---:|---:|
| 新 CodSpeed case，96 筆 map，24 次完整遍歷與 24 次首筆回傳 | 0.415 → 0.290 | 8.75 → 6.04 |
| 256 筆 map，96 次函式呼叫皆於第一筆回傳 | 0.633 → 0.086 | 13.77 → 1.57 |
| 256 筆 map，以單一變數接收完整 pair，走八遍 | 0.464 → 0.437 | 9.82 → 9.32 |
| list 解構、單變數與 scalar/null 對照 | 0.131 → 0.127 | 2.72 → 2.67 |

以上四個輸入是演算法對照。刻意提早返回的案例耗時降低 86.3%，RSS 15.33 → 7.28 MiB。實際量到的 Bulma 與 USWDS map 迴圈都走完所有條目，收益來自直接解構。新增 gate 用兩個加總結果共同決定是否輸出 marker。既有九個控制輸入的中位數耗時變化介於 −2.5% 與 +0.3%。[基準語料](../bench/corpus/gate/each_map.scss) · [CodSpeed 入口](../benches/compile.rs)

另以新 CLI 程序真正將 expanded CSS 與外部 source map 寫入檔案，兩版交錯八輪，確認兩個檔案的雜湊值完全一致。含啟動、讀寫與 source map 的 Bulma 每次由 158.17 降至 151.59 ms（−4.2%），USWDS 由 222.95 降至 221.50 ms（−0.7%）。這組保留作業系統的檔案快取。

在 flagship 的 16 個實體核心上，每個入口分別 `@use "bulma"`，讓同一個 CLI 程序編譯 16 個獨立入口。各組交錯六輪，計入啟動、讀取、求值與 CSS 序列化，略過最終寫檔。結果使用整個程序的峰值 RSS。

| workers | 16 個入口每批 ms，前 → 後 | 峰值 RSS GiB，前 → 後 |
|---:|---:|---:|
| 1 | 1,891.52 → 1,835.24 | 0.15 → 0.13 |
| 4 | 563.16 → 538.44 | 0.59 → 0.51 |
| 8 | 348.07 → 330.73 | 1.17 → 1.01 |
| 16 | 269.04 → 255.70 | 2.33 → 2.01 |

以 `-j16` 執行這批工作，每批快 5.0%，峰值少用約 320 MiB。

### PGO 與其他執行環境

在 flagship 以七個既有合成訓練工作量重新產生 Linux x86-64 PGO，四個框架均未參與訓練。前一輪 PGO、同 target 的新版普通 release、新版 PGO 三個二進位檔交錯六輪。

| 框架 | 前一輪 PGO ms | 新版普通 ms，明訂 target | 新版 PGO ms | 相對新版普通耗時 |
|---|---:|---:|---:|---:|
| Bulma | 101.89 | 113.36 | 95.95 | −15.4% |
| USWDS | 142.12 | 159.22 | 141.95 | −10.8% |
| Bootstrap | 35.52 | 41.15 | 35.55 | −13.6% |
| Font Awesome | 3.07 | 3.55 | 3.08 | −13.2% |

Bulma 相對前一輪 PGO 快 5.8%。其餘三個框架相對前一輪 PGO 的變化介於 −0.1% 至 +0.4%。

Apple M2 Max 的普通 release 分兩個時段、各六輪交錯。合計 12 輪，Bulma 暖編譯中位數 140.90 → 135.62 ms，RSS 151.83 → 131.66 MiB。USWDS 為 213.80 → 210.69 ms，RSS 165.27 → 161.05 MiB。USWDS 的時間有七輪較快，兩個時段分開計算的耗時中位數一升一降。

用 M2 Max 上的 Node 22 透過 npm 的同步 `sasso/speed` API 量 Wasm 線性記憶體，預設 arena 為 32 MiB，每頁 64 KiB。同一個 instance 連編兩次 Bulma，expanded 與 compressed 都由 763／779 頁降至 761／777 頁，各省 0.125 MiB。USWDS expanded 維持 905／934 頁，compressed 由 909／928 降至 900／926 頁。兩個框架、兩種格式、兩個版本，各五個新程序，結果在各組內一致。Wasm 的數字是線性記憶體高水位，與原生程序 RSS 的改善幅度不同。

### 相容性與後續配置熱點

驗證時也找到一個舊版的解構差異。一張 map 如果是外層 list 的單一元素，`@each $a, $b, $c in ((x: 1, y: 2),)` 應把兩個鍵值對分別綁給 `$a`、`$b`，並將 `$c` 設為 null。已依 dart-sass 1.104.1 修正並加入 golden。九個針對性輸入、兩種格式的 CSS、診斷與原始 source map JSON 都符合該 oracle。[迭代行為測試](../tests/integration.rs) · [source map 測試](../tests/sourcemap.rs)

普通 release 與 PGO 各自對照上一輪普通版。expanded、compressed 各 14,258 次 sass-spec 執行的 stdout、stderr 與退出狀態均相同。正式通過數分別為 14,114 與 14,052，逐案回歸及新增均為零。另外 13 組工作量、兩種格式與兩種 source map 模式共 52 組對照也一致。Rust 1.74、rustfmt、Clippy、全功能測試以及本機 CodSpeed 套件均通過。啟用固定版 Dart 的 parity、source map 和 CLI 相容性測試共 624 項通過。

Bulma 的 30,165 次淺 map 合併全部是三個條目中覆寫一個既有字串鍵。兩種只少配一格的原型省約 3.6 MiB，暖編譯卻慢 1.6% 至 3.8%。另一個原型將結果向量交給系統配置器，Bulma 峰值少約 14.7 MiB，但普通版慢 1.3%，刻意保留合併結果的三組對照慢 11% 至 15%。這些原型僅留在實驗資料中。

修正版 64 KiB 配置取樣中，Bulma 淺 map 合併約佔 13.69 MiB，一般位置參數向量約 13.62 MiB，其中約 8.31 MiB 經使用者函式呼叫。USWDS 的位置參數向量約 10.50 MiB，其中約 8.25 MiB 經跨模組使用者函式呼叫。兩者都經過同一套參數求值與 span 綁定，適合接著測量短呼叫能否直接綁定，保留在呼叫端依序求值的行為。[使用者函式參數](../core/src/eval/control_flow.rs) · [跨模組呼叫](../core/src/eval/meta.rs)

## 短參數呼叫、變數賦值與跨模組 source map

本輪從 `2fd835e` 量到 `0e18dc8`。flagship 的同一個實體核心交錯執行普通 release 各八輪。計時採同一程序暖編譯的中位數，RSS 是每輪另起程序編譯一次的峰值，指令數扣除程序啟動與暖機。四個框架均使用各自固定的入口、expanded 格式及相同的 load path。

| 普通 release，關閉 source map | 暖編譯 ms，舊 → 新 | 時間變化 | 峰值 RSS MiB，舊 → 新 | 百萬指令，舊 → 新 |
|---|---:|---:|---:|---:|
| Bulma | 116.55 → 108.91 | −6.6% | 133.95 → 121.91 | 1,727.1 → 1,656.5 |
| USWDS | 162.25 → 156.38 | −3.6% | 161.13 → 145.11 | 1,944.9 → 1,875.9 |
| Bootstrap | 43.49 → 40.72 | −6.4% | 53.85 → 51.66 | 656.7 → 617.6 |
| Font Awesome | 3.583 → 3.610 | +0.8% | 21.56 → 21.60 | 58.43 → 58.47 |

前三個框架在八輪配對中每輪都較快。Font Awesome 只有一輪較快，耗時中位數增加 0.027 ms。`large`、`extend-modules` 和 `large-map` 三個控制組的指令變化都在 0.2% 以內。

### 成本落在哪裡

- **模組函式和 mixin。** 舊版先安裝模組的變數、函式、mixin 與 namespace，再立即用 callable 在定義時捕捉的環境覆蓋它們。新版直接進入捕捉的環境。參數仍在呼叫端依序求值，預設值在已綁定前面參數的函式環境求值，`@content` 保留呼叫端快照。移除重複步驟後，已完成的模組也少保留四個 namespace 表的參照。[函式與 mixin](../core/src/eval/control_flow.rs) · [模組環境](../core/src/eval/modules.rs)
- **位置參數。** Bulma 有 67,020 次使用者函式呼叫，全部只有 0–3 個普通位置參數。USWDS 的 71,704 次呼叫中有 69,877 次符合，其中 23,616 次以三個參數呼叫「一個固定參數加 rest」的函式。每個 evaluator 現在最多暫存一組已清空的短值向量與來源位置向量。巢狀引數求值可取得自己的儲存空間，綁定完成就能重用。新增的 CodSpeed 基準透過 `@forward` 呼叫 1,024 次，涵蓋固定參數、預設值和 rest，普通版由 0.338 降至 0.306 ms，指令少 11.7%。[參數綁定](../core/src/eval/control_flow.rs) · [基準入口](../bench/corpus/gate/forwarded_functions/entry.scss)
- **迴圈與函式中的變數賦值。** 找到可寫的既有作用域後，直接更新值和對應的來源位置。非 semi-global 區塊跳過全域表，在需要時建立區域變數。只套用此項修改，相對於單獨改善模組函式 dispatch 的版本，Bulma 每次少 55M 指令，Bootstrap 少 38M。[作用域搜尋與賦值](../core/src/eval/scope.rs)
- **來源檔案表。** 跨模組切換後重新查來源檔案編號時，只有第一次遇到路徑才建立擁有所有權的字串。依 64 KiB 取樣，USWDS 的 source-map 模式在此處由 12.56 降至 0.06 MiB。獨立的兩個核心各測十二輪，USWDS 寫入外部 map 都少用約 12 MiB RSS、耗時都少約 1.6%。這個小修改單獨量測時，兩次獨立建置的無 map Bulma 時間結果有方向差異，原型在 CPU 11、15 上慢 2.94%，最終二進位檔在 CPU 8 的新程序寫檔對照由 112.90 降至 111.71 ms。上表使用最終成品與本輪起點的直接對照。[來源檔案編號](../core/src/eval/mod.rs)

三種未採用的短呼叫做法也實測過。三格堆疊陣列在 Bulma 省約 8 MiB RSS，但相對於單獨改善模組函式的版本由 108.73 增至 113.04 ms。直接把值寫進尚未安裝的參數表，Bulma 用量約少 10 MiB，但耗時多 1.9%。替每個函式保存參數名稱的原型，即使延至第二次呼叫才啟用，在 12,000 個不同函式的壓測仍增加 2.7–4.1% RSS。採用的緩衝區按 evaluator 計數，適用於帶 rest 與產生 source map 的編譯。

### 寫檔與 arena

這組八輪使用新 CLI 程序，真的把 CSS 和外部 source map 寫至固定路徑。時間包括啟動、讀寫與來源映射，保留作業系統檔案快取。

| 輸入 | 寫 CSS 與 map 毫秒，舊 → 新 | 峰值 RSS MiB，舊 → 新 | 無 map 的 arena MiB，舊 → 新 | 內嵌 map 與原始碼的 arena MiB，舊 → 新 |
|---|---:|---:|---:|---:|
| Bulma | 132.50 → 122.61 | 148.94 → 128.92 | 126.38 → 115.29 | 141.69 → 121.46 |
| USWDS | 188.96 → 177.23 | 216.13 → 172.11 | 152.76 → 137.45 | 205.56 → 162.96 |

arena 欄在另一個只用於歸因的探針版讀取編譯結束時的游標。兩個框架的配置節省集中在求值與模組載入，`@extend` 階段的增量持平。USWDS 產生內嵌 map 時少 42.60 MiB arena，寫外部 map 的獨立 RSS 量測少 44.02 MiB。

### PGO、平行入口與相容性

用先前的七個合成工作量在 flagship 重新訓練 PGO，保留四個框架做測試。以下三個版本交錯六輪，普通版和 PGO 明訂相同的 Linux x86-64 target。stripped 二進位檔各為 3,346,216 與 3,810,264 bytes。

| 輸入 | 前一輪 PGO ms | 新版普通 ms | 新版 PGO ms | 新版 PGO 相對新版普通 |
|---|---:|---:|---:|---:|
| Bulma | 93.94 | 108.01 | 89.74 | −16.9% |
| USWDS | 142.05 | 153.29 | 136.35 | −11.0% |
| Bootstrap | 35.78 | 39.01 | 33.86 | −13.2% |
| Font Awesome | 3.15 | 3.56 | 3.09 | −13.1% |

用普通 release 編譯 16 個各自載入完整 Bulma 的獨立入口。每個程序限制在 16 個實體核心，交錯六輪。每個入口都完成 CSS 序列化，CLI 以 `--no-css --no-source-map` 捨棄輸出。

| Worker 數 | 一批 16 個入口 ms，舊 → 新 | 程序峰值 RSS MiB，舊 → 新 |
|---:|---:|---:|
| 1 | 1,797.17 → 1,682.71 | 136.37 → 124.34 |
| 4 | 489.46 → 457.98 | 530.80 → 482.89 |
| 8 | 267.74 → 251.36 | 1,056.37 → 959.78 |
| 16 | 196.98 → 186.77 | 2,067.59 → 1,889.80 |

新版 16 workers 相對新版 1 worker 的批次吞吐提高 9.0 倍，約每秒 86 個入口。Apple M2 Max 另外做六輪普通 release 交錯測試。Bulma 的暖編譯由 134.74 降至 125.78 ms、RSS 131.75 降至 120.73 MiB。USWDS 由 206.43 降至 201.21 ms、RSS 160.97 降至 146.06 MiB。

完整 sass-spec 各跑 14,258 個案例。普通版與 PGO 各自對照本輪起點，兩種格式的退出狀態、stdout 和 stderr 均相同。正式 ratchet 為 expanded 14,114、compressed 14,052，逐案新增或回歸均為零。兩個成品也通過 13 項工作量、兩種格式、開關內嵌 map 的 52 組逐位元比較。這組參考編譯器在舊版補上一行，在離開模組時還原已儲存的變數來源位置。Rust 1.74 lib/bin、rustfmt、Clippy、全功能測試 1,224 項及啟用 Dart Sass 1.104.1 的 624 項測試均通過。CodSpeed 的本機 Divan 套件執行了 20 個基準，包含新加入的轉匯函式案例。

另外比對固定版 Dart 的完整框架輸出。每種格式下，Bulma 修正的 27 個位置、USWDS 修正的 42 個位置都與 Dart 相同。Bulma 的兩種完整 source map 和 USWDS 的 compressed map 都逐位元相同。USWDS expanded 的 22,776 個 Dart 映射都吻合，sasso 另在 41 個空行保留了原本就有的額外映射。另有 40 組作用域測試對照 CSS、映射、診斷和錯誤狀態全部相同。[回歸測試](../tests/integration.rs) · [已知來源映射差異](../docs/dart-sass-divergences.md#18-extra-source-map-segments-on-empty-lines-in-expanded-uswds)

最終配置取樣中，USWDS 帶 map 時把轉匯變數併入模組表約占 14.44 MiB，收集和寫回變數來源位置的兩處各占約 7.6 MiB。下一個可量測的改動，是讓只有轉匯成員的模組少建一份位置表，同時核對同名本地宣告、前綴、寫入目標和對外回傳的定義位置。Bulma 的最大剩餘項仍是小型 map 的淺合併，約 13.69 MiB。前一輪三個降低配置量的原型都有速度代價。[轉匯成員合併](../core/src/eval/modules.rs) · [map 合併](../core/src/builtins/map.rs)
