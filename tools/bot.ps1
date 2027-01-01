# Balance pass: many bot runs at once, then a summary. The real saves are never touched.
#
# Start it with:  powershell -ExecutionPolicy Bypass -File tools\bot.ps1 [options]
#
#   tools\bot.ps1                                  16 fresh Test Lab runs as Vixen
#   tools\bot.ps1 -Runs 32 -Hero rizzi -Label rz   another hero, labelled
#   tools\bot.ps1 -Scenario geared -Power 3        with gear, from a mid-run loadout
#   tools\bot.ps1 -Set "boss_hp=9000"              try a number without editing the game
#   tools\bot.ps1 -Style "line=0,start_hp=0.7"     how the bot plays (line = which trait path, 0-2)
#   tools\bot.ps1 -Watch                           one run in a window, to see it play
#
# Results: feedback\balance\<time>[-label]\runs.jsonl (one line per run) and summary.txt.
param(
    [int]$Runs = 16,
    [int]$Parallel = [Math]::Max(1, [int]($env:NUMBER_OF_PROCESSORS / 2)),
    [ValidateSet("fresh", "geared")][string]$Scenario = "fresh",
    [ValidateSet("test", "standard")][string]$Mode = "test",
    [string]$Hero = "vixen",
    [string]$Stage = "meadow",
    [ValidateRange(0, 5)][int]$Power = 0,
    [int]$Limit = 0,
    [int]$Seed = 1,
    [string]$Set = "",
    [string]$Style = "",
    [string]$Label = "",
    [switch]$Watch,
    [string]$Godot = "C:\Program Files\Godot\Godot.exe"
)
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$name = (Get-Date -Format "yyyy-MM-dd_HHmmss") + $(if ($Label) { "-$Label" })
$dir = Join-Path $root "feedback\balance\$name"
New-Item -ItemType Directory -Force $dir | Out-Null
Set-Content (Join-Path $root "feedback\balance\.gdignore") "" -Encoding ascii

function New-BotArgs([int]$i) {
    $a = @("--path", "`"$root`"", "res://tests/balance_sim.tscn", "--", $Scenario, "1", ($Seed + $i),
        "mode=$Mode", "hero=$Hero", "stage=$Stage", "power=$Power", "limit=$Limit", "`"out=$dir\run$i.json`"")
    if ($Set) { $a += @("set", $Set) }
    if ($Style) { $a += $Style.Split(",") }
    if (-not $Watch) { $a = @("--headless", "--fixed-fps", "60") + $a }
    return $a
}

if ($Watch) { $Runs = 1; $Parallel = 1 }
$started = Get-Date
$live = @()
for ($i = 0; $i -lt $Runs; $i++) {
    while (@($live | Where-Object { -not $_.HasExited }).Count -ge $Parallel) { Start-Sleep -Milliseconds 500 }
    $p = @{ FilePath = $Godot; ArgumentList = (New-BotArgs $i); PassThru = $true
        RedirectStandardOutput = "$dir\log$i.txt"; RedirectStandardError = "$dir\err$i.txt" }
    if (-not $Watch) { $p.WindowStyle = "Hidden" }
    $live += Start-Process @p
    Write-Host "run $($i + 1) of $Runs started"
}
$live | ForEach-Object { $_.WaitForExit() }

$recs = @()
$broken = 0
for ($i = 0; $i -lt $Runs; $i++) {
    if (Test-Path "$dir\run$i.json") { $recs += Get-Content "$dir\run$i.json" -Raw | ConvertFrom-Json } else { $broken++ }
}
$recs | ForEach-Object { $_ | ConvertTo-Json -Compress -Depth 6 } | Set-Content "$dir\runs.jsonl" -Encoding utf8
$errors = @(Select-String -Path "$dir\log*.txt", "$dir\err*.txt" -Pattern "SCRIPT ERROR").Count
Remove-Item "$dir\run*.json", "$dir\log*.txt", "$dir\err*.txt" -ErrorAction SilentlyContinue -Confirm:$false
if (-not $recs) { Write-Host "No run finished ($broken broken, $errors script errors)."; exit 1 }

function Median($v) { $s = @($v | Sort-Object); $s[[int][Math]::Floor($s.Count / 2)] }
function Clock($s) { "{0}:{1:00}" -f [int][Math]::Floor($s / 60), [int]($s % 60) }

$out = @()
$out += "Balance pass $name"
$out += "$($recs.Count) runs, $Scenario, $Mode mode, $Hero, $Stage, power $Power $(if ($Set) { ", set $Set" })"
$out += ""
$wins = @($recs | Where-Object result -eq "victory").Count
$out += "Won: $wins of $($recs.Count)"
$out += "Survived: median $(Clock (Median $recs.time)), shortest $(Clock ($recs.time | Measure-Object -Minimum).Minimum), longest $(Clock ($recs.time | Measure-Object -Maximum).Maximum)"
$out += "Level at end: median $(Median $recs.level)   Kills: median $(Median $recs.kills)"
$out += "Median level at each minute: " + ((1..12 | ForEach-Object {
    $m = "$_"; $v = @($recs | ForEach-Object { $_.level_by_minute.$m } | Where-Object { $_ })
    if ($v) { "${m}:00 L$(Median $v)" }
}) -join ", ")
$out += ""
$out += "Alive at the start of each minute, and health lost in it (share of max, average of those alive):"
for ($m = 0; $m -le 12; $m++) {
    $alive = @($recs | Where-Object { $_.time -gt 60 * $m })
    if (-not $alive) { break }
    $lost = ($alive | ForEach-Object { [double]$_.hp_lost_by_minute."$m" } | Measure-Object -Average).Average
    $out += "  {0,2}:00  {1,3} alive   {2,4:P0} lost" -f $m, $alive.Count, $lost
}
$out += ""
$out += "Weapons (runs that held it, median time of those runs, share of their damage):"
$ids = $recs | ForEach-Object { $_.weapons.PSObject.Properties.Name } | Sort-Object -Unique
foreach ($id in $ids) {
    $with = @($recs | Where-Object { $_.weapons.PSObject.Properties.Name -contains $id })
    $share = $with | ForEach-Object {
        $total = ($_.weapons.PSObject.Properties.Value.damage | Measure-Object -Sum).Sum + $_.other_damage
        if ($total) { $_.weapons.$id.damage / $total }
    } | Measure-Object -Average
    $out += "  {0,-14} {1,3} runs   {2,6}   {3,4:P0}" -f $id, $with.Count, (Clock (Median $with.time)), $share.Average
}
$out += ""
$out += "Camps cleared per run: " + (("small", "medium", "large" | ForEach-Object { $k = $_; "{0} {1:N1}" -f $k, ($recs.camps.$k | Measure-Object -Average).Average }) -join ", ")
$ev = @($recs | ForEach-Object { $_.events } | Where-Object { $_ })
if ($ev) {
    $out += "Events started:"
    $ev | ForEach-Object { $_ -replace ": (done|failed|active)$", "" } | Group-Object | Sort-Object Name | ForEach-Object {
        $n = $_.Name
        $out += "  {0,-32} done {1}, failed {2}, unfinished {3}" -f $n, @($ev -eq "${n}: done").Count, @($ev -eq "${n}: failed").Count, @($ev -eq "${n}: active").Count
    }
}
if ($broken -or $errors) { $out += ""; $out += "WARNING: $broken runs gave no result, $errors script errors." }
$out += ""
$out += "Took $([int]((Get-Date) - $started).TotalMinutes) min."
$out | Set-Content "$dir\summary.txt" -Encoding utf8
$out | ForEach-Object { Write-Host $_ }
Write-Host "`nSaved in $dir"
