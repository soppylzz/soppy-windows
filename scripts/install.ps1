#Requires -Version 5.1
[CmdletBinding()]
param([switch]$Check)

$ErrorActionPreference = 'Stop'
if (![Environment]::Is64BitProcess -or [Environment]::OSVersion.Version.Build -lt 22000) {
    throw 'Use 64-bit PowerShell on Windows 11.'
}
if (!(Test-Path -LiteralPath 'HKLM:\SOFTWARE\Windhawk\Engine')) {
    if ($Check -or !(Get-Command winget.exe -ErrorAction SilentlyContinue)) {
        throw 'Install the standard version of Windhawk from https://windhawk.net/ first.'
    }
    & winget.exe install --id RamenSoftware.Windhawk --exact --source winget
    if ($LASTEXITCODE -ne 0) { throw "WinGet failed ($LASTEXITCODE). Install Windhawk from https://windhawk.net/." }
}
& "$PSScriptRoot\apply.ps1" -Check:$Check
