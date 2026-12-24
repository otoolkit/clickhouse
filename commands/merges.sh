#!/usr/bin/env bash
#
# merges 子命令：查看正在执行的 merge（只读）。

cmd_merges() {
  local __inst="" __json=0 __out=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  clickhouse_instance_load "$__inst" || return $?
  __out=$(clickhouse_query "SELECT database, table, round(elapsed, 2), round(progress, 3), num_parts, result_part_name, is_mutation FROM system.merges ORDER BY elapsed DESC") || return $?
  if [ "$__json" = "1" ]; then
    printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json database table elapsed_seconds progress num_parts result_part is_mutation
  else
    printf 'DATABASE\tTABLE\tELAPSED_SECONDS\tPROGRESS\tNUM_PARTS\tRESULT_PART\tIS_MUTATION\n'
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd merges "查看正在执行的 merge（只读）" "merges [-i INSTANCE] [--json]" \
  --group "巡检与诊断" --risk low
