<!-- source-version: 2026-12-14T12:31:56 -->
# Vývoj

Webová edice českého překladu Balbínových *Miscellanea historica regni Bohemiae*
(Decas II, Liber I, předmluva a kapitoly I–XIX): text paralelně s faksimilí (IIIF),
vyskakovací okna a rejstříky osob, šlechtických rodů, míst a organizací. Aplikace TEI
Publisheru generovaná Jinks; postup je převzat z projektu `kramarske-pisne`
(`V:\ai\Claude\kramarske-pisne`, `docs/vyvoj.md`).

## Struktura repozitáře

| Cesta | Obsah | Ruční úpravy |
|---|---|---|
| `_data/text/` | TEI edice (vstup, zdroj pravdy) | ne – dodávají ho repozitáře edice (`docs/data-workflow.md`, `scripts/build-edition.*`) |
| `_data/entities/` | rejstříky: `persons.xml`, `noble-houses.xml`, `places.xml`, `organizations.xml` | ne – dodávají editoři |
| `_data/users/` | `balbin-users.xar`: balíček účtů edice (skupiny, uživatelé, hesla v jeho `repo.xml`), pro lokální instanci i produkci (`install-packages -Part users`) | ne – mimo git, edice ho nedodává |
| `_data/design/` | návrhy loga a podklady k vizuální podobě | ano – mimo git |
| `apps/balbin-miscellanea/` | webová aplikace (zobrazení): soubory generované Jinks + vlastní soubory; pravidla v jejím `AGENTS.md` | jen `config.json` a vlastní soubory |
| `apps/balbin-miscellanea-data/` | datový balíček (profil `data-package`): text a rejstříky (`data/`, kopie), konfigurace indexu (`collection.xconf`, `index.xql`), vlastní `build.xml` | `config.json`, `collection.xconf`, `index.xql`, `build.xml` |
| `docker/jinks/Dockerfile` | vývojová instance eXist-db s Jinks (jen pro generování) | ano |
| `scripts/` | `generate.sh` / `generate.ps1`, sdílené `lib.sh` / `lib.ps1`; `print-pdf.ps1` / `print-pdf.sh` + `print-pdf.mjs` (PDF tisku); `test-prefetch.ps1` / `test-prefetch.sh` + `test-prefetch.mjs` (prefetch a cache stránek v headless prohlížeči); `upload-data.ps1` / `upload-data.sh` (text a rejstříky do instance přes xst); `install-packages.ps1` / `install-packages.sh` (sestaví oba XAR a nainstaluje je přes xst); `build-edition.ps1` / `build-edition.sh` (DOCX → … → `_data` skripty edice, volitelné nasazení); `login.mjs` (přihlášení headless prohlížeče) | ano (obě verze) |
| `src/` | příprava kopií `_data` pro web: knihovna XProc `xproc/prepare-data-xpc-lib.xpl`, vstupní pipeline `run/prepare-data.xpl`, její kroky XSLT `xslt/`, testy XSpec `test/` (oddíl „Příprava dat pro web“); `xquery/set-data-permissions.xq` (data uzavřená anonymním uživatelům, oddíl „Přihlášení“) | ano |
| `.env.example`, `.env.local`, `.env.production` | připojení pro `upload-data` a `install-packages` (šablona v gitu, ostatní ne) | ano |

Mimo git (`.gitignore`): `build/`, `docker/jinks/xar/`, `.existdb.json`, `.env`, `.env.*`
(kromě `.env.example`), kopie dat v `apps/balbin-miscellanea-data/data/` (včetně
kopie dokumentu úvodní stránky).

## Dva balíčky: aplikace a datový balíček

Edice se instaluje jako dva balíčky eXist-db na tentýž server:

| Balíček | Kolekce | Obsah |
|---|---|---|
| `balbin-miscellanea-data` (datový balíček, `apps/balbin-miscellanea-data`) | `/db/apps/balbin-miscellanea-data`, data v `…/data` | text (`data/*.xml`), rejstříky (`data/registers/`), dokument úvodní stránky (`data/landing/landing.xml`), konfigurace indexu (`collection.xconf`, `index.xql`, které `pre-install.xql` uloží do `/db/system/config/db/apps/balbin-miscellanea-data` před daty) |
| `balbin-miscellanea` (webová aplikace, `apps/balbin-miscellanea`) | `/db/apps/balbin-miscellanea` | zobrazení: šablony, ODD, API, styly, skripty; žádná data edice |

- Aplikace čte data z datového balíčku: `defaults.data` v jejím `config.json` je
  `/db/apps/balbin-miscellanea-data/data` (`$config:data-root`); rejstříky jsou pod ním
  v `registers` (`$config:register-root`).
- Datový balíček indexuje jeho vlastní `collection.xconf`: pole a fasety rejstříků
  (`initial`, `personGrp`, `org`) a funkce `idx:register-initial`, `idx:initial` v jeho
  `index.xql` (oba soubory jsou vlastní verze souborů profilu, `jinks update` u nich hlásí
  konflikt a ponechá je). `collection.xconf` a `index.xql` aplikace zůstávají tak, jak je
  vygeneruje `base10`, a indexují jen to, co leží v aplikaci (`data/landing/landing.xml`
  z profilu, nepoužívá se).

### Úvodní stránka

`index.html` (profil `landing-page`) zobrazuje oddíly `div[@type='hero']` (v `<header>`)
a `div[@type='about']` (v `<section id="about">`) dokumentu `data/landing/landing.xml`
datového balíčku, vždy v jazyce stránky (`@xml:lang`); ostatní sekce šablony zůstávají
prázdné, `bottom.html` a patička pocházejí ze šablon. Text je vlastní soubor
`src/landing/landing.xml` (česky a anglicky): dokument profilu
(`apps/balbin-miscellanea/data/landing/landing.xml`) je uveden v `.jinks.json` a nemění se.
`generate` kopíruje vlastní soubor do datového balíčku (`Copy-Landing` / `copy_landing`);
`upload-data` ho nenahrává. Změněný text do běžící instance:

```powershell
curl.exe -u admin: -X PUT -H 'Content-Type: application/xml' --data-binary '@src/landing/landing.xml' `
  http://localhost:8091/exist/rest/db/apps/balbin-miscellanea-data/data/landing/landing.xml
```

Dokument se nezobrazuje v seznamu na `browse.html`: `defaults.data-exclude` v `config.json`
přidává k vyloučením z `base10` výraz `doc($config:data-root || '/landing/landing.xml')//tei:text`
(pole se připojují).
- Profil `data-package` nemá sestavení; `build.xml` datového balíčku je vlastní soubor
  (`ant` zabalí složku do `build/balbin-miscellanea-data-<verze>.xar`, včetně dat).
- Instalace na server (dělá uživatel, nikdy Claude): nejdřív XAR datového balíčku, pak XAR
  aplikace (`apps/*/build/*.xar` po `generate`), oba do téže eXist-db; `install-packages`
  oba sestaví a nainstaluje v tomto pořadí (oddíl Instalace balíčků přes xst). Aplikace nemá
  deklarovanou závislost na datovém balíčku; bez něj stránky neukazují žádné dokumenty.
  Nová verze aplikace na data nesahá; nová verze datového balíčku nahradí celou datovou
  kolekci (undeploy + deploy, ověřeno 2026-12-13), takže data nahraná mezitím přes
  `upload-data` nahradí data z XAR.
- Mění se jen data: `upload-data` do datové kolekce datového balíčku, žádná nová verze
  ani jednoho balíčku.

## Generování aplikace

```powershell
.\scripts\generate.ps1            # instance se nakonec odstraní
.\scripts\generate.ps1 -Keep      # instance běží dál: http://localhost:8091/exist/apps/balbin-miscellanea/
```

Git Bash / Linux: `sh scripts/generate.sh`, `KEEP=1 sh scripts/generate.sh`. Nápověda:
`Get-Help .\scripts\generate.ps1 -Detailed` (nebo `-Help`), `sh scripts/generate.sh --help`.

Každý běh spustí čistou eXist-db 6.4.1 s Jinks z lokálního klonu
(`V:\Projekty\Github\e-editiones\jinks`, musí být na posledním `origin/main`), zkopíruje
`_data` do datového balíčku přes XProc pipeline `src/run/prepare-data.xpl` (Morgana:
odstraní odsazení mezi prvky, zajistí jedinečná `xml:id`, vloží do českého textu pevné
mezery; samotné `_data` se nemění; oddíl „Příprava dat pro web“) spolu s dokumentem
úvodní stránky (`src/landing/landing.xml`, oddíl Úvodní stránka), pak pro datový balíček a po něm pro aplikaci: sestaví balíček
přes `ant`, nainstaluje ho ze zdrojů, spustí `jinks update -c config.json --sync` (změněné
soubory se vrátí). Potom zkompiluje ODD aplikace (akce `fix-odds`) a zkontroluje stránky
a `exist.log`. První běh balíčku bez `.jinks.json` v jeho složce nejdřív spustí
`jinks create`. Logy: `build/<balíček>-create.log`, `build/<balíček>-update.log`. Commit
Jinks vypsaný na konci zapište do `docs/changes.md`.

Účty vývojové instance: `admin` s prázdným heslem; `tei`/`simple` (vytváří XAR Jinks) pro
CLI Jinks a `api/actions/fix-odds`; účty edice z `_data/users/balbin-users.xar` (oddíl
Přihlášení), nainstalované před datovým balíčkem jako na serveru, existuje-li soubor (není
v gitu; jinak varování). Port 8091 (`-Port`, `JINKS_PORT`); `kramarske-pisne`
používá 8095–8098.

## Příprava dat pro web

`_data` se nikdy nemění; `generate` a `upload-data` ukládají do databáze připravené kopie.
Přípravu provádí pipeline XProc 3.0 v Morganě (`Copy-Data` / `copy_data` ze `scripts/lib.*`,
dvě volání: `_data/text` s pevnými mezerami, `_data/entities` bez nich):

| Soubor | Obsah |
|---|---|
| `src/run/prepare-data.xpl` | vstupní pipeline: volby s výchozími hodnotami, volá `bmw:prepare-directory` |
| `src/xproc/prepare-data-xpc-lib.xpl` | knihovna kroků (jmenný prostor `https://www.daliboris.cz/ns/xproc/balbin-miscellanea/web`, prefix `bmw`) |
| `src/xslt/remove-indentation.xsl` | krok 1: odstraní odsazení mezi prvky mimo `xml:space="preserve"` |
| `src/xslt/make-ids-unique.xsl` | krok 2: opakovaná `xml:id` dostanou `-dup2`, `-dup3` … |
| (`p:add-attribute`) | krok 3, jen text: `xml:lang="la"` u Balbínových odkazů `tei:bibl[@resp = '#bb']` (volba `latin-match`) |
| `src/xslt/tei-nonbreaking-spaces.xsl` | krok 4, jen text: pevné mezery v `/TEI/text` v češtině (`xml:lang` nejbližšího předka, výchozí `cs`) |
| `src/xslt/nonbreaking-spaces-rules.xsl` | pravidla kroku 4 nezávislá na formátu (funkce `nbsp:replace`) |
| `src/test/*.xspec` | testy XSpec kroků XSLT |

Pevná mezera (U+00A0) za jednopísmennými slovy (a i k o s u v z), za zkratkami č., f., fol.,
kap., r., s., str., sv., Sv., tab., Tab., tzv., za iniciálou před velkým písmenem nebo
číslicí (J. Novák, T. 3), za řadovou číslovkou před slovem s malým písmenem (1. kniha,
II. díl), mezi jménem a panovnickou číslovkou (Karel IV.) a mezi číslem a jednotkou (5 %,
10 zl.). Slova se rozpoznávají přes vnořené prvky (`seg`, `hi`, `persName`, `pb` …): text
bloku (`p`, `head`, `note` …) se spojí, nahradí a rozřeže zpět na stejných pozicích. Seznamy
jsou parametry XSLT. Pravidla jsou vyčleněna z `idml-nonbreaking-spaces.xsl` repozitáře
`balbin-miscellanea-print` (jen jednopísmenná slova, přes prvky IDML); ten soubor zůstal
beze změny a mohl by importovat `nonbreaking-spaces-rules.xsl`.

```powershell
# celá pipeline na text, s mezivýsledky každého kroku (build/, není v gitu)
Morgana src/run/prepare-data.xpl -option:output-directory-path=../../build/prepared/text -option:debug-path=../../build/prepared/debug
# rejstříky bez pevných mezer; funguje i Calabash (volby bez -option:)
xmlcalabash src/run/prepare-data.xpl input-directory-path=../../_data/entities output-directory-path=../../build/prepared/registers nonbreaking-spaces=false
# testy (v src/test; zprávy v src/test/xspec/, nejsou v gitu)
cd src/test; foreach ($t in Get-ChildItem *.xspec) { xspec.bat -e $t.Name }
```

Relativní cesty jsou vůči `src/run/`. S `debug-path` kroky ukládají pro každý soubor
`01-indentation.xml`, `02-ids.xml`, `03-language.xml`, `04-nonbreaking-spaces.xml`.
Ověřeno 2026-12-13: Morgana 1.9 a XML Calabash 3.1.0 dávají stejný výsledek; kromě pevných
mezer a `xml:lang="la"` se kopie shodují s kopiemi dřívějšího `scripts/prepare-data.xsl`
(rejstříky bajtově). Vyhledávání v Lucene to neovlivní (`docs/gotchas.md`).

## Webová aplikace

Profily: `base10`, `theme-base10`, `modern-theme`, `iiif`, `registers`, `landing-page`.
Změny patří nejdřív do `config.json`, jinak do vlastních souborů v něm registrovaných
(pravidla v `apps/balbin-miscellanea/AGENTS.md` a jeho skills v `.claude/skills/`). Soubory
z profilů (s hashem v `.jinks.json`) se neupravují; upravitelné podle vzoru:
`collection.xconf`, `index.xql`, `modules/query*.xql`, `modules/navigation*.xql`,
`modules/facets-config.xql`. Konfigurace indexu edice je v datovém balíčku (viz výše),
ne zde; tabulky níže uvádějí soubory aplikace, pokud není uvedeno „datový balíček“.

| Co | Kde |
|---|---|
| nastavení (ODD, zobrazení po stranách, prohlížeč IIIF `pb-tify`, postranní rejstřík, záložky, paleta, šířka textu `theme.content.max-width`, menu, API, CSS, bloky, i18n) | `config.json` |
| TEI → HTML: odkaz na faksimili podle exempláře, vyskakovací okna entit, postranní rejstřík (div, TEI), stránky hesel všech čtyř rejstříků (uspořádání, úryvky výskytů), zvýraznění entity v textu, marginálie, kurzíva; tiskový výstup (kniha A4 s rejstříky) | `resources/odd/balbin.odd` |
| styly textu uvnitř `pb-view` (shadow DOM) a tisku | `resources/odd/balbin.css` (rendition ODD, kopíruje se do `transform/balbin.css`) |
| API seznamů rejstříků (osoby a místa nahrazují seznamy profilu, rody, organizace); manifesty IIIF exemplářů | `modules/balbin-api.json`, `modules/balbin-api.xql` (prefix `bm`) |
| seznamy pro `pb-split-list` z libovolného rejstříku: písmena z fasety `initial`, „vše“, jedno volání ODD | `modules/register-list.xqm` (prefix `rl`) |
| počáteční písmeno podle abecedy jazyka (faseta a pole `initial`) | datový balíček: `index.xql` (`idx:register-initial`, `idx:initial`), `collection.xconf` |
| stránky rejstříků | `templates/noble-houses.html`, `noble-house.html`, `organizations.html`, `organization.html` (kopie `people.html`/`person.html` z `registers`) |
| přepínač exempláře v panelu nástrojů; předchozí / následující heslo a lupa na stránkách rejstříků | `templates/balbin-blocks.html` (`templating.use`, připojeno k bloku `toolbar`) |
| styly stránky (šířka textu, přepínač exempláře) | `resources/css/balbin.css` (`styles`) |
| skripty stránky: jeden prohlížeč Tify na manifest v `pb-tify`, přeložený popisek `pb-select-feature`, zvýraznění entity v prvním fragmentu vykresleném serverem, skryté postranní panely zachované v záložce (`sessionStorage`) | `resources/scripts/balbin.js` (`script.custom`) |
| české popisky: vlastní klíče v `balbin`, čeština pro klíče jiných jmenných prostorů v jejich vlastním `cs.json` | `resources/i18n/balbin/{cs,en}.json` (`i18n`), `resources/i18n/app/cs.json`, `resources/i18n/registers/cs.json` |
| index `personGrp` a `org`; faseta `initial` všech rejstříků; range index `@key` a `@ref` (výskyty hesla) | datový balíček: `collection.xconf` |
| jednotky zobrazení po kapitolách (celé oddíly nejvyšší úrovně), oddíl jako kořen zobrazení po stranách | `modules/navigation-tei.xql` (editable; vlastní verze, `jinks update` hlásí konflikt) |
| přepínač zobrazení po stranách / celých kapitol v nástrojové liště | `templates/balbin-blocks.html` (blok `toolbar`) |

### URL

- text: `…/miscellanea-decas-ii-liber-i-00-19.xml` (zobrazení po stranách, `defaults.view`;
  název podle `_data/text`, před dodávkou z 2026-12-13 `….full.xml`);
  celé kapitoly: `…?view=div`
- rejstříky: `…/people`, `…/noble-houses`, `…/places`, `…/organizations`; záznam
  `…/<rejstřík>/<xml:id>`
- manifest IIIF exempláře (pro `pb-tify`): `…/api/manifest/{ONB|NKP}/<dokument>`
- náhled tisku (A4): `…/print/<dokument>?odd=balbin.odd` (menu → Print CSS)
- seznamy pro `pb-split-list`: `…/api/people`, `…/api/noble-houses`, `…/api/organizations`,
  `…/api/places` (parametry `category`, `limit`, `search`, `description`)

### Seznamy rejstříků

Seznamy rejstříků (`pb-split-list`) vytváří `rl:list` (`modules/register-list.xqm`), pro
všechny čtyři rejstříky. Písmena jsou hodnoty fasety `initial` nalezených záznamů:
`idx:initial` (`index.xql` datového balíčku) řadí každý záznam pod počáteční písmeno jeho jména
(`@type='sort'`, pak `header`, pak `main`, pak první jméno) podle kolace ICU jazyka, takže čeština dává
… C, Č, … H, Ch, I … R, Ř, S, Š … Z, Ž a Á patří pod A; jiný jazyk dá svou abecedu bez
seznamu písmen. Nabízejí se jen písmena se záznamy, seřazená kolací, a na konci kategorie
`all` s popiskem `pb-i18n` (`balbin.split-list-all`: „vše“, „all“). Záznamy se řadí kolací;
záznamy zvoleného písmene se převádějí pomocí ODD (režim `register-overview`) jedním
voláním. Prázdná nebo neznámá kategorie dává první písmeno; při nejvýš `limit` (50)
záznamech se zobrazí všechny bez písmen. Záznamy beze jména jsou jen pod „vše“.

Zobrazuje se první jméno s `@type='header'` (`persName`, `placeName` nebo `orgName`), pak
`main`, pak první jméno, a to všude: v seznamech rejstříků, v bočním panelu Rejstřík, na
stránce hesla (nadpis), v bublině v textu (načítá se až při zobrazení, viz níže) a v tiskovém rejstříku (ten se řadí podle
`@type='sort'`). Počáteční písmeno a pořadí se řídí `@type='sort'`. Záznamy bez `header`
zobrazují `main`. Drobečková navigace stránky hesla ukazuje totéž jméno: ve vlastních
šablonách rodů a organizací přímo, u osob a míst (šablony profilu `registers`, které berou
`main`) do ní text nadpisu zkopíruje `resources/scripts/balbin.js`. Popis je
`note[@type='bio']`, jinak `note` bez typu (poznámka z NKČR-AUT obsahuje `p`, rozbalí se,
protože šablona je `p`). Varianty jména a odkazy (`ptr`) jsou seznamy s odrážkami
(`ul.variants`, `ul.links`; modely `listItem` v režimu `register-details`, styly v
`resources/css/balbin.css`, které ruší i oddělovač „; “ z `registers-theme.css` a malé šedé
`.variants` bubliny).

Bublina odkazu v textu (`persName`, `placeName`, `orgName` s `@key` v `balbin.odd`):
`pb-popover remote="api/entity-popup/<klíč>"`, do příchodu hesla „Nahrává se…“
(`pb-i18n` `dialogs.loading`). Endpoint vykreslí heslo podle ODD ve výchozím režimu, totéž
HTML, jaké bylo dřív vložené (`div.entity-popup`). Před 2026-12-13 nesl každý odkaz své
vykreslené heslo: kapitola IX (510 odkazů) 4,8 s a 391 kB místo nynějších 1,4 s a 200 kB.

Pro další rejstřík: prvek v `collection.xconf` datového balíčku s `<field name="initial" …/>`
a `<facet dimension="initial" expression="nav:register-initial(<prvky se jmény>, 'cs')"/>`,
funkce `$select`, která vrací výsledky `ft:query` (`ft:query(., ())` pro všechny),
a funkce jména, volané přes `rl:list` (jako `bm:people`). Pro jiný jazyk změnit `'cs'`
v xconf a `$bm:REGISTER-LANGUAGE`, pak přeindexovat datový balíček.

### Faksimile

`pb/@facs` obsahuje tokeny `ONB:…`, `NKP:…`, `LOC-ONB:…`, `LOC-NKP:…` (id grafik ve
`facsimile`). Prohlížečem je `pb-tify` (`features.iiif.viewer`), který zobrazuje manifest
IIIF Presentation. `bm:manifest` ho sestaví pro každý exemplář z jeho `tei:facsimile`
(Presentation 2, protože Tify 0.28 v pb-components 3.6.8 verzi 3 nečte): plátno pro každý
`surface`, obrazová služba `graphic/@corresp`, rozměry `@width`/`@height`, bez dotazů na
obrazové servery. `balbin.odd` mění `pb` na `pb-facs-link` s `facs` = URL manifestu
vybraného exempláře a `order` = pořadí plochy. Plátno nese odkaz `rendering` na svou
stránku (`?id=` prvku `pb`), takže listování v Tify posouvá text. `startCanvas`
je plátno první strany textu. Exemplář (parametr ODD
`witness`) se přepíná prvkem `pb-select-feature` v panelu nástrojů. Jeho položkami jsou
exempláře, které dokument má (`bm:witnesses`: `@n` vnořených `TEI/facsimile/facsimile`
v pořadí ONB, NKP): Kniha I oba, Kniha II jen NKP (jedna položka), Animadversiones žádný
(bez přepínače). ODD používá stejné pravidlo: exemplář z parametru, pokud ho dokument má,
jinak jeho první exemplář; dokument bez faksimile dostane prostá zalomení strany (bez
`pb-facs-link`). Lokální kopie (`LOC-*`) se nepoužívají.

### Zobrazení po stranách a po kapitolách

Text se zobrazuje po stranách původního tisku (`view=page`, výchozí) nebo po celých
kapitolách (`view=div`: předmluva a kapitoly I–XIX i s pododdíly). Přepínačem je
`pb-toggle-feature name="view"` (popisek `balbin.view-chapters`, „Celé kapitoly“) v
nástrojové liště; stav je URL parametr `view`, který čte `pb-view`, takže odkaz i nové
načtení zobrazení zachovají. Přepnutí zachová místo: kapitolu zobrazené strany, nebo
stranu, kde zobrazená kapitola začíná.

- `modules/navigation-tei.xql`: `$nav:division-depth` (1) určuje jednotky zobrazení po
  kapitolách; `pagination.depth` (10) dál omezuje obsah, který si pododdíly ponechává.
  Zlom strany jako kořen znamená kapitolu, jejíž text na jeho straně začíná, jinak tu,
  která ho obsahuje. Zobrazení po stranách přijme jako kořen oddíl: stranu, kde začíná
  jeho text (`nav:leading-pb`: zlom strany uvnitř oddílu před veškerým textem, jako v
  nadpisu kapitol II a V; jinak ten před oddílem).
- `balbin.odd`: v zobrazení po kapitolách dostane kapitola začínající uprostřed strany
  jako první zlom strany před sebou (číslo strany a faksimile strany, kde začíná); při
  načtení posune prohlížeč jen strana začátku kapitoly (`emit-on-load`), ostatní čísla
  stran při najetí myší. Rejstříkový panel uvádí hesla celé kapitoly.
- `resources/scripts/balbin.js`: odstraní atribut `view` u `pb-view` rejstříkového panelu,
  aby sledoval přepínač. Změny strany v `pb-tify`: strana, kterou si vyžádal text (najetí
  myší na číslo strany, strana začátku kapitoly), se textu neposílá zpět; v zobrazení po
  kapitolách listování v prohlížeči posune text k číslu strany (bez nového načtení), nebo
  načte jinou kapitolu a stranu v prohlížeči ponechá.
- Obsah: `balbin.js` ho žádá s `view=div`, takže jeho odkazy míří na oddíly (`xml:id`)
  a odkazy na podkapitoly nesou jejich id jako `hash`. V zobrazení po kapitolách odkaz
  otevře kapitolu a posune (pod)kapitolu nahoru (bez nového načtení, je-li už
  zobrazena); v zobrazení po stranách otevře stranu, kde oddíl začíná, a posune k němu.
  Oddíl, ve kterém zobrazená pasáž začíná, je v obsahu zvýrazněn (`pb-link.active`,
  `aria-current="location"`; pozadí, tučně, pruh u levého okraje v `balbin.css`), jeho
  `details` se otevřou a posune se do viditelné části: v zobrazení po stranách nejhlubší
  oddíl kolem prvního textu za zlomem strany, v zobrazení po kapitolách kapitola.
  Aktualizuje se po každém načtení textu a po načtení obsahu.

Čísla stran původního tisku stojí na levém okraji textu (float do `padding-left` u
`pb-view::part(content)`, `--balbin-page-gutter` 4rem), v hranatých závorkách („[12]“,
text `pb-facs-link` z `balbin.odd`), velikostí písma textu bez ohledu na nadpis či
odstavec, na střed okraje; pravý okraj patří margináliím.

Text je zarovnaný do bloku (`.tei-p`, `.tei-head`, s `hyphens: auto` podle jazyka stránky,
`lang="cs"`); seznamy (`ul`, `ol`, `.tei-list`) a marginálie (`.margin-note`) jsou
zarovnané doleva, i uvnitř odstavce zarovnaného do bloku (`resources/odd/balbin.css`).

### Rejstříkový panel

Záložka Rejstříky uvádí hesla odkazovaná na straně (zobrazení po stranách) nebo v
kapitole (zobrazení po kapitolách): jeden sbalitelný seznam (`details.register-list`) na
rejstřík (osoby, rody, místa, organizace), souhrn uvádí jeho název a počet hesel, např.
„Osoby (12)“ (`balbin.odd`, modely `register` prvků `div` a `TEI`; styly v
`resources/odd/balbin.css`). Přepínač „Rozbalené seznamy“ v záhlaví panelu
(`resources/scripts/balbin.js`, styly v `resources/css/balbin.css`, popisek
`balbin.registers-open`) určuje, zda jsou seznamy nově načtené strany nebo kapitoly
rozbalené, nebo sbalené; jeho přepnutí zobrazené seznamy rozbalí, nebo sbalí. Volba se
ukládá do `localStorage` (`balbin.registers-open`, výchozí rozbalené). Jednotlivý seznam
lze dál rozbalit nebo sbalit jeho souhrnem. Strana ležící uvnitř jednoho odstavce dostává seznamy z modelu `p`
(`docs/gotchas.md`). Panel sleduje text: jeho `pb-view` se načte po každém
`pb-update` textu se stejnou stranou nebo kapitolou (`on-update`, nastavuje `balbin.js`).

### Stránky hesel rejstříků

Stránka hesla (`…/people/<id>`, `…/noble-houses/<id>`, `…/places/<id>`,
`…/organizations/<id>`) má ve všech čtyřech rejstřících stejné pořadí a uspořádání: název
(nadpis; u míst kliknutí vystředí mapu), popis (`note[@type='bio']` osob a rodů, poznámka
bez typu u míst a organizací), pak pole s popiskem, každé jen tehdy, když je heslo má:
varianty jména, narození, úmrtí (data jako `11. 5. 1494`, `5. 1494`, `1494`; záporný rok
dostane „př. n. l.“), souřadnice (odkaz na OpenStreetMap), poznámka, literatura, autority,
odkazy na cizí autority (`ptr`, u rodů i uvnitř poznámky; odrážkový seznam, jeden odkaz na
řádek, `ul.links` v `resources/css/balbin.css`). Na konci je oddíl „Výskyty v textu (n)“: po
dokumentech (titul a poslední podtitul) jeden úryvek na každý výskyt se stranou původního
tisku.

- `balbin.odd`: sekvence modelů s predikátem `$parameters?mode='register-details'`
  v elementSpec `person`, `personGrp`, `place` a `org` (stejná sekvence čtyřikrát; změna
  patří do všech). `person`, `place` a `ptr` jsou kopie z `teipublisher.odd`
  s `mode="change"`, v nichž jsou modely stránky hesla nahrazeny; ostatní modely (seznamy,
  panel, vyskakovací okna, EPUB) zůstávají.
- Úryvky: model `TEI` v režimu `register-details` (`$parameters?root` je heslo) vypíše
  výskyty v jednom dokumentu; modely `persName`, `placeName`, `orgName` v režimu
  `register-details` uvnitř `text` vykreslí jeden: až 90 znaků odstavce (`p`, `head`,
  `note`, `cell` …) před jménem a za ním, bez poznámek uvnitř odstavce (poznámky pod čarou,
  marginálie), jméno v `<mark>`.
- Odkaz úryvku otevře zobrazení po stranách na straně výskytu:
  `…/<dokument>?root=<node id prvku pb>&view=page&entity=<klíč>#<xml:id výskytu>`.
  pb-view odroluje na hash; výskyty entity jsou zvýrazněny (třída `entity-highlight`,
  `resources/odd/balbin.css`). Zvýraznění zůstává při listování, dokud je `entity`
  v URL.
- Zvýraznění: pb-view posílá parametr z URL jako `user.entity` u každého fragmentu, který
  načítá sám, a modely výskytů přidají třídu. První fragment vykresluje server bez
  parametrů z URL (`docs/gotchas.md`), proto tam třídu přidá `resources/scripts/balbin.js`
  podle odkazu výskytu (`…/<klíč>`).
- Styly stránky (mřížka popisku a hodnoty, 9em; úryvky ve stejných sloupcích; umístění
  `section.organization`) v `resources/css/balbin.css`; popisky `balbin.entity.*`
  v `resources/i18n/balbin/{cs,en}.json`.
- Doba vykreslení (8091, měřeno 2026-12-13): heslo s jedním výskytem asi 1,1 s, s 25 výskyty
  1,2 s. Z toho šablonový systém Jinks zabere ~0,7 s na každé stránce (i u seznamů, kde
  tvoří téměř celých 0,75 s: parsování šablony s layouty a bloky ~0,38 s, generování
  ~1100 řádků XQuery ~0,13 s, kompilace a běh layoutu ~0,19 s; samotný layout `base.html`
  0,63 s; mezi požadavky se nic necachuje, `docs/gotchas.md`), předchozí / následující heslo ~0,2 s, transformace hesla v ODD
  60 ms plus ~8 ms na výskyt. Výskyty se hledají pomocí range indexu `@key` a `@ref`
  datového balíčku (`collection.xconf`) asi za 1 ms; dotazy musí zachovat tvar
  `//text//*[@key = $id] | //text//*[@ref = $id]` (`docs/gotchas.md`). Předtím
  `[@key = $id or @ref = $id]` bez indexu trval 150 ms, třikrát na stránku.
- Předchozí a následující heslo: tlačítka „Předchozí“ / „Další“ v panelu nástrojů (blok
  `toolbar` v `templates/balbin-blocks.html`, zobrazený, když kontext obsahuje
  `entity-data`, tj. na čtyřech stránkách hesel), jméno cílového hesla jako `title`;
  totéž dělají šipky vlevo a vpravo (`resources/scripts/balbin.js`). Pořadí je pořadí
  seznamu všech hesel rejstříku (kategorie „vše“, bez hledání): `bm:neighbours`
  (`modules/balbin-api.xql`, rejstříky podle prvku v `$bm:REGISTERS`) je řadí pomocí
  `rl:neighbours` (`modules/register-list.xqm`) podle stejného jména a kolace jako
  `rl:list`. Na začátku nebo konci seznamu je tlačítko zašedlé. `balbin-api.xql` je
  registrován jako šablonový modul (`templating.modules` v `config.json`, prefix `bm`).
  Cena: asi 0,2 s na stránku u 1827 osob (všechna hesla se řadí při každém požadavku).
  Šablony stránek hesel se nemění (`person.html`, `place.html` patří profilu
  `registers`). Blok navíc vypisuje `<link rel="prefetch">` na obě sousední hesla:
  prohlížeč je načte, když nemá co dělat, a tím je vykreslí do cache stránek (další
  oddíl), takže další kliknutí nebo šipka se obslouží z cache. Prohlížeč vlastní
  přednačtenou kopii nepoužije (controller posílá `Cache-Control: no-cache`), ale zeptá se
  znovu a dostane stránku z cache serveru: v Edge 0,3 s na další heslo místo ~1,2 s
  (2026-12-13). Kontrola: `.\scripts\test-prefetch.ps1` (Git Bash:
  `sh scripts/test-prefetch.sh`, `scripts/README.md`).

### Přihlášení

Úvodní stránka `index.html` je veřejná; vše ostatní z edice vyžaduje přihlášení člena
skupiny `tei` (nebo DBA). Účty pocházejí z balíčku `balbin-users` (`_data/users/balbin-users.xar`,
mimo git; skupiny `redaction`, `administration`, `tei`, `annotation`, `translation`); čtenář musí být v `tei`,
s čímž počítá i kód generovaný Jinks. Předchozí verze přesměrovávala v `controller.xql`;
ten soubor patří Jinks (`.jinks.json`) a přesměrování chránilo jen HTML stránky: API
a rozhraní REST eXist-db (`/exist/rest/db/apps/…`) zůstaly otevřené. Místo toho dvě vrstvy:

1. **Oprávnění dat** (vlastní ochrana): `src/xquery/set-data-permissions.xq` nastaví
   datovou kolekci `/db/apps/balbin-miscellanea-data/data` rekurzivně na skupinu `tei`,
   kolekce `rwxrwx--x`, zdroje `rw-rw----` (vlastník se nemění); podkolekci `landing/`
   (dokument úvodní stránky `index.html`) `rwxrwxr-x` / `rw-rw-r--`. `guest` smí
   uzavřenými kolekcemi projít k `landing/`, ale nemůže je vypsat ani číst. Tím jsou data
   zavřená na všech cestách najednou (API, REST, WebDAV, XML-RPC, fulltext Lucene, který
   vrací jen čitelné dokumenty). Dotaz musí běžet po každé instalaci datového balíčku
   a každém nahrání, protože tato oprávnění nenastaví ani jedno (`docs/gotchas.md`):
   `generate` (přes REST jako admin, před kontrolami), `install-packages`
   (`xst execute` jako admin po datovém balíčku) a `upload-data` (`xst execute` jako
   redaktor po nahrání, s `DATA_COLLECTION` dosazenou do kopie dotazu
   v `build/upload/<cíl>/`). Jako DBA nastaví vše; jako redaktor (člen `tei`, ne DBA)
   jen to, co redaktor vlastní, tj. co vytvořilo nahrání, a zbytek zkontroluje
   (nahrazené dokumenty si nechávají vlastníka i práva): položka jiného vlastníka
   s jinými právy ukončí dotaz chybou `local:not-closed` (se seznamem položek), pak ho
   musí spustit DBA. Ručně:

   ```powershell
   xst execute --config .env.production -f src\xquery\set-data-permissions.xq
   ```

2. **Kontrola přístupu v trasách** (pohodlí a žádná stránka z cache pro anonymní
   uživatele): každá obslužná funkce `modules/page-cache.xql` ověří `pc:is-reader()`
   (skupina `tei` v `$pc:READERS` nebo DBA) před cache stránek. Ostatní dostanou ze
   stránky (`pc:html` kromě `/index.html`, seznam `$pc:PUBLIC-PAGES`; `pc:view`;
   `pc:detail`; `pc:print`) přesměrování 302 na `index.html#login=<cesta>` (požadovaná
   cesta relativní k aplikaci, s query stringem, zakódovaná pro URL; `pc:return-path`),
   z fragmentu (`pc:toc`, `pc:entity-popup`) 401; hlavička `X-Page-Cache: denied`. Cesta
   je ve fragmentu, který prohlížeč neposílá: cache stránek drží jedinou úvodní stránku
   a cesta platí i za proxy (prohlížeč ji připojí ke kořeni aplikace).

3. **Upozornění a návrat** (`resources/scripts/balbin.js`, konec souboru): na úvodní
   stránce s `#login=…` nastaví skript viditelnému `pb-login` v menu `auto`
   (pb-components 3.6.8: přihlašovací dialog se pak otevře sám, když kontrola relace
   nenajde uživatele) a vloží do jeho slotu `information` upozornění (klíč i18n
   `balbin.login-required` v `resources/i18n/balbin/*.json`: „Obsah edice je přístupný
   jen přihlášeným uživatelům. Přihlaste se, prosím.“). Po úspěšném přihlášení (událost
   `pb-login` s uživatelem) přejde na cestu přes `location.replace`; sleduje jen cestu
   uvnitř aplikace, jinak úvodní stránku. `pb-login` (`/api/login`, cookie
   `teipublisher.com.login`, 7 dní) má v menu `group="tei"`: účet mimo skupinu dostane
   jeho hlášku („… musí být členem skupiny tei“) a zůstane. Bez fragmentu (uživatel
   přijde na úvodní stránku přímo) se nic neotevře; přihlášení je položka menu
   (`menu.login` Jinks).

Veřejné zůstává: `index.html` (a `/`, které na ni přesměruje controller), `api.html`
(servíruje controller), statické zdroje (`resources/`, `transform/`, zkompilované ODD),
`/api/version` a podobné trasy API, které nečtou data. Ostatní trasy API, které data
čtou, odpovídají anonymním uživatelům prázdným výsledkem nebo chybou (eXist-db
`PermissionDeniedException`, HTTP 500), nikdy obsahem. `/sitemap.xml` a `/{file}.md`
nemají v této aplikaci implementaci (500 / 404).

Kontroly: `generate` kontroluje stránky jako čtenář `tei`/`simple` (existuje ve vývojové
instanci; `READER_USER`/`READER_PASS` ho přepíší) a přístup `guest` (`$GuestChecks` /
`GUEST_CHECKS` v `scripts/lib.*`: úvodní stránka 200, ostatní stránky 302 s `Location`
`…/index.html#login=%2F…`, obsah a data přes REST 401, `landing.xml` přes REST 200). `test-prefetch` a `print-pdf` přihlásí svůj
prohlížeč (`scripts/login.mjs`: `/api/login`, cookies předané přes protokol DevTools;
volby `-Reader`/`-ReaderPassword`, `--reader`/`--reader-password`).

### Cache stránek

HTML stránky se po prvním vykreslení drží v paměti (`modules/page-cache.xql`, prefix `pc`,
registrováno pod `api` v `config.json` s `modules/page-cache.json`).

- Trasy: `page-cache.json` opakuje HTML stránky z `modules/lib/api.json`
  (`/{file}.html`, `/{docid}`), `modules/registers-api.json` (`/people`, `/places`,
  `/bibliography` a jejich `/{id}`) a `modules/balbin-api.json` (`/noble-houses`,
  `/organizations` a jejich `/{id}`) se stejnými parametry, `operationId` `pc:html`,
  `pc:view`, `pc:detail`, které volají `vapi:html`, `vapi:view`, `rview:detail-html`
  přes `pc:guarded` (kontrola přístupu, oddíl Přihlášení) a `pc:cached`. Tiskový náhled
  `/print/{docid}` (kopie z `api.json`, `pc:print` → `vapi:view`) jen kontroluje přístup
  a necachuje se (stránka obsahuje celý dokument). Roaster bere nejkonkrétnější vzor a mezi stejnými specifikaci uvedenou
  dřív; generovaný `api.xql` uvádí specifikace z `config.json` v obráceném pořadí, takže
  `page-cache.json` je první. Kopie nesledují změny tras profilů: po aktualizaci profilu
  je porovnat.
- Fragmenty nezávislé na uživateli se cachují jednou pro všechny čtenáře (`pc:cached#3`
  s `$any-user`): obsah `/api/document/{id}/contents` (kopie trasy z `api.json`,
  `pc:toc` → `dapi:table-of-contents`; jinak ~2,5 s, z cache 0,05 s) a popover záznamu
  rejstříku `/api/entity-popup/{key}` (`pc:entity-popup` → `bm:entity-popup`
  v `modules/balbin-api.xql`; s `Cache-Control: private, max-age=600`, protože
  `pb-popover` načítá vzdálený obsah znovu při každém zobrazení; `private`, protože obsah
  vyžaduje přihlášení).
- Klíč: razítko (poslední `xmldb:last-modified` zdrojů datové kolekce, její `landing/`
  a kolekcí `templates`, `modules`, `transform`, `resources/odd` aplikace a souboru
  `context.json`; ~10 ms; kolekce, které uživatel nesmí číst, se přeskočí, takže pro
  `guest` se z dat počítá jen `landing/`), URI, query string, jazyk stránky
  (`page:resolve-language`: parametr `lang`, cookie, `Accept-Language`), kontextová cesta
  (za proxy se liší) a u stránek seřazené skupiny uživatele (`*` u fragmentů). Nahrání dat nebo
  šablon, zkompilované ODD nebo přeinstalovaný balíček razítko změní; staré položky se
  pak už nepoužijí a vypadnou podle velikosti. Odstranění zdroje razítko nezmění.
- Stránky pro GET každého uživatele; uživatelé se stejnými skupinami je sdílejí (co
  stránka ukáže, závisí na skupinách: oprávnění dat, `sm:has-access` v `browse.xqm`),
  takže `guest` nikdy nedostane stránku vykreslenou pro čtenáře. Jiné metody dostanou
  `X-Page-Cache: bypass`. Do 2026-12-14 se cachovalo jen pro `guest`; s přihlášením by se
  necachovalo nic kromě úvodní stránky. Chybové stránky se necachují (odpovídá místo toho
  chybová obsluha trasy).
- Úložiště: cache eXist-db `balbin-miscellanea-pages` (modul `cache`; vytvořená
  s `maximumSize` 2000, nejdřív se odstraní nejdéle nepoužité), stránka jako serializovaný
  řetězec (~22 tis. znaků, ~45 kB haldy; celkem až ~90 MB), při vrácení znovu parsovaná
  `parse-xml`. Po restartu prázdná. Ruční vyprázdnění:
  `cache:clear("balbin-miscellanea-pages")` (jako admin přes REST).
- Hlavička `X-Page-Cache`: `miss` (vykresleno a uloženo), `hit`, `bypass`, `denied` (bez
  přístupu, oddíl Přihlášení).
- Měřeno 2026-12-13 (8091): `miss` jako dřív (0,8–1,6 s), `hit` 40–125 ms (samotné
  směrování `api.xql`, `api/version`, trvá 25–45 ms); stránka z cache je bajtově shodná
  s vykreslenou. První požadavek po změně modulu znovu přeloží `api.xql` a jeho moduly
  (jednou ~8 s).

### Velikost textu stránek rejstříků

Seznamy rejstříků (`…/people`, `…/noble-houses`, `…/places`, `…/organizations`) a stránky
hesel mají tlačítka lupy jako text (`pb-zoom`, blok `toolbar` v
`templates/balbin-blocks.html`; lupa z `toolbar.html` profilu potřebuje dokument a ve
frontmatteru šablon je vypnutá). `pb-zoom` (pb-components 3.6.8) nastavuje globální
`--pb-zoom-factor` na `<html>` a ukládá ho do `localStorage` (`pb-zoom-preference`), takže
velikost je společná s textem a zůstává mezi stránkami. `resources/css/balbin.css` nastavuje
velikost písma seznamu (`pb-split-list`) a hesla (`section.person`, `.place`,
`.organization`) na `calc(1em * var(--pb-zoom-factor))`; velikosti uvnitř jsou v `em`
(nadpisy tématu, sloupec popisků 9em, nadpisy výskytů). Mapa míst se nezvětšuje. Stránky
seznamů se poznají podle parametru `file` požadavku (`people`, `places`, `noble-houses`,
`organizations`).

### Písma

Text, poznámky, obsah, rejstříkový panel a stránky rejstříků používají **Libertinus Serif**
7.051 (SIL Open Font License 1.1, hostováno v `resources/fonts/libertinus/` s `OFL.txt`;
licence dovoluje písmo přibalit k aplikaci a šířit s ní, nesmí se prodávat samostatně
a upravená verze se nesmí jmenovat Libertinus). Rozhraní (menu, lišta, formuláře, nadpisy
stránek mimo text) zůstává v Albert Sans z motivu.

- rodina je uvedena v `config.json`, `theme.fonts.content.family`
  (`--jinks-content-font-family`, kterou `pb-view` používá pro text
  a `--pb-footnote-font-family` pro poznámky);
- řezy (`@font-face`, 400/600/700, antikva a kurzíva) deklaruje
  `resources/css/balbin.css` na úrovni dokumentu; tentýž soubor nastavuje písmo stránek
  rejstříků;
- nadpisy uvnitř `pb-view` dostávají písmo textu v `resources/odd/balbin.css` (`#view`),
  viz `docs/gotchas.md`;
- tisk (paged.js) nenačítá `resources/css/balbin.css` ani písmo motivu pro text:
  `resources/odd/balbin.css` deklaruje řezy znovu (`@font-face` na začátku, působí jen
  v tisku) a nastavuje `--balbin-print-font` (text, poznámky, nadpisy, živá záhlaví,
  rejstříky). PDF vkládá jen Libertinus Serif.

Jiné písmo: nahradit soubory v `resources/fonts/libertinus/` (nebo přidat složku),
pravidla `@font-face` v obou souborech CSS, rodinu v `config.json`
a `--balbin-print-font`, pak přegenerovat.

### Šířka textu

`theme.content.max-width` (68ch) je šířka sazby při zobrazení obou bočních panelů;
`resources/css/balbin.css` přidá 12ch za každý skrytý panel. Okraj pro marginálie
(200px, od 769px) vyhrazuje samo `pb-view`, když text obsahuje `.margin-note`;
`resources/odd/balbin.css` je jen stylizuje. Vlevo má text okraj 4rem pro čísla stran
(`--balbin-page-gutter`, `padding-left` u `pb-view::part(content)`); 2rem nad dřívější
odstup se přičítají k šířce `pb-view`, takže šířka sazby zůstává.

### Tisk

Náhled tisku z base10 (`print-preview.html`, paged.js) vykresluje výstup `print`
z `balbin.odd`: jen hlavičku a text, stránkování originálu v hranatých závorkách, poznámky
pod čarou na stránce, marginálie vedle odstavce a za textem rejstříky osob, šlechtických
rodů, míst a organizací. Heslo rejstříku odkazuje na první výskyt na každé straně
originálu; stranu tisku A4 doplní `target-counter`. Pravidla stránky (`@page`, A4, živá
záhlaví) jsou v `resources/odd/balbin.css` (`@media print`). Vytvoření tiskového HTML trvá
asi 20 s.

Odstavce jsou zarovnané do bloku, poslední řádek vlevo, nadpisy na střed; u odstavce
rozděleného zlomem stránky je do bloku zarovnaný i řádek před zlomem (`docs/gotchas.md`).

Čísla stran hesla rejstříku jdou v pořadí textu, oddělená čárkou (text z ODD). Více stran
originálu na jedné straně A4 dává stejné číslo; `resources/scripts/balbin-print.js`,
načtený na konci tiskového HTML (parametr `script` modelu `text`), registruje handler
paged.js, který tyto duplicity po rozložení stránek odstraní. Postranní panel (rejstřík,
faksimile) odstraňuje ze stránky náhledu tisku `resources/scripts/balbin.js`.

Sazba tisku: protilehlé stránky s úzkým vnitřním okrajem (20 mm, číslo strany v jeho horním
rohu) a širokým vnějším okrajem (50 mm) pro marginálie; živé záhlaví s názvem publikace na
levých stranách a aktuální kapitolou (zkrácenou výpustkou) na pravých; každá kapitola
(`h1.chapter-head`) na nové straně; čísla poznámek u poznámky v horním indexu; pevná
mezera za jednopísmennými předložkami a spojkami (`balbin-print.js`, před rozložením).

Pro testování tisku obsahuje `_data/text/miscellanea-decas-ii-liber-i-00-19.test.xml`
jen předmluvu a kapitoly I–III (13 stran originálu): celý dokument se v paged.js vykresluje
dlouho. `generate` ho zkopíruje do aplikace spolu s ostatními texty
(`…/print/miscellanea-decas-ii-liber-i-00-19.test.xml?odd=balbin.odd`).

Tisk lze zkontrolovat bez uživatelského rozhraní prohlížeče: `.\scripts\print-pdf.ps1`
(Git Bash: `sh scripts/print-pdf.sh`) načte tiskové HTML se styly náhledu tisku a polyfillem
paged.js ve verzi pb-components aplikace (`context.json`) v headless Edge nebo Chrome,
počká, až paged.js doběhne, a zapíše `build/print/<dokument>.pdf` (testovací dokument:
18 stran asi za 8 s). Volby: `-Document`, `-Out`, `-Port`, `-Browser`, `-Timeout`;
nápověda přes `-Help` / `--help`. Potřebuje běžící instanci, Node 22+ a Edge nebo Chrome.
`.\scripts\generate.ps1 -PrintPdf` (Git Bash: `PRINT_PDF=1 sh scripts/generate.sh`)
vytiskne testovací dokument jako 6. krok, po kontrolách; selhání dává návratový kód 1.

### Nahrání dat (text, rejstříky) přes xst

`generate` vkládá data do čisté instance. Pro výměnu jen dat v běžícím datovém balíčku
(vývojovém nebo produkčním) připraví `upload-data` kopie stejně (`src/run/prepare-data.xpl`, do
`build/upload/<cíl>/data`) a nahraje je nástrojem [xst](https://github.com/eXist-db/xst)
(`npm install -g @existdb/xst`, vyzkoušeno s 4.1.2):

| Část | Lokální soubory | Kolekce |
|---|---|---|
| `text` | `_data/text/*.xml` bez `*.test.xml` (s `-WithTest` / `--with-test` i testovací dokument) | `<DATA_COLLECTION>` (výchozí `/db/apps/balbin-miscellanea-data/data`) |
| `registers` | `_data/entities/`: `persons.xml`, `noble-houses.xml`, `places.xml`, `organizations.xml` | `<DATA_COLLECTION>/registers` (`$config:register-root`) |

Aplikace čte všechny soubory rejstříků pod `data/registers` datového balíčku (podle prvku
nebo `xml:id` záznamu, `docs/gotchas.md`); `standOff` textového dokumentu se nepoužívá.
Dokumenty stejného jména se nahradí (vlastník a oprávnění zůstanou; nové dokumenty dostanou
`admin`/`dba`, `rw-r--r--`); eXist-db je při uložení indexuje podle `collection.xconf`
datového balíčku, reindexace ani kompilace ODD nejsou potřeba. Po nahrání skript data
znovu uzavře (`xst execute`, oddíl Přihlášení).

Dva účty, každý pro jeden skript (rozhodnutí uživatele, 2026-12-14): `install-packages`
instaluje XAR jako admin (DBA), `upload-data` nahrává dokumenty jako redaktor (člen skupiny
`tei`, např. `redaktor` z `balbin-users`). Redaktor zapisuje do uzavřených
kolekcí a nahrazuje dokumenty díky skupině `tei` (`rwxrwx--x`, `rw-rw----`); nové
dokumenty patří redaktorovi (skupina `tei`, primární skupina účtů), takže je smí uzavřít.

```powershell
.\scripts\upload-data.ps1                                   # vše do .env.local (localhost:8091)
.\scripts\upload-data.ps1 -Part registers -DryRun           # co by se nahrálo
.\scripts\upload-data.ps1 -Target production -Part text     # text do .env.production
```

Git Bash: `sh scripts/upload-data.sh --target production --part registers`. Nápověda:
`-Help` / `--help`.

Připojení je soubor env v kořeni repozitáře, `.env.<cíl>` (`-Target`, výchozí `local`;
nebo `-EnvFile`), který čte xst (`--config`):

```ini
EXISTDB_SERVER=https://edition.example.org   # schéma, hostitel, port; xst přidá /exist/xmlrpc
ADMIN_USER=admin                              # install-packages (DBA)
ADMIN_PASS=
EDITOR_USER=redaktor                          # upload-data (člen tei)
EDITOR_PASS=
DATA_COLLECTION=/db/apps/balbin-miscellanea-data/data   # nepovinné (čte skript)
```

Bez `ADMIN_USER` nebo `EDITOR_USER` vezme skript `EXISTDB_USER`, `EXISTDB_PASS` (soubory
env z doby před 2026-12-14). Skript předá účet xst jako proměnné `EXISTDB_USER`,
`EXISTDB_PASS` jeho prostředí, které mají přednost před souborem (`docs/gotchas.md`),
a vypíše ho (`account: …`).

`.env.local` míří na vývojovou instanci (admin `admin` s prázdným heslem, redaktor
`tei`/`simple`); `.env.production` má
zástupné hodnoty (`CHANGE-ME`, skript je odmítne), které vyplní uživatel. Soubor env
s `APP_COLLECTION` (kolekce aplikace, používaná před datovým balíčkem) skript odmítne
(návratový kód 2). Příkazy, které skript spouští, po částech (s účtem redaktora
v `EXISTDB_USER`/`EXISTDB_PASS`, `EXISTDB_SERVER` shellu odstraněna, `docs/gotchas.md`):

```powershell
xst upload --config .env.production -v build\upload\production\data /db/apps/balbin-miscellanea-data/data -i *.xml -e *.test.xml
xst upload --config .env.production -v build\upload\production\data\registers /db/apps/balbin-miscellanea-data/data/registers -i *.xml
xst execute --config .env.production -f build\upload\production\set-data-permissions.xq
xst ls --config .env.production -l /db/apps/balbin-miscellanea-data/data/registers
```

### Instalace balíčků přes xst

`install-packages` sestaví oba XAR přes `ant` (jako `generate`) a nainstaluje je přes xst
(`xst package install local-files`) do instance z env souboru, nejdřív datový balíček,
potom aplikaci:

| Balíček | Zdroj | XAR |
|---|---|---|
| datový balíček | `apps/balbin-miscellanea-data` (data v `data/` z `generate`) | `build/balbin-miscellanea-data-<verze>.xar` |
| aplikace | `apps/balbin-miscellanea` | `build/balbin-miscellanea-<verze>.xar` |

Verze se bere z `expath-pkg.xml`. Env soubor je stejný jako pro `upload-data`
(`.env.<target>`, `-Target` / `--target`, výchozí `local`; nebo `-EnvFile`); účet je
`ADMIN_USER`/`ADMIN_PASS` (jinak `EXISTDB_USER`/`EXISTDB_PASS`) a musí být DBA (jiné xst
odmítne). Volby: `-Part all|data|app|users`, `-NoBuild` (nainstaluje XAR
z `build/`), `-WithTest` (testovací dokument v XAR datového balíčku), `-Force` (znovu nainstaluje stejnou verzi), `-DryRun` (sestaví, ukáže
příkazy, nepřipojuje se); v Git Bash `--part`, `--no-build`, `--with-test`, `--force`, `--dry-run`.
Nápověda: `-Help` / `--help`.

```powershell
.\scripts\install-packages.ps1                                # sestaví oba, instalace do .env.local
.\scripts\install-packages.ps1 -Part app -Force               # znovu sestaví a nainstaluje jen aplikaci
.\scripts\install-packages.ps1 -Target production -DryRun     # sestaví, ukáže příkazy pro .env.production
.\scripts\install-packages.ps1 -Target production -Part users # účty, jednou na novém serveru
```

- `-Part users` / `--part users` nainstaluje jen balíček účtů
  `_data/users/balbin-users.xar` (oddíl Přihlášení; nesestavuje se, není v gitu, obsahuje
  hesla). Na nový server patří před data: data jsou uzavřená všem kromě skupiny `tei`
  a `upload-data` potřebuje účet redaktora. Jeho `post-install.xql` vytvoří jen skupiny
  a uživatele, kteří neexistují: hesla změněná na serveru zůstanou (i s `-Force`) a změněné
  heslo nebo skupiny v balíčku se k existujícímu účtu nedostanou. Není součástí `all`
  (instaluje se jednou na server). Před datovým balíčkem ho instaluje i `generate`.

- xst přeskočí balíček, jehož verze už je nainstalovaná (hláška „is already installed“,
  návratový kód 0); s `-Force` ho odinstaluje, odstraní a XAR nainstaluje znovu.
- Skript odmítne sestavit datový balíček, když `data/` nebo `data/registers/` neobsahuje
  žádné XML (nejdřív spustit `generate`): jeho XAR by datovou kolekci nahradil prázdnou.
- Testovací dokument tisku (`data/*.test.xml`, dává ho tam `generate`) se do XAR
  datového balíčku nedostane (`ant -q -Dexclude.test=true`, `build.xml` datového
  balíčku), stejně jako u `upload-data`: nesmí se dostat na produkční server (rozhodnutí
  uživatele, 2026-12-14). `-WithTest` / `--with-test` ho přidá. S `-NoBuild` se XAR,
  který ho obsahuje (např. sestavený `generate`, který ho kvůli kontrolám tisku ponechává),
  bez `-WithTest` odmítne (návratový kód 2). Instalace datového balíčku nahradí jeho
  kolekci, takže dříve nainstalovaný testovací dokument ze serveru zmizí.
- Skript odmítne také data datového balíčku, která neodpovídají `_data` (návratový kód 2,
  výpis rozdílů): kopie chybí nebo je starší než její soubor v `_data/text` či
  `_data/entities`, kopie nemá soubor v `_data` (např. přejmenovaný dokument, který
  zůstal po `generate` z doby před 2026-12-14, kdy se staré kopie nemazaly), s `-NoBuild` XAR starší než data. `_data`
  do datového balíčku kopíruje jen `generate`: po nové dodávce by jinak XAR nainstaloval
  předchozí text a přejmenovaný dokument by byl dvakrát, jakmile ho `upload-data` přidá pod
  novým názvem (zjištěno 2026-12-14). `*.test.xml` se neporovnává.
- Instalace datového balíčku nahradí data nahraná mezitím přes `upload-data` (oddíl Dva
  balíčky).
- Po datovém balíčku skript uzavře data anonymním uživatelům (`xst execute`, oddíl
  Přihlášení); instalace je nechá čitelná pro `guest` (`rw-rw-r--` z `repo.xml`).

Spouštěné příkazy (s účtem správce v `EXISTDB_USER`/`EXISTDB_PASS`, jako v `upload-data`):

```powershell
xst package install local-files --config .env.production apps\balbin-miscellanea-data\build\balbin-miscellanea-data-0.1.0.xar --verbose
xst package install local-files --config .env.production apps\balbin-miscellanea\build\balbin-miscellanea-0.2.0.xar --verbose
xst execute --config .env.production -f src\xquery\set-data-permissions.xq
```

### Změna ODD v běžící instanci

Nahrajte ODD (a stejně tak `resources/odd/balbin.css`, `Content-Type: text/css`, pokud se
změnil: kompilace ho kopíruje do `transform/balbin.css`) a zkompilujte (jako `tei`):

```sh
curl -u admin: -X PUT -H 'Content-Type: application/xml' --data-binary @apps/balbin-miscellanea/resources/odd/balbin.odd \
    http://localhost:8091/exist/rest/db/apps/balbin-miscellanea/resources/odd/balbin.odd
curl -u tei:simple -X POST http://localhost:8091/exist/apps/balbin-miscellanea/api/actions/fix-odds
```

Ostatní vlastní soubory: `npx -y @teipublisher/jinks-cli@2.6.0 watch` ve složce aplikace
(čte `.existdb.json`) nebo `PUT` přes REST. Změna `config.json` vyžaduje `generate`.

## Předchozí verze

`V:\Projekty\Github\Daliboris\balbin-miscellanea\balbin-miscellanea-web-*` (TEI
Publisher 9 / raný Jinks): koncept; převzato: názvy rejstříků (`noble-houses`,
`organizations`), zobrazení po stranách, barvy osob, rodů a míst.
