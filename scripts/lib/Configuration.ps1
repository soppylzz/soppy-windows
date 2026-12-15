#Requires -Version 5.1

function Initialize-DockConfig([string]$SourceDir, [string]$ConfigDir, [switch]$Check) {
    $manifest = Join-Path $ConfigDir 'theme.json'
    if ([IO.File]::Exists($manifest)) { return $ConfigDir }
    if ($Check) {
        if ([IO.File]::Exists("$ConfigDir\tokens.json") -or [IO.Directory]::Exists("$ConfigDir\modules")) {
            throw "Incomplete configuration in $ConfigDir. Run install.ps1 to initialize it."
        }
        return $SourceDir
    }

    # Copy the manifest last so an interrupted first install can resume without replacing edits.
    [void][IO.Directory]::CreateDirectory("$ConfigDir\modules")
    $files = @('tokens.json')
    foreach ($module in Get-ChildItem -LiteralPath "$SourceDir\modules" -File -Filter '*.json') {
        $files += "modules\$($module.Name)"
    }
    foreach ($file in $files + 'theme.json') {
        $target = Join-Path $ConfigDir $file
        if (![IO.File]::Exists($target)) {
            [IO.File]::Copy((Join-Path $SourceDir $file), $target, $false)
        }
    }
    return $ConfigDir
}
