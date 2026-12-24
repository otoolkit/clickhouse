#!/usr/bin/env bash
#
# cheat 子命令：离线命令速查。动作：list（默认）| show TOPIC

cmd_cheat() {
  local __action=""
  cli_opt_init
  cli_opts "$@" || return $?
  __action=${SK_OPTS_LEFT[0]:-list}
  case "$__action" in
    list) cheat_list ;;
    show)
      if [ -z "${SK_OPTS_LEFT[1]:-}" ]; then
        log_error "用法: clickhousetoolbox cheat show <topic>"
        return "$SK_USAGE"
      fi
      cheat_show "${SK_OPTS_LEFT[1]}"
      ;;
    *)
      clickhouse_suggest_action "$__action" list show
      return "$SK_USAGE"
      ;;
  esac
  return $?
}

cheat_list() {
  cat <<'EOF'
query       clickhouse-client 常用查询
system      系统表与运行状态诊断
ops         工具箱只读巡检命令
backup      服务端备份与恢复演练
related     OToolkit 生态联动
EOF
  return 0
}

cheat_show() {
  local __topic=${1:-}
  case "$__topic" in
    query)
      cat <<'EOF'
clickhouse-client --host 127.0.0.1 --port 8123 --query "SELECT 1"
clickhouse-client --host 127.0.0.1 --port 8123 --query "SELECT version()"
SHOW DATABASES
SHOW TABLES FROM default
SELECT count() FROM system.tables
EOF
      ;;
    system)
      cat <<'EOF'
clickhousetoolbox status --json
clickhousetoolbox processes --json
clickhousetoolbox queries --since 3600 --json
clickhousetoolbox merges --json
clickhousetoolbox mutations --json
clickhousetoolbox parts analytics --json
clickhousetoolbox replicas --json
clickhousetoolbox disks --json
clickhousetoolbox storage analytics --json
clickhousetoolbox sync --json
clickhousetoolbox slowqueries --min-ms 1000 --json
clickhousetoolbox cluster --json
clickhousetoolbox settings max_threads --json
clickhousetoolbox quotas --json
EOF
      ;;
    ops)
      cat <<'EOF'
clickhousetoolbox info
clickhousetoolbox instance list
clickhousetoolbox ping -i demo
clickhousetoolbox health --json
clickhousetoolbox databases --json
clickhousetoolbox tables analytics --json
clickhousetoolbox storage analytics --json
clickhousetoolbox users --json
clickhousetoolbox related --json
EOF
      ;;
    backup)
      cat <<'EOF'
clickhousetoolbox backup create --disk backups --name nightly
clickhousetoolbox backup list
clickhousetoolbox backup verify DIR
clickhousetoolbox restore DIR --apply --yes
EOF
      ;;
    related)
      cat <<'EOF'
clickhousetoolbox related --json
clickhousetoolbox related
EOF
      ;;
    *)
      clickhouse_suggest_action "$__topic" query system ops backup related
      return "$SK_USAGE"
      ;;
  esac
  return 0
}

chtb_cmd cheat "离线命令速查" "cheat [list|show TOPIC]" \
  --group "收集与工具" --risk low
