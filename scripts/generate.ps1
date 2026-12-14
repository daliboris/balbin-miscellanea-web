<#
.SYNOPSIS
    Generate or update the data package apps/balbin-miscellanea-data and the web app
    apps/balbin-miscellanea with Jinks (Windows version of generate.sh, same behaviour).

.DESCRIPTION
    The edition consists of two packages installed side by side: the data package
    balbin-miscellanea-data (profile data-package: text, registers, index configuration;
    collection /db/apps/balbin-miscellanea-data/data) and the web app balbin-miscellanea
    (display; reads the data from the data package, defaults.data in its config.json).
    Every run starts a fresh development instance (docker container balbin-miscellanea-jinks
    with a new volume; admin with an empty password; bound to 127.0.0.1 only):
      1. Jinks from the local clone (must be on the latest origin/main) and the libraries
         go into docker/jinks/xar; the Jinks XAR is built when missing.
      2. The input data (_data/text, _data/entities) are copied into the source of the
         data package (data/, data/registers/; not in git), prepared by
         the XProc pipeline src/run/prepare-data.xpl (indentation removed, duplicate
         xml:id made unique, no-break spaces in the Czech text);
         the own landing page document (src/landing/landing.xml) is copied there too
         (as data/landing/landing.xml).
      3. The accounts of the edition (_data/users/balbin-users.xar, not in git; groups
         redaction, administration, annotation, translation and their users) are installed
         before the data package, as on the server (install-packages -Part users); without
         the file a warning, and the instance has only the accounts of TEI Publisher
         (tei/simple). The installation skips groups and users that exist.
         For each package, the data package first: on the first run (no .jinks.json in
         its folder) "jinks create -c config.json", the generated package is copied into
         apps/<package> without overwriting files that already exist there (own files).
      4. Each package is built with Ant and installed as is, then updated with
         "jinks update -c config.json --sync" (account tei/simple of the local instance);
         changed files come back into apps/<package>. The ODDs of the app are compiled.
         The data are closed to anonymous users (src/xquery/set-data-permissions.xq: group
         tei, the landing page document public).
      5. The pages of the app are checked as the reader tei/simple (HTTP status and error
         pages; READER_USER/READER_PASS override the account), the access of an anonymous
         user (start page 200, other pages 302, fragments and data 401) and exist.log.
      6. With -PrintPdf: the test document is printed as the print preview lays it out
         (paged.js) into build/print/miscellanea-decas-ii-liber-i-00-19.test.pdf
         (scripts/print-pdf.ps1; needs Node 22+ and Edge or Chrome).
    Logs: build/<package>-create.log, build/<package>-update.log, build/fix-odds.json,
    build/check.html.

    Requires on PATH: git, docker, ant, npm/npx, Morgana (MorganaXProc-IIIse); with -PrintPdf node.

    Exit codes: 0 success, 1 failure (generation, sync, ODD, permissions, page or access
    check, or PDF of the print).

    Environment: READER_USER, READER_PASS override the account of the page checks
    (default tei/simple).

.PARAMETER Port
    Port of the instance on localhost. Default: JINKS_PORT, otherwise 8091.

.PARAMETER Keep
    Leave the instance running afterwards (development, jinks watch, xst). Default: off
    (container and volume are removed); KEEP=1 in the environment also switches it on.

.PARAMETER PrintPdf
    Print the test document to PDF after the checks (step 6). Default: off; PRINT_PDF=1 in
    the environment also switches it on.

.PARAMETER JinksDir
    Local clone of https://github.com/eeditiones/jinks. Default: JINKS_DIR, otherwise
    V:\Projekty\Github\e-editiones\jinks.

.PARAMETER Help
    Show this help and exit.

.EXAMPLE
    .\scripts\generate.ps1

.EXAMPLE
    .\scripts\generate.ps1 -Keep

.EXAMPLE
    .\scripts\generate.ps1 -PrintPdf

.EXAMPLE
    .\scripts\generate.ps1 -Port 8093 -Keep -JinksDir D:\src\jinks
#>
param(
    [int] $Port = $(if ($env:JINKS_PORT) { [int]$env:JINKS_PORT } else { 8091 }),
    [switch] $Keep = ($env:KEEP -eq '1'),
    [switch] $PrintPdf = ($env:PRINT_PDF -eq '1'),
    [string] $JinksDir,
    [switch] $Help
)
if ($Help) { Get-Help $PSCommandPath -Detailed | Out-String; exit 0 }
#Requires -Version 7

. "$PSScriptRoot\lib.ps1"
$Name = 'balbin-miscellanea-jinks'
Set-Connection -Base "http://localhost:$Port/exist" -User admin -Password ''
$dir = Join-Path $Root "apps\$App"
$dataDir = Join-Path $Root "apps\$DataApp"
$export = Join-Path $Root 'build\jinks-apps'
$build = Join-Path $Root 'build'
New-Item -ItemType Directory -Force $build | Out-Null

# CLI output without progress lines into a log; returns the lines
function Invoke-JinksLogged([string] $Log) {
    $lines = Invoke-JinksCli @args | Where-Object { $_ -notmatch '^- Syncing|─' }
    [IO.File]::WriteAllLines($Log, [string[]]$lines, $Utf8)
    $lines | Write-Host
}

# create (first run), build, install, regenerate and sync back package $Pkg
# (apps/$Pkg); logs build/<Pkg>-create.log, build/<Pkg>-update.log
function Update-Package([string] $Pkg) {
    $pkgDir = Join-Path $Root "apps\$Pkg"
    $jinksUrl = "$script:Base/apps/jinks"
    # first run: create the package in Jinks and copy it into the source (no-clobber)
    if (-not (Test-Path (Join-Path $pkgDir '.jinks.json'))) {
        Write-Host "create $Pkg"
        Push-Location $pkgDir
        try { Invoke-JinksLogged (Join-Path $build "$Pkg-create.log") create -q -c config.json -s $jinksUrl -u tei -p simple }
        finally { Pop-Location }
        Wait-ForCollection "/db/apps/$Pkg" 60
        $pkgExport = Join-Path $export $Pkg
        Remove-Item -Recurse -Force $pkgExport -ErrorAction SilentlyContinue
        Write-Host "export: $(Invoke-XQuery "count(file:sync('/db/apps/$Pkg', '/apps/$Pkg', map { 'indent': false() })//file:update)") files"
        Get-ChildItem -Recurse -File -Force $pkgExport | ForEach-Object {
            $target = Join-Path $pkgDir ([IO.Path]::GetRelativePath($pkgExport, $_.FullName))
            if (-not (Test-Path $target)) {
                New-Item -ItemType Directory -Force (Split-Path -Parent $target) | Out-Null
                Copy-Item $_.FullName $target
            }
        }
        Remove-Item -Recurse -Force $pkgExport
    }
    # install the source as is, regenerate from config.json and sync back
    Push-Location $pkgDir; try { ant -q | Out-Null } finally { Pop-Location }
    $xar = Get-ChildItem (Join-Path $pkgDir "build\$Pkg-*.xar") | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    # after "jinks create" the same version is installed already; a XAR of the same version
    # would be skipped (docs/gotchas.md)
    Write-Host "remove ${Pkg}: $(Remove-Package $Pkg)"
    Write-Host "install ${Pkg}: $(Install-Xar $xar.FullName)"
    Write-Host "update $Pkg"
    # account tei: /api/source of Jinks (used by --sync) requires the group tei, admin is not
    # in it; tei/simple exists only in this local instance (docs/gotchas.md)
    $updateLog = Join-Path $build "$Pkg-update.log"
    Push-Location $pkgDir
    try { Invoke-JinksLogged $updateLog update -q -c config.json --sync -s $jinksUrl -u tei -p simple }
    finally { Pop-Location }
    if (Select-String -Path $updateLog -Pattern 'Sync completed with' -Quiet) { throw "sync of $Pkg failed" }
    # --sync takes only the files the generator reports; the package descriptors are not
    # reported (docs/gotchas.md)
    foreach ($f in 'repo.xml', 'expath-pkg.xml') {
        Invoke-WebRequest -Uri "$script:Base/rest/db/apps/$Pkg/$f" -Headers (Get-AuthHeader) -OutFile (Join-Path $pkgDir $f)
    }
    Clear-Installed $pkgDir
    Write-ExistdbJson $pkgDir $Pkg
}

# 1. Jinks on the latest main branch, libraries, fresh instance
$commit = Initialize-Jinks
Start-JinksInstance -Name $Name -Port $Port -AppsDir $export -Fresh
$logStart = (Get-ExistLog $Name).Count

# 2. input data into the source of the data package
Copy-Data $dataDir
Copy-Landing (Join-Path $Root 'src\landing\landing.xml') $dataDir

# 3. the accounts before the data package, as on the server (install-packages -Part users)
if (Test-Path -PathType Leaf $UsersXar) {
    Write-Host "install balbin-users: $(Install-Xar $UsersXar)"
    if ((Invoke-XQuery "sm:group-exists('redaction')") -ne 'true') {
        Write-Error 'accounts not created: group redaction missing (post-install of balbin-users)'
        exit 1
    }
}
else {
    Write-Warning "$UsersXar not found (not in git): only the accounts of TEI Publisher (tei/simple)"
}

# 3.-4. data package first (the app reads its data), then the app
Update-Package $DataApp
Update-Package $App
# compile the ODDs: post-install of the XAR used the generated configuration from before
# the update, and jinks update runs no install scripts (docs/gotchas.md)
if (-not (Invoke-CompileOdds $App (Join-Path $build 'fix-odds.json'))) {
    Write-Error "ODD compilation failed: build/fix-odds.json"
    exit 1
}
# close the data to anonymous users: neither the installation nor jinks update set these
# permissions (docs/development.md, section "Login")
Write-Host 'data permissions:'
Set-DataPermissions

# 5. check pages and log
$failed = $false
if (-not (Test-App $App (Join-Path $build 'check.html'))) { $failed = $true }
if (-not (Test-GuestAccess)) { $failed = $true }
$errors = Get-LogErrors $Name $logStart
if ($errors) {
    $errors | Select-Object -First 20 | Write-Host
    Write-Host 'ERROR lines in exist.log (above)'
    $failed = $true
}

# 6. PDF of the print (paged.js) of the test document
if ($PrintPdf) {
    & (Join-Path $PSScriptRoot 'print-pdf.ps1') -Port $Port
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'PDF of the print failed (above)'
        $failed = $true
    }
}

Write-Host "Jinks commit used: $commit (record it in docs/changes.md)"
if ($Keep) {
    Write-Host "instance kept: $script:Base/apps/$App/"
}
else {
    docker rm -f $Name | Out-Null
    docker volume rm "$Name-db" | Out-Null
}
exit $(if ($failed) { 1 } else { 0 })
