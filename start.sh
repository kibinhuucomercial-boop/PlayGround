#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
PORT="${PORT:-3000}"
META_DIR="${OPENCODE_WEB_DIR:-${RUNNER_TEMP:-/tmp}/omgithub-web}"

if [[ ! "$PORT" =~ ^[0-9]+$ ]] || (( PORT < 1 || PORT > 65535 )); then
  echo "PORT must be an integer from 1 to 65535 (got: $PORT)." >&2
  exit 1
fi

run_timed() {
  /usr/bin/time -p "$@"
}

cd "$PROJECT_DIR"

if [[ -f package.json ]]; then
  if [[ -f package-lock.json || -f npm-shrinkwrap.json ]]; then
    run_timed npm ci --no-audit --no-fund
  else
    run_timed npm install --no-audit --no-fund
  fi

  if run_timed node -e 'const p=require("./package.json"); process.exit(p.scripts?.build ? 0 : 1)'; then
    run_timed npm run build
  fi
fi

BUILT_DIR=""
if [[ -n "${BUILD_DIR:-}" ]]; then
  if [[ "$BUILD_DIR" = /* ]]; then
    BUILT_DIR="$(realpath -m "$BUILD_DIR")"
  else
    BUILT_DIR="$(realpath -m "$PROJECT_DIR/$BUILD_DIR")"
  fi
  case "$BUILT_DIR/" in
    "$PROJECT_DIR/"*) ;;
    *) echo "BUILD_DIR must resolve inside PROJECT_DIR." >&2; exit 1 ;;
  esac
  [[ -f "$BUILT_DIR/index.html" ]] || { echo "No index.html in BUILD_DIR=$BUILT_DIR." >&2; exit 1; }
else
  for candidate in dist build out .; do
    if [[ -f "$PROJECT_DIR/$candidate/index.html" ]]; then
      BUILT_DIR="$(realpath "$PROJECT_DIR/$candidate")"
      break
    fi
  done
fi

if [[ -z "$BUILT_DIR" ]]; then
  echo "No static app found. Provide index.html or a package.json build that creates dist/, build/, or out/." >&2
  exit 1
fi

case "$BUILT_DIR/" in
  "$PROJECT_DIR/"*) ;;
  *) echo "Built output must be inside PROJECT_DIR." >&2; exit 1 ;;
esac

run_timed mkdir -p "$META_DIR"
run_timed node -e 'const fs=require("node:fs"); const path=require("node:path"); const project=path.resolve(process.argv[1]); const directory=path.resolve(process.argv[2]); if(directory!==project && !directory.startsWith(project+path.sep)) throw new Error("Built output must be inside project directory"); fs.writeFileSync(process.argv[3], JSON.stringify({project,directory}));' "$PROJECT_DIR" "$BUILT_DIR" "$META_DIR/deployment-output.json"

if [[ ! -f "$BUILT_DIR/index.html" ]]; then
  echo "Built output lost index.html: $BUILT_DIR" >&2
  exit 1
fi

cd "$BUILT_DIR"
echo "Serving $BUILT_DIR on 0.0.0.0:$PORT"
exec /usr/bin/time -p python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$BUILT_DIR"
