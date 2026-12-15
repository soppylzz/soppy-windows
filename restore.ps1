#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$Path,
    [switch]$Check
)

$ErrorActionPreference = 'Stop'
if (!$Path) { $Path = Join-Path $PSScriptRoot 'snapshots\stable.json' }
& "$PSScriptRoot\apply.ps1" -Snapshot $Path -Check:$Check
