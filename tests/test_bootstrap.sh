#!/usr/bin/env bash
# 基础层：只 source bootstrap.sh 就能拿到领域 API 与注册表 API。
set -u
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test_helper.sh"

out=$(bash -c 'set -eu; . "$1/lib/bootstrap.sh"; declare -F clickhouse_conf >/dev/null; declare -F chtb_cmd >/dev/null; declare -F clickhouse_instance_file >/dev/null; declare -F clickhouse_query >/dev/null; declare -F clickhouse_tsv_lines_to_json >/dev/null; printf ok' _ "$TEST_ROOT" 2>/dev/null)
assert_eq "ok" "$out" "bootstrap exposes clickhouse_* and chtb_* APIs"

out=$(bash -c 'set -eu; . "$1/lib/bootstrap.sh"; clickhouse_conf CHTB_LOG_DIR "fallback"' _ "$TEST_ROOT" 2>/dev/null)
assert_eq "fallback" "$out" "clickhouse_conf falls back to default"
