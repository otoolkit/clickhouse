#!/usr/bin/env bash
#
# queries 子命令：查看 query_log 最近查询（只读；默认不输出 SQL，--full 脱敏展示）。

cmd_queries() {
  local __inst="" __json=0 __limit=20 __since=3600 __full=0 __sql="" __out=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __limit --limit 1
  cli_opt __since --since 1
  cli_opt __full --full
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  clickhouse_instance_load "$__inst" || return $?
  clickhouse_is_number "$__limit" || { log_error "limit 必须为非负整数: $__limit"; return "$SK_USAGE"; }
  clickhouse_is_number "$__since" || { log_error "since 必须为非负整数（秒）: $__since"; return "$SK_USAGE"; }
  if [ "$__full" = "1" ]; then
    __sql="SELECT event_time, type, query_duration_ms, read_rows, memory_usage, substring(query, 1, 160) FROM system.query_log WHERE event_time >= now() - INTERVAL $__since SECOND AND type IN ('QueryFinish', 'ExceptionWhileProcessing') ORDER BY event_time DESC LIMIT $__limit"
  else
    __sql="SELECT event_time, type, query_duration_ms, read_rows, memory_usage FROM system.query_log WHERE event_time >= now() - INTERVAL $__since SECOND AND type IN ('QueryFinish', 'ExceptionWhileProcessing') ORDER BY event_time DESC LIMIT $__limit"
  fi
  __out=$(clickhouse_query "$__sql") || return $?
  if [ "$__full" = "1" ]; then __out=$(printf '%s\n' "$__out" | clickhouse_redact_text); fi
  if [ "$__json" = "1" ]; then
    if [ "$__full" = "1" ]; then
      printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json event_time type duration_ms read_rows memory_bytes query
    else
      printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json event_time type duration_ms read_rows memory_bytes
    fi
  else
    if [ "$__full" = "1" ]; then
      printf 'EVENT_TIME\tTYPE\tDURATION_MS\tREAD_ROWS\tMEMORY_BYTES\tQUERY\n'
    else
      printf 'EVENT_TIME\tTYPE\tDURATION_MS\tREAD_ROWS\tMEMORY_BYTES\n'
    fi
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd queries "查看 query_log 最近查询（只读；--full 脱敏展示 SQL）" "queries [--limit N] [--since SEC] [--full] [-i INSTANCE] [--json]" \
  --group "巡检与诊断" --risk low
