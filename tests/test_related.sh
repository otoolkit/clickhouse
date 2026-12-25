#!/usr/bin/env bash
# related 命令测试：验证人类输出、JSON 契约与 deps 安装状态检测（离线）。
set -u
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test_helper.sh"

ENTRY="$TEST_ROOT/bin/clickhousetoolbox"
WORK=$(mktemp -d "${TMPDIR:-/tmp}/otoolkit-related.XXXXXX")
trap 'rm -rf "$WORK"' EXIT HUP INT TERM
export HOME="$WORK/home"
mkdir -p "$HOME"

out=$(env -u OTOOLKIT_DEPS_DIR "$ENTRY" related 2>/dev/null)
assert_contains "$out" "相关工具箱" "related human output"

out=$(env -u OTOOLKIT_DEPS_DIR "$ENTRY" related --json 2>/dev/null)
assert_contains "$out" '"toolbox":"clickhousetoolbox"' "related json toolbox"
assert_contains "$out" '"related":[' "related json array"
assert_contains "$out" '"cli":"linuxtoolbox"' "related json contains expected cli"
assert_contains "$out" '"name":"deps","cli":"","installed":false' "deps reported missing by default"

mkdir -p "$HOME/.local/share/otoolkit-deps/bin"
out=$(env -u OTOOLKIT_DEPS_DIR "$ENTRY" related --json 2>/dev/null)
assert_contains "$out" '"name":"deps","cli":"","installed":true' "deps detected from home install"

WORK_DEPS="$WORK/deps"
mkdir -p "$WORK_DEPS/bin" "$WORK/home2"
out=$(env -u OTOOLKIT_DEPS_DIR HOME="$WORK/home2" OTOOLKIT_DEPS_DIR="$WORK_DEPS" "$ENTRY" related --json 2>/dev/null)
assert_contains "$out" '"toolbox":"clickhousetoolbox"' "related json toolbox under explicit deps dir"
assert_contains "$out" '"name":"deps","cli":"","installed":true' "deps detected from OTOOLKIT_DEPS_DIR"
