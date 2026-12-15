#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
& "$PSScriptRoot\apply.ps1" -Uninstall
