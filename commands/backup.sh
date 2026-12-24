#!/usr/bin/env bash
#
# backup 子命令：ClickHouse 服务端 Disk 备份（BACKUP DATABASE + manifest）。

cmd_backup() {
  local __inst="" __json=0 __act="" __bk="" __disk="" __name="" __db="" __rc=0 __root="" __sql=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __disk --disk 1
  cli_opt __name --name 1
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  __act=${SK_OPTS_LEFT[0]:-list}
  case "$__act" in
    create)
      clickhouse_instance_load "$__inst" || return $?
      __db="${CHTB_I_DB:-}"
      [ -n "$__db" ] || { log_error "实例未配置 DATABASE，无法确定备份库名"; return "$SK_PRECOND"; }
      clickhouse_identifier_ok "$__db" || { log_error "库名非法: $__db"; return "$SK_USAGE"; }
      __disk=${__disk:-$(clickhouse_conf CHTB_BACKUP_DISK backups)}
      case "$__disk" in '' | *[!A-Za-z0-9_.-]*) log_error "磁盘名非法: $__disk"; return "$SK_USAGE" ;; esac
      __name=${__name:-backup-${__db}-$(date +%Y%m%d%H%M%S)}
      case "$__name" in '' | *[!A-Za-z0-9_.-]*) log_error "备份名非法: $__name"; return "$SK_USAGE" ;; esac
      clickhouse_new_backup_dir __bk chbackup || return $?
      __sql="BACKUP DATABASE \`${__db}\` TO Disk('${__disk}', '${__name}')"
      __rc=0
      CHTB_QUERY_TIMEOUT="${CHTB_BACKUP_TIMEOUT:-3600}" clickhouse_query "$__sql" >/dev/null || __rc=$?
      if [ "$__rc" -ne 0 ]; then
        rm -rf "$__bk"
        log_error "ClickHouse BACKUP 失败（rc=${__rc}）"
        return "$SK_ERR"
      fi
      printf '{"instance":"%s","database":"%s","disk":"%s","name":"%s","created_at":"%s","format":"disk-backup"}\n' \
        "$(clickhouse_json_escape "$CHTB_I_NAME")" "$(clickhouse_json_escape "$__db")" "$(clickhouse_json_escape "$__disk")" \
        "$(clickhouse_json_escape "$__name")" "$(date '+%Y-%m-%dT%H:%M:%S%z')" >"$__bk/manifest.json"
      chmod 600 "$__bk/manifest.json" 2>/dev/null || true
      log_ok "服务端备份已创建: $__bk"
      printf '%s\n' "$__bk"
      ;;
    list)
      clickhouse_backup_root __root
      if [ -d "$__root" ]; then find "$__root" -mindepth 1 -maxdepth 1 -type d -name 'chbackup-*' 2>/dev/null | sort; fi
      ;;
    verify)
      __bk=${SK_OPTS_LEFT[1]:-}
      [ -n "$__bk" ] || { log_error "用法: clickhousetoolbox backup verify DIR"; return "$SK_USAGE"; }
      clickhouse_backup_verify "$__bk" || return $?
      log_ok "备份校验通过: $__bk"
      if [ "$__json" = "1" ]; then printf '{"verified":true,"path":"%s"}\n' "$(clickhouse_json_escape "$__bk")"; else printf 'ok\n'; fi
      ;;
    *)
      clickhouse_suggest_action "$__act" create list verify
      return "$SK_USAGE"
      ;;
  esac
  return 0
}

chtb_cmd backup "ClickHouse 服务端 Disk 备份（create/list/verify DIR）" "backup [create|list|verify DIR] [--disk NAME] [--name NAME] [-i INSTANCE] [--json]" \
  --group "备份与恢复" --risk low
