#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Path,
    [switch]$Check
)

$ErrorActionPreference = 'Stop'
& "$PSScriptRoot\apply.ps1" -Snapshot $Path -Check:$Check
