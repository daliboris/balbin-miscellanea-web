#!/bin/sh
# Upload the text and/or the registers of the edition into the data package of the web app with xst; Bash version
# of upload-data.ps1, same behaviour. Help: sh scripts/upload-data.sh --help

usage() {
    cat <<'EOF'
Usage: sh scripts/upload-data.sh [options]

Upload the text and/or the registers of the edition into the data package of the web app with xst.

Prepares copies of the input data (_data) for the web as generate does
(XProc pipeline src/run/prepare-data.xpl in Morgana: indentation between elements removed,
duplicate xml:id made unique, no-break spaces in the Czech text) into
build/upload/<target>/data and uploads them with xst
(https://github.com/eXist-db/xst, npm install -g @existdb/xst):

  text       _data/text/*.xml          -> <DATA_COLLECTION>
  registers  _data/entities/*.xml      -> <DATA_COLLECTION>/registers
             (persons, noble-houses, places, organizations)

Existing documents of the same name are replaced; eXist-db indexes them on storing by the
collection.xconf of the data package, no reindex or ODD compilation is needed. The test document
(*.test.xml) is left out unless --with-test is given. After the upload the data are closed to
anonymous users with xst execute (src/xquery/set-data-permissions.xq, the collection of
the target put in; a copy in build/upload/<target>): readable only by the group tei
and DBAs, the landing page document public. xst stores new resources readable for
guest. The editor may change only the resources the upload created; replaced
documents keep their permissions and are only checked (an open one is an error, then
run install-packages or the query as a DBA).

The connection comes from an env file in the repository root, .env.<target> (see
.env.example): EXISTDB_SERVER (scheme, host and port only; xst always uses the path
/exist/xmlrpc), the editor account EDITOR_USER, EDITOR_PASS (a member of the group tei,
e.g. redaktor; without them EXISTDB_USER, EXISTDB_PASS), optionally DATA_COLLECTION,
the data collection of the data package (default
/db/apps/balbin-miscellanea-data/data). Installing the packages is the work of
install-packages with the admin account. An env file with APP_COLLECTION (used before
the data package) is refused. The account is handed to xst as the variables
EXISTDB_USER, EXISTDB_PASS of its environment, which win over the file (Node's
loadEnvFile keeps existing variables); EXISTDB_SERVER of the shell is removed.

Options:
  -t, --target NAME    name of the env file: .env.<NAME> in the repository root
                       (default: local, the development instance on localhost:8091;
                       e.g. production)
  -f, --env-file FILE  path of the env file; wins over --target
  -p, --part PART      what to upload: all (default), text, registers
  -w, --with-test      upload the test document of the print (*.test.xml) as well
  -n, --dry-run        prepare the copies and show what would be uploaded, without connecting
  -h, --help, -?       show this help and exit

Exit codes: 0 uploaded, 1 failure (Morgana, connection, upload), 2 bad arguments or env file.

Examples:
  sh scripts/upload-data.sh
  sh scripts/upload-data.sh --part registers --dry-run
  sh scripts/upload-data.sh --target production --part text
  sh scripts/upload-data.sh --env-file /d/secrets/balbin.env --with-test
EOF
}

TARGET=local
ENV_FILE=
PART=all
WITH_TEST=
DRY_RUN=

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help|-\?) usage; exit 0 ;;
        -t|--target) TARGET=$2; shift 2 ;;
        -f|--env-file) ENV_FILE=$2; shift 2 ;;
        -p|--part) PART=$2; shift 2 ;;
        -w|--with-test) WITH_TEST=1; shift ;;
        -n|--dry-run) DRY_RUN=1; shift ;;
        *) echo "upload-data: unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done

fail() { echo "upload-data: $1" >&2; exit "${2:-1}"; }

case "$PART" in all|text|registers) ;; *) fail "--part must be all, text or registers, not '$PART'" 2 ;; esac
case "$TARGET" in ''|*[!A-Za-z0-9_-]*) fail "invalid --target '$TARGET'" 2 ;; esac

ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/scripts/lib.sh"

[ -n "$ENV_FILE" ] || ENV_FILE="$ROOT/.env.$TARGET"
[ -f "$ENV_FILE" ] || fail "env file not found: $ENV_FILE (template: .env.example)" 2

# node on Windows needs Windows paths for its arguments
winpath() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else echo "$1"; fi; }
# Git Bash would turn the collection paths (/db/...) into Windows paths
export MSYS_NO_PATHCONV=1

# value of KEY in the env file (last occurrence, quotes removed); status 1 if missing
env_value() {
    line=$(grep -E "^[[:space:]]*$1[[:space:]]*=" "$ENV_FILE" | tail -n 1 | tr -d '\r') || return 1
    [ -n "$line" ] || return 1
    printf '%s' "$line" | sed -e 's/^[^=]*=[[:space:]]*//' -e 's/[[:space:]]*$//' \
        -e 's/^"\(.*\)"$/\1/' -e "s/^'\(.*\)'\$/\1/"
}

server=$(env_value EXISTDB_SERVER) || server=
case "$server" in ''|*CHANGE-ME*) fail "set EXISTDB_SERVER in $ENV_FILE" 2 ;; esac
# account of this script (editor, a member of the group tei): EDITOR_USER/EDITOR_PASS, otherwise EXISTDB_USER/EXISTDB_PASS
if env_value EDITOR_USER >/dev/null; then prefix=EDITOR; else prefix=EXISTDB; fi
account=$(env_value "${prefix}_USER") || account=
account_password=$(env_value "${prefix}_PASS") && [ -n "$account" ] ||
    fail "set EDITOR_USER and EDITOR_PASS (or EXISTDB_USER and EXISTDB_PASS) in $ENV_FILE (an empty password is 'EDITOR_PASS=')" 2
env_value APP_COLLECTION >/dev/null &&
    fail "APP_COLLECTION in $ENV_FILE is no longer used; the data live in the data package: replace it with DATA_COLLECTION=/db/apps/$DATA_APP/data (see .env.example)" 2
# data collection of the data package (defaults.data of the app)
collection=$(env_value DATA_COLLECTION) || collection=
collection=${collection:-/db/apps/$DATA_APP/data}
collection=${collection%/}
config=$(winpath "$ENV_FILE")

# xst without EXISTDB_SERVER of the shell (the file names the server)
# and with the account of this script, as variables that win over the file (docs/gotchas.md)
xst_clean() { env -u EXISTDB_SERVER EXISTDB_USER="$account" EXISTDB_PASS="$account_password" xst "$@"; }
echo "account: $account (${prefix}_USER)"

# 1. prepared copies, the same as generate puts into the data package (only the files of this run)
work="$ROOT/build/upload/$TARGET"
rm -rf "$work"
echo "Preparing the data in $work"
copy_data "$work" || fail "preparing the data failed"
data="$work/data"
# every input file must have its copy (a "morgana" that does nothing would go unnoticed)
for f in "$ROOT"/_data/text/*.xml; do
    [ -f "$data/$(basename "$f")" ] || fail "copy of $(basename "$f") missing in $data (Morgana failed?)"
done
for f in "$ROOT"/_data/entities/*.xml; do
    [ -f "$data/registers/$(basename "$f")" ] || fail "copy of $(basename "$f") missing in $data/registers (Morgana failed?)"
done

# 2. upload with xst: whole folders (a single file given to xst on Windows lands under a
# name with backslashes, docs/gotchas.md)
dry=
[ -n "$DRY_RUN" ] && dry=-d
if [ "$PART" = all ] || [ "$PART" = text ]; then
    if [ -n "$WITH_TEST" ]; then
        set -- upload --config "$config" -v "$(winpath "$data")" "$collection" -i '*.xml'
    else
        set -- upload --config "$config" -v "$(winpath "$data")" "$collection" -i '*.xml' -e '*.test.xml'
    fi
    [ -n "$dry" ] && set -- "$@" "$dry"
    printf '\nxst %s\n' "$*"
    xst_clean "$@" || fail "upload failed"
fi
if [ "$PART" = all ] || [ "$PART" = registers ]; then
    set -- upload --config "$config" -v "$(winpath "$data/registers")" "$collection/registers" -i '*.xml'
    [ -n "$dry" ] && set -- "$@" "$dry"
    printf '\nxst %s\n' "$*"
    xst_clean "$@" || fail "upload failed"
fi

# 3. close the data to anonymous users: xst stores new resources readable for guest
# (docs/development.md, section "Login"); the query with the collection of this target
query="$work/set-data-permissions.xq"
sed "s#\"/db/apps/$DATA_APP/data\"#\"$collection\"#" "$DATA_PERMISSIONS_QUERY" > "$query"
set -- execute --config "$config" -f "$(winpath "$query")"
printf '\nxst %s\n' "$*"
[ -n "$DRY_RUN" ] || xst_clean "$@" || fail "setting the data permissions failed"

if [ -z "$DRY_RUN" ]; then
    printf '\nOn the server:\n'
    for c in "$collection" "$collection/registers"; do
        xst_clean ls --config "$config" -l "$c" || fail "listing $c failed"
    done
fi
exit 0
