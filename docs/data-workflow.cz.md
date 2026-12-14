<!-- source-version: 2026-12-14T10:39:23 -->

# Od DOCX s překladem k webové aplikaci: postup zpracování dat

Jak vznikají data webové edice z českého překladu ve Wordu (DOCX) a pomocných dat (anotace
v OpenRefine, Wikidata, autoritní databáze NKČR a BDČZ) a jak se dostanou do webové
aplikace: jako instalační balíček (XAR), nebo nahráním dat na běžící server. Většina kroků
je skriptovaná; jeden skript je spustí všechny v pořadí (`scripts/build-edition.ps1`, oddíl
[Jedním krokem](#jedním-krokem-build-edition)).

## Tři repozitáře

| Repozitář | Úloha | Výsledky |
|---|---|---|
| `V:\Projekty\Github\Daliboris\balbin-miscellanea\balbin-miscellanea-edition` | pipeliny XProc/XSLT: DOCX → TEI, data pro OpenRefine, klíče Wikidat, rejstříky, autoritní data | v `..\local\edition` (neverzováno) |
| `V:\Projekty\Github\Daliboris\balbin-miscellanea\balbin-miscellanea-family-tree` | XProc/XSLT: rodokmeny (Visio VSDX) → TEI | v `..\local\family-tree` (neverzováno) |
| `V:\ai\Claude\balbin-miscellanea` (tento) | webová aplikace a její datový balíček (Jinks, eXist-db); vstupní data v `_data` | XARy, data v eXist-db |

Každý repozitář má vlastní `CLAUDE.md` a `docs/`; edice má navíc `src/scripts/README.md`
(spouštěcí skripty) a `src/run/local.README.md` (česky, mapa `local/edition` a ruční kroky
v OpenRefine). Tento dokument je propojuje.

## Přehled toku dat

```text
local/edition/text/input/docx/*.docx             (překlad, dodávají editoři)
  │ 1 konverze                      edice: src/scripts/conversion.ps1
  ▼
local/edition/text/output/tei/<rozsah>.xml       TEI bez klíčů
local/edition/text/output/open-refine/…          entity k anotaci
  │ 2 check-conversion (znění DOCX vs. TEI)
  │ 3 anotace (ručně): UDPipe, OpenRefine → exporty JSON v local/edition/entities/open-refine
  ▼
  │ 4 insert-wikidata + transfer-wikidata          klíče @key="wikidata-Q…" / "balbin-…"
  ▼
local/edition/text/wikidata/tei/<rozsah>.xml     TEI s klíči
  │ 5 openrefine-to-tei download,convert → authorities → openrefine-to-tei embed,merge
  ▼
local/edition/entities/wikidata/tei/{persons,noble-houses,places,organizations}.xml   rejstříky
local/edition/text/wikidata/tei/<rozsah>.full.xml                                      text + rejstříky ve standOff
  │ 6 collect: kopie do tohoto repozitáře (+ TEI bez klíčů ostatních aktivních rozsahů)
  ▼
_data/text/*.xml, _data/entities/*.xml
  │ 7a generate + install-packages  (XAR datového balíčku a aplikace)
  │ 7b upload-data                  (jen data, do nainstalovaného datového balíčku)
  ▼
eXist-db: /db/apps/balbin-miscellanea-data/data (+ /registers), /db/apps/balbin-miscellanea
```

Rodokmeny (VSDX → TEI) jsou samostatná větev; webová aplikace je zatím nezobrazuje (oddíl
[Rodokmeny](#7-rodokmeny-volitelné)).

## Předpoklady

| Nástroj | Potřeba pro | Poznámka |
|---|---|---|
| PowerShell 7 nebo Git Bash | všechny skripty | `.ps1` a `.sh` se chovají stejně |
| MorganaXProc-IIIse (příkaz `Morgana` na `PATH`) se Saxonem 13 | všechny pipeliny edice a rodokmenů; `src/run/prepare-data.xpl` tohoto repozitáře (`generate`, `upload-data`) | projektovou konfiguraci `src/run/config.xml` edice předávají skripty |
| git submoduly edice | pipeliny edice | po klonování `git submodule update --init` (`src/includes/`) |
| Python 3 (standardní knihovna) | `check-conversion` | `revision` potřebuje i `lxml` a Node.js |
| přístup k síti | Wikidata (`openrefine-to-tei`, fáze `download`), NKČR/BDČZ (`authorities`, fáze `download`) | bez sítě: `-Offline` u `build-edition` použije mezipaměti |
| OpenRefine | anotace entit (ručně) | exporty jako JSON |
| Ant, Docker, npm/npx | `generate`, `install-packages`, `upload-data` tohoto repozitáře | podrobnosti v `scripts/README.md` |
| lokální klon Jinks na posledním `origin/main` | `generate` | `V:\Projekty\Github\e-editiones\jinks` (`-JinksDir`) |
| xst (`npm install -g @existdb/xst`) | `upload-data`, `install-packages` | testováno s 4.1.2 |
| `.env.local`, `.env.production` | připojení `upload-data` a `install-packages` | šablona `.env.example`; produkční vyplňuje uživatel |

Edice očekává neverzovanou datovou složku `local` vedle svého repozitáře:
`V:\Projekty\Github\Daliboris\balbin-miscellanea\local\edition` (a `local\family-tree`).

## Krok za krokem

Příkazy edice se spouštějí ze složky jejího repozitáře
(`cd V:\Projekty\Github\Daliboris\balbin-miscellanea\balbin-miscellanea-edition`); relativní
cesty v parametrech jejích skriptů XProc se vyhodnocují vůči `src/run/`.

### 0. Jednou: obrazy stran a konfigurace

- `src/scripts/facsimiles.ps1` stáhne obrazy stran uvedené v `src/data/facsimiles.xml`
  (jen pro lokální kopie; webová aplikace zobrazuje obrazy IIIF knihoven).
- Rozsahy kapitol se nastavují v edici, ne ve skriptech:
  - `src/data/conversion.xml` – jeden `bcl:range` na rozsah: `file-filter` (regulární výraz
    vybírající DOCX), `output-file-name`, `document-id`, `subtitle`, `starting-chapter`,
    `header`, `facsimiles`, `volume`; `active="false"` u nahrazených rozsahů.
  - `src/data/wikidata-insertion.xml` – `bne:range` (exporty OpenRefine rozsahu → TEI
    s klíči) a `bne:transfer` (klíče přenesené do aktuální konverze, např. 00-19).
    `result` přenosu je text, ze kterého vznikne `<result>.full.xml` a který jde na web.

### 1. Nový překlad: DOCX do vstupní složky

- DOCX uložit do `local/edition/text/input/docx/`. Jeho název musí odpovídat `file-filter`
  právě jednoho aktivního rozsahu (00-19: `…00-19…docx`); starší verze přesunout do `old/`,
  jinak je konverze rozsahu vezme také.
- Volitelně redakční revize před konverzí: `src/scripts/revision.ps1 -Docx <soubor>`
  (komentáře, tečky za poznámkami jako sledované změny; `docs/revision.md` edice).

### 2. Konverze DOCX → TEI

```powershell
src/scripts/conversion.ps1 -Range 00-19
```

Výsledky v `local/edition/text/output/`: `tei/` (TEI pro TEI Publisher, s faksimilemi),
`jinn-tap/`, `open-refine/` (entity s kontextem + `open-refine/<rozsah>/*.txt` pro UDPipe);
mezivýsledky v `_/debug/` edice. Bez `-Range` se zkonvertují všechny aktivní rozsahy, jejichž
DOCX existují. Neznámý rozsah: chyba `bcl:unknown-range`.

### 3. Kontrola konverze

```powershell
src/scripts/check-conversion.ps1 -Docx ..\local\edition\text\input\docx\<soubor>.docx
```

Porovná znění DOCX a TEI 00-19, zpráva v `_/debug/conversion-check.md` edice
(`docs/conversion-check.md` tamtéž). Návratový kód 1 znamená rozdíly, ale také chybu Pythonu
(např. chybějící DOCX): číst zprávu. `-Docx` uvádět vždy; výchozí je pevný, starší název
souboru.

### 4. Anotace entit (ručně, jen nové kapitoly)

Jen pro kapitoly, které ještě nejsou anotované; anotované kapitoly si své exporty ponechávají.
Postup je v `src/run/local.README.md` edice (oddíl OpenRefine), stručně:

1. vyprázdnit `local/edition/entities/data/named-entities/udpipe` (jinak se použijí staré
   výsledky);
2. `Morgana "-config=src/run/config.xml" src/run/balbin-entities.xpl -option:range=<rozsah>`
   (UDPipe, základní tvary jmen → `local/edition/entities/data`);
3. `Morgana "-config=src/run/config.xml" src/run/local.open-refine.xpl -option:range=<rozsah>`
   (tabulky pro OpenRefine v `resources/data` vedle repozitáře; dříve anotované entity se
   převezmou z `entities/open-refine-wikidata.xml`);
4. v OpenRefine: párování s Wikidaty, vyplnění sloupců (WikidataID, VIAF, NK ČR AUT,
   Identifikátor, Poznámka …);
5. každý projekt exportovat jako JSON do `local/edition/entities/open-refine/`; název souboru
   musí odpovídat výrazu `exports` jeho `bne:range`, např.
   `balbin-instituce-08-15-1-047-II.json` pro `^.*-08-15-.*II\.json$`;
6. nový rozsah kapitol potřebuje nový `bne:range` v `src/data/wikidata-insertion.xml` (jeho
   `source` je TEI, nad nímž anotace vznikla: jeho `xml:id` musí odpovídat sloupci `ID`)
   a `bne:source range="…"` v přenosu.

Řádky bez WikidataID dostanou lokální klíč `balbin-<typ>-<slug>` (pravidla
v `local.README.md`).

### 5. Klíče do textu

```powershell
src/scripts/transfer-wikidata.ps1 -Insert
```

`-Insert` nejprve spustí `insert-wikidata` (klíče z exportů do TEI každého rozsahu,
`local/edition/text/wikidata/tei/<rozsah>.xml`), potom je přenos podle převodních tabulek
identifikátorů přenese do aktuální konverze (`…/miscellanea-decas-ii-liber-i-00-19.xml`).
**Zkontrolovat reporty** v `local/edition/text/wikidata/reports/`: `<rozsah>.report.xml`
(nenalezené, nejednoznačné, konfliktní řádky) a `00-19.report.xml` (`bne:keyed-unmatched` –
nepřenesené klíče k ruční anotaci; `bne:fuzzy` – namapované podle podobného textu, ke
kontrole).

### 6. Rejstříky, autoritní data, text s rejstříky

Vždy v tomto pořadí (`src/scripts/README.md` edice):

```powershell
src/scripts/openrefine-to-tei.ps1 -Stages download,convert   # záznamy Wikidat, rejstříky
src/scripts/authorities.ps1                                  # data NKČR a BDČZ do rejstříků
src/scripts/openrefine-to-tei.ps1 -Stages embed,merge        # rejstříky do textu (.full.xml), sloučený export
```

- `download` stáhne JSON z Wikidat ke každému WikidataID (`entities/wikidata/{json,xml}`);
  `convert` zapíše rejstříky `persons.xml`, `noble-houses.xml`, `places.xml`,
  `organizations.xml` do `local/edition/entities/wikidata/tei/` (včetně položek s lokálními
  klíči).
- `authorities` doplní do těchto rejstříků na místě řadicí tvary a data záznamů NKČR a BDČZ
  (mezipaměť v `entities/authorities`; `-Stages enrich` pracuje offline z ní;
  `docs/authorities.md` edice). **Musí běžet po každém `convert`**, který rejstříky přepíše.
- `embed` zkopíruje rejstříky do `standOff` textu s klíči:
  `local/edition/text/wikidata/tei/miscellanea-decas-ii-liber-i-00-19.full.xml`; `merge`
  zapíše `entities/open-refine-wikidata.xml` pro anotaci dalších kapitol.

### 7. Rodokmeny (volitelné)

V repozitáři rodokmenů:

```powershell
src/scripts/vsdx-to-tei.ps1
```

Čte `local/family-tree/input/vsdx/*.vsdx` a `input/relations/*.relations.xml`, propojí
políčka s TEI edice (`local/edition/text/output/tei/…00-19.xml`, tedy po kroku 2), zapíše
grafy a TEI do `local/family-tree/output/{graph,tei}`; souhrn musí ukázat nula problémů
a nula neprošlých kontrol. SVG a začlenění do webové aplikace zatím hotové nejsou
(`docs/design.md` tamtéž): TEI se do `_data` nekopíruje.

### 8. Do tohoto repozitáře: `_data`

Výsledky zkopírovat (nebo to nechat na `build-edition`, fáze `collect`, se zálohou
v `build/data-backup/<čas>/`):

| Z `local/edition` | Do |
|---|---|
| `text/wikidata/tei/miscellanea-decas-ii-liber-i-00-19.full.xml` (text s klíči a rejstříky) | `_data/text/` |
| `text/output/tei/<output-file-name>` každého dalšího rozsahu `conversion.xml` bez `active="false"` (TEI bez klíčů; nyní `miscellanea-decas-ii-liber-ii-pars-i-iv.xml`, `balbin-animadversiones-ad-clypeos.xml`) | `_data/text/` |
| `entities/wikidata/tei/persons.xml`, `noble-houses.xml`, `places.xml`, `organizations.xml` | `_data/entities/` |

Rozsah dostane text s klíči (`<výsledek přenosu>.full.xml`), když má některý `bne:transfer`
ve `wikidata-insertion.xml` jako `target` TEI tohoto rozsahu; všechny ostatní aktivní rozsahy
jdou na web tak, jak je konverze vytvořila, bez klíčů: jména v nich nejsou propojená
s rejstříky. Dosud nezkonvertovaný rozsah (bez TEI) se přeskočí s varováním; chybějící text
s klíči je chyba.

`_data` se nahrazuje jen jako celek takovou dodávkou; ručně se nikdy neopravuje. Opravy dat
pro web patří do kroku `src/xproc/prepare-data-xpc-lib.xpl` (uplatní ho na kopie `generate`
i `upload-data`; `docs/development.md`, „Příprava dat pro web“) nebo do ODD. Testovací dokument tisku (`_data/text/*.test.xml`, předmluva a kapitoly I–III)
nevytváří žádná pipelina a zůstává, jak je; slouží jen ke kontrole tisku.

### 9. Do webové aplikace

Dvě cesty; obě čtou `_data` a připravují kopie přes `src/run/prepare-data.xpl` (mimo jiné
s pevnými mezerami v českém textu).

| | A. Instalační balíčky (XAR) | B. Nahrání dat |
|---|---|---|
| kdy | první instalace; změna aplikace (ODD, `config.json`, šablony), konfigurace indexů nebo Jinks; nový server | změnil se jen text a/nebo rejstříky, balíčky už jsou nainstalované |
| příkazy | `.\scripts\generate.ps1 -Keep`, potom `.\scripts\install-packages.ps1 -Target <cíl>` | `.\scripts\upload-data.ps1 -Target <cíl> [-Part text\|registers]` |
| výsledek | `apps/balbin-miscellanea-data/build/balbin-miscellanea-data-<verze>.xar` (včetně dat) a `apps/balbin-miscellanea/build/balbin-miscellanea-<verze>.xar`, nainstalované, datový balíček první | dokumenty stejného jména nahrazené v `/db/apps/balbin-miscellanea-data/data` a `…/data/registers` |
| poznámka | nový datový balíček nahradí celou svou kolekci; xst nainstalovanou verzi přeskočí, není-li `-Force` (nebo zvýšit verzi v `expath-pkg.xml`); testovací dokument jen s `-WithTest` | indexuje se při uložení, bez reindexace a kompilace ODD; testovací dokument jen s `-WithTest` |

- `generate` spustí čerstvou eXist-db s Jinks na `localhost:8091`, zkopíruje `_data` do
  datového balíčku, přegeneruje oba balíčky, zkompiluje ODD a zkontroluje stránky
  a `exist.log`; s `-Keep` instance běží dál s oběma nainstalovanými balíčky
  (`http://localhost:8091/exist/apps/balbin-miscellanea/`), takže pro lokální instanci
  `install-packages` není potřeba.
- XARy lze nainstalovat i ručně (dashboard eXist-db, správce balíčků): nejprve datový
  balíček, potom aplikaci.
- Cíl: `.env.<cíl>` v kořeni repozitáře (`EXISTDB_SERVER`, `EXISTDB_USER`, `EXISTDB_PASS`,
  volitelně `DATA_COLLECTION`); `install-packages` potřebuje DBA. Na produkční server nasazuje
  jen uživatel.

### 10. Kontrola

- stránky aplikace: text `…/miscellanea-decas-ii-liber-i-00-19.xml` (nebo `….full.xml`, podle
  názvu v `_data/text`), rejstříky
  `…/people`, `…/noble-houses`, `…/places`, `…/organizations` (generate je ve vývojové
  instanci kontroluje);
- tisk: `.\scripts\print-pdf.ps1` (nebo `generate -PrintPdf`), PDF v `build/print/`;
- dodávku zaznamenat (datum, DOCX, commit Jinks vypsaný `generate`) v `docs/changes.md`.

## Jedním krokem: `build-edition`

`scripts/build-edition.ps1` (Git Bash: `sh scripts/build-edition.sh`) spustí kroky 2–9
v pořadí; krok 4 (OpenRefine) zůstává ruční. Nápověda: `-Help` / `--help`.

| Fáze | Spouští | Krok |
|---|---|---|
| `convert` | `conversion.ps1` (edice): všechny rozsahy bez `active="false"`, jejichž DOCX existují; `-Range` je omezí | 2 |
| `check` | `check-conversion.ps1 -Docx <nejnovější DOCX odpovídající filtru 00-19>`; rozdíly jen varování; bez DOCX: přeskočeno s varováním | 3 |
| `keys` | `transfer-wikidata.ps1 -Insert` | 5 |
| `registers` | `openrefine-to-tei.ps1 -Stages download,convert`, `authorities.ps1`, `openrefine-to-tei.ps1 -Stages embed,merge` | 6 |
| `family-tree` | `vsdx-to-tei.ps1` (repozitář rodokmenů); není ve výchozích | 7 |
| `collect` | kopie do `_data` (text 00-19 s klíči, TEI bez klíčů ostatních aktivních rozsahů, rejstříky), záloha v `build/data-backup/<čas>/`, výsledky zkontrolované jako well-formed XML | 8 |

Výchozí fáze: `convert, check, keys, registers, collect`. Běží vždy v tomto pořadí; první
selhání běh zastaví (návratový kód 1). Potom `-Deploy`:

- `none` (výchozí) – konec; `_data` je připravené;
- `upload` – `upload-data.ps1 -Target <cíl>` (9B);
- `package` – `generate.ps1` (9A); s `-Target local` nechá instanci běžet s novými balíčky
  (`-Keep`), s jiným cílem následuje `install-packages.ps1 -Target <cíl>` (`-Force`
  přeinstaluje stejnou verzi).

Další volby: `-Range` (rozsahy fáze convert), `-Docx`, `-Offline` (bez stahování:
`openrefine-to-tei` bez `download`, `authorities -Stages enrich`), `-EditionRepo`,
`-FamilyTreeRepo` (nebo `BALBIN_EDITION_REPO`, `BALBIN_FAMILY_TREE_REPO`), `-DryRun` (jen
vypíše příkazy a kopie).

Typická spuštění:

```powershell
.\scripts\build-edition.ps1 -DryRun                    # co by se spustilo
.\scripts\build-edition.ps1 -Deploy package            # nový DOCX → lokální instance s novými balíčky (:8091)
.\scripts\build-edition.ps1 -Stages keys,registers,collect -Deploy upload   # nové exporty OpenRefine → data do běžící lokální instance
.\scripts\build-edition.ps1 -Stages registers,collect -Offline -Deploy upload   # rejstříky znovu z mezipamětí
.\scripts\build-edition.ps1 -Stages collect -Deploy package -Target production -Force   # hotové výsledky → produkce (uživatel)
```

Skripty edice běží ve stejném procesu PowerShellu (u verze `.sh` přes `bash`); jejich výstup
se zobrazuje tak, jak je, souhrn varování přijde na konci.

## Úskalí

- Texty bez faksimilí (Kniha II, Animadversiones: prázdné `pb/@facs`, žádné `facsimile`)
  přesto dostanou z ODD odkaz na manifest IIIF svědka; API odpoví 404 („unknown document or
  witness“), takže panel faksimile těchto textů zůstane prázdný (`docs/gotchas.md`).
- `check-conversion` končí kódem 1 při rozdílech i při chybě; `build-edition` proto sám
  vybere existující DOCX a bez něj kontrolu přeskočí.
- `authorities` po každém `openrefine-to-tei -Stages convert`, `embed` po `authorities`;
  jinak text na webu nese rejstříky bez autoritních dat.
- Nové kapitoly bez anotace nedostanou klíče: přenos hlásí jejich jména jako nespárovaná; web
  je zobrazí bez odkazů.
- Instalace datového balíčku nahradí data nahraná od té doby přes `upload-data`; jsou-li
  novější než XAR, nahrát je znovu.
- Rejstříky v `_data/entities` jsou to, co aplikace zobrazuje; `standOff` textu se nepoužívá
  (`docs/gotchas.md`).
- Duplicitní `xml:id` a odsazení v datech se opravují jen v kopiích (`src/run/prepare-data.xpl`);
  nahlásit je edici, aby se opravily u zdroje.
