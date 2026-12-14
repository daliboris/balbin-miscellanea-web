<!-- source-version: 2026-12-14T12:31:56 -->
# Úskalí

Věci, které nejsou vidět z kódu, a předpoklady, na které je třeba pamatovat. Mnohem více
o Jinks, eXist-db a Dockeru je v `V:\ai\Claude\kramarske-pisne\docs\gotchas.md` (česky).
Servery, certifikáty a zabezpečení připojení: `docs/gotchas.local.cz.md`.

## Data

- **`_data` obsahuje i soubory, které edice nedodává**: `users/balbin-users.xar`
  (balíček účtů, používá se i pro produkci, proto ne pod `docker/`) a `design/`. Fáze
  `collect` skriptu `build-edition` jen kopíruje své výsledky (`text/`, `entities/`),
  `_data` nikdy nevyprazdňuje; ruční nahrazení `_data` „jako celku“ by je smazalo. Obojí
  je mimo git (`_data/` se ignoruje).

- **`organizations.xml` má kořen `xml:id="pb-nobleHouses"`**, stejně jako
  `noble-houses.xml` (kopírování při exportu). Kód, který hledá rejstřík podle id jeho
  souboru (`id('pb-organizations')` v `teipublisher.odd`, `registers-api.xql`), pro
  organizace nic nenajde. Aplikace proto hledá záznamy podle prvku (`tei:org`,
  `tei:personGrp`) nebo podle `xml:id` záznamu ve všech rejstřících; data se nemění.
- **Prvek odkazu ne vždy odpovídá typu záznamu** (stav 2026-12-07): `persName type="noble"`
  odkazuje 850× na rod, 101× na osobu; `persName type="person"` 3× na rod; `placeName` 35×
  na organizaci; `orgName` 2× na místo. Asi 70 jmen nemá `@key`, dva klíče v rejstřících
  chybějí. `balbin.odd` hledá `@key` ve všech rejstřících a odkazuje do rejstříku
  nalezeného záznamu.
- **Dokument textu nese všechny záznamy rejstříků ve vlastním `standOff`** (kopie
  `_data/entities`). Aplikace používá soubory rejstříků (`data/registers`); `standOff` se
  nezobrazuje.
- `pb/@facs` obsahuje čtyři tokeny `EXEMPLÁŘ:id-grafiky`; faksimile NKP má jiné číslování
  úvodních stran, takže strana 2 ONB je obrázek 6 NKP – podle dat správně.
- **Data jsou serializována s odsazením a významné mezery jsou výslovné** (`seg`,
  `placeName` … s `xml:space="preserve"`). Ve smíšeném obsahu se odsazení mezi prvky
  (`</persName>⏎   <seg>, který`) v HTML zobrazilo jako mezera před interpunkcí
  („Práżyce , který“). Krok 1 `src/run/prepare-data.xpl` odstraňuje z kopií textové uzly jen
  z bílých znaků se zalomením řádku mimo `xml:space="preserve"`.
- **Duplicitní `xml:id`** (stav 2026-12-07): `wikidata-Q10857388` dvakrát
  v `persons.xml`, `wikidata-Q339592` jako osoba i rod ve `standOff` textu,
  `per.div-10.01.p-01.01` 45× v textu. eXist-db je zapisuje do logu; `src/run/prepare-data.xpl` (krok 2)
  dává každému dalšímu výskytu příponu `-dup2`, `-dup3` … (pro testování; data je třeba
  opravit u zdroje).
- Záznamy rejstříků bez jména: `wikidata-Q113991050` (osoby, jen poznámka „příjmení“),
  `wikidata-Q49280736` (místa). Tištěný rejstřík místo jména použije text prvního výskytu.
  V seznamech rejstříků jsou jen pod „vše“ (prázdný odkaz: bez jména není počáteční
  písmeno).
- `hi/@rendition` je `italic` bez `#`; `useSourceRendition` ho ignoruje, `balbin.odd` má
  vlastní model.
- **Kopie v databázi obsahují pevné mezery (U+00A0), které `_data` nemají** (2026-12-13):
  krok 4 `src/run/prepare-data.xpl` jich do českého textu
  `miscellanea-decas-ii-liber-i-00-19.full.xml` vloží 7 394 (samotná `_data` už mají 4).
  Lucene (`NoDiacriticsStandardAnalyzer`) dělí slova na U+00A0 stejně jako na mezeře: fráze
  `"v Praze"` zadaná s obyčejnou mezerou najde `v Praze` s pevnou mezerou a shoda pokryje obě
  slova (ověřeno ve vývojové instanci). XQuery, které porovnává text přes `contains()` nebo
  `=`, musí psát `'&#160;'` (nebo `translate(., '&#160;', ' ')`); v eXist-db 6.4.1 vyvolal
  `codepoints-to-string(160)` v predikátu XPTY0004 (chyba kardinality), znaková reference
  funguje.
- **Pravidla pevných mezer jsou heuristiky** (`src/xslt/nonbreaking-spaces-rules.xsl`):
  řadová číslovka se předpokládá jen před slovem s malým písmenem (`1620. Viz` končí větu);
  panovnická číslovka jsou římské číslice z I, V, X za slovem s velkým písmenem
  (`Karel IV.`), takže `Viz V. Novotný` by dostalo mezeru před `V.`. Latina v českých
  odstavcích bez `xml:lang` (názvy v `bibl resp="#ed"`, kurzívní citáty) dostane česká
  pravidla; neškodí to, ale není to záměr. Rejstříky (`_data/entities`) pevné mezery
  nedostanou: jejich jména se porovnávají a řadí.
- **Kopie označují Balbínovy odkazy jako latinské**: `tei:bibl[@resp = '#bb']` bez
  `xml:lang` dostanou `xml:lang="la"` (krok 3), aby je krok 4 vynechal; 405 odkazů
  v `…full.xml` jsou zkrácené latinské citace (`T. 3.`, `Okols. T. 3. in Zarembis.`).

## Jinks a generovaná aplikace (Jinks `f81bc1b8`, CLI 2.6.0, eXist-db 6.4.1)

- **Po `jinks create` je aplikace stejné verze už nainstalovaná;
  `repo:install-and-deploy-from-db` pak XAR ze zdrojů přeskočí** („already installed.
  Skipping.“ v `expath-repo.log`), takže vlastní soubory a data nedorazí. Skripty před
  instalací volají `repo:undeploy` + `repo:remove`.
- **Nové ODD v `odds` se po `jinks update` nezkompiluje.** `post-install.xql` z XAR
  používá `generated-config.xql` z doby před aktualizací (bez nového ODD) a aktualizace
  nespouští instalační skripty; v `pm-config.xql` pak ODD chybí a dokumenty se bez chyby
  vykreslí přes `teipublisher.odd`. `POST api/odd` zkompiluje transformace, ale
  `pm-config.xql` nepřestaví; akce `fix-odds` (`POST api/actions/fix-odds`, skupina `tei`)
  udělá obojí. Skripty ji volají po aktualizaci.
- **Každá specifikace API registrovaná v `api` potřebuje globální `security`** (jako
  `registers-api.json`); bez ní roaster selže na všech jejích cestách s `XPTY0004`
  v `auth.xql` (`array:for-each` na prázdné sekvenci).
- **Strana ležící celá uvnitř jednoho odstavce má fragment s kořenem v tomto `p`** (zlom
  strany uvnitř odstavce před stranou i za ní; strana 118 úplného textu): neuplatní se
  model rejstříku u `div` ani u `TEI` a panel ukazoval text strany. `balbin.odd` má stejný
  model rejstříku u `p` (jen když fragment neobsahuje `div`); všech 119 + 13 stran vrací
  seznamy (ověřeno přes `api/parts`, 2026-12-09).
- **Při zobrazení po stranách vykresluje postranní rejstřík model `div`, ne `TEI`**
  (`pb-view` v `register-blocks.html` v režimu `register`). V `balbin.odd` jsou přepsány
  oba. Fragment stránky neobsahuje prvek `text`: klíče se sbírají přes `root(.)//*[@key]`.
- **`collection(…)/id(@key)` v parametru ODD nefunguje**: uvnitř kroku cesty je kontextem
  uzel dokumentu kolekce, takže `@key` je prázdné. Klíč nejdřív navažte:
  `let $key := @key return collection(…)/id($key)`.
- **`$global:register-root` (`odd-global.xqm`) závisí na cestě načtení volajícího modulu**
  (`system:get-module-load-path()`, kořen = cesta před `/modules`). Při volání z REST vrací
  `/data/registers`. `balbin.odd` odvozuje rejstříky ze zdrojového dokumentu
  (`…/data/registers` vedle `document-uri(root($parameters?root))`).
- **`balbin.odd` hledá datovou kolekci podle prvního segmentu `/data` v URI dokumentu**
  (`replace(…, '^(.*?/data)/.*$', '$1')`, `substring-after(…, '/data/')` pro cestu
  dokumentu v odkazech a v URL manifestu). S datovým balíčkem je URI
  `/db/apps/balbin-miscellanea-data/data/…`: `-data` není segment `/data`, takže to dál
  funguje. Cesta kolekce se segmentem `/data/` před datovou kolekcí (nebo datový balíček
  přejmenovaný tak, aby končil na `/data`) by rozbila odkazy, rejstříky v textu a URL
  manifestu IIIF.
- `index.xql` (`base10` a týž soubor v datovém balíčku) při indexaci
  `data/landing/landing.xml` zapisuje `WARN … facet 'feature' … id()`:
  `data/taxonomy.xml` neexistuje. Neškodné.
- **Kompilátor ODD řadí modely bez predikátu za všechny modely s predikátem**, bez ohledu
  na jejich pořadí (a z několika vezme první). Model pro jeden výstup (`output="print"`)
  bez predikátu proto prohraje s obecným modelem s predikátem (`@facs`); dejte mu
  `predicate="true()"`.
- **Model `TEI` pro tisk musí zůstat `document`** (vytváří `<html>` s `<head>`, do něhož API
  vkládá odkazy na styly). Rejstříky tisku jsou proto v modelu `text` (`<body>`); obsah
  `TEI` je omezen na `(teiHeader, text)`, jinak se tiskne `facsimile` (512 obrázků)
  a `standOff` (kopie rejstříků).
- **Styly textu patří do rendition ODD** (`resources/odd/balbin.css`): `pb-view` vykresluje
  do shadow DOM a načítá jen `transform/<odd>.css`, který kompilátor sestaví ze souborů
  v `rendition/@source` (vloží je) a z `outputRendition`; soubory ze `styles`
  v `config.json` působí jen na stránku kolem.
- **i18next prochází jmenné prostory před jazyky**: při `locale-fallback-ns="app registers
  landing-page balbin"` vyhraje anglický klíč z `app` nebo `registers` nad českým
  z `balbin` („People“, „Places“ v menu). Čeština pro klíče jiného jmenného prostoru patří
  do jeho vlastního `resources/i18n/<ns>/cs.json` (nové soubory, nejsou v `.jinks.json`).
- **Každý jmenný prostor z `locale-fallback-ns` se načítá nejprve z `locales`
  (`resources/i18n/<ns>/<lng>.json`, relativně ke stránce, tedy `people/resources/…` na
  stránkách rejstříků; controller ho obslouží), potom z `i18n/` pb-components na CDN
  (i18next-chained-backend); každé nenalezení je v konzoli 404.** Profil `landing-page`
  deklaruje jmenný prostor `landing-page`, ale žádné soubory nedodává a na CDN není také,
  proto prázdné `resources/i18n/landing-page/{cs,en}.json` (vlastní soubory). `common` se
  do XAR kopíruje jen při `ant xar-local` / `npm run build` (z `node_modules`); prosté
  `ant` skriptů ho vynechá, takže `common/<lng>.json` zůstává neškodnou 404, po níž přijde
  kopie z CDN. Prázdné `{}` pro `common` by překlady z CDN skrylo (vyhrává první backend,
  který odpoví).
- **`pb-tify` (Tify 0.28 v pb-components 3.6.8) čte jen IIIF Presentation 2.** Zobrazuje
  manifest (`pb-facs-link`: `facs` = URL manifestu, `order` = plátno od 1); `rendering`
  plátna se posílá jako `pb-refresh`, takže text následuje prohlížeč. Manifesty generuje
  `bm:manifest`.
- Přepínač exempláře zůstává v panelu nástrojů (připojeno k bloku `toolbar`). Přesun do
  záložky faksimile by vyžadoval přepsat celý blok `after` (`template!`), tj. zkopírovat
  záložky profilů `iiif` a `registers`; vyzkoušeno a na přání uživatele vráceno
  (2026-12-07).
- **`pb-select-feature` ukládá pořadí vybrané položky do parametru URL pojmenovaného podle
  `name`** (`?facsimile=0`) a do téhož stavu vkládá `properties` položky. Při
  `name="witness"` index přepsal vlastnost `witness` až do první volby: při prvním načtení
  `pb-tify` žádal `api/manifest/0/…` („Error loading IIIF manifest: Not Found“). Přepínač
  se proto jmenuje `facsimile` a `balbin.odd` přijímá jen `ONB` nebo `NKP` (cokoli jiného,
  např. ze starého odkazu s `witness=0`, znamená ONB).
- **`pb-tify` (pb-components 3.6.x) může vytvořit prohlížeč Tify dvakrát**: `_initViewer` se
  volá při prvním `pb-show-annotation` z `pb-facs-link` a znovu po `pb-page-ready`. Když
  anotace přijde dřív, druhé volání zničí prohlížeč během načítání a do stejného kontejneru
  připojí nový; podle načasování faksimile zůstala prázdná nebo Tify hlásil „Error loading
  info file for page 1: Network Error“ (obrazové služby odpovídají).
  `resources/scripts/balbin.js` obaluje `_initViewer` (úprava v `customElements.define`,
  před upgradem; `whenDefined` přijde pozdě) a přeskočí ho, dokud prohlížeč zobrazuje
  stejný manifest. Přeskočí ho také před `pb-page-ready`: endpoint `pb-tify` nastavuje
  pbMixin až tehdy, takže první volání sestavilo manifest jako
  `<host>/undefined/api/manifest/…` a Tify ho žádal (404).
- **Záložka faksimile je zpočátku skrytá, takže Tify (OpenSeadragon) startuje v kontejneru
  nulové velikosti** a z ní spočítá výchozí výřez: obrázek ležel mimo viditelnou oblast,
  dokud se neklikl „Reset“. Postranní panel skrytý přepínačem má šířku 0 také: stránka
  otevřená mezitím byla po zobrazení panelu o desítky pixelů vpravo; nepomohl ani reset po
  zobrazení, protože sloupec mřížky roste postupně (přechod v `layouts.css`). Při
  zobrazeném panelu Tify při změně stránky zachovává přiblížení i polohu, proto
  `resources/scripts/balbin.js` dělá totéž pro skrytý panel: po každé změně pohledu
  (`animation-finish`) ukládá výřez, dokud je `pb-tify` vidět, a když jeho velikost vzroste
  z nuly, výřez znovu použije (`fitBounds`), hned a po ustálení velikosti (250 ms,
  `ResizeObserver`). Bez uloženého výřezu (první zobrazení záložky) volá `resetScan` Tify.
  Dvě pasti, nalezené až v prohlížeči (Edge bez okna přes protokol DevTools): `pb-tify` má
  `display: inline`, takže jeho vlastní velikost (`clientWidth`, `ResizeObserver`) je vždy 0
  a velikost se musí brát z jeho `_container`; a výchozí
  `optionsResetOnPageChange: ['pan']` Tify posouvá výřez na každé nové stránce k hornímu
  nebo levému okraji, proto ho skript vyprázdní, aby se poloha zachovala.
- **`pb-view` (pb-components 3.6) si samo vyhrazuje pravý okraj 200px, když text obsahuje
  `.margin-note`** (`#view:has(.margin-note)`, od 769px), a pod touto šířkou poznámky
  skrývá. Vlastní `padding-right` pro marginálie okraj zdvojil a při zobrazení obou bočních
  panelů zbylo na text 165px.
- **`pb-view` při `pb-zoom` (`--pb-zoom-factor`) násobí hodnoty v em, které se už vztahují
  ke zvětšenému textu**, takže rostou dvakrát: značky poznámek pod čarou
  (`calc(--pb-footnote-font-size * zoom)`, motiv `0.9em`) a řádkování
  (`calc(--pb-content-line-height * zoom)`, motiv `150%`). Jeho `.margin-note` má
  `font-size: small`, která neroste vůbec. `resources/odd/balbin.css` je přepisuje přes
  `#view` / `:host #view` (vlastní pravidla `pb-view` mají stejnou specificitu a v kaskádě
  přicházejí později): značka `smaller`, řádkování bez násobení, marginálie v `em`.
  Proměnná motivu `--jinks-footnote-font-size` zůstává: používají ji bez násobení čísla
  poznámek a tisk. Pravidla pro `#view` na tiskový výstup nepůsobí (není v `pb-view`).
- **paged.js (náhled tisku) převádí jen samostatné selektory `::footnote-call`
  a `::footnote-marker`** (na `[data-footnote-call]::after` a `[data-footnote-marker]::marker`)
  a složené, např. `.print-edition ::footnote-call`, bez hlášení zahodí. CSS z ODD je v náhledu
  před `print.css`, proto `resources/odd/balbin.css` píše převedené selektory
  s `.print-edition`, aby vyhrály. `print.css` z base10 čísluje poznámky přes
  `counter(footnote)` (obejití chyby Prince), což v paged.js dávalo všem poznámkám strany
  stejné číslo; paged.js je počítá v `footnote-marker`. paged.js také kreslí číslo v textu
  s `font-variant-position: super` (malé glyfy horního indexu), které při stejné
  `font-size` vypadá mnohem menší než číslo u poznámky.
  Zahazuje i pravidla s `::before` v CSS z ODD a také pravidla s kombinátorem sousedního
  sourozence `+` (`.footnote .tei-p + .tei-p`; po zpracování CSS v paged.js chybí
  v `document.styleSheets`, bez chyby): `:not(:first-child)` funguje. Poznámka (`[data-footnote-marker]`,
  `display: list-item`) s `list-style-position: outside` potřebuje pro číslo `margin-left`:
  vnější marker leží za hranicí rámečku, s `padding-left` ho proto ořízne
  `overflow: hidden` prvku `.pagedjs_footnote_content`. V tiskovém výstupu
  jsou odstavce poznámky `span.tei-p`, ne `p`. Oblast poznámek dostává bezpatkové písmo motivu (`@footnote`
  v `print.css`), proto si poznámky nastavují `--balbin-print-font` samy.
- Tify 0.28 začíná plátnem 1, pokud manifest nemá `startCanvas`
  (`sequences[0].startCanvas`; `pb-tify` počáteční stránku nepředává), a toto plátno načte
  dřív, než `pb-tify` přejde na `order` první strany (zde plátno 5). `bm:manifest`
  nastavuje `startCanvas` na plátno první strany textu.
- **`paper-dropdown-menu` počítá text vybrané položky jen při změně výběru**:
  `pb-select-feature` zobrazoval klíč i18n (`balbin.witness-onb`), dokud nebyla vybrána jiná
  položka, protože první výběr proběhne před načtením překladů.
  `resources/scripts/balbin.js` ho po `pb-i18n-update` přepočítá.
- `jinks update` aplikace hlásí `conflict` u `modules/navigation-tei.xql` (zobrazení po
  kapitolách; `editable`, vlastní verze zůstává) a u `resources/odd/teipublisher_odds.xsd`
  (lokálně nezměněn od 2026-12-07; nejspíš hash XML, viz níže; neškodné). `jinks update`
  datového balíčku hlásí `conflict` u `collection.xconf` (vlastní pole pro `personGrp`,
  `org`, `initial`) a `index.xql` (`idx:register-initial`, `idx:initial`); vlastní verze
  zůstávají. `collection.xconf` a `index.xql` aplikace jsou od 2026-12-13 ve vygenerované
  podobě a konflikt nehlásí.
- **Hashe souborů XML v `.jinks.json` nejsou hashe lokálního souboru**: nezměněný
  `collection.xconf` datového balíčku měl jiný SHA-256 než jeho záznam (generátor hashuje
  to, co serializuje na serveru). Zda se lokální soubor XML shoduje s vygenerovaným, ukáže
  jen `jinks update` (konflikt, nebo ne), ne `sha256sum`. U `index.xql` (text) hashe
  sedí.
- **Šablonový systém (`jinks-templates` 1.4.2) nic necachuje; každá stránka za něj platí
  ~0,6–0,7 s** (zdroj `content/templates.xqm` lokálního repozitáře
  `e-editiones/jinks-templates`, shodný s nainstalovaným; měřeno 2026-12-13 na 8091, fáze
  `tmpl:process` měřeny zvlášť, medián z 5):
  - každé `tmpl:process` (`vapi:html`, `vapi:view`) rozloží šablonu regexem na tokeny,
    parsuje ji, projde řetězec `extends` (stránka → `layouts/content.html` →
    `layouts/base.html`), znovu parsuje všechny soubory z `templating.use` a každý statický
    `[% include %]`, vygeneruje XQuery (~1100 řádků na stránku) a přeloží a spustí ho přes
    `util:eval`. Mezi požadavky se neuchovává ani AST, ani vygenerovaný kód.
  - prázdná stránka s `extends base.html`: 0,63 s (parsování 340 ms, generování 100 ms,
    eval 190 ms); `people.html` 0,74 s (380 / 130 / 190), tedy téměř celá stránka seznamu;
    `person.html` 1,17 s, z toho ~0,7 s šablonový systém a ~0,47 s vlastní kód uvnitř evalu
    (předchozí / následující heslo, transformace ODD, výskyty). Minimální šablona
    s prázdným kontextem trvá 7 ms.
  - parsování neroste lineárně s velikostí: `base.html` (8,4 tis. znaků) 164 ms,
    `menu.html` (7,9 tis. znaků) 52 ms (nejspíš rekurzivní `tmpl:lookahead`, který pro každý
    blok prochází zbytek tokenů).
  - soubory z `templating.use` (`context.json`: `iiif-blocks.html`, `register-blocks.html`,
    `balbin-blocks.html`) se parsují při každém volání: ~57 ms na stránku; vlastní
    `balbin-blocks.html` sám 28 ms.
  - to vše je kód profilů (`.jinks.json` uvádí layouty, `menu.html`, `toolbar.html`,
    šablony stránek a bloky kromě `balbin-blocks.html`); oprava patří do `jinks-templates`
    (např. cachování vygenerovaného kódu pro šablonu, který závisí jen na šabloně, blocích
    a klíčích kontextu).
  - měření mimo aplikaci: dotaz importující `lib/api/view.xql` musí být uložen v `modules/`
    aplikace a sám nejdřív importovat `pm-config.xql`; `view.xql` ho importuje jako
    `at "pm-config.xql"`, což se vyřeší jen proto, že `api.xql` modul už načetl (dotaz
    poslaný přes REST POST nebo uložený v `/db/tests` selže s XQST0059).
- **Cache stránek (`modules/page-cache.xql`, 2026-12-13)**, podrobnosti v
  `docs/development.md`:
  - její trasy v `page-cache.json` jsou kopie tras profilů (stejné vzory vyhrávají pořadím
    specifikací, ne sloučením); aktualizace profilu, která změní parametry těchto tras,
    se nepřevezme, dokud se kopie neupraví.
  - zastaralá stránka se může vrátit, jen když stránka závisí na něčem mimo razítko:
    smazaný zdroj (nejnovější čas se nezmění), kolekce mimo `$pc:WATCHED` nebo data
    jiného balíčku. Pak pomůže `cache:clear`, případně restart.
  - XML komentář `<!-- -->` v šabloně nebo bloku skončí v každé stránce; poznámky pro
    vývojáře patří do komentářů šablony `[# … #]`.
  - první požadavek po nahrání modulu aplikace trvá ~8 s (eXist-db znovu přeloží `api.xql`
    se všemi importovanými moduly), s cache i bez ní.
- **`persistent` u `pb-popover` způsobí otevírání kliknutím** (pb-components 3.6.8,
  `firstUpdated`: `trigger = persistent ? 'click' : 'mouseenter'`). Uvnitř `<a href>`
  kliknutí zároveň následuje odkaz, takže bublina není vůbec vidět. Odkazy v textu
  používají pb-popover bez `persistent` (2026-12-13).
- **`pb-popover` s `remote` načítá obsah znovu při každém zobrazení** (pb-components
  3.6.8, `onShow` → `_loadRemoteContent`, načtený obsah si nepamatuje) a nahradí slot
  alternate textem odpovědi (tippy `allowHTML`). Endpoint `api/entity-popup/{key}` proto
  posílá `Cache-Control: private, max-age=600` (od 2026-12-14 `private`: obsah vyžaduje
  přihlášení), takže druhé najetí myší obslouží prohlížeč; změněné heslo se v otevřené stránce ukáže nejpozději za 10 minut. Popisek
  `dialogs.loading` z pb-components už končí „…“.
- **Cache stránek drží stránku pro každou množinu skupin uživatele** (od 2026-12-14; dřív
  jen pro `guest`): první čtenář stránky s danou množinou skupin čeká na vykreslení
  (dlouhá kapitola ~2,5–3 s), ostatní dostanou stránku z cache. Účet s jinými skupinami
  (např. `tei` + `redaction`) má vlastní položky. Obsah a bubliny se cachují jednou pro
  všechny čtenáře (`pc:cached#3`).
- **Přihlášení (2026-12-14, `docs/development.md`, oddíl Přihlášení)**:
  - data uzavírá jen `src/xquery/set-data-permissions.xq`. Neuzavře je instalace datového
    balíčku (`repo.xml` generovaný Jinks: `rw-rw-r--`, mód nejde nastavit v
    `config.json`), `jinks update` ani `xst upload` (nové zdroje `admin`/`dba`,
    `rw-r--r--`, ověřeno 2026-12-14). Datový balíček nainstalovaný ručně (správce
    balíčků, XAR bez skriptů) je **čitelný pro guest**, dokud dotaz neproběhne.
  - čtenář musí být ve skupině `tei`; účet jen v `redaction`, `administration`,
    `annotation` nebo `translation` neuvidí nic kromě úvodní stránky.
  - `index.html` čte `data/landing/landing.xml` datového balíčku: `landing/` musí zůstat
    čitelné a `guest` potřebuje `x` na uzavřené datové kolekci, aby se k němu dostal.
    `guest` nemůže datovou kolekci vypsat: `xmldb:get-child-resources` selže („Failed to
    retrieve child resources“, úvodní stránka odpovídala err:XPTY0004, dokud
    `pc:modified` nekontroloval `sm:has-access`).
  - stránky, které nevedou přes `page-cache.json` (jiné trasy `api.json`), se
    nepřesměrují; pro `guest` nečtou žádná data (prázdná odpověď nebo HTTP 500). Nová
    HTML trasa profilu musí dostat svou kopii s kontrolou přístupu v `page-cache.json`.
  - upozornění na úvodní stránce (`#login=…`, `balbin.js`) stojí na vnitřnostech
    `pb-login` 3.6.8: vlastnosti `auto` (otevře dialog, když kontrola relace nenajde
    uživatele, jako modální) a slotu `information` dialogu (zobrazí se pod poli). Menu
    obsahuje dva `pb-login` se stejným id (`menu.html`, `menu-mobile.html`); skript vezme
    viditelný. Po aktualizaci pb-components ověřit postup (anonymní stránka → dialog
    s upozorněním → přihlášení → návrat).
  - headless prohlížeč `print-pdf` a `test-prefetch` se přihlašuje cookie z `/api/login`,
    ne hlavičkou basic auth: dodatečná hlavička z protokolu DevTools jde na každý
    server, i na CDN pb-components.
- **Dva účty v jednom souboru env** (2026-12-14): skripty předávají xst účet jako
  `EXISTDB_USER`/`EXISTDB_PASS` jeho prostředí, které mají přednost před souborem. Prázdné
  heslo nejde ve Windows nastavit jako proměnnou (prázdná hodnota ji odstraní); xst pak
  vezme `EXISTDB_PASS` ze souboru. Týká se to jen účtu s prázdným heslem (`admin`
  vývojové instance, jejíž `EXISTDB_PASS=` je také prázdné).
- **Redaktor uzavře jen to, co vlastní**: `sm:chmod`/`sm:chgrp` vyžadují DBA nebo
  vlastníka. Dokumenty nahrazené přes `upload-data` si nechávají vlastníka (`tei` nebo
  `admin` z dřívějšího nahrání) i práva, takže zůstávají uzavřené; otevřený dokument
  jiného vlastníka (např. po nahrání starší verzí skriptu) způsobí pod účtem redaktora
  chybu `local:not-closed` v `set-data-permissions.xq`; pak spustit `install-packages`
  nebo dotaz jako admin.
- **`xst execute` a externí proměnné** (xst 4.1.2, eXist-db 6.4.1, zjištěno 2026-12-14):
  výchozí hodnota `declare variable $x external := …` se přes XML-RPC nepoužije
  (err:XPDY0002 „variable is not set“); navázaná hodnota (`-b '{"x": …}'`) se ignorovala
  u dotazu, který předtím běžel přes REST (nejspíš dotaz zkompilovaný v cache s výchozí
  hodnotou z REST). `-f -` nečte standardní vstup (text bere jako název souboru). Skripty
  proto dosazují kolekci do kopie dotazu (`set-data-permissions.xq` nemá externí
  proměnnou).
- **Aplikace si nepamatuje postranní panely**: `layout.js` z base10 jen přepíná třídu
  `hidden`; prohlížeč stránku neobnoví z back/forward cache, takže návrat zpět ji načte
  znovu s panely podle konfigurace. `resources/scripts/balbin.js` ukládá stav do
  `sessionStorage` (jen stránky s textem).

## Datový balíček (`balbin-miscellanea-data`, profil `data-package` 1.0.1)

- **Aplikace hledá dokumenty jen pod svou datovou kolekcí**: `config:get-document`
  ponechá jen dokumenty pod `$config:document-roots` (kořen dat, výchozí data, kořen
  rejstříků). Dokument úvodní stránky (`data.landing` = `landing/landing.xml`, relativně ke
  kořeni dat) proto musí ležet v datovém balíčku; absolutní cesta k vlastnímu
  `data/landing/landing.xml` aplikace by se odfiltrovala. `generate` do datového balíčku
  kopíruje vlastní soubor `src/landing/landing.xml` (dokument profilu,
  `apps/balbin-miscellanea/data/landing/landing.xml`, zůstává v aplikaci nevyužitý).
  Protože leží v datové kolekci, zobrazoval by se na `browse.html` jako text edice;
  vylučuje ho `defaults.data-exclude` v `config.json` (2026-12-14).
- **Profil nemá sestavení** (žádný `build.xml`, žádný `package.json`); `build.xml`
  datového balíčku je vlastní soubor. `pkg.author` a `pkg.website` mají výchozí hodnoty
  TEI Publisheru; nastavuje je `config.json`.
- **Odinstalace datového balíčku odstraní celou jeho kolekci včetně dat** (ověřeno
  2026-12-13: dokument uložený do `…/data` po `repo:undeploy` + `repo:remove` a nové
  instalaci zmizel). Upgrade datového balíčku proto nahradí data nahraná přes
  `upload-data` daty z XAR. Instalace aplikace na data nesahá.
- Aplikace nemá v `expath-pkg.xml` závislost na datovém balíčku: instalace by selhala
  tam, kde datový balíček není ve veřejném repozitáři. Bez datového balíčku se aplikace
  nainstaluje a její stránky neukazují žádné dokumenty.
- **Nová dodávka v `_data` se do běžící instance nedostane sama**: instance si drží dříve
  nahrané kopie. 13. 12. 2026 neměly rejstříky v instanci žádné `@type='header'` (`_data`
  jich mělo v `persons.xml` 455), takže seznamy a stránky hesel ukazovaly `main` a úpravy
  ODD vypadaly, že nefungují. Po každé dodávce: `upload-data.ps1` (nebo `generate`);
  kontrola např. `grep -c 'type="header"' build/upload/local/data/registers/persons.xml`.
- Vlastník a oprávnění dat: `tei`/`tei`, `rw-rw-r--` po instalaci (z `repo.xml`
  datového balíčku), čitelné pro guest, dokud neproběhne
  `src/xquery/set-data-permissions.xq` (skupina `tei`, `rw-rw----`, `landing/` veřejné;
  oddíl Přihlášení v `docs/development.md`).
- **Obsah TEI Publisheru v zobrazení po stranách odkazuje oddíl na
  `($div/*[1][self::pb], $div/preceding::pb[1])[1]`**: většina kapitol začíná uprostřed
  strany a kapitoly II a V (podkapitoly IV.1–3, X.2, XI.3, XI.7) začínají zlomem strany
  uvnitř svého `head`, ne jako prvním dítětem. Odkaz pak mířil na předchozí stranu
  (kapitola II → strana 3) a v zobrazení po kapitolách na předchozí kapitolu. `balbin.js`
  žádá obsah s `view=div` (odkazy na oddíly); `navigation-tei.xql` hledá začátek oddílu
  podle jeho prvního textu (`nav:leading-pb`, `nav:get-section-for-node`). Opraveno
  2026-12-07: dřívější verze této poznámky tvrdila, že žádná kapitola nezačíná zlomem
  strany (kontrolovány byly jen děti `div`), a před kapitolou II se ukazovalo číslo strany 3.
- **Marginálie (`note[@place='margin']`) může ležet i uvnitř `head`**, nejen v `p`
  (Animadversiones: 4 z 5). Velikosti `.margin-note` a `.pb` v `#view` se proto odvozují
  z `--pb-content-font-size` × `--pb-zoom-factor`, ne z `em`, a ruší řez písma, jinak
  přeberou velikost a tučný řez nadpisu.
- **Základní CSS kompilátoru ODD dává `.pb` float vpravo a `font-size: 1em`**: číslo
  strany uvnitř nadpisu mělo velikost nadpisu. `resources/odd/balbin.css`
  (`#view .pb`) mu dává velikost textu a umisťuje ho na levý okraj. Pravidlo musí
  zasahovat i prostý zlom strany (třída `pb` bez `facs`): dokument bez faksimile
  (Animadversiones) ho dostává místo `pb-facs-link` a základní CSS dává `.pb:not(.facs)`
  bublinu (pozadí, zaoblený rámeček, padding), proto je `#view .pb` ruší. Opraveno
  2026-12-13: pravidlo zasahovalo jen `.pb.facs` a Animadversiones měly čísla vpravo,
  vedle marginálií, ve velikosti nadpisu.
- **`pb-link` posílá `pb-refresh` s `id` a `hash`; `pb-view` načte a pak posune k hashi
  s `block: 'nearest'`**: podkapitola níž v textu skončila u dolního okraje okna.
  `balbin.js` hash z události odebere a po načtení posune cíl nahoru (bez načtení, je-li
  cíl v zobrazené kapitole).
- **`pb-link` se označí `active` jen na `pb-visible`** (pb-components 3.6.8), které
  vysílají jen prvky ODD s chováním `observable`; `balbin.odd` žádné nemá, takže obsah
  nikdy nezvýraznil aktuální položku a `toc.js` z base10, který otevírá `details` kolem
  `pb-link.active`, neměl co otevřít. `balbin.js` třídu nastavuje sám po `pb-update`
  hlavního `pb-view`. První fragment se vykresluje na serveru a obsah se načítá zvlášť
  (`pb-load`), proto se to spouští i po načtení stránky (opakovaně, dokud nejsou obojí)
  a po `pb-results-received` obsahu. Vykreslené oddíly nesou `xml:id` prvku `div` jako
  `id` (`section`/`div`); v zobrazení po stranách by zlom strany na samém konci kapitoly,
  po němž následuje další kapitola, dal jako „oddíl zlomu strany“ tu předchozí: proto
  rozhoduje první text za zlomem strany.
- **`pagination.depth` omezuje jednotky zobrazení po oddílech i obsah**
  (`nav:get-subsections`). Hloubka 1 pro celé kapitoly by z obsahu odstranila pododdíly;
  `navigation-tei.xql` proto má pro jednotky vlastní `$nav:division-depth`.
- **Po přepnutí zobrazení načte `pb-view` (3.6) se starým `root` ze stavu**, ne se
  `switchView` serveru (v `_setState` se `root` ze stavu použije jako poslední). Ze
  zobrazení po kapitolách tak zobrazení po stranách dostalo jako kořen `div` a standardní
  `nav:get-content` vykreslil celou kapitolu jako jednu stranu; `navigation-tei.xql`
  začne zobrazení po stranách první stranou takového oddílu (`nav:page-start`).
- **`pb-view` přebírá `view` ze stavu jen bez atributu `view`**: rejstříkový panel
  (`register-blocks.html`, `view="[[ $context?doc?view ]]"`) zůstával v zobrazení
  načtené stránky; `balbin.js` atribut odstraní.
- **V zobrazení po kapitolách dostává ODD uložený oddíl, ne kopii**: `root(.)` je celý
  dokument (rejstříkový panel uváděl všechna hesla textu). V zobrazení po stranách je
  fragment kopie (`nav:milestone-chunk`) a `root(.)` je strana. Model panelu bere `.`,
  když je `root(.)` uzel dokumentu.
- **`pb-tify` (3.6.x) posílá `pb-refresh` s id strany při každé změně strany**, i když
  si stranu vyžádal text (`pb-show-annotation` z `pb-facs-link`). V zobrazení po
  stranách to znovu načte tutéž stranu (neškodné); v zobrazení po kapitolách to znovu
  načetlo kapitolu, jejíž značka strany s `emit-on-load` vrátila prohlížeč na začátek
  kapitoly: listování ze strany 1 na 2 skončilo na 1, najetí na číslo strany 2 střídalo
  1 a 2 donekonečna (každé načtení dalo pod myš nové číslo). `balbin.js` obaluje
  `_switchPage` (zjistil uživatel, 2026-12-07).
- `pb-view` odpovídá na `pb-refresh` jen s `hash` posunem bez nového načtení, ale
  s `block: 'nearest'`: číslo strany, které je už vidět u dolního okraje, se skoro
  nepohne. `balbin.js` posouvá sám (`block: 'start'`).
- `emit-on-load` u `pb-facs-link`: atribut vznikne pro neprázdnou hodnotu (`webcomponent`
  z tei-publisher-lib), vynechá ho jen `false()`.
- **Strana přesahující dvě kapitoly dávala v rejstříkovém panelu zobrazení po stranách dva
  stejné bloky**: fragment takové strany má kořen `body` a model `div` běží pro každý jeho
  `div` (každý vypíše odkazy celé strany, `root(.)`). `balbin.odd` vykreslí panel jen pro
  první `div` fragmentu (`(root(.)/descendant-or-self::div)[1]`), pro ostatní ho vynechá.
- **Text jen z bílých znaků mezi prvky `pb:template` se zahodí**: v
  `<pb-i18n>…</pb-i18n> <span>` mezera ve výstupu zmizela („Osoby(12)“); stojí uvnitř
  `span` (`<span class="register-count"> (…)</span>`).
- **`pb-view` rejstříkového panelu má `disable-history`** (`register-blocks.html`): při
  prvním načtení nevšímá `id` z URL a načetl začátek dokumentu (strana 1: titul knihy,
  prázdné seznamy) a listuje přes `pb-navigate` od své vlastní pozice, takže po stránce
  otevřené z URL ukazoval hesla jiné strany. `balbin.js` mu dává `on-update` (načítá se po
  každém `pb-update` textu, s jeho `id` a `position`) a vypíná jeho vlastní `navigate`.
- Nadpis knihy stojí v `body` mimo kapitoly: v režimu `register` ho fragment strany 1
  (s kořenem `body`) vypsal; `balbin.odd` tam `head` vynechává.
- `_data/entities/persons.xml` má vedle `wikidata-Q118087` (svatá Ludmila) heslo
  `balbin-person-ludmily-2` („Ludmily“, bez popisu); používá ho jeden odkaz na straně 8,
  takže rejstřík strany uvádí obě (data, neměněno).
- CLI Jinks s `--sync` potřebuje účet `tei` (`/api/source` Jinks vyžaduje skupinu `tei`).
- `jinks update` hned po `jinks create` + exportu hlásí aktualizace několika souborů
  (`footer.html`, `font.css`, loga), i když se nic nezměnilo: stejný soubor dodává více
  profilů; neškodné.
- **Písma uvnitř `pb-view`**: `components.css` (sestavuje generátor, přebírají ho
  stínové kořeny komponent) znovu deklaruje všechny proměnné písem `--jinks-*` a `--pb-*`
  na `:host`. Proměnná nastavená na `pb-view` nebo `:root` v CSS stránky se proto dovnitř
  `pb-view` nedostane; působí jen `theme.fonts` z `config.json` (z nich vzniká
  `components.css`) nebo CSS rendition ODD (`#view { --jinks-heading-font-family: … }`
  v `resources/odd/balbin.css`). Nadpisy uvnitř `pb-view` používají
  `--jinks-heading-font-family` (`h1`–`h6` v `components.css`), nejen
  `--pb-heading-font-family`.
- `@font-face` uvnitř stínového kořene prohlížeče ignorují: webová písma se musí
  deklarovat ve stylu na úrovni dokumentu (`resources/css/balbin.css`); pak platí
  i uvnitř `pb-view`.
- `resources/css/components.css` je v `ignore` synchronizace (`context.json`), takže
  lokální kopie je zastaralá (pro obsah ještě uvádí Albert Sans); aktuální je verze na
  serveru.
- `xst upload --config .existdb.json <soubor> <kolekce>` hlásil „Uploaded“, ale soubor
  v kolekci zůstal beze změny (2026-12-07, `resources/odd/balbin.css`,
  `resources/css/balbin.css`). Příčina (zjištěno 2026-12-13, xst 4.1.2 na Windows): xst
  normalizuje zdrojovou cestu na zpětná lomítka a pak ji dělí podle `/`, takže jediný
  soubor zadaný se složkou se uloží pod celou cestou jako jménem (`scripts\lib.sh`,
  ve výpisu `scripts%5Clib.sh`) vedle nezměněného dokumentu. Funguje jen holé jméno
  souboru v aktuální složce. Nahrávat složky (`xst upload <složka> <kolekce> -i …`, jako
  `scripts/upload-data.*`) nebo REST `PUT` a ověřit `last-modified` na serveru.
- **xst a soubory env** (xst 4.1.2, zjištěno 2026-12-13): `--config <soubor>.env` načte
  soubor Node funkcí `loadEnvFile`, která ponechá už nastavené proměnné, takže
  `EXISTDB_SERVER`, `EXISTDB_USER`, `EXISTDB_PASS` ze shellu mají přednost před souborem
  (produkční nahrání by mohlo jít jinam). `scripts/upload-data.*` je pro volání xst
  odstraní. Bez `--config` čte xst soubor pojmenovaný přesně `.env`, nalezený směrem
  nahoru od aktuální složky; soubory projektu se jmenují `.env.<cíl>`, aby se žádný
  nenačetl omylem. `EXISTDB_SERVER` bere jen schéma, hostitele a port: cesta je vždy
  `/exist/xmlrpc`, server za proxy s jinou cestou nejde oslovit.
- V Git Bash se argument s cestou kolekce (`/db/apps/…`) převede na cestu Windows
  (`C:/Program Files/Git/db/apps/…`, „Collection … not found!“); `upload-data.sh`
  nastavuje `MSYS_NO_PATHCONV=1`.
- Písma woff2 se servírují jako `application/octet-stream`; prohlížeče je přijímají.
- Relativní URL v `resources/odd/balbin.css` se na webu a v tisku vyhodnocují jinak:
  tiskové HTML má `<base href="…/data/">` a linkuje `transform/balbin.css`, takže
  `url('../resources/fonts/…')` se žádá jako `…/data/resources/fonts/…`. Controller
  aplikace ho přesto obslouží (200, ověřeno 2026-12-07); změna controlleru nebo parametru
  `base` tisku by mohla písma tisku rozbít (PDF by pak vložilo Georgii nebo písmo
  nainstalované v počítači).
- **Seznamy rejstříků (`pb-split-list`) profilu registers** (stav 2026-12-08):
  - volání `$pm-config:web-transform` stojí 30–100 ms bez ohledu na vstup (globální
    proměnná s funkcí, ne převod: `pml:transform` zkompilovaného modulu stojí asi 2,5 ms
    na záznam). Profil ho volá pro každý záznam zvlášť: 1827 osob trvalo 73 s.
    `modules/register-list.xqm` převádí všechny záznamy písmene jedním voláním.
  - `rview:people-categories` bere prázdné `category` (`?category=`) jako žádný filtr
    a vrací všechny záznamy; `limit` a písmena A–Z jsou pevná, z řadicích klíčů se
    odstraňuje diakritika (Č pod C, žádné Ch). Aplikace nahrazuje `/api/people`
    a `/api/places`: `balbin-api.json` je v `roaster:route` první (`modules/lib/api.xql`),
    takže jeho cesta vyhrává (ověřeno 2026-12-08).
  - Počáteční písmeno se musí počítat v `index.xql` datového balíčku: `pre-install.xql`
    ukládá před indexací dat jen `index.xql` a xconf, takže funkce v jiném modulu (nebo
    v aplikaci) by při instalaci chyběla a faseta `initial` by zůstala prázdná.
  - Kolace ICU rozpoznávají písmena abecedy: s `UCA?lang=cs;strength=primary` je
    `starts-with('chalupa', 'c', $coll)` false a `starts-with('chalupa', 'ch', $coll)` true;
    `compare('Á', 'A', $coll)` je 0, `compare('Č', 'C', $coll)` je 1 (maďarské `dzs`,
    polské `Ó` stejně, eXist-db 6.4.1). `idx:initial` na tom stojí místo seznamu písmen.
  - Jazyk písmen je zapsán dvakrát: v `collection.xconf` datového balíčku
    (`nav:register-initial(…, 'cs')`) a v `$bm:REGISTER-LANGUAGE` (`modules/balbin-api.xql`
    aplikace, pořadí písmen a záznamů). Změnit oba a přeindexovat datový balíček.
- **První fragment textu vykresluje server bez parametrů z URL** (`page:content`
  v `templates/pages/basic.html` z `base10`, vykreslování na serveru); pb-view jej převezme
  a žádá `content=none`. Parametry ODD převzaté z URL (např. `entity`, zvýraznění ze
  stránky hesla) proto působí jen na fragmenty, které pb-view načítá sám (listování,
  přepnutí zobrazení). Výskyty v prvním fragmentu označí `resources/scripts/balbin.js`
  (ověřeno 2026-12-09).
- **`&` v řetězcovém literálu parametru ODD rozbije kompilaci** („expecting ''', found
  '&'“): parametr se kopíruje do generovaného XQuery, kde `&` začíná odkaz na entitu.
  V ODD psát `&amp;amp;` (XML `&amp;` → XQuery `&amp;` → `&`). `fix-odds` chybu ohlásí
  a nechá aktivní předchozí transformaci, takže stránky chybu neukážou, jen starý výstup.
- **Vlastní zdroje aplikace se posílají bez `Cache-Control`** (`resources/css/*.css`,
  `resources/i18n/**/*.json`, `resources/scripts/*.js`; jen `transform/*.css` má
  `no-cache`). Po nahrání může prohlížeč ještě chvíli používat staré soubory (heuristická
  platnost podle `Last-Modified`): anglické záložní popisky místo nových klíčů, staré
  uspořádání. Před posouzením změny obnovit stránku Ctrl+F5 (2026-12-09).
- **`registers-theme.css` umísťuje jen `section.person` a `section.place`** (odsazení,
  maximální šířka, vystředění); stránka organizace (`section.organization`) stála u levého
  okraje. `resources/css/balbin.css` jí dává stejná pravidla.
- **Stránka osoby z `teipublisher.odd` ukazovala „nar. ,“ a „zem. ,“**: její model
  `birth`/`death` čte `date/@when`; data mají datum jako text `birth/date` a žádné místo.
  `balbin.odd` formátuje data sám (jen na stránce hesla).

## Tisk (paged.js)

- **paged.js zarovnává do bloku poslední řádek části, která pokračuje na další straně**
  (`[data-align-last-split-element='justify'] { text-align-last: justify }`, nastaví ho
  při `text-align: justify` a `text-align-last: auto`), ale jen u nejhlubšího rozděleného
  prvku, a `text-align-last` se dědí:
  - zlom mezi dvěma odstavci: značku dostane `div` kapitoly a všechny jeho odstavce
    a nadpisy na straně měly poslední řádek do bloku (krátké jednořádkové odstavce, např.
    rodokmeny, se rozprostřely přes celou šířku);
  - zlom uvnitř řádkového prvku (jméno, `seg`): značku dostane `span`, na kterém
    nepůsobí, a řádek před zlomem zůstane zarovnaný vlevo.

  `resources/odd/balbin.css` značku neutralizuje (`text-align-last: auto`) a `justify`
  nastavuje jen odstavci rozdělenému zlomem (`p.tei-p[data-split-to]`). Blokoví
  potomci takového odstavce ho dědí: marginálie (`.margin-note`, float) měly poslední řádek
  do bloku; nastavují si proto `text-align-last: auto` samy. `text-align-last`
  textu musí zůstat `auto`: s `left` ho paged.js zkopíruje i do rozdělené části. Rozdělené
  poznámky pod čarou si značku ponechají (samostatná obsluha, vždy `justify`).
- **Stránka náhledu tisku dostane postranní panel stránek dokumentu**: rozšiřuje
  `templates/layouts/base.html` a bloky `after` profilů `registers` a `iiif` testují jen
  `exists($context?doc)`. `print-preview.html` (base10) měnit nelze;
  `resources/scripts/balbin.js` odstraní `.after` a `.after-top`, když stránka obsahuje
  `pb-print-preview`, ještě před inicializací komponent.
- **Tiskové HTML běží v iframe `pb-print-preview`** (stejný původ, URL
  `api/document/…/print?…&script=…/paged.polyfill.js`). Vlastní kód pro paged.js proto
  patří přímo do tiskového HTML: `<script>` na konci body (šablona modelu `text`).
  paged.js vytváří handlery až v `preview()`, po načtení dokumentu, takže
  `Paged.registerHandlers` z tohoto skriptu přijde včas.
- **`::before` s `content` u odkazů rejstříku v paged.js nic nevytvořil** (chyběly
  oddělovače `", "`; `::after` s `target-counter` funguje). Oddělovače jsou textové uzly
  z ODD.
- **`.print-edition p` nastavuje `text-indent: 1.2em` všem odstavcům tisku**
  (specificita 0,1,1): pravidlo jen pro třídu (`.index-entry`, 0,1,0) s ním prohraje.
  Pravidla pro prvky `p` s vlastním odsazením uvádějí i prvek (`p.index-entry`).
- **`group by` v rejstříku nezachoval pořadí stran** (8, 9, 5, 6 …); skupiny se řadí podle
  `count(preceding::pb)` svého prvního výskytu.
- **paged.js porovnává `break-before` / `break-after` s obsahem bez `body`** (rozkládá děti
  body): `.print-edition h1 { break-before: page }` nenašel nic (třída je na body), kapitoly
  se zalamovaly jen náhodou. Selektory vlastností zlomu nesmějí začínat `.print-edition`.
  `string-set` a třídy `pagedjs_left_page` / `pagedjs_right_page` se porovnávají ve
  vykreslených stránkách, kde je body předkem (`.print-edition .pagedjs_left_page …`, ne
  obráceně).
- **paged.js drží pro jedno jméno řetězce jediný selektor `string-set`**: druhé pravidlo
  se `string-set: chapter` nahradilo první. Živé záhlaví proto používá jedno pravidlo na
  `[data-running-head]` (nadpisy kapitol a oddílů rejstříku, nastavené v ODD bez poznámek
  a čísel stran; `attr()` je podporováno).
- **Výpustka v okrajovém boxu**: paged.js ho vykreslí jako buňku mřížky širokou jako obsah
  (`div.pagedjs_margin-top-center`) s textem v `::after` (`display: block`) prvku
  `div.pagedjs_margin-content`; potřebuje `min-width: 0` na buňce a `overflow`,
  `white-space`, `text-overflow` na `::after`.
- **Marginálie ve vnějším okraji**: float se záporným okrajem o velikosti své šířky + mezery
  (okrajový box široký 0) zasahuje do okraje. paged.js ho vpravo nebere jako přetečení (hranicí
  je okraj stránky) a ořezává jen list.
- **`::marker` nebere `vertical-align`**: číslo poznámky u poznámky je v horním indexu přes
  `font-variant-position: super`.
- **Kontrola tisku bez prohlížeče**: headless Edge `--print-to-pdf` skončí dřív, než paged.js
  dokončí rozložení (prázdné nebo poloviční PDF); funguje malý klient CDP, který počká na
  ustálený počet `.pagedjs_page` a pak zavolá `Page.printToPDF` 
  `scripts/print-pdf.*`.

## Skripty

- **Jednoprvkové pole vrácené z `if` se v PowerShellu změní v prostý řetězec**, a splatting
  řetězce ho předá po znacích: `$a = if (…) { @('-q','-D…') } else { @('-q') }; ant @a`
  spustil `ant - q` („Unknown argument: -“, 2026-12-14). Proměnnou deklarovat
  `[string[]]$a = …`.
- **Volbu XProc pojmenovanou `name` nelze předat jako atribut volání kroku**: atribut `name`
  je jméno kroku (Morgana: XS0077 „not a valid step name“, pak XS0018 „Required option
  'name' is not bound“). `bmw:store-debug` má proto `file-name`.
- **XSpec v `x:context` vypouští textové uzly jen z bílých znaků** (XSpec 4.1.2): test
  odstranění odsazení potřebuje odsazení obalené `<x:text>`.
- **Morgana a Calabash serializují kopie různě** (pořadí atributů a deklarací jmenných
  prostorů); obsah je stejný (`deep-equal`), takže nezáleží na tom, který procesor data
  připraví.
- **Texty nemají stejné exempláře faksimile** (2026-12-13): Kniha I má ONB a NKP, Kniha II
  jen NKP, Animadversiones žádný (`pb/@facs=""`, bez `facsimile`). S pevným výchozím ONB
  a pevnými položkami ONB, NKP žádala Kniha II manifest ONB (404 `{"error":"unknown document
  or witness"}`) a Animadversiones dostaly `pb-facs-link` na neexistující manifest. Nyní se
  položky, výchozí exemplář i `pb-facs-link` řídí exempláři dokumentu (`bm:witnesses`,
  `balbin.odd`). Zbývá: záložka faksimile se u Animadversiones zobrazuje, prázdná.
- **Parametr URL `facsimile` (index položky přepínače exempláře) znamená v každém textu
  jiný exemplář**: `0` je v Knize I ONB, v Knize II NKP. Neškodné: exemplář se bere
  z vlastnosti `witness` a ODD nahradí exemplář, který dokument nemá, jeho prvním.
- **`check-conversion` edice končí kódem 1 při rozdílech i při chybě Pythonu** (traceback,
  např. chybějící DOCX) a jeho výchozí DOCX (`MM_II_00-19_po_korr_2026_1106.docx`) už
  neexistuje (2026-12-13). `build-edition` proto předává existující DOCX (nejnovější
  odpovídající `file-filter` rozsahu 00-19) a bez něj kontrolu přeskočí.
- **`build-edition.ps1` spouští skripty edice ve vlastním procesu** (`& skript @hashtable`),
  takže jejich `exit N` nastaví `$LASTEXITCODE`, aniž by ho ukončil; nesmí nastavit
  `$PSNativeCommandUseErrorActionPreference`, který by volané skripty zdědily (neúspěšná
  Morgana by pak vyhodila výjimku místo návratového kódu).
- **`#Requires` před nápovědou v komentáři rozbije nápovědu** `.ps1` (`Get-Help` ukáže jen
  syntaxi): PowerShell vezme první blok komentáře, a tím je řádek `#Requires`. `#Requires`
  proto stojí za řádkem `-Help`. Skripty `kramarske-pisne` mají stejný problém (zjištěno
  2026-12-07).
- S rozbitou nápovědou `pwsh -Command "& ./scripts/generate.ps1 -?"` spustil celý skript
  místo zobrazení nápovědy. Nápovědu skriptu s vedlejšími účinky testujte na kopii bez
  `lib.ps1`.
- Běh `generate.sh` jednou selhal hned po startu kontejneru s `latest: command not found`
  (exit 127) a se stejnými soubory se to nezopakovalo (2026-12-07); příčina neznámá.
  Spusťte znovu.
- `generate.*` kopíruje `_data` do `apps/balbin-miscellanea-data/data/`; dva současné běhy
  kolidují na těchto souborech („Permission denied“) a na kontejneru.
- **`xst package install local-files … -v <soubor>.xar` selže** s „Not enough non-option
  arguments: got 0, need at least 1“ (xst 4.1.2, 2026-12-13): `-v` tam bere následující
  argument jako svou hodnotu. `install-packages.*` dávají XAR napřed a `--verbose` za něj.
  (`xst upload … -v <složka> <kolekce>` funguje.)
- xst `package install` bez `--force` přeskočí balíček nainstalované verze a přesto skončí
  s návratovým kódem 0; přeskočení je vidět jen na hlášce „is already installed“.
- **Range index `@key` / `@ref` využijí jen jednoduchá porovnání** (eXist-db 6.4.1, new
  range index `<create qname="@key" type="xs:string"/>` v `collection.xconf` datového
  balíčku, měřeno 2026-12-13 u hesla s 25 výskyty): `//text//*[@key = $id or @ref = $id]`
  150 ms (`or` se neoptimalizuje, stejně jako bez indexu);
  `//text//*[@key = $id] | //text//*[@ref = $id]` 1 ms; `//*[range:eq(@key, $id)]` 1 ms;
  `//(persName|placeName|orgName)[@key = $id]` 200 ms; filtr `[ancestor::text]` po
  vyhledání asi 1 s. V `balbin.odd` (výskyty na stránkách hesel) zachovat tvar se
  sjednocením. Změněný `collection.xconf` datového balíčku platí v běžící instanci až po
  nahrání do `/db/system/config/db/apps/balbin-miscellanea-data/` a
  `xmldb:reindex('/db/apps/balbin-miscellanea-data')` (11 s); nový XAR datového balíčku ho
  uloží pomocí `pre-install.xql`.
- **Staré kopie `_data` v datovém balíčku** (zjištěno a opraveno 2026-12-14): `generate`
  zapisoval připravené kopie do `apps/balbin-miscellanea-data/data/` přes staré, takže
  dokument přejmenovaný nebo vypuštěný v nové dodávce tam zůstal pod starým názvem (např.
  `…-00-19.full.xml` poté, co dodávka z 2026-12-13 ho pojmenovala `…-00-19.xml`) a dostal
  se do XAR. Od té doby `Copy-Data` / `copy_data` nejdřív smaže kopie bez souboru v `_data`
  a `install-packages` taková data odmítne. Testovací dokument `*.test.xml` se ponechává
  a neporovnává: dodávka z 2026-12-13 ho v `_data/text` už neobsahuje, kopie v datovém
  balíčku je jediná, která zbyla.
- **Název hlavního textu se mění s dodávkou**: `build-edition` (fáze `collect`) pojmenuje
  text s klíči `<výsledek přenosu>.full.xml`, dodávka z 2026-12-13 má
  `miscellanea-decas-ii-liber-i-00-19.xml` (s klíči). Kontroly `generate` (`$MainDocument`
  / `MAIN_DOCUMENT` v `scripts/lib.*`) vezmou `….full.xml`, je-li v `_data/text`, jinak
  `….xml`; s ním se mění i URL textu.
