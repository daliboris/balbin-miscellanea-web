#!/bin/sh
# Print a document of the app to PDF as the print preview shows it (paged.js); Bash version of
# print-pdf.ps1, same behaviour. Help: sh scripts/print-pdf.sh --help

usage() {
    cat <<'EOF'
Usage: sh scripts/print-pdf.sh [options]

Print a document of the app to PDF as the print preview shows it (paged.js).

Loads the print HTML of the document (output "print" of balbin.odd, the styles of the
print preview and the paged.js polyfill of the app's pb-components version) in a headless
Edge or Chrome, waits until paged.js has finished the layout (the number of pages has not
changed for 4 s) and saves the PDF. For checking the print without the browser UI; the
browser's own --print-to-pdf does not wait for paged.js.

The browser logs in as a reader first (/api/login of the app, scripts/login.mjs).

Needs a running instance with the app (e.g. KEEP=1 sh scripts/generate.sh), Node 22+ and
Edge or Chrome. The work is done by scripts/print-pdf.mjs.

Options:
  -d, --document PATH  path of the document in the data collection of the app
                       (default: miscellanea-decas-ii-liber-i-00-19.test.xml, preface and
                       chapters I-III, quick)
  -o, --out FILE       PDF file to write (default: build/print/<name of the document>.pdf)
  -p, --port N         port of the instance on localhost (default: JINKS_PORT, otherwise 8091)
  -b, --browser EXE    path of Edge or Chrome (default: BROWSER, otherwise Edge or Chrome at
                       their usual install locations)
  -t, --timeout S      seconds to wait for paged.js (default: 600; the whole document takes
                       about 5 minutes)
  -r, --reader NAME    account the browser logs in with (pages and data may be read only
                       by the group tei) (default: READER_USER, otherwise tei, which exists
                       in the development instance)
  -R, --reader-password PW
                       password of the reader (default: READER_PASS, otherwise simple)
  -h, --help, -?       show this help and exit

Exit codes: 0 PDF written, 1 failure (server, browser, no pages, timeout), 2 bad arguments.

Examples:
  sh scripts/print-pdf.sh
  sh scripts/print-pdf.sh --document miscellanea-decas-ii-liber-i-00-19.xml --timeout 900
  sh scripts/print-pdf.sh --out /tmp/test.pdf --port 8093
EOF
}

DOCUMENT=miscellanea-decas-ii-liber-i-00-19.test.xml
OUT=
PORT=${JINKS_PORT:-8091}
BROWSER_EXE=
TIMEOUT=600
READER=${READER_USER:-tei}
READER_PASSWORD=${READER_PASS:-simple}

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help|-\?) usage; exit 0 ;;
        -d|--document) DOCUMENT=$2; shift 2 ;;
        -o|--out) OUT=$2; shift 2 ;;
        -p|--port) PORT=$2; shift 2 ;;
        -b|--browser) BROWSER_EXE=$2; shift 2 ;;
        -t|--timeout) TIMEOUT=$2; shift 2 ;;
        -r|--reader) READER=$2; shift 2 ;;
        -R|--reader-password) READER_PASSWORD=$2; shift 2 ;;
        *) echo "print-pdf: unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done

SCRIPTS=$(cd "$(dirname "$0")" && pwd)
ROOT=$(dirname "$SCRIPTS")
if [ -z "$OUT" ]; then
    name=$(basename "$DOCUMENT"); name=${name%.*}
    OUT="$ROOT/build/print/$name.pdf"
fi
# node on Windows needs Windows paths for its arguments
winpath() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else echo "$1"; fi; }

set -- "$(winpath "$SCRIPTS/print-pdf.mjs")" --document "$DOCUMENT" --out "$(winpath "$OUT")" \
    --port "$PORT" --timeout "$TIMEOUT" --reader "$READER" --reader-password "$READER_PASSWORD"
if [ -n "$BROWSER_EXE" ]; then
    set -- "$@" --browser "$BROWSER_EXE"
fi
exec node "$@"
