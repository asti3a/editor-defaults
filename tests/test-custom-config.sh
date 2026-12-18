#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$script_dir/.." && pwd)"
apply="$repo_root/bin/apply-editor-defaults.sh"
tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/editor-defaults-custom.XXXXXX")"
trap 'rm -rf -- "$tmp_dir"' EXIT

fail() {
  printf 'test failed: %s\n' "$*" >&2
  exit 1
}

custom="$tmp_dir/custom.json"
cat > "$custom" <<'JSON'
{
  "version": 1,
  "defaults": {
    "charset": "utf-8",
    "end_of_line": "lf",
    "insert_final_newline": true,
    "indent_style": "space",
    "indent_size": 3,
    "trim_trailing_whitespace": true
  },
  "overrides": [
    {
      "name": "Ruby",
      "pattern": "*.rb",
      "settings": {
        "indent_size": 2
      }
    }
  ]
}
JSON

"$apply" --target "$tmp_dir/out" --config "$custom" >/dev/null
grep -Fq 'indent_size = 3' "$tmp_dir/out/.editorconfig" || fail 'custom defaults missing'
grep -Fq '[*.rb]' "$tmp_dir/out/.editorconfig" || fail 'custom override missing'

printf 'custom config test passed\n'
