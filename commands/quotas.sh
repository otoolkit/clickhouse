#!/usr/bin/env bash
#
# quotas 子命令：查看配额定义与适用对象（只读，不读取密钥）。

cmd_quotas() {
  local __inst="" __json=0 __out=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  clickhouse_instance_load "$__inst" || return $?
  __out=$(clickhouse_query "SELECT name, storage, apply_to_all, durations FROM system.quotas ORDER BY name") || return $?
  if [ "$__json" = "1" ]; then
    printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json name storage apply_to_all durations
  else
    printf 'NAME\tSTORAGE\tAPPLY_TO_ALL\tDURATIONS\n'
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd quotas "查看配额定义与适用对象（只读）" "quotas [-i INSTANCE] [--json]" \
  --group "安全审计" --risk low
