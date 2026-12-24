#!/usr/bin/env bash
#
# version 子命令：打印版本信息（stdout 只给数据，机器可读）。

cmd_version() {
  printf 'clickhousetoolbox %s (api v%s, shellkit %s)\n' \
    "${SK_VERSION:-dev}" \
    "$CHTB_API_VERSION" \
    "$(tr -d '[:space:]' <"${SHELLKIT_ROOT:-$CHTB_ROOT/vendor/shellkit}/VERSION" 2>/dev/null || printf 'dev')"
  return "$SK_OK"
}

chtb_cmd version "打印版本信息" "version" \
  --group "扩展与基础" --risk low
