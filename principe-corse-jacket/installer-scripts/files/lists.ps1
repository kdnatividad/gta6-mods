# The game's shop and unlock lists, shared by the add-ons of Kenny's Garage. The finished lists go into mods\loose\00-kennys-garage (the mod loader takes the
# first folder by name). They are always made new: from the lists of your game, or of another mod that changes them, plus every add-on named in mods\kennys-garage.txt.
$ListFolder = '00-kennys-garage'
$ListNote = 'kennys-garage.txt'
$ListInside = 'story000\data\itemdatabase'
$ListFiles = @(
    @{ Kind = 'items';   File = 'catalog_sp.rpf';         Entry = 'f2ff6f6f5c5564c9' }
    @{ Kind = 'prices';  File = 'catalog_price_sp.rpf';   Entry = 'ed36eebb771017a2' }
    @{ Kind = 'awards';  File = 'catalog_awards_sp.rpf';  Entry = 'eebba2e726efdce9' }
    @{ Kind = 'unlocks'; File = 'catalog_unlocks_sp.zmt'; Entry = '4eb207b7227d3a40' }
    @{ Kind = 'shop';    File = 'catalog_shop_sp.rpf';    Entry = '382bc5c70ead9405' }
)
$ListKnown = 'multivia', 'principe-corse-jacket', 'jason-boots'

# true when all five lists are in place and hold this add-on
function Test-Lists([string]$Mods) {
    foreach ($l in $ListFiles) { if (-not (Test-Path -LiteralPath (Join-Path $Mods "loose\$ListFolder\$ListInside\$($l.File)"))) { return $false } }
    return (Get-ListMods $Mods) -contains $ModKey
}
function Get-ListMods([string]$Mods) {
    $f = Join-Path $Mods $ListNote
    if (Test-Path -LiteralPath $f) { return @(Get-Content -LiteralPath $f -Encoding UTF8 | ForEach-Object { $_.Trim() } | Where-Object { $ListKnown -contains $_ } | Select-Object -Unique) }
    return @()
}
# the folder of another mod that has this list too: the first by name, as the mod loader picks it
function Find-OtherList([string]$Mods, [string]$File) {
    $loose = Join-Path $Mods 'loose'
    if (-not (Test-Path -LiteralPath $loose)) { return $null }
    $names = [string[]]@(Get-ChildItem -LiteralPath $loose -Directory | ForEach-Object { $_.Name } | Where-Object { $_ -ne $ListFolder })
    [Array]::Sort($names, [StringComparer]::OrdinalIgnoreCase)
    foreach ($n in $names) { $f = Join-Path $loose "$n\$ListInside\$File"; if (Test-Path -LiteralPath $f) { return $f } }
    return $null
}
# which list of another mod is there now, for the note: file, folder in loose, SHA-256
function Get-ListBase([string]$Mods, [string]$File) {
    $o = Find-OtherList $Mods $File
    if (-not $o) { return "# $File | game" }
    return "# $File | $($o.Substring((Join-Path $Mods 'loose').Length + 1).Split('\')[0]) | $(Get-Sha256 $o)"
}
# the folders whose lists are not the ones ours were made from: added, updated or taken out since
function Get-ChangedLists([string]$Mods) {
    $was = @(Get-Content -LiteralPath (Join-Path $Mods $ListNote) -Encoding UTF8); $names = @()
    foreach ($l in $ListFiles) {
        $now = Get-ListBase $Mods $l.File
        if ($was -contains $now) { continue }
        $names += @($now) + @($was | Where-Object { $_ -like "# $($l.File) | *" }) | ForEach-Object { ($_ -split ' \| ')[1] } | Where-Object { $_ -ne 'game' }
    }
    return @($names | Select-Object -Unique)
}
function Invoke-ListTool([string[]]$Arguments, [string]$What) { if ((Invoke-Tool $Arguments -Quiet) -ne 0) { throw "NOTE: The shop lists could not be made ($What). The reason is in the log file." } }
function Find-One([string]$Folder, [string]$Name) {
    $f = @(Get-ChildItem -LiteralPath $Folder -Recurse -File -Filter $Name)
    if ($f.Count -ne 1) { throw "NOTE: The shop lists could not be made ($Name was found $($f.Count) times)." }
    return $f[0].FullName
}

# Makes the five lists for the add-ons in Want, in the work folder. Nothing in the mods folder changes yet.
function New-Lists([string]$Mods, [string]$Game, [string[]]$Want, [string]$Work) {
    if ($Want.Count -eq 0) { return }
    if (-not ('KennyLists' -as [type])) { Add-Type -TypeDefinition ([System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'lists.cs'))) }
    $exe = Join-Path $Game 'game_scarlett_master.exe'; $story = Join-Path $Mods 'rpf\pack\story000\story000.rpf'
    if (-not (Test-Path -LiteralPath $story)) { $story = Join-Path $Game 'pack\story000\story000.rpf' }
    $done = Join-Path $Work 'lists-done'; [void][System.IO.Directory]::CreateDirectory($done)
    $script:ListBase = @()
    foreach ($l in $ListFiles) {
        $script:ListBase += Get-ListBase $Mods $l.File
        $w = Join-Path $Work "lists-$($l.Kind)"; $base = Join-Path $w 'base0'; [void][System.IO.Directory]::CreateDirectory($base)
        $from = Join-Path $w $l.File; $other = Find-OtherList $Mods $l.File
        if ($other) { Write-Log "$($l.File) is taken from $other"; [System.IO.File]::Copy($other, $from) }
        else {
            Invoke-ListTool @('extract', $story, '-p', "$($l.Entry)*", '-o', (Join-Path $w 'game'), '--exe', $exe) "reading $($l.File)"
            [System.IO.File]::Copy((Find-One (Join-Path $w 'game') "$($l.Entry).*"), $from)
        }
        # the unlock list is a single file. vicerpf edits files inside an archive, so it travels in a copy of the small award archive
        $box = $l.File
        if ($l.Kind -eq 'unlocks') {
            $box = 'catalog_awards_sp.rpf'
            Invoke-ListTool @('extract', $story, '-p', 'eebba2e726efdce9*', '-o', (Join-Path $w 'box'), '--exe', $exe) 'reading the award list'
            Invoke-ListTool @('add', (Find-One (Join-Path $w 'box') 'eebba2e726efdce9.rpf'), 'kennys_unlocks.zmt', $from, '-o', (Join-Path $base $box), '--exe', $exe) 'the unlock list'
        }
        else { [System.IO.File]::Copy($from, (Join-Path $base $box)) }
        $todo = $Want
        for ($n = 1; $n -le [KennyLists]::Passes($l.Kind); $n++) {
            $xml = Join-Path $w "xml$n"; $edit = Join-Path $w "edit$n\$box"; $out = Join-Path $w "base$n"
            Invoke-ListTool @('convert', (Join-Path $base $box), '-r', '-o', $xml, '--exe', $exe) "opening $($l.File)"
            $x = if ($l.Kind -eq 'unlocks') { Find-One $xml '1f386283056a915a.zmt.xml' } else { Find-One $xml '*.xml' }
            $todo = [KennyLists]::Edit($l.Kind, $x, [string[]]$todo, $n)
            Write-Log "$($l.File), step $($n): $(if ($todo) { $todo -join ', ' } else { 'nothing to add' })"
            if (-not $todo) { break }
            [void][System.IO.Directory]::CreateDirectory($edit); [System.IO.File]::Move($x, (Join-Path $edit (Split-Path -Leaf $x)))
            Invoke-ListTool @('mod', 'pack', $base, (Split-Path -Parent $edit), '--out', $out, '--exe', $exe) "writing $($l.File)"
            $base = $out
        }
        Invoke-ListTool @('convert', (Join-Path $base $box), '-r', '-o', (Join-Path $w 'last'), '--exe', $exe) "checking $($l.File)"
        $x = if ($l.Kind -eq 'unlocks') { Find-One (Join-Path $w 'last') '1f386283056a915a.zmt.xml' } else { Find-One (Join-Path $w 'last') '*.xml' }
        if (-not [KennyLists]::Check($l.Kind, $x, [string[]]$Want)) { throw "NOTE: The finished $($l.File) does not hold everything it should." }
        if ($l.Kind -eq 'unlocks') { Invoke-ListTool @('extract', (Join-Path $base $box), '-p', '1f386283056a915a*', '-o', (Join-Path $w 'single'), '--exe', $exe) 'the unlock list'; $ready = Find-One (Join-Path $w 'single') '1f386283056a915a.*' }
        else { $ready = Join-Path $base $box }
        [System.IO.File]::Copy($ready, (Join-Path $done $l.File))
        Remove-Item -LiteralPath $w -Recurse -Force
    }
}
function Set-ListNote([string]$Note, [string[]]$Lines) {
    [System.IO.File]::WriteAllLines($Note, [string[]](@("# Add-ons of Kenny's Garage in the shop lists of loose\$ListFolder. Made by their installers, do not edit.") + $Lines))
}
# Puts the lists of New-Lists in place. With nothing in Want they are taken out.
function Set-Lists([string]$Mods, [string[]]$Want, [string]$Work) {
    $target = Join-Path $Mods "loose\$ListFolder"; $note = Join-Path $Mods $ListNote; $done = Join-Path $Work 'lists-done'
    if ($Want.Count -eq 0) {
        if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
        if (Test-Path -LiteralPath $note) { Remove-Item -LiteralPath $note -Force }
        return
    }
    # the note goes first: when a copy fails, Uninstall.bat still knows that there is something to take out
    if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
    $to = Join-Path $target $ListInside; [void][System.IO.Directory]::CreateDirectory($to)
    Set-ListNote $note (@($Want) + $script:ListBase)
    foreach ($l in $ListFiles) { [System.IO.File]::Copy((Join-Path $done $l.File), (Join-Path $to $l.File), $true) }
}
