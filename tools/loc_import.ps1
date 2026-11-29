# Localization: fills translations into locale/strings.csv from a tab-separated file of
# "English key<TAB>translation" lines (\n in either column means a line break). Every
# translation must keep the key's placeholders (%d, %s, %.1f, %%...) in the same order, since
# GDScript's % operator can't reorder them; lines that don't are rejected and listed.
#
#   powershell -File tools/loc_import.ps1 -Tsv <file> [-Column zh_CN]
param([Parameter(Mandatory=$true)][string]$Tsv, [string]$Column = "zh_CN", [string]$Csv = "locale/strings.csv")

$rows = @(Import-Csv $Csv -Encoding UTF8)
$index = [System.Collections.Hashtable]::new([StringComparer]::Ordinal)
for ($i = 0; $i -lt $rows.Count; $i++) { $index[$rows[$i].keys] = $i }
$spec = '%[-+0-9.]*[dfsxX%]'
$done = 0; $bad = @(); $unknown = @()
foreach ($line in [IO.File]::ReadAllLines((Resolve-Path $Tsv), [Text.Encoding]::UTF8)) {
    if ($line.Trim() -eq '') { continue }
    $p = $line.Split("`t", 2)
    $key = $p[0].Replace('\n', "`n"); $val = $p[1].Replace('\n', "`n")
    if (-not $index.ContainsKey($key)) { $unknown += $key; continue }
    $a = ([regex]::Matches($key, $spec) | ForEach-Object Value) -join ' '
    $b = ([regex]::Matches($val, $spec) | ForEach-Object Value) -join ' '
    if ($a -ne $b) { $bad += "placeholders [$a] vs [$b]: $key"; continue }
    $rows[$index[$key]].$Column = $val
    $done++
}
$csvText = ($rows | ConvertTo-Csv -NoTypeInformation) -join "`n"
[IO.File]::WriteAllText((Join-Path (Get-Location) $Csv), $csvText + "`n", [Text.UTF8Encoding]::new($false))
"$done translations set"
if ($unknown.Count) { "Not in the table (run loc_extract first?):"; $unknown | ForEach-Object { "  $_" } }
if ($bad.Count) { "Rejected:"; $bad | ForEach-Object { "  $_" } }
$left = @($rows | Where-Object { $_.$Column -eq '' }).Count
"$left still untranslated"
