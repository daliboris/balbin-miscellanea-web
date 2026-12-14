#!/bin/sh
# Generate or update the data package apps/balbin-miscellanea-data and the web app
# apps/balbin-miscellanea with Jinks (docs/development.md). Keep in sync with generate.ps1.
set -e

usage() {
    cat <<'EOF'
Usage: sh scripts/generate.sh [-h|--help|-?]

Generate or update the data package apps/balbin-miscellanea-data and the web app
apps/balbin-miscellanea with Jinks.

The edition consists of two packages installed side by side: the data package
balbin-miscellanea-data (profile data-package: text, registers, index configuration;
collection /db/apps/balbin-miscellanea-data/data) and the web app balbin-miscellanea
(display; reads the data from the data package, defaults.data in its config.json).
Every run starts a fresh development instance (docker container balbin-miscellanea-jinks
with a new volume; admin with an empty password; bound to 127.0.0.1 only):
  1. Jinks from the local clone (must be on the latest origin/main) and the libraries
     go into docker/jinks/xar; the Jinks XAR is built when missing.
  2. The input data (_data/text, _data/entities) are copied into the source of the
     data package (data/, data/registers/; not in git), prepared by
     the XProc pipeline src/run/prepare-data.xpl (indentation removed, duplicate
     xml:id made unique, no-break spaces in the Czech text);
     the own landing page document (src/landing/landing.xml) is copied there too
     (as data/landing/landing.xml).
  3. The accounts of the edition (_data/users/balbin-users.xar, not in git; groups
     redaction, administration, annotation, translation and their users) are installed
     before the data package, as on the server (install-packages --part users); without
     the file a warning, and the instance has only the accounts of TEI Publisher
     (tei/simple). The installation skips groups and users that exist.
     For each package, the data package first: on the first run (no .jinks.json in
     its folder) "jinks create -c config.json", the generated package is copied into
     apps/<package> without overwriting files that already exist there (own files).
  4. Each package is built with Ant and installed as is, then updated with
     "jinks update -c config.json --sync" (account tei/simple of the local instance);
     changed files come back into apps/<package>. The ODDs of the app are compiled.
     The data are closed to anonymous users (src/xquery/set-data-permissions.xq: group
     tei, the landing page document public).
  5. The pages of the app are checked as the reader tei/simple (HTTP status and error
     pages), the access of an anonymous user (start page 200, other pages 302, fragments
     and data 401) and exist.log.
  6. With PRINT_PDF=1: the test document is printed as the print preview lays it out
     (paged.js) into build/print/miscellanea-decas-ii-liber-i-00-19.test.pdf
     (scripts/print-pdf.sh; needs Node 22+ and Edge or Chrome).
Logs: build/<package>-create.log, build/<package>-update.log, build/fix-odds.json,
build/check.html (last page checked).

Options:
  -h, --help, -?   show this help and exit

Environment:
  JINKS_DIR    local clone of https://github.com/eeditiones/jinks
               (default /v/Projekty/Github/e-editiones/jinks)
  JINKS_PORT   port of the instance on localhost (default 8091)
  KEEP=1       leave the instance running afterwards (development, jinks watch, xst);
               default: container and volume are removed
  PRINT_PDF=1  print the test document to PDF after the checks (step 6); default: off
  READER_USER, READER_PASS
               account of the page checks (default tei/simple)

Requires on PATH: git, docker, ant, curl, npm/npx, morgana (MorganaXProc-IIIse); with PRINT_PDF=1 node.

Exit codes: 0 success, 1 failure (generation, sync, ODD, permissions, page or access
check, or PDF of the print), 2 wrong arguments.

Examples:
  sh scripts/generate.sh
  KEEP=1 sh scripts/generate.sh
  PRINT_PDF=1 sh scripts/generate.sh
  JINKS_PORT=8093 KEEP=1 sh scripts/generate.sh
EOF
}

case "${1:-}" in
    -h|--help|-\?) usage; exit 0 ;;
    "") ;;
    *) usage >&2; exit 2 ;;
esac

ROOT=$(cd "$(dirname "$0")/.." && pwd)
JINKS_PORT=${JINKS_PORT:-8091}
NAME=balbin-miscellanea-jinks
BASE=http://localhost:$JINKS_PORT/exist
USER_NAME=admin
PASSWORD=
. "$ROOT/scripts/lib.sh"
DIR=$ROOT/apps/$APP
DATA_DIR=$ROOT/apps/$DATA_APP
EXPORT=$ROOT/build/jinks-apps
mkdir -p "$ROOT/build"

# 1. Jinks on the latest main branch, libraries, fresh instance
prepare_jinks
FRESH=1 start_jinks "$NAME" "$JINKS_PORT" "$EXPORT"
log_start=$(log_lines "$NAME")

# CLI output without colours and progress lines
cli_log() { sed 's/\x1b\[[0-9;]*m//g' | grep -v '^- Syncing\|─' | tee "$1"; }

# create (first run), build, install, regenerate and sync back package $1 (apps/$1);
# logs build/<package>-create.log, build/<package>-update.log
update_package() {
    pkg=$1
    pkg_dir=$ROOT/apps/$pkg
    # first run: create the package in Jinks and copy it into the source (no-clobber)
    if [ ! -f "$pkg_dir/.jinks.json" ]; then
        echo "create $pkg"
        (cd "$pkg_dir" && jinks create -q -c config.json -s "$BASE/apps/jinks" -u tei -p simple < /dev/null) 2>&1 \
            | cli_log "$ROOT/build/$pkg-create.log"
        wait_for "/db/apps/$pkg" 60
        rm -rf "${EXPORT:?}/$pkg"
        echo "export: $(echo "count(file:sync('/db/apps/$pkg', '/apps/$pkg', map { 'indent': false() })//file:update)" | xq) files"
        cp -rn "$EXPORT/$pkg/." "$pkg_dir/"
        rm -rf "${EXPORT:?}/$pkg"
    fi
    # install the source as is, regenerate from config.json and sync back
    (cd "$pkg_dir" && ant -q >/dev/null)
    xar=$(ls -t "$pkg_dir"/build/$pkg-*.xar | head -1)
    # after "jinks create" the same version is installed already; a XAR of the same version
    # would be skipped (docs/gotchas.md)
    echo "remove $pkg: $(remove_package "$pkg")"
    echo "install $pkg: $(install_xar "$xar")"
    echo "update $pkg"
    # account tei: /api/source of Jinks (used by --sync) requires the group tei, admin is not
    # in it; tei/simple exists only in this local instance (docs/gotchas.md)
    (cd "$pkg_dir" && jinks update -q -c config.json --sync -s "$BASE/apps/jinks" -u tei -p simple < /dev/null) 2>&1 \
        | cli_log "$ROOT/build/$pkg-update.log"
    grep -q 'Sync completed with' "$ROOT/build/$pkg-update.log" && { echo "sync of $pkg failed" >&2; exit 1; }
    # --sync takes only the files the generator reports; the package descriptors are not
    # reported (docs/gotchas.md)
    for f in repo.xml expath-pkg.xml; do
        curl -sS -f -u "$USER_NAME:$PASSWORD" "$BASE/rest/db/apps/$pkg/$f" -o "$pkg_dir/$f"
    done
    clean_installed "$pkg_dir"
    write_existdb_json "$pkg_dir" "$pkg"
}

# 2. input data into the source of the data package
copy_data "$DATA_DIR"
copy_landing "$ROOT/src/landing/landing.xml" "$DATA_DIR"

# 3. the accounts before the data package, as on the server (install-packages --part users)
if [ -f "$USERS_XAR" ]; then
    echo "install balbin-users: $(install_xar "$USERS_XAR")"
    [ "$(echo "sm:group-exists('redaction')" | xq)" = true ] ||
        { echo "accounts not created: group redaction missing (post-install of balbin-users)" >&2; exit 1; }
else
    echo "WARNING: $USERS_XAR not found (not in git): only the accounts of TEI Publisher (tei/simple)" >&2
fi

# 3.-4. data package first (the app reads its data), then the app
update_package "$DATA_APP"
update_package "$APP"
# compile the ODDs: post-install of the XAR used the generated configuration from before
# the update, and jinks update runs no install scripts (docs/gotchas.md)
compile_odds "$APP" "$ROOT/build/fix-odds.json" || { echo "ODD compilation failed: build/fix-odds.json" >&2; exit 1; }
# close the data to anonymous users: neither the installation nor jinks update set these
# permissions (docs/development.md, section "Login")
echo "data permissions:"
set_data_permissions || { echo "setting the data permissions failed (above)" >&2; exit 1; }

# 5. check pages and log
failed=0
check_app "$APP" "$ROOT/build/check.html" || failed=1
check_guest || failed=1
check_log "$NAME" "$log_start" || { echo "ERROR lines in exist.log (above)"; failed=1; }

# 6. PDF of the print (paged.js) of the test document
if [ "${PRINT_PDF:-}" = "1" ]; then
    sh "$ROOT/scripts/print-pdf.sh" --port "$JINKS_PORT" || { echo "PDF of the print failed (above)"; failed=1; }
fi

echo "Jinks commit used: $HEAD_COMMIT (record it in docs/changes.md)"
if [ "${KEEP:-}" = "1" ]; then
    echo "instance kept: $BASE/apps/$APP/"
else
    docker rm -f "$NAME" >/dev/null
    docker volume rm "$NAME-db" >/dev/null
fi
exit $failed
