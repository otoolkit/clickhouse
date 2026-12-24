#!/usr/bin/env bash
#
# restore 子命令：从服务端 Disk 备份恢复（默认演练；--apply --yes 落盘，生产实例需 --confirm-production）。

cmd_restore() {
  local __inst="" __json=0 __apply=0 __yes=0 __confirm="" __dir="" __env="" __db="" __disk="" __name="" __rc=0 __sql=""
  cli_opt_init
  cli_opt __inst --instance -i 1
  cli_opt __apply --apply
  cli_opt __yes --yes -y
  cli_opt __confirm --confirm-production 1
  cli_opt __json --json
  cli_opts "$@" || return $?
  app_conf_load || return $?
  clickhouse_instance_load "$__inst" || return $?
  __dir=${SK_OPTS_LEFT[0]:-}
  [ -n "$__dir" ] || { log_error "用法: clickhousetoolbox restore BACKUP_DIR [--apply --yes]"; return "$SK_USAGE"; }
  clickhouse_backup_verify "$__dir" || return $?
  __db=$(clickhouse_backup_manifest_get "$__dir" database) || __db=""
  __disk=$(clickhouse_backup_manifest_get "$__dir" disk) || __disk=""
  __name=$(clickhouse_backup_manifest_get "$__dir" name) || __name=""
  __env="$CHTB_I_ENV"
  if [ "$__apply" != "1" ]; then
    if [ "$__json" = "1" ]; then
      printf '{"applied":false,"instance":"%s","database":"%s","backup":"%s","disk":"%s","name":"%s"}\n' \
        "$(clickhouse_json_escape "$CHTB_I_NAME")" "$(clickhouse_json_escape "$__db")" "$(clickhouse_json_escape "$__dir")" \
        "$(clickhouse_json_escape "$__disk")" "$(clickhouse_json_escape "$__name")"
    else
      printf 'mode: dry-run\n'
      printf 'instance: %s\n' "$CHTB_I_NAME"
      printf 'database: %s\n' "$__db"
      printf 'backup: %s\n' "$__dir"
      printf 'disk: %s\n' "$__disk"
      printf 'name: %s\n' "$__name"
      printf '%s\n' '加 --apply --yes 才会执行恢复（生产实例还需 --confirm-production NAME）'
    fi
    return 0
  fi
  [ "$__yes" = "1" ] || { log_error "危险操作需显式 --yes: restore $__dir"; return "$SK_PRECOND"; }
  case "$__env" in
    production | prod | online)
      if [ "$__confirm" != "$CHTB_I_NAME" ]; then
        log_error "生产实例恢复需 --confirm-production $CHTB_I_NAME"
        return "$SK_PRECOND"
      fi
      ;;
  esac
  __sql="RESTORE DATABASE \`${__db}\` FROM Disk('${__disk}', '${__name}')"
  __rc=0
  CHTB_QUERY_TIMEOUT="${CHTB_RESTORE_TIMEOUT:-3600}" clickhouse_query "$__sql" >/dev/null || __rc=$?
  if [ "$__rc" -ne 0 ]; then
    log_error "ClickHouse RESTORE 执行失败（rc=${__rc}）"
    return "$SK_NET"
  fi
  log_ok "备份已恢复到实例: $CHTB_I_NAME"
  if [ "$__json" = "1" ]; then
    printf '{"applied":true,"instance":"%s","database":"%s","backup":"%s","disk":"%s","name":"%s"}\n' \
      "$(clickhouse_json_escape "$CHTB_I_NAME")" "$(clickhouse_json_escape "$__db")" "$(clickhouse_json_escape "$__dir")" \
      "$(clickhouse_json_escape "$__disk")" "$(clickhouse_json_escape "$__name")"
  else
    printf 'applied: %s -> %s\n' "$__dir" "$CHTB_I_NAME"
  fi
  return 0
}

chtb_cmd restore "从服务端 Disk 备份恢复（默认演练；--apply --yes 落盘）" "restore BACKUP_DIR [-i INSTANCE] [--apply] [--yes] [--confirm-production NAME] [--json]" \
  --group "备份与恢复" --risk high
