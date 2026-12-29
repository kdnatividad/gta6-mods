# Principe Multivia 1200: what differs from the other add-ons of Kenny's Garage
$ModKey = 'multivia'; $ModTitle = 'Principe Multivia 1200'; $ModShort = 'Multivia'; $ModVersion = '2.0.0'
$ModLine = 'add-on motorcycle with Mammoth parts, for GTA VI 1.0.2.1 on VODKA'
$ModLog = 'Multivia'; $ModLoaderNote = 'multivia'; $ModSpace = 8
$ModFiles = @('rpf\packs.rpf', 'rpf\data.rpf') + @('multivia', 'mammoth_crash_bar_set_set01', 'mammoth_tail_bag_deck_set01', 'mammoth_pannier_racks_set01', 'mammoth_crash_bar_bag_set01', 'mammoth_fuel_tank_bag_set01', 'mammoth_side_panniers_set01', 'mammoth_rear_tail_bag_set01', 'mammoth_driving_lamps_s01' | ForEach-Object { "loose\multivia\stream\$_.zft"; "loose\multivia\stream\${_}_mid.zft"; "loose\multivia\stream\${_}_hi.zft" })
$ModSeen = '(multivia|mammoth)\S*\.zft: added'; $ModSeenCount = 27
$ModBefore = 'First take the bike out of your garage in the game. If it is registered, its registration goes with it, and the money does not come back.'
$LightsScript = 'mammoth_driving_lights.luau'

function New-Build([string]$Game, [string]$Work, [string]$Made) {
    foreach ($bike in 'esskey', 'sanchez') {
        if ((Invoke-Tool @('car', 'copy', $bike, 'multivia', '--game', $Game, '--out', (Join-Path $Work "game\$bike"), '--shown', 'Principe Multivia 1200', '--mods', (Join-Path $Work 'empty')) -Quiet) -ne 0) { throw "NOTE: Could not read the $bike from your game. The reason is in the log file." }
    }
    # two small add-on parts of the game: the Mammoth parts are laid out like them
    $exe = Join-Path $Game 'game_scarlett_master.exe'
    foreach ($p in @('01ccdb4db30b8bc6', @('3917266ecdb067fb', '7824a06b787293c0', '0d209acc5aa3215f')), @('c06c9f372dc51ddf', @('c66ef267d2ed8d22', '732da6a1579b410d', '14eded266362042c'))) {
        foreach ($f in $p[1]) { if ((Invoke-Tool @('extract', (Join-Path $Game "levels.rpf\$($p[0]).rpf"), '-p', "$f*", '-o', (Join-Path $Work 'game\donor'), '--exe', $exe) -Quiet) -ne 0) { throw "NOTE: Could not read a part from your game (levels.rpf\$($p[0]).rpf)." } }
    }
    Add-Type -TypeDefinition ([System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'builder.cs')))
    [void][MultiviaBuilder]::Build((Join-Path $PSScriptRoot 'multivia.dat'), (Join-Path $Work 'game'), $Made)
}
function Get-LightsFile { return Join-Path (Split-Path -Parent $PSScriptRoot) "Optional\$LightsScript" }
function Add-Extras($At) {
    $s = Find-Scripts $At
    if (-not $s) { return }
    [void][System.IO.Directory]::CreateDirectory($s); [System.IO.File]::Copy((Get-LightsFile), (Join-Path $s $LightsScript), $true)
    Say 'VISE is there, so the switch for the Mammoth Driving Lights (Shift+H) is in too.'
}
function Remove-Extras($At) {
    $s = Find-Scripts $At
    if ($s -and (Test-Path -LiteralPath (Join-Path $s $LightsScript))) { Remove-Item -LiteralPath (Join-Path $s $LightsScript) -Force; Say 'The script for the driving lights is gone too.' }
}
function Show-HowTo($At) {
    Write-Host 'How to get it: start the game, open a menu that spawns vehicles by name, and type'
    Write-Host '  multivia' -ForegroundColor Green
    Write-Host 'In Kerosene: F4 > Spawner > Vehicle Spawner > Spawn by Model Name...'
    Write-Host 'Mammoth parts: ride it to a motorbike shop such as Two Wheel Fury, then Bodywork > Brackets or Bags.'
    if (-not (Test-Path -LiteralPath (Join-Path $At.Mods 'Kerosene.asi'))) { Write-Host 'I do not see Kerosene in your mods folder. You need it, or another menu that can spawn by name.' -ForegroundColor Yellow }
    if (-not (Find-Scripts $At)) { Write-Host 'I do not see VISE. Everything works without it, except the switch for the Mammoth Driving Lights (Shift+H).' -ForegroundColor Yellow }
}
function Show-Extras($At) {
    if (Test-Path -LiteralPath (Join-Path $At.Mods 'Kerosene.asi')) { Ok 'Kerosene is there: F4 > Spawner > Vehicle Spawner > Spawn by Model Name..., then type multivia.' }
    else { Look 'I do not see Kerosene. You need it, or another menu that can spawn by name. The bike is not sold in shops and does not drive around by itself.' }
    $s = Find-Scripts $At
    if (-not $s) { Look 'I do not see VISE. Without it the Mammoth Driving Lights cannot be switched on.' }
    elseif (Test-Path -LiteralPath (Join-Path $s $LightsScript)) { Ok 'VISE and the switch for the Mammoth Driving Lights (Shift+H) are there.' }
    else { Fix 'VISE is there, but the script for the Mammoth Driving Lights is not. Start Install.bat again.' }
}
