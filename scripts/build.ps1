#Requires -Version 5.1
[CmdletBinding(DefaultParameterSetName = 'Json')]
param(
    [Parameter(ParameterSetName = 'Profile')][switch]$PassThru,
    [Parameter(ParameterSetName = 'Json')][ValidateNotNullOrEmpty()][string]$OutFile,
    [ValidateNotNullOrEmpty()][string]$ConfigRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'

$ConfigRoot = (Resolve-Path -LiteralPath $ConfigRoot).ProviderPath

function Read-Config([string]$Name) {
    Get-Content -LiteralPath "$ConfigRoot\$Name.json" -Raw -Encoding UTF8 | ConvertFrom-Json
}

$theme = Read-Config 'theme'
$tokens = Read-Config 'tokens'
if ($theme.theme -ne 'DockLike' -or !$theme.modules -or $theme.taskbarAl -notin @(0, 1)) {
    throw 'Check theme.json for the DockLike preset, taskbar alignment and module list.'
}
$settings = [ordered]@{ theme = $theme.theme }
$constants = $tokens.constants.PSObject.Properties
$rules = @()

foreach ($name in $theme.modules) {
    $module = Read-Config $name
    if (!$module.rules) { throw "$name has no rules" }
    foreach ($rule in $module.rules) {
        if (!$rule.targets -or !$rule.styles) { throw "Empty target or style in $name" }
        $styles = @()
        if ($module.common) { $styles += $module.common }
        $styles += $rule.styles
        $rules += @{ target = $rule.targets -join ', '; styles = $styles }
    }
}

# The styler stops at the first missing index. Generate every index from scratch.
for ($i = 0; $i -lt $rules.Count; $i++) {
    $rule = $rules[$i]
    $settings["controlStyles[$i].target"] = $rule.target
    $seen = @{}
    for ($j = 0; $j -lt $rule.styles.Count; $j++) {
        $style = $rule.styles[$j]
        foreach ($token in $tokens.values.PSObject.Properties) {
            $style = $style.Replace('${' + $token.Name + '}', [string]$token.Value)
        }
        if ($style.Contains('${')) { throw "Unresolved token in $style" }
        if ($style -notmatch '^([^:=]+):?=.+$') { throw "Invalid style '$style'" }
        $seen.Add($Matches[1], $true)
        foreach ($ref in [regex]::Matches($style, '\$([A-Za-z0-9_]+)')) {
            $key = $ref.Groups[1].Value
            if (!$constants[$key] -and $key -ne 'TrayInFrame') {
                throw "Unknown Windhawk constant $key"
            }
        }
        $settings["controlStyles[$i].styles[$j]"] = $style
    }
}
$i = 0
foreach ($constant in $constants) {
    $settings["styleConstants[$i]"] = "$($constant.Name)=$($constant.Value)"
    $i++
}

if ($PassThru) {
    return [pscustomobject]@{
        stylerVersion = $theme.stylerVersion
        taskbarAl = $theme.taskbarAl
        settings = [pscustomobject]$settings
    }
}

$json = $settings | ConvertTo-Json -Depth 5
if (!$OutFile) { return $json }

$path = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutFile)
[void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
[IO.File]::WriteAllText($path, $json + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
