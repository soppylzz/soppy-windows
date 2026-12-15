#Requires -Version 5.1
[CmdletBinding()]
param(
    [switch]$Check,
    [string]$Snapshot,
    [string]$UserSid
)

$ErrorActionPreference = 'Stop'
if (![Environment]::Is64BitProcess) { throw 'Use 64-bit PowerShell.' }
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if ($UserSid -and $UserSid -ne $identity.User.Value) { throw 'Elevation changed the Windows account.' }

$mod = 'SOFTWARE\Windhawk\Engine\Mods\windows-11-taskbar-styler'
$advanced = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$managed = '^(theme|styleConstants\[\d+\]|controlStyles\[\d+\]\.(target|styles\[\d+\]))$'
$installed = Get-ItemProperty -LiteralPath "HKLM:\$mod"
if ($installed.Disabled) { throw 'Enable Windows 11 Taskbar Styler in Windhawk first.' }

function Read-LiveProfile {
    $key = Get-Item -LiteralPath "HKLM:\$mod\Settings"
    $values = [ordered]@{}
    foreach ($name in $key.GetValueNames() | Sort-Object) {
        if ($name -match $managed) { $values[$name] = $key.GetValue($name) }
    }
    [pscustomobject]@{
        stylerVersion = $installed.Version
        taskbarAl = (Get-Item -LiteralPath "HKCU:\$advanced").GetValue('TaskbarAl')
        settings = [pscustomobject]$values
    }
}

function Compare-DockProfile($Actual, $Expected) {
    if ($Actual.taskbarAl -ne $Expected.taskbarAl) { 'TaskbarAl' }
    $names = @($Actual.settings.PSObject.Properties.Name) + @($Expected.settings.PSObject.Properties.Name)
    foreach ($name in $names | Sort-Object -Unique) {
        if ($Actual.settings.$name -cne $Expected.settings.$name) { $name }
    }
}

function Set-DockProfile($Target) {
    $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$mod\Settings", $true)
    try {
        foreach ($item in $Target.settings.PSObject.Properties) {
            if ($key.GetValue($item.Name) -cne $item.Value) {
                $key.SetValue($item.Name, $item.Value, [Microsoft.Win32.RegistryValueKind]::String)
            }
        }
        # Remove obsolete array tails only within this preset's managed keys.
        foreach ($name in $key.GetValueNames()) {
            if ($name -match $managed -and !$Target.settings.PSObject.Properties[$name]) {
                $key.DeleteValue($name, $false)
            }
        }
    } finally {
        if ($key) { $key.Dispose() }
    }

    $current = (Get-Item -LiteralPath "HKCU:\$advanced").GetValue('TaskbarAl')
    if ($current -ne $Target.taskbarAl) {
        if ($null -eq $Target.taskbarAl) {
            Remove-ItemProperty -LiteralPath "HKCU:\$advanced" -Name TaskbarAl
        } else {
            Set-ItemProperty -LiteralPath "HKCU:\$advanced" -Name TaskbarAl -Type DWord -Value $Target.taskbarAl
        }
        if (!('DockSettingsChange' -as [type])) {
            Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class DockSettingsChange {
    [DllImport("user32.dll", CharSet=CharSet.Unicode)]
    public static extern IntPtr SendMessageTimeout(IntPtr hwnd, uint msg, IntPtr wParam,
        string lParam, uint flags, uint timeout, out IntPtr result);
}
'@
        }
        $result = [IntPtr]::Zero
        [void][DockSettingsChange]::SendMessageTimeout([IntPtr]0xffff, 0x1a, [IntPtr]::Zero, 'TraySettings', 2, 300, [ref]$result)
    }

    $diff = Compare-DockProfile (Read-LiveProfile) $Target
    if ($diff) { throw "Verification failed for $diff" }
    $stamp = [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    if ($stamp -eq (Get-Item -LiteralPath "HKLM:\$mod").GetValue('SettingsChangeTime')) { $stamp++ }
    Set-ItemProperty -LiteralPath "HKLM:\$mod" -Name SettingsChangeTime -Type DWord -Value $stamp
}

if ($Snapshot) {
    $Snapshot = (Resolve-Path -LiteralPath $Snapshot).ProviderPath
    $desired = Get-Content -LiteralPath $Snapshot -Raw -Encoding UTF8 | ConvertFrom-Json
} else {
    $desired = & "$PSScriptRoot\build.ps1" -PassThru
}
if ($desired.taskbarAl -notin @($null, 0, 1) -or !$desired.PSObject.Properties['taskbarAl'] -or
    !$desired.settings.PSObject.Properties['theme']) { throw 'Invalid DockLike profile.' }
foreach ($item in $desired.settings.PSObject.Properties) {
    if ($item.Name -notmatch $managed -or $item.Value -isnot [string]) { throw "Invalid setting $($item.Name)" }
}
if ($desired.stylerVersion -ne $installed.Version) {
    Write-Warning "Tested with Styler $($desired.stylerVersion). Installed version is $($installed.Version)."
}
$changes = @(Compare-DockProfile (Read-LiveProfile) $desired)
if (!$changes.Count) { 'DockLike matches the live configuration.'; return }
if ($Check) { throw "$($changes.Count) differences. First keys: $($changes | Select-Object -First 5)" }

$principal = [Security.Principal.WindowsPrincipal]::new($identity)
if (!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $arguments = '-NoProfile -NonInteractive -File "{0}" -UserSid {1}' -f $PSCommandPath, $identity.User.Value
    if ($Snapshot) { $arguments += ' -Snapshot "{0}"' -f $Snapshot }
    $job = Start-Process "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -Verb RunAs -WindowStyle Hidden -ArgumentList $arguments -Wait -PassThru
    if ($job.ExitCode -ne 0) { throw 'Apply failed. Run in an elevated PowerShell window for details.' }
    if (Compare-DockProfile (Read-LiveProfile) $desired) { throw 'Live configuration differs after elevation.' }
    'Applied and verified. Backups are in snapshots\local.'
    return
}

$mutex = [Threading.Mutex]::new($false, 'Global\Windhawk-DockLike-Settings')
$locked = $false
try {
    $locked = $mutex.WaitOne(0)
    if (!$locked) { throw 'Another DockLike update is in progress.' }
    $before = Read-LiveProfile
    $folder = "$PSScriptRoot\snapshots\local"
    [IO.Directory]::CreateDirectory($folder) | Out-Null
    $backup = Join-Path $folder ('before-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '.json')
    [IO.File]::WriteAllText($backup, ($before | ConvertTo-Json -Depth 5))
    try {
        Set-DockProfile $desired
    } catch {
        Set-DockProfile $before
        throw
    }
    "Applied and verified. Backup: $backup"
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
