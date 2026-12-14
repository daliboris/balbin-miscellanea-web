#!/bin/sh
# Check the prefetch of the previous / next register entry and the page cache in a headless
# browser; Bash version of test-prefetch.ps1, same behaviour. Help: sh scripts/test-prefetch.sh --help

usage() {
    cat <<'EOF'
Usage: sh scripts/test-prefetch.sh [options]

Check the prefetch of the previous / next register entry and the page cache in a headless
browser.

Empties the page cache of the app (modules/page-cache.xql), opens a register entry in a
headless Edge or Chrome, waits while the browser prefetches the neighbouring entries
(<link rel="prefetch"> of the block toolbar in templates/balbin-blocks.html), then follows
the link "Další" and lists the requests of the entry pages with their times and the header
X-Page-Cache. The check passes when the entry has prefetch links, the browser requested
each of them as a prefetch (Sec-Purpose: prefetch) and the next entry came from the page
cache (hit).

The browser logs in as a reader first (/api/login of the app, scripts/login.mjs).

Needs a running instance with the app (e.g. KEEP=1 sh scripts/generate.sh), Node 22+ and
Edge or Chrome. The work is done by scripts/test-prefetch.mjs.

Options:
  -e, --entry PATH     path of the entry page in the app (default: people/wikidata-Q868)
  -p, --port N         port of the instance on localhost (default: JINKS_PORT, otherwise 8091)
  -b, --browser EXE    path of Edge or Chrome (default: BROWSER, otherwise Edge or Chrome at
                       their usual install locations)
  -w, --wait S         seconds to wait after the load of the entry before following "Další"
                       (default: 6; the prefetch renders two pages, ~2 s)
  -n, --no-clear       keep the page cache instead of emptying it first (the entry and its
                       neighbours may then be hits already)
  -u, --user NAME      eXist-db user who empties the cache (needs the cache module)
                       (default: EXISTDB_USER, otherwise admin)
  -P, --password PW    password of the user (default: EXISTDB_PASS, otherwise empty, the
                       development instance)
  -r, --reader NAME    account the browser logs in with (pages and data may be read only
                       by the group tei) (default: READER_USER, otherwise tei, which exists
                       in the development instance)
  -R, --reader-password PW
                       password of the reader (default: READER_PASS, otherwise simple)
  -h, --help, -?       show this help and exit

Exit codes: 0 check passed, 1 check failed or error (server, browser), 2 bad arguments.

Examples:
  sh scripts/test-prefetch.sh
  sh scripts/test-prefetch.sh --entry places/wikidata-Q1085 --wait 10
  sh scripts/test-prefetch.sh --port 8093 --no-clear
EOF
}

ENTRY=people/wikidata-Q868
PORT=${JINKS_PORT:-8091}
BROWSER_EXE=
WAIT=6
CLEAR=true
USER_NAME=${EXISTDB_USER:-admin}
PASSWORD=${EXISTDB_PASS:-}
READER=${READER_USER:-tei}
READER_PASSWORD=${READER_PASS:-simple}

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help|-\?) usage; exit 0 ;;
        -e|--entry) ENTRY=$2; shift 2 ;;
        -p|--port) PORT=$2; shift 2 ;;
        -b|--browser) BROWSER_EXE=$2; shift 2 ;;
        -w|--wait) WAIT=$2; shift 2 ;;
        -n|--no-clear) CLEAR=false; shift ;;
        -u|--user) USER_NAME=$2; shift 2 ;;
        -P|--password) PASSWORD=$2; shift 2 ;;
        -r|--reader) READER=$2; shift 2 ;;
        -R|--reader-password) READER_PASSWORD=$2; shift 2 ;;
        *) echo "test-prefetch: unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done

SCRIPTS=$(cd "$(dirname "$0")" && pwd)
# node on Windows needs Windows paths for its arguments
winpath() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else echo "$1"; fi; }

set -- "$(winpath "$SCRIPTS/test-prefetch.mjs")" --entry "$ENTRY" --port "$PORT" --wait "$WAIT" \
    --clear "$CLEAR" --user "$USER_NAME" --password "$PASSWORD" --reader "$READER" \
    --reader-password "$READER_PASSWORD"
if [ -n "$BROWSER_EXE" ]; then
    set -- "$@" --browser "$BROWSER_EXE"
fi
exec node "$@"
