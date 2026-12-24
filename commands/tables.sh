#!/usr/bin/env bash
#
# tables 子命令：列出库中的表、引擎、行数与大小（只读）。

cmd_tables() {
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
  __out=$(clickhouse_query "SELECT database, name, engine, ifNull(total_rows, 0), ifNull(total_bytes, 0) FROM system.tables WHERE $__where ORDER BY ifNull(total_bytes, 0) DESC, name LIMIT $__limit") || return $?
  if [ "$__json" = "1" ]; then
    printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json database name engine rows bytes
  else
    printf 'DATABASE\tNAME\tENGINE\tROWS\tBYTES\n'
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd tables "列出表与近似行数/大小（只读）" "tables [DB] [--limit N] [-i INSTANCE] [--json]" \
  --group "巡检与诊断" --risk low
