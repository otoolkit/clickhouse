#!/usr/bin/env bash
#
# sync 子命令：查看表副本同步详情（队列、延迟、future parts 与只读状态，只读）。

cmd_sync() {
  local __inst="" __json=0 __out=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  clickhouse_instance_load "$__inst" || return $?
  __out=$(clickhouse_query "SELECT database, table, replica_name, is_readonly, is_session_expired, queue_size, round(absolute_delay, 2), round(relative_delay, 2), future_parts, parts_to_check, active_replicas, total_replicas FROM system.replicas ORDER BY queue_size DESC, absolute_delay DESC") || return $?
  if [ "$__json" = "1" ]; then
    printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json database table replica_name is_readonly is_session_expired queue_size absolute_delay relative_delay future_parts parts_to_check active_replicas total_replicas
  else
    printf 'DATABASE\tTABLE\tREPLICA\tIS_READONLY\tSESSION_EXPIRED\tQUEUE_SIZE\tABS_DELAY\tREL_DELAY\tFUTURE_PARTS\tPARTS_TO_CHECK\tACTIVE_REPLICAS\tTOTAL_REPLICAS\n'
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd sync "查看表副本同步详情（队列/延迟/只读状态，只读）" "sync [-i INSTANCE] [--json]" \
  --group "巡检与诊断" --risk low
