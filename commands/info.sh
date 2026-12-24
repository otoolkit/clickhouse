#!/usr/bin/env bash
#
# info 子命令：输出版本、客户端与当前实例概况（只读）。

cmd_info() {
  local __inst="" __ver="" __sk="" __file=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opts "$@" || return $?
  app_conf_load || return $?
  [ -n "$__inst" ] || __inst=$(clickhouse_instance_current 2>/dev/null || true)
  __ver=$(tr -d '[:space:]' <"${CHTB_ROOT:-$APP_ROOT}/VERSION" 2>/dev/null || printf 'dev')
  __sk=$(tr -d '[:space:]' <"${SHELLKIT_ROOT:-${CHTB_ROOT:-$APP_ROOT}/vendor/shellkit}/VERSION" 2>/dev/null || printf 'dev')
  printf 'toolbox: %s\n' "clickhousetoolbox"
  printf 'version: %s (api v%s, shellkit %s)\n' "$__ver" "$CHTB_API_VERSION" "$__sk"
  printf 'host: %s\n' "$(clickhouse_distro 2>/dev/null || printf '?')"
  clickhouse_client_info 2>/dev/null || true
  if [ -n "$__inst" ]; then
    __file=$(clickhouse_instance_file "$__inst") || { log_error "实例名非法: $__inst"; return "$SK_USAGE"; }
    [ -r "$__file" ] || { log_error "实例不存在: $__inst"; return "$SK_PRECOND"; }
    printf 'instance: %s\n' "$__inst"
    printf 'profile: %s\n' "$__file"
    printf '  host: %s\n' "$(clickhouse_profile_get "$__file" CHTB_HOST "")"
    printf '  port: %s\n' "$(clickhouse_profile_get "$__file" CHTB_PORT "")"
    printf '  user: %s\n' "$(clickhouse_profile_get "$__file" CHTB_USER "")"
    printf '  database: %s\n' "$(clickhouse_profile_get "$__file" CHTB_DATABASE "")"
    printf '  env: %s\n' "$(clickhouse_profile_get "$__file" CHTB_ENV "")"
    printf '  tags: %s\n' "$(clickhouse_profile_get "$__file" CHTB_TAGS "")"
  else
    printf 'instance: (none)\n'
  fi
  return 0
}

chtb_cmd info "输出工具箱与实例概况" "info [-i INSTANCE]" \
  --group "巡检与诊断" --risk low
