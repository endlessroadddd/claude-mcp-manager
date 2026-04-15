#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_BIN="${CLAUDE_BIN:-claude}"
DEFAULT_SCOPE="user"
DEFAULT_ENV_FILE="$SCRIPT_DIR/.env"
DEFAULT_CONFIG_FILE="$SCRIPT_DIR/servers.conf"

usage() {
  cat <<'EOF'
Usage:
  ./register-mcps.sh [--env NAME] [--env-file PATH] [--config PATH] [--scope SCOPE] [--dry-run]

Examples:
  ./register-mcps.sh
  ./register-mcps.sh --env prod
  ./register-mcps.sh --env-file .env.backup --config servers.conf
  ./register-mcps.sh --dry-run

Options:
  --env NAME       Load .env.NAME from the repository root.
  --env-file PATH  Load a specific env file.
  --config PATH    Load a specific server config file. Default: ./servers.conf
  --scope SCOPE    Default MCP scope passed to claude mcp add -s. Default: user
  --dry-run        Print commands without changing Claude Code config.
  -h, --help       Show this help message.
EOF
}

trim() {
  local value="${1:-}"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "$value"
}

print_command() {
  printf '  '
  printf '%q ' "$@"
  printf '\n'
}

env_file="$DEFAULT_ENV_FILE"
config_file="$DEFAULT_CONFIG_FILE"
scope="$DEFAULT_SCOPE"
dry_run=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --env)
      [[ $# -ge 2 ]] || { echo "Missing value for --env" >&2; usage; exit 1; }
      env_file="$SCRIPT_DIR/.env.$2"
      shift 2
      ;;
    --env-file)
      [[ $# -ge 2 ]] || { echo "Missing value for --env-file" >&2; usage; exit 1; }
      env_file="$2"
      shift 2
      ;;
    --config)
      [[ $# -ge 2 ]] || { echo "Missing value for --config" >&2; usage; exit 1; }
      config_file="$2"
      shift 2
      ;;
    --scope)
      [[ $# -ge 2 ]] || { echo "Missing value for --scope" >&2; usage; exit 1; }
      scope="$2"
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
      echo "Unknown argument: $1" >&2
      usage
      exit 1
      ;;
  esac
done

if [[ ! -f "$env_file" ]]; then
  echo "Env file not found: $env_file" >&2
  exit 1
fi

if [[ ! -f "$config_file" ]]; then
  echo "Config file not found: $config_file" >&2
  exit 1
fi

if (( dry_run == 0 )) && ! command -v "$CLAUDE_BIN" >/dev/null 2>&1; then
  echo "Claude CLI not found: $CLAUDE_BIN" >&2
  echo "Install Claude Code CLI or set CLAUDE_BIN to the correct binary." >&2
  exit 1
fi

set -a
source "$env_file"
set +a

created=0
skipped=0
failed=0
line_no=0

echo "Using env file: $env_file"
echo "Using config file: $config_file"
echo "Default scope: $scope"
echo

while IFS='|' read -r raw_name raw_url raw_secret_env raw_header_name raw_header_prefix raw_scope; do
  line_no=$((line_no + 1))

  raw_name="${raw_name%$'\r'}"
  raw_url="${raw_url%$'\r'}"
  raw_secret_env="${raw_secret_env%$'\r'}"
  raw_header_name="${raw_header_name%$'\r'}"
  raw_header_prefix="${raw_header_prefix%$'\r'}"
  raw_scope="${raw_scope%$'\r'}"

  name="$(trim "$raw_name")"
  [[ -z "$name" ]] && continue
  [[ "$name" == \#* ]] && continue

  url="$(trim "$raw_url")"
  secret_env_var="$(trim "$raw_secret_env")"
  header_name="$(trim "$raw_header_name")"
  header_prefix="$(trim "$raw_header_prefix")"
  server_scope="$(trim "$raw_scope")"

  if [[ -z "$url" ]]; then
    echo "Line $line_no: missing URL for server '$name'" >&2
    failed=$((failed + 1))
    continue
  fi

  if [[ -z "$server_scope" ]]; then
    server_scope="$scope"
  fi

  add_cmd=("$CLAUDE_BIN" mcp add -s "$server_scope" -t http "$name" "$url")

  if [[ -n "$secret_env_var" ]]; then
    secret_value="${!secret_env_var:-}"
    if [[ -z "$secret_value" ]]; then
      echo "Skipping $name: env var '$secret_env_var' is empty."
      echo "-----------------------------"
      skipped=$((skipped + 1))
      continue
    fi

    if [[ -z "$header_name" ]]; then
      header_name="Authorization"
    fi

    if [[ -z "$header_prefix" ]]; then
      header_value="${header_name}: ${secret_value}"
    else
      header_value="${header_name}: ${header_prefix} ${secret_value}"
    fi

    add_cmd+=(--header "$header_value")
  fi

  echo "Rebuilding MCP: $name"

  if (( dry_run == 1 )); then
    print_command "$CLAUDE_BIN" mcp remove "$name"
    print_command "${add_cmd[@]}"
    created=$((created + 1))
    echo "-----------------------------"
    continue
  fi

  "$CLAUDE_BIN" mcp remove "$name" >/dev/null 2>&1 || true

  if "${add_cmd[@]}"; then
    created=$((created + 1))
    echo "Done: $name"
  else
    failed=$((failed + 1))
    echo "Failed: $name" >&2
  fi

  echo "-----------------------------"
done < "$config_file"

echo
echo "Summary"
echo "  processed: $created"
echo "  skipped:   $skipped"
echo "  failed:    $failed"

if (( dry_run == 1 )); then
  echo
  echo "Dry run finished. No Claude Code config was changed."
fi

if (( failed > 0 )); then
  exit 1
fi
