# Looks for the reasons why the add-on does not show up in the game. Changes nothing. Game: the game folder, Mods: the mods folder.
param([string]$Game, [string]$Mods)
. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'lists.ps1')

Write-Host ''
Write-Host "  $($ModTitle.ToUpperInvariant()) - check" -ForegroundColor Red
Write-Host '  This only looks. It changes nothing.'
Write-Host ''
Start-Log "$ModLog-report.txt"
Assert-Ready -GameMayRun
$at = Find-Folders $Mods $Game
$Mods = $at.Mods
Write-Host ''
$script:Fix = 0
function Ok([string]$Text) { Say "[ OK ]  $Text" 'Green' }
function Fix([string]$Text) { $script:Fix++; Say "[ FIX ] $Text" 'Red' }
function Look([string]$Text) { Say "[ ? ]   $Text" 'Yellow' }

# 1. the game and VODKA
if (-not $at.Version) { Look 'I could not read the version of your game.' }
elseif ($at.Version -eq $GameVersion) { Ok "Your game is version $GameVersion." }
else { Fix "Your game is version $($at.Version). This add-on needs $GameVersion." }
if ($at.Runner -and $at.Runner.Name -ne 'VODKA') { Look "You play with $($at.Runner.Name). This add-on is made for VODKA and was only tried there." }
if (Test-NativeModsOff $at.Runner) { Fix 'Native mods are switched off. In the VODKA launcher, go to Mods and switch them on.' }
elseif ($at.Runner -and $at.Runner.Config) { Ok 'Native mods are switched on.' }
if ($Mods -match '^[Gg]:') { Look 'Your mods folder is on drive G:. The mod loader''s author says VODKA cannot load loose files from a real drive G:.' }

# 2. the mod loader
$loader = Get-Loader $Mods
switch ($loader.State) {
    'good' { Ok "The mod loader is new enough: $($loader.Version)." }
    'old' { Fix "The mod loader (vicerpf_mods.dll) is too old: $($loader.Version). Another mod may have put it there. Start Install.bat again, it replaces it." }
    'off' { Fix 'The mod loader (vicerpf_mods.dll) is switched off. In the VODKA launcher, go to Mods and switch it on.' }
    default { Fix 'The mod loader (vicerpf_mods.dll) is not in the mods folder. Start Install.bat again.' }
}

# 3. the add-on
$have = Get-Installed $Mods
$gone = @($ModFiles | Where-Object { -not (Test-Path -LiteralPath (Join-Path $Mods $_)) })
if (-not $have) { Fix "The $ModShort is not installed in this mods folder. Copying the files there by hand is not enough: start Install.bat." }
elseif ($gone.Count) { Fix "Files of the $ModShort are missing: $($gone -join ', '). Start Install.bat again." }
elseif ($have.version -ne $ModVersion) { Fix "You have version $($have.version) of the $ModShort. Start Install.bat to get $ModVersion." }
else { Ok "The $ModShort $($have.version) is installed." }

# the shop lists
if ($have) {
    if (-not (Test-Lists $Mods)) { Fix 'The shop lists are missing, so what this add-on puts in the shops is not there. Start Install.bat again.' }
    else {
        Ok 'The shop lists are in place.'
        $changed = @(Get-ChangedLists $Mods)
        if ($changed.Count) { Fix "Another mod with shop lists was added, updated or taken out: $($changed -join ', '). Start Install.bat again, so that the shops fit both." }
        $l = Join-Path $Mods 'loose'; $first = @(Get-ChildItem -LiteralPath $l -Directory | Where-Object { [string]::Compare($_.Name, $ListFolder, [StringComparison]::OrdinalIgnoreCase) -lt 0 } | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName $ListInside) })
        if ($first.Count) { Fix "The folder loose\$($first[0].Name) comes before loose\$ListFolder and has shop lists too, so its lists are used. Give it a name that starts with a letter, then start Install.bat again." }
    }
}

# 4. what the mod loader did the last time the game ran
$logPath = Join-Path $Mods 'vicerpf_mods.log'; $model = Join-Path $Mods $ListNote
if ($have -and -not $gone.Count -and (Test-Path -LiteralPath $model)) {
    if (-not (Test-Path -LiteralPath $logPath)) { Look 'The mod loader has not run yet. Start the game once through VODKA, then start Check.bat again.' }
    elseif ((Get-Item -LiteralPath $logPath).LastWriteTimeUtc -lt [System.IO.File]::GetLastWriteTimeUtc($model)) { Look 'The game has not run with mods since this was installed. Start it once through VODKA, then start Check.bat again. If you did play since then, native mods did not load.' }
    else {
        $lines = New-Object System.Collections.Generic.List[string]; $seen = @{}
        $s = New-Object System.IO.StreamReader((New-Object System.IO.FileStream($logPath, 'Open', 'Read', 'ReadWrite, Delete')))
        try {
            while ($null -ne ($l = $s.ReadLine())) {
                if ($l -match $ModSeen) { $seen[$Matches[0]] = 1 }
                if ($lines.Count -lt 60 -and $l -match '00-kennys-garage|multivia|jmx|signature|rebuilt files|streamed files|not added|not used|did not open|or_loader|second copy|MH_ERROR') { $lines.Add($l) }
            }
        }
        finally { $s.Close() }
        $added = $seen.Count
        Write-Log 'From vicerpf_mods.log:'; foreach ($l in $lines) { Write-Log "  $l" }
        if ($added -ge $ModSeenCount) { Ok 'The game took it in the last time it ran.' }
        elseif ($loader.State -ne 'good') { Look "The game did not take everything in the last time it ran ($added of $ModSeenCount files). Fix the mod loader first, see above." }
        else { Fix "The game did not take everything in the last time it ran ($added of $ModSeenCount files). Did you load your save? If you did, please send the report." }
    }
}

# 5. other things in the mods folder
$others = @('carloader.dll', 'or_loader.dll', 'a6modloader.dll' | Where-Object { Test-Path -LiteralPath (Join-Path $Mods $_) })
if ($others.Count) { Look "You also have $($others -join ', '), another mod loader. The two may get in each other's way. To find out, switch it off for one try." }
Show-Extras $at
try { [void](Invoke-Tool @('mod', 'list', '--game', $at.Game, '--mods', $Mods) -Quiet) } catch { }
$last = Join-Path (Split-Path -Parent $PSScriptRoot) "$ModLog-log.txt"
if (Test-Path -LiteralPath $last) { Write-Log ''; Write-Log '---- last install log ----'; foreach ($l in [System.IO.File]::ReadAllLines($last)) { Write-Log $l } }

Write-Host ''
if ($script:Fix) { Say "$script:Fix thing(s) to fix, see the red lines." 'Red' } else { Say 'I found nothing wrong with the install.' 'Green' }
Show-LogHint
exit 0
