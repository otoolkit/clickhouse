#!/usr/bin/env bash
#
# processes 子命令：查看正在执行的查询（只读；默认不输出 SQL，--full 脱敏展示）。

cmd_processes() {
  local __inst="" __json=0 __limit=20 __full=0 __sql="" __out=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __limit --limit 1
  cli_opt __full --full
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  clickhouse_instance_load "$__inst" || return $?
  clickhouse_is_number "$__limit" || { log_error "limit 必须为非负整数: $__limit"; return "$SK_USAGE"; }
  if [ "$__full" = "1" ]; then
    __sql="SELECT query_id, user, round(elapsed, 2), memory_usage, substring(query, 1, 160) FROM system.processes ORDER BY elapsed DESC LIMIT $__limit"
  else
    __sql="SELECT query_id, user, round(elapsed, 2), memory_usage FROM system.processes ORDER BY elapsed DESC LIMIT $__limit"
  fi
  __out=$(clickhouse_query "$__sql") || return $?
  if [ "$__full" = "1" ]; then __out=$(printf '%s\n' "$__out" | clickhouse_redact_text); fi
  if [ "$__json" = "1" ]; then
    if [ "$__full" = "1" ]; then
      printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json query_id user seconds memory_bytes query
    else
      printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json query_id user seconds memory_bytes
    fi
  else
    if [ "$__full" = "1" ]; then
      printf 'QUERY_ID\tUSER\tSECONDS\tMEMORY_BYTES\tQUERY\n'
    else
      printf 'QUERY_ID\tUSER\tSECONDS\tMEMORY_BYTES\n'
    fi
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd processes "查看正在执行的查询（只读；--full 脱敏展示 SQL）" "processes [--limit N] [--full] [-i INSTANCE] [--json]" \
  --group "巡检与诊断" --risk low
