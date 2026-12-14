<#
.SYNOPSIS
    Print a document of the app to PDF as the print preview shows it (paged.js); Windows
    version of print-pdf.sh, same behaviour.

.DESCRIPTION
    Loads the print HTML of the document (output "print" of balbin.odd, the styles of the
    print preview and the paged.js polyfill of the app's pb-components version) in a headless
    Edge or Chrome, waits until paged.js has finished the layout (the number of pages has not
    changed for 4 s) and saves the PDF. For checking the print without the browser UI; the
    browser's own --print-to-pdf does not wait for paged.js.

    The browser logs in as a reader first (/api/login of the app, scripts/login.mjs).

    Needs a running instance with the app (e.g. .\scripts\generate.ps1 -Keep), Node 22+ and
    Edge or Chrome. The work is done by scripts/print-pdf.mjs.

    Exit codes: 0 PDF written, 1 failure (server, browser, no pages, timeout), 2 bad arguments.

.PARAMETER Document
    Path of the document in the data collection of the app. Default:
    miscellanea-decas-ii-liber-i-00-19.test.xml (preface and chapters I-III, quick).

.PARAMETER Out
    PDF file to write. Default: build/print/<name of the document>.pdf.

.PARAMETER Port
    Port of the instance on localhost. Default: JINKS_PORT, otherwise 8091.

.PARAMETER Browser
    Path of Edge or Chrome. Default: BROWSER, otherwise Edge or Chrome at their usual
    install locations.

.PARAMETER Timeout
    Seconds to wait for paged.js. Default: 600 (the whole document takes about 5 minutes).

.PARAMETER Reader
    Account the browser logs in with (pages and data may be read only by the group tei).
    Default: READER_USER, otherwise tei (exists in the development instance).

.PARAMETER ReaderPassword
    Password of the reader. Default: READER_PASS, otherwise simple.

.PARAMETER Help
    Show this help and exit.

.EXAMPLE
    .\scripts\print-pdf.ps1

.EXAMPLE
    .\scripts\print-pdf.ps1 -Document miscellanea-decas-ii-liber-i-00-19.xml -Timeout 900

.EXAMPLE
    .\scripts\print-pdf.ps1 -Out D:\Temp\test.pdf -Port 8093
#>
[CmdletBinding()]
param(
    [string] $Document = 'miscellanea-decas-ii-liber-i-00-19.test.xml',
    [string] $Out,
    [int] $Port = $(if ($env:JINKS_PORT) { [int]$env:JINKS_PORT } else { 8091 }),
    [string] $Browser,
    [int] $Timeout = 600,
    [string] $Reader = $(if ($env:READER_USER) { $env:READER_USER } else { 'tei' }),
    [string] $ReaderPassword = $(if ($env:READER_PASS) { $env:READER_PASS } else { 'simple' }),
    [switch] $Help
)
if ($Help) { Get-Help $PSCommandPath -Detailed | Out-String; exit 0 }
#Requires -Version 7

$Root = Split-Path -Parent $PSScriptRoot
if (-not $Out) {
    $Out = Join-Path $Root "build/print/$([IO.Path]::GetFileNameWithoutExtension($Document)).pdf"
}
$nodeArgs = @("$PSScriptRoot/print-pdf.mjs", '--document', $Document, '--out', $Out,
    '--port', "$Port", '--timeout', "$Timeout", '--reader', $Reader, '--reader-password', $ReaderPassword)
if ($Browser) { $nodeArgs += @('--browser', $Browser) }
& node @nodeArgs
exit $LASTEXITCODE
