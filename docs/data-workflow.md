# From the translation DOCX to the web app: data workflow

How the data of the web edition are produced from the Czech translation in Word (DOCX) and
the auxiliary data (OpenRefine annotation, Wikidata, the authority databases NKČR and
BDČZ), and how they get into the web app: as an installation package (XAR) or by uploading
the data into a running server. Most steps are scripted; one script runs them all in order
(`scripts/build-edition.ps1`, section [One step](#one-step-build-edition)).

## The three repositories

| Repository | Role | Results |
|---|---|---|
| `V:\Projekty\Github\Daliboris\balbin-miscellanea\balbin-miscellanea-edition` | XProc/XSLT pipelines: DOCX → TEI, data for OpenRefine, Wikidata keys, registers, authority data | in `..\local\edition` (not versioned) |
| `V:\Projekty\Github\Daliboris\balbin-miscellanea\balbin-miscellanea-family-tree` | XProc/XSLT: family trees (Visio VSDX) → TEI | in `..\local\family-tree` (not versioned) |
| `V:\ai\Claude\balbin-miscellanea` (this one) | the web app and its data package (Jinks, eXist-db); input data in `_data` | XARs, data in eXist-db |

Each repository has its own `CLAUDE.md` and `docs/`; the edition also has
`src/scripts/README.md` (the launch scripts) and `src/run/local.README.md` (Czech, map of
`local/edition` and the manual OpenRefine steps). This document connects them.

## Overview of the flow

```text
local/edition/text/input/docx/*.docx             (translation, delivered by the editors)
  │ 1 conversion                    edition: src/scripts/conversion.ps1
  ▼
local/edition/text/output/tei/<range>.xml        TEI without keys
local/edition/text/output/open-refine/…          entities for annotation
  │ 2 check-conversion (wording DOCX vs. TEI)
  │ 3 annotation (manual): UDPipe, OpenRefine → JSON exports in local/edition/entities/open-refine
  ▼
  │ 4 insert-wikidata + transfer-wikidata          keys @key="wikidata-Q…" / "balbin-…"
  ▼
local/edition/text/wikidata/tei/<range>.xml      TEI with keys
  │ 5 openrefine-to-tei download,convert → authorities → openrefine-to-tei embed,merge
  ▼
local/edition/entities/wikidata/tei/{persons,noble-houses,places,organizations}.xml   registers
local/edition/text/wikidata/tei/<range>.full.xml                                       text + registers in standOff
  │ 6 collect: copy into this repository (+ TEI without keys of the other active ranges)
  ▼
_data/text/*.xml, _data/entities/*.xml
  │ 7a generate + install-packages  (XAR of the data package and of the app)
  │ 7b upload-data                  (data only, into an installed data package)
  ▼
eXist-db: /db/apps/balbin-miscellanea-data/data (+ /registers), /db/apps/balbin-miscellanea
```

The family trees (VSDX → TEI) are a separate branch; the web app does not show them yet
(section [Family trees](#7-family-trees-optional)).

## Prerequisites

| Tool | Needed for | Note |
|---|---|---|
| PowerShell 7 or Git Bash | all scripts | `.ps1` and `.sh` behave the same |
| MorganaXProc-IIIse (command `Morgana` on `PATH`) with Saxon 13 | all pipelines of the edition and of the family trees; `src/run/prepare-data.xpl` of this repository (`generate`, `upload-data`) | project configuration `src/run/config.xml` of the edition is passed by the scripts |
| git submodules of the edition | pipelines of the edition | `git submodule update --init` after cloning (`src/includes/`) |
| Python 3 (standard library) | `check-conversion` | `revision` needs `lxml` and Node.js too |
| network access | Wikidata (`openrefine-to-tei` stage `download`), NKČR/BDČZ (`authorities` stage `download`) | without network: `-Offline` of `build-edition` uses the caches |
| OpenRefine | annotation of the entities (manual) | exports as JSON |
| Ant, Docker, npm/npx | `generate`, `install-packages`, `upload-data` of this repository | details in `scripts/README.md` |
| local Jinks clone on the latest `origin/main` | `generate` | `V:\Projekty\Github\e-editiones\jinks` (`-JinksDir`) |
| xst (`npm install -g @existdb/xst`) | `upload-data`, `install-packages` | tested with 4.1.2 |
| `.env.local`, `.env.production` | connection of `upload-data` and `install-packages` | template `.env.example`; production filled in by the user |

The edition expects the unversioned data directory `local` next to its repository:
`V:\Projekty\Github\Daliboris\balbin-miscellanea\local\edition` (and `local\family-tree`).

## Step by step

Commands of the edition run from its repository folder
(`cd V:\Projekty\Github\Daliboris\balbin-miscellanea\balbin-miscellanea-edition`); relative
paths given to the parameters of its XProc scripts are resolved against `src/run/`.

### 0. Once: page images and configuration

- `src/scripts/facsimiles.ps1` downloads the page images listed in `src/data/facsimiles.xml`
  (needed only for local copies; the web app shows the IIIF images of the libraries).
- The ranges of chapters are configured in the edition, not in the scripts:
  - `src/data/conversion.xml` – one `bcl:range` per range: `file-filter` (regular expression
    choosing the DOCX), `output-file-name`, `document-id`, `subtitle`, `starting-chapter`,
    `header`, `facsimiles`, `volume`; `active="false"` for superseded ranges.
  - `src/data/wikidata-insertion.xml` – `bne:range` (OpenRefine exports of a range → keyed
    TEI) and `bne:transfer` (keys carried into the current conversion, e.g. 00-19). The
    `result` of a transfer is the text that becomes `<result>.full.xml` and goes to the web.

### 1. New translation: DOCX into the input folder

- Save the DOCX into `local/edition/text/input/docx/`. Its name must match the `file-filter`
  of exactly one active range (00-19: `…00-19…docx`); move older versions to `old/`,
  otherwise the conversion of the range takes them too.
- Optional editors' review before the conversion: `src/scripts/revision.ps1 -Docx <file>`
  (comments, footnote periods as tracked changes; `docs/revision.md` of the edition).

### 2. Conversion DOCX → TEI

```powershell
src/scripts/conversion.ps1 -Range 00-19
```

Results in `local/edition/text/output/`: `tei/` (TEI for TEI Publisher, with facsimiles),
`jinn-tap/`, `open-refine/` (entities with context + `open-refine/<range>/*.txt` for
UDPipe); intermediate results in `_/debug/` of the edition. Without `-Range` all active
ranges whose DOCX exist are converted. Unknown range: error `bcl:unknown-range`.

### 3. Check of the conversion

```powershell
src/scripts/check-conversion.ps1 -Docx ..\local\edition\text\input\docx\<file>.docx
```

Compares the wording of the DOCX and of the TEI of 00-19, report in
`_/debug/conversion-check.md` of the edition (`docs/conversion-check.md` there). Exit code
1 means differences, but also a Python error (e.g. a missing DOCX): read the report. Always
give `-Docx`; the default is a fixed, older file name.

### 4. Annotation of the entities (manual, new chapters only)

Only for chapters not annotated yet; already annotated chapters keep their exports. The
steps are in `src/run/local.README.md` of the edition (section OpenRefine), in short:

1. empty `local/edition/entities/data/named-entities/udpipe` (old results would be reused);
2. `Morgana "-config=src/run/config.xml" src/run/balbin-entities.xpl -option:range=<range>`
   (UDPipe, base forms of the names → `local/edition/entities/data`);
3. `Morgana "-config=src/run/config.xml" src/run/local.open-refine.xpl -option:range=<range>`
   (tables for OpenRefine in `resources/data` next to the repository; entities annotated
   earlier are taken from `entities/open-refine-wikidata.xml`);
4. in OpenRefine: reconcile with Wikidata, fill in the columns (WikidataID, VIAF, NK ČR AUT,
   Identifikátor, Poznámka …);
5. export every project as JSON into `local/edition/entities/open-refine/`; the file name
   must match the `exports` expression of its `bne:range`, e.g.
   `balbin-instituce-08-15-1-047-II.json` for `^.*-08-15-.*II\.json$`;
6. a new range of chapters needs a new `bne:range` in `src/data/wikidata-insertion.xml`
   (its `source` is the TEI the annotation was made from: its `xml:id` must match the
   column `ID`) and a `bne:source range="…"` in the transfer.

Rows without a WikidataID get a local key `balbin-<type>-<slug>` (rules in
`local.README.md`).

### 5. Keys into the text

```powershell
src/scripts/transfer-wikidata.ps1 -Insert
```

`-Insert` first runs `insert-wikidata` (keys from the exports into the TEI of each range,
`local/edition/text/wikidata/tei/<range>.xml`), then the transfer carries them into the
current conversion (`…/miscellanea-decas-ii-liber-i-00-19.xml`) by tables of IDs.
**Check the reports** in `local/edition/text/wikidata/reports/`: `<range>.report.xml`
(unmatched, ambiguous, conflicting rows) and `00-19.report.xml` (`bne:keyed-unmatched` –
keys not carried over, to be annotated by hand; `bne:fuzzy` – mapped by similar text, to be
checked).

### 6. Registers, authority data, text with registers

Always in this order (`src/scripts/README.md` of the edition):

```powershell
src/scripts/openrefine-to-tei.ps1 -Stages download,convert   # Wikidata records, registers
src/scripts/authorities.ps1                                  # NKČR and BDČZ data into the registers
src/scripts/openrefine-to-tei.ps1 -Stages embed,merge        # registers into the text (.full.xml), merged export
```

- `download` fetches the Wikidata JSON of every WikidataID (`entities/wikidata/{json,xml}`);
  `convert` writes the registers `persons.xml`, `noble-houses.xml`, `places.xml`,
  `organizations.xml` into `local/edition/entities/wikidata/tei/` (entries with local keys
  included).
- `authorities` adds sort forms and the data of the NKČR and BDČZ records to these
  registers in place (cache in `entities/authorities`; `-Stages enrich` works offline from
  it; `docs/authorities.md` of the edition). **It must run after every `convert`**, which
  rewrites the registers.
- `embed` copies the registers into the `standOff` of the keyed text:
  `local/edition/text/wikidata/tei/miscellanea-decas-ii-liber-i-00-19.full.xml`; `merge`
  writes `entities/open-refine-wikidata.xml` for annotating further chapters.

### 7. Family trees (optional)

In the family tree repository:

```powershell
src/scripts/vsdx-to-tei.ps1
```

Reads `local/family-tree/input/vsdx/*.vsdx` and `input/relations/*.relations.xml`, links
the boxes to the TEI of the edition (`local/edition/text/output/tei/…00-19.xml`, so after
step 2), writes graphs and TEI into `local/family-tree/output/{graph,tei}`; the summary
must show zero issues and zero failed checks. The SVG and the integration into the web app
are not done yet (`docs/design.md` there): the TEI is not copied into `_data`.

### 8. Into this repository: `_data`

Copy the results (or let `build-edition` do it, stage `collect`, with a backup in
`build/data-backup/<time>/`):

| From `local/edition` | To |
|---|---|
| `text/wikidata/tei/miscellanea-decas-ii-liber-i-00-19.full.xml` (text with keys and registers) | `_data/text/` |
| `text/output/tei/<output-file-name>` of every other range of `conversion.xml` not marked `active="false"` (TEI without keys; now `miscellanea-decas-ii-liber-ii-pars-i-iv.xml`, `balbin-animadversiones-ad-clypeos.xml`) | `_data/text/` |
| `entities/wikidata/tei/persons.xml`, `noble-houses.xml`, `places.xml`, `organizations.xml` | `_data/entities/` |

A range gets its keyed text (`<result of the transfer>.full.xml`) when a `bne:transfer` of
`wikidata-insertion.xml` has the TEI of the range as its `target`; all other active ranges
go to the web as converted, without keys: the names in them are not linked to the
registers. A range not converted yet (no TEI) is skipped with a warning; a missing keyed
text is an error.

`_data` is replaced only as a whole by such a delivery; it is never fixed by hand. Fixes of
the data for the web belong into a step of `src/xproc/prepare-data-xpc-lib.xpl` (applied to
the copies by `generate` and `upload-data`; `docs/development.md`, "Preparing the data for
the web") or the ODD. The test document of the print
(`_data/text/*.test.xml`, preface and chapters I–III) is not produced by any pipeline and
stays as it is; it is only used for checking the print.

### 9. Into the web app

Two ways; both read `_data` and prepare copies through `src/run/prepare-data.xpl` (no-break
spaces in the Czech text among others).

| | A. Installation packages (XAR) | B. Uploading the data |
|---|---|---|
| when | first installation; a change of the app (ODD, `config.json`, templates), of the index configuration or of Jinks; a new server | only the text and/or the registers changed, the packages are installed already |
| commands | `.\scripts\generate.ps1 -Keep`, then `.\scripts\install-packages.ps1 -Target <target>` | `.\scripts\upload-data.ps1 -Target <target> [-Part text\|registers]` |
| result | `apps/balbin-miscellanea-data/build/balbin-miscellanea-data-<version>.xar` (data included) and `apps/balbin-miscellanea/build/balbin-miscellanea-<version>.xar`, installed data package first | documents of the same name replaced in `/db/apps/balbin-miscellanea-data/data` and `…/data/registers` |
| note | a new data package replaces its whole collection; xst skips an installed version unless `-Force` (or raise the version in `expath-pkg.xml`); the test document only with `-WithTest` | indexed on storing, no reindex, no ODD compilation; the test document only with `-WithTest` |

- `generate` starts a fresh eXist-db with Jinks on `localhost:8091`, copies `_data` into the
  data package, regenerates both packages, compiles the ODDs and checks the pages and
  `exist.log`; with `-Keep` the instance stays running with both packages installed
  (`http://localhost:8091/exist/apps/balbin-miscellanea/`), so for the local instance no
  `install-packages` is needed.
- The XARs can also be installed by hand (eXist-db dashboard, package manager): first the
  data package, then the app.
- Target: `.env.<target>` in the repository root (`EXISTDB_SERVER`, `EXISTDB_USER`,
  `EXISTDB_PASS`, optionally `DATA_COLLECTION`); `install-packages` needs a DBA. The
  production server is deployed by the user only.

### 10. Check

- pages of the app: text `…/miscellanea-decas-ii-liber-i-00-19.xml` (or `….full.xml`, as
  named in `_data/text`), registers
  `…/people`, `…/noble-houses`, `…/places`, `…/organizations` (generate checks them on the
  development instance);
- print: `.\scripts\print-pdf.ps1` (or `generate -PrintPdf`), PDF in `build/print/`;
- record the delivery (date, DOCX, Jinks commit printed by `generate`) in
  `docs/changes.md`.

## One step: `build-edition`

`scripts/build-edition.ps1` (Git Bash: `sh scripts/build-edition.sh`) runs steps 2–9 in
order; step 4 (OpenRefine) stays manual. Help: `-Help` / `--help`.

| Stage | Runs | Step |
|---|---|---|
| `convert` | `conversion.ps1` (edition): all ranges not marked `active="false"` whose DOCX exist; `-Range` limits them | 2 |
| `check` | `check-conversion.ps1 -Docx <newest DOCX matching the filter of 00-19>`; differences only a warning; no DOCX: skipped with a warning | 3 |
| `keys` | `transfer-wikidata.ps1 -Insert` | 5 |
| `registers` | `openrefine-to-tei.ps1 -Stages download,convert`, `authorities.ps1`, `openrefine-to-tei.ps1 -Stages embed,merge` | 6 |
| `family-tree` | `vsdx-to-tei.ps1` (family tree repository); not in the default | 7 |
| `collect` | copy into `_data` (keyed text of 00-19, TEI without keys of the other active ranges, registers), backup in `build/data-backup/<time>/`, results checked to be well-formed XML | 8 |

Default stages: `convert, check, keys, registers, collect`. They always run in this order;
the first failure stops the run (exit code 1). Then `-Deploy`:

- `none` (default) – stop; `_data` is ready;
- `upload` – `upload-data.ps1 -Target <target>` (9B);
- `package` – `generate.ps1` (9A); with `-Target local` it keeps the instance running with
  the new packages (`-Keep`), with another target `install-packages.ps1 -Target <target>`
  follows (`-Force` reinstalls the same version).

Other options: `-Range` (ranges of the stage convert), `-Docx`, `-Offline` (no downloads:
`openrefine-to-tei` without `download`, `authorities -Stages enrich`), `-EditionRepo`,
`-FamilyTreeRepo` (or `BALBIN_EDITION_REPO`, `BALBIN_FAMILY_TREE_REPO`), `-DryRun` (show the
commands and copies only).

Typical runs:

```powershell
.\scripts\build-edition.ps1 -DryRun                    # what would run
.\scripts\build-edition.ps1 -Deploy package            # new DOCX → local instance with new packages (:8091)
.\scripts\build-edition.ps1 -Stages keys,registers,collect -Deploy upload   # new OpenRefine exports → data into the running local instance
.\scripts\build-edition.ps1 -Stages registers,collect -Offline -Deploy upload   # registers again from the caches
.\scripts\build-edition.ps1 -Stages collect -Deploy package -Target production -Force   # results ready → production (user)
```

The scripts of the edition run in the same PowerShell process (or `bash` for the `.sh`
version); their output appears as it is, a summary of the warnings comes at the end.

## Pitfalls

- Texts without facsimiles (Liber II, Animadversiones: `pb/@facs` empty, no `facsimile`)
  get a link to the IIIF manifest of the witness from the ODD all the same; the API answers
  404 ("unknown document or witness"), so the facsimile panel of these texts stays empty
  (`docs/gotchas.md`).
- `check-conversion` ends with 1 for differences and for errors alike; `build-edition`
  therefore chooses an existing DOCX itself and skips the check when there is none.
- `authorities` after every `openrefine-to-tei -Stages convert`, `embed` after
  `authorities`; otherwise the text in the web carries registers without authority data.
- New chapters without annotation get no keys: the transfer reports their names as
  unmatched; the web shows them without links.
- Installing the data package replaces data uploaded by `upload-data` since; upload them
  again if they are newer than the XAR.
- The registers in `_data/entities` are what the app shows; the `standOff` of the text is
  not used (`docs/gotchas.md`).
- Duplicate `xml:id` and indentation in the data are fixed only in the copies
  (`src/run/prepare-data.xpl`); report them to the edition so they are fixed at the source.
