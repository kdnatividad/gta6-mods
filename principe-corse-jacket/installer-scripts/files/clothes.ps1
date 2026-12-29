
# ---- the same for the jacket and the boots
$ModSeen = 'catalog_\w+\.(rpf|zmt) -> .*00-kennys-garage'; $ModSeenCount = 5
function Read-FromGame([string]$Command, [string[]]$Rest, [string]$What) {
    if ((Invoke-Tool (@($Command) + $Rest + @('--exe', (Join-Path $script:GameDir 'game_scarlett_master.exe'))) -Quiet) -ne 0) { throw "NOTE: Could not read $What from your game. The reason is in the log file." }
}
function New-Clothes([string]$Game, [string]$Work, [string]$Made) {
    $script:GameDir = $Game
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'plain') -Destination $Made -Recurse
    foreach ($l in $ListsNeeded) { Read-FromGame 'convert' @((Join-Path $Game "packs.rpf\$l.zmt"), '-o', (Join-Path $Work 'game\lists')) 'the clothing list' }
    Add-Type -TypeDefinition ([System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'recipe.cs')))
}
function Complete-Clothes([string]$Work, [string]$Made) {
    [void][KennyRecipe]::Build((Join-Path $PSScriptRoot 'recipe.dat'), (Join-Path $Work 'game'), $Made)
    foreach ($f in (Get-Content -LiteralPath (Join-Path $Made 'vicerpf-mod.json') -Raw -Encoding UTF8 | ConvertFrom-Json).files) { if (-not (Test-Path -LiteralPath (Join-Path $Made $f))) { throw "CHECK: $f is missing" } }
}
function Add-Extras($At) { }
function Remove-Extras($At) { }
function Show-Extras($At) { }
