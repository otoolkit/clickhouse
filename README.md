# ClickHouseToolbox

[![OToolkit 官网](https://img.shields.io/badge/🌐-OToolkit%20官网-0d7a5f)](https://otoolkit.github.io/)

离线可用、可交互、可扩展的 ClickHouse 运维工具箱。

> 当前版本 **0.5.2**（备份恢复与审计版）：在 0.5.0 基础上补齐单命令 `help <cmd>` / `<cmd> --help` 交互。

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

    ./bin/clickhousetoolbox status --json
    ./bin/clickhousetoolbox databases --json
    ./bin/clickhousetoolbox tables analytics --json
    ./bin/clickhousetoolbox processes --json
    ./bin/clickhousetoolbox queries --since 3600 --json
    ./bin/clickhousetoolbox merges --json
    ./bin/clickhousetoolbox mutations --json
    ./bin/clickhousetoolbox parts analytics --json
    ./bin/clickhousetoolbox replicas --json
    ./bin/clickhousetoolbox disks --json
    ./bin/clickhousetoolbox users --json
    ./bin/clickhousetoolbox storage analytics --json
    ./bin/clickhousetoolbox sync --json
    ./bin/clickhousetoolbox slowqueries --min-ms 1000 --json
    ./bin/clickhousetoolbox cluster --json
    ./bin/clickhousetoolbox settings max_threads --json
    ./bin/clickhousetoolbox quotas --json
    ./bin/clickhousetoolbox backup create --disk backups --name nightly
    ./bin/clickhousetoolbox backup verify DIR
    ./bin/clickhousetoolbox restore DIR --apply --yes
    ./bin/clickhousetoolbox help backup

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
| `status [-i NAME] [--json]` | 实例基础状态（版本、运行时长、活动查询与副本数） |
| `databases [-i NAME] [--json]` | 列出数据库、表数量、行数与磁盘占用 |
| `tables [DB] [--limit N] [--json]` | 列出表、引擎、行数与大小 |
| `storage [DB] [--limit N] [--json]` | 按表汇总磁盘占用、未压缩大小、压缩比与 part 数 |
| `cluster [-i NAME] [--json]` | 查看集群拓扑与节点错误计数 |
| `processes [--limit N] [--full] [--json]` | 查看运行中查询（--full 脱敏展示 SQL） |
| `queries [--limit N] [--since SEC] [--full] [--json]` | 查看 query_log（--full 脱敏展示 SQL） |
| `slowqueries [--min-ms N] [--since SEC] [--limit N] [--full] [--json]` | 按耗时筛选 query_log 慢查询（--full 脱敏） |
| `merges [-i NAME] [--json]` | 查看正在执行的 merge |
| `mutations [--limit N] [--full] [--json]` | 查看未完成 mutation（--full 脱敏命令与失败原因） |
| `parts [DB] [--limit N] [--json]` | 按表汇总活跃 part 数量、行数与磁盘占用 |
| `replicas [-i NAME] [--json]` | 查看 ReplicatedMergeTree 副本同步状态 |
| `sync [-i NAME] [--json]` | 查看表副本同步队列、延迟、future parts 与只读状态 |
| `settings [PATTERN] [--limit N] [--json]` | 查看配置项与说明（模式过滤） |
| `quotas [-i NAME] [--json]` | 查看配额定义与适用对象 |
| `disks [-i NAME] [--json]` | 查看 ClickHouse 磁盘空间使用情况 |
| `users [-i NAME] [--json]` | 查看用户、角色与存储后端（不读取认证字段） |
| `backup [create\|list\|verify DIR] [--disk NAME] [--name NAME]` | 服务端 Disk 备份（manifest 记录 disk/name） |
| `restore BACKUP_DIR [--apply --yes]` | 服务端恢复演练/落盘（生产需 --confirm-production NAME） |
| `related [--json]` | OToolkit 生态相关工具箱与联动提示 |
| `extend` | 扩展管理（list/path/new/doc） |
| `embed` | 嵌出基础库到其他工程（to DIR / api） |
| `api` | 打印公开 API |

## 安全约定

- 当前版本领域能力以只读查询为主，备份/恢复需显式参数与生产确认；连接通过客户端，超时由 `CHTB_QUERY_TIMEOUT` 控制。
- 客户端默认 `clickhouse-client`；查找顺序：`$OTOOLKIT_DEPS_DIR/bin` → `$HOME/deps/bin` → `CHTB_DEPS_DIR/bin` → `PATH`。
- 凭证不进入命令行参数、日志或报告；实例配置仅保存凭证文件引用，执行前检查凭证文件可读性。凭证文件首行（忽略空行/注释）作为密码，通过 600 临时 XML 配置传给 `clickhouse-client`，命令结束即删除。
- 库名做字符校验；`processes` / `queries` / `slowqueries` / `mutations` 默认不输出 SQL/命令，`--full` 输出前脱敏 password/token/secret。
- 备份依赖服务端已配置 Disk（`CHTB_BACKUP_DISK`，默认 `backups`），manifest 记录 database/disk/name；恢复默认演练，生产实例需 `--confirm-production`。
- `--json` 输出为单行合法 JSON；stdout 只输出数据，日志走 stderr。

## 典型使用场景

1. 实例体检：`status --json` + `disks --json` + `replicas --json` + `sync --json` + `cluster --json` 了解版本、活动查询、磁盘、副本延迟、同步详情与集群拓扑。
2. 容量盘点：`databases --json`、`tables analytics --json` 与 `storage analytics --json` 定位大库、大表、压缩比与 part 占用。
3. 慢查询与运行查询：`processes --full --json`、`queries --since 3600 --full --json` 与 `slowqueries --min-ms 1000 --full --json` 脱敏查看 SQL。
4. 合并/变更/part：`merges --json`、`mutations --full --json`、`parts analytics --json`。
5. 安全与配置审计：`users --json` 查看用户、角色与存储后端，`settings max_threads --json` 查看配置，`quotas --json` 查看配额定义。
6. 备份恢复：`backup create --disk backups --name nightly` → `backup verify DIR` → `restore DIR --apply --yes`（生产实例需 `--confirm-production`）。
7. 离线与 AI：`ai commands` / `ai recipes` / `llms` / `cheat`，或直接运行 `clickhousetoolbox` 进入交互菜单。

## 实例配置

实例配置保存在 `~/.clickhousetoolbox/instances/<name>.conf`，只使用 `KEY=VALUE`，不 `source`。
示例：

    CHTB_ENGINE=clickhouse
    CHTB_ENV=production
    CHTB_HOST=10.10.20.11
    CHTB_PORT=9000
    CHTB_USER=clickhouse_monitor
    CHTB_DATABASE=analytics
    CHTB_CREDENTIAL_FILE=/etc/clickhousetoolbox/credentials/clickhouse
    CHTB_TLS_MODE=prefer

配置文件只保存凭证文件引用，不在命令行传明文口令。

`CHTB_PORT` 默认 **9000**（`clickhouse-client` 原生协议端口）；8123 是 HTTP 接口端口，不能用于 `clickhouse-client`。需要 HTTP 查询时请显式确认客户端协议。

## 工程结构

    bin/clickhousetoolbox          入口
    lib/bootstrap.sh       基础层入口（embed / use_toolbox 引用这一层）
    lib/clickhouse.sh      领域 API（clickhouse_* 与客户端探测）
    lib/clickhouse_query.sh 领域查询辅助层（clickhouse-client 执行/TSV→JSON/脱敏）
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
