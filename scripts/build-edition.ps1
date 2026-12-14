<#
.SYNOPSIS
    Build the data of the web edition in one step: translation DOCX -> TEI -> Wikidata keys -> registers with
    authority data -> _data -> (optionally) the web app; Windows version of build-edition.sh, same behaviour.

.DESCRIPTION
    Runs the launch scripts of the sibling repository balbin-miscellanea-edition (and optionally of
    balbin-miscellanea-family-tree) in the documented order, copies their results into _data of this
    repository and, on request, deploys them with the scripts of this repository. The whole workflow is
    described in docs/data-workflow.md.

    Stages (always run in this order; -Stages selects a subset):

      convert      edition: src/scripts/conversion.ps1 [-Range <Range>]
                   DOCX (local/edition/text/input/docx) -> TEI, Jinn-tap, OpenRefine data (text/output);
                   without -Range all ranges of src/data/conversion.xml not marked active="false" whose
                   DOCX files exist
      check        edition: src/scripts/check-conversion.ps1 -Docx <Docx>
                   wording of the DOCX vs. the TEI of 00-19; differences are a warning, not a failure;
                   without a DOCX of the range 00-19 the check is skipped with a warning
      keys         edition: src/scripts/transfer-wikidata.ps1 -Insert
                   keys from the OpenRefine exports into the range files, then into the new 00-19
      registers    edition: openrefine-to-tei.ps1 -Stages download,convert; authorities.ps1;
                   openrefine-to-tei.ps1 -Stages embed,merge
                   registers with Wikidata and NKCR/BDCZ data, registers embedded into <text>.full.xml
      family-tree  family tree: src/scripts/vsdx-to-tei.ps1 (not in the default; the web app does not show
                   the family trees yet, the TEI stays in local/family-tree/output/tei)
      collect      copies the results into _data (old files backed up in build/data-backup/<time>):
                   texts -> _data/text, for every range of src/data/conversion.xml not marked
                   active="false": the keyed text with registers <transfer result>.full.xml
                   (local/edition/text/wikidata/tei) when a bne:transfer of src/data/wikidata-insertion.xml
                   targets the TEI of the range, otherwise the TEI of the conversion without keys
                   (local/edition/text/output/tei/<output-file-name>; a range not converted yet is
                   skipped with a warning)
                   local/edition/entities/wikidata/tei/{persons,noble-houses,places,organizations}.xml
                     -> _data/entities

    Default stages: convert, check, keys, registers, collect.

    Deployment after the stages (-Deploy):

      none      nothing (default); _data is ready for generate / upload-data / install-packages
      upload    scripts/upload-data.ps1 -Target <Target>: text and registers into the data package of a
                running instance (packages installed already)
      package   scripts/generate.ps1 (fresh development instance, both packages regenerated with the new
                data, XARs in apps/*/build/); with -Target local the instance stays running (-Keep) and
                the packages are installed in it, otherwise scripts/install-packages.ps1 -Target <Target>
                installs both XARs into that instance afterwards

    OpenRefine itself (annotation of the entities) is manual and is not part of this script: the stages
    keys and registers read its JSON exports from local/edition/entities/open-refine.

    Exit codes: 0 success (warnings possible), 1 a stage or the deployment failed (the following ones are
    not run), 2 bad arguments or missing repositories.

.PARAMETER Stages
    Stages to run, in any order (they always run in the order above): convert, check, keys, registers,
    family-tree, collect. Default: convert, check, keys, registers, collect.

.PARAMETER Deploy
    none (default), upload or package; see the description.

.PARAMETER Target
    Env file .env.<Target> of this repository used by -Deploy upload and package. Default: local
    (localhost:8091). Deploying to a remote server is for the user to run.

.PARAMETER Range
    Ranges of chapters converted by the stage convert (ids from src/data/conversion.xml of the edition).
    Default: all ranges not marked active="false" whose DOCX files exist (the default of conversion.ps1).
    The stage check works with 00-19, keys with the ranges of src/data/wikidata-insertion.xml, collect
    with all active ranges.

.PARAMETER Docx
    DOCX compared by the stage check (path relative to the current directory). Default: the newest DOCX in
    local/edition/text/input/docx matching the file-filter of the range 00-19 (src/data/conversion.xml).

.PARAMETER Offline
    Do not download: registers run openrefine-to-tei without the stage download and authorities only with
    the stage enrich (records from the cache).

.PARAMETER Force
    With -Deploy package and a remote target: reinstall packages of the same version (install-packages -Force).

.PARAMETER EditionRepo
    Clone of balbin-miscellanea-edition. Default: BALBIN_EDITION_REPO, otherwise
    V:\Projekty\Github\Daliboris\balbin-miscellanea\balbin-miscellanea-edition. Its data directory is
    ..\local\edition next to it.

.PARAMETER FamilyTreeRepo
    Clone of balbin-miscellanea-family-tree (stage family-tree only). Default: BALBIN_FAMILY_TREE_REPO,
    otherwise balbin-miscellanea-family-tree next to the edition repository.

.PARAMETER DryRun
    Show the commands and the copies of every stage without running or copying anything.

.PARAMETER Help
    Show this help and exit.

.EXAMPLE
    .\scripts\build-edition.ps1 -DryRun

.EXAMPLE
    .\scripts\build-edition.ps1

.EXAMPLE
    .\scripts\build-edition.ps1 -Deploy package

.EXAMPLE
    .\scripts\build-edition.ps1 -Stages registers,collect -Offline -Deploy upload

.EXAMPLE
    .\scripts\build-edition.ps1 -Stages collect -Deploy package -Target production -Force
#>
[CmdletBinding()]
param(
    [string[]] $Stages = @('convert', 'check', 'keys', 'registers', 'collect'),
    [string] $Deploy = 'none',
    [string] $Target = 'local',
    [string[]] $Range = @(),
    [string] $Docx = '',
    [switch] $Offline,
    [switch] $Force,
    [string] $EditionRepo = '',
    [string] $FamilyTreeRepo = '',
    [switch] $DryRun,
    [switch] $Help
)
if ($Help) { Get-Help $PSCommandPath -Detailed | Out-String; exit 0 }
#Requires -Version 7

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$AllStages = 'convert', 'check', 'keys', 'registers', 'family-tree', 'collect'
$Registers = 'persons', 'noble-houses', 'places', 'organizations'

function Stop-Usage([string] $Message) {
    Write-Error "build-edition: $Message" -ErrorAction Continue
    exit 2
}

# --- arguments ---------------------------------------------------------------------------

$Stages = @($Stages | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
foreach ($s in $Stages) {
    if ($s -notin $AllStages) { Stop-Usage "unknown stage '$s' (stages: $($AllStages -join ', '))" }
}
$Range = @($Range | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
if ($Deploy -notin 'none', 'upload', 'package') { Stop-Usage "-Deploy must be none, upload or package, not '$Deploy'" }
if ($Target -notmatch '^[\w-]+$') { Stop-Usage "invalid -Target '$Target'" }
if ($Stages.Count -eq 0 -and $Deploy -eq 'none') { Stop-Usage 'nothing to do (no stage, -Deploy none)' }

if (-not $EditionRepo) {
    $EditionRepo = if ($env:BALBIN_EDITION_REPO) { $env:BALBIN_EDITION_REPO } `
        else { 'V:\Projekty\Github\Daliboris\balbin-miscellanea\balbin-miscellanea-edition' }
}
$needsEdition = @($Stages | Where-Object { $_ -ne 'family-tree' }).Count -gt 0
if ($needsEdition -and -not (Test-Path -PathType Leaf (Join-Path $EditionRepo 'src\data\conversion.xml'))) {
    Stop-Usage "edition repository not found: $EditionRepo (-EditionRepo, BALBIN_EDITION_REPO)"
}
$EditionRepo = [IO.Path]::GetFullPath($EditionRepo)
$EditionScripts = Join-Path $EditionRepo 'src\scripts'
# unversioned data directory of the edition, next to the repository (src/run/local.README.md there)
$Local = Join-Path (Split-Path -Parent $EditionRepo) 'local\edition'

if (-not $FamilyTreeRepo) {
    $FamilyTreeRepo = if ($env:BALBIN_FAMILY_TREE_REPO) { $env:BALBIN_FAMILY_TREE_REPO } `
        else { Join-Path (Split-Path -Parent $EditionRepo) 'balbin-miscellanea-family-tree' }
}
if ('family-tree' -in $Stages -and -not (Test-Path -PathType Leaf (Join-Path $FamilyTreeRepo 'src\scripts\vsdx-to-tei.ps1'))) {
    Stop-Usage "family tree repository not found: $FamilyTreeRepo (-FamilyTreeRepo, BALBIN_FAMILY_TREE_REPO)"
}
if ($Docx) { $Docx = [IO.Path]::GetFullPath($Docx, (Get-Location).Path) }

# --- running the scripts -------------------------------------------------------------------

$Warnings = [Collections.Generic.List[string]]::new()

# run a launch script in this process and return its exit code; $Warn lists exit codes that are only
# warnings. The output goes to the console, not into the result.
function Invoke-Script([string] $Stage, [string] $Script, [hashtable] $Arguments = @{}, [int[]] $Warn = @()) {
    $shown = foreach ($k in $Arguments.Keys) {
        $v = $Arguments[$k]
        if ($v -is [bool]) { "-$k" } else { "-$k $(@($v) -join ',')" }
    }
    Write-Host "`n=== [$Stage] $Script $($shown -join ' ')" -ForegroundColor Cyan
    if ($DryRun) { return 0 }
    $global:LASTEXITCODE = 0
    try { & $Script @Arguments | Out-Host }
    catch { Write-Host "$_" -ForegroundColor Red; return 1 }
    $code = $LASTEXITCODE
    if ($code -ne 0 -and $code -in $Warn) {
        $Warnings.Add("[$Stage] $(Split-Path -Leaf $Script) ended with exit code $code")
        return 0
    }
    return $code
}

function Stop-Failed([string] $Stage, [int] $Code) {
    Write-Error "build-edition: stage $Stage failed (exit code $Code); the following stages were not run" -ErrorAction Continue
    exit 1
}

# text documents for the web, one per range of src/data/conversion.xml not marked active="false": the
# keyed text with registers (bne:transfer/@result of src/data/wikidata-insertion.xml with the suffix
# .full.xml given by openrefine-to-tei embed) when a transfer targets the TEI of the range, otherwise
# the TEI of the conversion without keys. Results of transfers whose target is no active range are
# included too. Objects with Path, Required (keyed texts must exist, plain TEI may be missing), Range.
function Get-TextDocuments {
    [xml] $conversion = Get-Content -Raw -Encoding utf8 (Join-Path $EditionRepo 'src\data\conversion.xml')
    [xml] $insertion = Get-Content -Raw -Encoding utf8 (Join-Path $EditionRepo 'src\data\wikidata-insertion.xml')
    $keyed = [ordered]@{}
    foreach ($t in $insertion.DocumentElement.ChildNodes | Where-Object { $_.LocalName -eq 'transfer' }) {
        $keyed[$t.GetAttribute('target')] = $t.GetAttribute('result') -replace '\.xml$', '.full.xml'
    }
    $output = $conversion.DocumentElement.GetAttribute('output-directory')
    $docs = [Collections.Generic.List[object]]::new()
    foreach ($r in $conversion.DocumentElement.ChildNodes | Where-Object { $_.LocalName -eq 'range' }) {
        if ($r.GetAttribute('active') -eq 'false') { continue }
        $tei = "${output}tei/$($r.GetAttribute('output-file-name'))"
        if ($keyed.Contains($tei)) {
            $docs.Add([pscustomobject]@{ Path = $keyed[$tei]; Required = $true; Range = $r.GetAttribute('id') })
            $keyed.Remove($tei)
        }
        else {
            $docs.Add([pscustomobject]@{ Path = $tei; Required = $false; Range = $r.GetAttribute('id') })
        }
    }
    foreach ($k in $keyed.Keys) { $docs.Add([pscustomobject]@{ Path = $keyed[$k]; Required = $true; Range = '' }) }
    foreach ($d in $docs) { $d.Path = Join-Path $Local ($d.Path -replace '/', '\') }
    $docs
}

# DOCX compared by the stage check: the newest file of the input directory matching the file-filter of
# the range 00-19 in src/data/conversion.xml (the one the stage convert reads); $null when there is none
function Find-CheckDocx {
    [xml] $xml = Get-Content -Raw -Encoding utf8 (Join-Path $EditionRepo 'src\data\conversion.xml')
    $range = $xml.DocumentElement.ChildNodes | Where-Object { $_.LocalName -eq 'range' -and $_.GetAttribute('id') -eq '00-19' }
    if (-not $range) { return $null }
    $dir = Join-Path $Local ($xml.DocumentElement.GetAttribute('input-directory') -replace '/', '\')
    if (-not (Test-Path -PathType Container $dir)) { return $null }
    $filter = $range.GetAttribute('file-filter')
    $found = Get-ChildItem -File $dir -Filter '*.docx' | Where-Object { $_.Name -cmatch $filter } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($found) { $found.FullName } else { $null }
}

# copy the results of the edition into _data, backing up the files replaced
function Copy-Results {
    $copies = @()
    foreach ($d in Get-TextDocuments) {
        if (-not $d.Required -and -not (Test-Path -PathType Leaf $d.Path)) {
            $Warnings.Add("[collect] range $($d.Range) skipped: not converted yet ($($d.Path))")
            Write-Host "  range $($d.Range): $($d.Path) missing, skipped" -ForegroundColor Yellow
            continue
        }
        $copies += , @($d.Path, (Join-Path $Root '_data\text'))
    }
    foreach ($r in $Registers) {
        $copies += , @((Join-Path $Local "entities\wikidata\tei\$r.xml"), (Join-Path $Root '_data\entities'))
    }
    $missing = @($copies | Where-Object { -not (Test-Path -PathType Leaf $_[0]) } | ForEach-Object { $_[0] })
    if ($missing.Count -gt 0 -and -not $DryRun) {
        Write-Host "missing results of the edition:`n  $($missing -join "`n  ")" -ForegroundColor Red
        return 1
    }
    foreach ($c in $copies) {
        try { [xml] (Get-Content -Raw -Encoding utf8 $c[0]) | Out-Null }
        catch {
            if ($DryRun) { continue }
            Write-Host "not well-formed XML: $($c[0]): $_" -ForegroundColor Red
            return 1
        }
    }
    $backup = Join-Path $Root "build\data-backup\$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    foreach ($c in $copies) {
        $name = Split-Path -Leaf $c[0]
        $dest = Join-Path $c[1] $name
        Write-Host "  $($c[0]) -> $dest"
        if ($DryRun) { continue }
        if (Test-Path -PathType Leaf $dest) {
            $sub = Join-Path $backup (Split-Path -Leaf $c[1])
            New-Item -ItemType Directory -Force $sub | Out-Null
            Copy-Item $dest $sub
        }
        New-Item -ItemType Directory -Force $c[1] | Out-Null
        Copy-Item $c[0] $dest
    }
    if (-not $DryRun -and (Test-Path $backup)) { Write-Host "  previous files backed up in $backup" }
    return 0
}

# --- stages --------------------------------------------------------------------------------

Write-Host "edition repository: $EditionRepo"
Write-Host "edition data:       $Local"
Write-Host "stages:             $((@($AllStages | Where-Object { $_ -in $Stages })) -join ', ')$(if ($Stages.Count -eq 0) { '(none)' })"
Write-Host "deploy:             $Deploy$(if ($Deploy -ne 'none') { " (.env.$Target)" })"
if ($DryRun) { Write-Host 'dry run: nothing is run or copied' -ForegroundColor Yellow }

if ('convert' -in $Stages) {
    $a = if ($Range.Count -gt 0) { @{ Range = $Range } } else { @{} }
    $code = Invoke-Script 'convert' (Join-Path $EditionScripts 'conversion.ps1') $a
    if ($code -ne 0) { Stop-Failed 'convert' $code }
}
if ('check' -in $Stages) {
    # check-conversion.ps1 ends with exit code 1 both for differences and for a Python error such as a
    # missing DOCX, and its default DOCX is a fixed name: the DOCX is chosen and checked here
    if (-not $Docx) { $Docx = Find-CheckDocx }
    if (-not $Docx -or -not (Test-Path -PathType Leaf $Docx)) {
        $Warnings.Add("[check] skipped: no DOCX of the range 00-19$(if ($Docx) { " ($Docx not found)" }); give -Docx")
        Write-Host "`n=== [check] skipped: no DOCX to compare" -ForegroundColor Yellow
    }
    else {
        # exit code 1 = differences between the DOCX and the TEI: reported, not fatal
        $code = Invoke-Script 'check' (Join-Path $EditionScripts 'check-conversion.ps1') @{ Docx = $Docx } -Warn 1
        if ($code -ne 0) { Stop-Failed 'check' $code }
    }
}
if ('keys' -in $Stages) {
    $code = Invoke-Script 'keys' (Join-Path $EditionScripts 'transfer-wikidata.ps1') @{ Insert = $true }
    if ($code -ne 0) { Stop-Failed 'keys' $code }
}
if ('registers' -in $Stages) {
    # order from src/scripts/README.md of the edition: authorities after convert, embed after authorities
    $first = if ($Offline) { @('convert') } else { @('download', 'convert') }
    $authorities = if ($Offline) { @{ Stages = @('enrich') } } else { @{} }
    $steps = @(
        @((Join-Path $EditionScripts 'openrefine-to-tei.ps1'), @{ Stages = $first }),
        @((Join-Path $EditionScripts 'authorities.ps1'), $authorities),
        @((Join-Path $EditionScripts 'openrefine-to-tei.ps1'), @{ Stages = @('embed', 'merge') })
    )
    foreach ($s in $steps) {
        $code = Invoke-Script 'registers' $s[0] $s[1]
        if ($code -ne 0) { Stop-Failed 'registers' $code }
    }
}
if ('family-tree' -in $Stages) {
    $code = Invoke-Script 'family-tree' (Join-Path $FamilyTreeRepo 'src\scripts\vsdx-to-tei.ps1')
    if ($code -ne 0) { Stop-Failed 'family-tree' $code }
    Write-Host '  the TEI of the family trees stays in local/family-tree/output/tei (not shown by the web app yet)'
}
if ('collect' -in $Stages) {
    Write-Host "`n=== [collect] results of the edition -> _data" -ForegroundColor Cyan
    $code = Copy-Results
    if ($code -ne 0) { Stop-Failed 'collect' $code }
}

# --- deployment ----------------------------------------------------------------------------

switch ($Deploy) {
    'upload' {
        $code = Invoke-Script 'deploy' (Join-Path $PSScriptRoot 'upload-data.ps1') @{ Target = $Target }
        if ($code -ne 0) { Stop-Failed 'deploy' $code }
    }
    'package' {
        $a = if ($Target -eq 'local') { @{ Keep = $true } } else { @{} }
        $code = Invoke-Script 'deploy' (Join-Path $PSScriptRoot 'generate.ps1') $a
        if ($code -ne 0) { Stop-Failed 'deploy' $code }
        if ($Target -ne 'local') {
            # the XARs are built again from the sources generate has just updated
            $a = @{ Target = $Target }
            if ($Force) { $a.Force = $true }
            $code = Invoke-Script 'deploy' (Join-Path $PSScriptRoot 'install-packages.ps1') $a
            if ($code -ne 0) { Stop-Failed 'deploy' $code }
        }
    }
}

if ($Warnings.Count -gt 0) {
    Write-Host "`nWarnings:" -ForegroundColor Yellow
    $Warnings | ForEach-Object { Write-Host "  $_" -ForegroundColor Yellow }
}
Write-Host "`nbuild-edition: done$(if ($DryRun) { ' (dry run)' })" -ForegroundColor Green
exit 0
