# Principe Corse Racer Jacket: what differs from the other add-ons of Kenny's Garage
$ModKey = 'principe-corse-jacket'; $ModTitle = 'Principe Corse Racer Jacket'; $ModShort = 'Principe Corse jacket'; $ModVersion = '1.0.0'
$ModLine = 'clothing add-on for Jason, for GTA VI 1.0.2.1 on VODKA'
$ModLog = 'Jacket'; $ModLoaderNote = 'jacket'; $ModSpace = 9
$ModFiles = 'rpf\packs.rpf', 'rpf\data.rpf', 'rpf\data\ttdb\peds\ttdb_peds_1_3.ttpf', 'rpf\data\ttdb\ui\ttdb_ui.ttpf'
$ModBefore = 'First take the jacket off in the game and save. A save made with it on was not tried without it.'
$ListsNeeded = , 'f06b207fe115dd02'
. (Join-Path $PSScriptRoot 'clothes.ps1')

function New-Build([string]$Game, [string]$Work, [string]$Made) {
    New-Clothes $Game $Work $Made
    # four pictures of the game's own jacket and logo; the finished pictures are made from them
    $p = Join-Path $Work 'game\pictures'; $in = Join-Path $p 'data\ttdb\peds'; $need = 'decorations_0_3.ttpf\39c358d3603d660c', 'ttdb_peds_0_3.ttpf\f51c8860fd7a9514', 'ttdb_peds_2_3.ttpf\d498422d4df39b2a', 'ttdb_peds_1_3.ttpf\6ee3acee65617229'
    foreach ($f in $need) { Read-FromGame 'convert' @((Join-Path $Game "data\ttdb\peds\$f"), '-o', $p) 'a picture'; if (-not (Test-Path -LiteralPath (Join-Path $in "$f.png"))) { throw "VERSION: missing $f" } }
    Add-Type -ReferencedAssemblies System.Drawing -Path (Join-Path $PSScriptRoot 'surface.cs'), (Join-Path $PSScriptRoot 'jacket.cs')
    $a = $need | ForEach-Object { Join-Path $in "$_.png" }
    [Jacket]::Make($a[0], $a[1], $a[2], $a[3], (Join-Path $PSScriptRoot 'own'), $Made)
    Complete-Clothes $Work $Made
}
function Show-HowTo($At) {
    Write-Host 'How to get it: play as Jason and go to Dr Froogal''s, the thrift shop. It hangs with the racer'
    Write-Host 'jackets, right after the Red & White Sponsor Racer Jacket:'
    Write-Host '  Principe Corse Racer Jacket, $105' -ForegroundColor Green
}
