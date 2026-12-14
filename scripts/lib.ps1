#Requires -Version 7
# Shared helpers for the PowerShell scripts (dot-sourced): Windows counterpart of
# scripts/lib.sh, same behaviour. Keep both in sync.
# Taken over from the project kramarske-pisne (scripts/lib.ps1) and reduced.

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

$Root = Split-Path -Parent $PSScriptRoot
$Utf8 = [Text.UTF8Encoding]::new($false)
$App = 'balbin-miscellanea'
# data package of the app: text, registers, index configuration (docs/development.md)
$DataApp = 'balbin-miscellanea-data'
# package of the accounts (groups and users; not in git, it holds the passwords)
$UsersXar = Join-Path $Root '_data\users\balbin-users.xar'

# --- connection --------------------------------------------------------------------------

# set the connection used by all functions below
function Set-Connection([string] $Base, [string] $User, [string] $Password) {
    $script:Base = $Base
    $script:User = $User
    $script:Password = $Password
}

function Get-AuthHeader([string] $User = $script:User, [string] $Password = $script:Password) {
    @{ Authorization = 'Basic ' + [Convert]::ToBase64String($Utf8.GetBytes("${User}:${Password}")) }
}

# run an XQuery via REST, return the result as a string
function Invoke-XQuery([string] $Query) {
    $body = "<query xmlns=`"http://exist.sourceforge.net/NS/exist`" wrap=`"no`" method=`"adaptive`"><text><![CDATA[$Query]]></text></query>"
    $r = Invoke-WebRequest -Uri "$script:Base/rest/db" -Method Post -Headers (Get-AuthHeader) `
        -ContentType 'application/xml; charset=utf-8' -Body $Utf8.GetBytes($body) -SkipHttpErrorCheck
    if ($r.StatusCode -ne 200) { throw "XQuery failed (HTTP $($r.StatusCode)): $($r.Content)" }
    [string]$r.Content
}

# wait until eXist-db answers and the given collection exists (e.g. an installed app)
function Wait-ForCollection([string] $Path, [int] $Tries = 120) {
    for ($i = 0; $i -lt $Tries; $i++) {
        try { $status = (Invoke-WebRequest -Uri "$script:Base/rest$Path" -Headers (Get-AuthHeader) -SkipHttpErrorCheck).StatusCode }
        catch { $status = 0 }
        if ($status -eq 200) { return }
        Start-Sleep -Seconds 2
    }
    throw "timeout waiting for $Path"
}

# upload a XAR into the database and install (or upgrade) it
function Install-Xar([string] $File) {
    $name = Split-Path -Leaf $File
    $r = Invoke-WebRequest -Uri "$script:Base/rest/db/system/install-xar/$name" -Method Put -Headers (Get-AuthHeader) `
        -ContentType 'application/expath+xar' -InFile $File -SkipHttpErrorCheck
    if ($r.StatusCode -ge 300) { throw "upload of $name failed (HTTP $($r.StatusCode))" }
    Invoke-XQuery "serialize(repo:install-and-deploy-from-db('/db/system/install-xar/$name'))"
}

# remove an installed package by its abbrev (undeploy + remove, as Jinks does); a XAR of
# the same version would otherwise be skipped by Install-Xar (docs/gotchas.md)
function Remove-Package([string] $Abbrev) {
    Invoke-XQuery "let `$name := (repo:list()[ends-with(., '/$Abbrev')], repo:list()[. = '$Abbrev'])[1] return if (`$name) then (serialize(repo:undeploy(`$name)), repo:remove(`$name)) else 'not installed'"
}

# --- Jinks development instance ------------------------------------------------------------

# a script parameter -JinksDir wins over JINKS_DIR
$JinksDir = if ($JinksDir) { $JinksDir } elseif ($env:JINKS_DIR) { $env:JINKS_DIR } else { 'V:\Projekty\Github\e-editiones\jinks' }
$JinksImage = 'balbin-miscellanea-jinks'

# check that the Jinks clone is on the latest main, download the libraries and build the
# Jinks XAR into docker/jinks/xar; returns the commit
function Initialize-Jinks {
    $xarDir = Join-Path $Root 'docker\jinks\xar'
    $public = 'https://exist-db.org/exist/apps/public-repo/public'
    # library versions; keep in sync with prepare_jinks in lib.sh
    $libraries = [ordered]@{
        '001-roaster.xar'           = "$public/roaster-1.12.1.xar"
        '002-jwt.xar'               = "$public/jwt-2.0.1.xar"
        '003-crypto.xar'            = "$public/expath-crypto-module-6.0.1.xar"
        '004-jinks-templates.xar'   = 'https://github.com/eeditiones/jinks-templates/releases/download/v1.4.2/jinks-templates.xar'
        '005-tei-publisher-lib.xar' = "$public/tei-publisher-lib-6.1.2.xar"
    }
    git -C $JinksDir fetch -q origin
    $head = (git -C $JinksDir rev-parse HEAD).Trim()
    $main = (git -C $JinksDir rev-parse origin/main).Trim()
    if ($head -ne $main) {
        throw "Jinks clone is at $head, origin/main is $main. Update the clone (git -C $JinksDir pull) and run again."
    }
    Write-Host "Jinks main @ $head"
    New-Item -ItemType Directory -Force $xarDir | Out-Null
    foreach ($file in $libraries.Keys) {
        $target = Join-Path $xarDir $file
        if (-not (Test-Path $target) -or (Get-Item $target).Length -eq 0) {
            Invoke-WebRequest -Uri $libraries[$file] -OutFile $target
        }
    }
    $jinksXar = Join-Path $xarDir "006-jinks-$head.xar"
    if (-not (Test-Path $jinksXar)) {
        Write-Host "Building Jinks $head ..."
        Push-Location $JinksDir
        try { npm ci --silent; npm run build --silent; ant -q }
        finally {
            # the build changes tracked files of the clone (docs/gotchas.md)
            git -C $JinksDir checkout -- profiles
            Pop-Location
        }
        Remove-Item (Join-Path $xarDir '006-jinks-*.xar') -ErrorAction SilentlyContinue
        $built = Get-ChildItem (Join-Path $JinksDir 'build\*.xar') | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        Copy-Item $built.FullName $jinksXar
    }
    return $head
}

# start container $Name from the Jinks image on $Port with volume $Name-db; $AppsDir is
# mounted as /apps (target of file:sync); -Fresh removes the old volume first
function Start-JinksInstance([string] $Name, [int] $Port, [string] $AppsDir, [switch] $Fresh) {
    docker build -q -t $JinksImage (Join-Path $Root 'docker\jinks') | Out-Null
    # may not exist: errors ignored
    try { docker rm -f $Name 2>$null | Out-Null } catch { }
    if ($Fresh) { try { docker volume rm "$Name-db" 2>$null | Out-Null } catch { } }
    New-Item -ItemType Directory -Force $AppsDir | Out-Null
    docker run -d --name $Name -p "127.0.0.1:${Port}:8080" -v "${AppsDir}:/apps" -v "$Name-db:/exist/data" $JinksImage | Out-Null
    Write-Host "Waiting for Jinks on $script:Base ..."
    Wait-ForCollection '/db/apps/jinks' 180
}

# remove what the installation wrote into a package synced from the database
function Clear-Installed([string] $Dir) {
    Remove-Item (Join-Path $Dir 'install-log.xml') -ErrorAction SilentlyContinue
    $repo = Join-Path $Dir 'repo.xml'
    $text = [IO.File]::ReadAllText($repo) -replace '<deployed>[^<]*</deployed>', '' -replace ' password=""', ''
    [IO.File]::WriteAllText($repo, $text, $Utf8)
}

# copy the input data (_data) into the data collection of package source $Dir (not in git):
# text -> data/, entities -> data/registers/ (defaults.register-root); the copies are prepared for the
# web by the XProc pipeline src/run/prepare-data.xpl in Morgana: indentation between elements removed,
# duplicate xml:id values made unique; in the text also Balbín's Latin references marked and no-break
# spaces put into the Czech text (docs/gotchas.md); copies without a file in _data (renamed or
# dropped by a new delivery) are deleted first, the test document (*.test.xml) is kept;
# throws when Morgana fails
function Copy-Data([string] $Dir) {
    $pipeline = Join-Path $Root 'src\run\prepare-data.xpl'
    # source folder, target folder, no-break spaces (text only)
    $runs = @(
        @('text', (Join-Path $Dir 'data'), 'true'),
        @('entities', (Join-Path $Dir 'data\registers'), 'false')
    )
    foreach ($run in $runs) {
        $sources = @(Get-ChildItem (Join-Path $Root "_data\$($run[0])\*.xml") -ErrorAction SilentlyContinue).Name
        # an empty or missing source folder deletes nothing (Morgana then fails)
        if (-not $sources) { continue }
        Get-ChildItem (Join-Path $run[1] '*.xml') -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notlike '*.test.xml' -and $_.Name -notin $sources } |
            ForEach-Object {
                Write-Host "removed old copy $($_.FullName) (not in _data\$($run[0]))"
                Remove-Item $_.FullName
            }
    }
    foreach ($run in $runs) {
        $options = @(
            "-option:input-directory-path=$(Join-Path $Root "_data\$($run[0])")",
            "-option:output-directory-path=$($run[1])",
            "-option:nonbreaking-spaces=$($run[2])"
        )
        # the output is shown only on failure (Morgana prints a banner and the list of files)
        $PSNativeCommandUseErrorActionPreference = $false
        $out = Morgana $pipeline @options 2>&1
        if ($LASTEXITCODE -ne 0) {
            $out | Write-Host
            throw "Copy-Data: src/run/prepare-data.xpl failed for _data\$($run[0]) (Morgana exit code $LASTEXITCODE)"
        }
    }
}

# copy the own landing page document $Source (src/landing/landing.xml; replaces the one of
# the profile landing-page in the app, listed in .jinks.json) into data package source
# $DataDir: the app looks documents up only below its data collection, which is that of
# the data package (docs/gotchas.md)
function Copy-Landing([string] $Source, [string] $DataDir) {
    $target = Join-Path $DataDir 'data\landing'
    New-Item -ItemType Directory -Force $target | Out-Null
    Copy-Item $Source (Join-Path $target 'landing.xml')
}

# rebuild pm-config.xql and compile all ODDs of app $AppName (action fix-odds of the app,
# as tei; the endpoint requires the group tei); the JSON report goes to $ReportFile;
# returns $true on success
function Invoke-CompileOdds([string] $AppName, [string] $ReportFile) {
    $r = Invoke-WebRequest -Uri "$script:Base/apps/$AppName/api/actions/fix-odds" -Method Post `
        -Headers (Get-AuthHeader 'tei' 'simple') -SkipHttpErrorCheck
    [IO.File]::WriteAllText($ReportFile, [string]$r.Content, $Utf8)
    return ($r.StatusCode -lt 400 -and [string]$r.Content -notmatch '"error"\s*:')
}

# write .existdb.json of package dir $Dir (app $AppName) for the current instance (not in git)
function Write-ExistdbJson([string] $Dir, [string] $AppName) {
    $json = @"
{
    "servers": {
        "localhost": {
            "server": "$script:Base",
            "user": "$script:User",
            "password": "$script:Password",
            "root": "/apps/$AppName"
        }
    },
    "sync": {
        "server": "localhost",
        "polling": false,
        "interval": 500,
        "ignore": [ ".existdb.json", ".devcontainer/**", ".vscode/**", ".env", ".git/**",
                    "node_modules/**", "build/**" ]
    }
}

"@
    [IO.File]::WriteAllText((Join-Path $Dir '.existdb.json'), ($json -replace "`r`n", "`n"), $Utf8)
}

# Jinks CLI, pinned (a globally installed older version may lack -c/--sync)
$JinksCliVersion = '2.6.0'
function Invoke-JinksCli {
    # the CLI (Node.js) writes UTF-8; PowerShell decodes native output with the console
    # code page (e.g. CP852), which garbles the table frame (docs/gotchas.md)
    $previous = [Console]::OutputEncoding
    [Console]::OutputEncoding = $Utf8
    try {
        $null | npx -y "@teipublisher/jinks-cli@$JinksCliVersion" @args 2>&1 | ForEach-Object { "$_" -replace "\e\[[0-9;]*m", '' }
    }
    finally { [Console]::OutputEncoding = $previous }
}

# --- login ---------------------------------------------------------------------------------

# account of a reader for the checks: pages and data may be read only by the group tei
# (docs/development.md, section "Login"); tei/simple exists in the development instance
$ReaderUser = if ($env:READER_USER) { $env:READER_USER } else { 'tei' }
$ReaderPassword = if ($env:READER_PASS) { $env:READER_PASS } else { 'simple' }

# XQuery that closes the data of the data package to anonymous users (group tei, landing/
# public); run as a DBA after every installation of the data package and upload of data
$DataPermissionsQuery = Join-Path $Root 'src\xquery\set-data-permissions.xq'

# set the permissions of the data collection via REST (as the user of Set-Connection, a
# DBA); prints one line per collection
function Set-DataPermissions {
    Invoke-XQuery ([IO.File]::ReadAllText($DataPermissionsQuery, $Utf8)) | Write-Host
}

# --- checks ------------------------------------------------------------------------------

# the keyed text of chapters 00-19 as named in _data/text: <transfer result>.full.xml of
# build-edition (stage collect), or without .full (delivery of 2026-12-13); keep in sync
# with MAIN_DOCUMENT in lib.sh
$MainDocument = if (Test-Path -PathType Leaf (Join-Path $Root '_data\text\miscellanea-decas-ii-liber-i-00-19.full.xml')) {
    'miscellanea-decas-ii-liber-i-00-19.full.xml'
} else { 'miscellanea-decas-ii-liber-i-00-19.xml' }

# pages of the app checked after generating; keep in sync with APP_PAGES in lib.sh
$AppPages = @(
    '/', 'index.html', 'browse.html', 'api/version', 'api/collection',
    $MainDocument, "${MainDocument}?view=div",
    'people', 'places', 'noble-houses', 'organizations',
    'people/wikidata-Q868', 'places/wikidata-Q1085', 'noble-houses/wikidata-Q101478275', 'organizations/wikidata-Q1012308',
    'api/people?category=A&limit=50', 'api/noble-houses?category=R&limit=50', 'api/organizations?category=H&limit=50'
)

# check one page: HTTP status < 400 AND no error page in the body; the error page of
# base10 is returned with HTTP 200 (docs/gotchas.md); $Headers e.g. the login of a reader
# writes "OK <status> <url>" or "FAIL <status> <url> <error code>"; returns $true/$false
function Test-Page([string] $Url, [string] $BodyFile, [hashtable] $Headers = @{}) {
    try {
        $r = Invoke-WebRequest -Uri $Url -Headers $Headers -SkipHttpErrorCheck
        $status = [int]$r.StatusCode; $body = [string]$r.Content
    }
    catch { $status = 0; $body = '' }
    if ($BodyFile) { [IO.File]::WriteAllText($BodyFile, $body, $Utf8) }
    $code = $null
    if ($body -match 'An error occurred') {
        $code = if ($body -match '<span class="error">([^<]*)</span>') { $Matches[1] } else { 'error page' }
    }
    elseif ($body -match "variable '[^']*' is not set|err:[A-Z]{4}[0-9]{4}") { $code = $Matches[0] }
    if ($status -ge 400 -or $status -eq 0 -or $code) {
        Write-Host "FAIL $status $Url $code" -ForegroundColor Red
        return $false
    }
    Write-Host "OK   $status $Url"
    return $true
}

# check the pages of app $AppName as the reader; returns $true if all pass
function Test-App([string] $AppName, [string] $BodyFile, [string[]] $Pages = $AppPages) {
    $ok = $true
    $auth = Get-AuthHeader $ReaderUser $ReaderPassword
    foreach ($page in $Pages) {
        $path = if ($page -eq '/') { '' } else { $page }
        if (-not (Test-Page "$script:Base/apps/$AppName/$path" $BodyFile $auth)) { $ok = $false }
    }
    return $ok
}

# what an anonymous user gets (path below $script:Base, expected status without following
# redirects): the start page, a redirect from a page, 401 for a fragment of the app and for
# the data over REST, the landing page document; keep in sync with GUEST_CHECKS in lib.sh
$GuestChecks = [ordered]@{
    "apps/$App/index.html"                                                         = 200
    "apps/$App/browse.html"                                                        = 302
    "apps/$App/$MainDocument"                                                      = 302
    "apps/$App/people/wikidata-Q868"                                               = 302
    "apps/$App/print/miscellanea-decas-ii-liber-i-00-19.test.xml"                  = 302
    "apps/$App/api/document/$MainDocument/contents"                                = 401
    "rest/db/apps/$DataApp/data/$MainDocument"                                     = 401
    "rest/db/apps/$DataApp/data/registers/persons.xml"                             = 401
    "rest/db/apps/$DataApp/data/landing/landing.xml"                               = 200
}

# check the access of an anonymous user ($GuestChecks; a page with 200 must not be an
# error page, a redirect must lead to the login on the start page, index.html#login=…);
# writes "OK"/"FAIL" lines; returns $true if all pass
function Test-GuestAccess {
    $ok = $true
    foreach ($path in $GuestChecks.Keys) {
        $url = "$script:Base/$path"
        $expected = $GuestChecks[$path]
        try {
            $r = Invoke-WebRequest -Uri $url -MaximumRedirection 0 -SkipHttpErrorCheck -ErrorAction SilentlyContinue
            $status = [int]$r.StatusCode; $body = [string]$r.Content; $location = [string]$r.Headers['Location']
        }
        catch { $status = 0; $body = ''; $location = '' }
        $note = if ($status -eq 200 -and $body -match 'An error occurred') { ', error page' }
            elseif ($status -eq 302 -and $location -notmatch '/index\.html#login=%2F') { ", Location $location" }
        if ($status -ne $expected -or $note) {
            Write-Host "FAIL guest $status (expected $expected$note) $url" -ForegroundColor Red
            $ok = $false
        }
        else { Write-Host "OK   guest $status $url" }
    }
    return $ok
}

# lines of exist.log in container $Name
function Get-ExistLog([string] $Name) {
    $tmp = New-TemporaryFile
    try {
        docker cp "${Name}:/exist/logs/exist.log" $tmp.FullName 2>$null | Out-Null
        [IO.File]::ReadAllLines($tmp.FullName)
    }
    finally { Remove-Item $tmp.FullName -ErrorAction SilentlyContinue }
}

# ERROR/FATAL lines of exist.log in container $Name after line $Start
function Get-LogErrors([string] $Name, [int] $Start) {
    Get-ExistLog $Name | Select-Object -Skip $Start | Where-Object { $_ -match '^[0-9-]+ [0-9:,]+ \[[^\]]*\] +(ERROR|FATAL)' }
}
