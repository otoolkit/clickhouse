#!/usr/bin/env bash
#
# status 子命令：实例基础状态（版本、运行时长、用户、库与活动查询，只读）。

cmd_status() {
  local __inst="" __json=0 __out="" __ver="" __up="" __user="" __db="" __active="" __reps=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  clickhouse_instance_load "$__inst" || return $?
  __out=$(clickhouse_query "SELECT version(), uptime(), currentUser(), currentDatabase(), (SELECT count() FROM system.processes), (SELECT count() FROM system.replicas)") || return $?
  IFS=$'\037' read -r __ver __up __user __db __active __reps < <(printf '%s\n' "$__out" | tr $'\t' $'\037')
  if [ "$__json" = "1" ]; then
    printf '{"instance":"%s","version":"%s","uptime_seconds":%s,"user":"%s","database":"%s","active_queries":%s,"replicas":%s}\n' \
      "$(clickhouse_json_escape "$CHTB_I_NAME")" "$(clickhouse_json_escape "$__ver")" "${__up:-0}" \
      "$(clickhouse_json_escape "$__user")" "$(clickhouse_json_escape "$__db")" "${__active:-0}" "${__reps:-0}"
  else
    printf 'instance: %s\n' "$CHTB_I_NAME"
    printf 'version: %s\n' "$__ver"
    printf 'uptime_seconds: %s\n' "$__up"
    printf 'user: %s\n' "$__user"
    printf 'database: %s\n' "$__db"
    printf 'active_queries: %s\n' "$__active"
    printf 'replicas: %s\n' "$__reps"
  fi
  return 0
}

chtb_cmd status "实例基础状态（版本、运行时长、活动查询与副本数，只读）" "status [-i INSTANCE] [--json]" \
  --group "巡检与诊断" --risk low
