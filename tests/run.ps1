#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. "$root\scripts\lib\Profiles.ps1"
. "$root\scripts\lib\Configuration.ps1"

function Assert-True([bool]$Condition, [string]$Message) {
    if (!$Condition) { throw $Message }
}

$build = Join-Path $root 'scripts\build.ps1'
$profileData = & $build -PassThru
Assert-DockProfile $profileData
$settings = $profileData.settings
Assert-True ($settings.theme -ceq 'DockLike' -and $profileData.taskbarAl -eq 1) 'Expected DockLike with centered Start'

# Read consecutive indices just as the styler does. Missing indices leave keys unconsumed.
$rules = @{}
$consumed = 1
for ($i = 0; $target = $settings.("controlStyles[$i].target"); $i++) {
    $consumed++
    for ($j = 0; $style = $settings.("controlStyles[$i].styles[$j]"); $j++) {
        $consumed++
        $property, $value = $style -split ':?=', 2
        foreach ($selector in $target -split ', ') {
            $rules.Add("$selector|$property", $value)
        }
    }
    Assert-True ($j -gt 0) "Empty rule for $target"
}
$constants = @{}
for ($i = 0; $constant = $settings.("styleConstants[$i]"); $i++) {
    $name, $value = $constant -split '=', 2
    $constants.Add($name, $value)
    $consumed++
}
Assert-True ($consumed -eq @($settings.PSObject.Properties).Count) 'Gap in generated settings'
# Explorer anchors jump lists to the left edge even when the frame is visually centered.
Assert-True ($constants.DockOffset -ceq '(max((DockContainerWidth-DockRepeaterWidth)/2,0)-6)') 'Unexpected button offset'
Assert-True ($rules['Taskbar.TaskbarFrame|HorizontalAlignment'] -ceq '{{$TrayInFrame?`Left`:`Center`}}') 'Jump list origin moved'
Assert-True ($rules['Taskbar.TaskbarFrame|Margin'] -ceq '0') 'Extra frame offset'
Assert-True ($rules['Taskbar.TaskbarFrame|MinWidth'] -ceq '{{$TrayInFrame?DockRepeaterWidth+6+$DockOffset:skip()}}') 'Frame clips the shifted tray'
Assert-True ($rules['SystemTray.SystemTrayFrame|HorizontalAlignment'] -eq 'Left') 'Tray is detached'
$frame = 'Taskbar.TaskbarFrame > Grid#RootGrid'
Assert-True ($rules["$frame|Padding"] -ceq '0') 'Unexpected frame padding'
$margin = $rules["$frame > Taskbar.TaskbarBackground > Grid|Margin"]
Assert-True ($margin -and $margin.StartsWith('{{$TrayInFrame?6+$DockOffset:0}},')) 'Background detached from buttons'
Assert-True ($margin -and $margin.Contains('{{$TrayInFrame?TrayInFrameWidth:0}}')) 'Missing dynamic tray width'
$dock = 'Grid#IconPanel@CommonStates > Border#BackgroundElement'
$tray = 'SystemTray.OmniButton > Grid@CommonStates > Border#BackgroundBorder'
foreach ($property in 'Margin', 'CornerRadius', 'Height', 'Background', 'Opacity@PointerOver') {
    $value = $rules["$dock|$property"]
    Assert-True ($value -and $value -ceq $rules["$tray|$property"]) "Inconsistent hover $property"
}
foreach ($selector in $dock, $tray) {
    Assert-True ($rules["$selector|Opacity"] -ceq '0') 'Missing hover fallback'
    Assert-True ($rules["$selector|BackgroundTransition"] -ceq '<BrushTransition Duration="0:0:0" />') 'Hover exit can flash'
}
'PASS: consecutive settings, jump list anchor rules, centered Start, tray width and hover states.'

# Exercise real registry types in a unique temporary test key. No Explorer notification.
function Send-TraySettingsChanged {}
$id = [guid]::NewGuid().ToString('N')
$name = "Software\SoppyWindowsTest-$id"
$temporary = Join-Path ([IO.Path]::GetTempPath()) "SoppyWindowsTest-$id"
$config = Join-Path $temporary 'test home\.soppy\windows'
$state = Join-Path $config 'backups'
$registry = [Microsoft.Win32.Registry]::CurrentUser
$testKey = $registry.CreateSubKey($name, $true)
$key = $null
try {
    $source = Initialize-DockConfig $root $config -Check
    Assert-True ($source -eq $root -and !(Test-Path -LiteralPath $config)) 'Check initialized a user profile'
    $source = Initialize-DockConfig $root $config
    Assert-True ($source -eq $config) 'First install ignored the user directory'
    $local = & $build -ConfigRoot $source -PassThru
    Assert-True (!(Compare-DockProfile $local $profileData)) 'User copy differs from the default profile'
    Assert-True (!(Test-Path -LiteralPath "$config\scripts")) 'Copied repository tooling into the user profile'
    $tokens = Join-Path $config 'tokens.json'
    $edited = Get-Content -LiteralPath $tokens -Raw -Encoding UTF8 | ConvertFrom-Json
    $edited.values.IconSize++
    [IO.File]::WriteAllText($tokens, ($edited | ConvertTo-Json -Depth 5))
    $editedHash = (Get-FileHash -LiteralPath $tokens).Hash
    $source = Initialize-DockConfig $root $config
    $local = & $build -ConfigRoot $source -PassThru
    Assert-True ($null -ne (Compare-DockProfile $local $profileData)) 'User edits had no effect'
    Assert-True ((Initialize-DockConfig $root $config -Check) -eq $config) 'Check ignored the user profile'
    Assert-True ((Get-FileHash -LiteralPath $tokens).Hash -eq $editedHash) 'Install replaced local edits'
    # Simulate interruption after writing a custom tokens file but before publishing theme.json.
    Remove-Item -LiteralPath "$config\theme.json", "$config\modules\icons.json"
    try {
        Initialize-DockConfig $root $config -Check
        throw 'Expected an incomplete configuration error'
    } catch {
        if ($_.Exception.Message -notlike 'Incomplete configuration*') { throw }
    }
    Assert-True (![IO.File]::Exists("$config\theme.json")) 'Check silently completed a partial install'
    $source = Initialize-DockConfig $root $config
    $resumed = & $build -ConfigRoot $source -PassThru
    Assert-True (!(Compare-DockProfile $local $resumed)) 'Resuming setup lost local edits'
    'PASS: read-only checks, full user configuration, local edits and interrupted setup.'

    $export = Join-Path $temporary 'settings.json'
    & $build -OutFile $export
    $json = & $build
    Assert-True (([IO.File]::ReadAllText($export)).TrimEnd() -ceq $json) 'Export differs from standard output'
    $flat = [pscustomobject]@{ settings = ($json | ConvertFrom-Json); taskbarAl = 1 }
    Assert-True (!(Compare-DockProfile $flat $profileData)) 'Export differs from the installed profile'
    'PASS: JSON output and explicit file export match the in-memory profile.'

    $modKey = $testKey.CreateSubKey('Mod')
    $explorerKey = $testKey.CreateSubKey('Explorer')
    $modKey.SetValue('Version', '1.11.2')
    $original = Join-Path $state 'before-install.json'
    $fresh = Read-DockProfile $modKey $explorerKey
    Invoke-DockChange $modKey $explorerKey $state $profileData
    Assert-True (Test-Path -LiteralPath $original) 'Missing original backup'
    $initialHash = (Get-FileHash -LiteralPath $original).Hash
    $legacy = Join-Path $temporary 'before-install.json'
    [IO.File]::Move($original, $legacy)
    Move-LegacyDockBackup $legacy $original
    Move-LegacyDockBackup $legacy $original
    Assert-True (![IO.File]::Exists($legacy) -and (Get-FileHash -LiteralPath $original).Hash -eq $initialHash) 'Migration changed the backup'
    Save-DockProfile $profileData $legacy
    try {
        Move-LegacyDockBackup $legacy $original
        throw 'Expected a backup conflict'
    } catch {
        if ($_.Exception.Message -notlike 'Two active backups*') { throw }
    }
    Assert-True ([IO.File]::Exists($legacy) -and (Get-FileHash -LiteralPath $original).Hash -eq $initialHash) 'Conflict lost a backup'
    Remove-Item -LiteralPath $legacy
    'PASS: original backup migration, repeat migration and conflict handling.'

    $stamp = $modKey.GetValue('SettingsChangeTime')
    Invoke-DockChange $modKey $explorerKey $state $profileData
    Assert-True ($modKey.GetValue('SettingsChangeTime') -eq $stamp) 'Repeated install reloaded the mod'
    $upgrade = & $build -PassThru
    $upgrade.settings.theme = 'TestUpgrade'
    Invoke-DockChange $modKey $explorerKey $state $upgrade
    Assert-True (!(Compare-DockProfile (Read-DockProfile $modKey $explorerKey) $upgrade)) 'Upgrade was not applied'
    Assert-True ((Get-FileHash -LiteralPath $original).Hash -eq $initialHash) 'Update replaced first backup'
    Invoke-DockChange $modKey $explorerKey $state $null -Uninstall
    Invoke-DockChange $modKey $explorerKey $state $null -Uninstall
    Assert-True (!(Compare-DockProfile (Read-DockProfile $modKey $explorerKey) $fresh)) 'Fresh install did not round-trip'
    Assert-True (!(Test-Path -LiteralPath $original)) 'Stale install marker'
    Assert-True ((Get-FileHash -LiteralPath $tokens).Hash -eq $editedHash) 'Uninstall lost personal configuration'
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
    if (Test-Path -LiteralPath $temporary) {
        $resolved = (Resolve-Path -LiteralPath $temporary).ProviderPath
        if ($resolved -eq [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetTempPath()) "SoppyWindowsTest-$id"))) {
            if ((Get-Item -LiteralPath $resolved).Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw 'Unexpected test directory link'
            }
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
