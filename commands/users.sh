#!/usr/bin/env bash
#
# users 子命令：查看用户、角色与存储后端（不读取认证/口令字段，只读）。

cmd_users() {
  local __inst="" __json=0 __out=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  clickhouse_instance_load "$__inst" || return $?
  __out=$(clickhouse_query "SELECT 'user' AS kind, name, storage FROM system.users UNION ALL SELECT 'role' AS kind, name, storage FROM system.roles ORDER BY kind, name") || return $?
  if [ "$__json" = "1" ]; then
    printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json kind name storage
  else
    printf 'KIND\tNAME\tSTORAGE\n'
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd users "查看用户、角色与存储后端（不读取认证字段，只读）" "users [-i INSTANCE] [--json]" \
  --group "安全审计" --risk low
