<!-- source-version: 2026-12-14T12:31:57 -->
# Změny

## 2026-12-14 – balíček účtů přesunut do `_data/users/`

- **Požadavek:** `docker/users` nepatří pod `docker`, balíček účtů se používá i pro
  produkci; přesunout ho do ignorované složky `_data` a upravit skripty.
- **Co:** `balbin-users.xar` přesunut z `docker/users/` do `_data/users/`;
  `$UsersXar` / `USERS_XAR` v `scripts/lib.*`, nápověda `generate.*` a
  `install-packages.*`, `scripts/README.md`, `.env.example`, `CLAUDE.md`,
  `docs/development.md` (ve struktuře také `_data/users/`, `_data/design/`). `.gitignore`:
  položka `docker/users/` vypuštěna (pokrývá ji `_data/`). `docs/gotchas.md`: `_data`
  obsahuje soubory, které edice nedodává. Starší záznamy níže ponechávají starou cestu.
- **Proč:** `docker/` je vývojová instance; účty se instalují i na produkční server, vedle
  ostatních místních vstupů mimo git.

## 2026-12-14 – `install-packages -Part users`: balíček účtů

- **Požadavek:** instalovat balíček účtů `balbin-users.xar` také přes `install-packages`
  (`-Part users`).
- **Co:** `scripts/install-packages.ps1`, `.sh`: `-Part users` / `--part users`
  nainstaluje `docker/users/balbin-users.xar` (`$UsersXar` / `USERS_XAR` v `lib.*`) přes
  xst jako admin; bez sestavení, bez kontroly dat, bez uzavření dat; chybějící XAR →
  návratový kód 2. Není součástí `all`. Nápověda, `scripts/README.md`,
  `docs/development.md`. `docs/gotchas.local.md` (přesunuto z `docs/gotchas.md`): produkční
  server neposílá mezilehlý certifikát (xst: „unable to verify the first certificate“);
  oprava přes `NODE_EXTRA_CA_CERTS` (`YE2` + `Root YE`) ověřena.
- **Proč:** účty neinstaloval žádný skript; testovací instance je dostala ručně, produkční
  server vůbec, a bez nich nikdo ze skupiny `tei` data nepřečte a `upload-data` je
  nezapíše. Mimo `all`: instaluje se jednou na server (jeho `post-install.xql`
  existující skupiny a uživatele přeskočí, takže reinstalace žádné heslo nezmění).
- **Potom (týž den):** `generate.ps1`, `.sh` instalují účty před datovým balíčkem (jako na
  serveru), existuje-li `docker/users/balbin-users.xar` (jinak varování: jen `tei/simple`
  z TEI Publisheru); návratový kód 1, když potom chybí skupina `redaction`. Požadavek:
  datový balíček se nesmí instalovat před účty.
- **Ověřeno:** dry-run obou verzí (`-Part users`, s `-Force` a `-Target production`),
  `-Part bad` → kód 2, `-Part app` beze změny; nápověda obou. Bez skutečné instalace:
  neběžela žádná lokální instance.

## 2026-12-14 – Testovací dokument se na server nedostane

- **Požadavek:** testovací dokument `miscellanea-decas-ii-liber-i-00-19.test.xml` se nemá
  nahrávat na produkční server.
- **Co:** `apps/balbin-miscellanea-data/build.xml` (vlastní soubor): `<exclude
  name="data/**/*.test.xml" if="exclude.test"/>`. `scripts/install-packages.ps1`, `.sh`:
  datový balíček se sestaví s `ant -q -Dexclude.test=true`, není-li `-WithTest` /
  `--with-test` (nová volba); XAR zadaný s `-NoBuild`, který obsahuje `*.test.xml`, se bez
  ní odmítne (návratový kód 2). `generate` testovací dokument ponechává (prosté `ant -q`),
  `upload-data` ho vynechával už dřív. Nápověda, `scripts/README.md`,
  `docs/development.md`, `docs/data-workflow.md`.
- **Proč:** `generate` kopíruje testovací dokument do datového balíčku kvůli kontrolám
  tisku a XAR ho nesl na každý server.
- **Ověřeno:** testovací instance :8092, `install-packages -Part data -Force`: datová
  kolekce bez testovacího dokumentu; XAR s ním a `-NoBuild` → kód 2, s `-WithTest` 0;
  Bash: sestavení bez/s `--with-test` dá XAR bez/s ním.
- **Oprava (týž den):** verze pro PowerShell předávala ant aplikace `-q` jako `- q`
  (jednoprvkové pole z `if` se rozbalilo na řetězec a splatting ho předal po znacích; ant:
  „Unknown argument: -“); `$antArgs` je nyní `[string[]]`. Ověřeno: ant aplikace
  s opraveným splattingem sestaví balíček.

## 2026-12-14 – `generate` maže staré kopie `_data`; kontroly se řídí názvem textu

- **Požadavek:** opravit mazání starých kopií v `generate` a kontroly v `lib`.
- **Co:** `scripts/lib.ps1`, `lib.sh`: `Copy-Data` / `copy_data` smaže v cíli (`data/`,
  `data/registers/`) kopie bez souboru v `_data/text` / `_data/entities` dřív, než Morgana
  zapíše nové (hlášení `removed old copy …`); `*.test.xml` zůstává; prázdná nebo chybějící
  zdrojová složka nesmaže nic. Nové `$MainDocument` / `MAIN_DOCUMENT`: text s klíči
  kapitol 00-19 podle názvu v `_data/text` (`….full.xml`, jinak `….xml`), použitý
  v kontrolovaných stránkách a v kontrolách guest (byly napevno `….full.xml`). Příklady
  v nápovědě `print-pdf.*`; `docs/development.md` (URL), `docs/data-workflow.md`,
  `docs/gotchas.md`.
- **Proč:** po dodávce z 2026-12-13 zůstal v datovém balíčku starý `…-00-19.full.xml`
  a kontroly ho vyžadovaly, zatímco `_data` má `…-00-19.xml`.
- **Ověřeno:** na kopii ve scratchpadu obě verze smažou starý text i starý rejstřík,
  ponechají `*.test.xml`, zapíší čtyři rejstříky a tři texty; název je `….xml`, s
  `….full.xml` v `_data/text` ten. Kontroly čtenáře a guest z `lib.ps1` proti testovací
  instanci (:8092, aktuální texty): vše OK. `generate` nespuštěn.

## 2026-12-14 – Instalace balíčků kontroluje data proti `_data`; lokální test dvou účtů

- **Požadavek:** lokálně (eXist-db v Dockeru) otestovat, že `install-packages` funguje pod
  adminem a `upload-data` pod redaktorem `redaktor` (skupina `redaction`), aby to fungovalo
  i na vzdáleném serveru; pak doplnit kontrolu dat a opravit název skupiny.
- **Test** (kontejner `balbin-accounts-test`, čistý eXist-db 6.4.1 na :8092 s knihovnami
  aplikace, admin s heslem, účty z `docker/users/balbin-users.xar`, soubor
  `.env.accounts-test`): oba skripty prošly; `redaktor` (primární skupina `tei`, dále
  `redaction`, `translation`, `annotation`) zapisuje přes `tei` a uzavře, co nahrání
  vytvořilo; guest dostane z dat přes REST 401 a ze stránek 302, `tei` a `redaktor` 200.
  Zjištěno: datový balíček obsahoval data z doby před dodávkou z 2026-12-13 (jen
  `…-00-19.full.xml`), takže se nainstaloval starý text a nahrání přidalo nový pod jiným
  názvem.
- **Co:** `scripts/install-packages.ps1`, `.sh`: před sestavením (i s `-NoBuild`) musí
  datový balíček odpovídat `_data` (každý soubor `_data/text` a `_data/entities` má kopii,
  která není starší, žádná kopie bez souboru v `_data`, `*.test.xml` vynechán; s
  `-NoBuild` XAR není starší než data), jinak návratový kód 2 s výpisem rozdílů. Nápověda
  upravena. `.gitignore`: `docker/users/` (balíček účtů, hesla v jeho `repo.xml`).
  Dokumentace: balíček účtů je `balbin-users`, skupina `administration` (bylo
  `balbin-miscellanea-web-users`, `administratio`), také v komentářích `.env.example`,
  `set-data-permissions.xq`, `page-cache.xql`.
- **Proč:** `_data` do datového balíčku kopíruje jen `generate`; bez něj XAR potichu nese
  předchozí dodávku.
- **Ověřeno:** na repozitáři (stará data) obě verze skončí kódem 2 se stejným výpisem; na
  kopii ve scratchpadu: odpovídající data 0, stará kopie 2, kopie navíc 2, `-NoBuild` se
  starším XAR 2; `-Part app` kontrolu přeskočí.

## 2026-12-14 – Vlastní text úvodní stránky, bez zobrazení mezi dokumenty

- **Požadavek:** nahradit text `landing.xml` krátkým textem podle obsahu překladů (jen
  `<header>` a `<section id="about">`, ponechat `<section id="bottom">`, ostatní sekce lze
  odstranit); `landing.xml` se nemá zobrazovat v seznamu dokumentů na `browse.html`.
- **Co:**
  - `src/landing/landing.xml` (nový, vlastní soubor): oddíly `hero` a `about` česky
    a anglicky (edice, obě knihy druhé dekády z roku 1687, *Animadversiones ad clypeos*,
    faksimile a rejstříky; odkaz na `browse.html`); sekce `highlights`, `team`, `section`,
    `partners` dokumentu profilu odpadly.
  - `scripts/lib.*`, `generate.*`: `Copy-Landing` / `copy_landing` kopírují do datového
    balíčku tento soubor (dříve `data/landing/*.xml` aplikace, dokument profilu uvedený
    v `.jinks.json`); upravena nápověda a `scripts/README.md`.
  - `apps/balbin-miscellanea/config.json`: `defaults.data-exclude` přidává
    `doc($config:data-root || '/landing/landing.xml')//tei:text` (připojí se ke dvěma
    vyloučením z `base10`; `modules/generated-config.xql` přegenerován).
- **Proč:** dokument profilu obsahoval zástupný text Jinks; dokument úvodní stránky leží
  v datové kolekci datového balíčku, takže ho procházení vypisovalo jako text.
- **Ověřeno** (8091, `jinks update --sync`, dokument nahrán přes REST): `index.html`
  ukazuje nový text česky a s `?lang=en` anglicky; `api/collection` vypisuje tři texty
  (čtyři položky s testovacím dokumentem) bez `landing.xml`; guest čte `landing.xml` přes
  REST (200). `generate` nespuštěn.

## 2026-12-14 – Upozornění a návrat po přesměrování na přihlášení

- **Požadavek:** po přesměrování (302) uživatel nevěděl, že se má přihlásit.
- **Co:** `pc:deny` (`modules/page-cache.xql`) přesměruje na `index.html#login=<cesta>`
  (cesta relativní k aplikaci, nová `pc:return-path`); `resources/scripts/balbin.js` tam
  sám otevře přihlašovací dialog `pb-login` (`auto`) s upozorněním
  `balbin.login-required` (nový klíč v `resources/i18n/balbin/cs.json`, `en.json`) a po
  přihlášení se na cestu vrátí. `scripts/lib.*`: kontroly přístupu vyžadují `Location`
  `…/index.html#login=%2F…`.
- **Proč:** úvodní stránka sama neříkala, proč na ní uživatel je; fragment zachová jedinou
  úvodní stránku v cache a funguje za proxy; dialog na úvodní stránce místo samostatné
  přihlašovací stránky nechává na očích základní informace o edici.
- **Ověřeno** (8091, headless Edge): `/people/wikidata-Q868` → úvodní stránka s dialogem
  a upozorněním → přihlášení `tei`/`simple` → zpět na `/people/wikidata-Q868`; dokument
  s `?view=div` si query string ponechá; špatné heslo nechá uživatele na úvodní stránce
  s hláškou `pb-login`; kontroly přístupu z `lib.ps1`/`lib.sh` projdou.

## 2026-12-14 – Ke čtení edice je potřeba přihlášení

- **Požadavek:** čtení aplikace má vyžadovat přihlášení jako v předchozí verzi
  (`controller.xql`); anonymním uživatelům zůstane otevřená jen úvodní stránka
  `index.html`. Účty pocházejí z balíčku `balbin-miscellanea-web-users`; čtenáři jsou
  členy skupiny `tei`.
- **Co:**
  - `src/xquery/set-data-permissions.xq` (nový): datová kolekce datového balíčku na
    skupinu `tei`, kolekce `rwxrwx--x`, zdroje `rw-rw----`; `landing/` veřejné. Spouští
    ho `generate` (REST), `install-packages` (po datovém balíčku) a `upload-data` (po
    nahrání) přes `xst execute`.
  - `modules/page-cache.xql`: kontrola přístupu před cache v každé obslužné funkci
    (`pc:guarded`, `pc:is-reader`, `pc:deny`): stránky kromě `index.html` přesměrují
    anonymní uživatele (302) na `index.html`, obsah a bubliny odpovídají 401. Nová
    obslužná funkce `pc:print` pro `/print/{docid}` (kopie trasy z `api.json`
    v `page-cache.json`, necachuje se). Cache drží stránky pro každého uživatele s klíčem
    podle seřazených skupin (dřív: jen `guest`); razítko přeskakuje kolekce, které
    uživatel nesmí číst, a sleduje `data/landing`. Bublina má `Cache-Control: private`
    (dřív `public`).
  - `scripts/lib.*`: kontroly stránek v `generate` jako čtenář `tei`/`simple`
    (`READER_USER`/`READER_PASS`), nové kontroly přístupu `guest` (`Test-GuestAccess` /
    `check_guest`), `Set-DataPermissions` / `set_data_permissions`.
  - `scripts/login.mjs` (nový), `print-pdf.*`, `test-prefetch.*`: headless prohlížeč se
    přihlásí přes `/api/login` (volby `-Reader`/`-ReaderPassword`,
    `--reader`/`--reader-password`).
  - dva účty (požadavek uživatele): `install-packages` instaluje XAR jako admin
    (`ADMIN_USER`/`ADMIN_PASS`), `upload-data` nahrává dokumenty jako redaktor skupiny
    `tei` (`EDITOR_USER`/`EDITOR_PASS`); oba se vracejí k `EXISTDB_USER`/`EXISTDB_PASS`.
    `set-data-permissions.xq` funguje i bez práv DBA: uzavře, co redaktor vlastní,
    a zbytek zkontroluje. `.env.example`, `.env.local` (redaktor `tei`/`simple`).
  - `docs/development.md` (oddíl Login), `docs/gotchas.md`, `scripts/README.md`.
- **Proč ne controller:** `controller.xql` patří Jinks (`.jinks.json`) a přesměrování
  předchozí verze chránilo jen HTML stránky, zatímco API a rozhraní REST eXist-db
  vydávaly text i rejstříky komukoli. Oprávnění dat uzavřou všechny cesty; kontrola
  v cache stránek zajistí přesměrování a nepustí stránky z cache k anonymním uživatelům.
- **Ověřeno** (8091): jako `guest` `index.html` 200, `browse.html`, dokument, heslo
  rejstříku a `/print/…` 302 na `index.html`, obsah 401, data přes REST 401,
  `landing.xml` 200; jako `tei` všechny stránky z `generate` 200; přihlášení a odhlášení
  přes `/api/login` (cookie); `test-prefetch` (`.ps1`, `.sh`) projde, `print-pdf`
  (`.ps1`, `.sh`) vytiskne 18 stran, špatné heslo čtenáře skončí návratovým kódem 1;
  `upload-data -Part registers` do `.env.local` data znovu uzavře (v Bash jako `tei`;
  v PowerShellu jako dočasný redaktor `editor-test`, pak odstraněný: rejstřík smazaný
  před nahráním se vytvořil znovu a uzavřel, zbytek se zkontroloval); jako redaktor
  skončí otevřený dokument jiného vlastníka chybou `local:not-closed`;
  `install-packages -DryRun` použije `ADMIN_USER`. Celý běh `generate` zatím neproběhl.

## 2026-12-13 – Marginálie uvnitř nadpisu ve velikosti textu

- **Požadavek:** marginálie v Animadversiones vypadaly stále jinak než v Miscellaneích
  (větší, tučné).
- **Co:** `resources/odd/balbin.css` (`#view .margin-note`): velikost je
  `--pb-content-font-size` × `--pb-zoom-factor` × 0,7 (dříve `0.7em`), řez normální, bez
  prostrkání a transformace textu převzatých z rodiče.
- **Proč:** 4 z 5 marginálií v Animadversiones leží uvnitř `head` (v Miscellaneích 1 z 398,
  ostatní v `p`); `0.7em` se vztahovalo k nadpisu a dědil se tučný řez nadpisu.
- **Ověřeno** (8091): snímky (bezhlavý Edge, 1700 px) Animadversiones s. 27 a Knihy I s. 1:
  marginálie obou ve stejné velikosti a řezu. Tisk má vlastní pravidlo (8pt,
  `.print-edition .margin-note`); beze změny.

## 2026-12-13 – Čísla stran textu bez faksimile na levém okraji

- **Požadavek:** v Animadversiones ad clypeos stála čísla stran vpravo (mezi margináliemi)
  a měla velikost nadpisu, na rozdíl od obou částí Miscellaneí.
- **Co:** `resources/odd/balbin.css`: pravidlo pro čísla stran zasahuje `#view .pb`
  (dříve `#view .pb.facs`) a ruší pozadí a zaoblený rámeček, které základní CSS dává
  `.pb:not(.facs)`.
- **Proč:** dokument bez faksimile dostává místo `pb-facs-link` (třídy `facs pb`) prostý
  zlom strany (jen třída `pb`); pravidlo na něj nedosáhlo, platilo tedy základní CSS
  kompilátoru ODD (float vpravo, `font-size: 1em`, bublina).
- **Ponecháno edici:** v `_data` má 13 z 30 `pb` v Animadversiones `n="[15] "` (závorky,
  mezera na konci) a žádné `xml:id`; prostý zlom strany ukazuje `@n` tak, jak je, takže tato
  čísla jsou v závorkách a nejde na ně odkazovat přes id. Opraví to zdroj edice (rozhodnutí
  uživatele, 2026-12-13).
- **Ověřeno** (8091): přeložený `transform/balbin.css` pravidlo obsahuje; snímky (bezhlavý
  Edge) Animadversiones s. 14 (číslo v nadpisu) a 27 a Knihy I s. 3: číslo vlevo ve
  velikosti textu.

## 2026-12-13 – Přepínač exempláře podle exemplářů textu

- **Požadavek:** nabídka „Exemplář faksimile“ nabízí jen exempláře, které text má (Kniha II
  jeden, Kniha I dva, Animadversiones žádný); s jedním exemplářem nabídka s jednou položkou.
- **Co:**
  - `modules/balbin-api.xql`: `bm:witnesses($doc)`, exempláře dokumentu
    (`@n` z `TEI/facsimile/facsimile`, pořadí ONB, NKP).
  - `templates/balbin-blocks.html`: položky `pb-select-feature` se generují
    z `bm:witnesses`; bez exempláře se přepínač vynechá.
  - `resources/odd/balbin.odd` (model `pb`): výchozí exemplář = první, který dokument má
    (dříve ONB); exemplář, který dokument nemá, se jím nahradí; dokument bez faksimile
    dostane prosté zalomení strany místo `pb-facs-link`.
- **Proč:** položky i výchozí hodnota byly pevné (ONB, NKP / ONB): Kniha II žádala manifest
  ONB (404) a Animadversiones `pb-facs-link` na chybějící manifest.
- **Ověřeno** (8091, HTTP): položky Kniha I ONB + NKP, Kniha II NKP, Animadversiones bez
  přepínače; `pb-facs-link` Knihy I sleduje `user.witness` (ONB, NKP, `0` → ONB), Knihy II
  vždy NKP; použité manifesty odpovídají 200; Animadversiones prostá zalomení strany; žádné
  nové chyby v `exist.log`. **Neověřeno** v prohlížeči (nabídka s jednou položkou, její
  popisek).

## 2026-12-13 – Žádný požadavek na manifest pod `undefined`

- **Požadavek:** opravit požadavek `…/undefined/api/manifest/…`, který se objevoval na
  každé stránce s textem.
- **Co:** `resources/scripts/balbin.js`: obal `pb-tify._initViewer` skončí, dokud je
  `getEndpoint()` `undefined` (před `pb-page-ready`); prohlížeč vytvoří volání `pb-tify`
  po `pb-page-ready`.
- **Proč:** první `pb-show-annotation` z `pb-facs-link` (`emit-on-load`) přišel před
  `pb-page-ready`, které nastavuje endpoint; URL manifestu se sestavila vůči `undefined`,
  Tify ji žádal (404) a prohlížeč se vytvořil podruhé se správnou URL.
- **Ověřeno** v headless Edge (8091): kapitola IX po kapitolách, strana 22, strana 22
  s exemplářem NKP: žádný požadavek pod `undefined`, manifest žádán jednou, faksimile
  načte obrázky.

## 2026-12-13 – Bubliny odkazů načítané na požádání; obsah v cache

- **Požadavek:** načítání kapitoly v zobrazení po kapitolách trvalo dlouho; zjistit, co ho
  zpomaluje, a načítat bubliny asynchronně (pb-popover `remote`, FAQ TEI Publisheru);
  obsah dát do cache.
- **Zjištění** (kapitola IX, 8091): stránka bez cache stránek 6,2 s, z toho kapitola
  4,8 s (391 kB): každý z jejích 510 odkazů dvakrát hledal heslo v rejstříku a vkládal
  vykreslené heslo; obsah 2,4–2,9 s při každém načtení; rejstříkový panel ~1,7 s;
  prohlížeč ~1 s. Přihlášený uživatel cache stránek obchází.
- **Co:**
  - `resources/odd/balbin.odd`: modely odkazů `persName`, `placeName`, `orgName` vypisují
    `pb-popover remote="api/entity-popup/<klíč>"` s popiskem načítání (`pb-i18n`
    `dialogs.loading`) místo vloženého hesla; parametr `entry` nahrazen `key` (zbylo jedno
    hledání, pro odkaz).
  - `modules/balbin-api.xql`: `bm:entity-popup` vykreslí heslo (`div.entity-popup`, totéž
    HTML jako dřív; 404 pro neznámý klíč).
  - `modules/page-cache.xql`, `page-cache.json`: `pc:cached#3` s `$any-user` (cache pro
    každého uživatele); trasy `/api/document/{id}/contents` (`pc:toc`)
    a `/api/entity-popup/{key}` (`pc:entity-popup`, `Cache-Control: max-age=600`).
- **Proč:** zobrazení dlouhých kapitol trvalo 5–6 s; obsah se vykresloval znovu při
  každém načtení stránky.
- **Ověřeno** (8091): kapitola IX 4,8 s → 1,4 s a 391 → 200 kB, kapitola III 3,0 → 0,8 s;
  stránka bez cache 6,2 → 2,5 s; obsah jednou 2,6 s, pak 0,05 s (i pro admina); endpoint
  bubliny dává totéž HTML, jaké bylo vložené; headless Edge: najetí myší na odkaz načte
  a ukáže heslo, obsah dál zvýrazňuje aktuální kapitolu.

## 2026-12-13 – Aktuální oddíl zvýrazněný v obsahu

- **Požadavek:** zvýraznit v obsahu nadpis, pod který spadá zobrazovaná pasáž (stránka
  nebo kapitola); varianta (a): oddíl, ve kterém stránka nebo kapitola začíná, mění se jen
  při načtení jiné stránky či kapitoly.
- **Co:** `resources/scripts/balbin.js`: po každém `pb-update` hlavního `pb-view`, po
  načtení stránky a po příchodu obsahu se ve vykresleném textu najde oddíl (zobrazení po
  stranách: nejhlubší oddíl kolem prvního textu za zlomem strany; po kapitolách:
  kapitola) a jeho `pb-link` dostane třídu `active` a `aria-current="location"`, otevřou
  se `details` kolem něj a posune se do viditelné části panelu (ne při skrytém panelu).
  `resources/css/balbin.css`: pozadí i pro položky nejvyšší úrovně bez pododdílů, tučné
  písmo, pruh u levého okraje.
- **Proč:** `pb-link` se označí jen na `pb-visible`, které v edici nic nevysílá, takže
  obsah neukazoval polohu (`docs/gotchas.md`).
- **Ověřeno** v headless Edge (protokol DevTools, instance 8091): strany 1, 3 (konec
  kapitoly I, začátek II → I), 11–13 (podkapitoly 1., 2., 2. rodokmen kapitoly IV), 22
  (VII), zobrazení po kapitolách IV a VII, listování vpřed 11 → 14 (→ V).

## 2026-12-13 – Příprava dat jako XProc pipeline; pevné mezery v českém textu

- **Požadavek:** před nahráním textu do databáze nahradit mezeru za jednopísmennými
  předložkami a spojkami pevnou mezerou, také za zkratkami, v číslech a jednotkách, jen
  v českém textu; využít kód z
  `balbin-miscellanea-print/src/xslt/idml-nonbreaking-spaces.xsl`; raději několik kroků
  XProc než jedno XSLT.
- **Co:**
  - `src/run/prepare-data.xpl` (vstup) a `src/xproc/prepare-data-xpc-lib.xpl` (knihovna,
    prefix `bmw`) nahrazují `scripts/prepare-data.xsl` (odstraněno). Kroky pro každý soubor:
    `bmw:remove-indentation` a `bmw:make-ids-unique` (obě šablony dřívějšího XSLT, nyní
    `src/xslt/remove-indentation.xsl`, `src/xslt/make-ids-unique.xsl`), jen pro text
    `bmw:mark-language` (`xml:lang="la"` u `tei:bibl[@resp = '#bb']`) a
    `bmw:nonbreaking-spaces`; `debug-path` uloží každý mezivýsledek.
  - `src/xslt/nonbreaking-spaces-rules.xsl`: pravidla nezávislá na formátu vyčleněná ze
    šablony pro IDML (jednopísmenná slova, dva průchody) a rozšířená: zkratky, iniciály,
    řadové a panovnické číslovky, jednotky. `src/xslt/tei-nonbreaking-spaces.xsl` je
    uplatní na `/TEI/text` v češtině, text bloku spojuje přes vnořené prvky (vidí i dopředu:
    `1. </seg><hi>kniha`). Tiskový repozitář se nezměnil.
  - `scripts/lib.*`: `Copy-Data` / `copy_data` spouštějí pipeline v Morganě (text s pevnými
    mezerami, rejstříky bez nich) a selžou, když selže; `generate`, `upload-data`: nápověda
    a požadavky (Morgana místo Saxonu); `build-edition.sh`: kontrola well-formedness Saxonem
    používá `src/xslt/remove-indentation.xsl`.
  - `src/test/*.xspec`: 30 testů XSpec pro čtyři šablony.
- **Proč:** ve webovém textu ani v jeho tisku nemá řádek končit jednopísmenným slovem,
  zkratkou nebo osamoceným číslem; samostatné kroky lze kontrolovat a měnit každý zvlášť.
- **Ověřeno:** XSpec 30/30; Morgana 1.9 a XML Calabash 3.1.0 dávají stejný obsah; kromě
  pevných mezer (7 394 v `…full.xml`) a `xml:lang="la"` (405×) se kopie shodují s dřívějšími
  (rejstříky bajtově); `upload-data -Part text` do vývojové instance, kontrola stránek
  18× 200, frázové hledání v Lucene `"v Praze"` najde text s pevnými mezerami.

## 2026-12-13 – Bubliny entit po najetí myší; skryté postranní panely zůstávají skryté

- **Požadavek:** v textu se bublina entity zobrazila až po kliknutí, které zároveň vedlo
  na stránku rejstříku (v postranním panelu rejstříků se otevírala po najetí myší);
  postranní panely skryté uživatelem se po přechodu na entitu a návratu zpět
  v prohlížeči znovu zobrazily.
- **Co:**
  - `resources/odd/balbin.odd`: `pb-popover` odkazů v textu (`persName`, `placeName`,
    `orgName` s `@key`/`@ref`) přišel o `persistent`; s ním pb-popover nastaví spouštěč na
    `click`. Nyní se otevírá po najetí myší jako v postranním panelu; bublina je
    interaktivní (ukazatel do ní lze přesunout) a zavře se, když ji ukazatel opustí.
  - `resources/scripts/balbin.js`: na stránkách s `pb-document` se stav skrytí levého
    a pravého panelu ukládá do `sessionStorage` (`balbin.panels.hidden`) při `pagehide`
    a použije se před prvním vykreslením další stránky s textem (třídy `hidden` panelu
    a jeho horní lišty, `open` přepínače, jak je nastavuje `layout.js`). Platí pro celou
    záložku prohlížeče, nejen pro návrat zpět.
- **Proč:** kliknutí na odkaz má otevřít stránku rejstříku, najetí myší má ukázat
  souhrn; `layout.js` (base10, upstream) nic neukládá.
- **Ověřeno:** headless Edge na `miscellanea-decas-ii-liber-i-00-19.full.xml`, strana
  pb0013: najetí na „Karel IV.“ ukáže bublinu; oba panely skryté, přechod na entitu,
  zpět: oba panely skryté, přepínače odpovídají, pravý panel jde znovu otevřít.

## 2026-12-13 – Skript `test-prefetch`

- **Požadavek:** uložit testovací skript prefetche pro další použití.
- **Co:** `scripts/test-prefetch.ps1` / `.sh` (nápověda, stejné volby)
  s `scripts/test-prefetch.mjs`: vyprázdní cache stránek, otevře heslo v headless Edge nebo
  Chrome přes CDP, počká, přejde na „Další“, vypíše požadavky na stránky hesel a selže,
  pokud oba sousedé nebyli přednačteni a další heslo nebylo `hit` z cache; nejdřív ověří
  dostupnost serveru. Dokumentace: `scripts/README.md`, `CLAUDE.md`, `docs/development.md`.
- **Ověřeno:** nápověda (`-Help`, `-?`, `--help`, `-?`), neznámý argument (exit 2), chybné
  `--wait` (exit 2), všechny příklady obou verzí: 8091 OK (další heslo 0,27–0,56 s), port
  8093 bez instance exit 1 s hláškou „not reachable“.

## 2026-12-13 – Cache stránek; předběžné načtení předchozího / následujícího hesla

- **Požadavek:** zrychlit načítání stránek (šablonový systém Jinks zabere ~0,7 s každé
  stránky): vyzkoušet cache vykreslených stránek na serveru a předběžné načítání
  sousedních hesel.
- **Co:**
  - nový vlastní `modules/page-cache.xql` (`pc:html`, `pc:view`, `pc:detail`,
    `pc:cached`) a `modules/page-cache.json` (HTML trasy z `api.json`,
    `registers-api.json`, `balbin-api.json`, zkopírované s jiným `operationId`);
    registrováno pod `api` v `config.json`, takže přegenerovaný `modules/lib/api.xql` ho
    importuje a jeho specifikaci uvádí první. Stránky uživatele guest se drží v cache
    eXist-db `balbin-miscellanea-pages` (max. 2000) pod klíčem z razítka (poslední změna
    dat, šablon, modulů, ODD), URI, query stringu, jazyka a kontextové cesty.
  - `templates/balbin-blocks.html` (blok `toolbar`): `<link rel="prefetch">` na předchozí
    a následující heslo.
- **Proč:** stránky se mění jen s novou dodávkou dat nebo kódu, ale profil vykresluje
  každý požadavek znovu (`docs/gotchas.md`); cache obslouží opakované stránky, prefetch
  udělá z první návštěvy souseda návštěvu z cache.
- **Ověřeno** (8091, `generate -Keep` s Jinks `f81bc1b8`, všechny kontroly OK; 12 stránek
  kontrolního seznamu): `miss` 0,8–1,6 s jako dřív, `hit` 40–125 ms, stránka z cache
  bajtově shodná s vykreslenou i se stránkou před změnou (kromě nových prefetch odkazů);
  nahraná šablona změní razítko (`miss`, pak `hit`); cookie `lang=en` a
  `Accept-Language: en` mají vlastní položku (`<html lang="en">`); `tei:simple` dostane
  `bypass`; chybová stránka neexistujícího hesla se necachuje. Prefetch v headless Edge
  (Chromium, přes CDP; Chrome není nainstalovaný): po načtení hesla se oba sousedé
  vyžádají s `Sec-Purpose: prefetch` a vykreslí (`miss`, každý 1,5–1,9 s); kliknutí na
  „Další“ pak trvá 0,3 s (dokument `hit`, 70 ms) místo ~1,2 s. Ostatní servery potřebují
  nové XARy (nenasazeno).

## 2026-12-13 – Ověřena cena šablonového systému Jinks

- **Požadavek:** ověřit ve zdrojích Jinks tvrzení, že šablonový systém zabere 0,7–1 s
  každé stránky (kód profilů, ne náš), např. měřením šablon od minimální po nejsložitější.
- **Co:** přečten `content/templates.xqm` z `jinks-templates` (lokální repozitář, shodný
  s nainstalovaným, 1.4.2) a změřeny fáze `tmpl:process` (parsování, generování, eval) na
  syntetických i skutečných šablonách se skutečným kontextem (dočasný dotaz v `modules/`
  na 8091, poté smazán). Kód beze změny.
- **Výsledek:** tvrzení platí pro ~0,7 s, ne 1 s: samotný layout 0,63 s, seznam
  `people.html` 0,74 s, na stránce hesla ~0,7 s šablonový systém plus ~0,47 s vlastní kód
  (který dřívější údaj započítal). Šablonový systém nic necachuje; bloky z `use` stojí
  ~57 ms na stránku. Dokumentace: `docs/gotchas.md` (nová položka), `docs/development.md`
  (opravené údaje), opravený naměřený údaj v záznamu níže.

## 2026-12-13 – Range index `@key` / `@ref`: rychlejší stránky hesel

- **Požadavek:** přechod na předchozí / následující heslo je pomalý; změřit a najít příčinu
  (úryvky výskytů?); pak použít new range index pro `@key` a `@ref`.
- **Změřeno** (heslo s jedním výskytem, 1,6 s): šablonový systém Jinks ~0,7 s na každé
  stránce (původně uvedeno 0,7–1 s, opraveno výše); hledání výskytů v `balbin.odd` 3 × 150 ms
  (`//text//*[@key = $id or @ref = $id]`, bez indexu); sousedé 0,2 s; úryvky ~8 ms na
  výskyt.
- **Co:** `collection.xconf` datového balíčku: `<create qname="@key"/>`,
  `<create qname="@ref"/>` (`xs:string`) v `range`. `balbin.odd`: hledání (počet
  a dokumenty ve čtyřech sekvencích rejstříků, výskyty v modelu `TEI`) jako sjednocení
  `//text//*[@key = $id] | //text//*[@ref = $id]`, protože `or` index nevyužije.
  Dokumentace: `docs/development.md`, `docs/gotchas.md`.
- **Ověřeno** (8091, index nahrán, datový balíček reindexován, ODD zkompilováno): transformace
  hesla 471 → 60 ms (1 výskyt), 670 → 300 ms (25); stránka 1,6 → 1,1 s a 1,56 → 1,2 s;
  výstup stránek stejně velký jako předtím; text a tisk 200. Jiné servery potřebují nový
  XAR datového balíčku (nenasazeno).

## 2026-12-13 – Text do bloku; lupa a předchozí / následující heslo na stránkách rejstříků

- **Požadavek:** hlavní text (v `#view`: nadpisy, odstavce, ne seznamy) zarovnat do bloku,
  marginálie doleva; lupa na seznamech rejstříků a stránkách hesel; tlačítka pro
  předchozí a následující heslo (jako listování textem), s otázkou, jak velký zásah do
  kódu generujícího stránku hesla to vyžaduje.
- **Co:**
  - `resources/odd/balbin.css`: `.tei-p`, `.tei-head` do bloku s `hyphens: auto`;
    `ul`, `ol`, `.tei-list` a `.margin-note` doleva.
  - `templates/balbin-blocks.html` (blok `toolbar`): na stránkách hesel odkazy
    „Předchozí“ / „Další“ (`bm:neighbours`), na seznamech a stránkách hesel `pb-zoom`
    zvětšit a zmenšit. `pb-zoom` nastavuje globální `--pb-zoom-factor`, který nyní
    `resources/css/balbin.css` uplatňuje na seznam a heslo (velikosti uvnitř z rem na em).
  - `modules/balbin-api.xql`: `$bm:REGISTERS`, `bm:neighbours`, `bm:display-name`;
    `bm:name` veřejná. `modules/register-list.xqm`: `rl:neighbours` (stejné pořadí jako
    `rl:list`). `config.json`: `balbin-api.xql` registrován v `templating.modules`.
  - `resources/scripts/balbin.js`: šipky vlevo/vpravo otevřou předchozí/následující heslo.
  - Odpověď na otázku: šablony stránek hesel ani API, které je generuje
    (`rview:detail-html`, `person.html`, `place.html` profilu), se nemění; stačí vlastní
    blok, jedna funkce a registrace jednoho šablonového modulu.
- **Ověřeno** (8091, `jinks update --sync`, ODD zkompilováno, headless Edge): pořadí sousedů
  odpovídá `api/people?category=N`; první místo bez „Předchozí“, poslední organizace bez
  „Další“; tlačítka a lupa na všech čtyřech seznamech a stránkách hesel, ne u textu;
  `bm:neighbours` 0,19 s u osob; text do bloku, marginálie doleva.

## 2026-12-13 – 404 souborů i18n v konzoli

- **Požadavek:** konzole hlásila 404 u `people/resources/i18n/landing-page/en.json`,
  `…/common/en.json` a na CDN `…/pb-components@3.6.8/i18n/landing-page/en.json` (také
  `cs.json`).
- **Příčina:** pb-page načítá každý jmenný prostor z `locale-fallback-ns` lokálně, potom
  z CDN. Profil `landing-page` deklaruje svůj jmenný prostor bez souborů (ani lokálně, ani
  na CDN); `common` není v XAR sestaveném prostým `ant` (kopíruje ho z `node_modules` jen
  `xar-local`).
- **Co:** prázdné `resources/i18n/landing-page/cs.json` a `en.json` v aplikaci (vlastní
  soubory), nahrané do instance na 8091. `common` ponecháno: po lokální 404 přijde kopie
  z CDN, která funguje. Dokumentace: `docs/gotchas.md`.
- **Ověřeno:** `people/resources/i18n/landing-page/{cs,en}.json` vracejí 200.

## 2026-12-13 – Varianty jména na stránce hesla jako seznam s odrážkami

- **Požadavek:** varianty jména na stránce entity jako seznam s odrážkami, podobně jako
  odkazy.
- **Co:** `balbin.odd`: model `listItem` pro `persName`, `placeName`, `orgName` s
  `@type='variant'` v režimu `register-details` (jinde inline jako dřív), pole je obalí do
  `<ul class="variants">` (čtyři stránky rejstříků); `resources/css/balbin.css`: seznam ve
  stylu `ul.links`, zrušeno „; “ před každou variantou z `registers-theme.css` (profil),
  velikost a barva pole místo menšího šedého `.variants` z `resources/odd/balbin.css`.
  Dokumentace: `docs/development.md`.
- **Ověřeno** (8091, ODD zkompilováno, headless Edge): osoba Q3340181, organizace Q970834 a
  rod Q94531081 ukazují varianty jako odrážky bez oddělovačů; stránky 200.

## 2026-12-13 – Jména v rejstřících podle header: data instance, popis, drobečková navigace

- **Požadavek:** zobrazení jmen podle `*[@type='header']` a odkazy (`ptr`) jako odrážky
  zdánlivě nefungovaly (`people?category=N`, `people/wikidata-Q3340181`).
- **Příčina:** rejstříky ve vývojové instanci byly starší kopie bez `@type='header'`; ODD,
  index i CSS byly v pořádku (`ul.links` tam byl).
- **Co:** rejstříky znovu nahrány (`upload-data.ps1 -Part registers`). S novými daty se
  ukázalo a opravilo: popis bral `note` bez typu z NKČR-AUT s `p` uvnitř `p` šablony, nyní
  nejdřív `note[@type='bio']` a odstavce rozbalené (`balbin.odd`, čtyři stránky rejstříků);
  drobečková navigace ukazovala `main`: vlastní šablony `noble-house.html`,
  `organization.html` berou nejdřív `header`, u osob a míst (šablony profilu) zkopíruje
  nadpis `resources/scripts/balbin.js`. Dokumentace: `docs/development.md`,
  `docs/gotchas.md`.
- **Ověřeno** (8091, ODD zkompilováno): Q3340181 pod C (sort „Causini, Nicolaus“), zobrazen
  jako „Caussin, Nicolas“ v seznamu, nadpisu i drobečkové navigaci; odkazy jako odrážky,
  popis jediný `p` (snímky z headless Edge: osoba, seznam C, místo Q999916); drobečková
  navigace rodu Q94531081 a organizace Q970834 se jménem z header; seznamy rejstříků 200.
- **Neověřeno:** prohlížeč uživatele (starý `balbin.js` v cache vyžaduje obnovení).

## 2026-12-13 – build-edition: všechny aktivní rozsahy na web, i texty bez klíčů

- **Požadavek:** skript má zpracovat všechny texty, jejichž rozsah v `conversion.xml` edice
  nemá `active="false"`, a dostat na web i texty bez klíčů.
- **Co:** `scripts/build-edition.ps1` / `.sh`: `convert` bez `-Range` zkonvertuje všechny
  aktivní rozsahy, jejichž DOCX existují (výchozí chování `conversion.*`; dříve jen 00-19);
  `collect` zkopíruje jeden text na aktivní rozsah: `<výsledek přenosu>.full.xml` s klíči,
  míří-li na TEI rozsahu některý `bne:transfer`, jinak TEI konverze bez klíčů
  z `text/output/tei/` (chybí-li: přeskočí se s varováním). Dokumentace:
  `docs/data-workflow.md`, `scripts/README.md`, `docs/gotchas.md`.
- **Proč:** Kniha II (části I–IV) a Animadversiones jsou zkonvertované, ale nemají anotaci;
  zůstávaly v edici.
- **Ověřeno:** dry run obou verzí na skutečných repozitářích (00-19 s klíči, Kniha II
  a Animadversiones bez klíčů); běhy se zástupnými skripty (chybějící TEI rozsahu = varování,
  chybějící text s klíči = chyba). Oba texty připravené přes `prepare-data.xsl` a nahrané do
  vývojové instance (:8091): stránkový i kapitolový pohled, obsah a tisk HTTP 200; panel
  faksimile nefunguje (manifest 404, `docs/gotchas.md`). `_data` nenahrazeno.

## 2026-12-13 – Postup zpracování dat od DOCX k webové aplikaci; skript jedním krokem

- **Požadavek:** podrobný návod, na základě postupů repozitářů `balbin-miscellanea-edition`,
  `balbin-miscellanea-family-tree` a tohoto, jak ze zdrojových DOCX s překladem a pomocných dat
  (OpenRefine, autoritní databáze) vytvořit podklady webové aplikace, nasaditelné jako
  instalační balíčky nebo nahráním dat; pokud možno skript, který vše provede jedním krokem.
- **Co:** `docs/data-workflow.md` (+ `.cz.md`): repozitáře, tok dat, předpoklady, kroky 0–10
  (DOCX, konverze, kontrola, anotace, klíče, rejstříky a autority, rodokmeny, `_data`,
  nasazení A/B, kontroly), úskalí. Nové `scripts/build-edition.ps1` / `build-edition.sh`: fáze
  `convert`, `check`, `keys`, `registers`, `family-tree` (volitelná), `collect` (kopie do
  `_data` se zálohou v `build/data-backup/`), potom `-Deploy none | upload | package`; volby
  cíl, rozsah, DOCX, offline, force, repozitáře, dry run. `CLAUDE.md` (příkazy; pravidlo
  o `_data`: nahrazuje se jako celek dodávkou, ručně se neopravuje), `scripts/README.md`,
  `docs/development.md`, `docs/gotchas.md`.
- **Proč:** postup byl rozložený do tří repozitářů a jejich README; pořadí (authorities po
  convert, embed po authorities) a kopírování do `_data` byly ruční.
- **Ověřeno:** nápověda, chybné argumenty, dry run všech fází a nasazení (obě verze); skutečné
  běhy proti zástupným skriptům edice ve scratchpadu (varování u kódu 1 kontroly, zastavení po
  neúspěšné fázi, odmítnutí poškozeného XML, záloha); fáze `check` proti skutečné edici
  (52 rozdílů hlášeno jako varování). **Nespuštěno:** konverze, klíče, rejstříky, rodokmeny
  a nasazení na skutečných datech (dlouhé běhy s přístupem k síti; `_data` nenahrazeno).

## 2026-12-13 – Skript instalující oba balíčky přes xst

- **Požadavek:** instalační skript, který sestaví obě vygenerované aplikace a nainstaluje
  je přes `xst`: nejdřív XAR datového balíčku, potom XAR aplikace, oba z `apps/*/build/`;
  lokální nebo produkční instance podle profilu `.env`.
- **Co:** nové `scripts/install-packages.ps1` / `install-packages.sh`: `ant` v každém
  balíčku, pak `xst package install local-files` (nejdřív datový balíček); volby cíl /
  env soubor, část (`all`, `data`, `app`), bez sestavení, force (znovu nainstalovat
  stejnou verzi), dry run; odmítne datový balíček bez dat; proměnné shellu `EXISTDB_*`
  pro xst odstraněné. `.env.example` uvádí, že je potřeba DBA. Dokumentace: `CLAUDE.md`,
  `docs/development.md` (oddíl Instalace balíčků přes xst), `docs/gotchas.md` (xst `-v`,
  přeskočení s kódem 0). Vyzkoušeno na vývojové instanci (:8091): přeskočení bez force,
  přeinstalace s force, všechny stránky aplikace OK.
- **Proč:** instalace dvou XAR na server byla ruční; pořadí (nejdřív datový balíček)
  a připojení (stejné env soubory jako `upload-data`) jsou teď dané jedním příkazem.

## 2026-12-13 – Aplikace rozdělena na webovou aplikaci a datový balíček

- **Požadavek:** rozdělit aplikaci na data (ukládání textu a rejstříků, indexace; profil
  Jinks `data-package`) a zobrazení dat (současná aplikace); oba balíčky se nahrají na
  stejný server.
- **Co:**
  - nový balíček `apps/balbin-miscellanea-data` (`config.json` rozšiřující `data-package`,
    abbrev `balbin-miscellanea-data`, verze 0.1.0, indexace JATS a DocBook vypnutá); vlastní
    `build.xml` (profil žádný nemá); `collection.xconf` a `index.xql` s vlastní konfigurací
    indexu přesunutou z aplikace (pole a faseta `initial`, `personGrp`, `org`;
    `idx:register-initial`, `idx:initial`); data v `data/` (kopie, mimo git);
  - aplikace: `config.json` `defaults.data` = `/db/apps/balbin-miscellanea-data/data`;
    `collection.xconf` a `index.xql` vráceny do vygenerované podoby; kopie dat
    v `apps/balbin-miscellanea/data/` odstraněny (`data/landing/` zůstává); komentáře
    `modules/register-list.xqm` a `modules/balbin-api.xql` odkazují na datový balíček;
  - `scripts/generate.*`: data jdou do datového balíčku (`Copy-Data` / `copy_data`),
    dokument úvodní stránky se kopíruje tamtéž (`Copy-Landing` / `copy_landing` v `lib.*`);
    vytvoření/sestavení/instalace/aktualizace/synchronizace po balíčcích (`Update-Package` /
    `update_package`), datový balíček první; logy `build/<balíček>-create.log`,
    `-update.log`;
  - `scripts/upload-data.*`: cíl `DATA_COLLECTION` (výchozí
    `/db/apps/balbin-miscellanea-data/data`; text tam, rejstříky do `registers/`); soubor
    env s `APP_COLLECTION` skript odmítne (kód 2); `.env.example`, `.env.local`,
    `.env.production` upraveny;
  - `.gitignore`: kopie v `apps/balbin-miscellanea-data/data/`.
  - Dokumentace: `CLAUDE.md`, `docs/development.md` (oddíl Dva balíčky), `docs/gotchas.md`
    (oddíl Datový balíček; `/data` v ODD; hashe XML).
- **Proč:** data (text, rejstříky, index) lze instalovat a aktualizovat nezávisle na
  zobrazení; nová verze aplikace už data nenese ani nenahrazuje.
- **Ověřeno:** `generate.ps1 -Keep -PrintPdf` s Jinks `f81bc1b8`: oba balíčky vytvořeny
  a nainstalovány, všechny kontroly stránek 200, žádné ERROR v `exist.log`, PDF
  testovacího dokumentu (18 stran, jen Libertinus Serif); aplikace už nehlásí konflikty
  u `collection.xconf`/`index.xql`, datový balíček je hlásí u svých vlastních verzí;
  `data` aplikace obsahuje jen `landing/`, datový balíček text, `registers/`, `landing/`
  (vlastník `tei`, `rw-rw-r--`); písmena seznamu osob A … C, Č … H, Ch … Ř … Ž; úvodní
  stránka ukazuje svůj obsah; manifest IIIF odpovídá. `upload-data.ps1 -Part registers`
  do lokální instance (do datového balíčku; seznamy poté odpovídají),
  `upload-data.sh --part text --dry-run`, odmítnutí `APP_COLLECTION` (obě verze, kód 2),
  nápověda obou verzí `generate`. Odinstalace datového balíčku odstraní jeho data (test se
  zkušebním dokumentem). `KEEP=1 sh scripts/generate.sh` od začátku do konce: stejný
  výsledek (kód 0).
- **Neověřeno:** instalace na jiný server než vývojovou instanci (neprovedeno, pravidlo
  uživatele).

## 2026-12-13 – Jména v rejstřících: zobrazuje se header, písmena podle sort; odkazy jako odrážkový seznam

- **Požadavek:** počáteční písmeno se indexuje podle `persName[@type='sort']` (popř.
  `orgName`, `placeName`), zobrazuje se první `*[@type='header']` (má-li jich heslo více), a to
  v seznamu rejstříkových hesel i v detailu entity; odkazy na cizí autority (`ptr`) mají
  podobu odrážkového seznamu.
- **Co:** `resources/odd/balbin.odd`: zobrazované jméno je `head((…[@type='header'],
  …[@type='main'], …))` v režimu `register-overview` (seznamy; dříve podoba `sort`), v nadpisu
  stránky hesla, v bočním panelu Rejstřík, v bublinách, v EPUB a v tiskovém rejstříku (ten se
  nyní řadí podle `@type='sort'`); `index.xql` (`idx:register-initial`) a
  `modules/balbin-api.xql` (`bm:name`, pořadí v seznamech): `sort`, pak `header`, pak `main`,
  pak první jméno (písmeno se už bralo ze `sort`); `resources/css/balbin.css`:
  `.entity-field ul.links` je odrážkový seznam místo řádku odkazů. Dokumentace:
  `docs/development.md`.
- **Proč:** seznam ukazoval řadicí podobu jména (např. převrácenou), stránka podobu `main`;
  editoři označují zobrazovanou podobu `@type='header'`.
- **Ověřeno:** vývojová instance (8091), ODD nahráno a přeloženo: s dvěma dočasně přidanými
  `persName[@type='header']` u `wikidata-Q1001345` ukazuje seznam (`api/people?category=M`)
  i stránka hesla první z nich a heslo zůstává pod M; bez `header` se ukazuje `main`; odkazy
  jsou `<ul class="links">` s odrážkami; stránky hesel, seznamy míst, rodů, organizací a náhled
  tisku odpovídají 200.
- **Neověřeno:** vzhled v prohlížeči; data v `_data` (29. 11. 2026) zatím `@type='header'`
  nemají; reindexace neproběhla (pro současná data se písmena nemění, každé heslo se jménem
  má `sort`).

## 2026-12-13 – Nahrávání textu a rejstříků přes xst

- **Požadavek:** které lokální rejstříkové soubory se nahrávají do webové aplikace;
  připravit příkazy `xst` pro nahrání textu a rejstříkových položek do aplikace, lokální
  testovací instance (localhost:8091) a produkce vyřešené soubory `.env`.
- **Co:** `scripts/upload-data.ps1` / `upload-data.sh`: připravené kopie `_data`
  (`prepare-data.xsl`, `Copy-Data` / `copy_data` z `lib.*`) do `build/upload/<cíl>`,
  `xst upload` textu (`data`, bez `*.test.xml`, pokud se nežádá) a/nebo čtyř souborů
  rejstříků (`data/registers`), výpis obou kolekcí; připojení z `.env.<cíl>` (šablona
  `.env.example`, `.env.local`, `.env.production` se zástupnými hodnotami);
  `.gitignore`: `.env`, `.env.*` kromě šablony. Dokumentace: `docs/development.md` (oddíl
  Nahrání dat), `docs/gotchas.md` (příčina nezdařeného `xst upload` jednoho souboru,
  soubory env a xst, převod cest v Git Bash), `CLAUDE.md`.
- **Proč:** vyměnit data v běžící aplikaci bez přegenerování; kopie musí být stejné jako
  u `generate`, připojení mimo git.
- **Ověřeno:** nahrání všech částí do vývojové instance (8091) z PowerShellu i Git Bash,
  dokumenty nahrazeny (vlastník `tei` a oprávnění zachovány), text, stránky rejstříků
  a `api/organizations` odpovídají 200; `EXISTDB_SERVER` nastavená v shellu se ignoruje
  a potom obnoví; nápověda, neznámý argument, chybějící soubor env a zástupné hodnoty
  `.env.production` (kód 2), suché běhy.
- **Neověřeno:** nahrání do produkce (server nezadán; Claude ho nikdy nespouští).

## 2026-12-09 – Rejstříkový panel strany uvnitř jednoho odstavce

- **Požadavek:** po kliknutí na úryvek (např. `…?root=1.5.2.20.23.16.105&view=page&entity=wikidata-Q46082`)
  ukazovala záložka rejstříku text strany místo entit na ní.
- **Co:** `resources/odd/balbin.odd`: nový `elementSpec ident="p" mode="change"` (modely
  z `teipublisher.odd` zopakovány) s modelem rejstříku z `div` pro fragment s kořenem
  v odstavci; ostatní odstavce se v režimu `register` vynechají.
- **Proč:** nezpůsobil to odkaz: strana 118 leží celá uvnitř jednoho odstavce, její
  fragment má kořen `p` a model rejstříku měly jen `div` a `TEI` (stejně při běžném
  zobrazení strany).
- **Ověřeno:** všech 119 stran úplného textu a 13 testovacího vrací seznamy (`api/parts`,
  režim `register`); strana 118 v prohlížeči: „Osoby (32)“ …; zobrazení po kapitolách beze
  změny.

## 2026-12-09 – Stránky hesel: jedno uspořádání, výskyty jako úryvky, zvýraznění v textu

- **Požadavek:** stránky entit (např. `organizations/wikidata-Q46082`,
  `places/wikidata-Q2324192`, `noble-houses/wikidata-Q10712308`,
  `people/wikidata-Q349814`) mají obsahovat údaje ve stejném uspořádání a se stejným
  formátováním (odsazením); měla by stačit úprava ODD. Odkazuje-li entita na vyhledání
  v dokumentech, zobrazit výsledky s úryvky textu, kde se entita vyskytuje, u každého
  odkaz na jeho stranu; strana entitu zvýrazní.
- **Co:**
  - `resources/odd/balbin.odd`: jedna sekvence modelů stránky hesla (režim
    `register-details`) v `person`, `personGrp`, `place`, `org`: název, popis, pole
    s popiskem (varianty jména, narození, úmrtí, souřadnice, poznámka, literatura,
    autority, odkazy), oddíl „Výskyty v textu (n)“; `person`, `place`, `ptr` jako kopie
    z `teipublisher.odd` s `mode="change"` (ostatní modely zachovány); počet „Zmínky
    v textu“ u rodů a organizací a odkaz „Dokumenty (n)“ na stránku procházení nahrazeny
    úryvky: model `TEI` (výskyty po dokumentech) a `persName`, `placeName`, `orgName`
    (úryvek odstavce, odkaz na stranu s `entity=<klíč>` a `xml:id` výskytu jako hash);
    výskyty v textu dostanou `xml:id` jako `id` a třídu `entity-highlight` pro parametr
    ODD `entity`;
  - `resources/odd/balbin.css`: styl `.entity-highlight`;
  - `resources/css/balbin.css`: mřížka popisku a hodnoty, úryvky, umístění
    `section.organization`;
  - `resources/scripts/balbin.js`: zvýraznění v prvním fragmentu vykresleném serverem;
  - `resources/i18n/balbin/{cs,en}.json`: `balbin.entity.*`; `balbin.mentions` odstraněn.
- **Proč:** každý rejstřík měl vlastní modely (osoby a místa z profilu registers, rody
  a organizace z `balbin.odd`) s různými poli, odkazy s položkami seznamu i bez nich,
  prázdným narozením a úmrtím osob a stránkou organizace bez odsazení ostatních; stránka
  procházení s fasetou ukazovala jen seznam dokumentů, ne místa výskytu.
- **Ověřeno** (instance 8091, nahrání a `fix-odds`, headless Edge): čtyři stránky ve
  stejném uspořádání; Praha (99 výskytů) asi 2 s; úryvek otevře stranu 57 odrolovanou na
  „Adam z Hradce“, zvýrazněné; vyskakovací okna v textu, seznamy rejstříků a stránka
  textu beze změny.

## 2026-12-08 – Písmena seznamů rejstříků z dat; rychlejší seznamy

- **Požadavek:** seznamy rejstříků (`…/people`, `…/noble-houses`, …) nabízely jen písmena
  A–Z (chybí Ř, Ch …); generovat písmena z dat, např. jako fasetu počátečních písmen,
  s „all“ a jeho překlady; stránka osob se načítala pomalu; obecně použitelné řešení.
- **Co:**
  - `index.xql`: `idx:register-initial` a `idx:initial`: počáteční písmeno podle kolace
    jazyka (kontrakce jako Ch, písmena s diakritikou, má-li je abeceda, Á pod A; úvodní
    interpunkce se přeskakuje, číslice jako `0-9`);
  - `collection.xconf`: pole a faseta `initial` (`'cs'`) u `tei:person`, `tei:place`,
    `tei:personGrp`, `tei:org`;
  - nový `modules/register-list.xqm` (`rl:list`): seznam pro `pb-split-list` z libovolného
    rejstříku: písmena z fasety (jen písmena se záznamy, seřazená kolací), kategorie `all`
    na konci s popiskem `<pb-i18n key="balbin.split-list-all">` („vše“, „all“;
    `resources/i18n/balbin/*.json`), záznamy řazené kolací, všechny záznamy písmene
    převedené pomocí ODD jedním voláním; prázdná nebo neznámá kategorie dává první
    písmeno;
  - `modules/balbin-api.xql`, `balbin-api.json`: rody a organizace používají `rl:list`;
    nové `/api/people` a `/api/places` nahrazují seznamy profilu registers;
    `bm:categories`, `bm:sort-key` a `$bm:LETTERS` odstraněny.
- **Proč:** písmena české abecedy z dat, žádný pevný seznam; pomalost způsobovalo volání
  ODD pro každý záznam (30–100 ms, `docs/gotchas.md`) a profil, který pro prázdnou
  kategorii vracel všech 1827 osob.
- **Ověřeno** (instance 8091, nahrání, přeindexování rejstříků): `api/people` písmeno A
  0,59 s (dříve 9,8 s; 73 s pro prázdnou kategorii), J (492 záznamů) 1,2 s, `all` (1827)
  4,7 s, s popisy 13 s; rody, místa, organizace pod 0,1 s; písmena … C Č … H Ch … R Ř S Š
  … Z Ž; hledání s písmenem bez výsledků ukáže první písmeno. Headless Edge: stránka
  `…/people` ukazuje písmena a „vše“. `generate.ps1 -Keep` (čistá instance, Jinks
  `f81bc1b8`): všechny kontroly OK, faseta naplněná při instalaci (všechny čtyři
  rejstříky s Č, Ch, Ř, Š, Ž; `api/people` 0,74 s); `jinks update` hlásí konflikt
  u `index.xql` a `collection.xconf` (vlastní verze zachovány, jako
  `modules/navigation-tei.xql`).

## 2026-12-07 – Libertinus Serif v tisku (paged.js)

- **Požadavek:** použít písmo i pro Paged CSS (tisk).
- **Co** (`resources/odd/balbin.css`, které tiskové HTML linkuje jako
  `transform/balbin.css`): `@font-face` šesti řezů z `resources/fonts/libertinus/`;
  `--balbin-print-font` = `"Libertinus Serif", Georgia, "Times New Roman", serif` (dříve
  na prvním místě Linux Libertine, brané z písem nainstalovaných v počítači); nadpisy
  tisku (`h1`–`h6`, bezpatkové z `print.css` motivu) ve stejném písmu.
- **Proč:** tisk už nezávisí na písmech počítače, který ho vysází; web i tisk používají
  stejné přibalené písmo pod OFL.
- **Ověřeno** (instance 8091, upload, `fix-odds`): v headless Edge (tiskové HTML
  s paged.js, 18 stran testovacího dokumentu) používají text, kurzíva, titul, nadpisy
  kapitol, poznámky pod čarou, marginálie a hesla rejstříků Libertinus Serif jako webové
  písmo (DevTools `CSS.getPlatformFontsForNode`: custom font), všech šest souborů se
  načte s 200; `print-pdf.ps1`: PDF vkládá jen LibertinusSerif-Regular, -Italic
  a -Semibold. Náhled tisku v aplikaci v prohlížeči neověřen (načítá stejné tiskové
  HTML).

## 2026-12-07 – Patkové písmo textu, poznámek a rejstříků

- **Požadavek:** nastavit pro zobrazení textu, poznámkového aparátu a rejstříků vhodné
  patkové písmo s licencí SIL Open Font License (OFL), které by bylo možné v případě
  potřeby sdílet v rámci aplikace.
- **Co:**
  - `resources/fonts/libertinus/`: Libertinus Serif 7.051 (Regular, Italic, Semibold,
    SemiboldItalic, Bold, BoldItalic jako WOFF2, 1,2 MB) s `OFL.txt`, z oficiálního
    vydání (github.com/alerque/libertinus, `Libertinus-7.051.zip`, `static/WOFF2`);
  - `config.json`: `theme.fonts.content.family` = `'Libertinus Serif', Georgia, serif`
    (`--jinks-content-font-family`: text v `pb-view`, poznámky, obsah, rejstříkový
    panel);
  - `resources/css/balbin.css`: `@font-face` šesti řezů; stránky rejstříků (seznamy
    a detail hesla včetně nadpisů) v písmu textu; filtrovací formulář, menu a lišta
    zůstávají v Albert Sans;
  - `resources/odd/balbin.css`: nadpisy uvnitř `pb-view` (kapitoly, rejstříkový panel)
    v písmu textu.
- **Proč:** Libertinus Serif (pokračování Linux Libertine) pokrývá češtinu i latinu
  s diakritikou, má kurzívu, kapitálky a skákavé číslice, je pod OFL 1.1 a je už uveden
  pro tisk (`--balbin-print-font`); hostováno v aplikaci, bez externí služby.
- **Ověřeno** (instance 8091, `generate.ps1 -Keep` bez chyb, pak upload obou CSS
  a `fix-odds`): v headless Edge je vypočtené písmo veškerého textu v `pb-view` (text,
  nadpis kapitoly, poznámky, marginálie, rejstříkový panel), seznamu osob a detailu osoby
  a rodu Libertinus Serif; načítají se řezy 400, 400 kurzíva, 600 a 700
  (`document.fonts`). Tisk (paged.js) tato položka neměnila (viz položku výše).
- **Použitý commit Jinks:** `f81bc1b8f298fb55c5b5c975e0fa3b30dc510a89`.

## 2026-12-07 – Rejstříkový panel sleduje text od prvního načtení

- **Požadavek:** strana otevřená z URL (např. strana 8) ukazovala v panelu rejstříků titul
  knihy a prázdné seznamy; po listování tam a zpět byly seznamy naplněné, ale špatně
  (hesla jiné strany).
- **Co:**
  - `resources/scripts/balbin.js`: `pb-view` rejstříkového panelu dostane `on-update` a
    jeho vlastní `navigate` je vypnuté: načte se po každém `pb-update` textu se stejným
    `id` a kořenem;
  - `resources/odd/balbin.odd`: v režimu `register` se vynechává `head` (nadpis knihy v
    `body`).
- **Proč:** rejstříkový `pb-view` má `disable-history` (profil `registers`): nevšímal si
  `id` z URL, načetl stranu 1 a listoval od ní, nezávisle na textu. Titul pocházel z
  `body/head` strany 1.
- **Ověřeno** (instance 8091): nahrání 201, `fix-odds` 200; rejstřík strany 1 je bez
  nadpisu, strana 8 má 7 osob a 1 rod (z toho „Ludmily“, `balbin-person-ludmily-2`,
  samostatné heslo v datech); `node --check`. V prohlížeči neověřeno.

## 2026-12-07 – Sbalitelné seznamy rejstříkového panelu

- **Požadavek:** rejstříky ke stránce či kapitole mají být sbalitelné; sbalené ukazují
  název rejstříku a počet položek, např. „Osoby (12)“, rozbalené položky jako dosud;
  přepínač v záhlaví panelu Rejstříky určuje, zda jsou seznamy při přechodu mezi
  stránkami či kapitolami rozbalené, nebo sbalené.
- **Co:**
  - `resources/odd/balbin.odd` (modely `register` prvků `div` a `TEI`): každý rejstřík je
    `details.register-list` (vykreslený rozbalený) se `summary` z názvu a počtu hesel
    (nové parametry `people-count`, `houses-count`, `places-count`, `orgs-count`) místo
    `h3`;
  - `resources/odd/balbin.css`: souhrn vypadá jako dřívější nadpis, počet normálním
    řezem;
  - `resources/scripts/balbin.js`: zaškrtávátko „Rozbalené seznamy“ v záhlaví
    rejstříkového panelu (nad jeho `pb-view`); při `pb-update` rejstříkového zobrazení
    podle něj seznamy rozbalí, nebo sbalí, jeho přepnutí platí hned pro zobrazené
    seznamy; ukládá se do `localStorage`, výchozí rozbalené;
  - `resources/css/balbin.css`: styly přepínače; `resources/i18n/balbin/{cs,en}.json`:
    klíč `balbin.registers-open`.
- **Proč:** strany a kapitoly s mnoha hesly dělaly panel dlouhým; sbalené seznamy s
  počty dávají přehled a přepínač drží zvolený stav při listování.
- **Ověřeno** (instance 8091): nahrání 201, `fix-odds` 200; `api/parts/…/json` s
  `user.mode=register`: strana 3 „People (3)“, strana 6 „People (6)“, kapitola
  138 + 1 + 7 hesel = 146 `li` jako dříve; `node --check` u `balbin.js`. V prohlížeči
  neověřeno (Claude in Chrome není k dispozici).

## 2026-12-07 – Jeden seznam rejstříku na stranu v zobrazení po stranách

- **Požadavek:** na některých stranách (např. strany 3 a 6 Decas II, liber I) ukazovala
  záložka rejstříků v zobrazení po stranách seznamy osob, rodů, míst a organizací
  dvakrát; jiné strany (strana 4) měly jeden.
- **Co:** `resources/odd/balbin.odd`, `elementSpec` prvku `div`: nový model před modelem
  rejstříku vynechá v režimu `register` panel pro každý `div` fragmentu strany kromě
  prvního (`(root(.)/descendant-or-self::div)[1]`); zobrazení po kapitolách (kořen je
  uzel dokumentu) se nemění.
- **Proč:** strana, na které jedna kapitola končí a další začíná, se vyřízne s kořenem
  `body`; model `div` pak běžel pro každou kapitolu strany a pokaždé vypsal odkazy celé
  strany.
- **Ověřeno** (instance 8091): nahrání 201, `fix-odds` 200; `api/parts/…/json` s
  `user.mode=register`: strany 3, 4, 6 po jednom bloku; zobrazení čtyř kapitol po jednom
  bloku.

## 2026-12-07 – Předsazení hesel rejstříku v tisku

- **Požadavek:** hesla rejstříku předsazená: pokračovací řádek nesmí začínat vlevo od
  prvního („Bartoloměj Paprocký z Hlohol a Paprocké Vůle / 7“).
- **Co:** `resources/odd/balbin.css` (`@media print`): pravidlo `.index-entry`
  (`text-indent: -1.2em; margin-left: 1.2em`) má nyní selektory
  `.print-edition p.index-entry, p.index-entry`.
- **Proč:** předsazení už existovalo, ale nikdy nezabralo: `.print-edition p`
  (`text-indent: 1.2em`, specificita 0,1,1) přebilo `.index-entry` (0,1,0), takže první
  řádek byl odsazený a pokračovací řádek stál vlevo od něj.
- **Ověřeno** (instance 8091): nahrání 201, `fix-odds` 200, `print-pdf.ps1`: první řádky
  hesel začínají u okraje sloupce (zkušební dokument nemá žádné zalomené heslo);
  u kompletního textu uživatel potvrdil předsazení zalomených hesel.

## 2026-12-07 – Odstavce poznámky pod čarou v tisku na samostatných řádcích

- **Požadavek:** v tisku se odstavce víceodstavcové poznámky pod čarou spojovaly do
  jednoho (pozn. 7, 8, 9: „…11, 25 Pozn. překl. JČ: …“).
- **Co:** `resources/odd/balbin.css` (`@media print`): první `span.tei-p` poznámky zůstává
  inline (navazuje na číslo poznámky), každý další je `display: block` bez okraje
  a odsazení – selektor `.tei-p:not(:first-child)`.
- **Proč:** dřívější pravidlo `.footnote .tei-p + .tei-p` (levý okraj jako mezera) nikdy
  nezabralo: paged.js pravidla s kombinátorem `+` potichu zahazuje (`docs/gotchas.md`).
- **Ověřeno** (instance 8091): nahrání 201, `fix-odds` 200; pravidlo je po zpracování
  v paged.js v `document.styleSheets`; `print-pdf.ps1`: pozn. 7–9, 11, 13, 14 na straně 3
  mají „Pozn. překl.“ / druhé „Cit.“ na novém řádku.
- **Doplňující požadavek:** zarovnat další odstavce s textem za číslem. Visutá zarážka:
  `[data-footnote-marker]` má `list-style-position: outside` a `margin-left: 1.2em`, číslo
  tedy stojí před textem a všechny řádky i odstavce poznámky začínají u stejného okraje
  (pevné odsazení by nestačilo: „7“ je užší než „14“). Okraj, ne padding: vnější marker
  leží za hranicí rámečku a s paddingem byl oříznutý. Ověřeno v PDF testovacího dokumentu
  (str. 3) i celého dokumentu (147 stran, 283 s; čísla až 791, trojmístná se vejdou).

## 2026-12-07 – Čísla stran ve webovém zobrazení v hranatých závorkách

- **Požadavek:** `#view .pb.facs` velikostí písma textu (`* 1`) a na střed; text
  `pb-facs-link` (`pb/@n`) generovat včetně hranatých závorek.
- **Co:** `resources/odd/balbin.odd` (model `pb` s `@facs`): obsah `'[' || @n || ']'`;
  `resources/odd/balbin.css`: koeficient `font-size` 1 (dříve 0,8), `text-align: center`,
  box přes celý okraj (šířka 3,25rem, margin-left -4rem, margin-right 0,75rem), aby se
  „[123]“ ve větším písmu vešlo.
- **Ověřeno** (instance 8091): nahrání 201, `fix-odds` 200, `api/parts` vrací
  `<pb-facs-link …>[1]</pb-facs-link>`, pravidlo v `transform/balbin.css`.

## 2026-12-07 – `generate` s PDF tisku

- **Požadavek:** přidat do `generate` přepínač `-PrintPdf`.
- **Co:** `scripts/generate.ps1 -PrintPdf` (také `PRINT_PDF=1`) a `PRINT_PDF=1 sh
  scripts/generate.sh`: 6. krok po kontrole stránek a logu zavolá `scripts/print-pdf.*`
  pro testovací dokument na portu instance
  (`build/print/miscellanea-decas-ii-liber-i-00-19.test.pdf`); selhání nastaví návratový
  kód 1. Nápověda obou skriptů doplněna.
- **Proč:** tisk (paged.js) se kontroluje ve stejném běhu jako zbytek aplikace.
- **Použitý commit Jinks:** `f81bc1b8f298fb55c5b5c975e0fa3b30dc510a89` (CLI 2.6.0).
- **Ověřeno:** `generate.ps1 -Keep -PrintPdf` a `KEEP=1 PRINT_PDF=1 sh scripts/generate.sh`:
  všechny stránky 200, žádné chyby v `exist.log`, PDF testovacího dokumentu 18 stran za
  8 s, návratový kód 0 (běh asi 4 min); nápověda obou skriptů ukazuje novou volbu.

## 2026-12-07 – Skript pro PDF tisku

- **Požadavek:** přesunout pomocného klienta CDP, který tiskne výstup paged.js do PDF, do
  `scripts/`.
- **Co:** `scripts/print-pdf.mjs` (Node: URL iframe náhledu tisku sestavená z
  `context.json`, headless Edge/Chrome na volném portu DevTools, čeká, až se počet stran
  4 s nezmění, `Page.printToPDF`; návratové kódy 0/1/2), obálky `scripts/print-pdf.ps1`
  a `scripts/print-pdf.sh` s nápovědou a stejnými volbami (dokument, výstup, port,
  prohlížeč, časový limit); výchozí výstup `build/print/<dokument>.pdf`.
- **Proč:** vlastní `--print-to-pdf` prohlížeče na paged.js nečeká; tisk šlo kontrolovat jen
  ručně v prohlížeči.
- **Ověřeno:** nápověda obou verzí (`-Help`, `-?`, `--help`), neznámý argument (chyba
  PowerShellu / Bash návratový kód 2), výchozí příklad v obou verzích (18 stran za 8 s),
  nedostupný port 8093 (návratový kód 1 s hláškou), celý dokument (143 stran, paged.js
  280 s, běh 5 min 20 s; výchozí limit zvýšen z 300 na 600 s).

## 2026-12-07 – Knižní sazba tisku

- **Požadavek:** pravidla pro výstup Paged CSS podle priority (co Paged CSS neumí,
  přeskočit): zalomení stránky před `h1`; protilehlé stránky s užším vnitřním a širším
  vnějším okrajem pro marginálie; číslo stránky na vnitřním okraji; pevná mezera za
  jednopísmennými předložkami a spojkami; čísla poznámek u poznámek v horním indexu menším
  písmem; živá záhlaví: na jedné straně název publikace, na protilehlé aktuální (zkrácená)
  kapitola.
- **Co:**
  - `resources/odd/balbin.css` (`@media print`): `@page :left/:right` 50/20 mm
    (vnější/vnitřní), číslo strany v `@top-right-corner` (levé strany) /
    `@top-left-corner` (pravé strany); `h1.chapter-head { break-before: page }`; pravidla
    zlomů bez `.print-edition`; marginálie jako floaty ve vnějším okraji (strana podle
    `pagedjs_left_page` / `pagedjs_right_page`); `string-set: chapter
    attr(data-running-head)`; výpustka v živém záhlaví; `::marker` poznámek
    `font-variant-position: super`, bez tečky;
  - `resources/odd/balbin.odd`: vlastní `elementSpec head` (modely z teipublisher.odd
    zopakované) s tiskovým modelem pro nadpisy kapitol (`h1.chapter-head`,
    `data-running-head`); `data-running-head` u nadpisů oddílů rejstříku;
  - `resources/scripts/balbin-print.js`: handler paged.js `beforeParsed`, který váže
    jednopísmenná slova (k, s, v, z, o, u, a, i) k následujícímu slovu pevnou mezerou.
- **Proč:** pevnou mezeru CSS neumí; dělá ji výstup paged.js (jen tisk, před rozložením).
  Zalomení před kapitolami vůbec nefungovalo (selektor s třídou body, `docs/gotchas.md`).
- **Ověřeno** (instance 8091, PDF z headless Edge přes CDP po dokončení paged.js): 18 stran;
  kapitoly na stranách 2, 5, 7, 9; marginálie ve vnějším okraji na obou stranách; čísla
  stran ve vnitřním rohu; živá záhlaví s výpustkou; čísla poznámek v horním indexu;
  rejstřík seřazený, oddělený čárkami; 431 jednopísmenných slov svázáno, 0 nesvázáno.

## 2026-12-07 – Náhled tisku bez postranního panelu; čísla stran v rejstřících

- **Požadavek:** náhled tisku (Print CSS) zobrazoval pravý postranní panel; čísla stran
  v rejstřících nebyla oddělená čárkou, nešla za sebou (8, 9, 5, 6, 6, 7, 8) a opakovala
  se („6, 6“).
- **Co:**
  - `resources/scripts/balbin.js`: odstraní postranní panel (`.after`, `.after-top`) na
    stránce s `pb-print-preview`;
  - `resources/odd/balbin.odd` (model `text`, tisk): odkazy hesla seřazené podle strany
    originálu (`count(preceding::pb)`), oddělené textem `" "` / `", "`; nový parametr
    `script` načte `resources/scripts/balbin-print.js` na konci body;
  - `resources/scripts/balbin-print.js` (nový): handler paged.js (`afterRendered`), který
    odstraní odkazy hesla vedoucí na stejnou stranu A4 jako některý předchozí, i s jejich
    oddělovačem;
  - `resources/odd/balbin.css`: odstraněny oddělovače rejstříku přes `::before`;
    (doplněk) `.margin-note` nastavuje `text-align-last: auto`: marginálie uvnitř
    odstavce rozděleného zlomem stránky dědily poslední řádek do bloku.
- **Proč:** profily přidávají svůj panel na každou stránku s dokumentem; `group by`
  nezachovává pořadí; `::before` u odkazů v paged.js nepůsobil; strana A4 je známá až po
  rozložení (`docs/gotchas.md`).
- **Ověřeno** (instance 8091): nahrání 201, `fix-odds` 200, tiskové HTML 200 se seřazenými
  odkazy oddělenými čárkou a se značkou skriptu, skript dostupný (200). Vykreslení
  v prohlížeči kontroluje uživatel.

## 2026-12-07 – Zarovnání odstavců v tisku; testovací dokument

- **Požadavek:** vysvětlit, podle jakého pravidla jsou v tisku (Print CSS) poslední řádky
  některých odstavců zarovnané do bloku a jiných ne; všechny odstavce do bloku, poslední
  řádek vlevo, nadpisy na střed (nejdřív zadáno do bloku, opraveno uživatelem). Nahrát
  kratší testovací dokument pro tisk do aplikace.
- **Co:** `resources/odd/balbin.css` (`@media print`): značka paged.js
  `[data-align-last-split-element]` je neutralizována (`text-align-last: auto`, kromě
  poznámek pod čarou); odstavec rozdělený zlomem stránky (`p.tei-p[data-split-to]`)
  dostane `text-align-last: justify`. Nadpisy zůstávají na střed.
  `_data/text/miscellanea-decas-ii-liber-i-00-19.test.xml` připraven přes
  `scripts/prepare-data.xsl` a nahrán do `data/` běžící instance (`generate` kopíruje
  celé `_data/text`).
- **Proč:** paged.js dává zděděné `text-align-last: justify` nejhlubšímu rozdělenému prvku
  strany: při zlomu mezi odstavci `div`u kapitoly, takže všechny jeho odstavce a nadpisy
  na straně měly poslední řádek do bloku (rodokmeny rozprostřené přes šířku); při zlomu
  uvnitř jména `span`u, na kterém nepůsobí (`docs/gotchas.md`).
- **Ověřeno** (instance 8091): nahrání 201, `fix-odds`, pravidla v `transform/balbin.css`,
  tiskové HTML testovacího dokumentu 200 (1 s). Vykreslení v paged.js kontroluje
  uživatel.

## 2026-12-07 – Zobrazení po kapitolách vedle zobrazení po stranách

- **Požadavek:** kromě zobrazení jednotlivých stránek umožnit zobrazení jednotlivých
  kapitol; uživatel si způsob zobrazení vybere přepínačem.
- **Co:**
  - přepínač `pb-toggle-feature name="view"` („Celé kapitoly“ / „Whole chapters“) v
    nástrojové liště (`templates/balbin-blocks.html`, i18n `balbin.view-chapters`, CSS);
    stav v URL parametru `view` (`page`, `div`),
  - `modules/navigation-tei.xql` (editovatelný soubor base10, nyní vlastní verze):
    jednotkami zobrazení po kapitolách jsou oddíly nejvyšší úrovně
    (`$nav:division-depth`), obsah si pododdíly ponechává; zlom strany otevře kapitolu,
    která na jeho straně začíná; zobrazení po stranách přijme jako kořen oddíl,
  - `balbin.odd`: zlom strany začátku kapitoly před kapitolou, `emit-on-load` v zobrazení
    po kapitolách jen u něj; rejstříkový panel zobrazení po kapitolách omezen na kapitolu,
  - `resources/scripts/balbin.js`: rejstříkový panel sleduje přepínač,
  - `scripts/lib.{sh,ps1}`: `…full.xml?view=div` mezi kontrolovanými stránkami.
- **Proč:** standardní zobrazení po oddílech v TEI Publisheru ukazuje pododdíly jako
  samostatné jednotky a odkazy obsahu přiřazuje předchozí kapitole (žádná kapitola
  nezačíná zlomem strany); přepnutí zpět dalo celou kapitolu jako jednu stranu.
- **Použitý commit Jinks:** `f81bc1b8f298fb55c5b5c975e0fa3b30dc510a89` (CLI 2.6.0).
- **Ověřeno** (instance 8091, `generate.ps1`): všechny stránky včetně `?view=div` a
  `exist.log`; přes `api/parts`: všech 25 prvních odkazů obsahu otevře v zobrazení po
  kapitolách správnou kapitolu (pododdíly IV a X → jejich kapitola); kapitola I začíná
  značkou strany pb0001 (jediná s `emit-on-load`); zobrazení po stranách s kapitolou jako
  kořenem = strana, kde začíná, se stejnou další/předchozí; rejstříkový panel kapitoly
  IV: 146 hesel (omezeno na kapitolu); přepínač vykreslen s `default` podle URL.
- **Neověřeno:** přepínač v prohlížeči (přepínání bez nového načtení, panel a faksimile,
  které ho sledují).
- **Navazující úprava (hlášení uživatele):** v zobrazení po kapitolách najetí myší na
  číslo strany 2 střídalo faksimile mezi 1 a 2 donekonečna a listování ve faksimili z 1
  na 2 posunulo text, ale faksimile se vrátila na 1. Příčina: `pb-tify` posílá
  `pb-refresh` při každé změně strany, kapitola se znovu načetla a její první značka strany
  (`emit-on-load`) vrátila prohlížeč zpět. `resources/scripts/balbin.js` obaluje
  `_switchPage` z `pb-tify`: žádné obnovení pro strany vyžádané textem; v zobrazení po
  kapitolách posun v rámci kapitoly (`block: 'start'`), načtení jiné kapitoly s
  prohlížečem ponechaným na jeho straně. **Ověřeno** v Edge bez okna (DevTools protokol,
  instance 8091): najetí na stranu 2 → faksimile 6 (strana 2), bez nového načtení;
  listování na plátno 6 → text posunut na pb0002 nahoru, bez nového načtení; listování na
  plátno 9 → načtena kapitola II, faksimile zůstává na 9; zobrazení po stranách beze změny
  (listování posune text na další stranu).
- **Navazující úprava (hlášení uživatele):** odkazy obsahu na podkapitoly mají k nim
  posunout; před kapitolou II se ukazovalo číslo strany 3, ačkoli začíná na straně 4 (její
  zlom strany je prvním dítětem nadpisu); číslo strany uvnitř nadpisu mělo velikost
  nadpisu; čísla stran mají stát na levém okraji, marginálie zůstávají vpravo.
  - `navigation-tei.xql`: začátek oddílu podle jeho prvního textu (`nav:leading-pb`;
    začátek strany, kapitola zlomu strany),
  - `balbin.odd`: žádný zlom strany před kapitolou, která jím začíná; `emit-on-load` pro
    něj,
  - `balbin.js`: obsah žádán s `view=div` (odkazy na oddíly, podkapitoly s hashem); posun
    cíle nahoru,
  - `resources/odd/balbin.css`: čísla stran na levém okraji velikostí textu;
    `resources/css/balbin.css`: okraj 4rem, šířka `pb-view` +2rem.
  - **Ověřeno** přes `api/parts`: kapitoly I–VI začínají značkou strany, kde začíná jejich
    text (II: 4, V: 14), zobrazení po stranách podle id II → strana 4, IV.2 → strana 12;
    zobrazení po kapitolách podle zlomu strany: 3 → I, 4 → II, 13 → IV, 14/15 → V. V Edge
    bez okna: odkazy obsahu na IV.2, IV.3 posunou podkapitolu nahoru (226 px; IV.3 bez
    nového načtení), na II → kapitola II od strany 4; zobrazení po stranách: II → strana 4,
    IV.2 → strana 12; čísla stran na x 368 vlevo od textu (x 420), 15,36 px v nadpisu
    i v odstavcích, marginálie vpravo.

## 2026-12-07 – Odstup textu od levého panelu

- **Požadavek:** při zobrazeném levém panelu (obsah) byl text přilepený k panelu; návrh
  `padding-left: 2rem` pro `pb-view::part(content)`.
- **Co:** přesně to v `resources/css/balbin.css` (pro hlavní text, při všech stavech
  panelů).
- **Ověřeno:** pravidlo se servíruje (nahráno do instance); v prohlížeči nekontrolováno.

## 2026-12-07 – Zoom textu: marginálie, značky poznámek, řádkování

- **Požadavek:** při `pb-zoom` (1.0 / 1.3) se neměnila velikost textu marginálií a značky
  poznámek pod čarou byly neúměrně velké; značky mají mít i v základním nastavení menší
  písmo jako `<sup>` a bez odsazení zleva (`--pb-footnote-padding: 0 0 0 0.25em`).
- **Co a proč** (`resources/odd/balbin.css`): značka `font-size: smaller`, `padding: 0`;
  marginálie `0.7em` místo `0.8rem` (a přebita `font-size: small` z pb-view), bez šedého
  pozadí pb-view; řádkování bez druhého násobení zoomem (také rostlo dvakrát, vidět na
  snímcích). Selektory pod `#view`, protože vlastní pravidla pb-view pro tyto prvky při
  stejné specificitě vyhrávají.
- **Ověřeno** v Edge bez okna (protokol DevTools), zoom 1.0 → 1.3: text 19,2 → 25,0px,
  značka 16,0 → 20,8px (0,83 × text), marginálie 13,4 → 17,5px, řádkování 28,8 → 37,4px;
  odsazení značky 0.
- **Doplňující požadavek:** čísla poznámek v seznamu pod textem mají mít stejnou velikost jako
  značky v textu, i v tisku.
  - Web: `.fn-number` a značka mají stejnou velikost (velikost textu × zoom / 1,2). Ověřeno:
    16,0 / 16,0px při zoomu 1,0, 20,8 / 20,8px při 1,3.
  - Tisk: číslo v textu i u poznámky 8,75pt (10,5pt / 1,2), číslo v textu zvednuté běžnými
    glyfy místo glyfů horního indexu z paged.js. Čísla u poznámek byla chybná (všechny
    poznámky strany měly stejné číslo, `print.css` z base10); nově je dává počítadlo
    `footnote-marker` z paged.js. Ověřeno v náhledu tisku: 11,67 / 11,67px, poznámky 7–14
    na straně 2 souhlasí s textem.
- **Doplňující požadavek** (dvě věci viditelné v náhledu tisku): odstavce poznámky splývaly
  („…11, 25Pozn. překl.“) a poznámky byly sázeny bezpatkovým písmem motivu. Nově mezera mezi
  odstavci (`span.tei-p` v tisku, levý okraj) a patkové písmo textu (`--balbin-print-font`).
  Ověřeno v náhledu tisku.

## 2026-12-07 – Faksimile v pb-tify, interpunkce, šířka, poznámky, tisk, české menu

- **Požadavek:** vyzkoušet `pb-tify` místo `pb-facsimile`; interpunkce oddělená mezerou od
  předchozího prvku s vlastním `<span>`; text je příliš úzký, jeho šířka se má řídit
  zobrazenými a skrytými panely; odkaz zpět z poznámky pod čarou má být v bloku jejího
  posledního odstavce; přepínač exempláře do záložky faksimile
  (doplněno: raději ne, pokud to znamená přepsat celý panel); Page CSS pro tisk A4
  v podobě odborné knižní edice (poznámky pod čarou na stránce, rejstříky za textem);
  „People“ a „Places“ v menu nejsou česky; duplicitní `xml:id` v datech lze pro testování
  nahradit. Aplikaci nenasazovat na vzdálený server.
- **Co a proč:**
  - `scripts/prepare-data.xsl` (nahrazuje kopírování v `copy_data`/`Copy-Data`): odstraní
    odsazení mezi prvky – příčinu mezer před interpunkcí – a zajistí jedinečná `xml:id`;
    `_data` beze změny.
  - Faksimile: `features.iiif.viewer = pb-tify`; manifesty pro každý exemplář z dat
    (`api/manifest/{witness}/{path}`, `bm:manifest`); `pb-facs-link` s manifestem
    a `order`. Tify čte jen Presentation 2 a potřebuje manifest, ne obrazovou službu.
  - Přepínač exempláře: přesun do záložky faksimile vyžadoval přepsat celý blok `after`
    (kopie záložek `iiif` a `registers`); na žádost uživatele vráceno, přepínač zůstává
    v panelu nástrojů.
  - Doplněk: při prvním načtení hlásila faksimile „Error loading IIIF manifest: Not Found“,
    dokud nebyl vybrán exemplář: parametr URL přepínače (pořadí položky) se jmenoval
    stejně jako jeho vlastnost `witness`. Přejmenováno na `facsimile`; `balbin.odd`
    přijímá jen `ONB`/`NKP`, jinak ONB.
  - Doplněk: při prvním načtení hlásil Tify „Error loading info file for page 1: Network
    Error“: začíná plátnem 1, text plátnem 5. Manifest má nově `startCanvas` = plátno první
    strany textu.
  - Doplněk: faksimile dál náhodně selhávala (prázdná stránka nebo stejná chyba):
    `pb-tify` vytvářel Tify dvakrát. Ochrana v novém `resources/scripts/balbin.js`
    (`script.custom`). Přepínač exempláře zobrazoval klíč `balbin.witness-onb`, dokud nebyla
    vybrána jiná položka; týž skript po načtení překladů přepočítá jeho popisek.
  - Doplněk: obrázek ležel mimo viditelnou oblast až do „Reset“ (Tify startoval ve skryté
    záložce s nulovou velikostí); skript resetuje výřez, když se `pb-tify` zobrazí.
  - Doplněk: stránka změněná při skrytém panelu byla po jeho zobrazení posunutá doprava
    (reset během přechodu mřížky); výřez se resetuje znovu po ustálení velikosti.
  - Doplněk: přiblížení a poloha se mají zachovat jako při zobrazeném panelu; skript ukládá
    výřez, dokud je faksimile vidět, a po zobrazení panelu ho obnoví.
  - Doplněk, ověřeno v Edge bez okna: přiblížení a poloha se nově zachovávají mezi stránkami
    i při zobrazeném panelu (reset posunu v Tify vyprázdněn) a obnova funguje (velikost se
    bere z kontejneru řádkového `pb-tify`). Text byl při obou zobrazených bočních panelech
    široký jen 165px: vlastní okraj pro marginálie zdvojoval okraj `pb-view`; odstraněn.
  - Šířka: `theme.content.max-width` 68ch (dříve 48ch z tématu), +12ch za každý skrytý
    boční panel, okraj pro marginálie (`resources/css/balbin.css`).
  - Poznámky pod čarou: poslední odstavec inline s odkazem zpět (`resources/odd/balbin.css`).
  - Styly textu přesunuty do `resources/odd/balbin.css` (rendition ODD): `pb-view` používá
    shadow DOM, styly stránky na text nepůsobily.
  - Tisk: modely `output="print"` v `balbin.odd` (stránkování originálu, kotvy odkazů,
    rejstříky za textem) a pravidla `@page` pro A4.
  - i18n: čeština pro klíče jmenných prostorů `app` a `registers` přesunuta do jejich
    vlastních `cs.json`; i18next bral jejich angličtinu před češtinou z `balbin`.
  - Dokumentace: `CLAUDE.md`, `docs/*.md` s českými verzemi (`*.cz.md`), `.gitignore`.
- **Použitý commit Jinks:** `f81bc1b8f298fb55c5b5c975e0fa3b30dc510a89` (CLI 2.6.0).
- **Ověřeno** (instance 8091, `generate.sh` i `generate.ps1`): stránky z `APP_PAGES`
  a `exist.log`; manifesty ONB a NKP (po 128 plátnech), `pb-facs-link` s manifestem
  a `order` pro oba exempláře; žádná mezera před interpunkcí („Práżyce, který“); markup
  poznámek; tiskové HTML: jen hlavička a text, 119 značek stran, 3920 odkazů rejstříku,
  všechny s cílem; `resources/i18n/registers/cs.json` se servíruje.
- **Ověřeno uživatelem v prohlížeči:** faksimile v `pb-tify` (první načtení, listování,
  zachování přiblížení a polohy při zobrazeném panelu i po jeho skrytí a zobrazení,
  přepínání exempláře s přeloženým popiskem).
- **Neověřeno:** sazba tisku v paged.js, české menu.

## 2026-12-07 – Webová aplikace edice na Jinks

- **Požadavek:** s využitím zkušeností z projektu `kramarske-pisne` vytvořit webovou
  aplikaci na Jinks pro edici Balbínových *Miscellanea*: vstup `_data/text/…full.xml`
  a rejstříky v `_data/entities/`; český překlad paralelně s faksimilí přes IIIF (webové
  komponenty TEI Publisheru); podrobnosti o entitách v textu (`persName`, `orgName`,
  `placeName`); rejstříky osob, šlechtických rodů, míst a organizací; co nejvíc využít
  Jinks (moduly, nastavení v JSON). Předchozí verze pro inspiraci:
  `V:\Projekty\Github\Daliboris\balbin-miscellanea\balbin-miscellanea-web-*`.
- **Co:**
  - `scripts/generate.{sh,ps1}`, `scripts/lib.{sh,ps1}`, `docker/jinks/Dockerfile`
    (z `kramarske-pisne`, zjednodušeno; nové: `jinks create` při prvním běhu, odstranění
    nainstalovaného balíčku, kopie `_data`, kompilace ODD přes `fix-odds`, kontroly
    stránek rejstříků),
  - `apps/balbin-miscellanea`: vytvořeno Jinks (profily `base10`, `theme-base10`,
    `modern-theme`, `iiif`, `registers`, `landing-page`), verze 0.2.0; vlastní soubory:
    `config.json`, `resources/odd/balbin.odd`, `modules/balbin-api.{json,xql}`, šablony
    rejstříků rodů a organizací, `templates/balbin-blocks.html`,
    `resources/css/balbin.css`, `resources/i18n/balbin/`; `collection.xconf`: pole `name`,
    `sort-name` pro `tei:personGrp` a `tei:org`,
  - dokumentace: `docs/development.md`, `docs/gotchas.md`, tento soubor; `CLAUDE.md`.
- **Proč:** data a datový model edice (čtyři rejstříky, dva exempláře faksimile)
  potřebují víc, než profily nabízejí; vše ostatní zůstává v Jinks.
- **Použitý commit Jinks:** `f81bc1b8f298fb55c5b5c975e0fa3b30dc510a89` (CLI 2.6.0).
- **Ověřeno:** ve vývojové instanci (8091) všechny stránky z `APP_PAGES` bez chybové
  stránky a `exist.log` bez `ERROR`; přes `api/parts`: `pb-facs-link` s obrazovou službou
  IIIF ONB, s `user.witness=NKP` NKP; odkazy a vyskakovací okna entit
  (`people/wikidata-Q868`); postranní rejstřík s osobami, rody a místy. Obrazové služby
  IIIF ONB a NKP odpovídají na `info.json` s CORS.
- **Neověřeno:** zobrazení v prohlížeči (prohlížeč faksimile, přepínání exempláře,
  vyskakovací okna, rozložení marginálií).
- **Otevřené:** úvodní stránka má zatím obsah profilu `landing-page`; `id` aplikace je
  zástupná hodnota (`balbin-miscellanea.example.org`).
