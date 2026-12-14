<#
.SYNOPSIS
    Check the prefetch of the previous / next register entry and the page cache in a headless
    browser; Windows version of test-prefetch.sh, same behaviour.

.DESCRIPTION
    Empties the page cache of the app (modules/page-cache.xql), opens a register entry in a
    headless Edge or Chrome, waits while the browser prefetches the neighbouring entries
    (<link rel="prefetch"> of the block toolbar in templates/balbin-blocks.html), then follows
    the link "Další" and lists the requests of the entry pages with their times and the header
    X-Page-Cache. The check passes when the entry has prefetch links, the browser requested
    each of them as a prefetch (Sec-Purpose: prefetch) and the next entry came from the page
    cache (hit).

    The browser logs in as a reader first (/api/login of the app, scripts/login.mjs).

    Needs a running instance with the app (e.g. .\scripts\generate.ps1 -Keep), Node 22+ and
    Edge or Chrome. The work is done by scripts/test-prefetch.mjs.

    Exit codes: 0 check passed, 1 check failed or error (server, browser), 2 bad arguments.

.PARAMETER Entry
    Path of the entry page in the app. Default: people/wikidata-Q868.

.PARAMETER Port
    Port of the instance on localhost. Default: JINKS_PORT, otherwise 8091.

.PARAMETER Browser
    Path of Edge or Chrome. Default: BROWSER, otherwise Edge or Chrome at their usual
    install locations.

.PARAMETER Wait
    Seconds to wait after the load of the entry before following "Další". Default: 6 (the
    prefetch renders two pages, ~2 s).

.PARAMETER NoClear
    Keep the page cache instead of emptying it first (the entry and its neighbours may then be
    hits already).

.PARAMETER User
    eXist-db user who empties the cache (needs the cache module). Default: EXISTDB_USER,
    otherwise admin.

.PARAMETER Password
    Password of the user. Default: EXISTDB_PASS, otherwise empty (the development instance).

.PARAMETER Reader
    Account the browser logs in with (pages and data may be read only by the group tei).
    Default: READER_USER, otherwise tei (exists in the development instance).

.PARAMETER ReaderPassword
    Password of the reader. Default: READER_PASS, otherwise simple.

.PARAMETER Help
    Show this help and exit.

.EXAMPLE
    .\scripts\test-prefetch.ps1

.EXAMPLE
    .\scripts\test-prefetch.ps1 -Entry places/wikidata-Q1085 -Wait 10

.EXAMPLE
    .\scripts\test-prefetch.ps1 -Port 8093 -NoClear
#>
[CmdletBinding()]
param(
    [string] $Entry = 'people/wikidata-Q868',
    [int] $Port = $(if ($env:JINKS_PORT) { [int]$env:JINKS_PORT } else { 8091 }),
    [string] $Browser,
    [double] $Wait = 6,
    [switch] $NoClear,
    [string] $User = $(if ($env:EXISTDB_USER) { $env:EXISTDB_USER } else { 'admin' }),
    [string] $Password = $(if ($env:EXISTDB_PASS) { $env:EXISTDB_PASS } else { '' }),
    [string] $Reader = $(if ($env:READER_USER) { $env:READER_USER } else { 'tei' }),
    [string] $ReaderPassword = $(if ($env:READER_PASS) { $env:READER_PASS } else { 'simple' }),
    [switch] $Help
)
if ($Help) { Get-Help $PSCommandPath -Detailed | Out-String; exit 0 }
#Requires -Version 7

$nodeArgs = @("$PSScriptRoot/test-prefetch.mjs", '--entry', $Entry, '--port', "$Port",
    '--wait', "$Wait", '--clear', $(if ($NoClear) { 'false' } else { 'true' }),
    '--user', $User, '--password', $Password, '--reader', $Reader, '--reader-password', $ReaderPassword)
if ($Browser) { $nodeArgs += @('--browser', $Browser) }
& node @nodeArgs
exit $LASTEXITCODE
