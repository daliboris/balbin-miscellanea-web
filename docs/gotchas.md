# Gotchas

Things not visible from the code, and assumptions to keep in mind. Many more about Jinks,
eXist-db and Docker are in `V:\ai\Claude\kramarske-pisne\docs\gotchas.md` (in Czech).
Servers, certificates and security of the connection: `docs/gotchas.local.md`.

## Data

- **`_data` holds also files the edition does not deliver**: `users/balbin-users.xar`
  (package of the accounts, used for production too, hence not under `docker/`) and
  `design/`. The stage `collect` of `build-edition` only copies its results over
  (`text/`, `entities/`), it never empties `_data`; replacing `_data` by hand "as a whole"
  would lose them. Both are outside git (`_data/` is ignored).

- **`organizations.xml` has the root `xml:id="pb-nobleHouses"`**, the same as
  `noble-houses.xml` (copy and paste in the export). Code that looks a register up by the
  id of its file (`id('pb-organizations')` in `teipublisher.odd`, `registers-api.xql`)
  finds nothing for organizations. The app therefore looks entries up by element
  (`tei:org`, `tei:personGrp`) or by the entry's `xml:id` in all registers; the data are
  not changed.
- **The element of a reference does not always match the type of the entry** (state
  2026-12-07): `persName type="noble"` points 850× to a noble house, 101× to a person;
  `persName type="person"` 3× to a noble house; `placeName` 35× to an organization;
  `orgName` 2× to a place. About 70 names have no `@key`, two keys are missing in the
  registers. `balbin.odd` resolves `@key` in all registers and links to the register of
  the entry found.
- **The text document carries all register entries in its own `standOff`** (copies of
  `_data/entities`). The app uses the register files (`data/registers`); the `standOff`
  is not shown.
- `pb/@facs` holds four tokens `WITNESS:graphic-id`; the facsimile of NKP has a different
  numbering of the front pages, so page 2 of ONB is image 6 of NKP – correct by the data.
- **The data are serialized with indentation, and the meaningful spaces are explicit**
  (`seg`, `placeName` … with `xml:space="preserve"`). In mixed content the indentation
  between elements (`</persName>⏎   <seg>, který`) showed in HTML as a space before
  punctuation ("Práżyce , který"). Step 1 of `src/run/prepare-data.xpl` removes whitespace-only text
  nodes with a line break outside `xml:space="preserve"` from the copies.
- **Duplicate `xml:id`** (state 2026-12-07): `wikidata-Q10857388` twice in `persons.xml`,
  `wikidata-Q339592` as a person and a noble house in the `standOff` of the text,
  `per.div-10.01.p-01.01` 45× in the text. eXist-db logs them; `src/run/prepare-data.xpl` (step 2) gives
  every further occurrence the suffix `-dup2`, `-dup3` … (for testing; the data should be
  fixed at the source).
- Register entries without a name: `wikidata-Q113991050` (persons, only a note
  "příjmení"), `wikidata-Q49280736` (places). The print index uses the text of the first
  reference instead. The register lists show them only under "vše" (empty link: no
  name, so no initial letter).
- `hi/@rendition` is `italic` without `#`; `useSourceRendition` ignores it, `balbin.odd`
  has its own model.
- **The copies in the database contain no-break spaces (U+00A0) that `_data` does not**
  (2026-12-13): step 4 of `src/run/prepare-data.xpl` puts 7 394 of them into the Czech text
  of `miscellanea-decas-ii-liber-i-00-19.full.xml` (`_data` itself already has 4). Lucene
  (`NoDiacriticsStandardAnalyzer`) splits words on U+00A0 as on a space: the phrase
  `"v Praze"` typed with an ordinary space finds `v Praze` with a no-break space and the
  match covers both words (verified in the development instance). XQuery that compares the
  text with `contains()` or `=` must write `'&#160;'` (or `translate(., '&#160;', ' ')`);
  in eXist-db 6.4.1 `codepoints-to-string(160)` inside a predicate raised XPTY0004 (a
  cardinality error), the character reference works.
- **The no-break space rules are heuristics** (`src/xslt/nonbreaking-spaces-rules.xsl`): an
  ordinal number is assumed before a lower-case word only (`1620. Viz` ends a sentence); a
  regnal number is a Roman numeral of I, V, X after a capitalized word (`Karel IV.`), so
  `Viz V. Novotný` would get the space before `V.`. Latin inside Czech paragraphs without
  `xml:lang` (titles in `bibl resp="#ed"`, italic quotations) gets the Czech rules; harmless,
  but not intended. The registers (`_data/entities`) get no no-break spaces: their names are
  compared and sorted.
- **The copies mark Balbín's references as Latin**: `tei:bibl[@resp = '#bb']` without
  `xml:lang` get `xml:lang="la"` (step 3), so that step 4 leaves them alone; the 405
  references of `…full.xml` are abbreviated Latin citations (`T. 3.`, `Okols. T. 3. in
  Zarembis.`).

## Jinks and the generated app (Jinks `f81bc1b8`, CLI 2.6.0, eXist-db 6.4.1)

- **After `jinks create` the app of the same version is installed already;
  `repo:install-and-deploy-from-db` then skips the XAR from the source** ("already
  installed. Skipping." in `expath-repo.log`), so own files and data do not arrive. The
  scripts call `repo:undeploy` + `repo:remove` before the installation.
- **A new ODD in `odds` is not compiled after `jinks update`.** `post-install.xql` of the
  XAR uses `generated-config.xql` from before the update (without the new ODD), and the
  update runs no install scripts; `pm-config.xql` then lacks the ODD, documents are
  rendered with `teipublisher.odd`, without an error. `POST api/odd` compiles the
  transforms but does not rebuild `pm-config.xql`; the action `fix-odds`
  (`POST api/actions/fix-odds`, group `tei`) does both. The scripts call it after the
  update.
- **Every API spec registered in `api` needs the global `security`** (like
  `registers-api.json`); without it roaster fails on all its paths with `XPTY0004` in
  `auth.xql` (`array:for-each` on an empty sequence).
- **A page lying wholly inside one paragraph has a fragment rooted in that `p`** (page
  break inside the paragraph before and after the page; page 118 of the full text): neither
  the register model of `div` nor that of `TEI` runs, and the sidebar showed the text of the
  page. `balbin.odd` has the same register model on `p` (only when the fragment holds no
  `div`); all 119 + 13 pages give the lists (checked through `api/parts`, 2026-12-09).
- **In the page view the register sidebar is rendered by the model of `div`, not `TEI`**
  (`pb-view` in `register-blocks.html` with the mode `register`). Both are overridden in
  `balbin.odd`. The fragment of a page contains no `text` element: keys are collected with
  `root(.)//*[@key]`.
- **`collection(…)/id(@key)` does not work in an ODD parameter**: inside the path step the
  context is the document node of the collection, so `@key` is empty. Bind the key first:
  `let $key := @key return collection(…)/id($key)`.
- **`$global:register-root` (`odd-global.xqm`) depends on the load path of the calling
  module** (`system:get-module-load-path()`, root = path before `/modules`). Called from
  REST it gives `/data/registers`. `balbin.odd` derives the registers from the source
  document (`…/data/registers` next to `document-uri(root($parameters?root))`).
- **`balbin.odd` finds the data collection by the first `/data` segment of the document
  URI** (`replace(…, '^(.*?/data)/.*$', '$1')`, `substring-after(…, '/data/')` for the
  document path in links and manifest URLs). With the data package the URI is
  `/db/apps/balbin-miscellanea-data/data/…`: `-data` is not a segment `/data`, so it still
  works. A collection path containing a segment `/data/` before the data collection (or a
  data package renamed to end in `/data`) would break the links, the registers in the text
  and the IIIF manifest URL.
- `index.xql` (`base10`, and the same file in the data package) writes
  `WARN … facet 'feature' … id()` when indexing `data/landing/landing.xml`:
  `data/taxonomy.xml` does not exist. Harmless.
- **The compiler of the ODD puts models without a predicate after all models with one**,
  regardless of their order (and with several, takes the first). A model for one output
  (`output="print"`) without a predicate therefore loses against a general model with a
  predicate (`@facs`); give it `predicate="true()"`.
- **The model of `TEI` for print must stay `document`** (it makes `<html>` with the
  `<head>` into which the API puts the links to the styles). The indexes of the print are
  therefore in the model of `text` (`<body>`); the content of `TEI` is limited to
  `(teiHeader, text)`, otherwise `facsimile` (512 images) and `standOff` (copies of the
  registers) are printed.
- **Styles of the text belong into the rendition of the ODD** (`resources/odd/balbin.css`):
  `pb-view` renders into a shadow DOM and loads only `transform/<odd>.css`, which the
  compiler builds from the files in `rendition/@source` (copied in) and the
  `outputRendition`; files of `styles` in `config.json` reach only the page around it.
- **i18next takes the namespaces before the languages**: with `locale-fallback-ns="app
  registers landing-page balbin"` an English key of `app` or `registers` wins over the
  Czech one of `balbin` ("People", "Places" in the menu). Czech for keys of another
  namespace goes into its own `resources/i18n/<ns>/cs.json` (new files, not in
  `.jinks.json`).
- **Every namespace of `locale-fallback-ns` is fetched first from `locales`
  (`resources/i18n/<ns>/<lng>.json`, relative to the page, so `people/resources/…` on the
  register pages; the controller serves it), then from `i18n/` of pb-components on the CDN
  (i18next-chained-backend); each miss is a 404 in the console.** The profile
  `landing-page` declares the namespace `landing-page` but ships no files, and it exists
  on the CDN neither, hence empty `resources/i18n/landing-page/{cs,en}.json` (own files).
  `common` is copied into the XAR only by `ant xar-local` / `npm run build` (from
  `node_modules`); the plain `ant` of the scripts leaves it out, so `common/<lng>.json`
  stays a harmless 404 followed by the CDN copy. An empty `{}` for `common` would hide the
  CDN translations (the first backend answering wins).
- **`pb-tify` (Tify 0.28 in pb-components 3.6.8) reads only IIIF Presentation 2.** It
  shows a manifest (`pb-facs-link`: `facs` = URL of the manifest, `order` = canvas from 1);
  the `rendering` of a canvas is sent as `pb-refresh`, so the text follows the viewer. The
  manifests are generated by `bm:manifest`.
- The witness switch stays in the toolbar (block `toolbar` appended). Moving it into the
  tab of the facsimile would need overwriting the whole block `after` (`template!`), i.e. a
  copy of the tabs of the profiles `iiif` and `registers`; tried and reverted on the
  user's wish (2026-12-07).
- **`pb-select-feature` keeps the index of the selected item in the URL parameter named by
  its `name`** (`?facsimile=0`) and puts the `properties` of the item into the same state.
  With `name="witness"` the index overwrote the property `witness` until the first choice:
  on first load `pb-tify` asked for `api/manifest/0/…` ("Error loading IIIF manifest: Not
  Found"). The selector is therefore named `facsimile`, and `balbin.odd` accepts only `ONB`
  or `NKP` (anything else, e.g. from an old link with `witness=0`, means ONB).
- **`pb-tify` (pb-components 3.6.x) can create its Tify viewer twice**: `_initViewer` runs
  on the first `pb-show-annotation` of `pb-facs-link` and again after `pb-page-ready`. When
  the annotation comes first, the second call destroys the viewer while it loads and mounts
  a new one into the same container; depending on the timing the facsimile stayed empty or
  Tify reported "Error loading info file for page 1: Network Error" (the image services
  answer). `resources/scripts/balbin.js` wraps `_initViewer` (patched in
  `customElements.define`, before the upgrade; `whenDefined` is too late) and skips it
  while the viewer shows the same manifest. It also skips it before `pb-page-ready`: the
  endpoint of `pb-tify` is set by pbMixin only then, so the first call resolved the
  manifest as `<host>/undefined/api/manifest/…` and Tify requested it (404).
- **The facsimile tab is hidden at first, so Tify (OpenSeadragon) starts in a container of
  size 0** and computes the home view from it: the image lay outside the visible area until
  "Reset" was clicked. A side panel hidden by its toggle has width 0 too: a page opened
  meanwhile ended tens of pixels to the right once the panel was shown; a reset after
  showing did not help either, because the grid column grows in steps (transition in
  `layouts.css`). With the panel shown, Tify keeps zoom and position across pages, so
  `resources/scripts/balbin.js` does the same for the hidden panel: it saves the bounds of
  the viewport after every change of the view (`animation-finish`) while `pb-tify` is
  visible and applies them again (`fitBounds`) when its size grows from 0, at once and
  after the size has settled (250 ms, `ResizeObserver`). Without saved bounds (first
  display of the tab) it calls Tify's `resetScan`.
  Two traps found only in a browser (headless Edge over the DevTools protocol): `pb-tify`
  is `display: inline`, so its own size (`clientWidth`, `ResizeObserver`) is always 0 and
  the size must be taken from its `_container`; and Tify's default
  `optionsResetOnPageChange: ['pan']` moves the view to the upper or left edge of every
  new page, so the script empties it to keep the position.
- **`pb-view` (pb-components 3.6) reserves a right margin of 200px itself when the text
  contains `.margin-note`** (`#view:has(.margin-note)`, from 769px) and hides the notes
  below that. An own `padding-right` for the notes doubled the margin and left 165px for
  the text with both side panels shown.
- **`pb-view` scales the text under `pb-zoom` (`--pb-zoom-factor`) with em-based values that
  refer to the already zoomed text**, so they grow twice: the footnote markers
  (`calc(--pb-footnote-font-size * zoom)`, theme `0.9em`) and the line height
  (`calc(--pb-content-line-height * zoom)`, theme `150%`). Its `.margin-note` has
  `font-size: small`, which does not grow at all. `resources/odd/balbin.css` overrides them
  with `#view` / `:host #view` (pb-view's own rules have the same specificity and come later
  in the cascade): marker `smaller`, line height without the factor, notes in `em`. The
  theme variable `--jinks-footnote-font-size` stays: the footnote numbers and the print use
  it unmultiplied. The rules for `#view` do not reach the print output (no `pb-view`).
- **paged.js (print preview) converts only the bare selectors `::footnote-call` and
  `::footnote-marker`** (into `[data-footnote-call]::after` and
  `[data-footnote-marker]::marker`) and silently drops compound ones such as
  `.print-edition ::footnote-call`. The CSS of the ODD comes before `print.css` in the
  preview, so `resources/odd/balbin.css` writes the converted selectors with
  `.print-edition` to win. `print.css` of base10 numbers the footnotes with
  `counter(footnote)` (a workaround for Prince), which in paged.js gave every footnote of a
  page the same number; paged.js counts them in `footnote-marker`. paged.js also draws the
  number in the text with `font-variant-position: super` (small superscript glyphs), which
  looks much smaller than the number at the footnote at the same `font-size`.
  Rules with `::before` in the CSS of the ODD are dropped as well, and so are rules with
  the adjacent-sibling combinator `+` (`.footnote .tei-p + .tei-p`; not in
  `document.styleSheets` after paged.js has processed the CSS, no error):
  `:not(:first-child)` works. The footnote (`[data-footnote-marker]`, `display: list-item`)
  with `list-style-position: outside` needs `margin-left` for the number: the outside
  marker lies beyond the border box, so with `padding-left` it is clipped by
  `overflow: hidden` of `.pagedjs_footnote_content`. In the print output the paragraphs of a note are
  `span.tei-p`, not `p`. The footnote area gets the
  sans-serif font of the theme (`@footnote` in `print.css`), so the notes set
  `--balbin-print-font` themselves.
- Tify 0.28 starts at canvas 1 unless the manifest has `startCanvas`
  (`sequences[0].startCanvas`; `pb-tify` passes no start page) and loads that canvas before
  `pb-tify` moves to the `order` of the first page (canvas 5 here). `bm:manifest` sets
  `startCanvas` to the canvas of the first page of the text.
- **`paper-dropdown-menu` computes the text of the selected item only when the selection
  changes**: `pb-select-feature` showed the i18n key (`balbin.witness-onb`) until another
  item was chosen, because the first selection happens before the translations are
  loaded. `resources/scripts/balbin.js` recomputes it after `pb-i18n-update`.
- `jinks update` of the app reports a `conflict` on `modules/navigation-tei.xql` (chapter
  view; `editable`, the own version stays) and on `resources/odd/teipublisher_odds.xsd`
  (not changed locally since 2026-12-07; probably the XML hash, see below; harmless).
  `jinks update` of the data package reports a `conflict` on `collection.xconf` (own fields
  for `personGrp`, `org`, `initial`) and `index.xql` (`idx:register-initial`,
  `idx:initial`); the own versions stay. `collection.xconf` and `index.xql` of the app are
  as generated since 2026-12-13 and give no conflict.
- **The hashes of XML files in `.jinks.json` are not those of the local file**: the data
  package's untouched `collection.xconf` had another SHA-256 than its entry (the
  generator hashes what it serializes on the server). Whether a local XML file equals the
  generated one shows only `jinks update` (conflict or not), not `sha256sum`. For
  `index.xql` (text) the hashes match.
- **The template engine (`jinks-templates` 1.4.2) caches nothing; every page pays
  ~0.6–0.7 s for it** (source `content/templates.xqm` of the local repository
  `e-editiones/jinks-templates`, identical to the installed one; measured 2026-12-13 on
  8091, phases of `tmpl:process` timed separately, median of 5):
  - each `tmpl:process` (`vapi:html`, `vapi:view`) tokenizes the template with a regex,
    parses it, follows the `extends` chain (page → `layouts/content.html` →
    `layouts/base.html`), parses every file of `templating.use` and every static
    `[% include %]` again, generates XQuery (~1,100 lines for a page) and compiles and
    runs it with `util:eval`. Neither the AST nor the generated code is kept between
    requests.
  - an empty page extending `base.html`: 0.63 s (parse 340 ms, generate 100 ms, eval
    190 ms); `people.html` 0.74 s (380 / 130 / 190), i.e. almost the whole list page;
    `person.html` 1.17 s, of which ~0.7 s template engine and ~0.47 s own code inside the
    eval (previous / next entry, ODD transformations, references). A minimal template
    with an empty context takes 7 ms.
  - parsing is not linear in the size: `base.html` (8.4 k chars) 164 ms, `menu.html`
    (7.9 k chars) 52 ms (probably the recursive `tmpl:lookahead`, which walks the rest of
    the tokens for every block).
  - the files of `templating.use` (`context.json`: `iiif-blocks.html`,
    `register-blocks.html`, `balbin-blocks.html`) are parsed on every call: ~57 ms per page;
    the own `balbin-blocks.html` alone 28 ms.
  - all of it is profile code (`.jinks.json` lists the layouts, `menu.html`,
    `toolbar.html`, the page templates and the blocks except `balbin-blocks.html`); a fix
    belongs in `jinks-templates` (e.g. caching the generated code per template, which
    depends only on the template, the blocks and the keys of the context).
  - measuring outside the app: a query that imports `lib/api/view.xql` must be stored in
    `modules/` of the app and import `pm-config.xql` itself first; `view.xql` imports it as
    `at "pm-config.xql"`, which resolves only because `api.xql` has loaded the module
    already (a REST POST query or one stored in `/db/tests` fails with XQST0059).
- **Page cache (`modules/page-cache.xql`, 2026-12-13)**, details in `docs/development.md`:
  - its routes in `page-cache.json` are copies of routes of the profiles (same patterns win
    by the order of the specs, not by a merge); a profile update that changes the
    parameters of these routes is not taken over until the copy is updated.
  - a stale page can be served only when the page depends on something outside the
    stamp: a deleted resource (the latest time does not change), a collection not in
    `$pc:WATCHED`, or data of another package. `cache:clear` then helps; a restart too.
  - an XML comment `<!-- -->` in a template or block ends up in every page; notes for the
    developers belong in template comments `[# … #]`.
  - the first request after a module of the app was uploaded takes ~8 s (eXist-db
    recompiles `api.xql` with all imported modules), with or without the cache.
- **`persistent` on `pb-popover` makes it open on click** (pb-components 3.6.8,
  `firstUpdated`: `trigger = persistent ? 'click' : 'mouseenter'`). Inside an `<a href>`
  the click then also follows the link, so the popover is never seen. The references in
  the text use pb-popover without `persistent` (2026-12-13).
- **`pb-popover` with `remote` fetches the content again on every show** (pb-components
  3.6.8, `onShow` → `_loadRemoteContent`, no memory of the loaded content) and replaces
  the alternate slot with the text of the answer (tippy `allowHTML`). The endpoint
  `api/entity-popup/{key}` therefore sends `Cache-Control: private, max-age=600` (since
  2026-12-14 `private`: the content needs a login), so a second hover is served by the
  browser; a changed entry shows in an open page after at
  most 10 minutes. The label `dialogs.loading` of pb-components already ends with "…".
- **The page cache keeps a page per set of groups of the user** (since 2026-12-14; before
  only for `guest`): the first reader of a page with a given set of groups waits for the
  rendering (a long chapter ~2.5–3 s), the others get the hit. An account with other
  groups (e.g. `tei` + `redaction`) has its own entries. The table of contents and the
  popovers are cached once for all readers (`pc:cached#3`).
- **Login (2026-12-14, `docs/development.md`, section Login)**:
  - the data are closed only by `src/xquery/set-data-permissions.xq`. Neither the
    installation of the data package (`repo.xml` generated by Jinks: `rw-rw-r--`, no mode
    in `config.json`) nor `jinks update` nor `xst upload` (new resources `admin`/`dba`,
    `rw-r--r--`, verified 2026-12-14) close them. A data package installed by hand (the
    package manager, a XAR without the scripts) is **readable for guest** until the
    query runs.
  - a reader must be in the group `tei`; an account only in `redaction`,
    `administration`, `annotation` or `translation` sees nothing but the start page.
  - `index.html` reads `data/landing/landing.xml` of the data package: `landing/` must
    stay readable, and `guest` needs `x` on the closed data collection to reach it.
    `guest` cannot list the data collection: `xmldb:get-child-resources` fails ("Failed
    to retrieve child resources", the start page answered err:XPTY0004 until `pc:modified`
    checked `sm:has-access`).
  - pages not routed through `page-cache.json` (other routes of `api.json`) are not
    redirected; they read no data for `guest` (empty answer or HTTP 500). A new HTML
    route of a profile must get its copy with an access check in `page-cache.json`.
  - the notice on the start page (`#login=…`, `balbin.js`) relies on internals of
    `pb-login` 3.6.8: the property `auto` (opens the dialog when the session check finds
    no user, as a modal) and the slot `information` of the dialog (shown below the
    fields). The menu holds two `pb-login` with the same id (`menu.html`,
    `menu-mobile.html`); the script takes the visible one. After an update of
    pb-components check the flow (anonymous page → dialog with notice → login → back).
  - the headless browser of `print-pdf` and `test-prefetch` logs in with the cookie of
    `/api/login`, not with a basic auth header: an extra header of the DevTools protocol
    goes to every host, the CDN of pb-components included.
- **Two accounts in one env file** (2026-12-14): the scripts give xst the account as
  `EXISTDB_USER`/`EXISTDB_PASS` of its environment, which win over the file. An empty
  password cannot be set as a variable on Windows (an empty value removes it); xst then
  takes `EXISTDB_PASS` of the file. This matters only for an account with an empty
  password (`admin` of the development instance, whose `EXISTDB_PASS=` is empty too).
- **An editor can close only what the editor owns**: `sm:chmod`/`sm:chgrp` need a DBA or
  the owner. Documents replaced by `upload-data` keep their owner (`tei`, or `admin` of an
  earlier upload) and their permissions, so they stay closed; a document that is open
  and owned by another user (e.g. after an upload with an older version of the script)
  makes `set-data-permissions.xq` fail with `local:not-closed` under the editor account;
  then run `install-packages` or the query as admin.
- **`xst execute` and external variables** (xst 4.1.2, eXist-db 6.4.1, found 2026-12-14):
  the default value of `declare variable $x external := …` is not used over XML-RPC
  (err:XPDY0002 "variable is not set"); a bound value (`-b '{"x": …}'`) was ignored for a
  query that had run over REST before (probably the compiled query cached with the REST
  default).
  `-f -` does not read standard input (the text is taken as a file name). The scripts
  therefore put the collection into a copy of the query (`set-data-permissions.xq` has no
  external variable).
- **The side panels are not remembered by the app**: `layout.js` of base10 only toggles
  the class `hidden`; the browser does not restore the page from the back/forward cache,
  so going back loads it anew with the panels as configured. `resources/scripts/balbin.js`
  stores the state in `sessionStorage` (pages with a text only).

## Data package (`balbin-miscellanea-data`, profile `data-package` 1.0.1)

- **The app finds documents only below its data collection**: `config:get-document`
  keeps only documents under `$config:document-roots` (data root, data default, register
  root). The landing page document (`data.landing` = `landing/landing.xml`, relative to the
  data root) must therefore lie in the data package; an absolute path to the app's own
  `data/landing/landing.xml` would be filtered out. `generate` copies the own file
  `src/landing/landing.xml` into the data package (the document of the profile,
  `apps/balbin-miscellanea/data/landing/landing.xml`, stays in the app unused). Lying in
  the data collection, it would be listed on `browse.html` like a text of the edition;
  `defaults.data-exclude` in `config.json` excludes it (2026-12-14).
- **The profile has no build** (no `build.xml`, no `package.json`); `build.xml` of the data
  package is an own file. `pkg.author` and `pkg.website` default to those of TEI Publisher;
  `config.json` sets them.
- **Undeploying the data package removes its whole collection, data included** (verified
  2026-12-13: a document stored into `…/data` was gone after `repo:undeploy` + `repo:remove`
  and a new installation). An upgrade of the data package therefore replaces the data
  uploaded with `upload-data` by those in the XAR. Installing the app does not touch the
  data.
- The app has no dependency on the data package in `expath-pkg.xml`: an installation would
  fail where the data package is not in a public repository. Without the data package the
  app installs and its pages show no documents.
- **A new delivery in `_data` does not reach a running instance by itself**: the
  instance keeps the copies uploaded before. On 2026-12-13 the registers of the instance
  had no `@type='header'` (the `_data` had 455 in `persons.xml`), so lists and register
  pages showed `main` and the changes of the ODD seemed not to work. After every delivery:
  `upload-data.ps1` (or `generate`); check e.g. with
  `grep -c 'type="header"' build/upload/local/data/registers/persons.xml`.
- Owner and permissions of the data: `tei`/`tei`, `rw-rw-r--` after the installation
  (from `repo.xml` of the data package), readable by guest until
  `src/xquery/set-data-permissions.xq` runs (group `tei`, `rw-rw----`, `landing/` public;
  section Login of `docs/development.md`).
- **The table of contents of TEI Publisher in the page view links a division to
  `($div/*[1][self::pb], $div/preceding::pb[1])[1]`**: most chapters start in the middle
  of a page, and chapters II and V (subchapters IV.1–3, X.2, XI.3, XI.7) start with a page
  break inside their `head`, not as the first child. The link then pointed to the
  previous page (chapter II → page 3), and in the chapter view to the previous chapter.
  `balbin.js` requests the table with `view=div` (links to the divisions);
  `navigation-tei.xql` finds the start of a division by its first text
  (`nav:leading-pb`, `nav:get-section-for-node`). Corrected 2026-12-07: an earlier
  version of this note claimed that no chapter starts with a page break (only the
  children of `div` had been checked), and chapter II showed page number 3 before it.
- **A marginal summary (`note[@place='margin']`) can lie inside `head`**, not only in `p`
  (Animadversiones: 4 of 5). Sizes of `.margin-note` and `.pb` in `#view` therefore derive
  from `--pb-content-font-size` × `--pb-zoom-factor`, not from `em`, and reset the weight,
  otherwise they take the size and bold weight of the heading.
- **The base CSS of the ODD compiler floats `.pb` to the right with `font-size: 1em`**:
  a page number inside a heading had the size of the heading. `resources/odd/balbin.css`
  (`#view .pb`) gives it the size of the text and puts it in the left margin. The rule
  must cover the plain page break too (class `pb` without `facs`): a document without
  facsimile (Animadversiones) gets it instead of `pb-facs-link`, and the base CSS gives
  `.pb:not(.facs)` a bubble (background, rounded border, padding), so `#view .pb` resets
  them. Corrected 2026-12-13: the rule matched `.pb.facs` only and Animadversiones kept the
  numbers on the right, next to the marginal summaries, in the size of a heading.
- **`pb-link` emits `pb-refresh` with `id` and `hash`; `pb-view` reloads and then scrolls
  to the hash with `block: 'nearest'`**: a subchapter further down ended at the bottom of
  the window. `balbin.js` takes the hash from the event and scrolls to the top after the
  load (or without a load, when the target is in the shown chapter).
- **`pb-link` marks itself `active` only on `pb-visible`** (pb-components 3.6.8), which
  only elements of the ODD with behaviour `observable` emit; `balbin.odd` has none, so
  the table of contents never showed a current entry, and `toc.js` of base10, which
  opens the `details` around `pb-link.active`, had nothing to open. `balbin.js` sets the
  class itself after `pb-update` of the main `pb-view`. The first fragment is rendered on
  the server and the table of contents is loaded separately (`pb-load`), so it also runs
  on load (repeated until both are there) and on `pb-results-received` of the table.
  The rendered divisions carry the `xml:id` of the `div` as `id` (`section`/`div`); in the
  page view a page break at the very end of a chapter, followed by the next chapter,
  makes the "division of the page break" the previous one: hence the first text after
  the page break decides.
- **`pagination.depth` limits both the units of the by-division view and the table of
  contents** (`nav:get-subsections`). Depth 1 for whole chapters would remove the
  subdivisions from the table; `navigation-tei.xql` therefore has its own
  `$nav:division-depth` for the units.
- **After a switch of the view `pb-view` (3.6) loads with the old `root` from the state**,
  not with `switchView` of the server (in `_setState` the `root` of the state is applied
  last). From the chapter view the page view thus got a `div` as root, and the standard
  `nav:get-content` rendered the whole chapter as one page; `navigation-tei.xql` starts
  the page view at the first page of such a division (`nav:page-start`).
- **`pb-view` takes `view` from the state only without the attribute `view`**: the
  register sidebar (`register-blocks.html`, `view="[[ $context?doc?view ]]"`) stayed in
  the view of the loaded page; `balbin.js` removes the attribute.
- **In the chapter view the ODD gets the stored division, not a copy**: `root(.)` is the
  whole document (the register sidebar listed all entries of the text). In the page view
  the fragment is a copy (`nav:milestone-chunk`) and `root(.)` is the page. The sidebar
  model takes `.` when `root(.)` is a document node.
- **`pb-tify` (3.6.x) sends `pb-refresh` with the id of the page on every page change**,
  also when the text asked for the page (`pb-show-annotation` of `pb-facs-link`). In the
  page view this reloads the same page (harmless); in the chapter view it reloaded the
  chapter, whose page marker with `emit-on-load` moved the viewer back to the chapter
  start: paging from page 1 to 2 ended on 1, hovering over the number of page 2
  alternated 1 and 2 endlessly (each reload put a new number under the mouse).
  `balbin.js` wraps `_switchPage` (found by the user, 2026-12-07).
- `pb-view` answers `pb-refresh` with only `hash` by scrolling without reloading, but with
  `block: 'nearest'`: a page number already visible at the bottom hardly moves.
  `balbin.js` scrolls itself (`block: 'start'`).
- `emit-on-load` of `pb-facs-link`: the attribute is created for a non-empty value
  (`webcomponent` of tei-publisher-lib), only `false()` omits it.
- **A page spanning two chapters gave two identical blocks in the register sidebar of the
  page view**: the fragment of such a page is rooted in `body`, and the `div` model runs
  for each of its `div`s (each listing the references of the whole page, `root(.)`).
  `balbin.odd` renders the sidebar only for the first `div` of the fragment
  (`(root(.)/descendant-or-self::div)[1]`) and omits it for the others.
- **Text of only whitespace between elements of a `pb:template` is dropped**: in
  `<pb-i18n>…</pb-i18n> <span>` the space vanished in the output ("Osoby(12)"); it stands
  inside the `span` (`<span class="register-count"> (…)</span>`).
- **The `pb-view` of the register sidebar has `disable-history`** (`register-blocks.html`):
  on the first load it ignores the `id` of the URL and loaded the start of the document
  (page 1: the title of the book, empty lists), and it pages by `pb-navigate` from its own
  position, so after a page opened by URL it showed the entries of another page. `balbin.js`
  gives it `on-update` (it loads after every `pb-update` of the text, with its `id` and
  `position`) and switches off its own `navigate`.
- The heading of the book stands in `body` outside the chapters: in the mode `register`
  the fragment of page 1 (rooted in `body`) printed it; `balbin.odd` omits `head` there.
- `_data/entities/persons.xml` has `balbin-person-ludmily-2` ("Ludmily", no description)
  beside `wikidata-Q118087` (svatá Ludmila); one reference on page 8 uses it, so the
  register of the page lists both (data, not changed).
- The Jinks CLI with `--sync` needs the account `tei` (`/api/source` of Jinks requires the
  group `tei`).
- `jinks update` right after `jinks create` + export reports updates of a few files
  (`footer.html`, `font.css`, logos) although nothing changed: several profiles provide
  the same file; harmless.
- **Fonts inside `pb-view`**: `components.css` (assembled by the generator, adopted into
  the shadow roots of the components) declares all `--jinks-*` and `--pb-*` font variables
  again on `:host`. A variable set on `pb-view` or `:root` in the page CSS therefore does
  not reach the inside of `pb-view`; only `theme.fonts` of `config.json` (which feeds
  `components.css`) or rendition CSS of the ODD (`#view { --jinks-heading-font-family: … }`
  in `resources/odd/balbin.css`) do. Headings inside `pb-view` use
  `--jinks-heading-font-family` (`h1`–`h6` in `components.css`), not only
  `--pb-heading-font-family`.
- `@font-face` inside a shadow root is ignored by browsers: web fonts must be declared in a
  document-level stylesheet (`resources/css/balbin.css`); they then apply inside
  `pb-view` too.
- `resources/css/components.css` is in `ignore` of the sync (`context.json`), so the local
  copy is stale (it still names Albert Sans for the content); the server version is the
  current one.
- `xst upload --config .existdb.json <file> <collection>` reported "Uploaded" but the file
  in the collection stayed unchanged (2026-12-07, `resources/odd/balbin.css`,
  `resources/css/balbin.css`). Cause (found 2026-12-13, xst 4.1.2 on Windows): xst
  normalizes the source path to backslashes and then splits it at `/`, so a single file
  given with a folder is stored under the whole path as its name (`scripts\lib.sh`,
  listed as `scripts%5Clib.sh`) next to the unchanged document. Only a bare file name in
  the current folder works. Upload folders (`xst upload <folder> <collection> -i …`, as
  `scripts/upload-data.*` do) or use REST `PUT` and check `last-modified` on the server.
- **xst and env files** (xst 4.1.2, found 2026-12-13): `--config <file>.env` loads the
  file with Node's `loadEnvFile`, which keeps variables already set, so `EXISTDB_SERVER`,
  `EXISTDB_USER`, `EXISTDB_PASS` of the shell win over the file (a production upload could
  go elsewhere). `scripts/upload-data.*` remove them for the xst calls. Without
  `--config` xst reads a file named exactly `.env` found upwards from the current folder;
  the project's files are `.env.<target>` so that none is picked up by accident.
  `EXISTDB_SERVER` takes only scheme, host and port: the path is always `/exist/xmlrpc`,
  a server behind a proxy with another path cannot be reached.
- In Git Bash a collection path argument (`/db/apps/…`) is turned into a Windows path
  (`C:/Program Files/Git/db/apps/…`, "Collection … not found!"); `upload-data.sh` sets
  `MSYS_NO_PATHCONV=1`.
- Woff2 fonts are served as `application/octet-stream`; browsers accept it.
- Relative URLs in `resources/odd/balbin.css` resolve differently in the web and in the
  print: the print HTML has `<base href="…/data/">` and links `transform/balbin.css`, so
  `url('../resources/fonts/…')` is requested as `…/data/resources/fonts/…`. The controller
  of the app serves it anyway (200, verified 2026-12-07); a change of the controller or of
  the `base` parameter of the print could break the fonts of the print (the PDF would then
  embed Georgia or a font installed on the computer).
- **Register lists (`pb-split-list`) of the registers profile** (state 2026-12-08):
  - a call of `$pm-config:web-transform` costs 30–100 ms regardless of its input (the
    global variable holding the function, not the transformation: `pml:transform` of the
    compiled module costs about 2.5 ms per entry). The profile calls it once per entry:
    1,827 persons took 73 s. `modules/register-list.xqm` transforms all entries of a
    letter in one call.
  - `rview:people-categories` treats an empty `category` (`?category=`) as no filter
    and returns all entries; `limit` and the letters A–Z are fixed, diacritics stripped
    from the sort keys (Č under C, no Ch). The app replaces `/api/people` and
    `/api/places`: `balbin-api.json` comes first in `roaster:route` (`modules/lib/api.xql`),
    so its path wins (verified 2026-12-08).
  - The initial letter must be computed in `index.xql` of the data package:
    `pre-install.xql` stores only `index.xql` and the xconf before the data are indexed, so
    a function in another module (or in the app) would be missing at install time and the
    facet `initial` would stay empty.
  - ICU collations recognise the letters of an alphabet: with
    `UCA?lang=cs;strength=primary`, `starts-with('chalupa', 'c', $coll)` is false and
    `starts-with('chalupa', 'ch', $coll)` true; `compare('Á', 'A', $coll)` is 0, `compare('Č',
    'C', $coll)` is 1 (Hungarian `dzs`, Polish `Ó` behave the same way, eXist-db 6.4.1).
    `idx:initial` relies on it instead of a list of letters.
  - The language of the letters is written twice: in `collection.xconf` of the data
    package (`nav:register-initial(…, 'cs')`) and in `$bm:REGISTER-LANGUAGE`
    (`modules/balbin-api.xql` of the app, order of letters and entries). Change both and
    reindex the data package.
- **The first fragment of the text is rendered on the server without the URL parameters**
  (`page:content` in `templates/pages/basic.html` of `base10`, server-side rendering);
  pb-view adopts it and requests `content=none`. ODD parameters taken from the URL (such
  as `entity`, the highlight from a register page) therefore act only on fragments pb-view
  loads itself (paging, switching the view). `resources/scripts/balbin.js` marks the
  references of the first fragment (verified 2026-12-09).
- **An `&` in a string literal of an ODD parameter breaks the compilation** ("expecting
  ''', found '&'"): the parameter is copied into generated XQuery, where `&` starts an
  entity reference. Write `&amp;amp;` in the ODD (XML `&amp;` → XQuery `&amp;` → `&`).
  `fix-odds` reports the error and keeps the previous transform active, so the pages show
  no error, only the old output.
- **Own resources of the app are served without `Cache-Control`** (`resources/css/*.css`,
  `resources/i18n/**/*.json`, `resources/scripts/*.js`; only `transform/*.css` has
  `no-cache`). After an upload the browser may keep the old files for a while (heuristic
  freshness from `Last-Modified`): English fallback labels instead of new keys, old
  layout. Reload with Ctrl+F5 before judging a change (2026-12-09).
- **`registers-theme.css` places only `section.person` and `section.place`** (padding,
  max-width, centring); the page of an organization (`section.organization`) stood at the
  left edge. `resources/css/balbin.css` gives it the same rules.
- **The register page of a person from `teipublisher.odd` showed "nar. ," and
  "zem. ,"**: its model of `birth`/`death` reads `date/@when`; the data have the date as
  the text of `birth/date` and no place. `balbin.odd` formats the dates itself (register page only).

## Print (paged.js)

- **paged.js justifies the last line of a fragment that continues on the next page**
  (`[data-align-last-split-element='justify'] { text-align-last: justify }`, set when
  `text-align` is `justify` and `text-align-last` is `auto`), but only on the deepest
  split element, and `text-align-last` is inherited:
  - break between two paragraphs: the mark lands on the `div` of the chapter, and all its
    paragraphs and headings on the page got a justified last line (short one-line
    paragraphs, e.g. the genealogies, spread across the whole width);
  - break inside an inline element (a name, `seg`): the mark lands on the span, where it
    has no effect, and the line before the break stays ragged.

  `resources/odd/balbin.css` neutralizes the mark (`text-align-last: auto`) and sets
  `justify` only on a paragraph split by the break (`p.tei-p[data-split-to]`). Block
  descendants of such a paragraph inherit it: the marginal summaries (`.margin-note`, float)
  had their last line justified; they set `text-align-last: auto` themselves.
  `text-align-last` of the text must stay `auto`: with `left`, paged.js copies `left` to
  the split fragment too. Split footnotes keep the mark (separate handler, always
  `justify`).
- **The print preview page gets the side panel of the document pages**: it extends
  `templates/layouts/base.html`, and the blocks `after` of the profiles `registers` and
  `iiif` test only `exists($context?doc)`. `print-preview.html` (base10) cannot be changed;
  `resources/scripts/balbin.js` removes `.after` and `.after-top` when the page contains
  `pb-print-preview`, before the components are upgraded.
- **The print HTML runs in an iframe of `pb-print-preview`** (same origin, URL
  `api/document/…/print?…&script=…/paged.polyfill.js`). Own code for paged.js therefore
  goes into the print HTML itself: `<script>` at the end of the body (template of the
  model of `text`). paged.js creates its handlers only in `preview()`, after the document
  is parsed, so `Paged.registerHandlers` from that script is in time.
- **`::before` with `content` on the links of the index gave nothing in paged.js** (the
  separators `", "` were missing; `::after` with `target-counter` works). The separators
  are text nodes from the ODD.
- **`.print-edition p` sets `text-indent: 1.2em` for every paragraph of the print**
  (specificity 0,1,1): a rule for a class alone (`.index-entry`, 0,1,0) loses to it. Rules
  for `p` elements with their own indent carry the element too (`p.index-entry`).
- **`group by` in the index did not keep the order of the pages** (8, 9, 5, 6 …); the
  groups are sorted by `count(preceding::pb)` of their first reference.
- **paged.js matches `break-before` / `break-after` against the content without the
  `body`** (it lays out the children of the body): `.print-edition h1 { break-before: page }`
  matched nothing (the class is on the body), the chapters broke only by chance. Selectors
  of break properties must not start with `.print-edition`. `string-set` and the classes
  `pagedjs_left_page` / `pagedjs_right_page` are matched in the rendered pages, where the
  body is an ancestor (`.print-edition .pagedjs_left_page …`, not the other way round).
- **paged.js keeps one `string-set` selector per string name**: a second rule with
  `string-set: chapter` replaced the first. The running head therefore uses one rule on
  `[data-running-head]` (chapter headings and headings of the index sections, set in the
  ODD without notes and page numbers; `attr()` is supported).
- **Ellipsis in a margin box**: paged.js renders it as a grid cell as wide as its content
  (`div.pagedjs_margin-top-center`) with the text in `::after` (`display: block`) of
  `div.pagedjs_margin-content`; it needs `min-width: 0` on the cell and `overflow`,
  `white-space`, `text-overflow` on the `::after`.
- **Marginal summaries in the outer margin**: a float with a negative margin of its width
  + gap (margin box 0 wide) reaches into the margin. paged.js does not take it for an
  overflow on the right (the bound is the edge of the page), and only the sheet clips.
- **`::marker` takes no `vertical-align`**: the footnote number at the note is a
  superscript through `font-variant-position: super`.
- **Checking the print without the browser UI**: headless Edge `--print-to-pdf` ends before
  paged.js has finished (an empty or half PDF); a small CDP client that waits until the
  number of `.pagedjs_page` is stable and then calls `Page.printToPDF` works:
  `scripts/print-pdf.*`.

## Scripts

- **A one-element array returned from `if` in PowerShell becomes a plain string**, and
  splatting a string passes it character by character: `$a = if (…) { @('-q','-D…') } else
  { @('-q') }; ant @a` ran `ant - q` ("Unknown argument: -", 2026-12-14). Declare the
  variable `[string[]]$a = …`.
- **An XProc option named `name` cannot be passed as an attribute of the step call**: the
  attribute `name` is the name of the step (Morgana: XS0077 "not a valid step name", then
  XS0018 "Required option 'name' is not bound"). `bmw:store-debug` therefore has
  `file-name`.
- **XSpec drops whitespace-only text nodes in `x:context`** (XSpec 4.1.2): a test of the
  indentation removal needs `<x:text>` around the indentation.
- **Morgana and Calabash serialize the copies differently** (order of attributes and
  namespace declarations); the content is the same (`deep-equal`), so it does not matter
  which processor prepares the data.
- **The texts do not have the same witnesses of the facsimile** (2026-12-13): Liber I has
  ONB and NKP, Liber II only NKP, Animadversiones none (`pb/@facs=""`, no `facsimile`).
  With the fixed default ONB and fixed items ONB, NKP, Liber II requested the ONB manifest
  (404 `{"error":"unknown document or witness"}`) and Animadversiones got `pb-facs-link`
  to a manifest that does not exist. Now the items, the default witness and the
  `pb-facs-link` follow the witnesses of the document (`bm:witnesses`, `balbin.odd`).
  Still open: the facsimile tab of Animadversiones is shown, empty.
- **The URL parameter `facsimile` (index of the item of the witness switch) means a
  different witness in each text**: `0` is ONB in Liber I but NKP in Liber II. Harmless:
  the witness comes from the property `witness`, and the ODD replaces a witness the
  document does not have by its first one.
- **`check-conversion` of the edition ends with exit code 1 both for differences and for a
  Python error** (traceback, e.g. a missing DOCX), and its default DOCX
  (`MM_II_00-19_po_korr_2026_1106.docx`) no longer exists (2026-12-13). `build-edition`
  therefore passes an existing DOCX (newest matching the `file-filter` of 00-19) and skips
  the check without one.
- **`build-edition.ps1` runs the edition scripts in its own process** (`& script @hashtable`),
  so their `exit N` sets `$LASTEXITCODE` without ending it; it must not set
  `$PSNativeCommandUseErrorActionPreference`, which the called scripts would inherit (a
  failed Morgana would then throw instead of returning its exit code).
- **`#Requires` before the comment-based help breaks the help** of a `.ps1`
  (`Get-Help` shows only the syntax): PowerShell takes the first comment block, which is
  the `#Requires` line. `#Requires` therefore stands after the `-Help` line. The scripts
  of `kramarske-pisne` have the same problem (found 2026-12-07).
- With broken help, `pwsh -Command "& ./scripts/generate.ps1 -?"` started the whole
  script instead of showing the help. Test the help of a script with side effects on a
  copy without `lib.ps1`.
- A run of `generate.sh` once failed right after the start of the container with
  `latest: command not found` (exit 127) and did not repeat with the same files
  (2026-12-07); cause unknown. Run it again.
- `generate.*` copies `_data` into `apps/balbin-miscellanea-data/data/`; two runs at the same
  time collide on these files ("Permission denied") and on the container.
- **`xst package install local-files … -v <file>.xar` fails** with "Not enough non-option
  arguments: got 0, need at least 1" (xst 4.1.2, 2026-12-13): `-v` there takes the next
  argument as its value. `install-packages.*` put the XAR first and `--verbose` after it.
  (`xst upload … -v <folder> <collection>` works.)
- xst `package install` without `--force` skips a package of the installed version and
  still ends with exit code 0; the skip shows only in the message "is already installed".
- **The range index of `@key` / `@ref` is used only by single comparisons** (eXist-db 6.4.1,
  new range index `<create qname="@key" type="xs:string"/>` in `collection.xconf` of the
  data package, measured 2026-12-13 for an entry with 25 references):
  `//text//*[@key = $id or @ref = $id]` 150 ms (the `or` is not optimised, the same as
  without the index); `//text//*[@key = $id] | //text//*[@ref = $id]` 1 ms;
  `//*[range:eq(@key, $id)]` 1 ms; `//(persName|placeName|orgName)[@key = $id]` 200 ms;
  a filter `[ancestor::text]` after the lookup about 1 s. Keep the union form in
  `balbin.odd` (references on the register pages). A changed `collection.xconf` of the
  data package acts in a running instance only after uploading it to
  `/db/system/config/db/apps/balbin-miscellanea-data/` and `xmldb:reindex('/db/apps/balbin-miscellanea-data')`
  (11 s); a new XAR of the data package stores it by `pre-install.xql`.
- **Old copies of `_data` in the data package** (found and fixed 2026-12-14): `generate`
  wrote the prepared copies into `apps/balbin-miscellanea-data/data/` over the old ones, so
  a document renamed or dropped by a new delivery stayed there under its old name (e.g.
  `…-00-19.full.xml` after the delivery of 2026-12-13 named it `…-00-19.xml`) and went
  into the XAR. Since then `Copy-Data` / `copy_data` deletes copies without a file in
  `_data` first, and `install-packages` refuses such data. The test document `*.test.xml`
  is kept and not compared: the delivery of 2026-12-13 no longer contains it in
  `_data/text`, the copy in the data package is the only one left.
- **The name of the main text changes with the delivery**: `build-edition` (stage
  `collect`) names the keyed text `<transfer result>.full.xml`, the delivery of 2026-12-13
  has `miscellanea-decas-ii-liber-i-00-19.xml` (with keys). The checks of `generate`
  (`$MainDocument` / `MAIN_DOCUMENT` in `scripts/lib.*`) take `….full.xml` if it is in
  `_data/text`, otherwise `….xml`; the URL of the text changes with it.
