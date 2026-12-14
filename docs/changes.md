# Changes

## 2026-12-14 – the package of the accounts moved to `_data/users/`

- **Request:** `docker/users` does not belong under `docker`, the package of the accounts
  is used for production too; move it into the ignored folder `_data` and adjust the
  scripts.
- **What:** `balbin-users.xar` moved from `docker/users/` to `_data/users/`;
  `$UsersXar` / `USERS_XAR` in `scripts/lib.*`, help of `generate.*` and
  `install-packages.*`, `scripts/README.md`, `.env.example`, `CLAUDE.md`,
  `docs/development.md` (also `_data/users/`, `_data/design/` in the layout). `.gitignore`:
  the entry `docker/users/` dropped (`_data/` covers it). `docs/gotchas.md`: `_data` holds
  files the edition does not deliver. Entries below keep the old path.
- **Why:** `docker/` is the development instance; the accounts are installed on the
  production server as well, next to the other local inputs outside git.

## 2026-12-14 – `install-packages -Part users`: the package of the accounts

- **Request:** install the package of the accounts `balbin-users.xar` with
  `install-packages` too (`-Part users`).
- **What:** `scripts/install-packages.ps1`, `.sh`: `-Part users` / `--part users`
  installs `docker/users/balbin-users.xar` (`$UsersXar` / `USERS_XAR` in `lib.*`) with
  xst as the admin; no build, no check of the data, no closing of the data; a missing
  XAR → exit code 2. Not part of `all`. Help, `scripts/README.md`, `docs/development.md`.
  `docs/gotchas.local.md` (moved there from `docs/gotchas.md`): the production server
  sends no intermediate certificate (xst: "unable to verify the first certificate"); the
  fix with `NODE_EXTRA_CA_CERTS` (`YE2` + `Root YE`) verified.
- **Why:** no script installed the accounts; the test instance got them by hand, the
  production server not at all, and without them nobody of the group `tei` can read
  the data nor `upload-data` write them. Outside `all`: it is installed once per server
  (its `post-install.xql` skips existing groups and users, so a reinstall changes no
  password).
- **Then (same day):** `generate.ps1`, `.sh` install the accounts before the data package
  (as on the server), when `docker/users/balbin-users.xar` exists (otherwise a warning:
  only `tei/simple` of TEI Publisher); exit code 1 when the group `redaction` is missing
  afterwards. Request: the data package must not be installed before the accounts.
- **Verified:** dry-runs of both versions (`-Part users`, with `-Force` and `-Target
  production`), `-Part bad` → exit code 2, `-Part app` unchanged; help of both. No real
  installation: no local instance was running.

## 2026-12-14 – The test document stays off the server

- **Request:** the test document `miscellanea-decas-ii-liber-i-00-19.test.xml` must not be
  uploaded to the production server.
- **What:** `apps/balbin-miscellanea-data/build.xml` (own file): `<exclude
  name="data/**/*.test.xml" if="exclude.test"/>`. `scripts/install-packages.ps1`, `.sh`:
  build the data package with `ant -q -Dexclude.test=true` unless `-WithTest` /
  `--with-test` (new option); a XAR given with `-NoBuild` that contains `*.test.xml` is
  refused without it (exit code 2). `generate` keeps the test document (plain `ant -q`),
  `upload-data` left it out already. Help, `scripts/README.md`, `docs/development.md`,
  `docs/data-workflow.md`.
- **Why:** `generate` copies the test document into the data package for the print checks
  and the XAR carried it to every server.
- **Verified:** test instance :8092, `install-packages -Part data -Force`: the data
  collection without the test document; XAR with it and `-NoBuild` → exit code 2, with
  `-WithTest` 0; Bash: build without/with `--with-test` gives a XAR without/with it.
- **Fix (same day):** the PowerShell version passed `-q` to ant of the app as `- q` (a
  one-element array from `if` unwrapped to a string, splatted per character; ant: "Unknown
  argument: -"); `$antArgs` is now `[string[]]`. Verified: ant of the app with the fixed
  splatting builds.

## 2026-12-14 – `generate` deletes old copies of `_data`; checks follow the name of the text

- **Request:** fix the deletion of old copies in `generate` and the checks in `lib`.
- **What:** `scripts/lib.ps1`, `lib.sh`: `Copy-Data` / `copy_data` deletes copies in the
  target (`data/`, `data/registers/`) without a file in `_data/text` / `_data/entities`
  before Morgana writes the new ones (message `removed old copy …`); `*.test.xml` is kept;
  an empty or missing source folder deletes nothing. New `$MainDocument` / `MAIN_DOCUMENT`:
  the keyed text of chapters 00-19 as named in `_data/text` (`….full.xml`, otherwise
  `….xml`), used in the checked pages and in the guest checks (were fixed to
  `….full.xml`). Examples in the help of `print-pdf.*`; `docs/development.md` (URLs),
  `docs/data-workflow.md`, `docs/gotchas.md`.
- **Why:** after the delivery of 2026-12-13 the old `…-00-19.full.xml` stayed in the data
  package and the checks asked for it, while `_data` has `…-00-19.xml`.
- **Verified:** on a copy in the scratchpad both versions delete an old text and an old
  register, keep `*.test.xml`, write the four registers and three texts; the name is
  `….xml`, with a `….full.xml` in `_data/text` that one. Reader and guest checks of
  `lib.ps1` against the test instance (:8092, current texts): all OK. `generate` not run.

## 2026-12-14 – Installation of the packages checks the data against `_data`; local test of the two accounts

- **Request:** test locally (eXist-db in Docker) that `install-packages` works under the
  admin and `upload-data` under the editor `redaktor` (group `redaction`), so that it works
  on the remote server too; then add a check of the data and fix the name of the group.
- **Test** (container `balbin-accounts-test`, plain eXist-db 6.4.1 on :8092 with the
  libraries of the app, admin with a password, accounts of `docker/users/balbin-users.xar`,
  env file `.env.accounts-test`): both scripts passed; `redaktor` (primary group `tei`,
  also `redaction`, `translation`, `annotation`) writes through `tei` and closes what the
  upload created; guest gets 401 from the data over REST and 302 from the pages, `tei` and
  `redaktor` 200. Found: the data package held the data of before the delivery of
  2026-12-13 (only `…-00-19.full.xml`), so the installed text was the old one and the
  upload added the new one under another name.
- **What:** `scripts/install-packages.ps1`, `.sh`: before building (and with `-NoBuild`)
  the data package must match `_data` (every file of `_data/text` and `_data/entities`
  has a copy not older than it, no copy without a file in `_data`, `*.test.xml` left out;
  with `-NoBuild` the XAR not older than the data), otherwise exit code 2 with the list of
  differences. Help updated. `.gitignore`: `docker/users/` (package of the accounts,
  passwords in its `repo.xml`). Docs: the package of the accounts is `balbin-users`, the
  group `administration` (was `balbin-miscellanea-web-users`, `administratio`), also in
  comments of `.env.example`, `set-data-permissions.xq`, `page-cache.xql`.
- **Why:** only `generate` copies `_data` into the data package; without it the XAR
  silently carries the previous delivery.
- **Verified:** on the repository (stale data) both versions end with exit code 2 and the
  same list; on a copy in the scratchpad: matching data 0, an old copy 2, an extra copy 2,
  `-NoBuild` with an older XAR 2; `-Part app` skips the check.

## 2026-12-14 – Own text of the landing page, not listed among the documents

- **Request:** replace the text of `landing.xml` with a short text based on the content of
  the translations (only `<header>` and `<section id="about">`, keep `<section
  id="bottom">`, the other sections may go); `landing.xml` should not appear in the list
  of documents on `browse.html`.
- **What:**
  - `src/landing/landing.xml` (new, own file): divisions `hero` and `about` in Czech and
    English (the edition, the two books of the second decade of 1687, the
    *Animadversiones ad clypeos*, facsimiles and registers; link to `browse.html`); the
    sections `highlights`, `team`, `section`, `partners` of the profile document are gone.
  - `scripts/lib.*`, `generate.*`: `Copy-Landing` / `copy_landing` copy this file into the
    data package (was: `data/landing/*.xml` of the app, the document of the profile, listed
    in `.jinks.json`); help and `scripts/README.md` updated.
  - `apps/balbin-miscellanea/config.json`: `defaults.data-exclude` adds
    `doc($config:data-root || '/landing/landing.xml')//tei:text` (appended to the two
    exclusions of `base10`; `modules/generated-config.xql` regenerated).
- **Why:** the profile document had placeholder text of Jinks; the landing document lies
  in the data collection of the data package, so browse listed it as a text.
- **Verified** (8091, `jinks update --sync`, document uploaded over REST): `index.html`
  shows the new text in Czech and with `?lang=en` in English; `api/collection` lists the
  three texts (four entries with the test document) without `landing.xml`; guest reads
  `landing.xml` over REST (200). `generate` not run.

## 2026-12-14 – Notice and return after the redirect to the login

- **Request:** after the redirect (302) the user did not know a login was needed.
- **What:** `pc:deny` (`modules/page-cache.xql`) redirects to
  `index.html#login=<path>` (path relative to the app, new `pc:return-path`);
  `resources/scripts/balbin.js` opens the login dialog of `pb-login` there by itself
  (`auto`) with the notice `balbin.login-required` (new key in
  `resources/i18n/balbin/cs.json`, `en.json`) and returns to the path after the login.
  `scripts/lib.*`: the access checks require the `Location` `…/index.html#login=%2F…`.
- **Why:** the start page alone did not say why the user was there; the fragment keeps
  one cached start page and works behind a proxy; a dialog on the start page instead of
  a separate login page keeps the basic information of the edition in view.
- **Verified** (8091, headless Edge): `/people/wikidata-Q868` → start page with the dialog
  and the notice → login `tei`/`simple` → back on `/people/wikidata-Q868`; a document with
  `?view=div` keeps its query string; a wrong password leaves the user on the start page
  with the message of `pb-login`; guest checks of `lib.ps1`/`lib.sh` pass.

## 2026-12-14 – Login required to read the edition

- **Request:** reading the app should need a login, as in the previous version
  (`controller.xql`); only the start page `index.html` stays open to anonymous users. The
  accounts come from the package `balbin-miscellanea-web-users`; readers are members of
  the group `tei`.
- **What:**
  - `src/xquery/set-data-permissions.xq` (new): the data collection of the data package
    to group `tei`, collections `rwxrwx--x`, resources `rw-rw----`; `landing/` public.
    Run by `generate` (REST), `install-packages` (after the data package) and
    `upload-data` (after the upload) with `xst execute`.
  - `modules/page-cache.xql`: access check before the cache in every handler
    (`pc:guarded`, `pc:is-reader`, `pc:deny`): pages except `index.html` redirect
    anonymous users (302) to `index.html`, the table of contents and the popovers answer
    401. New handler `pc:print` for `/print/{docid}` (copy of the route of `api.json` in
    `page-cache.json`, not cached). The cache keeps pages for every user, keyed by the
    sorted groups (was: only `guest`); the stamp skips collections the user may not read
    and watches `data/landing`. The popover is `Cache-Control: private` (was `public`).
  - `scripts/lib.*`: page checks of `generate` as the reader `tei`/`simple`
    (`READER_USER`/`READER_PASS`), new access checks of `guest` (`Test-GuestAccess` /
    `check_guest`), `Set-DataPermissions` / `set_data_permissions`.
  - `scripts/login.mjs` (new), `print-pdf.*`, `test-prefetch.*`: the headless browser
    logs in through `/api/login` (options `-Reader`/`-ReaderPassword`,
    `--reader`/`--reader-password`).
  - two accounts (user's request): `install-packages` installs the XARs as the admin
    (`ADMIN_USER`/`ADMIN_PASS`), `upload-data` uploads the documents as an editor of the
    group `tei` (`EDITOR_USER`/`EDITOR_PASS`); both fall back to `EXISTDB_USER`/
    `EXISTDB_PASS`. `set-data-permissions.xq` works without DBA rights too: it closes
    what the editor owns and checks the rest. `.env.example`, `.env.local` (editor
    `tei`/`simple`).
  - `docs/development.md` (section Login), `docs/gotchas.md`, `scripts/README.md`.
- **Why not the controller:** `controller.xql` belongs to Jinks (`.jinks.json`), and the
  redirect of the previous version guarded only HTML pages, while the API and the REST
  interface of eXist-db served the text and the registers to anyone. The permissions of
  the data close every path; the check in the page cache gives the redirect and keeps
  cached pages from anonymous users.
- **Verified** (8091): as `guest` `index.html` 200, `browse.html`, a document, a register
  entry and `/print/…` 302 to `index.html`, table of contents 401, data over REST 401,
  `landing.xml` 200; as `tei` all pages of `generate` 200; login and logout through
  `/api/login` (cookie); `test-prefetch` (`.ps1`, `.sh`) passes, `print-pdf` (`.ps1`,
  `.sh`) prints 18 pages, a wrong reader password ends with exit code 1;
  `upload-data -Part registers` into `.env.local` closes the data again (as `tei` in Bash;
  in PowerShell as a temporary editor `editor-test`, removed afterwards: a register
  deleted before the upload was created anew and closed, the rest checked); as an editor
  an open document of another owner fails with `local:not-closed`;
  `install-packages -DryRun` uses `ADMIN_USER`. A full `generate` run has not been done
  yet.

## 2026-12-13 – Marginal summaries inside a heading in the size of the text

- **Request:** the marginal summaries of Animadversiones still looked different from those
  of Miscellanea (larger, bold).
- **What:** `resources/odd/balbin.css` (`#view .margin-note`): the size is
  `--pb-content-font-size` × `--pb-zoom-factor` × 0.7 (was `0.7em`), the weight normal,
  no letter spacing or text transform taken from the parent.
- **Why:** 4 of the 5 marginal summaries of Animadversiones lie inside `head` (in
  Miscellanea 1 of 398; the rest in `p`); `0.7em` referred to the heading and the bold
  weight of the heading was inherited.
- **Verified** (8091): screenshots (headless Edge, 1700 px) of Animadversiones p. 27 and
  Liber I p. 1: the summaries of both in the same size and weight. The print keeps its own
  rule (8pt, `.print-edition .margin-note`); not changed.

## 2026-12-13 – Page numbers of a text without facsimile in the left margin

- **Request:** in Animadversiones ad clypeos the page numbers stood on the right (among the
  marginal summaries) and took the size of a heading, unlike the two parts of Miscellanea.
- **What:** `resources/odd/balbin.css`: the rule for page numbers matches `#view .pb`
  (was `#view .pb.facs`) and resets the background and rounded border the base CSS gives
  `.pb:not(.facs)`.
- **Why:** a document without facsimile gets the plain page break (class `pb` only)
  instead of `pb-facs-link` (classes `facs pb`); the rule did not reach it, so the base CSS
  of the ODD compiler applied (float right, `font-size: 1em`, bubble).
- **Left to the edition:** in `_data` 13 of the 30 `pb` of Animadversiones have
  `n="[15] "` (brackets, trailing space) and no `xml:id`; the plain page break shows `@n`
  as is, so these numbers appear in brackets and cannot be linked by id. The source of the
  edition will fix it (user's decision, 2026-12-13).
- **Verified** (8091): compiled `transform/balbin.css` holds the rule; screenshots (headless
  Edge) of Animadversiones pp. 14 (number in a heading) and 27 and of Liber I p. 3: the
  number on the left in the size of the text.

## 2026-12-13 – Witness switch by the witnesses of the text

- **Request:** the menu "Exemplář faksimile" offers only the witnesses the text has
  (Liber II one, Liber I two, Animadversiones none); with one witness a menu with one item.
- **What:**
  - `modules/balbin-api.xql`: `bm:witnesses($doc)`, the witnesses of the document
    (`@n` of `TEI/facsimile/facsimile`, order ONB, NKP).
  - `templates/balbin-blocks.html`: the items of `pb-select-feature` are generated from
    `bm:witnesses`; without a witness the switch is left out.
  - `resources/odd/balbin.odd` (model of `pb`): default witness = the first one the
    document has (was ONB); a witness the document lacks is replaced by it; a document
    without facsimile gets the plain page break instead of `pb-facs-link`.
- **Why:** the items and the default were fixed (ONB, NKP / ONB): Liber II requested the
  ONB manifest (404) and Animadversiones `pb-facs-link` to a missing manifest.
- **Verified** (8091, HTTP): items Liber I ONB + NKP, Liber II NKP, Animadversiones no
  switch; `pb-facs-link` of Liber I follows `user.witness` (ONB, NKP, `0` → ONB), of
  Liber II always NKP; manifests used answer 200; Animadversiones plain page breaks; no new
  errors in `exist.log`. **Not verified** in a browser (menu with one item, its label).

## 2026-12-13 – No request of the manifest under `undefined`

- **Request:** fix the request `…/undefined/api/manifest/…` seen on every page with a
  text.
- **What:** `resources/scripts/balbin.js`: the wrapper of `pb-tify._initViewer` returns
  while `getEndpoint()` is `undefined` (before `pb-page-ready`); the call of `pb-tify` on
  `pb-page-ready` creates the viewer.
- **Why:** the first `pb-show-annotation` of `pb-facs-link` (`emit-on-load`) came before
  `pb-page-ready`, which sets the endpoint; the manifest URL was resolved against
  `undefined`, Tify requested it (404) and the viewer was created a second time with the
  right URL.
- **Verified** in headless Edge (8091): chapter view of chapter IX, page 22, page 22 with
  witness NKP: no request under `undefined`, the manifest requested once, the facsimile
  loads its images.

## 2026-12-13 – Popovers of the references loaded on demand; table of contents cached

- **Request:** loading a chapter in the chapter view took long; find out what slows it
  and load the popovers asynchronously (pb-popover `remote`, TEI Publisher FAQ); cache the
  table of contents.
- **Findings** (chapter IX, 8091): the page without the page cache 6.2 s, of it the
  chapter 4.8 s (391 kB): each of its 510 references looked up its register entry twice
  and embedded the rendered entry; the table of contents 2.4–2.9 s on every load; the
  register sidebar ~1.7 s; the browser ~1 s. A logged in user bypasses the page cache.
- **What:**
  - `resources/odd/balbin.odd`: the reference models of `persName`, `placeName`,
    `orgName` output `pb-popover remote="api/entity-popup/<key>"` with a loading label
    (`pb-i18n` `dialogs.loading`) instead of the embedded entry; parameter `entry`
    replaced by `key` (one lookup left, for the link).
  - `modules/balbin-api.xql`: `bm:entity-popup` renders the entry (`div.entity-popup`,
    the same HTML as before; 404 for an unknown key).
  - `modules/page-cache.xql`, `page-cache.json`: `pc:cached#3` with `$any-user` (cache for
    every user); routes `/api/document/{id}/contents` (`pc:toc`) and
    `/api/entity-popup/{key}` (`pc:entity-popup`, `Cache-Control: max-age=600`).
- **Why:** the chapter view of long chapters took 5–6 s; the table of contents was
  rendered anew on every page load.
- **Verified** (8091): chapter IX 4.8 s → 1.4 s and 391 → 200 kB, chapter III 3.0 →
  0.8 s; the page without the cache 6.2 → 2.5 s; table of contents 2.6 s once, then
  0.05 s (also for admin); the popover endpoint gives the same HTML as was embedded;
  headless Edge: hover over a reference loads and shows the entry, the table of contents
  still marks the current chapter.

## 2026-12-13 – Current section marked in the table of contents

- **Request:** highlight in the table of contents the heading under which the displayed
  passage (page or chapter) falls; variant (a): the division where the page or chapter
  starts, changing only when another page or chapter is loaded.
- **What:** `resources/scripts/balbin.js`: after every `pb-update` of the main `pb-view`,
  on load and when the table of contents arrives, the division is looked up in the
  rendered text (page view: the innermost division around the first text after the page
  break; chapter view: the chapter) and its `pb-link` gets the class `active` and
  `aria-current="location"`, the `details` around it are opened and it is scrolled into
  view of the panel (not while the panel is hidden). `resources/css/balbin.css`: focus
  background also for top-level items without subsections, bold, bar at the left edge.
- **Why:** `pb-link` marks itself only on `pb-visible`, which nothing in the edition
  emits, so the table of contents showed no position (`docs/gotchas.md`).
- **Verified** in headless Edge (DevTools protocol, instance 8091): pages 1, 3 (end of
  chapter I, start of II → I), 11–13 (subchapters 1., 2., 2. rodokmen of chapter IV), 22
  (VII), chapter view of IV and VII, paging forward 11 → 14 (→ V).

## 2026-12-13 – Data preparation as an XProc pipeline; no-break spaces in the Czech text

- **Request:** before the text goes into the database, replace the space after one-letter
  prepositions and conjunctions with a no-break space, also after abbreviations, in numbers
  and units, in the Czech text only; reuse the code of
  `balbin-miscellanea-print/src/xslt/idml-nonbreaking-spaces.xsl`; several XProc steps
  rather than one XSLT.
- **What:**
  - `src/run/prepare-data.xpl` (entry) and `src/xproc/prepare-data-xpc-lib.xpl` (library,
    prefix `bmw`) replace `scripts/prepare-data.xsl` (removed). Steps per file:
    `bmw:remove-indentation` and `bmw:make-ids-unique` (the two templates of the former XSLT,
    now `src/xslt/remove-indentation.xsl`, `src/xslt/make-ids-unique.xsl`), text only
    `bmw:mark-language` (`xml:lang="la"` on `tei:bibl[@resp = '#bb']`) and
    `bmw:nonbreaking-spaces`; `debug-path` stores each intermediate result.
  - `src/xslt/nonbreaking-spaces-rules.xsl`: the rules, independent of the format, extracted
    from the IDML stylesheet (one-letter words, two passes) and extended: abbreviations,
    initials, ordinal and regnal numbers, units. `src/xslt/tei-nonbreaking-spaces.xsl`
    applies them to `/TEI/text` in Czech, joining the text of a block across inline elements
    (also looking ahead: `1. </seg><hi>kniha`). The print repository is unchanged.
  - `scripts/lib.*`: `Copy-Data` / `copy_data` run the pipeline in Morgana (text with, the
    registers without no-break spaces) and fail when it fails; `generate`, `upload-data`:
    help and requirements (Morgana instead of Saxon); `build-edition.sh`: the Saxon
    well-formedness check uses `src/xslt/remove-indentation.xsl`.
  - `src/test/*.xspec`: 30 XSpec tests of the four stylesheets.
- **Why:** no line should end with a one-letter word, an abbreviation or a lone number in
  the web text and its print; separate steps can be checked and changed on their own.
- **Verified:** XSpec 30/30; Morgana 1.9 and XML Calabash 3.1.0 give the same content;
  apart from the no-break spaces (7 394 in `…full.xml`) and `xml:lang="la"` (405×) the
  copies equal the former ones (registers byte-identical); `upload-data -Part text` into
  the development instance, page check 18× 200, Lucene phrase search `"v Praze"` finds the
  text with no-break spaces.

## 2026-12-13 – Entity popovers on hover; hidden side panels kept

- **Request:** in the text the popover of an entity appeared only on click, which also
  followed the link to the register page (in the register sidebar it opened on hover);
  side panels hidden by the user showed again after following an entity link and going
  back in the browser.
- **What:**
  - `resources/odd/balbin.odd`: the `pb-popover` of the references in the text
    (`persName`, `placeName`, `orgName` with `@key`/`@ref`) lost `persistent`; with it
    pb-popover sets its trigger to `click`. Now it opens on hover like in the sidebar; the
    popup is interactive (the pointer can move into it) and closes when the pointer leaves.
  - `resources/scripts/balbin.js`: on pages with a `pb-document` the hidden state of the
    left and right panel is saved in `sessionStorage` (`balbin.panels.hidden`) on
    `pagehide` and applied before the first paint of the next page with a text (classes
    `hidden` of the panel and its top bar, `open` of the toggle, as `layout.js` sets
    them). It applies to the whole browser tab, not only to going back.
- **Why:** the click on a reference should open its register page, the hover should show
  the summary; `layout.js` (base10, upstream) stores nothing.
- **Verified:** headless Edge on `miscellanea-decas-ii-liber-i-00-19.full.xml`, page
  pb0013: hovering "Karel IV." shows the popover; both panels hidden, entity link
  followed, back: both panels hidden, toggles consistent, the right one opens again.

## 2026-12-13 – Script `test-prefetch`

- **Request:** keep the test script of the prefetch for later use.
- **What:** `scripts/test-prefetch.ps1` / `.sh` (help, same options) with
  `scripts/test-prefetch.mjs`: empties the page cache, opens an entry in headless Edge or
  Chrome over CDP, waits, follows "Další", lists the requests of the entry pages and fails
  unless both neighbours were prefetched and the next entry was a cache `hit`; checks first
  that the server is reachable. Docs: `scripts/README.md`, `CLAUDE.md`,
  `docs/development.md`.
- **Verified:** help (`-Help`, `-?`, `--help`, `-?`), unknown argument (exit 2), bad
  `--wait` (exit 2), all examples of both versions: 8091 OK (next entry 0.27–0.56 s),
  port 8093 without an instance exit 1 with "not reachable".

## 2026-12-13 – Page cache; prefetch of the previous / next entry

- **Request:** speed up loading of the pages (the template engine of Jinks takes ~0.7 s of
  every page): try a server cache of the rendered pages and prefetching of the
  neighbouring entries.
- **What:**
  - new own `modules/page-cache.xql` (`pc:html`, `pc:view`, `pc:detail`, `pc:cached`)
    and `modules/page-cache.json` (the HTML routes of `api.json`, `registers-api.json`,
    `balbin-api.json`, copied with another `operationId`); registered under `api` in
    `config.json`, so the regenerated `modules/lib/api.xql` imports it and lists the spec
    first. Pages of the guest user are kept in the eXist-db cache
    `balbin-miscellanea-pages` (max. 2,000) under a key of stamp (latest change of data,
    templates, modules, ODD), URI, query string, language and context path.
  - `templates/balbin-blocks.html` (block `toolbar`): `<link rel="prefetch">` to the
    previous and next entry.
- **Why:** the pages change only with a new delivery of data or code, but the profile
  renders every request anew (`docs/gotchas.md`); the cache serves repeated pages, the
  prefetch makes the first visit of the neighbour a cached one.
- **Verified** (8091, `generate -Keep` with Jinks `f81bc1b8`, all checks OK; 12 pages of
  the check list): `miss`
  0.8–1.6 s as before, `hit` 40–125 ms, hit byte-identical with the rendered page and
  with the page before the change (except the new prefetch links); an uploaded template
  changes the stamp (`miss`, then `hit`); cookie `lang=en` and `Accept-Language: en`
  get their own entry (`<html lang="en">`); `tei:simple` gets `bypass`; error page of a
  missing entry not cached. Prefetch in headless Edge (Chromium, over CDP; Chrome is not
  installed): after the load of the entry both neighbours are requested with
  `Sec-Purpose: prefetch` and rendered (`miss`, 1.5–1.9 s each); the click on "Další"
  then takes 0.3 s (document `hit`, 70 ms) instead of ~1.2 s. Other servers need new XARs
  (not deployed).

## 2026-12-13 – Cost of the Jinks template engine verified

- **Request:** verify against the sources of Jinks the claim that the template engine
  takes 0.7–1 s of every page (profile code, not ours), e.g. by measuring templates from
  minimal to the most complex.
- **What:** read `content/templates.xqm` of `jinks-templates` (local repository, the same
  as installed, 1.4.2) and timed the phases of `tmpl:process` (parse, generate, eval) on
  synthetic and real templates with the real context (temporary query in `modules/` of
  8091, removed afterwards). No code changed.
- **Result:** the claim holds for ~0.7 s, not 1 s: the bare layout 0.63 s, the list
  `people.html` 0.74 s, on an entry page ~0.7 s engine plus ~0.47 s own code (which the
  earlier figure counted in). The engine caches nothing; `use` blocks cost ~57 ms per page.
  Docs: `docs/gotchas.md` (new entry), `docs/development.md` (figures corrected), the
  measured figure in the entry below corrected.

## 2026-12-13 – Range index of `@key` / `@ref`: faster register pages

- **Request:** moving to the previous / next entry is slow; measure it and find the cause
  (snippets of the references?); then use a new range index of `@key` and `@ref`.
- **Measured** (entry with one reference, 1.6 s): template engine of Jinks ~0.7 s on every
  page (first given as 0.7–1 s, corrected above); lookup of the references in `balbin.odd` 3 × 150 ms
  (`//text//*[@key = $id or @ref = $id]`, no index); neighbours 0.2 s; snippets ~8 ms per
  reference.
- **What:** `collection.xconf` of the data package: `<create qname="@key"/>`,
  `<create qname="@ref"/>` (`xs:string`) in `range`. `balbin.odd`: the lookups (count and
  documents in the four register sequences, references in the model of `TEI`) as a union
  `//text//*[@key = $id] | //text//*[@ref = $id]`, because `or` does not use the index.
  Docs: `docs/development.md`, `docs/gotchas.md`.
- **Verified** (8091, index uploaded, data package reindexed, ODD compiled): transformation
  of the entry 471 → 60 ms (1 reference), 670 → 300 ms (25); page 1.6 → 1.1 s and 1.56 →
  1.2 s; output of the pages the same size as before; text and print 200. Other
  servers need a new XAR of the data package (not deployed).

## 2026-12-13 – Justified text; zoom and previous / next entry on the register pages

- **Request:** the main text (in `#view`: headings, paragraphs, not lists) justified, the
  marginal summaries left; zoom buttons on the register lists and the pages of an entry;
  buttons for the previous and next entry (like paging the text), with the question how
  much the code generating the entry page has to change.
- **What:**
  - `resources/odd/balbin.css`: `.tei-p`, `.tei-head` justified with `hyphens: auto`;
    `ul`, `ol`, `.tei-list` and `.margin-note` left.
  - `templates/balbin-blocks.html` (block `toolbar`): on the pages of an entry links
    "Předchozí" / "Další" (`bm:neighbours`), on the lists and entry pages `pb-zoom` in and
    out. `pb-zoom` sets the global `--pb-zoom-factor`, which `resources/css/balbin.css` now
    applies to the list and the entry (sizes inside changed from rem to em).
  - `modules/balbin-api.xql`: `$bm:REGISTERS`, `bm:neighbours`, `bm:display-name`;
    `bm:name` public. `modules/register-list.xqm`: `rl:neighbours` (same order as
    `rl:list`). `config.json`: `balbin-api.xql` registered under `templating.modules`.
  - `resources/scripts/balbin.js`: arrow keys left/right open the previous/next entry.
  - Answer to the question: the templates of the entry pages and the API generating them
    (`rview:detail-html`, `person.html`, `place.html` of the profile) are not changed; an
    own block, one function and one templating module registration suffice.
- **Verified** (8091, `jinks update --sync`, ODD compiled, headless Edge): order of
  neighbours equals `api/people?category=N`; first place without "previous", last
  organization without "next"; buttons and zoom on all four lists and entry pages, not on
  the text; `bm:neighbours` 0.19 s for persons; text justified, marginal summaries left.

## 2026-12-13 – 404 of i18n files in the console

- **Request:** the console showed 404 for `people/resources/i18n/landing-page/en.json`,
  `…/common/en.json` and the CDN `…/pb-components@3.6.8/i18n/landing-page/en.json` (also
  `cs.json`).
- **Cause:** pb-page loads every namespace of `locale-fallback-ns` locally, then from the
  CDN. The profile `landing-page` declares its namespace without files (neither local nor
  on the CDN); `common` is not in the XAR built by plain `ant` (only `xar-local` copies it
  from `node_modules`).
- **What:** empty `resources/i18n/landing-page/cs.json` and `en.json` in the app (own
  files), uploaded to the instance on 8091. `common` left as is: the local 404 is followed
  by the CDN copy, which works. Docs: `docs/gotchas.md`.
- **Verified:** `people/resources/i18n/landing-page/{cs,en}.json` answer 200.

## 2026-12-13 – Variant names on the register page as a bulleted list

- **Request:** variant names on the page of an entity as a bulleted list, like the links.
- **What:** `balbin.odd`: model `listItem` for `persName`, `placeName`, `orgName` with
  `@type='variant'` in mode `register-details` (elsewhere inline as before), the field
  wraps them in `<ul class="variants">` (four register pages); `resources/css/balbin.css`:
  the list styled like `ul.links`, the "; " before each variant of `registers-theme.css`
  (profile) cancelled, size and colour of the field instead of the smaller grey `.variants`
  of `resources/odd/balbin.css`. Docs: `docs/development.md`.
- **Verified** (8091, ODD compiled, headless Edge): person Q3340181, organization Q970834
  and noble house Q94531081 show the variants as bullets without separators; pages 200.

## 2026-12-13 – Register names by header: data of the instance, description, breadcrumb

- **Request:** the names shown by `*[@type='header']` and the bulleted links (`ptr`) seemed
  not to work (`people?category=N`, `people/wikidata-Q3340181`).
- **Cause:** the registers in the development instance were an older copy without
  `@type='header'`; the ODD, the index and the CSS were right (the `ul.links` was there).
- **What:** registers uploaded again (`upload-data.ps1 -Part registers`). Shown with the new
  data and fixed: the description took the untyped `note` of NKČR-AUT with `p` inside the
  `p` of the template, now `note[@type='bio']` first and paragraphs unwrapped
  (`balbin.odd`, four register pages); the breadcrumb showed `main`: own templates
  `noble-house.html`, `organization.html` take `header` first, for persons and places
  (templates of the profile) `resources/scripts/balbin.js` copies the heading. Docs:
  `docs/development.md`, `docs/gotchas.md`.
- **Verified** (8091, ODD compiled): Q3340181 under C (sort "Causini, Nicolaus"), shown as
  "Caussin, Nicolas" in the list, heading and breadcrumb; links as bullets, description a
  single `p` (headless Edge screenshots of the person, list C, place Q999916); breadcrumbs
  of noble house Q94531081 and organization Q970834 with the header name; register lists
  200.
- **Not verified:** the user's browser (cached old `balbin.js` needs a reload).

## 2026-12-13 – build-edition: all active ranges to the web, texts without keys too

- **Request:** the script should process all texts whose range in `conversion.xml` of the
  edition is not marked `active="false"`, and bring to the web also the texts without keys.
- **What:** `scripts/build-edition.ps1` / `.sh`: `convert` without `-Range` converts all active
  ranges whose DOCX exist (the default of `conversion.*`; before: only 00-19); `collect`
  copies one text per active range: the keyed `<transfer result>.full.xml` when a
  `bne:transfer` targets the TEI of the range, otherwise the TEI of the conversion without
  keys from `text/output/tei/` (missing: skipped with a warning). Docs:
  `docs/data-workflow.md`, `scripts/README.md`, `docs/gotchas.md`.
- **Why:** Liber II (parts I–IV) and the Animadversiones are converted but have no
  annotation; they stayed in the edition.
- **Verified:** dry run of both versions on the real repositories (00-19 keyed, Liber II and
  Animadversiones without keys); stub runs (missing TEI of a range = warning, missing keyed
  text = failure). Both texts prepared by `prepare-data.xsl` and uploaded into the
  development instance (:8091): page and chapter view, table of contents and print HTTP 200;
  the facsimile panel is broken (manifest 404, `docs/gotchas.md`). `_data` not replaced.

## 2026-12-13 – Data workflow from the DOCX to the web app; one-step script

- **Request:** a detailed guide, based on the procedures of the repositories
  `balbin-miscellanea-edition`, `balbin-miscellanea-family-tree` and this one, for producing the
  data of the web app from the translation DOCX and the auxiliary data (OpenRefine, authority
  databases), deployable as installation packages or by uploading the data; if possible a
  script doing it all in one step.
- **What:** `docs/data-workflow.md` (+ `.cz.md`): repositories, flow of the data, prerequisites,
  steps 0–10 (DOCX, conversion, check, annotation, keys, registers and authorities, family
  trees, `_data`, deployment A/B, checks), pitfalls. New `scripts/build-edition.ps1` /
  `build-edition.sh`: stages `convert`, `check`, `keys`, `registers`, `family-tree` (optional),
  `collect` (copy into `_data` with a backup in `build/data-backup/`), then `-Deploy none |
  upload | package`; options target, range, DOCX, offline, force, repositories, dry run.
  `CLAUDE.md` (commands; the rule on `_data`: replaced as a whole by a delivery, never fixed by
  hand), `scripts/README.md`, `docs/development.md`, `docs/gotchas.md`.
- **Why:** the workflow was spread over three repositories and their READMEs; the order
  (authorities after convert, embed after authorities) and the copying into `_data` were
  manual.
- **Verified:** help, bad arguments, dry run of all stages and deployments (both versions);
  real runs against stub scripts of the edition in the scratchpad (warning for exit code 1 of
  check, stop after a failed stage, refusal of malformed XML, backup); the stage `check`
  against the real edition (52 differences reported as a warning). **Not run:** conversion,
  keys, registers, family trees and the deployments on the real data (long runs with network
  access; `_data` not replaced).

## 2026-12-13 – Script installing both packages with xst

- **Request:** an installation script that builds both generated apps and installs them
  with `xst`: first the XAR of the data package, then the XAR of the app, both from
  `apps/*/build/`; local or production instance chosen by the `.env` profile.
- **What:** new `scripts/install-packages.ps1` / `install-packages.sh`: `ant` in each
  package, then `xst package install local-files` (data package first); options target /
  env file, part (`all`, `data`, `app`), no build, force (reinstall the same version), dry
  run; refuses a data package without data; shell variables `EXISTDB_*` removed for xst.
  `.env.example` notes that a DBA is needed. Docs: `CLAUDE.md`, `docs/development.md`
  (section Installing the packages with xst), `docs/gotchas.md` (xst `-v`, skip with exit
  code 0). Tested on the development instance (:8091): skip without force, reinstall with
  force, all app pages OK.
- **Why:** installing the two XARs on a server was manual; the order (data package first)
  and the connection (same env files as `upload-data`) are now fixed in one command.

## 2026-12-13 – App split into the web app and a data package

- **Request:** split the app into data (storing the text and the registers, indexing; Jinks
  profile `data-package`) and the display of the data (the current app); both packages go
  to the same server.
- **What:**
  - new package `apps/balbin-miscellanea-data` (`config.json` extending `data-package`,
    abbrev `balbin-miscellanea-data`, version 0.1.0, JATS and DocBook indexing off); own
    `build.xml` (the profile has none); `collection.xconf` and `index.xql` with the own
    index configuration moved from the app (fields and facet `initial`, `personGrp`,
    `org`; `idx:register-initial`, `idx:initial`); data in `data/` (copies, not in git);
  - app: `config.json` `defaults.data` = `/db/apps/balbin-miscellanea-data/data`;
    `collection.xconf` and `index.xql` back to the generated versions; the copies of the
    data in `apps/balbin-miscellanea/data/` removed (`data/landing/` stays); comments of
    `modules/register-list.xqm` and `modules/balbin-api.xql` point to the data package;
  - `scripts/generate.*`: data go into the data package (`Copy-Data` / `copy_data`), the
    landing page document is copied there (`Copy-Landing` / `copy_landing` in `lib.*`);
    create/build/install/update/sync per package (`Update-Package` / `update_package`),
    data package first; logs `build/<package>-create.log`, `-update.log`;
  - `scripts/upload-data.*`: target `DATA_COLLECTION` (default
    `/db/apps/balbin-miscellanea-data/data`; text there, registers in `registers/`); an env
    file with `APP_COLLECTION` is refused (exit 2); `.env.example`, `.env.local`,
    `.env.production` changed accordingly;
  - `.gitignore`: copies in `apps/balbin-miscellanea-data/data/`.
  - Docs: `CLAUDE.md`, `docs/development.md` (section Two packages), `docs/gotchas.md`
    (section Data package; `/data` in the ODD; XML hashes).
- **Why:** the data (text, registers, index) can be installed and updated independently of
  the display; a new version of the app no longer carries or replaces the data.
- **Verified:** `generate.ps1 -Keep -PrintPdf` with Jinks `f81bc1b8`: both packages
  created and installed, all page checks 200, no ERROR in `exist.log`, PDF of the test
  document (18 pages, only Libertinus Serif); the app no longer reports conflicts on
  `collection.xconf`/`index.xql`, the data package reports them on its own versions; the
  app's `data` holds only `landing/`, the data package text, `registers/`, `landing/`
  (owner `tei`, `rw-rw-r--`); letters of the person list A … C, Č … H, Ch … Ř … Ž;
  landing page shows its content; IIIF manifest answers. `upload-data.ps1 -Part registers`
  into the local instance (into the data package; the lists answer afterwards),
  `upload-data.sh --part text --dry-run`, refusal of `APP_COLLECTION` (both versions,
  exit 2), help of both `generate` versions. Undeploying the data package removes its
  data (test with a probe document).
  `KEEP=1 sh scripts/generate.sh` end to end: the same result (exit 0).
- **Not verified:** installation on a server other than the development instance (not
  done, user's rule).

## 2026-12-13 – Register names: header shown, sort for letters; links as a bulleted list

- **Request:** the initial letter is indexed by `persName[@type='sort']` (or `orgName`,
  `placeName`), the name shown is the first `*[@type='header']` (if there are more), both in
  the list of register entries and on the page of an entity; the links to external
  authorities (`ptr`) are a bulleted list.
- **What:** `resources/odd/balbin.odd`: the name shown is `head((…[@type='header'],
  …[@type='main'], …))` in mode `register-overview` (lists; before: the `sort` form), the
  heading of the register page, the register sidebar, the popovers, EPUB and the print index
  (now sorted by `@type='sort'`); `index.xql` (`idx:register-initial`) and
  `modules/balbin-api.xql` (`bm:name`, order of the lists): `sort`, then `header`, then
  `main`, then the first name (the letter was already taken from `sort`);
  `resources/css/balbin.css`: `.entity-field ul.links` a bulleted list instead of a row of
  links. Docs: `docs/development.md`.
- **Why:** the list showed the sort form of the name (e.g. inverted), the page the `main`
  one; the editors mark the form to be shown with `@type='header'`.
- **Verified:** development instance (8091), ODD uploaded and compiled: with two
  `persName[@type='header']` added temporarily to `wikidata-Q1001345`, the list
  (`api/people?category=M`) and the register page show the first of them and the entry stays
  under M; without `header` `main` is shown; the links are `<ul class="links">` styled with
  bullets; register pages, lists of places, noble houses, organizations and the print
  preview answer 200.
- **Not verified:** the look in a browser; the data in `_data` (2026-11-29) have no
  `@type='header'` yet; no reindex run (the letters do not change for the current data,
  every entry with a name has `sort`).

## 2026-12-13 – Uploading text and registers with xst

- **Request:** which local register files are uploaded into the web app; prepare `xst`
  commands to upload the text and the register entries into the app, local test instance
  (localhost:8091) and production solved with `.env` files.
- **What:** `scripts/upload-data.ps1` / `upload-data.sh`: prepared copies of `_data`
  (`prepare-data.xsl`, `Copy-Data` / `copy_data` of `lib.*`) into `build/upload/<target>`,
  `xst upload` of the text (`data`, without `*.test.xml` unless asked) and/or the four
  register files (`data/registers`), listing of both collections; connection from
  `.env.<target>` (`.env.example` template, `.env.local`, `.env.production` with
  placeholders); `.gitignore`: `.env`, `.env.*` except the template. Docs:
  `docs/development.md` (section Uploading the data), `docs/gotchas.md` (cause of the
  failed single-file `xst upload`, env files and xst, Git Bash path conversion),
  `CLAUDE.md`.
- **Why:** replace data in a running app without regenerating it; the copies must be the
  same as those of `generate`, the connections kept out of git.
- **Verified:** upload of all parts into the development instance (8091) from PowerShell
  and Git Bash, documents replaced (owner `tei` and permissions kept), text, register
  pages and `api/organizations` answer 200; `EXISTDB_SERVER` set in the shell is
  ignored and restored afterwards; help, unknown argument, missing env file and the
  placeholder of `.env.production` (exit 2), dry runs.
- **Not verified:** upload into production (no server given; never run by Claude).

## 2026-12-09 – Register sidebar of a page inside one paragraph

- **Request:** after following a snippet (e.g. `…?root=1.5.2.20.23.16.105&view=page&entity=wikidata-Q46082`)
  the register tab showed the text of the page instead of the entities on it.
- **What:** `resources/odd/balbin.odd`: new `elementSpec ident="p" mode="change"` (models
  of `teipublisher.odd` repeated) with the register model of `div` for a fragment rooted in
  a paragraph; other paragraphs are omitted in the mode `register`.
- **Why:** not caused by the link: page 118 lies wholly inside one paragraph, its fragment
  is rooted in `p`, and only `div` and `TEI` had the register model (the same on a normal
  visit of the page).
- **Verified:** all 119 pages of the full text and 13 of the test text return the lists
  (`api/parts`, mode `register`); page 118 in the browser: "Osoby (32)" …; chapter view
  unchanged.

## 2026-12-09 – Register pages: one layout, references as snippets, highlighting in the text

- **Request:** the pages of an entity (e.g. `organizations/wikidata-Q46082`,
  `places/wikidata-Q2324192`, `noble-houses/wikidata-Q10712308`,
  `people/wikidata-Q349814`) should show their data in the same order and with the same
  formatting (indentation); an ODD change should be enough. Where the entity links to a
  search in the documents, show the results with snippets of the text where the entity
  occurs, each with a link to its page; the page highlights the entity.
- **What:**
  - `resources/odd/balbin.odd`: one model sequence for the register page (mode
    `register-details`) in `person`, `personGrp`, `place`, `org`: name, description,
    labelled fields (variant names, birth, death, coordinates, remark, literature,
    authorities, links), section "Výskyty v textu (n)"; `person`, `place`, `ptr` as
    `mode="change"` copies of `teipublisher.odd` (other models kept); the count "Zmínky v
    textu" of noble houses and organizations and the link "Dokumenty (n)" to the browse
    page replaced by the snippets: model of `TEI` (references per document) and of
    `persName`, `placeName`, `orgName` (snippet of the paragraph, link to the page with
    `entity=<key>` and the `xml:id` of the reference as hash); the references in the text
    get the `xml:id` as `id` and the class `entity-highlight` for the ODD parameter
    `entity`;
  - `resources/odd/balbin.css`: style of `.entity-highlight`;
  - `resources/css/balbin.css`: grid of label and value, snippets, placement of
    `section.organization`;
  - `resources/scripts/balbin.js`: highlighting in the first, server-rendered fragment;
  - `resources/i18n/balbin/{cs,en}.json`: `balbin.entity.*`; `balbin.mentions` removed.
- **Why:** each register had its own models (persons and places from the registers
  profile, noble houses and organizations from `balbin.odd`), with different fields,
  links with and without list items, empty birth and death of persons, and the
  organization page without the indentation of the others; the browse page with the
  facet showed only the list of documents, not where the entity occurs.
- **Verified** (instance 8091, upload and `fix-odds`, headless Edge): the four pages in
  the same layout; Praha (99 references) about 2 s; a snippet opens page 57 scrolled to
  "Adam z Hradce", highlighted; popovers in the text, the register lists and the text
  page unchanged.

## 2026-12-08 – Letters of the register lists from the data; faster lists

- **Request:** the lists of the registers (`…/people`, `…/noble-houses`, …) offered only
  the letters A–Z (no Ř, Ch …); generate the letters from the data, e.g. as a facet of
  initial letters, with "all" and its translations; the people page loaded slowly; a
  generally usable solution.
- **What:**
  - `index.xql`: `idx:register-initial` and `idx:initial`: the initial letter by the
    collation of a language (contractions such as Ch, letters with diacritics where the
    alphabet has them, Á under A; leading punctuation skipped, digits as `0-9`);
  - `collection.xconf`: field and facet `initial` (`'cs'`) of `tei:person`, `tei:place`,
    `tei:personGrp`, `tei:org`;
  - new `modules/register-list.xqm` (`rl:list`): list for `pb-split-list` from any
    register: letters from the facet (only letters with entries, ordered by the
    collation), category `all` last with the label `<pb-i18n key="balbin.split-list-all">`
    ("vše", "all"; `resources/i18n/balbin/*.json`), entries sorted by the collation, all
    entries of a letter transformed by the ODD in one call; an empty or unknown category
    gives the first letter;
  - `modules/balbin-api.xql`, `balbin-api.json`: noble houses and organizations use
    `rl:list`; new `/api/people` and `/api/places` replace the lists of the registers
    profile; `bm:categories`, `bm:sort-key` and `$bm:LETTERS` removed.
- **Why:** letters of the Czech alphabet from the data, no fixed list; the slowness came
  from one ODD call per entry (30–100 ms each, `docs/gotchas.md`) and from the profile
  returning all 1,827 persons for an empty category.
- **Verified** (instance 8091, upload, reindex of the registers): `api/people` letter A
  0.59 s (was 9.8 s; 73 s for the empty category), J (492 entries) 1.2 s, `all` (1,827)
  4.7 s, with descriptions 13 s; noble houses, places, organizations under 0.1 s; letters
  … C Č … H Ch … R Ř S Š … Z Ž; search with a letter that has no hits shows the first
  one. Headless Edge: the page `…/people` shows the letters and "vše".
  `generate.ps1 -Keep` (fresh instance, Jinks `f81bc1b8`): all checks OK, the facet
  filled at install time (all four registers with Č, Ch, Ř, Š, Ž; `api/people` 0.74 s);
  `jinks update` reports a conflict for `index.xql` and `collection.xconf` (own versions
  kept, like `modules/navigation-tei.xql`).

## 2026-12-07 – Libertinus Serif in the print (paged.js)

- **Request:** use the font for the Paged CSS (print) too.
- **What** (`resources/odd/balbin.css`, linked by the print HTML as `transform/balbin.css`):
  `@font-face` of the six faces of `resources/fonts/libertinus/`;
  `--balbin-print-font` = `"Libertinus Serif", Georgia, "Times New Roman", serif` (was
  Linux Libertine first, taken from the fonts installed on the computer); headings of the
  print (`h1`–`h6`, sans-serif from `print.css` of the theme) in the same font.
- **Why:** the print no longer depends on the fonts of the computer that renders it; web
  and print use the same bundled OFL font.
- **Verified** (instance 8091, upload, `fix-odds`): in headless Edge (print HTML with
  paged.js, 18 pages of the test document) text, italics, title, chapter headings,
  footnotes, margin notes and index entries use Libertinus Serif as a web font (DevTools
  `CSS.getPlatformFontsForNode`: custom font), all six files load with 200;
  `print-pdf.ps1`: the PDF embeds only LibertinusSerif-Regular, -Italic and -Semibold.
  Not checked in the print preview of the app in a browser (it loads the same print
  HTML).

## 2026-12-07 – Serif font of the text, the notes and the registers

- **Request:** set a suitable serif font for the text, the notes and the registers, one
  under the SIL Open Font License (OFL) that could be shared with the app if needed.
- **What:**
  - `resources/fonts/libertinus/`: Libertinus Serif 7.051 (Regular, Italic, Semibold,
    SemiboldItalic, Bold, BoldItalic as WOFF2, 1.2 MB) with `OFL.txt`, from the official
    release (github.com/alerque/libertinus, `Libertinus-7.051.zip`, `static/WOFF2`);
  - `config.json`: `theme.fonts.content.family` = `'Libertinus Serif', Georgia, serif`
    (`--jinks-content-font-family`: text in `pb-view`, notes, table of contents,
    register panel);
  - `resources/css/balbin.css`: `@font-face` of the six faces; register pages (lists and
    detail of an entry, also their headings) in the font of the text; the filter form,
    menus and toolbar stay in Albert Sans;
  - `resources/odd/balbin.css`: headings inside `pb-view` (chapters, register panel) in
    the font of the text.
- **Why:** Libertinus Serif (a continuation of Linux Libertine) covers Czech and Latin
  incl. diacritics, has italics, small caps and old-style figures, is under OFL 1.1 and is
  already named for the print (`--balbin-print-font`); self-hosted, no external service.
- **Verified** (instance 8091, `generate.ps1 -Keep` without errors, then upload of both
  CSS files and `fix-odds`): in headless Edge the computed font of all text inside
  `pb-view` (text, chapter heading, notes, margin notes, register panel), of the list of
  persons and of the detail of a person and a noble house is Libertinus Serif; the faces
  400, 400 italic, 600 and 700 load (`document.fonts`). The print (paged.js) was not
  changed by this entry (see the entry above).
- **Jinks commit used:** `f81bc1b8f298fb55c5b5c975e0fa3b30dc510a89`.

## 2026-12-07 – Register sidebar follows the text from the first load

- **Request:** a page opened by URL (e.g. page 8) showed the title of the book in the
  register panel and empty lists; after paging back and forth the lists were filled but
  wrong (entries of another page).
- **What:**
  - `resources/scripts/balbin.js`: the `pb-view` of the register sidebar gets `on-update`
    and its own `navigate` is switched off: it loads after every `pb-update` of the text
    with the same `id` and root;
  - `resources/odd/balbin.odd`: `head` is omitted in the mode `register` (the heading of
    the book in `body`).
- **Why:** the register `pb-view` has `disable-history` (profile `registers`): it ignored
  the `id` of the URL, loaded page 1 and paged from there, independently of the text.
  The title came from `body/head` of page 1.
- **Verified** (instance 8091): upload 201, `fix-odds` 200; the register of page 1 has
  no heading, page 8 7 persons and 1 noble house (one of them "Ludmily",
  `balbin-person-ludmily-2`, a separate entry in the data); `node --check`. Not checked
  in a browser.

## 2026-12-07 – Collapsible lists of the register sidebar

- **Request:** the registers of a page or chapter should be collapsible; collapsed they
  show the name of the register and the number of entries, e.g. "Osoby (12)", expanded the
  entries as before; a switch in the header of the panel Rejstříky decides whether the
  lists are open or closed when moving between pages or chapters.
- **What:**
  - `resources/odd/balbin.odd` (models `register` of `div` and `TEI`): each register is a
    `details.register-list` (rendered open) with a `summary` of the name and the number
    of entries (new parameters `people-count`, `houses-count`, `places-count`,
    `orgs-count`) instead of an `h3`;
  - `resources/odd/balbin.css`: the summary looks like the former heading, the number
    in normal weight;
  - `resources/scripts/balbin.js`: the checkbox "Rozbalené seznamy" in the header of
    the register panel (above its `pb-view`); on `pb-update` of the register view the
    lists are opened or closed by it, switching it applies to the lists shown at once;
    kept in `localStorage`, default open;
  - `resources/css/balbin.css`: styles of the switch; `resources/i18n/balbin/{cs,en}.json`:
    key `balbin.registers-open`.
- **Why:** pages and chapters with many entries made the panel long; collapsed lists with
  their counts give an overview, and the switch keeps the chosen state while paging.
- **Verified** (instance 8091): upload 201, `fix-odds` 200; `api/parts/…/json` with
  `user.mode=register`: page 3 "People (3)", page 6 "People (6)", a chapter 138 + 1 + 7
  entries = 146 `li` as before; `node --check` of `balbin.js`. Not checked in a browser
  (Claude in Chrome not available).

## 2026-12-07 – One register list per page in the page view

- **Request:** on some pages (e.g. pages 3 and 6 of Decas II, liber I) the register tab
  of the page view showed the lists of persons, noble houses, places and organizations
  twice; other pages (page 4) had one.
- **What:** `resources/odd/balbin.odd`, `elementSpec` of `div`: a new model before the
  register model omits the sidebar in the mode `register` for every `div` of a page
  fragment except the first one (`(root(.)/descendant-or-self::div)[1]`); the chapter
  view (root a document node) is unchanged.
- **Why:** a page where one chapter ends and another starts is cut out with `body` as
  its root; the `div` model then ran for each chapter on the page, each time listing the
  references of the whole page.
- **Verified** (instance 8091): upload 201, `fix-odds` 200; `api/parts/…/json` with
  `user.mode=register`: pages 3, 4, 6 one block each; chapter view of four chapters one
  block each.

## 2026-12-07 – Hanging indent of the print index entries

- **Request:** index entries should have a hanging indent: a continuation line must not
  start left of the first line ("Bartoloměj Paprocký z Hlohol a Paprocké Vůle / 7").
- **What:** `resources/odd/balbin.css` (`@media print`): the rule of `.index-entry`
  (`text-indent: -1.2em; margin-left: 1.2em`) now has the selectors
  `.print-edition p.index-entry, p.index-entry`.
- **Why:** the hanging indent was already there but never took effect: `.print-edition p`
  (`text-indent: 1.2em`, specificity 0,1,1) beat `.index-entry` (0,1,0), so the first
  line was indented and the continuation line stood left of it.
- **Verified** (instance 8091): upload 201, `fix-odds` 200, `print-pdf.ps1`: the first
  lines of the entries start at the edge of the column (the test document has no entry
  that wraps); in the complete text the user confirmed the wrapped entries hang.

## 2026-12-07 – Paragraphs of a footnote on separate lines in the print

- **Request:** in the print the paragraphs of a footnote with more than one paragraph
  were joined into one (notes 7, 8, 9: "…11, 25 Pozn. překl. JČ: …").
- **What:** `resources/odd/balbin.css` (`@media print`): the first `span.tei-p` of a note
  stays inline (runs on with the number of the footnote), every further one is
  `display: block` without margin and indent – selector `.tei-p:not(:first-child)`.
- **Why:** the previous rule `.footnote .tei-p + .tei-p` (left margin as a gap) never took
  effect: paged.js silently drops rules with the `+` combinator (`docs/gotchas.md`).
- **Verified** (instance 8091): upload 201, `fix-odds` 200; the rule is in
  `document.styleSheets` after paged.js; `print-pdf.ps1`: notes 7–9, 11, 13, 14 on page 3
  have "Pozn. překl." / second "Cit." on a new line.
- **Follow-up request:** align the further paragraphs with the text after the number.
  Hanging indent: `[data-footnote-marker]` gets `list-style-position: outside` and
  `margin-left: 1.2em`, so the number stands in front of the text and all lines and
  paragraphs of a note start at the same edge (a fixed indent would not do: "7" is
  narrower than "14"). Margin, not padding: the outside marker lies beyond the border box
  and padding left it clipped. Verified in the PDF of the test document (page 3) and of
  the full document (147 pages, 283 s; numbers up to 791, the three-digit ones fit).

## 2026-12-07 – Page numbers of the web view in brackets

- **Request:** `#view .pb.facs` in the size of the text (`* 1`) and centred; the text of
  `pb-facs-link` (`pb/@n`) generated with brackets.
- **What:** `resources/odd/balbin.odd` (model of `pb` with `@facs`): content
  `'[' || @n || ']'`; `resources/odd/balbin.css`: `font-size` factor 1 (was 0.8),
  `text-align: center`, box over the whole gutter (width 3.25rem, margin-left -4rem,
  margin-right 0.75rem) so that "[123]" in the larger size fits.
- **Verified** (instance 8091): uploads 201, `fix-odds` 200, `api/parts` gives
  `<pb-facs-link …>[1]</pb-facs-link>`, rule in `transform/balbin.css`.

## 2026-12-07 – `generate` with the PDF of the print

- **Request:** add a switch `-PrintPdf` to `generate`.
- **What:** `scripts/generate.ps1 -PrintPdf` (also `PRINT_PDF=1`) and `PRINT_PDF=1 sh
  scripts/generate.sh`: step 6 after the checks of pages and log calls
  `scripts/print-pdf.*` for the test document on the port of the instance
  (`build/print/miscellanea-decas-ii-liber-i-00-19.test.pdf`); a failure sets exit code 1.
  Help of both scripts extended.
- **Why:** the print (paged.js) is checked in the same run as the rest of the app.
- **Jinks commit used:** `f81bc1b8f298fb55c5b5c975e0fa3b30dc510a89` (CLI 2.6.0).
- **Verified:** `generate.ps1 -Keep -PrintPdf` and `KEEP=1 PRINT_PDF=1 sh scripts/generate.sh`:
  all pages 200, no errors in `exist.log`, PDF of the test document 18 pages in 8 s, exit
  code 0 (run about 4 min); help of both scripts shows the new option.

## 2026-12-07 – Script for a PDF of the print

- **Request:** move the scratch CDP client that prints the paged.js output to PDF into
  `scripts/`.
- **What:** `scripts/print-pdf.mjs` (Node: URL of the print preview's iframe built from
  `context.json`, headless Edge/Chrome on a free DevTools port, waits until the number of
  pages is stable for 4 s, `Page.printToPDF`; exit codes 0/1/2), wrappers
  `scripts/print-pdf.ps1` and `scripts/print-pdf.sh` with help and the same options
  (document, output, port, browser, timeout); default output `build/print/<document>.pdf`.
- **Why:** the browser's own `--print-to-pdf` does not wait for paged.js; the print could
  be checked only by hand in the browser.
- **Verified:** help of both versions (`-Help`, `-?`, `--help`), unknown argument (PowerShell
  error / Bash exit 2), default example in both versions (18 pages in 8 s), unreachable
  port 8093 (exit 1 with message), whole document (143 pages, paged.js 280 s, run 5 min
  20 s; the default timeout raised from 300 to 600 s).

## 2026-12-07 – Book layout of the print

- **Request:** rules for the Paged CSS output by priority (skip what Paged CSS cannot do):
  page break before `h1`; facing pages with a narrower inner and wider outer margin for the
  marginal summaries; page number in the inner margin; no-break space after one-letter
  prepositions and conjunctions; footnote numbers at the notes as smaller superscripts;
  running heads: title of the publication on one page, the current (shortened) chapter on
  the facing page.
- **What:**
  - `resources/odd/balbin.css` (`@media print`): `@page :left/:right` 50/20mm (outer/inner),
    page number in `@top-right-corner` (left pages) / `@top-left-corner` (right pages);
    `h1.chapter-head { break-before: page }`; break rules without `.print-edition`;
    marginal summaries as floats in the outer margin (side by `pagedjs_left_page` /
    `pagedjs_right_page`); `string-set: chapter attr(data-running-head)`; ellipsis of the
    running head; `::marker` of footnotes `font-variant-position: super`, without the dot;
  - `resources/odd/balbin.odd`: own `elementSpec head` (models of teipublisher.odd
    repeated) with a print model for chapter headings (`h1.chapter-head`,
    `data-running-head`); `data-running-head` on the headings of the index sections;
  - `resources/scripts/balbin-print.js`: paged.js handler `beforeParsed` binding
    one-letter words (k, s, v, z, o, u, a, i) to the next word with a no-break space.
- **Why:** the no-break space cannot be done in CSS; it is done in the paged.js
  output (print only, before the layout). The break of chapters did not work at all (selector
  with the class of the body, `docs/gotchas.md`).
- **Verified** (instance 8091, PDF from headless Edge via CDP after paged.js finished): 18
  pages; chapters on pages 2, 5, 7, 9; marginal summaries in the outer margin on both
  sides; page numbers in the inner corner; running heads with ellipsis; footnote numbers
  superscript; index sorted, comma-separated; 431 one-letter words bound, 0 unbound.

## 2026-12-07 – Print preview without side panel; page numbers of the indexes

- **Request:** the print preview (Print CSS) showed the right side panel; page numbers in
  the indexes were not separated by commas, not in sequence (8, 9, 5, 6, 6, 7, 8), and
  repeated ("6, 6").
- **What:**
  - `resources/scripts/balbin.js`: removes the side panel (`.after`, `.after-top`) on the
    page with `pb-print-preview`;
  - `resources/odd/balbin.odd` (model of `text`, print): links of an entry sorted by the
    page of the original (`count(preceding::pb)`), separated by text `" "` / `", "`; new
    parameter `script` loads `resources/scripts/balbin-print.js` at the end of the body;
  - `resources/scripts/balbin-print.js` (new): paged.js handler (`afterRendered`) removing
    links of an entry that lead to the same A4 page as an earlier one, with their
    separator;
  - `resources/odd/balbin.css`: `::before` separators of the index removed;
    (follow-up) `.margin-note` sets `text-align-last: auto`: marginal summaries inside a
    paragraph split by a page break inherited the justified last line.
- **Why:** the profiles append their panel to every page with a document; `group by`
  does not keep order; `::before` on the links had no effect in paged.js; the A4 page is
  known only after the layout (`docs/gotchas.md`).
- **Verified** (instance 8091): uploads 201, `fix-odds` 200, print HTML 200 with sorted,
  comma-separated links and the script tag, script served (200). The rendering in the
  browser to be checked by the user.

## 2026-12-07 – Alignment of paragraphs in the print; test document

- **Request:** explain which rule decides why some last lines of paragraphs in the print
  (Print CSS) are justified and others not; all paragraphs justified with the last line
  left, headings centred (first asked justified, corrected by the user). Upload the
  shorter test document for the print into the app.
- **What:** `resources/odd/balbin.css` (`@media print`): the mark of paged.js
  `[data-align-last-split-element]` is neutralized (`text-align-last: auto`, except
  footnotes); a paragraph split by a page break (`p.tei-p[data-split-to]`) gets
  `text-align-last: justify`. Headings stay centred.
  `_data/text/miscellanea-decas-ii-liber-i-00-19.test.xml` prepared by
  `scripts/prepare-data.xsl` and uploaded into `data/` of the running instance
  (`generate` copies all of `_data/text`).
- **Why:** paged.js puts the inherited `text-align-last: justify` on the deepest split
  element of a page: with a break between paragraphs on the `div` of the chapter, so all
  its paragraphs and headings on the page had a justified last line (the genealogies
  spread across the width); with a break inside a name on the span, where it has no
  effect (`docs/gotchas.md`).
- **Verified** (instance 8091): upload 201, `fix-odds`, rules present in
  `transform/balbin.css`, print HTML of the test document 200 (1 s). The rendering in
  paged.js to be checked by the user.

## 2026-12-07 – Chapter view next to the page view

- **Request:** besides the display of single pages, allow the display of single chapters;
  the user chooses the way with a switch.
- **What:**
  - switch `pb-toggle-feature name="view"` ("Celé kapitoly" / "Whole chapters") in the
    toolbar (`templates/balbin-blocks.html`, i18n `balbin.view-chapters`, CSS); state in
    the URL parameter `view` (`page`, `div`),
  - `modules/navigation-tei.xql` (editable file of base10, now own version): units of the
    chapter view are the top-level divisions (`$nav:division-depth`), the table of
    contents keeps the subdivisions; a page break opens the chapter starting on its page;
    the page view accepts a division as root,
  - `balbin.odd`: page break of the chapter start before the chapter, `emit-on-load` only
    for it in the chapter view; register sidebar of the chapter view limited to the
    chapter,
  - `resources/scripts/balbin.js`: register sidebar follows the switch,
  - `scripts/lib.{sh,ps1}`: `…full.xml?view=div` among the checked pages.
- **Why:** the standard by-division view of TEI Publisher shows subdivisions as separate
  units and maps the links of the table of contents to the previous chapter (no chapter
  starts with a page break); switching back gave the whole chapter as one page.
- **Jinks commit used:** `f81bc1b8f298fb55c5b5c975e0fa3b30dc510a89` (CLI 2.6.0).
- **Verified** (instance 8091, `generate.ps1`): all pages incl. `?view=div` and
  `exist.log`; via `api/parts`: all 25 first links of the table of contents open the right
  chapter in the chapter view (subdivisions of IV and X → their chapter); chapter I
  starts with the page marker pb0001 (only one with `emit-on-load`); page view with a
  chapter as root = the page where it starts, with the same next/previous; register
  sidebar of chapter IV: 146 entries (limited to the chapter); toggle rendered with
  `default` by the URL.
- **Not verified:** the switch in a browser (reload-free switching, sidebar and facsimile
  following it).
- **Follow-up (user's report):** in the chapter view hovering over the number of page 2
  switched the facsimile between 1 and 2 endlessly, and paging in the facsimile from 1 to 2
  scrolled the text but put the facsimile back on 1. Cause: `pb-tify` sends `pb-refresh`
  on every page change, the chapter reloaded and its first page marker (`emit-on-load`)
  moved the viewer back. `resources/scripts/balbin.js` wraps `_switchPage` of `pb-tify`:
  no refresh for pages asked for by the text; in the chapter view scrolling within the
  chapter (`block: 'start'`), loading of another chapter with the viewer kept on its page.
  **Verified** in headless Edge (DevTools protocol, instance 8091): hover over page 2 →
  facsimile 6 (page 2), no reload; paging to canvas 6 → text scrolled to pb0002 at the top,
  no reload; paging to canvas 9 → chapter II loaded, facsimile stays on 9; page view
  unchanged (paging moves the text to the next page).
- **Follow-up (user's report):** links of the table of contents to subchapters should
  scroll to them; chapter II showed page number 3 before it although it starts on page 4
  (its page break is the first child of the heading); a page number inside a heading had
  the size of the heading; page numbers should stand in the left margin, the marginal
  summaries stay on the right.
  - `navigation-tei.xql`: the start of a division by its first text (`nav:leading-pb`;
    page start, chapter of a page break),
  - `balbin.odd`: no page break before a chapter that starts with one; `emit-on-load` for
    that one,
  - `balbin.js`: table of contents requested with `view=div` (links to the divisions,
    subchapters with hash); scrolling of the target to the top,
  - `resources/odd/balbin.css`: page numbers in the left margin in the size of the text;
    `resources/css/balbin.css`: gutter of 4rem, width of `pb-view` +2rem.
  - **Verified** via `api/parts`: chapters I–VI start with the page marker of the page
    where their text starts (II: 4, V: 14), page view by id of II → page 4, of IV.2 →
    page 12; chapter view by page break: 3 → I, 4 → II, 13 → IV, 14/15 → V. In headless Edge:
    links of the table to IV.2, IV.3 scroll the subchapter to the top (226 px; IV.3
    without reloading), to II → chapter II from page 4; page view: II → page 4, IV.2 →
    page 12; page numbers at x 368 left of the text (x 420), 15.36 px in the heading and in
    the paragraphs, marginal summaries on the right.

## 2026-12-07 – Gap between the text and the left panel

- **Request:** with the left panel (table of contents) shown, the text touched it; proposed
  `padding-left: 2rem` for `pb-view::part(content)`.
- **What:** exactly that in `resources/css/balbin.css` (for the main text, all states of
  the panels).
- **Verified:** the rule is served (uploaded to the instance); not checked in a browser.

## 2026-12-07 – Text zoom: marginal summaries, footnote markers, line height

- **Request:** with `pb-zoom` (1.0 / 1.3) the text of the marginal summaries did not
  change and the footnote markers grew out of proportion; the markers should be smaller
  like `<sup>` also at 1.0, without the gap before them
  (`--pb-footnote-padding: 0 0 0 0.25em`).
- **What and why** (`resources/odd/balbin.css`): the marker `font-size: smaller`,
  `padding: 0`; the marginal summaries `0.7em` instead of `0.8rem` (and pb-view's
  `font-size: small` outranked), without pb-view's grey background; the line height
  without the second zoom factor (it grew twice as well, seen in the screenshots). Selectors
  under `#view`, because pb-view's own rules for these elements win at equal specificity.
- **Verified** in headless Edge (DevTools protocol), zoom 1.0 → 1.3: text 19.2 → 25.0px,
  marker 16.0 → 20.8px (0.83 × text), marginal summary 13.4 → 17.5px, line height
  28.8 → 37.4px; marker padding 0.
- **Follow-up request:** the numbers in the list of footnotes below the text should have the
  same size as the markers in the text, also in the print.
  - Web: `.fn-number` and the marker get the same size (text size × zoom / 1.2). Verified:
    16.0 / 16.0px at zoom 1.0, 20.8 / 20.8px at 1.3.
  - Print: number in the text and at the footnote both 8.75pt (10.5pt / 1.2), the number in
    the text raised with normal glyphs instead of paged.js's superscript glyphs. The numbers
    at the footnotes were wrong (every footnote of a page had the same number, `print.css`
    of base10); they now come from paged.js's `footnote-marker`. Verified in the print
    preview: 11.67 / 11.67px, footnotes 7–14 on page 2 in step with the text.
- **Follow-up request** (two things seen in the print preview): the paragraphs of a note ran
  together ("…11, 25Pozn. překl.") and the notes were set in the sans-serif of the theme.
  Now a gap between the paragraphs (`span.tei-p` in the print, left margin) and the serif
  of the text (`--balbin-print-font`). Verified in the print preview.

## 2026-12-07 – Facsimile in pb-tify, punctuation, width, notes, print, Czech menu

- **Request:** try `pb-tify` instead of `pb-facsimile`; punctuation separated by a space
  from a preceding element with its own `<span>`; the text is too narrow, its width should
  follow the shown and hidden panels; the back link of a footnote should be in the block
  of its last paragraph; the witness switch in the tab of the facsimile
  (follow-up: rather not, if it means overwriting the whole panel); Page CSS
  for an A4 print like a scholarly book edition (footnotes on the page, indexes after
  the text);
  "People" and "Places" in the menu not in Czech; duplicate `xml:id` in the data may be
  replaced for testing. Not to deploy the app to a remote server.
- **What and why:**
  - `scripts/prepare-data.xsl` (replaces the copy in `copy_data`/`Copy-Data`): removes the
    indentation between elements – the cause of the spaces before punctuation – and makes
    duplicate `xml:id` unique; `_data` unchanged.
  - Facsimile: `features.iiif.viewer = pb-tify`; manifests per witness from the data
    (`api/manifest/{witness}/{path}`, `bm:manifest`); `pb-facs-link` with the manifest and
    `order`. Tify reads only Presentation 2 and needs a manifest, not an image service.
  - Witness switch: moving it into the tab of the facsimile needed overwriting the whole
    block `after` (copy of the tabs of `iiif` and `registers`); reverted at the user's
    request, the switch stays in the toolbar.
  - Follow-up: on first load the facsimile reported "Error loading IIIF manifest: Not
    Found" until a witness was chosen: the selector's URL parameter (index of the item)
    had the same name as its property `witness`. Renamed to `facsimile`; `balbin.odd`
    accepts only `ONB`/`NKP`, otherwise ONB.
  - Follow-up: on first load Tify reported "Error loading info file for page 1: Network
    Error": it starts at canvas 1, the text at canvas 5. The manifest now has
    `startCanvas` = canvas of the first page of the text.
  - Follow-up: the facsimile still failed at random (empty page or the same error):
    `pb-tify` created Tify twice. Guard in the new `resources/scripts/balbin.js`
    (`script.custom`). The witness switch showed the key `balbin.witness-onb` until another
    item was chosen; the same script recomputes its label after the translations load.
  - Follow-up: the image lay outside the visible area until "Reset" (Tify started in the
    hidden tab, size 0); the script resets the view when `pb-tify` becomes visible.
  - Follow-up: a page changed while the panel was hidden appeared shifted to the right
    once shown (reset during the grid transition); the view is reset again after the size
    settles.
  - Follow-up: zoom and position should be kept as with the panel shown; the script saves
    the view while the facsimile is visible and restores it when the panel is shown again.
  - Follow-up, tested in headless Edge: zoom and position are now kept across pages also
    with the panel shown (Tify's pan reset emptied), and the restore works (size taken from
    the container of the inline `pb-tify`). The text was only 165px wide with both side
    panels shown: the own margin for the marginal summaries doubled the one of `pb-view`;
    removed.
  - Width: `theme.content.max-width` 68ch (was 48ch of the theme), +12ch per hidden side
    panel, margin for the marginal summaries (`resources/css/balbin.css`).
  - Footnotes: last paragraph inline with the back link (`resources/odd/balbin.css`).
  - Styles of the text moved into `resources/odd/balbin.css` (rendition of the ODD):
    `pb-view` uses a shadow DOM, the page styles did not reach the text.
  - Print: models `output="print"` in `balbin.odd` (pagination of the original, anchors of
    the references, indexes after the text) and `@page` rules for A4.
  - i18n: Czech for keys of the namespaces `app` and `registers` moved into their own
    `cs.json`; i18next took their English before the Czech of `balbin`.
  - Docs: `CLAUDE.md`, `docs/*.md` with Czech versions (`*.cz.md`), `.gitignore`.
- **Jinks commit used:** `f81bc1b8f298fb55c5b5c975e0fa3b30dc510a89` (CLI 2.6.0).
- **Verified** (instance 8091, both `generate.sh` and `generate.ps1`): pages of
  `APP_PAGES` and `exist.log`; manifests of ONB and NKP (128 canvases each), `pb-facs-link`
  with manifest and `order` for both witnesses; no space before punctuation ("Práżyce,
  který"); footnote markup; print HTML: header + text only, 119 page markers, 3920 index
  links, all with a target; `resources/i18n/registers/cs.json` served.
- **Verified in a browser by the user:** the facsimile in `pb-tify` (first load, paging,
  zoom and position kept with the panel shown and after hiding and showing it, witness
  switch with its translated label).
- **Not verified:** paged.js layout of the print, the Czech menu.

## 2026-12-07 – Web app of the edition on Jinks

- **Request:** using the experience of the project `kramarske-pisne`, create a Jinks web
  app for the edition of Balbín's *Miscellanea*: input `_data/text/…full.xml` and the
  registers in `_data/entities/`; Czech translation in parallel with the facsimile via
  IIIF (TEI Publisher web components); details of the entities in the text (`persName`,
  `orgName`, `placeName`); registers of persons, noble houses, places and organizations;
  use Jinks as far as possible (modules, settings in JSON). Previous version for
  inspiration: `V:\Projekty\Github\Daliboris\balbin-miscellanea\balbin-miscellanea-web-*`.
- **What:**
  - `scripts/generate.{sh,ps1}`, `scripts/lib.{sh,ps1}`, `docker/jinks/Dockerfile`
    (from `kramarske-pisne`, reduced; new: `jinks create` on the first run, removal of
    the installed package, copy of `_data`, ODD compilation via `fix-odds`, checks of the
    register pages),
  - `apps/balbin-miscellanea`: created by Jinks (profiles `base10`, `theme-base10`,
    `modern-theme`, `iiif`, `registers`, `landing-page`), version 0.2.0; own files:
    `config.json`, `resources/odd/balbin.odd`, `modules/balbin-api.{json,xql}`,
    register templates of noble houses and organizations, `templates/balbin-blocks.html`,
    `resources/css/balbin.css`, `resources/i18n/balbin/`; `collection.xconf`: fields
    `name`, `sort-name` for `tei:personGrp` and `tei:org`,
  - docs: `docs/development.md`, `docs/gotchas.md`, this file; `CLAUDE.md`.
- **Why:** data and data model of the edition (four registers, two witnesses of the
  facsimile) need more than the profiles offer; everything else stays with Jinks.
- **Jinks commit used:** `f81bc1b8f298fb55c5b5c975e0fa3b30dc510a89` (CLI 2.6.0).
- **Verified:** in the development instance (8091) all pages of `APP_PAGES` without an
  error page and `exist.log` without `ERROR`; via `api/parts`: `pb-facs-link` with the
  IIIF service of ONB, with `user.witness=NKP` of NKP; entity links and popovers
  (`people/wikidata-Q868`); register sidebar with persons, noble houses and places.
  The IIIF services of ONB and NKP answer `info.json` with CORS.
- **Not verified:** the display in a browser (facsimile viewer, switching the witness,
  popovers, layout of the margin notes).
- **Open:** the landing page still has the content of the profile `landing-page`;
  `id` of the app is a placeholder (`balbin-miscellanea.example.org`).
