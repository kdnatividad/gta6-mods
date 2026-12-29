# Takes the add-on out again. Game: the game folder, Mods: the mods folder, Yes: do not ask.
param([string]$Game, [string]$Mods, [switch]$Yes)
. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'lists.ps1')

Write-Host ''
Write-Host "  $($ModTitle.ToUpperInvariant()) - uninstall" -ForegroundColor Red
Write-Host ''
Start-Log "$ModLog-log.txt"
Assert-Ready
$at = Find-Folders $Mods $Game
Say $ModBefore 'Yellow'
if (-not $Yes) { Confirm-Yes "Remove the $($ModShort)? Your other mods stay." }
$work = Join-Path ([System.IO.Path]::GetTempPath()) ("$ModKey-" + [guid]::NewGuid().ToString('N'))
$code = 1
try {
    [void][System.IO.Directory]::CreateDirectory($work)
    $had = [string[]]@(Get-ListMods $at.Mods); $want = [string[]]@($had | Where-Object { $_ -ne $ModKey })
    $listsBad = $false
    if ($want.Count -and $want.Count -ne $had.Count) {
        Say 'Step 1 of 2: making the shop lists for your other add-ons of Kenny''s Garage. This takes a few minutes...' 'Cyan'
        # another mod's lists must not keep the player from taking this one out
        try { New-Lists $at.Mods $at.Game $want $work } catch { $listsBad = $true; Write-Log "Lists not made: $($_.Exception.Message)" }
    }
    Say 'Removing. This can take a few minutes, please leave the window open...' 'Cyan'
    Write-Host '(Lines that start with note, warning or conflict are normal, as long as it ends with "Done".)'
    if (Get-Installed $at.Mods) { if ((Invoke-Tool @('mod', 'uninstall', $at.Game, $ModKey, '--mods', $at.Mods)) -ne 0) { throw 'NOTE: It was not removed. The reason is above.' } }
    else { Say "The $ModShort is not in vicerpf's list of installed mods. Only its shop lists are taken out." }
    if ($listsBad) { Set-Lists $at.Mods ([string[]]@()) $work; Set-ListNote (Join-Path $at.Mods $ListNote) $want }
    elseif ($want.Count -ne $had.Count) { Set-Lists $at.Mods $want $work }
    Remove-Extras $at
    Write-Host ''
    Say "Done. The $ModShort is gone." 'Green'
    if ($listsBad) { Say 'The shop lists for your other add-ons of Kenny''s Garage could not be made, so what they put in the shops is not there now. Another mod may have changed the lists. Start Install.bat of one of the other add-ons again. If that does not work, take the other mod out first.' 'Yellow' }
    Write-Host 'The mod loader (vicerpf_mods.dll) stays, because other mods may use it.'
    $code = 0
}
catch {
    $m = $_.Exception.Message; if ($_.Exception.InnerException) { $m = $_.Exception.InnerException.Message }
    Write-Host ''; Say ($m -replace '^NOTE: ', '') 'Red'; Write-Log "$($_.InvocationInfo.PositionMessage)"; Show-LogHint
}
finally { if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue } }
exit $code
