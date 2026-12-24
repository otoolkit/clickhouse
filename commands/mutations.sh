#!/usr/bin/env bash
#
# mutations 子命令：查看未完成 mutation（只读；--full 脱敏展示命令与失败原因）。

cmd_mutations() {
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
    __sql="SELECT database, table, mutation_id, create_time, parts_to_do, is_done, latest_failed_part, command, latest_fail_reason FROM system.mutations WHERE is_done = 0 ORDER BY create_time DESC LIMIT $__limit"
  else
    __sql="SELECT database, table, mutation_id, create_time, parts_to_do, is_done, latest_failed_part FROM system.mutations WHERE is_done = 0 ORDER BY create_time DESC LIMIT $__limit"
  fi
  __out=$(clickhouse_query "$__sql") || return $?
  if [ "$__full" = "1" ]; then __out=$(printf '%s\n' "$__out" | clickhouse_redact_text); fi
  if [ "$__json" = "1" ]; then
    if [ "$__full" = "1" ]; then
      printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json database table mutation_id create_time parts_to_do is_done latest_failed_part command fail_reason
    else
      printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json database table mutation_id create_time parts_to_do is_done latest_failed_part
    fi
  else
    if [ "$__full" = "1" ]; then
      printf 'DATABASE\tTABLE\tMUTATION_ID\tCREATE_TIME\tPARTS_TO_DO\tIS_DONE\tLATEST_FAILED_PART\tCOMMAND\tFAIL_REASON\n'
    else
      printf 'DATABASE\tTABLE\tMUTATION_ID\tCREATE_TIME\tPARTS_TO_DO\tIS_DONE\tLATEST_FAILED_PART\n'
    fi
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd mutations "查看未完成 mutation（只读；--full 脱敏展示命令与失败原因）" "mutations [--limit N] [--full] [-i INSTANCE] [--json]" \
  --group "巡检与诊断" --risk low
