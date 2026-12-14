<#
.SYNOPSIS
    Upload the text and/or the registers of the edition into the data package of the web app with xst; Windows
    version of upload-data.sh, same behaviour.

.DESCRIPTION
    Prepares copies of the input data (_data) for the web as generate does
    (XProc pipeline src/run/prepare-data.xpl in Morgana: indentation between elements removed,
    duplicate xml:id made unique, no-break spaces in the Czech text) into
    build/upload/<target>/data and uploads them with xst
    (https://github.com/eXist-db/xst, npm install -g @existdb/xst):

      text       _data/text/*.xml          -> <DATA_COLLECTION>
      registers  _data/entities/*.xml      -> <DATA_COLLECTION>/registers
                 (persons, noble-houses, places, organizations)

    Existing documents of the same name are replaced; eXist-db indexes them on storing by the
    collection.xconf of the data package, no reindex or ODD compilation is needed. The test document
    (*.test.xml) is left out unless -WithTest is given. After the upload the data are closed to
    anonymous users with xst execute (src/xquery/set-data-permissions.xq, the collection of
    the target put in; a copy in build/upload/<target>): readable only by the group tei
    and DBAs, the landing page document public. xst stores new resources readable for
    guest. The editor may change only the resources the upload created; replaced
    documents keep their permissions and are only checked (an open one is an error, then
    run install-packages or the query as a DBA).

    The connection comes from an env file in the repository root, .env.<target> (see
    .env.example): EXISTDB_SERVER (scheme, host and port only; xst always uses the path
    /exist/xmlrpc), the editor account EDITOR_USER, EDITOR_PASS (a member of the group tei,
    e.g. redaktor; without them EXISTDB_USER, EXISTDB_PASS), optionally DATA_COLLECTION,
    the data collection of the data package (default
    /db/apps/balbin-miscellanea-data/data). Installing the packages is the work of
    install-packages with the admin account. An env file with APP_COLLECTION (used before
    the data package) is refused. The account is handed to xst as the variables
    EXISTDB_USER, EXISTDB_PASS of its environment, which win over the file (Node's
    loadEnvFile keeps existing variables); EXISTDB_SERVER of the shell is removed.

    Exit codes: 0 uploaded, 1 failure (Morgana, connection, upload), 2 bad arguments or env file.

.PARAMETER Target
    Name of the env file: .env.<Target> in the repository root. Default: local
    (.env.local, the development instance on localhost:8091). E.g. production.

.PARAMETER EnvFile
    Path of the env file; wins over -Target.

.PARAMETER Part
    What to upload: all (default), text, registers.

.PARAMETER WithTest
    Upload the test document of the print (*.test.xml) as well.

.PARAMETER DryRun
    Prepare the copies and show what would be uploaded, without connecting.

.PARAMETER Help
    Show this help and exit.

.EXAMPLE
    .\scripts\upload-data.ps1

.EXAMPLE
    .\scripts\upload-data.ps1 -Part registers -DryRun

.EXAMPLE
    .\scripts\upload-data.ps1 -Target production -Part text

.EXAMPLE
    .\scripts\upload-data.ps1 -EnvFile D:\secrets\balbin.env -WithTest
#>
[CmdletBinding()]
param(
    [string] $Target = 'local',
    [string] $EnvFile,
    [string] $Part = 'all',
    [switch] $WithTest,
    [switch] $DryRun,
    [switch] $Help
)
if ($Help) { Get-Help $PSCommandPath -Detailed | Out-String; exit 0 }
#Requires -Version 7

. "$PSScriptRoot\lib.ps1"

if ($Part -notin 'all', 'text', 'registers') {
    Write-Error "upload-data: -Part must be all, text or registers, not '$Part'" -ErrorAction Continue
    exit 2
}
if ($Target -notmatch '^[\w-]+$') {
    Write-Error "upload-data: invalid -Target '$Target'" -ErrorAction Continue
    exit 2
}
if (-not $EnvFile) { $EnvFile = Join-Path $Root ".env.$Target" }
if (-not (Test-Path -PathType Leaf $EnvFile)) {
    Write-Error "upload-data: env file not found: $EnvFile (template: .env.example)" -ErrorAction Continue
    exit 2
}
$EnvFile = (Resolve-Path $EnvFile).Path

# read KEY=VALUE lines of the env file (comments and empty lines skipped, quotes removed)
$settings = @{}
foreach ($line in Get-Content -Encoding utf8 $EnvFile) {
    if ($line -match '^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$') {
        $settings[$Matches[1]] = $Matches[2] -replace '^"(.*)"$', '$1' -replace "^'(.*)'$", '$1'
    }
}
if (-not $settings['EXISTDB_SERVER'] -or $settings['EXISTDB_SERVER'] -match 'CHANGE-ME') {
    Write-Error "upload-data: set EXISTDB_SERVER in $EnvFile" -ErrorAction Continue
    exit 2
}
# account of this script (editor, a member of the group tei): EDITOR_USER/EDITOR_PASS, otherwise EXISTDB_USER/EXISTDB_PASS
$prefix = if ($settings.ContainsKey('EDITOR_USER')) { 'EDITOR' } else { 'EXISTDB' }
$account = $settings["${prefix}_USER"]
$accountPassword = $settings["${prefix}_PASS"]
if (-not $account -or -not $settings.ContainsKey("${prefix}_PASS")) {
    Write-Error "upload-data: set EDITOR_USER and EDITOR_PASS (or EXISTDB_USER and EXISTDB_PASS) in $EnvFile (an empty password is 'EDITOR_PASS=')" -ErrorAction Continue
    exit 2
}
if ($settings.ContainsKey('APP_COLLECTION')) {
    Write-Error "upload-data: APP_COLLECTION in $EnvFile is no longer used; the data live in the data package: replace it with DATA_COLLECTION=/db/apps/$DataApp/data (see .env.example)" -ErrorAction Continue
    exit 2
}
# data collection of the data package (defaults.data of the app)
$collection = if ($settings['DATA_COLLECTION']) { $settings['DATA_COLLECTION'].TrimEnd('/') } else { "/db/apps/$DataApp/data" }

# 1. prepared copies, the same as generate puts into the data package (only the files of this run)
$work = Join-Path $Root "build\upload\$Target"
Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
Write-Host "Preparing the data in $work"
Copy-Data $work
$data = Join-Path $work 'data'
# every input file must have its copy (a "Morgana" that does nothing would go unnoticed)
foreach ($pair in @(@('text', $data), @('entities', (Join-Path $data 'registers')))) {
    foreach ($f in Get-ChildItem (Join-Path $Root "_data\$($pair[0])\*.xml")) {
        if (-not (Test-Path -PathType Leaf (Join-Path $pair[1] $f.Name))) {
            Write-Error "upload-data: copy of $($f.Name) missing in $($pair[1]) (Morgana failed?)" -ErrorAction Continue
            exit 1
        }
    }
}

# 2. upload with xst: whole folders (a single file given to xst on Windows lands under a
# name with backslashes, docs/gotchas.md); shell variables EXISTDB_* removed meanwhile
$uploads = @()
if ($Part -in 'all', 'text') {
    $exclude = if ($WithTest) { @() } else { @('-e', '*.test.xml') }
    $uploads += , (@($data, $collection, '-i', '*.xml') + $exclude)
}
if ($Part -in 'all', 'registers') {
    $uploads += , @((Join-Path $data 'registers'), ($collection + '/registers'), '-i', '*.xml')
}

$saved = Get-ChildItem Env:EXISTDB_* -ErrorAction SilentlyContinue
$saved | ForEach-Object { Remove-Item "Env:$($_.Name)" }
# the account goes to xst as variables of the environment, which win over the file
# (docs/gotchas.md); an empty password cannot be set on Windows (it removes the variable),
# xst then takes EXISTDB_PASS of the file
$env:EXISTDB_USER = $account
$env:EXISTDB_PASS = $accountPassword
Write-Host "account: $account ($prefix`_USER)"
$failed = $false
try {
    foreach ($u in $uploads) {
        $xstArgs = @('upload', '--config', $EnvFile, '-v') + $u
        if ($DryRun) { $xstArgs += '-d' }
        Write-Host "`nxst $($xstArgs -join ' ')"
        & xst @xstArgs
        if ($LASTEXITCODE -ne 0) { $failed = $true; break }
    }
    # 3. close the data to anonymous users: xst stores new resources readable for guest
    # (docs/development.md, section "Login"); the query with the collection of this target
    if (-not $failed) {
        $query = Join-Path $work 'set-data-permissions.xq'
        $text = [IO.File]::ReadAllText($DataPermissionsQuery, $Utf8).Replace("`"/db/apps/$DataApp/data`"", "`"$collection`"")
        [IO.File]::WriteAllText($query, $text, $Utf8)
        $xstArgs = @('execute', '--config', $EnvFile, '-f', $query)
        Write-Host "`nxst $($xstArgs -join ' ')"
        if (-not $DryRun) {
            & xst @xstArgs
            if ($LASTEXITCODE -ne 0) { $failed = $true }
        }
    }
    if (-not $failed -and -not $DryRun) {
        Write-Host "`nOn the server:"
        foreach ($c in @($collection, ($collection + '/registers'))) {
            & xst ls --config $EnvFile -l $c
            if ($LASTEXITCODE -ne 0) { $failed = $true }
        }
    }
}
catch { Write-Error $_ -ErrorAction Continue; $failed = $true }
finally {
    Remove-Item Env:EXISTDB_USER, Env:EXISTDB_PASS -ErrorAction SilentlyContinue
    $saved | ForEach-Object { Set-Item "Env:$($_.Name)" $_.Value }
}
if ($failed) { Write-Error 'upload-data: upload failed' -ErrorAction Continue; exit 1 }
exit 0
