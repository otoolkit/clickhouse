#!/usr/bin/env bash
# clickhouse 0.2.0 深度命令测试：mock clickhouse-client，离线验证 JSON 契约、参数校验、脱敏与凭证隔离。
set -u
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test_helper.sh"

ENTRY="$TEST_ROOT/bin/clickhousetoolbox"
WORK=$(tmpdir)
export HOME="$WORK/home"
mkdir -p "$HOME" "$WORK/bin"
export CHTB_LOG_DIR="$WORK/logs"
export FAKE_LOG="$WORK/client.log"
: >"$FAKE_LOG"

cat >"$WORK/bin/fake-clickhouse-client" <<'SH'
#!/usr/bin/env bash
printf 'ARGS:%s\n' "$*" >>"${FAKE_LOG:?}"
sql=""
prev=""
for a in "$@"; do
  [ "$prev" = "--query" ] && sql="$a"
  prev="$a"
done
case "$sql" in
  *"SELECT version()"*)
    printf 'ClickHouse 25.8.1.1\t12345\tmonitor\tanalytics\t3\t2\n'
    ;;
  *"FROM system.clusters"*)
    printf 'prod\t1\t1\tnode1\t9000\t1\t0\nprod\t2\t1\tnode2\t9000\t0\t0\n'
    ;;
  *"FROM system.settings"*)
    printf 'max_threads\t8\t1\tMaximum number of threads\nmax_memory_usage\t0\t0\tMaximum memory\n'
    ;;
  *"FROM system.quotas"*)
    printf 'default\tlocal directory\t1\t[3600]\nreadonly\tlocal directory\t0\t[3600]\n'
    ;;
  *"FROM system.databases"*)
    printf 'analytics\t12\t5000000\t1073741824\ndefault\t3\t100\t4096\n'
    ;;
  *"FROM system.tables"*)
    printf 'analytics\torders\tMergeTree\t5000000\t1073741824\nanalytics\tevents\tMergeTree\t100000\t1048576\n'
    ;;
  *"data_uncompressed_bytes"*)
    printf 'analytics\torders\t1073741824\t2147483648\t2.00\t5000000\t4\nanalytics\tevents\t1048576\t2097152\t2.00\t100000\t2\n'
    ;;
  *"FROM system.processes"*)
    case "$sql" in
      *substring*)
        printf 'qid1\tmonitor\t3.25\t1048576\tSELECT * FROM users WHERE password='"'"'supersecret'"'"'\n'
        ;;
      *)
        printf 'qid1\tmonitor\t3.25\t1048576\n'
        ;;
    esac
    ;;
  *"query_duration_ms >="*)
    case "$sql" in
      *substring*)
        printf '2026-12-24 10:00:00\tQueryFinish\t2000\t10000\t1048576\tINSERT INTO events VALUES (token='"'"'tok123'"'"')\n'
        ;;
      *)
        printf '2026-12-24 10:00:00\tQueryFinish\t2000\t10000\t1048576\n'
        ;;
    esac
    ;;
  *"FROM system.query_log"*)
    case "$sql" in
      *substring*)
        printf '2026-12-24 10:00:00\tQueryFinish\t120\t1000\t1048576\tINSERT INTO events VALUES (token='"'"'tok123'"'"')\n'
        ;;
      *)
        printf '2026-12-24 10:00:00\tQueryFinish\t120\t1000\t1048576\n'
        ;;
    esac
    ;;
  *"FROM system.merges"*)
    printf 'analytics\torders\t4.5\t0.75\t5\t20261224_1_5_1\t0\n'
    ;;
  *"FROM system.mutations"*)
    case "$sql" in
      *latest_fail_reason*)
        printf 'analytics\tevents\tmutation_1\t2026-12-24 10:00:00\t3\t0\tpart_1\tUPDATE events SET password='"'"'supersecret'"'"'\tcannot parse\n'
        ;;
      *)
        printf 'analytics\tevents\tmutation_1\t2026-12-24 10:00:00\t3\t0\tpart_1\n'
        ;;
    esac
    ;;
  *"FROM system.parts"*)
    printf 'analytics\torders\t4\t5000000\t1073741824\n'
    ;;
  *replica_name*)
    printf 'analytics\torders\treplica1\t0\t0\t0\t0\t0\t0\t2\t2\n'
    ;;
  *"FROM system.replicas"*)
    printf 'analytics\torders\t0\t0\t0\t2\t2\n'
    ;;
  *"FROM system.disks"*)
    printf 'default\t/var/lib/clickhouse/\t107374182400\t536870912000\t80\n'
    ;;
  *"FROM system.users"*)
    printf 'role\treadonly\tlocal\nuser\tanalytics\tlocal\nuser\tmonitor\tlocal\n'
    ;;
  *)
    printf '1\n'
    ;;
esac
SH
chmod +x "$WORK/bin/fake-clickhouse-client"
export CHTB_CLIENT="$WORK/bin/fake-clickhouse-client"
CRED="$WORK/clickhouse.cred"
printf 'chsecret\n' >"$CRED"
chmod 600 "$CRED"

assert_exit_code 0 "$ENTRY" instance add demo --host 10.0.0.1 --port 8123 --user monitor --database analytics --credential-file "$CRED"
assert_exit_code 0 "$ENTRY" instance use demo

out=$("$ENTRY" status --json 2>/dev/null)
assert_contains "$out" '"version":"ClickHouse 25.8.1.1"' "status version"
assert_contains "$out" '"uptime_seconds":12345' "status uptime"
assert_contains "$out" '"active_queries":3' "status active queries"

out=$("$ENTRY" databases --json 2>/dev/null)
assert_contains "$out" '"name":"analytics"' "databases name"
assert_contains "$out" '"bytes":"1073741824"' "databases bytes"

out=$("$ENTRY" tables analytics --json 2>/dev/null)
assert_contains "$out" '"name":"orders"' "tables name"
assert_contains "$out" '"engine":"MergeTree"' "tables engine"
assert_exit_code 2 "$ENTRY" tables 'bad;name'

out=$("$ENTRY" cluster --json 2>/dev/null)
assert_contains "$out" '"cluster":"prod"' "cluster name"
assert_contains "$out" '"host_name":"node2"' "cluster host"
assert_contains "$out" '"errors_count":"0"' "cluster errors"

out=$("$ENTRY" settings max_threads --json 2>/dev/null)
assert_contains "$out" '"name":"max_threads"' "settings name"
assert_contains "$out" '"value":"8"' "settings value"
assert_exit_code 2 "$ENTRY" settings 'bad;name'

out=$("$ENTRY" quotas --json 2>/dev/null)
assert_contains "$out" '"name":"readonly"' "quotas name"
assert_contains "$out" '"apply_to_all":"0"' "quotas apply"
assert_contains "$out" '"durations":"[3600]"' "quotas durations"

out=$("$ENTRY" processes --json 2>/dev/null)
assert_contains "$out" '"query_id":"qid1"' "processes query_id"
assert_not_contains "$out" '"query"' "processes default omits query"
out=$("$ENTRY" processes --full --json 2>/dev/null)
assert_contains "$out" '"query"' "processes full includes query"
assert_contains "$out" "password='?'" "processes redacts password"
assert_not_contains "$out" 'supersecret' "processes no secret"

out=$("$ENTRY" queries --json 2>/dev/null)
assert_contains "$out" '"duration_ms":"120"' "queries duration"
assert_not_contains "$out" '"query"' "queries default omits query"
out=$("$ENTRY" queries --full --json 2>/dev/null)
assert_contains "$out" "token='?'" "queries redacts token"
assert_not_contains "$out" 'tok123' "queries no token"
assert_exit_code 2 "$ENTRY" queries --since abc

out=$("$ENTRY" merges --json 2>/dev/null)
assert_contains "$out" '"result_part":"20261224_1_5_1"' "merges result part"
assert_contains "$out" '"progress":"0.75"' "merges progress"

out=$("$ENTRY" mutations --json 2>/dev/null)
assert_contains "$out" '"mutation_id":"mutation_1"' "mutations id"
assert_not_contains "$out" '"command"' "mutations default omits command"
out=$("$ENTRY" mutations --full --json 2>/dev/null)
assert_contains "$out" "password='?'" "mutations redacts password"
assert_not_contains "$out" 'supersecret' "mutations no secret"

out=$("$ENTRY" parts analytics --json 2>/dev/null)
assert_contains "$out" '"active_parts":"4"' "parts count"
assert_contains "$out" '"rows":"5000000"' "parts rows"

out=$("$ENTRY" storage analytics --json 2>/dev/null)
assert_contains "$out" '"disk_bytes":"1073741824"' "storage disk bytes"
assert_contains "$out" '"compression_ratio":"2.00"' "storage compression ratio"
assert_contains "$out" '"parts":"4"' "storage parts"
assert_exit_code 2 "$ENTRY" storage 'bad;name'

out=$("$ENTRY" sync --json 2>/dev/null)
assert_contains "$out" '"replica_name":"replica1"' "sync replica name"
assert_contains "$out" '"absolute_delay":"0"' "sync absolute delay"
assert_contains "$out" '"total_replicas":"2"' "sync total replicas"
assert_not_contains "$out" 'relative_delay' "sync must not query removed relative_delay"

out=$("$ENTRY" slowqueries --json 2>/dev/null)
assert_contains "$out" '"duration_ms":"2000"' "slowqueries duration"
assert_not_contains "$out" '"query"' "slowqueries default omits query"
out=$("$ENTRY" slowqueries --full --json 2>/dev/null)
assert_contains "$out" "token='?'" "slowqueries redacts token"
assert_not_contains "$out" 'tok123' "slowqueries no token"
assert_exit_code 2 "$ENTRY" slowqueries --min-ms abc
assert_exit_code 2 "$ENTRY" slowqueries --since abc

out=$("$ENTRY" replicas --json 2>/dev/null)
assert_contains "$out" '"active_replicas":"2"' "replicas active"
assert_contains "$out" '"queue_size":"0"' "replicas queue"

out=$("$ENTRY" disks --json 2>/dev/null)
assert_contains "$out" '"name":"default"' "disks name"
assert_contains "$out" '"used_percent":"80"' "disks percent"

out=$("$ENTRY" users --json 2>/dev/null)
assert_contains "$out" '"name":"monitor"' "users user"
assert_contains "$out" '"kind":"role"' "users role"

assert_exit_code 3 "$ENTRY" status -i no-such
assert_exit_code 0 "$ENTRY" instance add badcred --host 127.0.0.1 --credential-file "$WORK/missing.cred"
assert_exit_code 3 "$ENTRY" status -i badcred
assert_not_contains "$(cat "$FAKE_LOG")" "chsecret" "credential not leaked in args"
