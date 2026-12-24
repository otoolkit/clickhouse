#!/usr/bin/env bash
#
# storage 子命令：按表汇总磁盘占用、未压缩大小、压缩比与 part 数（只读）。

cmd_storage() {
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
  __out=$(clickhouse_query "SELECT database, table, sum(bytes_on_disk), sum(data_uncompressed_bytes), round(if(sum(bytes_on_disk) = 0, 0, sum(data_uncompressed_bytes) / sum(bytes_on_disk)), 2), sum(rows), count() FROM system.parts WHERE active = 1 AND $__where GROUP BY database, table ORDER BY sum(bytes_on_disk) DESC LIMIT $__limit") || return $?
  if [ "$__json" = "1" ]; then
    printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json database table disk_bytes uncompressed_bytes compression_ratio rows parts
  else
    printf 'DATABASE\tTABLE\tDISK_BYTES\tUNCOMPRESSED_BYTES\tCOMPRESSION_RATIO\tROWS\tPARTS\n'
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd storage "按表汇总磁盘占用、压缩比与 part 数（只读）" "storage [DB] [--limit N] [-i INSTANCE] [--json]" \
  --group "巡检与诊断" --risk low
