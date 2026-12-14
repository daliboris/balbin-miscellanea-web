# Scripts

Scripts for generating, checking and deploying the web edition of Balbín's *Miscellanea
historica regni Bohemiae*. The edition consists of two packages installed side by side on one
eXist-db:

- **data package** `apps/balbin-miscellanea-data` – text, registers, index configuration
  (collection `/db/apps/balbin-miscellanea-data/data`);
- **web app** `apps/balbin-miscellanea` – display; it reads the data from the data package
  (`defaults.data` in its `config.json`).

Every script the user runs exists in two versions with the same behaviour: `.ps1`
(PowerShell 7, Windows) and `.sh` (Git Bash, Linux/CI). Each prints its help with `-Help` /
`-?` (PowerShell) or `--help` / `-h` (Bash). Run them from the repository root. Details and
background: `docs/development.md`; pitfalls: `docs/gotchas.md`.

## Overview

| Script | Purpose | Needs a running eXist-db |
| --- | --- | --- |
| `generate.ps1` / `.sh` | starts a fresh development instance with Jinks, (re)generates both packages, compiles the ODDs, checks pages and log | no, starts its own (docker) |
| `print-pdf.ps1` / `.sh` (+ `print-pdf.mjs`) | prints a document to PDF the way the print preview (paged.js) lays it out | yes, with the app (e.g. after `generate -Keep`) |
| `test-prefetch.ps1` / `.sh` (+ `test-prefetch.mjs`) | checks in a headless browser that a register entry prefetches its neighbours and the next entry comes from the page cache | yes, with the app (e.g. after `generate -Keep`) |
| `upload-data.ps1` / `.sh` | uploads the text and/or the registers from `_data` (prepared) into the data package | yes, with the data package installed |
| `install-packages.ps1` / `.sh` | builds the XARs of both packages and installs them with xst | yes (eXist-db; packages may be missing) |
| `build-edition.ps1` / `.sh` | runs the scripts of the edition repository (DOCX → TEI → keys → registers), copies the results into `_data`, optionally deploys (`upload-data` or `generate` + `install-packages`) | only with `-Deploy upload` (or a remote target of `package`) |
| `lib.ps1` / `lib.sh` | shared functions (dot-sourced / sourced), not run directly | – |
| `login.mjs` | login of the headless browser of `print-pdf` and `test-prefetch` (imported), not run directly | – |

## Order of use

0. **New data from the edition** – a new translation DOCX or new OpenRefine exports: the
   whole chain into `_data` and on into the app (`docs/data-workflow.md`):

   ```powershell
   .\scripts\build-edition.ps1 -DryRun          # show the stages
   .\scripts\build-edition.ps1 -Deploy package  # all stages, then generate -Keep
   ```

1. **Generate** – after a change of `config.json`, the ODD, own files of the packages, the
   Jinks version, or on the first run:

   ```powershell
   .\scripts\generate.ps1 -Keep
   ```

   The instance stays running on `http://localhost:8091/exist/apps/balbin-miscellanea/`.
   Without `-Keep` the instance is removed at the end (suitable for a check, CI).

2. **Check the print** (optional) – in the running instance from step 1:

   ```powershell
   .\scripts\print-pdf.ps1
   ```

   Or both at once: `.\scripts\generate.ps1 -PrintPdf` (add `-Keep` to keep the instance).

3. **Update the data only** – when only `_data` changed (text or registers) and the
   packages are installed already; no regeneration, reindex or ODD compilation needed:

   ```powershell
   .\scripts\upload-data.ps1                    # .env.local
   .\scripts\upload-data.ps1 -Part registers
   ```

4. **Install the packages into another eXist-db** (or reinstall them locally) – after
   `generate` has produced the package sources including the data:

   ```powershell
   .\scripts\install-packages.ps1 -DryRun       # build, show the xst commands
   .\scripts\install-packages.ps1               # .env.local
   .\scripts\install-packages.ps1 -Target production -Force
   ```

   Installing the data package replaces its whole collection, so data uploaded since with
   `upload-data` are replaced by those in the XAR; run `upload-data` again afterwards if
   needed. Installing the app does not touch the data.

Note: the user's rule is never to deploy the app or the data package to a remote server
(2026-12-07); `-Target production` is for the user to run.

## generate.ps1 / generate.sh

Generates or updates both packages with Jinks in a fresh development instance and checks the
result.

**Steps**

1. Checks that the Jinks clone is on the latest `origin/main`; downloads the libraries
   (roaster, jwt, crypto, jinks-templates, tei-publisher-lib) and builds the Jinks XAR into
   `docker/jinks/xar` when missing.
2. Starts the docker container `balbin-miscellanea-jinks` with a new volume (admin with an
   empty password, bound to `127.0.0.1` only).
3. Copies `_data` into the source of the data package through `src/run/prepare-data.xpl`
   (section "Preparation of the data"), and the
   own landing page document (`src/landing/landing.xml`) there too.
4. For the data package first, then the app: on the first run (no `.jinks.json`)
   `jinks create -c config.json` and a no-clobber copy into `apps/<package>`; then build with
   Ant, install, `jinks update -c config.json --sync` (account `tei`/`simple`), changed files
   come back into `apps/<package>`.
5. Compiles the ODDs of the app (`api/actions/fix-odds`) and closes the data to anonymous
   users (`src/xquery/set-data-permissions.xq`, `docs/development.md`, section Login).
6. Checks the pages of the app as the reader `tei`/`simple` (HTTP status and error pages;
   `READER_USER`/`READER_PASS` override the account), the access of an anonymous user
   (start page 200, other pages 302, fragments and data 401) and `ERROR`/`FATAL` lines in
   `exist.log`.
7. With `-PrintPdf`: runs `print-pdf` on the test document.

**Input**

- `_data/text/*.xml`, `_data/entities/*.xml` (read only, never changed);
- `apps/balbin-miscellanea/config.json`, `apps/balbin-miscellanea-data/config.json` and the
  own files of the packages;
- local Jinks clone: `-JinksDir` / `JINKS_DIR`, default `V:\Projekty\Github\e-editiones\jinks`
  (Bash `/v/Projekty/Github/e-editiones/jinks`);
- `docker/jinks` (Dockerfile of the instance).

**Parameters** (Bash: environment variables)

| PowerShell | Bash | Meaning |
| --- | --- | --- |
| `-Port N` | `JINKS_PORT=N` | port on localhost, default 8091 |
| `-Keep` | `KEEP=1` | leave the instance running |
| `-PrintPdf` | `PRINT_PDF=1` | print the test document to PDF at the end |
| `-JinksDir DIR` | `JINKS_DIR=DIR` | local Jinks clone |

**Output**

- updated sources `apps/balbin-miscellanea/` and `apps/balbin-miscellanea-data/` (including
  `data/` with the prepared copies of `_data`, which are not in git; `.existdb.json` for the
  instance);
- `docker/jinks/xar/` – libraries and the Jinks XAR;
- logs in `build/`: `<package>-create.log`, `<package>-update.log`, `fix-odds.json`,
  `check.html` (body of the last checked page);
- with `-PrintPdf`: `build/print/miscellanea-decas-ii-liber-i-00-19.test.pdf`;
- the Jinks commit used (printed; record it in `docs/changes.md`).

**Requires** on PATH: git, docker, ant, npm/npx, Morgana (MorganaXProc-IIIse); Bash also curl; with
`-PrintPdf` node 22+ and Edge or Chrome.

**Exit codes**: 0 success, 1 any failure (generation, sync, ODD, permissions, page or
access check, PDF).

## print-pdf.ps1 / print-pdf.sh (print-pdf.mjs)

Loads the print HTML of a document (output `print` of `balbin.odd` with the paged.js
polyfill) in a headless Edge or Chrome, waits until paged.js has finished the layout (number
of pages unchanged for 4 s) and saves the PDF. The work is done by `print-pdf.mjs`; the
browser's own `--print-to-pdf` does not wait for paged.js. The browser logs in first as a
reader (`login.mjs`: `/api/login`, the cookies handed to the browser).

**Input**: a running instance with the app on localhost (e.g. after `generate -Keep`); the
document in the data collection of the app.

| PowerShell | Bash | Meaning |
| --- | --- | --- |
| `-Document PATH` | `-d, --document` | document, default `miscellanea-decas-ii-liber-i-00-19.test.xml` (preface and chapters I–III, quick) |
| `-Out FILE` | `-o, --out` | PDF file, default `build/print/<document name>.pdf` |
| `-Port N` | `-p, --port` | port, default `JINKS_PORT`, otherwise 8091 |
| `-Browser EXE` | `-b, --browser` | Edge or Chrome, default `BROWSER`, otherwise the usual install locations |
| `-Timeout S` | `-t, --timeout` | seconds to wait for paged.js, default 600 (the whole document takes about 5 min) |
| `-Reader NAME` | `-r, --reader` | account the browser logs in with (group `tei`), default `READER_USER`, otherwise `tei` |
| `-ReaderPassword PW` | `-R, --reader-password` | its password, default `READER_PASS`, otherwise `simple` |

**Output**: the PDF (default `build/print/<document name>.pdf`). Reference PDFs of the
printed book for comparison: `_data/print/balbin.pdf`, `_data/print/balbin.test.pdf`.

**Requires**: Node 22+, Edge or Chrome.

**Exit codes**: 0 PDF written, 1 failure (server, browser, no pages, timeout), 2 bad
arguments.

## test-prefetch.ps1 / test-prefetch.sh (test-prefetch.mjs)

Empties the page cache of the app (`modules/page-cache.xql`), opens a register entry in a
headless Edge or Chrome, waits while the browser prefetches the neighbouring entries
(`<link rel="prefetch">` of the block `toolbar`, `templates/balbin-blocks.html`), follows
the link "Další" and lists the requests of the entry pages (start, duration, prefetch or
document, status, header `X-Page-Cache`). Passes when the entry has prefetch links, each
was requested as a prefetch (`Sec-Purpose: prefetch`) and the next entry came from the
page cache (`hit`). The browser logs in first as a reader (`login.mjs`). Background:
`docs/development.md`, sections Register pages, Login and Page cache.

**Input**: a running instance with the app on localhost (e.g. after `generate -Keep`).

| PowerShell | Bash | Meaning |
| --- | --- | --- |
| `-Entry PATH` | `-e, --entry` | entry page in the app, default `people/wikidata-Q868` |
| `-Port N` | `-p, --port` | port, default `JINKS_PORT`, otherwise 8091 |
| `-Browser EXE` | `-b, --browser` | Edge or Chrome, default `BROWSER`, otherwise the usual install locations |
| `-Wait S` | `-w, --wait` | seconds between the load of the entry and the click on "Další", default 6 |
| `-NoClear` | `-n, --no-clear` | keep the page cache (default: empty it first) |
| `-User NAME` | `-u, --user` | user who empties the cache, default `EXISTDB_USER`, otherwise `admin` |
| `-Password PW` | `-P, --password` | password, default `EXISTDB_PASS`, otherwise empty |
| `-Reader NAME` | `-r, --reader` | account the browser logs in with (group `tei`), default `READER_USER`, otherwise `tei` |
| `-ReaderPassword PW` | `-R, --reader-password` | its password, default `READER_PASS`, otherwise `simple` |

```powershell
.\scripts\test-prefetch.ps1
.\scripts\test-prefetch.ps1 -Entry places/wikidata-Q1085 -Wait 10
```

**Output**: the requests and `OK` or `FAIL` lines on the console. Measured 2026-12-13 in
Edge: entry 1.8 s (`miss`), both prefetches 1.5–1.9 s, next entry 0.27–0.36 s (`hit`).

**Requires**: Node 22+, Edge or Chrome.

**Exit codes**: 0 check passed, 1 check failed or error (server not reachable, browser),
2 bad arguments.

## upload-data.ps1 / upload-data.sh

Prepares copies of `_data` (as `generate` does, through `src/run/prepare-data.xpl`) into
`build/upload/<target>/data` and uploads them with xst into the data package:

| Part | Source | Target collection |
| --- | --- | --- |
| `text` | `_data/text/*.xml` without `*.test.xml` | `<DATA_COLLECTION>` |
| `registers` | `_data/entities/*.xml` (persons, noble-houses, places, organizations) | `<DATA_COLLECTION>/registers` |

Documents of the same name are replaced; eXist-db indexes them on storing by the
`collection.xconf` of the data package. Afterwards the data are closed to anonymous users
again with `xst execute` (`src/xquery/set-data-permissions.xq` with the collection of the
target, copy in `build/upload/<target>/`); xst stores new resources readable for guest.

**Input**: `_data`; env file `.env.<target>` in the repository root (template
`.env.example`): `EXISTDB_SERVER` (scheme, host, port only), the editor account
`EDITOR_USER`, `EDITOR_PASS` (a member of the group `tei`, e.g. `redaktor`; without them
`EXISTDB_USER`, `EXISTDB_PASS`), optionally `DATA_COLLECTION` (default
`/db/apps/balbin-miscellanea-data/data`). The account goes to xst as variables of its
environment (they win over the file); `EXISTDB_SERVER` of the shell is ignored. The editor
closes the documents the upload created; replaced ones are only checked.

| PowerShell | Bash | Meaning |
| --- | --- | --- |
| `-Target NAME` | `-t, --target` | env file `.env.<NAME>`, default `local` |
| `-EnvFile FILE` | `-f, --env-file` | path of the env file, wins over target |
| `-Part PART` | `-p, --part` | `all` (default), `text`, `registers` |
| `-WithTest` | `-w, --with-test` | upload the test document `*.test.xml` too |
| `-DryRun` | `-n, --dry-run` | prepare the copies and show what would be uploaded, no connection |

**Output**: `build/upload/<target>/data/` (prepared copies) and the documents in the
database.

**Requires**: Morgana (MorganaXProc-IIIse), xst (`npm install -g @existdb/xst`).

**Exit codes**: 0 uploaded, 1 failure (Morgana, connection, upload, permissions), 2 bad
arguments or env file.

## install-packages.ps1 / install-packages.sh

Builds both packages with Ant and installs them with xst, the data package first:

1. `apps/balbin-miscellanea-data` → `apps/balbin-miscellanea-data/build/balbin-miscellanea-data-<version>.xar`
2. `apps/balbin-miscellanea` → `apps/balbin-miscellanea/build/balbin-miscellanea-<version>.xar`

The version is that of the package's `expath-pkg.xml`. The data package must contain text
and registers in `apps/balbin-miscellanea-data/data` (put there by `generate`, test document
included); otherwise the script refuses to build it. The test document (`*.test.xml`) is
left out of the XAR unless `-WithTest` is given, as in `upload-data`. It also refuses data that do not
match `_data` (`generate` not run after a new delivery: a copy missing, older than its
file in `_data` or without one; with `-NoBuild` a XAR older than the data; `*.test.xml`
not compared). xst skips a version installed already;
`-Force` reinstalls it. After the data package the data are closed to anonymous users with
`xst execute` (`src/xquery/set-data-permissions.xq`; the installation leaves them readable
for guest).

**Input**: the package sources in `apps/`; env file as for `upload-data`, with the admin
account `ADMIN_USER`, `ADMIN_PASS` (a DBA, e.g. admin; without them `EXISTDB_USER`,
`EXISTDB_PASS`).

| PowerShell | Bash | Meaning |
| --- | --- | --- |
| `-Target NAME` | `-t, --target` | env file `.env.<NAME>`, default `local` |
| `-EnvFile FILE` | `-f, --env-file` | path of the env file, wins over target |
| `-Part PART` | `-p, --part` | `all` (default), `data`, `app`, `users` (only the accounts, `_data/users/balbin-users.xar`, not built; not part of `all`) |
| `-NoBuild` | `-b, --no-build` | install the XARs already in `apps/*/build/` |
| `-WithTest` | `-w, --with-test` | the test document `*.test.xml` in the XAR of the data package too |
| `-Force` | `--force` | reinstall the same version |
| `-DryRun` | `-n, --dry-run` | build and show the xst commands, no connection |

**Output**: the XARs in `apps/*/build/` and the installed packages.

**Requires**: ant, xst.

**Exit codes**: 0 installed (or skipped as up to date), 1 failure (build, connection,
installation), 2 bad arguments, env file, missing data or data not matching `_data`.

## lib.ps1 / lib.sh

Shared functions of the scripts (keep both in sync): connection and XQuery over REST,
XAR installation and removal, preparing the Jinks instance (`Initialize-Jinks`,
`Start-JinksInstance`), copying the data (`Copy-Data`, `Copy-Landing`), ODD compilation,
`.existdb.json`, the pinned Jinks CLI (`@teipublisher/jinks-cli@2.6.0`), page and log checks
(list of checked pages `$AppPages` / `APP_PAGES`).

## Preparation of the data

`Copy-Data` / `copy_data` of `lib.*` run the XProc pipeline `src/run/prepare-data.xpl` in
Morgana (it replaced `scripts/prepare-data.xsl` on 2026-12-13); the source data are not
changed. Steps for each file:

1. removes indentation between elements (whitespace-only text nodes with a line break outside
   `xml:space="preserve"`), which would otherwise show as a space before punctuation;
2. makes `xml:id` values unique: the first occurrence keeps its value, further ones get the
   suffix `-dup2`, `-dup3` …;
3. text only: marks Balbín's Latin references (`tei:bibl[@resp = '#bb']`) with `xml:lang="la"`;
4. text only: no-break spaces in the Czech text (one-letter words, abbreviations, initials,
   ordinal and regnal numbers, units).

Details, running it alone and tests: `docs/development.md`, "Preparing the data for the web".
Fixes of the data for the web belong into a step of the pipeline (or into the ODD), not into
`_data`.

## build-edition.ps1 / build-edition.sh

Runs the whole data workflow of `docs/data-workflow.md` in one step: the launch scripts of the
edition repository (`balbin-miscellanea-edition`, optionally `balbin-miscellanea-family-tree`) in
the documented order, the copy of their results into `_data` and an optional deployment. The
manual annotation in OpenRefine is not part of it.

| Stage | Runs |
| --- | --- |
| `convert` | `src/scripts/conversion.ps1` of the edition: all ranges not marked `active="false"` whose DOCX exist (`-Range` limits them) |
| `check` | `src/scripts/check-conversion.ps1 -Docx <newest DOCX matching the file-filter of 00-19>`; differences (exit code 1) only a warning; without a DOCX skipped with a warning |
| `keys` | `src/scripts/transfer-wikidata.ps1 -Insert` |
| `registers` | `openrefine-to-tei.ps1 -Stages download,convert`, `authorities.ps1`, `openrefine-to-tei.ps1 -Stages embed,merge` |
| `family-tree` | `src/scripts/vsdx-to-tei.ps1` of the family tree repository (not in the default; not copied into `_data`) |
| `collect` | texts → `_data/text`, one per range not marked `active="false"`: `local/edition/text/wikidata/tei/<transfer result>.full.xml` when a `bne:transfer` targets the TEI of the range, otherwise the TEI without keys `local/edition/text/output/tei/<output-file-name>` (not converted yet: skipped with a warning); `local/edition/entities/wikidata/tei/{persons,noble-houses,places,organizations}.xml` → `_data/entities`; all checked to be well-formed first, replaced files backed up in `build/data-backup/<time>/` |

Stages run in this order whatever order they are given in; the first failure stops the run.

**Input**: the edition repository (`-EditionRepo` / `BALBIN_EDITION_REPO`, default
`V:\Projekty\Github\Daliboris\balbin-miscellanea\balbin-miscellanea-edition`) and its data
directory `..\local\edition`; for `family-tree` the family tree repository; for the deployment
the env file `.env.<target>`.

| PowerShell | Bash | Meaning |
| --- | --- | --- |
| `-Stages LIST` | stages as arguments (`convert check …` or `convert,check`) | stages, default `convert, check, keys, registers, collect` |
| `-Deploy MODE` | `-d, --deploy` | `none` (default), `upload` (`upload-data`), `package` (`generate`; with a target other than `local` then `install-packages`) |
| `-Target NAME` | `-t, --target` | env file `.env.<NAME>`, default `local` |
| `-Range IDS` | `-r, --range` (repeatable) | ranges of `convert`, default all active ranges whose DOCX exist |
| `-Docx FILE` | `--docx` | DOCX of `check`, default the newest matching the filter of 00-19 |
| `-Offline` | `-o, --offline` | no downloads (`openrefine-to-tei` without `download`, `authorities -Stages enrich`) |
| `-Force` | `--force` | `install-packages -Force` with `package` and a remote target |
| `-EditionRepo DIR` | `-e, --edition-repo` | clone of the edition |
| `-FamilyTreeRepo DIR` | `--family-tree-repo` | clone of the family trees (`BALBIN_FAMILY_TREE_REPO`) |
| `-DryRun` | `-n, --dry-run` | show the commands and copies only |

**Output**: the results of the edition in `local/edition`, `_data` replaced (backup in
`build/data-backup/`), with `-Deploy` the results of `upload-data` / `generate` /
`install-packages`.

**Requires**: what the scripts called need: Morgana, Python 3 (check), network (Wikidata, NKČR,
BDČZ unless `-Offline`); for the deployment as above. The Bash version checks well-formedness with
`xmllint`, otherwise Saxon (with `src/xslt/remove-indentation.xsl`).

**Exit codes**: 0 success (warnings listed at the end), 1 a stage or the deployment failed, 2 bad
arguments or a missing repository.
