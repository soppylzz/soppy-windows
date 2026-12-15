#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. "$root\scripts\lib\Profiles.ps1"

function Assert-True([bool]$Condition, [string]$Message) {
    if (!$Condition) { throw $Message }
}

function Get-RuleMap($Data) {
    $map = @{}
    foreach ($entry in $Data.settings.PSObject.Properties) {
        if ($entry.Name -match '^controlStyles\[(\d+)\]\.styles\[\d+\]$') {
            $target = $Data.settings.("controlStyles[" + $Matches[1] + "].target")
            $property, $value = $entry.Value -split '=', 2
            $map.Add("$target|$property", $value)
        } elseif ($entry.Name -notlike '*.target') {
            $map.Add($entry.Name, $entry.Value)
        }
    }
    return $map
}

$profileData = & "$root\scripts\build.ps1" -PassThru
Assert-DockProfile $profileData
$baseline = Get-Content "$root\snapshots\stable.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$reference = Get-RuleMap $baseline
$compiled = Get-RuleMap $profileData
Assert-True ($baseline.taskbarAl -eq $profileData.taskbarAl) 'Unexpected Windows alignment'
$defaultBackground = $baseline.settings.'controlStyles[2].target'
foreach ($key in $reference.Keys) {
    # Normalize only the five entries inherited from DockLike or default opacity.
    if (!$compiled.ContainsKey($key)) {
        $selector, $property = $key -split '\|', 2
        if ($property -in 'Opacity@Normal','Opacity@InactiveNormal','Opacity@MultiWindowNormal') {
            $compiled.Add($key, $compiled["$selector|Opacity"])
        } elseif ($key -eq "$defaultBackground|Background:") {
            $compiled.Add($key, '$DockBackground')
        }
    }
    Assert-True ($compiled.ContainsKey($key) -and $compiled[$key] -ceq $reference[$key]) "Changed rule: $key"
}
Assert-True ($reference.Count -eq $compiled.Count) 'Unexpected additional styles'
'PASS: compiled styles and constants match the v1.0 reference.'

# Exercise real registry types in a unique temporary test key. No Explorer notification.
function Send-TraySettingsChanged {}
$id = [guid]::NewGuid().ToString('N')
$name = "Software\SoppyWindowsTest-$id"
$state = Join-Path ([IO.Path]::GetTempPath()) "SoppyWindowsTest-$id"
$registry = [Microsoft.Win32.Registry]::CurrentUser
$testKey = $registry.CreateSubKey($name, $true)
$key = $null
try {
    $modKey = $testKey.CreateSubKey('Mod')
    $explorerKey = $testKey.CreateSubKey('Explorer')
    $modKey.SetValue('Version', '1.11.2')
    $original = Join-Path $state 'before-install.json'
    $fresh = Read-DockProfile $modKey $explorerKey
    Invoke-DockChange $modKey $explorerKey $state $profileData
    Assert-True (Test-Path -LiteralPath $original) 'Missing original backup'
    $initialHash = (Get-FileHash -LiteralPath $original).Hash
    $stamp = $modKey.GetValue('SettingsChangeTime')
    Invoke-DockChange $modKey $explorerKey $state $profileData
    Assert-True ($modKey.GetValue('SettingsChangeTime') -eq $stamp) 'Repeated install reloaded the mod'
    Invoke-DockChange $modKey $explorerKey $state $baseline
    Assert-True ((Get-FileHash -LiteralPath $original).Hash -eq $initialHash) 'Update replaced first backup'
    Invoke-DockChange $modKey $explorerKey $state $null -Uninstall
    Invoke-DockChange $modKey $explorerKey $state $null -Uninstall
    Assert-True (!(Compare-DockProfile (Read-DockProfile $modKey $explorerKey) $fresh)) 'Fresh install did not round-trip'
    Assert-True (!(Test-Path -LiteralPath $original)) 'Stale install marker'
    'PASS: first install, idempotence, upgrade, empty settings, absent alignment and double uninstall.'

    $key = $modKey.OpenSubKey('Settings', $true)
    $key.SetValue('theme', '')
    $key.SetValue('controlStyles[41].target', 'OldRule')
    $key.SetValue('clickThroughTaskbar', 1)
    $key.SetValue('themeResourceVariables[0]', 'KeepMe')
    $explorerKey.SetValue('TaskbarAl', 0)
    $custom = Read-DockProfile $modKey $explorerKey
    Invoke-DockChange $modKey $explorerKey $state $profileData
    Assert-True ($null -eq $key.GetValue('controlStyles[41].target')) 'Stale array entry survived'
    Assert-True ($key.GetValue('clickThroughTaskbar') -eq 1) 'Changed unrelated DWORD'
    Assert-True ($key.GetValue('themeResourceVariables[0]') -ceq 'KeepMe') 'Changed resource override'
    Assert-True ($explorerKey.GetValueKind('TaskbarAl') -eq 'DWord') 'Wrong alignment type'
    Invoke-DockChange $modKey $explorerKey $state $null -Uninstall
    Assert-True (!(Compare-DockProfile (Read-DockProfile $modKey $explorerKey) $custom)) 'Lost pre-existing settings'
    'PASS: second install cycle, stale entries, empty theme and unrelated registry options.'

    $realWriter = ${function:Write-DockProfile}
    $script:failOnce = $true
    function Write-DockProfile($ModKey, $ExplorerKey, $Target) {
        if ($script:failOnce) {
            $script:failOnce = $false
            $key.SetValue('theme', 'Interrupted')
            throw 'Injected failure'
        }
        & $realWriter $ModKey $ExplorerKey $Target
    }
    try {
        Invoke-DockChange $modKey $explorerKey $state $profileData
        throw 'Expected a failed write'
    } catch {
        if ($_.Exception.Message -ne 'Injected failure') { throw }
    }
    Assert-True (!(Compare-DockProfile (Read-DockProfile $modKey $explorerKey) $custom)) 'Rollback failed'
    Assert-True (!(Test-Path -LiteralPath $original)) 'Failed installation left an active backup'
    'PASS: rolled back a partial write.'
} finally {
    foreach ($handle in $key, $modKey, $explorerKey, $testKey) { if ($handle) { $handle.Dispose() } }
    if ($name -match '^Software\\SoppyWindowsTest-[0-9a-f]{32}$') { $registry.DeleteSubKeyTree($name, $false) }
    if (Test-Path -LiteralPath $state) {
        $resolved = (Resolve-Path -LiteralPath $state).ProviderPath
        if ($resolved -eq [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetTempPath()) "SoppyWindowsTest-$id"))) {
            Get-ChildItem -LiteralPath $resolved -File -Filter '*.json' | Remove-Item
            Remove-Item -LiteralPath $resolved
        }
    }
}
