#!/usr/bin/env bash
# 命令功能：离线只读命令、实例配置闭环、客户端探测、JSON 契约。
set -u
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test_helper.sh"

ENTRY="$TEST_ROOT/bin/clickhousetoolbox"
export HOME="$TEST_TMP_ROOT/home"
mkdir -p "$HOME"

BIN_DIR="$TEST_TMP_ROOT/bin"
MOCK_LOG="$TEST_TMP_ROOT/clickhouse-client.log"
mkdir -p "$BIN_DIR"
: >"$MOCK_LOG"

cat >"$BIN_DIR/clickhouse-client" <<'SH'
#!/usr/bin/env bash
printf 'ARGS=%s\n' "$*" >>"${MOCK_LOG:?}"
cfg=""; prev=""
for a in "$@"; do
  [ "$prev" = "--config-file" ] && cfg="$a"
  prev="$a"
done
if [ -n "$cfg" ] && [ -r "$cfg" ] && grep -q '<password>TOPSECRET_TOKEN</password>' "$cfg" 2>/dev/null; then
  printf 'CFG_PW=1\n' >>"${MOCK_LOG:?}"
fi
case " $* " in
  *" --version "*)
    printf 'ClickHouse client version 25.8.1\n'
    exit 0
    ;;
esac
[ "${MOCK_PING_FAIL:-0}" = "1" ] && exit 1
printf '1\n'
exit 0
SH
chmod +x "$BIN_DIR/clickhouse-client"
export PATH="$BIN_DIR:$PATH"
export MOCK_LOG

out=$("$ENTRY" doctor 2>/dev/null)
assert_exit_code 0 "$ENTRY" doctor
assert_contains "$out" "自检汇总" "doctor prints summary"

out=$("$ENTRY" llms 2>/dev/null)
assert_contains "$out" "clickhousetoolbox" "llms mentions project"

out=$("$ENTRY" ai commands 2>/dev/null)
assert_contains "$out" "instance" "ai commands has instance"
assert_contains "$out" "health" "ai commands has health"
assert_contains "$out" "related" "ai commands has related"
out=$("$ENTRY" ai recipes 2>/dev/null)
assert_contains "$out" "clickhousetoolbox" "ai recipes mentions project"
assert_exit_code 2 "$ENTRY" ai nonsense

out=$("$ENTRY" api 2>/dev/null)
assert_contains "$out" "API" "api prints API version"

assert_exit_code 0 "$ENTRY" backup --help
out=$("$ENTRY" help backup 2>/dev/null)
assert_contains "$out" "Usage: clickhousetoolbox backup" "help backup prints command usage"
assert_exit_code 0 "$ENTRY" backup create --help
assert_exit_code 2 "$ENTRY" help no-such-command

mkdir -p "$TEST_TMP_ROOT/embedproj"
assert_exit_code 0 "$ENTRY" embed to "$TEST_TMP_ROOT/embedproj"
out=$(bash -c 'set -eu; . "$1/embedproj/vendor/clickhousetoolbox/lib/bootstrap.sh"; declare -F clickhouse_query >/dev/null; printf ok' _ "$TEST_TMP_ROOT" 2>/dev/null)
assert_eq "ok" "$out" "embed exposes query helper"

out=$("$ENTRY" cheat list 2>/dev/null)
assert_contains "$out" "query" "cheat list has query topic"
out=$("$ENTRY" cheat show query 2>/dev/null)
assert_contains "$out" "SELECT version()" "cheat show query has content"
out=$("$ENTRY" cheat show ops 2>/dev/null)
assert_contains "$out" "clickhousetoolbox" "cheat show ops has commands"
assert_exit_code 2 "$ENTRY" cheat show no-such-topic

assert_exit_code 0 "$ENTRY" instance list
assert_exit_code 2 "$ENTRY" instance no-such-action
assert_exit_code 0 "$ENTRY" instance add demo --host 127.0.0.1
out=$("$ENTRY" instance list 2>/dev/null)
assert_contains "$out" "demo" "instance list shows demo"
out=$("$ENTRY" instance show demo 2>/dev/null)
assert_contains "$out" "CHTB_" "instance show prints prefixed keys"
assert_contains "$out" "CHTB_PORT=9000" "instance add defaults to clickhouse native port"
assert_exit_code 3 "$ENTRY" instance add demo
assert_exit_code 0 "$ENTRY" instance validate demo
assert_exit_code 0 "$ENTRY" instance use demo
out=$("$ENTRY" instance current 2>/dev/null)
assert_eq "demo" "$out" "instance current returns demo"
out=$("$ENTRY" info 2>/dev/null)
assert_contains "$out" "clickhousetoolbox" "info has toolbox name"
assert_contains "$out" "version: $(tr -d '[:space:]' <"$TEST_ROOT/VERSION")" "info reports version"
assert_contains "$out" "instance: demo" "info shows current instance"
assert_contains "$out" "client: ClickHouse client version 25.8.1" "info reports client version"

# CASE: ping 使用 clickhouse-client 参数且凭证内容不进入命令行
: >"$MOCK_LOG"
out=$("$ENTRY" ping -i demo 2>/dev/null)
assert_exit_code 0 "$ENTRY" ping -i demo
log=$(cat "$MOCK_LOG")
assert_contains "$log" "--host 127.0.0.1" "ping passes host"
assert_contains "$log" "--port 9000" "ping passes port"
assert_contains "$log" "--query SELECT 1" "ping runs SELECT 1"
assert_exit_code 4 env MOCK_PING_FAIL=1 "$ENTRY" ping -i demo
assert_exit_code 3 "$ENTRY" ping -i no-such-instance

CRED="$TEST_TMP_ROOT/clickhouse.cred"
printf 'TOPSECRET_TOKEN\n' >"$CRED"
chmod 600 "$CRED"
assert_exit_code 0 "$ENTRY" instance add prod --host 10.0.0.9 --user app --database analytics --credential-file "$CRED"
: >"$MOCK_LOG"
assert_exit_code 0 "$ENTRY" ping -i prod
log=$(cat "$MOCK_LOG")
assert_contains "$log" "--user app" "ping passes user"
assert_contains "$log" "--database analytics" "ping passes database"
assert_contains "$log" "--config-file" "ping passes credential via config file"
assert_contains "$log" "CFG_PW=1" "ping config file carries credential"
assert_not_contains "$log" "TOPSECRET_TOKEN" "ping never puts credential content in args"
assert_exit_code 0 "$ENTRY" instance add badcred --host 127.0.0.1 --credential-file "$TEST_TMP_ROOT/missing.cred"
# 配置允许写入，ping 时才发现凭证不可读
assert_exit_code 3 "$ENTRY" ping -i badcred
assert_exit_code 0 "$ENTRY" instance remove badcred --yes
assert_exit_code 0 "$ENTRY" instance remove prod --yes

# CASE: 客户端按 OTOOLKIT_DEPS_DIR 优先发现
DEPS="$TEST_TMP_ROOT/deps"
mkdir -p "$DEPS/bin"
cat >"$DEPS/bin/clickhouse-client" <<'SH'
#!/usr/bin/env bash
[ "${1:-}" = "--version" ] && { printf 'clickhouse-deps 9.9.9\n'; exit 0; }
exit 0
SH
chmod +x "$DEPS/bin/clickhouse-client"
out=$(OTOOLKIT_DEPS_DIR="$DEPS" "$ENTRY" info 2>/dev/null)
assert_contains "$out" "client: clickhouse-deps 9.9.9" "deps client takes precedence"

out=$("$ENTRY" health --json 2>/dev/null)
assert_contains "$out" '"ok"' "health json has ok"
assert_contains "$out" '"skip"' "health json has skip"
assert_not_contains "$out" "[INFO]" "json stdout must not have logs"
rc=0
"$ENTRY" health >/dev/null 2>&1 || rc=$?
case "$rc" in
  0 | 1) ;;
  *) _fail "health returned $rc (want 0 or 1)" ;;
esac
assert_exit_code 2 "$ENTRY" health no-such-scope

assert_exit_code 3 "$ENTRY" instance remove demo
assert_exit_code 0 "$ENTRY" instance remove demo --yes
assert_exit_code 3 "$ENTRY" instance current
