# Shared helpers for the scripts (sourced, POSIX sh). Keep in sync with lib.ps1.
# Taken over from the project kramarske-pisne (scripts/lib.sh) and reduced.
#
#   ROOT      repository root (set by the calling script)
#   BASE      base URL of eXist-db, default http://localhost:8080/exist
#   USER_NAME user for REST/API calls, default admin
#   PASSWORD  password (default: empty)

BASE=${BASE:-http://localhost:8080/exist}
USER_NAME=${USER_NAME:-admin}
PASSWORD=${PASSWORD:-}

APP=balbin-miscellanea
# data package of the app: text, registers, index configuration (docs/development.md)
DATA_APP=balbin-miscellanea-data
# package of the accounts (groups and users; not in git, it holds the passwords)
USERS_XAR="$ROOT/_data/users/balbin-users.xar"

# run XQuery from stdin via REST as $USER_NAME, print the result
xq() {
    q=$(cat)
    curl -sS -u "$USER_NAME:$PASSWORD" -H 'Content-Type: application/xml' --data-binary @- \
        "$BASE/rest/db" <<XML
<query xmlns="http://exist.sourceforge.net/NS/exist" wrap="no" method="adaptive"><text><![CDATA[$q]]></text></query>
XML
}

# wait until eXist-db answers and the given collection exists (e.g. an installed app)
wait_for() {
    path=$1; tries=${2:-120}
    i=0
    until [ "$(curl -s -o /dev/null -w '%{http_code}' -u "$USER_NAME:$PASSWORD" "$BASE/rest$path")" = "200" ]; do
        i=$((i + 1))
        [ "$i" -ge "$tries" ] && { echo "timeout waiting for $path" >&2; return 1; }
        sleep 2
    done
}

# upload a XAR into the database and install (or upgrade) it
install_xar() {
    f=$1; n=$(basename "$f")
    curl -sS -f -u "$USER_NAME:$PASSWORD" -X PUT -H 'Content-Type: application/expath+xar' \
        --data-binary "@$f" "$BASE/rest/db/system/install-xar/$n" -o /dev/null
    echo "serialize(repo:install-and-deploy-from-db('/db/system/install-xar/$n'))" | xq
    echo
}

# remove an installed package by its abbrev (undeploy + remove, as Jinks does); a XAR of
# the same version would otherwise be skipped by install_xar (docs/gotchas.md)
remove_package() {
    echo "let \$name := (repo:list()[ends-with(., '/$1')], repo:list()[. = '$1'])[1] return if (\$name) then (serialize(repo:undeploy(\$name)), repo:remove(\$name)) else 'not installed'" | xq
    echo
}

# --- Jinks development instance ------------------------------------------------------------
#   JINKS_DIR   local clone of https://github.com/eeditiones/jinks (main branch)
JINKS_DIR=${JINKS_DIR:-/v/Projekty/Github/e-editiones/jinks}
JINKS_IMAGE=balbin-miscellanea-jinks

# check that the Jinks clone is on the latest main, download the libraries and build
# the Jinks XAR into docker/jinks/xar; sets HEAD_COMMIT
prepare_jinks() {
    XAR_DIR=$ROOT/docker/jinks/xar
    PUBLIC=https://exist-db.org/exist/apps/public-repo/public
    # library versions; keep in sync with Initialize-Jinks in lib.ps1
    ROASTER=1.12.1
    JWT=2.0.1
    CRYPTO=6.0.1
    TEI_PUBLISHER_LIB=6.1.2
    JINKS_TEMPLATES=1.4.2

    git -C "$JINKS_DIR" fetch -q origin
    HEAD_COMMIT=$(git -C "$JINKS_DIR" rev-parse HEAD)
    MAIN_COMMIT=$(git -C "$JINKS_DIR" rev-parse origin/main)
    if [ "$HEAD_COMMIT" != "$MAIN_COMMIT" ]; then
        echo "Jinks clone is at $HEAD_COMMIT, origin/main is $MAIN_COMMIT." >&2
        echo "Update the clone (git -C $JINKS_DIR pull) and run again." >&2
        exit 1
    fi
    echo "Jinks main @ $HEAD_COMMIT"

    mkdir -p "$XAR_DIR"
    fetch() { [ -s "$XAR_DIR/$1" ] || curl -sSfL -o "$XAR_DIR/$1" "$2"; }
    fetch 001-roaster.xar "$PUBLIC/roaster-$ROASTER.xar"
    fetch 002-jwt.xar "$PUBLIC/jwt-$JWT.xar"
    fetch 003-crypto.xar "$PUBLIC/expath-crypto-module-$CRYPTO.xar"
    fetch 004-jinks-templates.xar "https://github.com/eeditiones/jinks-templates/releases/download/v$JINKS_TEMPLATES/jinks-templates.xar"
    fetch 005-tei-publisher-lib.xar "$PUBLIC/tei-publisher-lib-$TEI_PUBLISHER_LIB.xar"
    if [ ! -s "$XAR_DIR/006-jinks-$HEAD_COMMIT.xar" ]; then
        echo "Building Jinks $HEAD_COMMIT ..."
        (cd "$JINKS_DIR" && npm ci --silent && npm run build --silent && ant -q)
        # the build changes tracked files of the clone (docs/gotchas.md)
        git -C "$JINKS_DIR" checkout -- profiles
        rm -f "$XAR_DIR"/006-jinks-*.xar
        cp "$(ls -t "$JINKS_DIR"/build/*.xar | head -1)" "$XAR_DIR/006-jinks-$HEAD_COMMIT.xar"
    fi
}

# start container $1 from the Jinks image on port $2 with volume $1-db; the host folder
# $3 is mounted as /apps (target of file:sync); FRESH=1 removes the old volume first
start_jinks() {
    name=$1; port=$2; apps=$3
    docker build -q -t "$JINKS_IMAGE" "$ROOT/docker/jinks" >/dev/null
    docker rm -f "$name" >/dev/null 2>&1 || true
    [ "${FRESH:-}" = "1" ] && { docker volume rm "$name-db" >/dev/null 2>&1 || true; }
    mkdir -p "$apps"
    command -v cygpath >/dev/null 2>&1 && apps=$(cygpath -w "$apps")
    MSYS_NO_PATHCONV=1 docker run -d --name "$name" -p "127.0.0.1:$port:8080" \
        -v "$apps:/apps" -v "$name-db:/exist/data" "$JINKS_IMAGE" >/dev/null
    echo "Waiting for Jinks on $BASE ..."
    wait_for /db/apps/jinks 180
}

# --- login ---------------------------------------------------------------------------------

# account of a reader for the checks: pages and data may be read only by the group tei
# (docs/development.md, section "Login"); tei/simple exists in the development instance
READER_USER=${READER_USER:-tei}
READER_PASS=${READER_PASS:-simple}

# XQuery that closes the data of the data package to anonymous users (group tei, landing/
# public); run as a DBA after every installation of the data package and upload of data
DATA_PERMISSIONS_QUERY=$ROOT/src/xquery/set-data-permissions.xq

# set the permissions of the data collection via REST (as $USER_NAME, a DBA); prints one
# line per collection; returns 1 when the query fails
set_data_permissions() {
    out=$(xq < "$DATA_PERMISSIONS_QUERY")
    echo "$out"
    case "$out" in *"<exception>"*|*"HTTP ERROR"*) return 1 ;; esac
}

# --- checks ------------------------------------------------------------------------------

# check one page of an app: HTTP status < 400 AND no error page in the body; the error
# page of base10 is returned with HTTP 200 (docs/gotchas.md); $3 "user:password" logs in
# prints "OK <status> <url>" or "FAIL <status> <url> <error code>"; returns 1 on failure
check_page() {
    url=$1; body=${2:-/dev/null}
    if [ -n "${3:-}" ]; then
        status=$(curl -s -L -u "$3" -o "$body" -w '%{http_code}' "$url")
    else
        status=$(curl -s -L -o "$body" -w '%{http_code}' "$url")
    fi
    code=
    if grep -q 'An error occurred' "$body" 2>/dev/null; then
        code=$(tr -d '\r\n' < "$body" | sed -n 's#.*<span class="error">\([^<]*\)</span>.*#\1#p')
        code=${code:-error page}
    elif grep -q 'is not set\|err:[A-Z]\{4\}[0-9]\{4\}' "$body" 2>/dev/null; then
        code=$(grep -o "variable '[^']*' is not set\|err:[A-Z]\{4\}[0-9]\{4\}" "$body" | head -1)
    fi
    if [ "$status" -ge 400 ] || [ "$status" = "000" ] || [ -n "$code" ]; then
        echo "FAIL $status $url ${code:-}"
        return 1
    fi
    echo "OK   $status $url"
}

# number of lines of exist.log in container $1
log_lines() {
    docker cp "$1:/exist/logs/exist.log" - 2>/dev/null | tar -xO | wc -l | tr -d ' '
}

# print ERROR/FATAL lines of exist.log in container $1 written after line $2;
# returns 1 if there are any
check_log() {
    errors=$(docker cp "$1:/exist/logs/exist.log" - 2>/dev/null | tar -xO | tail -n "+$(( $2 + 1 ))" \
        | grep -E '^[0-9-]+ [0-9:,]+ \[[^]]*\] +(ERROR|FATAL)' || true)
    [ -z "$errors" ] && return 0
    echo "$errors" | head -20
    return 1
}

# the keyed text of chapters 00-19 as named in _data/text: <transfer result>.full.xml of
# build-edition (stage collect), or without .full (delivery of 2026-12-13); keep in sync
# with $MainDocument in lib.ps1
if [ -f "$ROOT/_data/text/miscellanea-decas-ii-liber-i-00-19.full.xml" ]; then
    MAIN_DOCUMENT=miscellanea-decas-ii-liber-i-00-19.full.xml
else
    MAIN_DOCUMENT=miscellanea-decas-ii-liber-i-00-19.xml
fi

# pages of the app checked after generating (relative to the app root, "/" = root)
APP_PAGES="/ index.html browse.html api/version api/collection
 $MAIN_DOCUMENT $MAIN_DOCUMENT?view=div
 people places noble-houses organizations
 people/wikidata-Q868 places/wikidata-Q1085 noble-houses/wikidata-Q101478275 organizations/wikidata-Q1012308
 api/people?category=A&limit=50 api/noble-houses?category=R&limit=50 api/organizations?category=H&limit=50"

# check the pages of app $1 (relative to $BASE/apps/$1/) as the reader; the body of the
# last page goes to $2; the pages are $3 or APP_PAGES; returns 1 if any page fails
check_app() {
    app_failed=0
    for page in ${3:-$APP_PAGES}; do
        [ "$page" = "/" ] && page=
        check_page "$BASE/apps/$1/$page" "$2" "$READER_USER:$READER_PASS" || app_failed=1
    done
    return $app_failed
}

# what an anonymous user gets ("path below $BASE=expected status", without following
# redirects): the start page, a redirect from a page, 401 for a fragment of the app and for
# the data over REST, the landing page document; keep in sync with $GuestChecks in lib.ps1
GUEST_CHECKS="apps/$APP/index.html=200
apps/$APP/browse.html=302
apps/$APP/$MAIN_DOCUMENT=302
apps/$APP/people/wikidata-Q868=302
apps/$APP/print/miscellanea-decas-ii-liber-i-00-19.test.xml=302
apps/$APP/api/document/$MAIN_DOCUMENT/contents=401
rest/db/apps/$DATA_APP/data/$MAIN_DOCUMENT=401
rest/db/apps/$DATA_APP/data/registers/persons.xml=401
rest/db/apps/$DATA_APP/data/landing/landing.xml=200"

# check the access of an anonymous user (GUEST_CHECKS; a page with 200 must not be an
# error page, a redirect must lead to the login on the start page, index.html#login=…);
# prints "OK"/"FAIL" lines; returns 1 if any check fails
check_guest() {
    guest_failed=0
    guest_body=$(mktemp); guest_headers=$(mktemp)
    for check in $GUEST_CHECKS; do
        url="$BASE/${check%=*}"; expected=${check##*=}
        status=$(curl -s -D "$guest_headers" -o "$guest_body" -w '%{http_code}' "$url")
        note=
        [ "$status" = "200" ] && grep -q 'An error occurred' "$guest_body" && note=", error page"
        if [ "$status" = "302" ] && ! grep -qi '^location:.*/index\.html#login=%2F' "$guest_headers"; then
            note=", Location $(grep -i '^location:' "$guest_headers" | tr -d '\r' | cut -d' ' -f2-)"
        fi
        if [ "$status" != "$expected" ] || [ -n "$note" ]; then
            echo "FAIL guest $status (expected $expected$note) $url"
            guest_failed=1
        else
            echo "OK   guest $status $url"
        fi
    done
    rm -f "$guest_body" "$guest_headers"
    return $guest_failed
}

# remove what the installation wrote into a package synced from the database
clean_installed() {
    rm -f "$1/install-log.xml"
    sed -i -e 's#<deployed>[^<]*</deployed>##' -e 's# password=""##' "$1/repo.xml"
}

# rebuild pm-config.xql and compile all ODDs of app $1 (action fix-odds of the app, as
# tei; the endpoint requires the group tei); the JSON report goes to $2; returns 1 on error
compile_odds() {
    status=$(curl -sS -u tei:simple -X POST -o "$2" -w '%{http_code}' "$BASE/apps/$1/api/actions/fix-odds")
    [ "$status" -lt 400 ] && ! grep -q '"error" *:' "$2"
}

# copy the input data (_data) into the data collection of package source $1 (not in git):
# text -> data/, entities -> data/registers/ (defaults.register-root); the copies are prepared for the
# web by the XProc pipeline src/run/prepare-data.xpl in Morgana: indentation between elements removed,
# duplicate xml:id values made unique; in the text also Balbín's Latin references marked and no-break
# spaces put into the Czech text (docs/gotchas.md); returns 1 when Morgana fails
copy_data() {
    dir=$1
    winpath() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else echo "$1"; fi; }
    pipeline=$(winpath "$ROOT/src/run/prepare-data.xpl")
    # source folder, target folder, no-break spaces (text only)
    for run in "text data true" "entities data/registers false"; do
        set -- $run
        # copies without a file in _data (renamed or dropped by a new delivery) are deleted
        # first, the test document (*.test.xml) is kept; an empty or missing source folder
        # deletes nothing (Morgana then fails)
        if ls "$ROOT/_data/$1"/*.xml >/dev/null 2>&1; then
            for c in "$dir/$2"/*.xml; do
                [ -f "$c" ] || continue
                case "${c##*/}" in *.test.xml) continue ;; esac
                if [ ! -f "$ROOT/_data/$1/${c##*/}" ]; then
                    echo "removed old copy $c (not in _data/$1)"
                    rm -f "$c"
                fi
            done
        fi
        # the output is shown only on failure (Morgana prints a banner and the list of files)
        if ! out=$(morgana "$pipeline" \
            "-option:input-directory-path=$(winpath "$ROOT/_data/$1")" \
            "-option:output-directory-path=$(winpath "$dir/$2")" \
            "-option:nonbreaking-spaces=$3" 2>&1); then
            printf '%s\n' "$out" >&2
            echo "copy_data: src/run/prepare-data.xpl failed for _data/$1" >&2
            return 1
        fi
    done
}

# copy the own landing page document $1 (src/landing/landing.xml; replaces the one of the
# profile landing-page in the app, listed in .jinks.json) into data package source $2: the
# app looks documents up only below its data collection, which is that of the data
# package (docs/gotchas.md)
copy_landing() {
    mkdir -p "$2/data/landing"
    cp "$1" "$2/data/landing/landing.xml"
}

# write .existdb.json of package dir $1 (app $2) for the instance at $BASE (not in git)
write_existdb_json() {
    cat > "$1/.existdb.json" <<JSON
{
    "servers": {
        "localhost": {
            "server": "$BASE",
            "user": "$USER_NAME",
            "password": "$PASSWORD",
            "root": "/apps/$2"
        }
    },
    "sync": {
        "server": "localhost",
        "polling": false,
        "interval": 500,
        "ignore": [ ".existdb.json", ".devcontainer/**", ".vscode/**", ".env", ".git/**",
                    "node_modules/**", "build/**" ]
    }
}
JSON
}

# Jinks CLI, pinned (a globally installed older version may lack -c/--sync)
JINKS_CLI_VERSION=2.6.0
jinks() { npx -y "@teipublisher/jinks-cli@$JINKS_CLI_VERSION" "$@"; }
