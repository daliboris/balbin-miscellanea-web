<!-- source-version: 2026-12-14T12:31:04 -->

# Skripty

Skripty pro generování, kontrolu a nasazení webové edice Balbínových *Miscellanea historica
regni Bohemiae*. Edice se skládá ze dvou balíčků instalovaných vedle sebe na jedné eXist-db:

- **datový balíček** `apps/balbin-miscellanea-data` – text, rejstříky, konfigurace indexů
  (kolekce `/db/apps/balbin-miscellanea-data/data`);
- **webová aplikace** `apps/balbin-miscellanea` – zobrazení; data čte z datového balíčku
  (`defaults.data` v jejím `config.json`).

Každý skript, který uživatel spouští, existuje ve dvou verzích se stejným chováním: `.ps1`
(PowerShell 7, Windows) a `.sh` (Git Bash, Linux/CI). Nápovědu vypíše s `-Help` / `-?`
(PowerShell) nebo `--help` / `-h` (Bash). Spouštějí se z kořene repozitáře. Podrobnosti
a souvislosti: `docs/development.md`; úskalí: `docs/gotchas.md`.

## Přehled

| Skript | Účel | Potřebuje běžící eXist-db |
| --- | --- | --- |
| `generate.ps1` / `.sh` | spustí čerstvou vývojovou instanci s Jinks, (pře)generuje oba balíčky, zkompiluje ODD, zkontroluje stránky a log | ne, spouští si vlastní (docker) |
| `print-pdf.ps1` / `.sh` (+ `print-pdf.mjs`) | vytiskne dokument do PDF tak, jak ho sází náhled tisku (paged.js) | ano, s aplikací (např. po `generate -Keep`) |
| `test-prefetch.ps1` / `.sh` (+ `test-prefetch.mjs`) | v headless prohlížeči ověří, že heslo rejstříku přednačte sousedy a další heslo přijde z cache stránek | ano, s aplikací (např. po `generate -Keep`) |
| `upload-data.ps1` / `.sh` | nahraje text a/nebo rejstříky z `_data` (připravené) do datového balíčku | ano, s nainstalovaným datovým balíčkem |
| `install-packages.ps1` / `.sh` | sestaví XARy obou balíčků a nainstaluje je přes xst | ano (eXist-db; balíčky mohou chybět) |
| `build-edition.ps1` / `.sh` | spustí skripty repozitáře edice (DOCX → TEI → klíče → rejstříky), zkopíruje výsledky do `_data`, volitelně nasadí (`upload-data` nebo `generate` + `install-packages`) | jen s `-Deploy upload` (nebo se vzdáleným cílem u `package`) |
| `lib.ps1` / `lib.sh` | společné funkce (dot-source / source), nespouštějí se přímo | – |
| `login.mjs` | přihlášení headless prohlížeče pro `print-pdf` a `test-prefetch` (importuje se), nespouští se přímo | – |

## Pořadí použití

0. **Nová data z edice** – nový DOCX s překladem nebo nové exporty OpenRefine: celý řetězec
   do `_data` a dál do aplikace (`docs/data-workflow.md`):

   ```powershell
   .\scripts\build-edition.ps1 -DryRun          # vypíše fáze
   .\scripts\build-edition.ps1 -Deploy package  # všechny fáze, potom generate -Keep
   ```

1. **Generování** – po změně `config.json`, ODD, vlastních souborů balíčků, verze Jinks
   nebo při prvním spuštění:

   ```powershell
   .\scripts\generate.ps1 -Keep
   ```

   Instance zůstane běžet na `http://localhost:8091/exist/apps/balbin-miscellanea/`.
   Bez `-Keep` se instance na konci odstraní (vhodné pro kontrolu, CI).

2. **Kontrola tisku** (volitelně) – v běžící instanci z kroku 1:

   ```powershell
   .\scripts\print-pdf.ps1
   ```

   Nebo obojí najednou: `.\scripts\generate.ps1 -PrintPdf` (s `-Keep` instance zůstane).

3. **Aktualizace jen dat** – když se změnila jen `_data` (text nebo rejstříky) a balíčky
   jsou už nainstalované; není potřeba přegenerování, reindexace ani kompilace ODD:

   ```powershell
   .\scripts\upload-data.ps1                    # .env.local
   .\scripts\upload-data.ps1 -Part registers
   ```

4. **Instalace balíčků do jiné eXist-db** (nebo místní reinstalace) – poté, co `generate`
   vytvořil zdroje balíčků včetně dat:

   ```powershell
   .\scripts\install-packages.ps1 -DryRun       # sestavit, ukázat příkazy xst
   .\scripts\install-packages.ps1               # .env.local
   .\scripts\install-packages.ps1 -Target production -Force
   ```

   Instalace datového balíčku nahradí celou jeho kolekci, takže data nahraná mezitím přes
   `upload-data` nahradí ta z XARu; podle potřeby pak spusťte `upload-data` znovu.
   Instalace aplikace data nemění.

Pozn.: podle pravidla uživatele se aplikace ani datový balíček nikdy nenasazují na vzdálený
server (2026-12-07); `-Target production` spouští uživatel sám.

## generate.ps1 / generate.sh

Vygeneruje nebo aktualizuje oba balíčky pomocí Jinks v čerstvé vývojové instanci
a zkontroluje výsledek.

**Kroky**

1. Ověří, že klon Jinks je na posledním `origin/main`; stáhne knihovny (roaster, jwt,
   crypto, jinks-templates, tei-publisher-lib) a sestaví XAR Jinks do `docker/jinks/xar`,
   pokud chybí.
2. Spustí docker kontejner `balbin-miscellanea-jinks` s novým svazkem (admin s prázdným
   heslem, naslouchá jen na `127.0.0.1`).
3. Zkopíruje `_data` do zdroje datového balíčku přes `src/run/prepare-data.xpl` (oddíl
   „Příprava dat“) a tamtéž i dokument
   úvodní stránky (vlastní, `src/landing/landing.xml`).
4. Nejdřív pro datový balíček, pak pro aplikaci: při prvním běhu (bez `.jinks.json`)
   `jinks create -c config.json` a kopie do `apps/<balíček>` bez přepisování existujících
   souborů; pak sestavení Antem, instalace, `jinks update -c config.json --sync` (účet
   `tei`/`simple`), změněné soubory se vrátí do `apps/<balíček>`.
5. Zkompiluje ODD aplikace (`api/actions/fix-odds`) a uzavře data anonymním uživatelům
   (`src/xquery/set-data-permissions.xq`, `docs/development.md`, oddíl Login).
6. Zkontroluje stránky aplikace jako čtenář `tei`/`simple` (HTTP status a chybové stránky;
   `READER_USER`/`READER_PASS` účet přepíší), přístup anonymního uživatele (úvodní stránka
   200, ostatní stránky 302, fragmenty a data 401) a řádky `ERROR`/`FATAL` v `exist.log`.
7. S `-PrintPdf`: spustí `print-pdf` na testovací dokument.

**Vstup**

- `_data/text/*.xml`, `_data/entities/*.xml` (jen čtení, nikdy se nemění);
- `apps/balbin-miscellanea/config.json`, `apps/balbin-miscellanea-data/config.json`
  a vlastní soubory balíčků;
- místní klon Jinks: `-JinksDir` / `JINKS_DIR`, výchozí `V:\Projekty\Github\e-editiones\jinks`
  (Bash `/v/Projekty/Github/e-editiones/jinks`);
- `docker/jinks` (Dockerfile instance).

**Parametry** (Bash: proměnné prostředí)

| PowerShell | Bash | Význam |
| --- | --- | --- |
| `-Port N` | `JINKS_PORT=N` | port na localhostu, výchozí 8091 |
| `-Keep` | `KEEP=1` | ponechat instanci běžet |
| `-PrintPdf` | `PRINT_PDF=1` | na konci vytisknout testovací dokument do PDF |
| `-JinksDir DIR` | `JINKS_DIR=DIR` | místní klon Jinks |

**Výstup**

- aktualizované zdroje `apps/balbin-miscellanea/` a `apps/balbin-miscellanea-data/`
  (včetně `data/` s připravenými kopiemi `_data`, které nejsou v gitu; `.existdb.json`
  pro instanci);
- `docker/jinks/xar/` – knihovny a XAR Jinks;
- logy v `build/`: `<balíček>-create.log`, `<balíček>-update.log`, `fix-odds.json`,
  `check.html` (tělo poslední kontrolované stránky);
- s `-PrintPdf`: `build/print/miscellanea-decas-ii-liber-i-00-19.test.pdf`;
- použitý commit Jinks (vypíše se; zapište ho do `docs/changes.md`).

**Vyžaduje** v PATH: git, docker, ant, npm/npx, Morgana (MorganaXProc-IIIse); Bash navíc curl;
s `-PrintPdf` node 22+ a Edge nebo Chrome.

**Návratové kódy**: 0 úspěch, 1 jakékoli selhání (generování, synchronizace, ODD, oprávnění,
kontrola stránek nebo přístupu, PDF).

## print-pdf.ps1 / print-pdf.sh (print-pdf.mjs)

Načte tiskové HTML dokumentu (výstup `print` z `balbin.odd` s polyfillem paged.js)
v headless Edge nebo Chrome, počká, až paged.js dokončí sazbu (počet stran se 4 s nezměnil),
a uloží PDF. Práci dělá `print-pdf.mjs`; vlastní `--print-to-pdf` prohlížeče na paged.js
nečeká. Prohlížeč se nejdřív přihlásí jako čtenář (`login.mjs`: `/api/login`, cookies
předané prohlížeči).

**Vstup**: běžící instance s aplikací na localhostu (např. po `generate -Keep`); dokument
v datové kolekci aplikace.

| PowerShell | Bash | Význam |
| --- | --- | --- |
| `-Document PATH` | `-d, --document` | dokument, výchozí `miscellanea-decas-ii-liber-i-00-19.test.xml` (předmluva a kapitoly I–III, rychlé) |
| `-Out FILE` | `-o, --out` | soubor PDF, výchozí `build/print/<název dokumentu>.pdf` |
| `-Port N` | `-p, --port` | port, výchozí `JINKS_PORT`, jinak 8091 |
| `-Browser EXE` | `-b, --browser` | Edge nebo Chrome, výchozí `BROWSER`, jinak obvyklá místa instalace |
| `-Timeout S` | `-t, --timeout` | sekundy čekání na paged.js, výchozí 600 (celý dokument trvá asi 5 min) |
| `-Reader NAME` | `-r, --reader` | účet, kterým se prohlížeč přihlásí (skupina `tei`), výchozí `READER_USER`, jinak `tei` |
| `-ReaderPassword PW` | `-R, --reader-password` | jeho heslo, výchozí `READER_PASS`, jinak `simple` |

**Výstup**: PDF (výchozí `build/print/<název dokumentu>.pdf`). Referenční PDF tištěné knihy
pro porovnání: `_data/print/balbin.pdf`, `_data/print/balbin.test.pdf`.

**Vyžaduje**: Node 22+, Edge nebo Chrome.

**Návratové kódy**: 0 PDF zapsáno, 1 selhání (server, prohlížeč, žádné strany, timeout),
2 chybné argumenty.

## test-prefetch.ps1 / test-prefetch.sh (test-prefetch.mjs)

Vyprázdní cache stránek aplikace (`modules/page-cache.xql`), otevře heslo rejstříku
v headless Edge nebo Chrome, počká, než prohlížeč přednačte sousední hesla
(`<link rel="prefetch">` bloku `toolbar`, `templates/balbin-blocks.html`), přejde odkazem
„Další“ a vypíše požadavky na stránky hesel (začátek, trvání, prefetch nebo dokument, stav,
hlavička `X-Page-Cache`). Projde, když heslo má prefetch odkazy, každý byl vyžádán jako
prefetch (`Sec-Purpose: prefetch`) a další heslo přišlo z cache stránek (`hit`). Prohlížeč se
nejdřív přihlásí jako čtenář (`login.mjs`). Souvislosti: `docs/development.md`, oddíly
Register pages, Login a Page cache.

**Vstup**: běžící instance s aplikací na localhostu (např. po `generate -Keep`).

| PowerShell | Bash | Význam |
| --- | --- | --- |
| `-Entry PATH` | `-e, --entry` | stránka hesla v aplikaci, výchozí `people/wikidata-Q868` |
| `-Port N` | `-p, --port` | port, výchozí `JINKS_PORT`, jinak 8091 |
| `-Browser EXE` | `-b, --browser` | Edge nebo Chrome, výchozí `BROWSER`, jinak obvyklá místa instalace |
| `-Wait S` | `-w, --wait` | sekundy mezi načtením hesla a kliknutím na „Další“, výchozí 6 |
| `-NoClear` | `-n, --no-clear` | ponechat cache stránek (výchozí: nejdřív ji vyprázdnit) |
| `-User NAME` | `-u, --user` | uživatel, který cache vyprázdní, výchozí `EXISTDB_USER`, jinak `admin` |
| `-Password PW` | `-P, --password` | heslo, výchozí `EXISTDB_PASS`, jinak prázdné |
| `-Reader NAME` | `-r, --reader` | účet, kterým se prohlížeč přihlásí (skupina `tei`), výchozí `READER_USER`, jinak `tei` |
| `-ReaderPassword PW` | `-R, --reader-password` | jeho heslo, výchozí `READER_PASS`, jinak `simple` |

```powershell
.\scripts\test-prefetch.ps1
.\scripts\test-prefetch.ps1 -Entry places/wikidata-Q1085 -Wait 10
```

**Výstup**: požadavky a řádky `OK` nebo `FAIL` na konzoli. Změřeno 2026-12-13 v Edge:
heslo 1,8 s (`miss`), oba prefetche 1,5–1,9 s, další heslo 0,27–0,36 s (`hit`).

**Vyžaduje**: Node 22+, Edge nebo Chrome.

**Návratové kódy**: 0 kontrola prošla, 1 kontrola selhala nebo chyba (server nedostupný,
prohlížeč), 2 chybné argumenty.

## upload-data.ps1 / upload-data.sh

Připraví kopie `_data` (stejně jako `generate`, přes `src/run/prepare-data.xpl`) do
`build/upload/<target>/data` a nahraje je přes xst do datového balíčku:

| Část | Zdroj | Cílová kolekce |
| --- | --- | --- |
| `text` | `_data/text/*.xml` bez `*.test.xml` | `<DATA_COLLECTION>` |
| `registers` | `_data/entities/*.xml` (persons, noble-houses, places, organizations) | `<DATA_COLLECTION>/registers` |

Dokumenty stejného jména se nahradí; eXist-db je při uložení zaindexuje podle
`collection.xconf` datového balíčku. Potom se data znovu uzavřou anonymním uživatelům přes
`xst execute` (`src/xquery/set-data-permissions.xq` s kolekcí cíle, kopie
v `build/upload/<target>/`); xst ukládá nové zdroje čitelné pro guest.

**Vstup**: `_data`; env soubor `.env.<target>` v kořeni repozitáře (šablona `.env.example`):
`EXISTDB_SERVER` (jen schéma, host, port), účet redaktora `EDITOR_USER`, `EDITOR_PASS`
(člen skupiny `tei`, např. `redaktor`; bez nich `EXISTDB_USER`, `EXISTDB_PASS`), volitelně
`DATA_COLLECTION` (výchozí `/db/apps/balbin-miscellanea-data/data`). Účet dostane xst
v proměnných prostředí (mají přednost před souborem); `EXISTDB_SERVER` shellu se
ignoruje. Redaktor uzavře dokumenty vytvořené nahráním; nahrazené jen zkontroluje.

| PowerShell | Bash | Význam |
| --- | --- | --- |
| `-Target NAME` | `-t, --target` | env soubor `.env.<NAME>`, výchozí `local` |
| `-EnvFile FILE` | `-f, --env-file` | cesta k env souboru, má přednost před targetem |
| `-Part PART` | `-p, --part` | `all` (výchozí), `text`, `registers` |
| `-WithTest` | `-w, --with-test` | nahrát i testovací dokument `*.test.xml` |
| `-DryRun` | `-n, --dry-run` | připravit kopie a ukázat, co by se nahrálo, bez připojení |

**Výstup**: `build/upload/<target>/data/` (připravené kopie) a dokumenty v databázi.

**Vyžaduje**: Morgana (MorganaXProc-IIIse), xst (`npm install -g @existdb/xst`).

**Návratové kódy**: 0 nahráno, 1 selhání (Morgana, připojení, nahrávání, oprávnění),
2 chybné argumenty nebo env soubor.

## install-packages.ps1 / install-packages.sh

Sestaví oba balíčky Antem a nainstaluje je přes xst, datový balíček jako první:

1. `apps/balbin-miscellanea-data` → `apps/balbin-miscellanea-data/build/balbin-miscellanea-data-<verze>.xar`
2. `apps/balbin-miscellanea` → `apps/balbin-miscellanea/build/balbin-miscellanea-<verze>.xar`

Verze je ta z `expath-pkg.xml` balíčku. Datový balíček musí obsahovat text a rejstříky
v `apps/balbin-miscellanea-data/data` (tam je dává `generate`, včetně testovacího
dokumentu); jinak ho skript odmítne sestavit. Testovací dokument (`*.test.xml`) se do XAR
nedostane, není-li zadáno `-WithTest`, stejně jako u `upload-data`. Odmítne i data, která neodpovídají `_data`
(po nové dodávce neproběhl `generate`: kopie chybí, je starší než její soubor v `_data`
nebo ho nemá; s `-NoBuild` XAR starší než data; `*.test.xml` se neporovnává). Už nainstalovanou verzi xst přeskočí;
`-Force` ji nainstaluje znovu. Po datovém balíčku se data uzavřou anonymním uživatelům
přes `xst execute` (`src/xquery/set-data-permissions.xq`; instalace je nechá čitelná pro
guest).

**Vstup**: zdroje balíčků v `apps/`; env soubor jako u `upload-data`, s účtem správce
`ADMIN_USER`, `ADMIN_PASS` (DBA, např. admin; bez nich `EXISTDB_USER`, `EXISTDB_PASS`).

| PowerShell | Bash | Význam |
| --- | --- | --- |
| `-Target NAME` | `-t, --target` | env soubor `.env.<NAME>`, výchozí `local` |
| `-EnvFile FILE` | `-f, --env-file` | cesta k env souboru, má přednost před targetem |
| `-Part PART` | `-p, --part` | `all` (výchozí), `data`, `app`, `users` (jen účty, `_data/users/balbin-users.xar`, nesestavuje se; není součástí `all`) |
| `-NoBuild` | `-b, --no-build` | nainstalovat XARy, které už jsou v `apps/*/build/` |
| `-WithTest` | `-w, --with-test` | testovací dokument `*.test.xml` i v XAR datového balíčku |
| `-Force` | `--force` | přeinstalovat stejnou verzi |
| `-DryRun` | `-n, --dry-run` | sestavit a ukázat příkazy xst, bez připojení |

**Výstup**: XARy v `apps/*/build/` a nainstalované balíčky.

**Vyžaduje**: ant, xst.

**Návratové kódy**: 0 nainstalováno (nebo přeskočeno jako aktuální), 1 selhání (sestavení,
připojení, instalace), 2 chybné argumenty, env soubor, chybějící data nebo data neodpovídající `_data`.

## lib.ps1 / lib.sh

Společné funkce skriptů (udržovat obě verze v souladu): připojení a XQuery přes REST,
instalace a odebrání XARu, příprava instance Jinks (`Initialize-Jinks`,
`Start-JinksInstance`), kopírování dat (`Copy-Data`, `Copy-Landing`), kompilace ODD,
`.existdb.json`, pevná verze Jinks CLI (`@teipublisher/jinks-cli@2.6.0`), kontrola stránek
a logu (seznam kontrolovaných stránek `$AppPages` / `APP_PAGES`).

## Příprava dat

`Copy-Data` / `copy_data` z `lib.*` spouštějí v Morganě XProc pipeline
`src/run/prepare-data.xpl` (2026-12-13 nahradila `scripts/prepare-data.xsl`); zdrojová data
se nemění. Kroky pro každý soubor:

1. odstraní odsazení mezi prvky (textové uzly jen z bílých znaků se zalomením řádku mimo
   `xml:space="preserve"`), které by se jinak zobrazilo jako mezera před interpunkcí;
2. zajistí jedinečné hodnoty `xml:id`: první výskyt si hodnotu ponechá, další dostanou
   příponu `-dup2`, `-dup3` …;
3. jen text: označí Balbínovy latinské odkazy (`tei:bibl[@resp = '#bb']`) `xml:lang="la"`;
4. jen text: pevné mezery v českém textu (jednopísmenná slova, zkratky, iniciály, řadové
   a panovnické číslovky, jednotky).

Podrobnosti, samostatné spuštění a testy: `docs/development.md`, „Příprava dat pro web“.
Opravy dat pro web patří do kroku pipeline (nebo do ODD), ne do `_data`.

## build-edition.ps1 / build-edition.sh

Spustí celý postup zpracování dat z `docs/data-workflow.md` jedním krokem: spouštěcí skripty
repozitáře edice (`balbin-miscellanea-edition`, volitelně `balbin-miscellanea-family-tree`)
v dokumentovaném pořadí, kopii jejich výsledků do `_data` a volitelné nasazení. Ruční anotace
v OpenRefine jeho součástí není.

| Fáze | Spouští |
| --- | --- |
| `convert` | `src/scripts/conversion.ps1` edice: všechny rozsahy bez `active="false"`, jejichž DOCX existují (`-Range` je omezí) |
| `check` | `src/scripts/check-conversion.ps1 -Docx <nejnovější DOCX odpovídající file-filter 00-19>`; rozdíly (kód 1) jen varování; bez DOCX přeskočeno s varováním |
| `keys` | `src/scripts/transfer-wikidata.ps1 -Insert` |
| `registers` | `openrefine-to-tei.ps1 -Stages download,convert`, `authorities.ps1`, `openrefine-to-tei.ps1 -Stages embed,merge` |
| `family-tree` | `src/scripts/vsdx-to-tei.ps1` repozitáře rodokmenů (není ve výchozích; do `_data` se nekopíruje) |
| `collect` | texty → `_data/text`, jeden na rozsah bez `active="false"`: `local/edition/text/wikidata/tei/<výsledek přenosu>.full.xml`, míří-li na TEI rozsahu některý `bne:transfer`, jinak TEI bez klíčů `local/edition/text/output/tei/<output-file-name>` (dosud nezkonvertovaný: přeskočen s varováním); `local/edition/entities/wikidata/tei/{persons,noble-houses,places,organizations}.xml` → `_data/entities`; vše se nejdřív zkontroluje jako well-formed, nahrazené soubory se zálohují do `build/data-backup/<čas>/` |

Fáze běží v tomto pořadí bez ohledu na pořadí zadání; první selhání běh zastaví.

**Vstup**: repozitář edice (`-EditionRepo` / `BALBIN_EDITION_REPO`, výchozí
`V:\Projekty\Github\Daliboris\balbin-miscellanea\balbin-miscellanea-edition`) a jeho datová
složka `..\local\edition`; pro `family-tree` repozitář rodokmenů; pro nasazení env soubor
`.env.<cíl>`.

| PowerShell | Bash | Význam |
| --- | --- | --- |
| `-Stages SEZNAM` | fáze jako argumenty (`convert check …` nebo `convert,check`) | fáze, výchozí `convert, check, keys, registers, collect` |
| `-Deploy REŽIM` | `-d, --deploy` | `none` (výchozí), `upload` (`upload-data`), `package` (`generate`; s jiným cílem než `local` potom `install-packages`) |
| `-Target JMÉNO` | `-t, --target` | env soubor `.env.<JMÉNO>`, výchozí `local` |
| `-Range ID` | `-r, --range` (lze opakovat) | rozsahy `convert`, výchozí všechny aktivní rozsahy, jejichž DOCX existují |
| `-Docx SOUBOR` | `--docx` | DOCX pro `check`, výchozí nejnovější odpovídající filtru 00-19 |
| `-Offline` | `-o, --offline` | bez stahování (`openrefine-to-tei` bez `download`, `authorities -Stages enrich`) |
| `-Force` | `--force` | `install-packages -Force` u `package` se vzdáleným cílem |
| `-EditionRepo SLOŽKA` | `-e, --edition-repo` | klon edice |
| `-FamilyTreeRepo SLOŽKA` | `--family-tree-repo` | klon rodokmenů (`BALBIN_FAMILY_TREE_REPO`) |
| `-DryRun` | `-n, --dry-run` | jen vypíše příkazy a kopie |

**Výstup**: výsledky edice v `local/edition`, nahrazené `_data` (záloha v
`build/data-backup/`), s `-Deploy` výsledky `upload-data` / `generate` / `install-packages`.

**Vyžaduje**: co potřebují volané skripty: Morgana, Python 3 (check), síť (Wikidata, NKČR,
BDČZ, není-li `-Offline`); pro nasazení viz výše. Verze pro Bash kontroluje well-formedness
přes `xmllint`, jinak Saxonem (s `src/xslt/remove-indentation.xsl`).

**Návratové kódy**: 0 úspěch (varování vypsaná na konci), 1 selhala fáze nebo nasazení,
2 chybné argumenty nebo chybějící repozitář.
