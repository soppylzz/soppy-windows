#Requires -Version 5.1
# Only these settings belong to the preset. The mod has other, independent options.
$script:ManagedName = '^(theme|styleConstants\[\d+\]|controlStyles\[\d+\]\.(target|styles\[\d+\]))$'

function Read-DockProfile($ModKey, $ExplorerKey) {
    $values = [ordered]@{}
    $key = $ModKey.OpenSubKey('Settings')
    if ($key) {
        try {
            foreach ($name in $key.GetValueNames() | Sort-Object) {
                if ($name -match $script:ManagedName) { $values[$name] = $key.GetValue($name) }
            }
        } finally {
            $key.Dispose()
        }
    }
    $alignment = $null
    if ($ExplorerKey) { $alignment = $ExplorerKey.GetValue('TaskbarAl') }
    [pscustomobject]@{
        stylerVersion = $ModKey.GetValue('Version')
        taskbarAl = $alignment
        settings = [pscustomobject]$values
    }
}

function Assert-DockProfile($Data) {
    # A fresh installation may have no theme, no Settings key and no TaskbarAl value.
    if ($null -eq $Data -or !$Data.PSObject.Properties['taskbarAl'] -or
        $Data.taskbarAl -notin @($null, 0, 1) -or $Data.settings -isnot [pscustomobject]) {
        throw 'Expected a taskbar profile with an alignment and a settings object.'
    }
    foreach ($entry in $Data.settings.PSObject.Properties) {
        if ($entry.Name -notmatch $script:ManagedName -or $entry.Value -isnot [string]) {
            throw "Invalid setting: $($entry.Name)"
        }
    }
}

function Compare-DockProfile($Actual, $Expected) {
    if ($Actual.taskbarAl -ne $Expected.taskbarAl) { 'TaskbarAl' }
    $names = @($Actual.settings.PSObject.Properties.Name) + @($Expected.settings.PSObject.Properties.Name)
    foreach ($name in $names | Where-Object { $_ } | Sort-Object -Unique) {
        if (!$Actual.settings.PSObject.Properties[$name] -or !$Expected.settings.PSObject.Properties[$name] -or
            $Actual.settings.$name -cne $Expected.settings.$name) { $name }
    }
}

function Move-LegacyDockBackup([string]$LegacyPath, [string]$OriginalPath) {
    if (![IO.File]::Exists($LegacyPath)) { return }
    if (Test-Path -LiteralPath $OriginalPath) {
        throw "Two active backups found. Compare $LegacyPath and $OriginalPath before continuing."
    }

    $saved = Get-Content -LiteralPath $LegacyPath -Raw -Encoding UTF8 | ConvertFrom-Json
    Assert-DockProfile $saved
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($OriginalPath))
    # Keep exactly one active marker so a second uninstall cannot reuse an old backup.
    [IO.File]::Move($LegacyPath, $OriginalPath)
}

function Save-DockProfile($Data, [string]$Path) {
    $temporary = "$Path.$([guid]::NewGuid().ToString('N')).tmp"
    try {
        [IO.File]::WriteAllText($temporary, ($Data | ConvertTo-Json -Depth 5))
        [IO.File]::Move($temporary, $Path)
    } finally {
        if ([IO.File]::Exists($temporary)) { [IO.File]::Delete($temporary) }
    }
}

function Write-DockProfile($ModKey, $ExplorerKey, $Target) {
    $key = $ModKey.CreateSubKey('Settings')
    try {
        foreach ($entry in $Target.settings.PSObject.Properties) {
            if ($null -eq $key.GetValue($entry.Name) -or $key.GetValue($entry.Name) -cne $entry.Value) {
                $key.SetValue($entry.Name, $entry.Value, [Microsoft.Win32.RegistryValueKind]::String)
            }
        }
        # The styler reads consecutive entries, so stale array tails must go.
        foreach ($name in $key.GetValueNames()) {
            if ($name -match $script:ManagedName -and !$Target.settings.PSObject.Properties[$name]) {
                $key.DeleteValue($name, $false)
            }
        }
    } finally {
        $key.Dispose()
    }
    if ($ExplorerKey.GetValue('TaskbarAl') -ne $Target.taskbarAl) {
        if ($null -eq $Target.taskbarAl) {
            $ExplorerKey.DeleteValue('TaskbarAl', $false)
        } else {
            $ExplorerKey.SetValue('TaskbarAl', $Target.taskbarAl, [Microsoft.Win32.RegistryValueKind]::DWord)
        }
    }
    $diff = Compare-DockProfile (Read-DockProfile $ModKey $ExplorerKey) $Target
    if ($diff) { throw "Registry verification failed for $diff" }
    $stamp = [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    if ($stamp -eq $ModKey.GetValue('SettingsChangeTime')) { $stamp++ }
    $ModKey.SetValue('SettingsChangeTime', $stamp, [Microsoft.Win32.RegistryValueKind]::DWord)
}

function Invoke-DockChange($ModKey, $ExplorerKey, $StateDir, $Desired, [switch]$Uninstall) {
    $original = Join-Path $StateDir 'before-install.json'
    $current = Read-DockProfile $ModKey $ExplorerKey
    Assert-DockProfile $current
    if ($Uninstall) {
        if (![IO.File]::Exists($original)) { return }
        $Desired = Get-Content -LiteralPath $original -Raw -Encoding UTF8 | ConvertFrom-Json
    }
    Assert-DockProfile $Desired
    $changes = @(Compare-DockProfile $current $Desired)
    if ($changes.Count) {
        [void][IO.Directory]::CreateDirectory($StateDir)
        $firstInstall = ![IO.File]::Exists($original)
        if ($firstInstall) {
            Save-DockProfile $current $original
        } else {
            $backup = Join-Path $StateDir ('before-change-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '.json')
            Save-DockProfile $current $backup
        }
        try {
            Write-DockProfile $ModKey $ExplorerKey $Desired
        } catch {
            Write-DockProfile $ModKey $ExplorerKey $current
            if ($firstInstall) {
                $failed = Join-Path $StateDir ('failed-' + [guid]::NewGuid().ToString('N') + '.json')
                [IO.File]::Move($original, $failed)
            }
            throw
        }
    }
    if ($Uninstall) {
        # Retain the old file for recovery, but let a future install start a new cycle.
        $archive = Join-Path $StateDir ('restored-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '.json')
        [IO.File]::Move($original, $archive)
    }
    if ($changes -contains 'TaskbarAl') { Send-TraySettingsChanged }
}

function Send-TraySettingsChanged {
    if (!('SoppyTraySettings' -as [type])) {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class SoppyTraySettings {
    [DllImport("user32.dll", CharSet=CharSet.Unicode)]
    public static extern IntPtr SendMessageTimeout(IntPtr hwnd, uint msg, IntPtr wParam,
        string lParam, uint flags, uint timeout, out IntPtr result);
}
"@
    }
    $result = [IntPtr]::Zero
    [void][SoppyTraySettings]::SendMessageTimeout([IntPtr]0xffff, 0x1a, [IntPtr]::Zero, 'TraySettings', 2, 300, [ref]$result)
}
