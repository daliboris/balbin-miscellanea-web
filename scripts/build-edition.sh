#!/bin/sh
# Build the data of the web edition in one step: translation DOCX -> TEI -> Wikidata keys -> registers with
# authority data -> _data -> (optionally) the web app; Bash version of build-edition.ps1, same behaviour.
# Help: sh scripts/build-edition.sh --help

usage() {
    cat <<'EOF'
Usage: sh scripts/build-edition.sh [options] [stage ...]

Build the data of the web edition in one step: translation DOCX -> TEI -> Wikidata keys ->
registers with authority data -> _data -> (optionally) the web app.

Runs the launch scripts of the sibling repository balbin-miscellanea-edition (and optionally of
balbin-miscellanea-family-tree) in the documented order, copies their results into _data of this
repository and, on request, deploys them with the scripts of this repository. The whole workflow
is described in docs/data-workflow.md.

Stages (always run in this order; giving stages selects a subset):

  convert      edition: src/scripts/conversion.sh [--range <range>]
               DOCX (local/edition/text/input/docx) -> TEI, Jinn-tap, OpenRefine data (text/output);
               without --range all ranges of src/data/conversion.xml not marked active="false"
               whose DOCX files exist
  check        edition: src/scripts/check-conversion.sh <docx>
               wording of the DOCX vs. the TEI of 00-19; differences are a warning, not a failure;
               without a DOCX of the range 00-19 the check is skipped with a warning
  keys         edition: src/scripts/transfer-wikidata.sh --insert
               keys from the OpenRefine exports into the range files, then into the new 00-19
  registers    edition: openrefine-to-tei.sh download convert; authorities.sh;
               openrefine-to-tei.sh embed merge
               registers with Wikidata and NKCR/BDCZ data, registers embedded into <text>.full.xml
  family-tree  family tree: src/scripts/vsdx-to-tei.sh (not in the default; the web app does not
               show the family trees yet, the TEI stays in local/family-tree/output/tei)
  collect      copies the results into _data (old files backed up in build/data-backup/<time>):
               texts -> _data/text, for every range of src/data/conversion.xml not marked
               active="false": the keyed text with registers <transfer result>.full.xml
               (local/edition/text/wikidata/tei) when a bne:transfer of
               src/data/wikidata-insertion.xml targets the TEI of the range, otherwise the TEI of
               the conversion without keys (local/edition/text/output/tei/<output-file-name>; a
               range not converted yet is skipped with a warning)
               local/edition/entities/wikidata/tei/{persons,noble-houses,places,organizations}.xml
                 -> _data/entities

Default stages: convert check keys registers collect.

Deployment after the stages (--deploy):

  none      nothing (default); _data is ready for generate / upload-data / install-packages
  upload    scripts/upload-data.sh --target <target>: text and registers into the data package
            of a running instance (packages installed already)
  package   scripts/generate.sh (fresh development instance, both packages regenerated with the
            new data, XARs in apps/*/build/); with --target local the instance stays running
            (KEEP=1) and the packages are installed in it, otherwise
            scripts/install-packages.sh --target <target> installs both XARs into that instance

OpenRefine itself (annotation of the entities) is manual and is not part of this script: the
stages keys and registers read its JSON exports from local/edition/entities/open-refine.

Options:
  -d, --deploy MODE         none (default), upload or package
  -t, --target NAME         env file .env.<NAME> used by --deploy upload and package (default:
                            local, localhost:8091); deploying to a remote server is for the user
  -r, --range ID            range of chapters converted by convert (ids from src/data/conversion.xml
                            of the edition; repeatable; default: all ranges not marked
                            active="false" whose DOCX files exist); check works with 00-19, keys
                            with the ranges of src/data/wikidata-insertion.xml, collect with all
                            active ranges
      --docx FILE           DOCX compared by check (default: the newest DOCX in
                            local/edition/text/input/docx matching the file-filter of the range
                            00-19 in src/data/conversion.xml)
  -o, --offline             do not download: registers runs openrefine-to-tei without download
                            and authorities only with the stage enrich (records from the cache)
      --force               with --deploy package and a remote target: reinstall packages of
                            the same version (install-packages --force)
  -e, --edition-repo DIR    clone of balbin-miscellanea-edition (default: BALBIN_EDITION_REPO,
                            otherwise /v/Projekty/Github/Daliboris/balbin-miscellanea/
                            balbin-miscellanea-edition); its data directory is ../local/edition
      --family-tree-repo DIR  clone of balbin-miscellanea-family-tree (default:
                            BALBIN_FAMILY_TREE_REPO, otherwise next to the edition repository)
  -n, --dry-run             show the commands and copies without running or copying anything
  -h, --help, -?            show this help and exit

Exit codes: 0 success (warnings possible), 1 a stage or the deployment failed (the following
ones are not run), 2 bad arguments or missing repositories.

Examples:
  sh scripts/build-edition.sh --dry-run
  sh scripts/build-edition.sh
  sh scripts/build-edition.sh --deploy package
  sh scripts/build-edition.sh --offline --deploy upload registers collect
  sh scripts/build-edition.sh --deploy package --target production --force collect
EOF
}

ALL_STAGES='convert check keys registers family-tree collect'
REGISTERS='persons noble-houses places organizations'

bad() { printf 'build-edition: %s\n' "$1" >&2; usage >&2; exit 2; }

STAGES=
DEPLOY=none
TARGET=local
RANGES=
DOCX=
OFFLINE=
FORCE=
EDITION_REPO=${BALBIN_EDITION_REPO:-}
FAMILY_TREE_REPO=${BALBIN_FAMILY_TREE_REPO:-}
DRY_RUN=

need() { [ $# -ge 2 ] || bad "$1 needs a value"; }

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help|-\?) usage; exit 0 ;;
        -d|--deploy) need "$@"; DEPLOY=$2; shift 2 ;;
        -t|--target) need "$@"; TARGET=$2; shift 2 ;;
        -r|--range) need "$@"; RANGES="$RANGES $2"; shift 2 ;;
        --docx) need "$@"; DOCX=$2; shift 2 ;;
        -o|--offline) OFFLINE=1; shift ;;
        --force) FORCE=1; shift ;;
        -e|--edition-repo) need "$@"; EDITION_REPO=$2; shift 2 ;;
        --family-tree-repo) need "$@"; FAMILY_TREE_REPO=$2; shift 2 ;;
        -n|--dry-run) DRY_RUN=1; shift ;;
        -*) bad "unknown argument: $1" ;;
        *)
            for s in $(printf '%s' "$1" | tr ',' ' '); do
                case " $ALL_STAGES " in
                    *" $s "*) STAGES="$STAGES $s" ;;
                    *) bad "unknown stage '$s' (stages: $ALL_STAGES)" ;;
                esac
            done
            shift ;;
    esac
done

[ -n "$STAGES" ] || STAGES='convert check keys registers collect'
case "$DEPLOY" in none|upload|package) ;; *) bad "--deploy must be none, upload or package, not '$DEPLOY'" ;; esac
case "$TARGET" in ''|*[!A-Za-z0-9_-]*) bad "invalid --target '$TARGET'" ;; esac

has() { case " $STAGES " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }

ROOT=$(cd "$(dirname "$0")/.." && pwd) || exit 2
[ -n "$EDITION_REPO" ] || EDITION_REPO=/v/Projekty/Github/Daliboris/balbin-miscellanea/balbin-miscellanea-edition
needs_edition=
for s in $STAGES; do [ "$s" = family-tree ] || needs_edition=1; done
if [ -n "$needs_edition" ] && [ ! -f "$EDITION_REPO/src/data/conversion.xml" ]; then
    printf 'build-edition: edition repository not found: %s (--edition-repo, BALBIN_EDITION_REPO)\n' "$EDITION_REPO" >&2
    exit 2
fi
[ -d "$EDITION_REPO" ] && EDITION_REPO=$(cd "$EDITION_REPO" && pwd)
EDITION_SCRIPTS=$EDITION_REPO/src/scripts
# unversioned data directory of the edition, next to the repository (src/run/local.README.md there)
LOCAL=$(dirname "$EDITION_REPO")/local/edition
[ -n "$FAMILY_TREE_REPO" ] || FAMILY_TREE_REPO=$(dirname "$EDITION_REPO")/balbin-miscellanea-family-tree
if has family-tree && [ ! -f "$FAMILY_TREE_REPO/src/scripts/vsdx-to-tei.sh" ]; then
    printf 'build-edition: family tree repository not found: %s (--family-tree-repo, BALBIN_FAMILY_TREE_REPO)\n' "$FAMILY_TREE_REPO" >&2
    exit 2
fi
if [ -n "$DOCX" ]; then
    case "$DOCX" in /*|[A-Za-z]:*) ;; *) DOCX=$(pwd)/$DOCX ;; esac
fi

WARNINGS=

# run a launch script and return its exit code; the second argument lists exit codes that are
# only warnings (space separated, may be empty)
run_script() {
    stage=$1; warn=$2; shift 2
    printf '\n=== [%s] %s\n' "$stage" "$*"
    [ -n "$DRY_RUN" ] && return 0
    "$@"
    code=$?
    if [ "$code" -ne 0 ]; then
        case " $warn " in
            *" $code "*)
                WARNINGS="$WARNINGS
  [$stage] $(basename "$2") ended with exit code $code"
                return 0 ;;
        esac
    fi
    return "$code"
}

failed() {
    printf 'build-edition: stage %s failed (exit code %s); the following stages were not run\n' "$1" "$2" >&2
    exit 1
}

# attribute $2 of the start tag $1 (one line)
attribute() { printf '%s' "$1" | sed -n "s/.*[[:space:]]$2=\"\([^\"]*\)\".*/\1/p"; }

# text documents for the web, one line "<required 0|1><TAB><range><TAB><path relative to local/edition>"
# per range of src/data/conversion.xml not marked active="false": the keyed text with registers
# (bne:transfer/@result of src/data/wikidata-insertion.xml with the suffix .full.xml given by
# openrefine-to-tei embed) when a transfer targets the TEI of the range, otherwise the TEI of the
# conversion without keys (may be missing). Results of transfers whose target is no active range are
# included too.
text_documents() {
    transfers=$(tr '\n' ' ' < "$EDITION_REPO/src/data/wikidata-insertion.xml" | grep -o '<bne:transfer[^>]*>')
    conf=$(tr '\n' ' ' < "$EDITION_REPO/src/data/conversion.xml")
    output=$(attribute "$(printf '%s' "$conf" | grep -o '<bcl:conversion [^>]*>')" output-directory)
    used=
    printf '%s' "$conf" | grep -o '<bcl:range [^>]*>' | while IFS= read -r tag; do
        [ "$(attribute "$tag" active)" = false ] && continue
        id=$(attribute "$tag" id)
        tei=${output}tei/$(attribute "$tag" output-file-name)
        result=$(printf '%s\n' "$transfers" | while IFS= read -r t; do
            [ "$(attribute "$t" target)" = "$tei" ] && attribute "$t" result && break
        done)
        if [ -n "$result" ]; then
            printf '1\t%s\t%s\n' "$id" "${result%.xml}.full.xml"
        else
            printf '0\t%s\t%s\n' "$id" "$tei"
        fi
    done
    # transfers whose target is not the TEI of an active range
    printf '%s\n' "$transfers" | while IFS= read -r t; do
        [ -n "$t" ] || continue
        target=$(attribute "$t" target)
        active=$(printf '%s' "$conf" | grep -o '<bcl:range [^>]*>' | while IFS= read -r tag; do
            [ "$(attribute "$tag" active)" = false ] && continue
            [ "${output}tei/$(attribute "$tag" output-file-name)" = "$target" ] && echo yes && break
        done)
        [ -n "$active" ] || printf '1\t\t%s\n' "$(attribute "$t" result | sed 's/\.xml$/.full.xml/')"
    done
}

# DOCX compared by the stage check: the newest file of the input directory matching the file-filter of
# the range 00-19 in src/data/conversion.xml (the one the stage convert reads); empty when there is none
find_check_docx() {
    conf=$(tr '\n' ' ' < "$EDITION_REPO/src/data/conversion.xml")
    filter=$(printf '%s' "$conf" | grep -o '<bcl:range [^>]*>' | grep '[[:space:]]id="00-19"' \
        | sed -n 's/.*[[:space:]]file-filter="\([^"]*\)".*/\1/p')
    input=$(printf '%s' "$conf" | grep -o '<bcl:conversion [^>]*>' \
        | sed -n 's/.*[[:space:]]input-directory="\([^"]*\)".*/\1/p')
    [ -n "$filter" ] && [ -d "$LOCAL/$input" ] || return 0
    # the filter is an XPath/.NET regular expression (\s): Perl syntax of grep -P
    name=$(ls -t "$LOCAL/$input" | grep '\.docx$' | grep -P -- "$filter" | head -n 1)
    [ -n "$name" ] && printf '%s' "$LOCAL/$input${name}"
    return 0
}

# Windows path for Java programs under Git Bash
winpath() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else printf '%s' "$1"; fi; }

# is the file well-formed XML? xmllint, otherwise Saxon with the first step of the data preparation
# (src/xslt/remove-indentation.xsl); without either the check is skipped
well_formed() {
    if command -v xmllint >/dev/null 2>&1; then
        xmllint --noout "$1" 2>/dev/null
    elif command -v saxon >/dev/null 2>&1; then
        out=$(mktemp) || return 1
        saxon "-s:$(winpath "$1")" "-xsl:$(winpath "$ROOT/src/xslt/remove-indentation.xsl")" "-o:$(winpath "$out")" >/dev/null 2>&1
        rc=$?
        rm -f "$out"
        return "$rc"
    fi
}

# copy the results of the edition into _data, backing up the files replaced
copy_results() {
    list=$(mktemp) || return 1
    docs=$(mktemp) || return 1
    text_documents > "$docs"
    tab=$(printf '\t')
    while IFS="$tab" read -r required range path; do
        if [ "$required" = 0 ] && [ ! -f "$LOCAL/$path" ]; then
            WARNINGS="$WARNINGS
  [collect] range $range skipped: not converted yet ($LOCAL/$path)"
            printf '  range %s: %s missing, skipped\n' "$range" "$LOCAL/$path"
            continue
        fi
        printf '%s\t%s\n' "$LOCAL/$path" "$ROOT/_data/text" >> "$list"
    done < "$docs"
    rm -f "$docs"
    for r in $REGISTERS; do
        printf '%s\t%s\n' "$LOCAL/entities/wikidata/tei/$r.xml" "$ROOT/_data/entities" >> "$list"
    done
    missing=
    tab=$(printf '\t')
    while IFS="$tab" read -r src dir; do
        if [ ! -f "$src" ]; then
            missing="$missing
  $src"
        elif [ -z "$DRY_RUN" ] && ! well_formed "$src"; then
            missing="$missing
  $src (not well-formed XML)"
        fi
    done < "$list"
    if [ -n "$missing" ] && [ -z "$DRY_RUN" ]; then
        printf 'missing or broken results of the edition:%s\n' "$missing" >&2
        rm -f "$list"; return 1
    fi
    backup=$ROOT/build/data-backup/$(date +%Y%m%d-%H%M%S)
    status=0
    while IFS="$tab" read -r src dir; do
        dest=$dir/$(basename "$src")
        printf '  %s -> %s\n' "$src" "$dest"
        [ -n "$DRY_RUN" ] && continue
        if [ -f "$dest" ]; then
            mkdir -p "$backup/$(basename "$dir")" && cp "$dest" "$backup/$(basename "$dir")/" || { status=1; break; }
        fi
        mkdir -p "$dir" && cp "$src" "$dest" || { status=1; break; }
    done < "$list"
    rm -f "$list"
    [ "$status" -eq 0 ] && [ -z "$DRY_RUN" ] && [ -d "$backup" ] && printf '  previous files backed up in %s\n' "$backup"
    return "$status"
}

ordered=
for s in $ALL_STAGES; do has "$s" && ordered="$ordered $s"; done
printf 'edition repository: %s\n' "$EDITION_REPO"
printf 'edition data:       %s\n' "$LOCAL"
printf 'stages:            %s\n' "$ordered"
printf 'deploy:             %s\n' "$DEPLOY$( [ "$DEPLOY" = none ] || printf ' (.env.%s)' "$TARGET")"
[ -n "$DRY_RUN" ] && printf 'dry run: nothing is run or copied\n'

if has convert; then
    set --
    for r in $RANGES; do set -- "$@" --range "$r"; done
    run_script convert '' bash "$EDITION_SCRIPTS/conversion.sh" "$@" || failed convert $?
fi
if has check; then
    # check-conversion.sh ends with exit code 1 both for differences and for a Python error such as a
    # missing DOCX, and its default DOCX is a fixed name: the DOCX is chosen and checked here
    [ -n "$DOCX" ] || DOCX=$(find_check_docx)
    if [ -z "$DOCX" ] || [ ! -f "$DOCX" ]; then
        WARNINGS="$WARNINGS
  [check] skipped: no DOCX of the range 00-19${DOCX:+ ($DOCX not found)}; give --docx"
        printf '\n=== [check] skipped: no DOCX to compare\n'
    else
        # exit code 1 = differences between the DOCX and the TEI: reported, not fatal
        run_script check 1 bash "$EDITION_SCRIPTS/check-conversion.sh" "$DOCX" || failed check $?
    fi
fi
if has keys; then
    run_script keys '' bash "$EDITION_SCRIPTS/transfer-wikidata.sh" --insert || failed keys $?
fi
if has registers; then
    # order from src/scripts/README.md of the edition: authorities after convert, embed after authorities
    if [ -n "$OFFLINE" ]; then
        run_script registers '' bash "$EDITION_SCRIPTS/openrefine-to-tei.sh" convert || failed registers $?
        run_script registers '' bash "$EDITION_SCRIPTS/authorities.sh" --stage enrich || failed registers $?
    else
        run_script registers '' bash "$EDITION_SCRIPTS/openrefine-to-tei.sh" download convert || failed registers $?
        run_script registers '' bash "$EDITION_SCRIPTS/authorities.sh" || failed registers $?
    fi
    run_script registers '' bash "$EDITION_SCRIPTS/openrefine-to-tei.sh" embed merge || failed registers $?
fi
if has family-tree; then
    run_script family-tree '' bash "$FAMILY_TREE_REPO/src/scripts/vsdx-to-tei.sh" || failed family-tree $?
    printf '  the TEI of the family trees stays in local/family-tree/output/tei (not shown by the web app yet)\n'
fi
if has collect; then
    printf '\n=== [collect] results of the edition -> _data\n'
    copy_results || failed collect $?
fi

case "$DEPLOY" in
    upload)
        run_script deploy '' sh "$ROOT/scripts/upload-data.sh" --target "$TARGET" || failed deploy $?
        ;;
    package)
        if [ "$TARGET" = local ]; then
            run_script deploy '' env KEEP=1 sh "$ROOT/scripts/generate.sh" || failed deploy $?
        else
            run_script deploy '' sh "$ROOT/scripts/generate.sh" || failed deploy $?
            # the XARs are built again from the sources generate has just updated
            if [ -n "$FORCE" ]; then
                run_script deploy '' sh "$ROOT/scripts/install-packages.sh" --target "$TARGET" --force || failed deploy $?
            else
                run_script deploy '' sh "$ROOT/scripts/install-packages.sh" --target "$TARGET" || failed deploy $?
            fi
        fi
        ;;
esac

if [ -n "$WARNINGS" ]; then
    printf '\nWarnings:%s\n' "$WARNINGS"
fi
printf '\nbuild-edition: done%s\n' "$( [ -n "$DRY_RUN" ] && printf ' (dry run)')"
exit 0
