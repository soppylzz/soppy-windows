#Requires -Version 5.1
[CmdletBinding(DefaultParameterSetName = 'Apply')]
param(
    [Parameter(ParameterSetName = 'Apply')][switch]$Check,
    [Parameter(ParameterSetName = 'Apply')][string]$Snapshot,
    [Parameter(ParameterSetName = 'Uninstall')][switch]$Uninstall,
    [string]$UserSid
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\Profiles.ps1"
. "$PSScriptRoot\lib\Configuration.ps1"
if (![Environment]::Is64BitProcess) { throw 'Run a 64-bit PowerShell session.' }
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if ($UserSid -and $UserSid -ne $identity.User.Value) { throw 'Use the same Windows account for elevation.' }

$configDir = Join-Path $HOME '.soppy\windows'
$state = Join-Path $configDir 'backups'
$original = Join-Path $state 'before-install.json'
$legacy = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'soppy-windows\before-install.json'
$mod = 'SOFTWARE\Windhawk\Engine\Mods\windows-11-taskbar-styler'
$advanced = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
if ($Uninstall -and ![IO.File]::Exists($original) -and ![IO.File]::Exists($legacy)) {
    'No saved installation for this account. Nothing changed.'
    return
}
$installed = Get-ItemProperty -LiteralPath "HKLM:\$mod" -ErrorAction SilentlyContinue
if (!$installed.Version) {
    throw 'In Windhawk > Explore, install Windows 11 Taskbar Styler, then run the command again.'
}
if (!$Uninstall -and $installed.Disabled) { throw 'Enable Windows 11 Taskbar Styler in Windhawk first.' }

if ($Snapshot) { $Snapshot = (Resolve-Path -LiteralPath $Snapshot).ProviderPath }
if (!$Check) {
    Move-LegacyDockBackup $legacy $original
    if ($Snapshot -eq $legacy) { $Snapshot = $original }
}

if ($Uninstall) {
    $desired = Get-Content -LiteralPath $original -Raw -Encoding UTF8 | ConvertFrom-Json
} elseif ($Snapshot) {
    $desired = Get-Content -LiteralPath $Snapshot -Raw -Encoding UTF8 | ConvertFrom-Json
} else {
    $source = Split-Path -Parent $PSScriptRoot
    $configRoot = Initialize-DockConfig $source $configDir -Check:$Check
    $desired = & "$PSScriptRoot\build.ps1" -ConfigRoot $configRoot -PassThru
    "Using configuration in $configRoot."
}
Assert-DockProfile $desired
if ($desired.stylerVersion -ne $installed.Version) {
    Write-Warning "Profile for Taskbar Styler $($desired.stylerVersion). Installed: $($installed.Version)."
}
function Get-DesktopProfile {
    $modKey = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($mod)
    $explorerKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($advanced)
    try { Read-DockProfile $modKey $explorerKey }
    finally {
        if ($modKey) { $modKey.Dispose() }
        if ($explorerKey) { $explorerKey.Dispose() }
    }
}

$changes = @(Compare-DockProfile (Get-DesktopProfile) $desired)
if (!$changes.Count -and !$Uninstall) { 'The taskbar already matches this profile.'; return }
if ($Check) { throw "$($changes.Count) registry differences. First keys: $($changes | Select-Object -First 5)" }

$principal = [Security.Principal.WindowsPrincipal]::new($identity)
if (!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "{0}" -UserSid {1}' -f $PSCommandPath, $identity.User.Value
    if ($Uninstall) { $arguments += ' -Uninstall' }
    if ($Snapshot) { $arguments += ' -Snapshot "{0}"' -f $Snapshot }
    $shell = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    $job = Start-Process $shell -Verb RunAs -WindowStyle Hidden -ArgumentList $arguments -Wait -PassThru
    if ($job.ExitCode -ne 0) { throw 'Update failed. Run from an elevated PowerShell session to see the error.' }
    if (Compare-DockProfile (Get-DesktopProfile) $desired) { throw 'Profile changed during elevation.' }
} else {
    $mutex = [Threading.Mutex]::new($false, 'Global\Windhawk-DockLike-Settings')
    $locked = $false
    try {
        $locked = $mutex.WaitOne(0)
        if (!$locked) { throw 'Another taskbar update is running.' }
        $modKey = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($mod, $true)
        $explorerKey = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($advanced)
        Invoke-DockChange $modKey $explorerKey $state $desired -Uninstall:$Uninstall
    } finally {
        if ($modKey) { $modKey.Dispose() }
        if ($explorerKey) { $explorerKey.Dispose() }
        if ($locked) { $mutex.ReleaseMutex() }
        $mutex.Dispose()
    }
}
if ($Uninstall) { 'Restored the taskbar settings saved before installation.' }
else { "Applied and verified. Original settings: $original" }
