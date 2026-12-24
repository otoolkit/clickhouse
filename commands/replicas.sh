#!/usr/bin/env bash
#
# replicas 子命令：查看 ReplicatedMergeTree 副本同步状态（只读）。

cmd_replicas() {
  local __inst="" __json=0 __out=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  clickhouse_instance_load "$__inst" || return $?
  __out=$(clickhouse_query "SELECT database, table, is_readonly, queue_size, round(absolute_delay, 2), active_replicas, total_replicas FROM system.replicas ORDER BY queue_size DESC, absolute_delay DESC") || return $?
  if [ "$__json" = "1" ]; then
    printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json database table is_readonly queue_size absolute_delay active_replicas total_replicas
  else
    printf 'DATABASE\tTABLE\tIS_READONLY\tQUEUE_SIZE\tABSOLUTE_DELAY\tACTIVE_REPLICAS\tTOTAL_REPLICAS\n'
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd replicas "查看 ReplicatedMergeTree 副本同步状态（只读）" "replicas [-i INSTANCE] [--json]" \
  --group "巡检与诊断" --risk low
