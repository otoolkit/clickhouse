#!/usr/bin/env bash
#
# embed 子命令 —— 把 ClickHouseToolbox 作为基础库嵌进别的工程。
#
# 嵌进去之后，对方只要一行 source 就能用上全部基础能力：
#
#     . vendor/clickhousetoolbox/lib/bootstrap.sh
#     clickhouse_need_tools tar || exit $?
#     clickhouse_check_begin "巡检"; clickhouse_check_ok "ok"; clickhouse_check_end
#
# 拷过去的东西：lib/（bootstrap + find_shellkit + linux + registry）+ VERSION + API.md。
# shellkit 落共享槽 DEST/vendor/shellkit（嵌 N 个 toolbox 也只留一份，查找链
# 从 DEST/vendor/<toolbox> 天然命中）；没有自带也能嵌 —— 查找链会从组装根 /
# SHELLKIT_DIR / 系统安装找到共用的 shellkit。
# 不拷 commands/、tests/、ext/ —— 那是「应用」层，对方自己长。

cmd_embed() {
  local __to="" __force="" __action=""
  cli_opt_init
  cli_opt __to --to -t 1
  cli_opt __force --force -f
  cli_opts "$@" || return $?

  __action=${SK_OPTS_LEFT[0]:-to}

  case "$__action" in
    to)
      if [ -z "$__to" ]; then
        __to=${SK_OPTS_LEFT[1]:-}
      fi
      embed_to "$__to" "$__force" || return $?
      ;;
    api | doc)
      embed_api_doc || return $?
      ;;
    *)
      clickhouse_suggest_action "${__action}" to api
      return "$SK_USAGE"
      ;;
  esac
  return 0
}

# embed_to DEST [FORCE] —— 落盘到 DEST/vendor/clickhousetoolbox
embed_to() {
  local __dest=${1:-} __force=${2:-} __target="" __src="" __f="" __shared=""
  if [ -z "$__dest" ]; then
    log_error "用法: clickhousetoolbox embed to <目标工程目录>"
    return "$SK_USAGE"
  fi
  if [ ! -d "$__dest" ]; then
    log_error "目标不是目录: $__dest"
    return "$SK_PRECOND"
  fi

  __target="$__dest/vendor/clickhousetoolbox"
  if [ -d "$__target" ] && [ -z "$__force" ]; then
    log_error "目标已存在: ${__target}（加 --force 覆盖）"
    return "$SK_PRECOND"
  fi

  fs_ensure_dir "$__target" 755 || return "$SK_ERR"

  # 1. 基础层源码
  fs_ensure_dir "$__target/lib" 755 || return "$SK_ERR"
  for __f in bootstrap.sh find_shellkit.sh clickhouse.sh clickhouse_query.sh registry.sh; do
    __src="$CHTB_HOME/lib/$__f"
    if [ ! -f "$__src" ]; then
      log_error "缺源文件: $__src"
      return "$SK_PRECOND"
    fi
    fs_atomic_copy "$__src" "$__target/lib/$__f" || return "$SK_ERR"
    log_debug "copied lib/$__f"
  done

  # 2. shellkit 依赖 —— 落共享槽 DEST/vendor/shellkit：嵌 N 个 toolbox 也只留一份，
  #    DEST/vendor/<toolbox> 靠查找链（../vendor/shellkit）天然命中。
  #    已有就跳过（--force 刷新）；老布局「target 自带 vendor」的残留顺手清掉。
  if [ -d "$__target/vendor" ]; then
    run --no-die rm -rf "$__target/vendor" || true
  fi
  __shared="$__dest/vendor/shellkit"
  if [ -d "$__shared" ] && [ -z "$__force" ]; then
    log_info "共享槽已有 shellkit，跳过: ${__shared}（--force 可刷新）"
  elif [ -d "$CHTB_HOME/vendor/shellkit" ]; then
    if [ -d "$__shared" ]; then
      run --no-die rm -rf "$__shared" || true
    fi
    fs_ensure_dir "$__dest/vendor" 755 || return "$SK_ERR"
    run --no-die cp -R "$CHTB_HOME/vendor/shellkit" "$__shared" || return "$SK_ERR"
    log_ok "shellkit 已落共享槽: $__shared"
  else
    log_warn "本工程未自带 vendor/shellkit，嵌出的副本靠查找链用共享 shellkit"
  fi

  # 3. 版本与 API 文档
  if [ -f "$CHTB_HOME/VERSION" ]; then
    fs_atomic_copy "$CHTB_HOME/VERSION" "$__target/VERSION" || true
  fi
  embed_api_doc >"$__target/API.md" 2>/dev/null || true

  # 4. 一行接入示例
  fs_atomic_write "$__target/README.embed.md" "ClickHouseToolbox 基础库（API v${CHTB_API_VERSION}）

接入一行：

    . \"\$(dirname \"\$0\")/vendor/clickhousetoolbox/lib/bootstrap.sh\"

之后可用 clickhouse_* / chtb_* 与 shellkit 的 log_* conf_* fs_* run …
完整 API 见 API.md；交互/命令层没拷过来，只装能力。
shellkit 在 ../shellkit 共享槽（vendor/shellkit）：多个 toolbox 嵌进来只留一份。
要借别的 toolbox 的能力（如 k8s_*），用 use_toolbox（见 API.md「组合复用」）。

升级：在有网机器上更新 ClickHouseToolbox 后重新执行
    clickhousetoolbox embed to <你的工程> --force
（--force 连共享槽的 shellkit 一起刷新）
" 644 || true

  log_ok "已嵌入: $__target"
  printf '%s\n' "$__target"
  printf '%s\n' "接入: . \"\$PWD/vendor/clickhousetoolbox/lib/bootstrap.sh\"" >&2
  return 0
}

# embed_api_doc —— 把公开 API 打出来（供 API.md 与 `embed api` 用）
embed_api_doc() {
  cat <<EOF
# ClickHouseToolbox 公开 API

API 版本: ${CHTB_API_VERSION}
入口: \`lib/bootstrap.sh\`（只 source 这一个文件）

    . /path/to/clickhousetoolbox/lib/bootstrap.sh

## 组合复用（借别的 toolbox 的能力）

    use_toolbox <NAME> [BASE_DIR]   # source 它的 lib/bootstrap.sh，API 即可用

解析: ../<NAME> → vendor/<NAME> → ~/.local/share/<NAME> → /usr/local/share/<NAME>。
shellkit 只用调用方已加载的那一份，目标自带的 vendor/shellkit 不会被引用。

## 稳定性约定

- \`clickhouse_*\` / \`chtb_*\` 公开函数名与退出码语义视为稳定，破坏性改动会升 API_VERSION。
- \`log_*\` \`conf_*\` \`fs_*\` \`run\` \`retry\` \`lock_*\` \`ask_*\` 来自 shellkit，按 shellkit 的兼容性政策走。
- 带 \`_\` 前缀的（\`_chtb_*\` \`_sk_*\`）是内部实现，不承诺兼容。

## 命令注册（扩展用）

| 函数 | 说明 | 退出码 |
|---|---|---|
| \`chtb_cmd NAME DESC [USAGE] [--group G] [--requires T1,T2] [--risk R] [--handler FN]\` | 注册命令（进 CLI 分发表 + 元数据表） | 0 / 2 |
| \`chtb_cmd_get NAME FIELD\` | 读元数据：name/desc/usage/group/requires/risk/handler/origin | 0 / 2 / 3 |
| \`chtb_cmd_list [GROUP]\` | 列命令名 | 0 |
| \`chtb_group_list\` | 按显示顺序列分组 | 0 |
| \`chtb_group_has GROUP\` | 分组下有没有命令 | 0 / 1 |
| \`chtb_cmd_ready NAME\` | 依赖工具齐不齐 | 0 / 2 / 3 |

## ClickHouse 领域

| 函数 | 说明 |
|---|---|
| \`clickhouse_conf KEY [DEFAULT]\` | 取配置并 trim（显式 > 环境 > config > 默认） |
| \`clickhouse_need_tools TOOL...\` | 缺工具返回 3 |
| \`clickhouse_os\` | linux \\| darwin \\| other |
| \`clickhouse_distro\` | 发行版标识（读 /etc/os-release） |
| \`clickhouse_svc_manager\` | systemd \\| launchd \\| none |
| \`clickhouse_is_root\` | 是否 root（0=是） |
| \`clickhouse_ts\` | 时间戳（备份目录名用） |
| \`clickhouse_backup_root OUTVAR\` | 备份根目录 |
| \`clickhouse_collect_root OUTVAR\` | 收集产物根目录 |
| \`clickhouse_new_backup_dir OUTVAR [TAG]\` | 新建备份目录并回填路径 |
| \`clickhouse_check_begin TITLE\` | 开一轮巡检记账 |
| \`clickhouse_check_ok/_warn/_fail/_skip TEXT\` | 记一条并打印到 stdout |
| \`clickhouse_check_end\` | 打印汇总；有 FAIL 返回 1 |
| \`clickhouse_check_summary_json\` | 单行 JSON 汇总 |
| \`clickhouse_json_escape STR\` | JSON 字符串转义 |
| \`clickhouse_count_lines\` | stdin 行数 |
| \`clickhouse_is_number V\` | 十进制数字判断 |
| \`clickhouse_tool_version CMD\` | 工具版本号（各家参数不一致，逐个试） |
| \`clickhouse_human_size BYTES\` | 人类可读大小 |
| \`clickhouse_percent_used MOUNT\` | 磁盘已用百分比 |
| \`clickhouse_load_avg OUTVAR\` | 1/5/15 分钟负载 |
| \`clickhouse_which TOOL\` | 按 deps 顺序查找客户端 |
| \`clickhouse_client_bin\` | 当前客户端路径/名称 |
| \`clickhouse_instance_load [NAME]\` | 装载实例到 CHTB_I_* |
| \`clickhouse_query SQL\` | 通过客户端执行只读 SQL |
| \`clickhouse_redact_text\` | 脱敏口令/Token/密钥 |
| \`clickhouse_tsv_lines_to_json HEADER...\` | TSV 转 JSON 数组 |

## 退出码（全工具箱统一）

| 码 | 宏 | 含义 |
|---|---|---|
| 0 | \`SK_OK\` | 成功 |
| 1 | \`SK_ERR\` | 一般错误（巡检命令：有 FAIL） |
| 2 | \`SK_USAGE\` | 用法错 |
| 3 | \`SK_PRECOND\` | 前置不满足（缺工具/不可达/目录不存在） |
| 4 | \`SK_NET\` | 网络失败 |
| 5 | \`SK_VERIFY\` | 校验失败 |

## 环境变量

| 变量 | 作用 |
|---|---|
| \`CHTB_HOME\` | 工具箱根目录（嵌入时由装配方设置） |
| \`CHTB_EXT_DIR\` | 额外的扩展目录 |
| \`CHTB_API_VERSION\` | 公开 API 版本（只读） |
| \`APP_CONF\` | 配置文件路径（默认 \$CHTB_HOME/config） |
EOF
  return 0
}

chtb_cmd embed "嵌出基础库到别的工程（to DIR | api）" "embed [to <DIR>|api] [--force]" \
  --group "扩展与基础" --risk low
