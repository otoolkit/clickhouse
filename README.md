# ClickHouseToolbox

[![OToolkit 官网](https://img.shields.io/badge/🌐-OToolkit%20官网-0d7a5f)](https://otoolkit.github.io/)

离线可用、可交互、可扩展的 ClickHouse 运维工具箱。

> 当前版本 **0.1.0**（骨架版）：提供统一工程底座、实例配置、基础巡检、客户端探测与 OToolkit 生态联动；领域查询与备份能力将在后续版本迭代。

> 统一官网：[OToolkit 工具箱矩阵](https://otoolkit.github.io/toolboxes/) · 人工使用：[离线使用指南](https://otoolkit.github.io/usage/) · 可选 AI：[AI 使用指南](https://otoolkit.github.io/ai-guide/) / [llms.txt](https://otoolkit.github.io/llms.txt) · 所属组织：[OToolkit](https://github.com/otoolkit)

> 离线、无 AI 也能完整使用：直接运行 `clickhousetoolbox` 进入交互菜单，`clickhousetoolbox --help` / `doctor` / `cheat` 均随包提供。

## 快速开始

    ./bin/clickhousetoolbox --help
    ./bin/clickhousetoolbox version
    ./bin/clickhousetoolbox doctor
    ./bin/clickhousetoolbox llms

    ./bin/clickhousetoolbox instance add demo --host 127.0.0.1
    ./bin/clickhousetoolbox instance use demo
    ./bin/clickhousetoolbox instance validate demo
    ./bin/clickhousetoolbox info
    ./bin/clickhousetoolbox ping

    ./bin/clickhousetoolbox health --json
    ./bin/clickhousetoolbox related --json
    ./bin/clickhousetoolbox ai commands
    ./bin/clickhousetoolbox cheat list

## 命令

| 命令 | 说明 |
|---|---|
| `version` | 打印工具箱、API 与 ShellKit 版本 |
| `doctor` | 运行环境与工具链自检 |
| `llms` | 打印离线 AI 参考（docs/llms.txt） |
| `ai [guide\|commands\|recipes]` | AI Agent 机器接口 |
| `cheat [list\|show TOPIC]` | 离线命令速查 |
| `instance` | 实例配置管理（list/path/show/add/use/current/remove/validate） |
| `info [-i NAME]` | 工具箱与实例概况（只读） |
| `ping [-i NAME]` | 实例连通性/可用性探测 |
| `health [scope] [--json]` | 基础健康巡检（退出码 1 表示有 FAIL） |
| `related [--json]` | OToolkit 生态相关工具箱与联动提示 |
| `extend` | 扩展管理（list/path/new/doc） |
| `embed` | 嵌出基础库到其他工程（to DIR / api） |
| `api` | 打印公开 API |

## 安全约定

- 当前为只读骨架：仅做实例配置、客户端探测与连通性检查。
- 客户端默认 `clickhouse-client`；查找顺序：`$OTOOLKIT_DEPS_DIR/bin` → `$HOME/deps/bin` → `CHTB_DEPS_DIR/bin` → `PATH`。
- 凭证不进入命令行参数、日志或报告；实例配置仅保存凭证文件引用，连通性探测前检查凭证文件可读性，不读取口令内容。
- `--json` 输出为单行合法 JSON；stdout 只输出数据，日志走 stderr。

## 典型使用场景

1. 新环境自检：`doctor`、`version`、`info` 快速确认工具链与客户端状态。
2. 实例纳管：`instance add` → `instance use` → `instance validate`。
3. 连通性验证：`ping -i NAME`（缺少客户端返回 3，连接失败返回 4）。
4. 生态联动：`related --json` 查看 linux/prometheus/grafana/deps 安装状态。
5. 离线与 AI：`ai commands` / `ai recipes` / `llms` / `cheat`，或直接运行 `clickhousetoolbox` 进入交互菜单。

## 实例配置

实例配置保存在 `~/.clickhousetoolbox/instances/<name>.conf`，只使用 `KEY=VALUE`，不 `source`。
示例：

    CHTB_ENGINE=clickhouse
    CHTB_ENV=production
    CHTB_HOST=10.10.20.11
    CHTB_PORT=8123
    CHTB_USER=clickhouse_monitor
    CHTB_DATABASE=default
    CHTB_CREDENTIAL_FILE=/etc/clickhousetoolbox/credentials/clickhouse
    CHTB_TLS_MODE=prefer

配置文件只保存凭证文件引用，不在命令行传明文口令。

## 工程结构

    bin/clickhousetoolbox          入口
    lib/bootstrap.sh       基础层入口（embed / use_toolbox 引用这一层）
    lib/clickhouse.sh      领域 API（clickhouse_* 与客户端探测）
    lib/registry.sh        命令元数据（chtb_cmd）
    lib/app.sh             应用装配层
    lib/interactive.sh     交互菜单 + REPL
    commands/*.sh          子命令（文件末尾 chtb_cmd 注册）
    ext/                   扩展
    docs/llms.txt          离线 AI 参考
    tests/                 测试
    vendor/shellkit/       ShellKit 1.15.0 副本

## 命名约定

- 仓库 / CLI: `clickhousetoolbox`
- 产品名: `ClickHouseToolbox`
- 工程变量前缀: `CHTB_*`；命令注册: `chtb_cmd`；领域 API: `clickhouse_*`
- 数据目录: `~/.clickhousetoolbox/`；日志: `~/.local/share/clickhousetoolbox/logs`

## 开发

    make test        # 全部测试
    make lint        # shellcheck（装了才跑）
    make fmt         # shfmt 只检查不改
    make version     # 打印版本
    make completion  # 输出 bash 补全脚本

贡献前请先读 `AGENTS.md`。
