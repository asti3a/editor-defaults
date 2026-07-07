#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$script_dir/.." && pwd)"
apply="$repo_root/bin/apply-editor-defaults.sh"
tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/editor-defaults-test.XXXXXX")"
trap 'rm -rf -- "$tmp_dir"' EXIT

fail() {
  printf 'test failed: %s\n' "$*" >&2
  exit 1
}

python3 -m json.tool "$repo_root/config/editor-defaults.json" >/dev/null
python3 -m json.tool "$repo_root/schema/editor-defaults.schema.json" >/dev/null

bash -n "$apply"
bash -n "$repo_root/tests/test-apply.sh"

dry_output="$("$apply" --target "$tmp_dir/dry" --dry-run)"
grep -Fq 'root = true' <<<"$dry_output" || fail 'dry run missing root'
grep -Fq '[*.py]' <<<"$dry_output" || fail 'dry run missing python section'
[[ ! -e "$tmp_dir/dry/.editorconfig" ]] || fail 'dry run wrote a file'

"$apply" --target "$tmp_dir/live" >/dev/null
out="$tmp_dir/live/.editorconfig"
[[ -f "$out" ]] || fail 'live run did not write .editorconfig'
grep -Fq 'indent_size = 4' "$out" || fail 'python indent size missing'
grep -Fq '[*.go]' "$out" || fail 'go section missing'

bad_config="$tmp_dir/bad.json"
printf '{"version": 1}\n' > "$bad_config"
if "$apply" --target "$tmp_dir/bad" --config "$bad_config" >/dev/null 2>&1; then
  fail 'invalid config was accepted'
fi

printf 'all tests passed\n'
