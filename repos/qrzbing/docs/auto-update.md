# NUR 自动更新与验证 Runbook

本文档是本仓库无人值守自动更新（由 Paseo 每日定时 `schedule` 在独立 `worktree` 中执行）的标准操作规范。

## 核心原则

1. **单包单一主权**：每个包只归属 `nvfetcher`、`nix-update` 或自定义 `pkgs/<category>/<pkg>/update.sh` 三条通道之一，由 [scripts/common.py](../scripts/common.py) 自动发现并强制校验。
2. **原子提交、直推 `main`**：每个包的更新或修复单独一个 commit（仿 nixpkgs 风格），验证通过即推送到 `origin/main`，绝不把多个包的更新混在同一个 commit 中。
3. **验证只保“更新正常”**：以 `./scripts/verify-pkg` 为准（求值、`ci.nix` 校验、`nix-build` 及已有 `doInstallCheck`、基础产物与入口自检），不为单个软件额外编写重型功能测试。
4. **能修深究、修不好干净跳过**：常规故障直接修，复杂故障深入研究后修；禁止删测试或掩盖缺库来凑通过；确认修不好时必须完全还原该包改动并跳过，绝不阻塞其余包。
5. **白名单缓存推送、不阻塞主流程**：Cachix 缓存名与白名单集中在 [cachix.toml](../cachix.toml)（目标 `honkai.cachix.org`），仅在提交并推送 `origin/main` 成功后通过 `./scripts/push-cachix` 执行。若 Cachix 网络或凭证异常，绝不回滚已提交的包更新，仅在报告中如实记录。

---

## 执行流程

### 0. 启动前同步

1. 确认当前工作树干净：
   ```bash
   git status --porcelain
   ```
   若存在意外未提交改动，先查明原因，不要把无关文件混入本次提交。
2. 同步远端最新 `main`：
   - 在 Paseo 独立 `worktree` 中运行时，以远端 `origin/main` 为唯一基准（避免与主工作区的 `main` 分支冲突，也避免误带入宿主机未推送的本地草稿提交）：
     ```bash
     git fetch origin
     git checkout --detach origin/main
     ```
   - 在主工作区 `main` 上手动试跑时，执行 `git fetch origin && git rebase origin/main`。
   - 后续推送统一使用 `git push origin HEAD:main`。

### 1. 更新 `flake.lock`

1. 执行锁文件更新：
   ```bash
   nix flake update
   ```
2. 检查 `flake.lock` 是否有变更：
   ```bash
   git diff --quiet flake.lock
   ```
   - 若**无变化**：直接进入第 2 步。
   - 若**有变化**：
     1. 跑一遍求值冒烟（强制对全部包的 `drvPath` 及 `ci.nix` 求值，以尽早暴露 `broken` 依赖等上游破坏性变更）：
        ```bash
        nix-instantiate --eval --strict --expr '
          let
            set = import ./scripts/eval-pkgs.nix {};
            isReserved = n: n == "lib" || n == "overlays" || n == "nixosModules";
            isDrv = v: builtins.isAttrs v && (v.type or null) == "derivation";
            shouldRecurse = v: builtins.isAttrs v && (v.recurseForDerivations or false);
            collect = prefix: attrs:
              builtins.concatLists (map (n:
                let v = attrs.${n}; in
                if prefix == "" && isReserved n then []
                else if isDrv v then [ v.drvPath ]
                else if shouldRecurse v then collect "${prefix}.${n}" v
                else []
              ) (builtins.attrNames attrs));
          in collect "" set
        ' >/dev/null
        nix-instantiate --eval --strict --expr '
          let
            lock = builtins.fromJSON (builtins.readFile ./flake.lock);
            pkgs = import (builtins.fetchTree lock.nodes.nixpkgs.locked) {};
          in builtins.length (import ./ci.nix { inherit pkgs; }).buildPkgs
        ' >/dev/null
        ```
     2. 若新 nixpkgs 引入破坏性变更导致求值报错，深入排查并修复（包修复单独提交）；实在无法解决时回滚 `git checkout -- flake.lock`，在报告中记录原因并继续用旧 `flake.lock` 检查包更新。
     3. 求值正常则提交并推送：
        ```bash
        git add flake.lock
        git commit -m "general: update flake.lock"
        git fetch origin && git rebase origin/main && git push origin HEAD:main
        ```
        并标记 `flake_lock_updated = true`（不要在此处立刻重推全部缓存，先继续执行第 2–4 步，避免先推旧版再升新版导致重复编译；待所有单包更新完成后再统一在第 5 步刷新白名单缓存）。

### 2. 扫描待更新包

运行只读检查脚本获取结构化结果：

```bash
./scripts/check-updates --json
```

返回字段包含 `outdated`、`up_to_date`、`skipped`、`errors`：
- 若 `outdated` 和 `errors` **均为空**且第 1 步 `flake.lock` **无变化**（且无失败）：检查 `./scripts/update-readme --check` 若已同步则直接输出最终报告结束（否则按第 5 步同步 `README.md` 后结束），不再做无谓构建。
- 若 `outdated` 和 `errors` **均为空**但 `flake_lock_updated = true`：先按第 5 步确认 `README.md` 已同步，再跳到第 6 步刷新 Cachix 白名单缓存后输出报告。
- 否则按包名顺序**逐包处理** `outdated` 和 `errors`，处理完一个（提交推送或彻底回滚）再进入下一个。

### 3. 单包更新、验证与排错闭环

#### 情况 A：`outdated` 中的包 `<pkg>`

1. 执行单包更新：
   ```bash
   ./scripts/update-pkg <pkg>
   ```
2. **包特定检查**（快速扫一眼 diff 与上游变更）：
   - 对资源/主题集合类包（如 `sam-toki-mouse-cursors`），检查上游压缩包中是否新增、删除或重命名了子项（如 `.inf` 主题文件），如有新增同步补齐 `themeSpecs`。
   - 对源码补丁类包（如 `musescore`），关注上游是否已合入旧 patch 或更改了 CMake/依赖选项。
3. 执行通用验证：
   ```bash
   ./scripts/verify-pkg --expect-version <latest> <pkg>
   ```
   > 注：若包（如 `lanxin`）的 `.deb` 控制文件版本号与上游 API 显示版本号格式略有差异，以 `update-pkg` 更新后实际写入 `default.nix` 的版本号为准进行校验（可不带 `--expect-version`）。

#### 情况 B：`errors` 中的包 `<pkg>`（检查更新失败）

1. 查看报错日志，定位是临时网络/限流问题，还是上游页面/API/仓库路径变更。
2. 如属上游接口改版：深入排查官方最新下载页/API，修复 `pkgs/<category>/<pkg>/update.sh` 或 `nvfetcher.toml` 后重新运行 `./scripts/check-updates <pkg>`。
   - **安全红线**：只信任该包官方声明的域名/仓库，严禁改用第三方镜像站或来历不明的下载链接。
3. 若仅修复了检查脚本且当前无新版本：单独提交修复（如 `<pkg>: fix update script`）；若修复后发现新版本，先提交检查脚本修复，再走情况 A 完成版本更新与提交。

#### 验证失败时的修包策略

1. **常规问题直接修**：
   - SRI hash 不匹配、依赖锁文件过时（Gradle `deps.json`、`cargoHash`、`vendorHash`、`npmDepsHash` 等）；
   - 已合入新版本的上游 patch 冲突；
   - 资源包新增或改名的文件项。
2. **复杂问题深入研究**：
   - 查看构建失败日志完整错误；
   - 查阅上游 release notes、版本间 git diff / commit 历史、以及 `nixpkgs` 同名包的最新打包改动；
   - 定位根因后实施最小且正确的修复，再重跑 `./scripts/verify-pkg <pkg>` 验证。
3. **严禁以下偷懒做法**：
   - 禁止为了过构建而关闭或删除包原有的 `doInstallCheck` / 有效测试；
   - 禁止通过盲目扩大 `autoPatchelfIgnoreMissingDeps` 掩盖真实的缺库问题；
   - 禁止绕过版本/哈希校验或替换成非官方二进制来源。
4. **确认无法修复时的回滚与跳过**：
   - 彻底还原当前包涉及的所有改动，确保工作区回到干净状态：
     ```bash
     git checkout -- .
     git clean -fd
     ```
   - 在最终报告的“跳过 / 失败”栏详细记录目标版本、错误根因、已排查方向和建议的人工处理方案，然后继续处理下一个包。

### 4. 原子提交与推送（nixpkgs 风格）

每通过一个包的验证，立即只暂存该包相关文件并提交推送：

- **`nvfetcher` 通道包**：
  ```bash
  git add _sources/generated.nix _sources/generated.json pkgs/<category>/<pkg>/
  # 若同时改了 nvfetcher.toml 则一并 git add nvfetcher.toml
  ```
- **`nix-update` / 自定义脚本通道包**：
  ```bash
  git add pkgs/<category>/<pkg>/
  # 若同时改了 default.nix 则一并 git add default.nix
  ```

Commit message 格式严格仿照 nixpkgs：
- 版本升级：`<pkg>: <old_version> -> <new_version>`
  - 若升级过程中顺带做了修复（例如移除已合入上游的 patch、补充新增光标主题、适配构建参数），在 commit body 用 1–3 行简明说明修复内容与原因。
- 纯修复（无版本升级）：`<pkg>: <brief imperative summary>`

提交后立刻推送到 `origin/main`：

```bash
git fetch origin
git rebase origin/main
git push origin HEAD:main
```

> 若 `git push` 因远端被并发推送拒绝，重新 `git fetch origin && git rebase origin/main` 后重试推送（最多重试 2 次；若出现冲突且无法无损解决，停止推送并在报告中说明）。

远端推送成功后，立刻对该包执行 Cachix 推送：

```bash
./scripts/push-cachix <pkg>
```

- 若 `<pkg>` 在 [cachix.toml](../cachix.toml) 白名单中，会直接复用 `verify-pkg` 刚建好的本地 `/nix/store` 产物推送至 `honkai`（零重复编译）；
- 若不在白名单中，脚本会自动跳过并返回 `0`；
- 若推送因网络或凭证失败，**不要回滚**刚才已推送的 git commit，在报告中记录失败原因后继续下一个包。

### 5. 更新 `README.md` 包表格

所有单包更新处理完成后，运行自动生成脚本同步 [README.md](../README.md) 中的 Package 表格：

```bash
./scripts/update-readme
```

若 `git diff --quiet README.md` 显示有变更，则单独提交并推送：

```bash
git add README.md
git commit -m "docs: update README package table"
git fetch origin
git rebase origin/main
# 若 rebase 合入了远端新提交，重新生成并校验表格确保与最新基线一致
./scripts/update-readme --check || (./scripts/update-readme && git add README.md && git commit --amend --no-edit)
git push origin HEAD:main
```

### 6. `flake.lock` 更新后的白名单缓存刷新

若第 1 步提交并推送了新的 `flake.lock`（`flake_lock_updated = true`），在全部单包更新处理结束后执行一次全量白名单推送：

```bash
./scripts/push-cachix
```

- 该命令会按新 `flake.lock` 逐一构建并推送 [cachix.toml](../cachix.toml) 中的全部白名单包（第 4 步已经推送过的新版本包会直接命中本地 store 且被 Cachix 自动跳过）；
- 单个包构建或推送失败不会中断其余包，失败项如实写入最终报告即可。

### 7. 最终汇报格式

每次定时执行结束时，输出一份简洁清晰的中文报告：

```markdown
## 每日 NUR 自动更新报告 (YYYY-MM-DD)

### 已更新并推送
- `general`: update `flake.lock` (`<short-sha>`)
- `pkg-a`: `1.0.0 -> 1.1.0` (`<short-sha>`) — （若有额外修复，一句话说明）

### Cachix 缓存推送 (`honkai`)
- 已推送：`pkg-a`、`pkg-b`（若本次无推送则写“无”）
- 跳过（非白名单）：`pkg-c`
- 推送失败：（无则省略）

### 无需更新
- 共 N 个包已是最新：`pkg-b`、`pkg-c`（以及被 `skipUpdate` 跳过的包，如有）

### 跳过 / 失败
- `pkg-d`（目标 `2.0.0`）：简要说明根因、深入排查结论与人工介入建议
```

---

## 附录：新增散包如何接入自动更新

往仓库迁移新散包时，只需将包加入 [default.nix](../default.nix)，再按类型选一条通道（**不要把同一个包同时放进两条通道**）：

1. **`nvfetcher` 通道**（适合预编译二进制、AppImage、主题/字体/图标等资源包）：
   - 在 [nvfetcher.toml](../nvfetcher.toml) 新增 `[<pkg>]` 段（段名默认与 `default.nix` 里的属性名一致；多架构等需关联多个段时，在包内设置 `passthru.nvfetcherSources = [ "<pkg>-x86_64-linux" "<pkg>-aarch64-linux" ];`）；
   - 运行 `./scripts/update-pkg <pkg>` 生成 `_sources/generated.{nix,json}`；
   - 在 [default.nix](../default.nix) 传入 `source = sources.<pkg>;`，在包内使用 `inherit (source) pname version src;`。
2. **`nix-update` 通道**（适合标准 GitHub/PyPI/Cargo/Go/npm 源码包，**默认通道**）：
   - 直接按常规 nixpkgs 风格写 `pkgs/<category>/<pkg>/default.nix` 即可，无需额外配置；
   - 如需传额外参数给 `nix-update`（例如 `--use-github-releases`、`--version=branch`、`--version-regex`），在包里设置：
     ```nix
     passthru.nixUpdateArgs = [ "--use-github-releases" ];
     ```
3. **自定义脚本通道**（适合闭源软件抓官网 API、或需要同步改额外字段/Gradle `deps.json` 的包）：
   - 新建可执行文件 `pkgs/<category>/<pkg>/update.sh`（或 `update.py`），遵循统一契约：
     - `--check`：只读检查，stdout 打印单行 JSON `{"current": "...", "latest": "...", "has_update": true/false, "notes": "..."}`；
     - `--apply`（或无参数）：有更新时原地修改包文件，不执行 `git commit`。
4. **临时跳过自动更新**：
   - 在包内设置 `passthru.skipUpdate = true;` 即可。
