# Installer. Game: the game folder, Mods: the mods folder, Yes: do not ask.
param([string]$Game, [string]$Mods, [switch]$Yes)
. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'lists.ps1')

Write-Host ''
Write-Host "  $($ModTitle.ToUpperInvariant())  (version $ModVersion)" -ForegroundColor Red
Write-Host "  $ModLine"
Write-Host ''
Start-Log "$ModLog-log.txt"
Assert-Ready
$at = Find-Folders $Mods $Game
$Mods = $at.Mods; $Game = $at.Game

if ($at.Version -and $at.Version -ne $GameVersion) { Stop-WithMessage "Your game is version $($at.Version). This add-on only works with $GameVersion. Nothing was changed." }
if (-not (Test-Path -LiteralPath $NewLoader)) { Stop-WithMessage 'files\loader\vicerpf_mods.dll is missing. Unpack the whole zip again. If it goes missing again, your antivirus took it: allow it there.' }
try {
    [void][System.IO.Directory]::CreateDirectory($Mods)
    $try = Join-Path $Mods ("$ModKey-" + [guid]::NewGuid().ToString('N')); [System.IO.File]::WriteAllText($try, ''); [System.IO.File]::Delete($try)
}
catch { Stop-WithMessage "Windows does not allow writing to $Mods. Right-click Install.bat, choose 'Run as administrator' and try again. Nothing was changed." }
$free = $null; try { $free = ([System.IO.DriveInfo]([System.IO.Path]::GetPathRoot([System.IO.Path]::GetFullPath($Mods)))).AvailableFreeSpace } catch { }
if ($null -ne $free) {
    Write-Log ('Free space: {0:N1} GB' -f ($free / 1GB))
    if ($free -lt $ModSpace * 1GB) { Stop-WithMessage ('The drive of your mods folder has {0:N1} GB free. The install needs about {1} GB. Nothing was changed.' -f ($free / 1GB), $ModSpace) }
}

$loader = Get-Loader $Mods
Write-Log "Mod loader: $($loader.State), $($loader.Version)"
if ($loader.State -eq 'off') { Stop-WithMessage 'The mod loader (vicerpf_mods.dll) is switched off. Open the VODKA launcher, go to Mods, switch vicerpf_mods.dll on, then start Install.bat again. Nothing was changed.' }
$setLoader = $loader.State -ne 'good'
$off = Test-NativeModsOff $at.Runner

Write-Host ''
Write-Host 'Your game files are only read. Everything goes into the mods folder.'
if ($loader.State -eq 'missing') { Say 'The mod loader 0.2.6 (vicerpf_mods.dll) goes there too: this add-on needs it.' }
if ($loader.State -eq 'old') {
    Say "Your mod loader (vicerpf_mods.dll) is too old: $($loader.Version)." 'Yellow'
    Say "It will be replaced with 0.2.6. The old one is kept as vicerpf_mods.dll.before-$ModLoaderNote." 'Yellow'
}
if ($Mods -match '^[Gg]:') { Say 'NOTE: your mods folder is on drive G:. The mod loader''s author says VODKA cannot load loose files from a real drive G:, so this add-on may not show up.' 'Yellow' }
if (-not $Yes) { Confirm-Yes "Install the $($ModShort)?" }

$work = Join-Path ([System.IO.Path]::GetTempPath()) ("$ModKey-" + [guid]::NewGuid().ToString('N'))
$loaderFile = Join-Path $Mods 'vicerpf_mods.dll'; $loaderKept = "$loaderFile.before-$ModLoaderNote"
$code = 1; $loaderSet = $false; $installed = $false
try {
    foreach ($d in 'empty', 'game') { [void][System.IO.Directory]::CreateDirectory((Join-Path $work $d)) }

    Write-Host ''
    Say "Step 1 of 4: building the $ModShort from parts of your own game..." 'Cyan'
    $made = Join-Path $work $ModKey
    New-Build $Game $work $made

    Say 'Step 2 of 4: checking it against your game...' 'Cyan'
    if ((Invoke-Tool @('mod', 'check', $Game, $made) -Quiet) -ne 0) { throw 'NOTE: The check found a problem. It is listed in the log file.' }

    Say 'Step 3 of 4: making the shop lists. This takes a few minutes...' 'Cyan'
    $want = [string[]]@(@(Get-ListMods $Mods) + $ModKey | Select-Object -Unique)
    New-Lists $Mods $Game $want $work

    Say 'Step 4 of 4: installing. This can take a few minutes, please leave the window open...' 'Cyan'
    Write-Host '(Lines that start with note, warning or conflict are normal, as long as it ends with "Done".)'
    if ($setLoader) {
        if ($loader.State -eq 'old') { [System.IO.File]::Copy($loaderFile, $loaderKept, $true) }
        $loaderSet = $true
        if ((Invoke-Tool @('mod', 'loader', '--mods', $Mods, '--from', $NewLoader)) -ne 0 -or (Get-Loader $Mods).State -ne 'good') { throw 'NOTE: The mod loader could not be put into the mods folder.' }
    }
    if ((Invoke-Tool @('mod', 'install', $Game, $made, '--mods', $Mods)) -ne 0) { throw 'NOTE: The install did not finish. The reason is above.' }
    $installed = $true
    foreach ($f in $ModFiles) { if (-not (Test-Path -LiteralPath (Join-Path $Mods $f))) { throw "NOTE: The install ended, but this file is missing from the mods folder: $f" } }
    Set-Lists $Mods $want $work
    if (-not (Test-Lists $Mods)) { throw 'NOTE: The shop lists are not in the mods folder.' }
    Add-Extras $at

    Write-Host ''
    Say "Done. The $ModShort $ModVersion is installed." 'Green'
    Write-Host ''
    Show-HowTo $at
    if ($off) { Write-Host ''; Say 'IMPORTANT: native mods are switched off in VODKA, so nothing can load yet. Open the VODKA launcher, go to Mods and switch native mods on.' 'Yellow' }
    Write-Host 'If it does not show up in the game, close the game and start Check.bat.'
    $code = 0
}
catch {
    $m = $_.Exception.Message
    if ($_.Exception.InnerException) { $m = $_.Exception.InnerException.Message }
    Write-Host ''
    if ($m -like 'VERSION:*') { Say "Your game files are not the ones this add-on was made for ($GameVersion), or another tool changed them." 'Red'; Say "Detail: $m" }
    elseif ($m -like 'CHECK:*') { Say 'What was built is not what it should be, so it was not installed.' 'Red'; Say "Detail: $m" }
    elseif ($m -like 'LIST:*') { Say 'The shop lists could not be made. Another mod may have changed them in a way I do not know.' 'Red'; Say "Detail: $m" }
    else { Say ($m -replace '^NOTE: ', '') 'Red' }
    Write-Log "$($_.InvocationInfo.PositionMessage)"
    if ($installed) { Say 'The install stopped halfway. Start Install.bat again, or Uninstall.bat to take it out.' }
    else {
        if ($loaderSet) {
            try { if ($loader.State -eq 'old') { [System.IO.File]::Copy($loaderKept, $loaderFile, $true) } elseif (Test-Path -LiteralPath $loaderFile) { [System.IO.File]::Delete($loaderFile) }; Write-Log 'Mod loader put back.' }
            catch { Say 'The mod loader could not be put back as it was.' 'Red' }
        }
        Say "The $ModShort was not installed."
    }
    Show-LogHint
}
finally {
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}
exit $code
