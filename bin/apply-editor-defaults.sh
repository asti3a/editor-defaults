#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: apply-editor-defaults.sh --target DIR [options]

Render .editorconfig from config/editor-defaults.json.

Options:
  -t, --target DIR   directory that receives .editorconfig
  -c, --config FILE  defaults JSON file
  -s, --schema FILE  JSON schema used for validation
      --dry-run      print the rendered file without writing it
  -h, --help         show this help
USAGE
}

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$script_dir/.." && pwd)"
target=""
config="$repo_root/config/editor-defaults.json"
schema="$repo_root/schema/editor-defaults.schema.json"
dry_run=0

while (($# > 0)); do
  case "$1" in
    -t|--target)
      (($# >= 2)) || die "missing value for $1"
      target="$2"
      shift 2
      ;;
    -c|--config)
      (($# >= 2)) || die "missing value for $1"
      config="$2"
      shift 2
      ;;
    -s|--schema)
      (($# >= 2)) || die "missing value for $1"
      schema="$2"
      shift 2
      ;;
    --dry-run)
      dry_run=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      die "unknown option: $1"
      ;;
  esac
done

[[ -n "$target" ]] || die "--target is required"
[[ -f "$config" ]] || die "config not found: $config"
[[ -f "$schema" ]] || die "schema not found: $schema"

python3 - "$config" "$schema" <<'PY'
import json
import sys
from pathlib import Path

config_path = Path(sys.argv[1])
schema_path = Path(sys.argv[2])

def fail(message):
    print(f'validation error: {message}', file=sys.stderr)
    raise SystemExit(1)

try:
    config = json.loads(config_path.read_text(encoding='utf-8'))
    schema = json.loads(schema_path.read_text(encoding='utf-8'))
except (OSError, json.JSONDecodeError) as exc:
    fail(str(exc))

if not isinstance(schema, dict) or schema.get('type') != 'object':
    fail('schema root must be an object')
for key in schema.get('required', []):
    if key not in config:
        fail(f'missing required key: {key}')
allowed = set(schema.get('properties', {}))
extra = set(config) - allowed
if extra:
    fail('unexpected keys: ' + ', '.join(sorted(extra)))
if config.get('version') != 1:
    fail('version must be 1')
defaults = config.get('defaults')
if not isinstance(defaults, dict):
    fail('defaults must be an object')
for key in schema['properties']['defaults'].get('required', []):
    if key not in defaults:
        fail(f'defaults missing required key: {key}')
if not isinstance(config.get('overrides'), list) or not config['overrides']:
    fail('overrides must be a non-empty array')
for index, item in enumerate(config['overrides'], start=1):
    if not isinstance(item, dict):
        fail(f'override {index} must be an object')
    for key in ('name', 'pattern', 'settings'):
        if key not in item:
            fail(f'override {index} missing {key}')
    if not isinstance(item['settings'], dict) or not item['settings']:
        fail(f'override {index} settings must be a non-empty object')
PY

mkdir -p -- "$target"
tmp_file="$(mktemp "${TMPDIR:-/tmp}/editorconfig.XXXXXX")"
trap 'rm -f -- "$tmp_file"' EXIT

python3 - "$config" > "$tmp_file" <<'PY'
import json
import sys

with open(sys.argv[1], encoding='utf-8') as handle:
    config = json.load(handle)

lines = ['root = true', '']
for key, value in config['defaults'].items():
    text = str(value).lower() if isinstance(value, bool) else str(value)
    lines.append(f'{key} = {text}')

for override in config['overrides']:
    lines.append('')
    lines.append('[' + override['pattern'] + ']')
    for key, value in override['settings'].items():
        text = str(value).lower() if isinstance(value, bool) else str(value)
        lines.append(f'{key} = {text}')

print('\n'.join(lines))
PY

if ((dry_run)); then
  printf '# dry run: %s\n' "$target/.editorconfig"
  cat -- "$tmp_file"
else
  mv -- "$tmp_file" "$target/.editorconfig"
  trap - EXIT
  printf 'wrote %s\n' "$target/.editorconfig"
fi
