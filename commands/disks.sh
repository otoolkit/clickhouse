#!/usr/bin/env bash
#
# disks 子命令：查看 ClickHouse 磁盘空间使用情况（只读）。

cmd_disks() {
  local __inst="" __json=0 __out=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  clickhouse_instance_load "$__inst" || return $?
  __out=$(clickhouse_query "SELECT name, path, free_space, total_space, round(if(total_space = 0, 0, 100 * (total_space - free_space) / total_space), 2) FROM system.disks ORDER BY name") || return $?
  if [ "$__json" = "1" ]; then
    printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json name path free_bytes total_bytes used_percent
  else
    printf 'NAME\tPATH\tFREE_BYTES\tTOTAL_BYTES\tUSED_PERCENT\n'
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd disks "查看 ClickHouse 磁盘空间使用情况（只读）" "disks [-i INSTANCE] [--json]" \
  --group "巡检与诊断" --risk low
