#!/usr/bin/env bash
#
# parts 子命令：按表汇总活跃 part 数量、行数与磁盘占用（只读）。

cmd_parts() {
  local __inst="" __json=0 __limit=20 __db="" __where="" __out=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __limit --limit 1
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  clickhouse_instance_load "$__inst" || return $?
  __db=${SK_OPTS_LEFT[0]:-}
  if [ -n "$__db" ]; then
    clickhouse_identifier_ok "$__db" || { log_error "库名非法: $__db"; return "$SK_USAGE"; }
    __where="database = '$__db'"
  else
    __where="database = currentDatabase()"
  fi
  clickhouse_is_number "$__limit" || { log_error "limit 必须为非负整数: $__limit"; return "$SK_USAGE"; }
  __out=$(clickhouse_query "SELECT database, table, count(), sum(rows), sum(bytes_on_disk) FROM system.parts WHERE active = 1 AND $__where GROUP BY database, table ORDER BY sum(bytes_on_disk) DESC LIMIT $__limit") || return $?
  if [ "$__json" = "1" ]; then
    printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json database table active_parts rows bytes
  else
    printf 'DATABASE\tTABLE\tACTIVE_PARTS\tROWS\tBYTES\n'
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd parts "按表汇总活跃 part 数量、行数与磁盘占用（只读）" "parts [DB] [--limit N] [-i INSTANCE] [--json]" \
  --group "巡检与诊断" --risk low
