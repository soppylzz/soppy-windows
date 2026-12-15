#Requires -Version 5.1
[CmdletBinding()]
param(
    [switch]$PassThru,
    [switch]$Freeze
)

$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot

function Read-Config([string]$Name) {
    Get-Content -LiteralPath "$projectRoot\$Name.json" -Raw -Encoding UTF8 | ConvertFrom-Json
}

$theme = Read-Config 'theme'
$tokens = Read-Config 'tokens'
if ($theme.theme -ne 'DockLike' -or !$theme.modules -or $theme.taskbarAl -notin @(0, 1)) {
    throw 'Check theme.json for the DockLike preset, taskbar alignment and module list.'
}
$settings = [ordered]@{ theme = $theme.theme }
$constants = [ordered]@{}
$rules = @()

foreach ($property in $tokens.constants.PSObject.Properties) {
    $constants.Add($property.Name, $property.Value)
}
foreach ($name in $theme.modules) {
    $module = Read-Config $name
    if (!$module.rules) { throw "$name has no rules" }
    if ($module.constants) {
        foreach ($property in $module.constants.PSObject.Properties) {
            $constants.Add($property.Name, $property.Value)
        }
    }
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
            if (!$constants.Contains($key) -and $key -ne 'TrayInFrame') {
                throw "Unknown Windhawk constant $key"
            }
        }
        $settings["controlStyles[$i].styles[$j]"] = $style
    }
}
$i = 0
foreach ($key in $constants.Keys) {
    $settings["styleConstants[$i]"] = "$key=$($constants[$key])"
    $i++
}

$profileData = [ordered]@{
    stylerVersion = $theme.stylerVersion
    taskbarAl = $theme.taskbarAl
    settings = [pscustomobject]$settings
}
if ($PassThru) { return [pscustomobject]$profileData }

[IO.Directory]::CreateDirectory("$projectRoot\dist") | Out-Null
[IO.File]::WriteAllText("$projectRoot\dist\settings.json", ($settings | ConvertTo-Json -Depth 5) + [Environment]::NewLine)
if ($Freeze) {
    [IO.Directory]::CreateDirectory("$projectRoot\snapshots") | Out-Null
    [IO.File]::WriteAllText("$projectRoot\snapshots\stable.json", ($profileData | ConvertTo-Json -Depth 5) + [Environment]::NewLine)
}
"Built dist/settings.json ($($rules.Count) targets, $($constants.Count) constants)."
