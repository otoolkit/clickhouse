#!/usr/bin/env bash
#
# bootstrap.sh —— ClickHouseToolbox 基础层入口（给别人引用的唯一入口）。
# 只装配能力，不装配界面；公开 API（clickhouse_* / chtb_*）破坏性改动会升 CHTB_API_VERSION。

__chtb_self=${BASH_SOURCE[0]}
while [ -L "$__chtb_self" ]; do
  __chtb_linkdir=$(cd -P "$(dirname "$__chtb_self")" &>/dev/null && pwd)
  __chtb_self=$(readlink "$__chtb_self")
  case "$__chtb_self" in
    /*) ;;
    *) __chtb_self="$__chtb_linkdir/$__chtb_self" ;;
  esac
done
CHTB_ROOT="$(cd -P "$(dirname "$__chtb_self")/.." &>/dev/null && pwd)"
export CHTB_ROOT
unset __chtb_self __chtb_linkdir

CHTB_HOME="${CHTB_HOME:-$CHTB_ROOT}"
export CHTB_HOME

CHTB_API_VERSION=1
export CHTB_API_VERSION

. "$CHTB_ROOT/lib/find_shellkit.sh"
if ! load_shellkit "$CHTB_ROOT" "$CHTB_HOME"; then
  return 3 2>/dev/null || exit 3
fi

. "$CHTB_ROOT/lib/clickhouse.sh"
. "$CHTB_ROOT/lib/clickhouse_query.sh"
. "$CHTB_ROOT/lib/registry.sh"

if ! declare -F _t >/dev/null 2>&1; then
  _t() { printf '%s' "${1:-}"; }
fi
