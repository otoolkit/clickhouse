#!/usr/bin/env bash
#
# databases 子命令：列出数据库、表数量、行数与磁盘占用（只读）。

cmd_databases() {
  local __inst="" __json=0 __out=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  clickhouse_instance_load "$__inst" || return $?
  __out=$(clickhouse_query "SELECT d.name AS name, count(t.name) AS tables, sum(ifNull(t.total_rows, 0)) AS rows, sum(ifNull(t.total_bytes, 0)) AS bytes FROM system.databases d LEFT JOIN system.tables t ON t.database = d.name GROUP BY d.name ORDER BY bytes DESC") || return $?
  if [ "$__json" = "1" ]; then
    printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json name tables rows bytes
  else
    printf 'NAME\tTABLES\tROWS\tBYTES\n'
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd databases "列出数据库、表数量、行数与磁盘占用（只读）" "databases [-i INSTANCE] [--json]" \
  --group "巡检与诊断" --risk low
