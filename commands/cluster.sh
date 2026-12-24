#!/usr/bin/env bash
#
# cluster 子命令：查看集群拓扑与节点错误计数（只读）。

cmd_cluster() {
  local __inst="" __json=0 __out=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  clickhouse_instance_load "$__inst" || return $?
  __out=$(clickhouse_query "SELECT cluster, shard_num, replica_num, host_name, port, is_local, errors_count FROM system.clusters ORDER BY cluster, shard_num, replica_num") || return $?
  if [ "$__json" = "1" ]; then
    printf '%s\n' "$__out" | clickhouse_tsv_lines_to_json cluster shard_num replica_num host_name port is_local errors_count
  else
    printf 'CLUSTER\tSHARD\tREPLICA\tHOST\tPORT\tIS_LOCAL\tERRORS\n'
    printf '%s\n' "$__out" | awk 'NF'
  fi
  return 0
}

chtb_cmd cluster "查看集群拓扑与节点错误计数（只读）" "cluster [-i INSTANCE] [--json]" \
  --group "巡检与诊断" --risk low
