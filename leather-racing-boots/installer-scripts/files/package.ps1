# Leather Racing Boots: what differs from the other add-ons of Kenny's Garage
$ModKey = 'jason-boots'; $ModTitle = 'Leather Racing Boots'; $ModShort = 'racing boots add-on'; $ModVersion = '1.0.0'
$ModLine = 'clothing add-on for Jason, for GTA VI 1.0.2.1 on VODKA'
$ModLog = 'Boots'; $ModLoaderNote = 'boots'; $ModSpace = 9
$ModFiles = 'rpf\packs.rpf', 'rpf\data.rpf', 'rpf\data\ttdb\peds\ttdb_peds_0_3.ttpf', 'rpf\data\ttdb\ui\ttdb_ui.ttpf'
$ModBefore = 'First take the boots off in the game and save. A save made with them on was not tried without them.'
$ListsNeeded = 'f06b207fe115dd02', '93159f61256ff5ae'
. (Join-Path $PSScriptRoot 'clothes.ps1')

function New-Build([string]$Game, [string]$Work, [string]$Made) {
    New-Clothes $Game $Work $Made
    # the game's own motocross boots: how a boot is stored, and how it bends with the leg
    foreach ($f in '0e0e7c6621435902', '5c86f2d9d74c01e3', 'e73a5c33696b3afc') { Read-FromGame 'extract' @((Join-Path $Game 'packs.rpf\93159f61256ff5ae.rpf'), '-p', "$f*", '-o', (Join-Path $Work 'game\donor')) 'a pair of boots' }
    Complete-Clothes $Work $Made
}
function Show-HowTo($At) {
    Write-Host 'How to get them: play as Jason and go to Dr Froogal''s, the thrift shop. They stand with the'
    Write-Host 'leather boots, after the Ankle Cushion Logger Boots:'
    Write-Host '  Leather Racing Boots, four colours, $149 each' -ForegroundColor Green
}
