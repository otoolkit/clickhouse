#!/usr/bin/env bash
#
# clickhouse_query.sh —— ClickHouse 领域辅助层：实例装载、只读查询、TSV→JSON、脱敏。

# clickhouse_instance_load [INSTANCE] —— 装载实例到 CHTB_I_*；未指定则用当前实例
clickhouse_instance_load() {
  local __want=${1:-} __cur="" __name="" __file=""
  if [ -n "$__want" ]; then
    __name="$__want"
  else
    __cur=$(clickhouse_instance_current 2>/dev/null) || { log_error "未设置当前实例（clickhousetoolbox instance use NAME）"; return "$SK_PRECOND"; }
    __name="$__cur"
  fi
  __file=$(clickhouse_instance_file "$__name") || { log_error "实例名非法: $__name"; return "$SK_USAGE"; }
  [ -r "$__file" ] || { log_error "实例不存在: $__name"; return "$SK_PRECOND"; }
  CHTB_I_NAME="$__name"
  CHTB_I_FILE="$__file"
  CHTB_I_HOST=$(clickhouse_profile_get "$__file" CHTB_HOST "127.0.0.1")
  CHTB_I_PORT=$(clickhouse_profile_get "$__file" CHTB_PORT "9000")
  CHTB_I_USER=$(clickhouse_profile_get "$__file" CHTB_USER "")
  CHTB_I_DB=$(clickhouse_profile_get "$__file" CHTB_DATABASE "")
  CHTB_I_CRED=$(clickhouse_profile_get "$__file" CHTB_CREDENTIAL_FILE "")
  CHTB_I_TLS=$(clickhouse_profile_get "$__file" CHTB_TLS_MODE "")
  CHTB_I_ENV=$(clickhouse_profile_get "$__file" CHTB_ENV "")
  return 0
}

# clickhouse_xml_escape TEXT —— 写入临时客户端配置前转义 XML 特殊字符
clickhouse_xml_escape() {
  printf '%s' "${1:-}" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g' -e "s/'/\&apos;/g"
}

# clickhouse_cred_password FILE OUTVAR —— 读取凭证文件首行（忽略空行/注释）作为密码
clickhouse_cred_password() {
  local __f=${1:-} __tgt=${2:-} __line="" __val=""
  if [ -z "$__f" ] || [ -z "$__tgt" ]; then return "$SK_USAGE"; fi
  if [ ! -r "$__f" ]; then log_error "凭证文件不可读: $__f"; return "$SK_PRECOND"; fi
  while IFS= read -r __line || [ -n "$__line" ]; do
    case "$__line" in '' | '#'*) continue ;; esac
    __val="$__line"
    break
  done <"$__f"
  case "$__val" in *$'\r'*) __val=${__val%$'\r'} ;; esac
  if [ -z "$__val" ]; then log_error "凭证文件为空: $__f"; return "$SK_PRECOND"; fi
  printf -v "$__tgt" '%s' "$__val"
  return 0
}

# clickhouse_make_client_config —— 有凭证文件时生成 600 临时 XML 配置，stdout 输出路径
# 仅含 <password>；不把密码放进命令行参数/日志/审计；调用方用完负责删除。
clickhouse_make_client_config() {
  local __cred=${CHTB_I_CRED:-} __pw="" __cfg=""
  [ -n "$__cred" ] || { printf ''; return 0; }
  clickhouse_cred_password "$__cred" __pw || return $?
  __cfg=$(mktemp "${TMPDIR:-/tmp}/chtb-client.XXXXXX") || { log_error "无法创建临时配置"; return "$SK_ERR"; }
  chmod 600 "$__cfg" 2>/dev/null || true
  {
    printf '<config>\n'
    printf '  <password>%s</password>\n' "$(clickhouse_xml_escape "$__pw")"
    printf '</config>\n'
  } >"$__cfg" || { rm -f "$__cfg"; log_error "无法写入临时配置"; return "$SK_ERR"; }
  printf '%s\n' "$__cfg"
  return 0
}

# clickhouse_query SQL —— 通过 clickhouse-client 执行只读查询，TSV 输出；凭证不进入参数
clickhouse_query() {
  local __sql=${1:-} __bin="" __rc=0 __out="" __cfg="" __serr="" __emsg=""
  local -a __a=()
  [ -n "$__sql" ] || return "$SK_USAGE"
  __bin=$(clickhouse_client_bin)
  os_has_cmd "$__bin" || { log_error "缺少客户端: $__bin"; return "$SK_PRECOND"; }
  __cfg=$(clickhouse_make_client_config) || return $?
  __a[0]="--host"; __a[1]="${CHTB_I_HOST:-127.0.0.1}"
  __a[2]="--port"; __a[3]="${CHTB_I_PORT:-9000}"
  if [ -n "${CHTB_I_USER:-}" ]; then
    __a[${#__a[@]}]="--user"; __a[${#__a[@]}]="$CHTB_I_USER"
  fi
  if [ -n "${CHTB_I_DB:-}" ]; then
    __a[${#__a[@]}]="--database"; __a[${#__a[@]}]="$CHTB_I_DB"
  fi
  case "${CHTB_I_TLS:-}" in
    '' | disabled | off | none | false | 0) ;;
    *) __a[${#__a[@]}]="--secure" ;;
  esac
  if [ -n "$__cfg" ]; then
    __a[${#__a[@]}]="--config-file"; __a[${#__a[@]}]="$__cfg"
  fi
  __a[${#__a[@]}]="--query"; __a[${#__a[@]}]="$__sql"
  __a[${#__a[@]}]="--format"; __a[${#__a[@]}]="TabSeparated"
  __serr=$(mktemp "${TMPDIR:-/tmp}/chtb-query.XXXXXX") || { [ -n "$__cfg" ] && rm -f "$__cfg"; log_error "无法创建临时文件"; return "$SK_ERR"; }
  __out=$(
    run_timeout "${CHTB_QUERY_TIMEOUT:-15}" "$__bin" ${__a[@]+"${__a[@]}"} </dev/null 2>"$__serr"
  ) || __rc=$?
  [ -n "$__cfg" ] && rm -f "$__cfg"
  if [ "$__rc" -ne 0 ]; then
    __emsg=$(awk 'NR==1 { print; exit }' "$__serr" 2>/dev/null | clickhouse_redact_text 2>/dev/null || true)
    rm -f "$__serr"
    log_error "ClickHouse 查询失败（rc=${__rc}）${__emsg:+: $__emsg}"
    return "$SK_NET"
  fi
  rm -f "$__serr"
  printf '%s\n' "$__out"
  return 0
}

# clickhouse_redact_text —— 脱敏文本中的口令/Token/密钥
clickhouse_redact_text() {
  sed -E \
    -e "s/([Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd][[:space:]]*=[[:space:]]*)'[^']*'/\1'?'/g" \
    -e "s/([Tt][Oo][Kk][Ee][Nn][[:space:]]*=[[:space:]]*)'[^']*'/\1'?'/g" \
    -e "s/([Ss][Ee][Cc][Rr][Ee][Tt][[:space:]]*=[[:space:]]*)'[^']*'/\1'?'/g" \
    -e 's/("[Pp]assword"[[:space:]]*:[[:space:]]*)"[^"]*"/\1"?"/g' \
    -e 's/("[Tt]oken"[[:space:]]*:[[:space:]]*)"[^"]*"/\1"?"/g' \
    -e 's/("[Ss]ecret"[[:space:]]*:[[:space:]]*)"[^"]*"/\1"?"/g'
}

# clickhouse_tsv_lines_to_json HEADER... —— 从 stdin 读无表头 TSV 转 JSON 数组
clickhouse_tsv_lines_to_json() {
  local __keys="$*"
  awk -F '\t' -v keys="$__keys" '
    function esc(s) {
      gsub(/\\/, "\\\\", s)
      gsub(/"/, "\\\"", s)
      gsub(/\r/, " ", s)
      gsub(/\n/, " ", s)
      return s
    }
    BEGIN { n = split(keys, h, " "); printf "[" }
    NF == 0 { next }
    {
      if (count++ > 0) printf ","
      printf "{"
      for (i = 1; i <= n; i++) {
        v = (i <= NF ? $i : "")
        if (i > 1) printf ","
        printf "\"%s\":\"%s\"", esc(h[i]), esc(v)
      }
      printf "}"
    }
    END { printf "]\n" }
  '
}

# clickhouse_identifier_ok NAME —— 库名等标识符字符校验
clickhouse_identifier_ok() {
  case "${1:-}" in '' | *[!A-Za-z0-9_.-]*) return 1 ;; esac
  return 0
}

clickhouse_backup_manifest_get() {
  local __dir=${1:-} __key=${2:-}
  [ -r "$__dir/manifest.json" ] || return 1
  sed -n 's/.*"'"$__key"'":"\([^"]*\)".*/\1/p' "$__dir/manifest.json" | awk 'NR==1'
}

clickhouse_backup_verify() {
  local __dir=${1:-} __db="" __disk="" __name=""
  if [ -z "$__dir" ] || [ ! -d "$__dir" ]; then log_error "备份目录不存在: ${__dir:-<empty>}"; return "$SK_PRECOND"; fi
  if [ ! -r "$__dir/manifest.json" ]; then log_error "备份缺少 manifest.json: $__dir"; return "$SK_PRECOND"; fi
  __db=$(clickhouse_backup_manifest_get "$__dir" database) || __db=""
  __disk=$(clickhouse_backup_manifest_get "$__dir" disk) || __disk=""
  __name=$(clickhouse_backup_manifest_get "$__dir" name) || __name=""
  if [ -z "$__db" ] || [ -z "$__disk" ] || [ -z "$__name" ]; then
    log_error "备份 manifest 缺少 database/disk/name: $__dir"
    return "$SK_VERIFY"
  fi
  clickhouse_identifier_ok "$__db" || { log_error "备份 manifest 数据库名非法: $__db"; return "$SK_VERIFY"; }
  case "$__disk" in '' | *[!A-Za-z0-9_.-]*) log_error "备份 manifest 磁盘名非法: $__disk"; return "$SK_VERIFY" ;; esac
  case "$__name" in '' | *[!A-Za-z0-9_.-]*) log_error "备份 manifest 备份名非法: $__name"; return "$SK_VERIFY" ;; esac
  return 0
}
