#!/usr/bin/env bash
#
# ai 子命令 —— 给 AI agent 的机器接口。动作：guide（默认）| commands | recipes

cmd_ai() {
  local __action=""
  cli_opt_init
  cli_opts "$@" || return $?
  __action=${SK_OPTS_LEFT[0]:-guide}
  case "$__action" in
    guide) ai_guide || return $? ;;
    commands) ai_commands || return $? ;;
    recipes) ai_recipes || return $? ;;
    *)
      clickhouse_suggest_action "$__action" guide commands recipes
      return "$SK_USAGE"
      ;;
  esac
  return 0
}

ai_guide() {
  cat <<'EOF'
# ClickHouseToolbox AI 使用指南

- 机器可读命令清单: clickhousetoolbox ai commands
- 任务配方: clickhousetoolbox ai recipes
- 完整离线参考: clickhousetoolbox llms
- 优先只读命令；变更类命令必须显式 --apply/--yes 并经过确认。
- stdout 只输出数据；日志与进度在 stderr。
- --json 输出为单行合法 JSON；巡检命令退出码 1 表示有 FAIL 项。
- 退出码: 0 成功 / 1 一般错误或巡检 FAIL / 2 用法错 / 3 前置不满足 / 4 网络失败 / 5 校验失败。
EOF
  return 0
}

ai_commands() {
  local __i=0 __total=0
  __total=${#CHTB_REG_NAME[@]}
  printf '# name\tgroup\trisk\trequires\tusage\tdesc\n'
  while [ "$__i" -lt "$__total" ]; do
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' \
      "${CHTB_REG_NAME[$__i]}" "${CHTB_REG_GROUP[$__i]}" \
      "${CHTB_REG_RISK[$__i]}" "${CHTB_REG_REQUIRES[$__i]}" \
      "${CHTB_REG_USAGE[$__i]}" "${CHTB_REG_DESC[$__i]}"
    __i=$((__i + 1))
  done
  return 0
}

ai_recipes() {
  cat <<'EOF'
# task	command	note
一屏概况	clickhousetoolbox info	只读；输出当前实例与客户端信息
健康巡检	clickhousetoolbox health all --json	退出码 1=有 FAIL 项；stdout 单行 JSON
注册实例	clickhousetoolbox instance add prod-clickhouse --host 10.0.0.31 --port 8123	文件写入 ~/.clickhousetoolbox/instances
连通性探测	clickhousetoolbox ping -i prod-clickhouse	缺少客户端或实例返回 3
实例校验	clickhousetoolbox instance validate prod-clickhouse	检查必填字段与端口
实例状态	clickhousetoolbox status --json	版本、运行时长、活动查询与副本数
库表概览	clickhousetoolbox databases --json / tables analytics --json	库与表规模
运行查询	clickhousetoolbox processes --json / processes --full --json	--full 脱敏展示 SQL
查询日志	clickhousetoolbox queries --since 3600 --json	--full 脱敏展示查询文本
合并与变更	clickhousetoolbox merges --json / mutations --full --json	merge 与 mutation 状态
parts 与副本	clickhousetoolbox parts analytics --json / replicas --json	part 聚合与副本延迟
磁盘与用户	clickhousetoolbox disks --json / users --json	磁盘使用与用户角色审计
存储占用	clickhousetoolbox storage analytics --json	表磁盘占用、未压缩大小与压缩比
同步状态	clickhousetoolbox sync --json	副本队列、延迟、future parts 与只读状态
慢查询	clickhousetoolbox slowqueries --min-ms 1000 --json	--full 脱敏展示 SQL
集群拓扑	clickhousetoolbox cluster --json	集群 shard/replica 与错误计数
配置查询	clickhousetoolbox settings max_threads --json	配置项与说明
配额审计	clickhousetoolbox quotas --json	配额定义与适用对象
服务端备份	clickhousetoolbox backup create --disk backups --name nightly	服务端 BACKUP + manifest
备份校验	clickhousetoolbox backup verify DIR	校验 manifest 字段与名称
恢复保护	clickhousetoolbox restore DIR --apply --yes	默认演练；生产需 --confirm-production
离线速查	clickhousetoolbox cheat show query	输出常用 clickhouse-client 查询
生态联动	clickhousetoolbox related --json	linux/prometheus/grafana/deps 及安装状态
工具自检	clickhousetoolbox doctor	离线环境工具链自检
EOF
  return 0
}

chtb_cmd ai "AI 机器接口（guide/commands/recipes）" "ai [guide|commands|recipes]" \
  --group "扩展与基础" --risk low
