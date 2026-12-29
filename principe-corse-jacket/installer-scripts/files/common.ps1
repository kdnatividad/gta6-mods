# Shared by install.ps1, uninstall.ps1 and check.ps1: the log, the tool, and finding the mods folder and the game folder.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'package.ps1')   # what differs per add-on: names, version, files, how it is built
$GameVersion = '1.0.2.1'
$Tool = Join-Path $PSScriptRoot 'vicerpf\vicerpf.exe'
$NewLoader = Join-Path $PSScriptRoot 'loader\vicerpf_mods.dll'
# vicerpf can show names instead of numbers when the player has a name list. The recipes are made without one.
$env:VICERPF_NAMES = Join-Path $PSScriptRoot 'vicerpf\no-names.txt'
# The mod loader has no version number inside, so it is known by its SHA-256. The add-ons need 0.2.6 or newer.
$LoaderKnown = @{
    '342C9E718B0DC9620E2AC4603783F467F84D5818D8E1C18AF46782F7485C58BB' = '0.2.1'
    '39D4168EC53962440BE1646E64F3C86F225D43780FF1A9C368AE4D6E8A11580A' = '0.2.6'
    '16E38CC67BEF19B324FF9493ECBF9AF4E2BE0D38D78164DE951EBE27CA143424' = '0.2.7'
}
$LoaderBuilt = 1798057769   # build time of 0.2.6; an unknown loader built before that is older

# ---- log: everything a report needs, without the Windows user name
$LogFile = $null
function Hide-User([string]$Text) {
    $Text = $Text -replace '(?i)([\\/]Users[\\/])[^\\/"]+', '$1<user>'
    if ($env:USERNAME -and $env:USERNAME.Length -ge 3) { $Text = $Text -replace ('(?i)(?<![a-z0-9])' + [regex]::Escape($env:USERNAME) + '(?![a-z0-9])'), '<user>' }
    return $Text
}
function Write-Log([string]$Text) {
    if ($script:LogFile) { try { [System.IO.File]::AppendAllText($script:LogFile, (Hide-User $Text) + "`r`n", [System.Text.Encoding]::UTF8) } catch { } }
}
function Start-Log([string]$Name) {
    foreach ($dir in (Split-Path -Parent $PSScriptRoot), [System.IO.Path]::GetTempPath()) {
        $file = Join-Path $dir $Name
        try { [System.IO.File]::WriteAllText($file, '', [System.Text.Encoding]::UTF8); $script:LogFile = $file; break } catch { }
    }
    Write-Log "$ModTitle, version $ModVersion, $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
    Write-Log "Windows $([Environment]::OSVersion.Version), PowerShell $($PSVersionTable.PSVersion), language $((Get-UICulture).Name)"
}
function Say([string]$Text, [string]$Color) {
    if ($Color) { Write-Host $Text -ForegroundColor $Color } else { Write-Host $Text }
    Write-Log $Text
}
function Show-LogHint {
    if (-not $script:LogFile) { return }
    Write-Host ''
    Write-Host 'Need help? Send this file with your message, it says what went wrong:' -ForegroundColor Yellow
    Write-Host "  $script:LogFile" -ForegroundColor Yellow
}
function Stop-WithMessage([string]$Text) {
    Write-Host ''
    Say $Text 'Red'
    Show-LogHint
    exit 1
}

# ---- the tool. Its lines go to the log, and to the window unless Quiet. Gives back the exit code.
function Invoke-Tool([string[]]$Arguments, [switch]$Quiet) {
    Write-Log "> vicerpf $($Arguments -join ' ')"
    # a last backslash before the closing quote would swallow the quote
    $Arguments = [string[]]@($Arguments | ForEach-Object { if ($_ -match '\s' -and $_.EndsWith('\')) { $_ + '\' } else { $_ } })
    $keep = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        & $Tool @Arguments 2>&1 | ForEach-Object { $line = "$_"; Write-Log "  $line"; if (-not $Quiet) { Write-Host $line } }
        $exit = $LASTEXITCODE
    }
    catch {
        Write-Log "  $($_.Exception.Message)"
        throw 'NOTE: Windows did not let vicerpf.exe start. Your antivirus or Smart App Control may have blocked it. Allow files\vicerpf\vicerpf.exe there, then start this again.'
    }
    finally { $ErrorActionPreference = $keep }
    Write-Log "  exit code $exit"
    return $exit
}

# ---- folders
function Select-Folder([string]$Text) {
    Say $Text
    Add-Type -AssemblyName System.Windows.Forms
    $box = New-Object System.Windows.Forms.FolderBrowserDialog
    $box.Description = $Text
    if ($box.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { return $box.SelectedPath }
    Stop-WithMessage 'No folder picked. Nothing was changed.'
}

function Read-VodkaConfig([string]$Folder) {
    foreach ($c in (Join-Path $Folder 'launcher-config.json'), (Join-Path $env:APPDATA 'app.skuza.vodka\launcher-config.json')) {
        if (-not (Test-Path -LiteralPath $c)) { continue }
        try { return Get-Content -LiteralPath $c -Raw -Encoding UTF8 | ConvertFrom-Json } catch { }
    }
    return $null
}

function New-Runner([string]$Name, [string]$Folder) {
    $r = [pscustomobject]@{ Name = $Name; Folder = $Folder; Mods = (Join-Path $Folder 'mods'); Config = $null }
    if ($Name -eq 'VODKA') {
        $r.Config = Read-VodkaConfig $Folder
        # VODKA looks in the extra mods folder first, so a loader there is the one the game uses
        $extra = $null; try { $extra = $r.Config.paths.modsDir } catch { }
        if ($extra -and (Test-Path -LiteralPath $extra) -and (Test-Path -LiteralPath (Join-Path $extra 'vicerpf_mods.dll'))) { $r.Mods = $extra }
    }
    return $r
}

function Find-Runner {
    $found = @(); $places = @()
    $reg = Get-ItemProperty -Path 'HKCU:\Software\VODKA' -ErrorAction SilentlyContinue
    if ($reg -and $reg.PSObject.Properties['InstallDir'] -and $reg.InstallDir) { $places += "$($reg.InstallDir)".Trim('"').TrimEnd('\') }
    $places += Join-Path $env:LOCALAPPDATA 'VODKA'
    foreach ($f in ($places | Select-Object -Unique)) { if ((Test-Path -LiteralPath $f) -and (Test-Path -LiteralPath (Join-Path $f 'vodka.exe'))) { $found += New-Runner 'VODKA' $f } }
    foreach ($o in @('VIctory', $env:VICTORY_HOME, 'victory'), @('larp', $null, 'larp'), @('darner', $env:DARNER_HOME, 'darner')) {
        $f = $o[1]; if (-not $f) { $f = Join-Path $env:LOCALAPPDATA $o[2] }
        if (Test-Path -LiteralPath $f -PathType Container) { $found += New-Runner $o[0] $f }
    }
    if ($found.Count -eq 1 -and $found[0].Name -eq 'VODKA') { return $found[0] }
    if ($found.Count -gt 0) {
        Say 'Which one do you play GTA VI with? This add-on is made for VODKA and was only tried there.'
        for ($i = 0; $i -lt $found.Count; $i++) { Say "  $($i + 1) = $($found[$i].Name)  ($($found[$i].Folder))" }
        Say "  $($found.Count + 1) = VODKA in another folder"
        while ($true) {
            $a = 0; if (-not [int]::TryParse((Read-Host 'Type the number and press Enter'), [ref]$a)) { continue }
            if ($a -ge 1 -and $a -le $found.Count) { return $found[$a - 1] }
            if ($a -eq $found.Count + 1) { break }
        }
    }
    $f = Select-Folder 'Pick your VODKA folder (the one with vodka.exe in it).'
    if (-not (Test-Path -LiteralPath (Join-Path $f 'vodka.exe'))) { Stop-WithMessage "There is no vodka.exe in $f. Nothing was changed." }
    return New-Runner 'VODKA' $f
}

function Resolve-GameFolder([string]$Folder) {
    if (-not $Folder -or -not (Test-Path -LiteralPath $Folder)) { return $null }   # Join-Path stops with an error on a drive that is not there
    foreach ($f in $Folder, (Join-Path $Folder 'game')) { if ((Test-Path -LiteralPath (Join-Path $f 'packs.rpf')) -and (Test-Path -LiteralPath (Join-Path $f 'data.rpf'))) { return $f } }
    return $null
}

function Find-GameFolder($Runner) {
    $dir = $null; try { $dir = $Runner.Config.paths.gameDir } catch { }
    $f = Resolve-GameFolder $dir
    if ($f) { return $f }
    $picked = Select-Folder 'Pick your Grand Theft Auto VI game folder (the one with packs.rpf in it).'
    $f = Resolve-GameFolder $picked
    if (-not $f) { Stop-WithMessage "There is no packs.rpf in $picked. Nothing was changed." }
    return $f
}

function Get-GameVersion([string]$Game) {
    try { if ([System.IO.File]::ReadAllText((Join-Path $Game 'MicrosoftGame.Config')) -match '<Identity[^>]*\sVersion="([0-9.]+)"') { return $Matches[1] } } catch { }
    return $null
}

# Both folders, from the command line or found, as an object with Runner, Mods and Game
function Find-Folders([string]$Mods, [string]$Game) {
    $runner = $null
    if (-not $Mods) { $runner = Find-Runner; $Mods = $runner.Mods }
    $drive = [System.IO.Path]::GetPathRoot([System.IO.Path]::GetFullPath($Mods))
    if (-not (Test-Path -LiteralPath $drive)) { Stop-WithMessage "There is no drive $drive for the mods folder $Mods. Nothing was changed." }
    if ($Game) { $g = Resolve-GameFolder $Game; if (-not $g) { Stop-WithMessage "There is no packs.rpf in $Game. Nothing was changed." } }
    else { $g = Find-GameFolder $runner }
    $r = [pscustomobject]@{ Runner = $runner; Mods = $Mods; Game = $g; Version = (Get-GameVersion $g) }
    Say "Game folder:  $($r.Game)"
    Say "Mods folder:  $($r.Mods)"
    Write-Log "Runner: $(if ($runner) { $runner.Name } else { 'given by hand' }), game version: $(if ($r.Version) { $r.Version } else { 'not found' })"
    if ($runner -and $runner.Name -eq 'VODKA') {
        try { Write-Log "VODKA version: $((Get-Item -LiteralPath (Join-Path $runner.Folder 'vodka-launcher.exe')).VersionInfo.FileVersion)" } catch { }
    }
    if (Test-Path -LiteralPath $Mods) { Write-Log ('In the mods folder: ' + ((Get-ChildItem -LiteralPath $Mods -Force | ForEach-Object { $_.Name }) -join ', ')) }
    return $r
}

function Test-NativeModsOff($Runner) {
    try { return ($Runner.Config.launch.disableNativeMods -eq $true) } catch { return $false }
}

# not Get-FileHash: Windows PowerShell started from a PowerShell 7 window does not find it
function Get-Sha256([string]$File) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { return [System.BitConverter]::ToString($sha.ComputeHash([System.IO.File]::ReadAllBytes($File))).Replace('-', '') } finally { $sha.Dispose() }
}

# State: missing, off (switched off in VODKA), old, good. Version: what is known about it
function Get-Loader([string]$Mods) {
    $file = Join-Path $Mods 'vicerpf_mods.dll'
    if (-not (Test-Path -LiteralPath $file)) {
        foreach ($off in 'vicerpf_mods.dll.disabled', '.disabled\vicerpf_mods.dll') { if (Test-Path -LiteralPath (Join-Path $Mods $off)) { return [pscustomobject]@{ State = 'off'; Version = $off } } }
        return [pscustomobject]@{ State = 'missing'; Version = 'none' }
    }
    $hash = Get-Sha256 $file
    $version = $LoaderKnown[$hash]
    if ($version) { return [pscustomobject]@{ State = $(if ([version]$version -ge [version]'0.2.6') { 'good' } else { 'old' }); Version = $version } }
    $b = [System.IO.File]::ReadAllBytes($file); $built = 0
    try { $built = [System.BitConverter]::ToUInt32($b, [System.BitConverter]::ToInt32($b, 60) + 8) } catch { }
    if ($built -gt $LoaderBuilt) { return [pscustomobject]@{ State = 'good'; Version = "newer than 0.2.6 ($($hash.Substring(0, 12)))" } }
    return [pscustomobject]@{ State = 'old'; Version = "older than 0.2.6 ($($hash.Substring(0, 12)))" }
}

function Assert-Ready([switch]$GameMayRun) {
    if (-not [Environment]::Is64BitProcess) { Stop-WithMessage 'This was started from a 32-bit program. Open the folder in Windows Explorer and double-click the .bat file there. Nothing was changed.' }
    try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
    if (-not (Test-Path -LiteralPath $Tool)) { Stop-WithMessage 'files\vicerpf\vicerpf.exe is missing. Unpack the whole zip again. If it goes missing again, your antivirus took it: allow it there.' }
    if (-not $GameMayRun -and (Get-Process -Name 'vodka', 'victory', 'larp', 'darner', 'game_scarlett_master' -ErrorAction SilentlyContinue)) { Stop-WithMessage 'The game is still running. Close it, then start this again.' }
}

function Confirm-Yes([string]$Text) {
    while ($true) {
        $a = "$(Read-Host "$Text (Y = yes, N = no)")".Trim().ToLowerInvariant()
        if ('y', 'yes', 'o', 'oui', 's', 'si', 'sim', 'j', 'ja', 'd', 'da', 't', 'tak' -contains $a) { return }
        if ('n', 'no', 'non', 'nao', 'nein', 'nie', 'nee' -contains $a) { Say 'Stopped. Nothing was changed.'; exit 0 }
        Write-Host 'Please type Y or N, then press Enter.'
    }
}

# VISE runs the script for the driving lights. Gives back VODKA's scripts folder when VISE is there.
function Find-Scripts($At) {
    $v = if ($At.Runner) { $At.Runner.Folder } else { Split-Path -Parent $At.Mods }
    if ($v -and (Test-Path -LiteralPath (Join-Path $v 'vise_core.dll'))) { return Join-Path $v 'scripts' }
    return $null
}
function Get-Installed([string]$Mods) {
    try { return (Get-Content -LiteralPath (Join-Path $Mods 'vicerpf\mods.json') -Raw -Encoding UTF8 | ConvertFrom-Json).mods | Where-Object { $_.name -eq $ModKey } } catch { return $null }
}

# here and not in Assert-Ready, because the log already needs what is forbidden then
if ("$($ExecutionContext.SessionState.LanguageMode)" -ne 'FullLanguage') { Stop-WithMessage 'Windows only lets this script run with limits (Smart App Control or a company policy), so it cannot build the add-on. Nothing was changed.' }
