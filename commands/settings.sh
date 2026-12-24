#!/usr/bin/env bash
#
# settings 子命令：查看会话/服务端配置项（只读，名称模式过滤）。

cmd_settings() {
  local __inst="" __json=0 __limit=100 __pat="" __out=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __limit --limit 1
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  clickhouse_instance_load "$__inst" || return $?
  __pat=${SK_OPTS_LEFT[0]:-%}
  case "$__pat" in *[!A-Za-z0-9_.%-]*) log_error "配置名模式非法: $__pat"; return "$SK_USAGE" ;; esac
  clickhouse_is_number "$__limit" || { log_error "limit 必须为非负整数: $__limit"; return "$SK_USAGE"; }
  __out=$(clickhouse_query "SELECT name, value, changed, description FROM system.settings WHERE name LIKE '$__pat' ORDER BY name LIMIT $__limit") || return $?
  if [ "$__json" = "1" ]; then
    printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json name value changed description
  else
    printf 'NAME\tVALUE\tCHANGED\tDESCRIPTION\n'
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd settings "查看配置项（只读）" "settings [PATTERN] [--limit N] [-i INSTANCE] [--json]" \
  --group "巡检与诊断" --risk low
