#!/usr/bin/env bash
# clickhouse 0.5.0 备份恢复测试：mock clickhouse-client，验证 BACKUP/RESTORE、manifest/演练/生产保护与凭证隔离。
set -u
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test_helper.sh"

ENTRY="$TEST_ROOT/bin/clickhousetoolbox"
WORK=$(tmpdir)
export HOME="$WORK/home"
mkdir -p "$HOME" "$WORK/bin"
export CHTB_LOG_DIR="$WORK/logs"
export CHTB_BACKUP_DIR="$WORK/backups"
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
  BACKUP\ DATABASE*)
    [ "${MOCK_BACKUP_FAIL:-0}" = "1" ] && exit 1
    printf 'BACKUP_ACCEPTED\n'
    ;;
  RESTORE\ DATABASE*)
    [ "${MOCK_RESTORE_FAIL:-0}" = "1" ] && exit 1
    printf 'RESTORE_ACCEPTED\n'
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

bk=$("$ENTRY" backup create --disk backups --name nightly 2>/dev/null | awk 'NF { last=$0 } END { print last }')
assert_true test -d "$bk"
assert_true test -f "$bk/manifest.json"
assert_contains "$(cat "$bk/manifest.json")" '"database":"analytics"' "backup manifest database"
assert_contains "$(cat "$bk/manifest.json")" '"disk":"backups"' "backup manifest disk"
assert_contains "$(cat "$bk/manifest.json")" '"name":"nightly"' "backup manifest name"
log=$(cat "$FAKE_LOG")
assert_contains "$log" "BACKUP DATABASE" "backup sql invoked"
assert_contains "$log" "Disk('backups', 'nightly')" "backup sql uses disk/name"
assert_not_contains "$log" "chsecret" "backup args/log no secret"
assert_exit_code 0 "$ENTRY" backup verify "$bk"
out=$("$ENTRY" backup list 2>/dev/null)
assert_contains "$out" "chbackup-" "backup list"
assert_exit_code 3 "$ENTRY" backup verify "$WORK/no-such"

out=$("$ENTRY" restore "$bk" 2>/dev/null)
assert_contains "$out" "mode: dry-run" "restore dry-run"
assert_contains "$out" "disk: backups" "restore dry-run disk"
assert_contains "$out" "name: nightly" "restore dry-run name"
assert_exit_code 3 "$ENTRY" restore "$bk" --apply
assert_exit_code 0 "$ENTRY" restore "$bk" --apply --yes
log=$(cat "$FAKE_LOG")
assert_contains "$log" "RESTORE DATABASE" "restore sql invoked"
assert_contains "$log" "Disk('backups', 'nightly')" "restore sql uses disk/name"
assert_not_contains "$log" "chsecret" "restore args/log no secret"

assert_exit_code 1 env MOCK_BACKUP_FAIL=1 "$ENTRY" backup create --name failbak
assert_exit_code 4 env MOCK_RESTORE_FAIL=1 "$ENTRY" restore "$bk" --apply --yes
assert_exit_code 0 "$ENTRY" instance add nodb --host 127.0.0.1
assert_exit_code 3 "$ENTRY" backup create -i nodb
assert_exit_code 2 "$ENTRY" backup create --disk 'bad;disk'
assert_exit_code 2 "$ENTRY" backup create --name 'bad;name'

bk2=$("$ENTRY" backup create --name tampered 2>/dev/null | awk 'NF { last=$0 } END { print last }')
printf '{"instance":"demo","database":"bad;name","disk":"backups","name":"n1"}\n' >"$bk2/manifest.json"
assert_exit_code 5 "$ENTRY" backup verify "$bk2"

assert_exit_code 0 "$ENTRY" instance add prod --host 10.0.0.1 --port 8123 --user monitor --database analytics --credential-file "$CRED" --env production
pbk=$("$ENTRY" backup create -i prod --name prodnight 2>/dev/null | awk 'NF { last=$0 } END { print last }')
assert_exit_code 3 "$ENTRY" restore "$pbk" -i prod --apply --yes
assert_exit_code 0 "$ENTRY" restore "$pbk" -i prod --apply --yes --confirm-production prod
