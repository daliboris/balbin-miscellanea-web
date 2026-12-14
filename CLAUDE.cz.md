<!-- source-version: 2026-12-14T12:31:56 -->
# CLAUDE.md

Tento soubor poskytuje pokyny pro Claude Code (claude.ai/code) při práci s kódem v tomto repozitáři.

Webová edice českého překladu Balbínových *Miscellanea historica regni Bohemiae*: dva
balíčky generované Jinks a instalované do téže eXist-db, webová aplikace (zobrazení,
`apps/balbin-miscellanea`) a její datový balíček (text, rejstříky, indexace;
`apps/balbin-miscellanea-data`, profil `data-package`); vstupní data v `_data`, která
vytvářejí sesterské repozitáře edice (DOCX → TEI → rejstříky; `docs/data-workflow.md`).
Podrobnosti: `docs/development.md`; úskalí: `docs/gotchas.md`; historie:
`docs/changes.md`.

## Příkazy

```powershell
.\scripts\generate.ps1 -Keep    # čistá eXist-db + Jinks na :8091, přegenerování, kontrola; instance zůstane
.\scripts\generate.ps1 -PrintPdf   # totéž + PDF tisku testovacího dokumentu (build/print/)
.\scripts\generate.ps1          # totéž, instance se nakonec odstraní (při jakékoli chybě návratový kód 1)
.\scripts\print-pdf.ps1         # vytiskne testovací dokument do build/print/*.pdf tak, jak ho rozloží paged.js (běžící instance)
.\scripts\test-prefetch.ps1     # headless prohlížeč: heslo přednačte sousedy, další heslo z cache stránek (běžící instance)
.\scripts\upload-data.ps1       # nahraje text + rejstříky (_data, připravené) přes xst do datového balíčku, .env.local (localhost:8091)
.\scripts\upload-data.ps1 -Target production -Part registers   # totéž do .env.production, jen rejstříky
.\scripts\install-packages.ps1  # sestaví oba XAR (apps/*/build/) a nainstaluje je přes xst, nejdřív datový balíček, .env.local
.\scripts\install-packages.ps1 -Target production -Force   # totéž do .env.production, znovu nainstaluje stejné verze
.\scripts\install-packages.ps1 -Target production -Part users   # jen účty (_data/users/balbin-users.xar), jednou na server
.\scripts\build-edition.ps1 -DryRun   # DOCX → TEI → klíče → rejstříky (repozitář edice) → _data; jen vypíše
.\scripts\build-edition.ps1 -Deploy package   # totéž, potom generate -Keep (nová data v lokální instanci)
```

Git Bash: `KEEP=1 sh scripts/generate.sh`. Běh zkopíruje `_data` do datového balíčku (přes
XProc pipeline `src/run/prepare-data.xpl` v Morganě), nainstaluje a přegeneruje datový balíček a pak aplikaci
(u každého `jinks update -c config.json --sync`), zkompiluje ODD
(`api/actions/fix-odds`) a zkontroluje stránky a `exist.log`.

Změněné ODD v běžící instanci: nahrát přes REST a `POST api/actions/fix-odds` jako
`tei`/`simple` (příkazy v `docs/development.md`).

## Pravidla

- `apps/balbin-miscellanea/AGENTS.md` obsahuje pravidla generované aplikace: nejdřív měnit
  `config.json`, jinak vlastní soubory v něm registrované; nikdy neupravovat soubory
  uvedené v `.jinks.json`.
- Indexace (`collection.xconf`, `index.xql`) patří do datového balíčku
  (`apps/balbin-miscellanea-data`); soubory aplikace z edice nic neindexují a zůstávají
  ve vygenerované podobě. Aplikace najde data podle `defaults.data` ve svém `config.json`.
- `_data` je zdroj pravdy a nikdy se neopravuje ručně; nahrazuje se jen jako celek novou
  dodávkou z edice (`build-edition`, fáze `collect`, se zálohou v `build/data-backup/`).
  Úpravy pro web patří do kroku `src/xproc/prepare-data-xpc-lib.xpl` (XSLT v `src/xslt/`,
  aplikuje se na kopie; testy v `src/test/`) nebo do ODD.
  Výjimky, které edice nedodává: `_data/users/` (balíček účtů, hesla) a `_data/design/`
  (podklady k vizuální podobě); `collect` přepisuje jen své vlastní soubory.
- Skripty existují jako `.ps1` a `.sh` se stejným chováním (`scripts/lib.*`).
- Aplikaci ani datový balíček nikdy nenasazovat na vzdálený server (pokyn uživatele,
  2026-12-07).
