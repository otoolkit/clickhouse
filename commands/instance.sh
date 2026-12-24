#!/usr/bin/env bash
#
# instance 子命令：实例配置管理（KEY=VALUE；不 source）。

cmd_instance() {
  local __act=""
  cli_opt_init
  cli_opt __inst_env --env 1
  cli_opt __inst_host --host 1
  cli_opt __inst_port --port 1
  cli_opt __inst_user --user 1
  cli_opt __inst_database --database 1
  cli_opt __inst_credential_file --credential-file 1
  cli_opt __inst_tls_mode --tls-mode 1
  cli_opt __inst_expected_role --role 1
  cli_opt __inst_deployment --deployment 1
  cli_opt __inst_tags --tags 1
  cli_opt __inst_yes --yes -y
  cli_opt __inst_force --force -f
  cli_opts "$@" || return $?
  __act=${SK_OPTS_LEFT[0]:-list}
  case "$__act" in
    list) _chtb_inst_list ;;
    path) clickhouse_instance_dir ;;
    show) _chtb_inst_show "${SK_OPTS_LEFT[1]:-}" ;;
    add) _chtb_inst_add "${SK_OPTS_LEFT[1]:-}" ;;
    use) _chtb_inst_use "${SK_OPTS_LEFT[1]:-}" ;;
    current) _chtb_inst_current ;;
    remove) _chtb_inst_remove "${SK_OPTS_LEFT[1]:-}" ;;
    validate) _chtb_inst_validate "${SK_OPTS_LEFT[1]:-}" ;;
    *)
      clickhouse_suggest_action "$__act" list path show add use current remove validate
      return "$SK_USAGE"
      ;;
  esac
  return $?
}

_chtb_inst_list() {
  local __d="" __c="" __f="" __n=""
  __d=$(clickhouse_instance_dir) || return $?
  __c=$(clickhouse_instance_current 2>/dev/null || true)
  printf '%-20s %s\n' NAME STATUS
  if [ -d "$__d" ]; then
    for __f in "$__d"/*.conf; do
      [ -e "$__f" ] || continue
      __n=$(basename "$__f" .conf)
      if [ "$__n" = "$__c" ]; then printf '%-20s %s\n' "$__n" "current"; else printf '%-20s %s\n' "$__n" ""; fi
    done
  fi
  return 0
}

_chtb_inst_show() {
  local __n=${1:-} __f=""
  [ -n "$__n" ] || { log_error "用法: clickhousetoolbox instance show NAME"; return "$SK_USAGE"; }
  __f=$(clickhouse_instance_file "$__n") || { log_error "实例名非法: $__n"; return "$SK_USAGE"; }
  [ -r "$__f" ] || { log_error "实例不存在: $__n"; return "$SK_PRECOND"; }
  cat "$__f"
  return 0
}

_chtb_inst_add() {
  local __name=${1:-} __dir="" __file="" __content=""
  [ -n "$__name" ] || { log_error "用法: clickhousetoolbox instance add NAME [选项]"; return "$SK_USAGE"; }
  clickhouse_instance_valid_name "$__name" || { log_error "实例名非法: $__name"; return "$SK_USAGE"; }
  __dir=$(clickhouse_instance_dir) || return $?
  __file=$(clickhouse_instance_file "$__name") || { log_error "实例名非法: $__name"; return "$SK_USAGE"; }
  if [ -e "$__file" ] && [ "${__inst_force:-}" != "1" ]; then log_error "实例已存在: ${__name}（加 --force 覆盖）"; return "$SK_PRECOND"; fi
  local __v_engine="clickhouse"
  local __v_env="${__inst_env:-}"
  local __v_host="${__inst_host:-127.0.0.1}"
  local __v_port="${__inst_port:-8123}"
  local __v_user="${__inst_user:-}"
  local __v_database="${__inst_database:-}"
  local __v_credential_file="${__inst_credential_file:-}"
  local __v_tls_mode="${__inst_tls_mode:-}"
  local __v_expected_role="${__inst_expected_role:-}"
  local __v_deployment="${__inst_deployment:-systemd}"
  local __v_tags="${__inst_tags:-}"
  if [ -n "$__v_env" ]; then clickhouse_validated validate_single_line "$__v_env" || return $?; fi
  if [ -n "$__v_host" ]; then clickhouse_validated validate_single_line "$__v_host" || return $?; fi
  if [ -n "$__v_port" ]; then clickhouse_validated validate_single_line "$__v_port" || return $?; fi
  if [ -n "$__v_user" ]; then clickhouse_validated validate_single_line "$__v_user" || return $?; fi
  if [ -n "$__v_database" ]; then clickhouse_validated validate_single_line "$__v_database" || return $?; fi
  if [ -n "$__v_credential_file" ]; then clickhouse_validated validate_single_line "$__v_credential_file" || return $?; fi
  if [ -n "$__v_tls_mode" ]; then clickhouse_validated validate_single_line "$__v_tls_mode" || return $?; fi
  if [ -n "$__v_expected_role" ]; then clickhouse_validated validate_single_line "$__v_expected_role" || return $?; fi
  if [ -n "$__v_deployment" ]; then clickhouse_validated validate_single_line "$__v_deployment" || return $?; fi
  if [ -n "$__v_tags" ]; then clickhouse_validated validate_single_line "$__v_tags" || return $?; fi
  clickhouse_validated validate_port "$__v_port" || return $?
  fs_ensure_dir "$__dir" 700 || return "$SK_ERR"
  __content=$(printf 'CHTB_ENGINE=%s\nCHTB_ENV=%s\nCHTB_HOST=%s\nCHTB_PORT=%s\nCHTB_USER=%s\nCHTB_DATABASE=%s\nCHTB_CREDENTIAL_FILE=%s\nCHTB_TLS_MODE=%s\nCHTB_EXPECTED_ROLE=%s\nCHTB_DEPLOYMENT=%s\nCHTB_TAGS=%s\n' "$__v_engine" "$__v_env" "$__v_host" "$__v_port" "$__v_user" "$__v_database" "$__v_credential_file" "$__v_tls_mode" "$__v_expected_role" "$__v_deployment" "$__v_tags")
  fs_atomic_write "$__file" "$__content" 600 || return "$SK_ERR"
  log_ok "已保存实例配置: $__name"
  printf '%s\n' "$__file"
  return 0
}

_chtb_inst_use() {
  local __n=${1:-} __f="" __d=""
  [ -n "$__n" ] || { log_error "用法: clickhousetoolbox instance use NAME"; return "$SK_USAGE"; }
  __f=$(clickhouse_instance_file "$__n") || { log_error "实例名非法: $__n"; return "$SK_USAGE"; }
  [ -r "$__f" ] || { log_error "实例不存在: $__n"; return "$SK_PRECOND"; }
  __d=$(clickhouse_instance_dir) || return $?
  fs_atomic_write "$__d/.current" "$__n" 644 || return "$SK_ERR"
  log_ok "已切换当前实例: $__n"
  return 0
}

_chtb_inst_current() {
  local __n=""
  __n=$(clickhouse_instance_current) || { log_error "未设置当前实例（clickhousetoolbox instance use NAME）"; return "$SK_PRECOND"; }
  printf '%s\n' "$__n"
  return 0
}

_chtb_inst_remove() {
  local __n=${1:-} __f="" __d="" __c=""
  [ -n "$__n" ] || { log_error "用法: clickhousetoolbox instance remove NAME --yes"; return "$SK_USAGE"; }
  [ "${__inst_yes:-}" = "1" ] || { log_error "危险操作需显式 --yes: instance remove $__n"; return "$SK_PRECOND"; }
  __f=$(clickhouse_instance_file "$__n") || { log_error "实例名非法: $__n"; return "$SK_USAGE"; }
  [ -r "$__f" ] || { log_error "实例不存在: $__n"; return "$SK_PRECOND"; }
  __d=$(clickhouse_instance_dir) || return $?
  rm -f "$__f"
  __c=$(clickhouse_instance_current 2>/dev/null || true)
  if [ "$__c" = "$__n" ]; then rm -f "$__d/.current"; fi
  log_ok "已删除实例配置: $__n"
  return 0
}

_chtb_inst_validate() {
  local __name=${1:-} __file="" __fail=0 __val=""
  [ -n "$__name" ] || __name=$(clickhouse_instance_current 2>/dev/null || true)
  [ -n "$__name" ] || { log_error "未指定实例（instance validate NAME 或先 instance use NAME）"; return "$SK_PRECOND"; }
  __file=$(clickhouse_instance_file "$__name") || { log_error "实例名非法: $__name"; return "$SK_USAGE"; }
  [ -r "$__file" ] || { log_error "实例不存在: $__name"; return "$SK_PRECOND"; }
  __val=$(clickhouse_profile_get "$__file" CHTB_HOST "")
  if [ -n "$__val" ]; then printf '[ OK ] HOST 已配置\n'; else printf '[FAIL] 缺少必填项 HOST\n'; __fail=$((__fail + 1)); fi
  __val=$(clickhouse_profile_get "$__file" CHTB_PORT "")
  if [ -n "$__val" ]; then printf '[ OK ] PORT 已配置\n'; else printf '[FAIL] 缺少必填项 PORT\n'; __fail=$((__fail + 1)); fi
  __val=$(clickhouse_profile_get "$__file" CHTB_PORT "")
  if [ -n "$__val" ]; then clickhouse_validated validate_port "$__val" || __fail=$((__fail + 1)); fi
  if [ "$__fail" -gt 0 ]; then return "$SK_ERR"; fi
  log_ok "实例配置有效: $__name"
  return 0
}

chtb_cmd instance "实例配置管理（list/show/add/use/current/remove/validate）" \
  "instance [list|path|show NAME|add NAME|use NAME|current|remove NAME --yes|validate [NAME]]" \
  --group "实例管理" --risk low
