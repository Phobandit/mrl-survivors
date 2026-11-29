# Localization: collects every English string the game shows and merges it into
# locale/strings.csv (keys,zh_CN), keeping translations already there. New strings get an
# empty translation (the game then shows English for them). Prints what was added / dropped.
#
#   powershell -File tools/loc_extract.ps1 -Data <file from tests/loc_dump.tscn>
#
# Sources: GameData's tables (via the dump) plus string literals in scripts/ that look like
# player-facing text: everything inside Loc.t("..."), and other literals with a word in them,
# minus ids, node names, colors, paths and debug output.
param([Parameter(Mandatory=$true)][string]$Data, [string]$Csv = "locale/strings.csv")

$keys = [System.Collections.Generic.List[string]]::new()
$seen = [System.Collections.Hashtable]::new([StringComparer]::Ordinal)  # case-sensitive: "SETTINGS" and "Settings" are different keys
function Add-Key([string]$k) {
    if ($k -eq '' -or $seen.ContainsKey($k) -or $ignore -ccontains $k) { return }
    $seen[$k] = $true; $keys.Add($k)
}
function Unescape([string]$s) { return [regex]::Unescape($s.Replace('\"', '"')) }
# Found by the scan but never shown, or the same in every language
$ignore = @('ClaudeTest', 'slot:<slot>', 'InvLabel', 'Deposit_%d', 'R', 'SR', 'SSR')

# 0. Punctuation used through Loc.t (no letters, so the code scan skips it)
Add-Key ', '
Add-Key '.'

# 1. GameData tables
foreach ($line in Get-Content $Data -Encoding UTF8) {
    if ($line.StartsWith("LOCDATA`t")) { Add-Key (Unescape $line.Substring(8)) }
}

# 2. The code
$lit = [regex]'(?<![\w.])"((?:[^"\\]|\\.)*)"'
$wrapped = [regex]'Loc\.t\("((?:[^"\\]|\\.)*)"\)'
$skipLine = 'print\(|push_error|push_warning|assert\(|preload|load\(|res://|user://|has_meta|set_meta|get_meta|find_child|is_action|action_press|action_release'
foreach ($f in Get-ChildItem scripts -Recurse -Filter *.gd) {
    $isData = $f.Name -eq 'game_data.gd'
    if ($f.Name -eq 'loc.gd') { continue }
    foreach ($L in Get-Content $f.FullName -Encoding UTF8) {
        if ($L -match '^\s*#') { continue }
        foreach ($m in $wrapped.Matches($L)) { Add-Key (Unescape $m.Groups[1].Value) }
        if ($isData -or $L -match $skipLine) { continue }
        foreach ($m in $lit.Matches($L)) {
            $v = $m.Groups[1].Value
            $after = $L.Substring($m.Index + $m.Length)
            if ($after -match '^\s*:') { continue }                       # a dictionary key
            if ($v -cmatch '^[a-z0-9_:/.%\-]*$') { continue }                # ids, keys, paths
            if ($v -cmatch '^[A-Za-z]+_[A-Za-z0-9_%]*$') { continue }        # node names (Tab_craft)
            if ($v -match '^[0-9a-fA-F]{6,8}$') { continue }                # colors
            $plain = [regex]::Replace($v, '%[-+ 0-9.]*[dfsxX%]', '')
            if ($plain -notmatch '[A-Za-z]{2,}') { continue }
            Add-Key (Unescape $v)
        }
    }
}

# 3. Merge with the existing table
$old = [System.Collections.Hashtable]::new([StringComparer]::Ordinal)
if (Test-Path $Csv) {
    foreach ($row in (Import-Csv $Csv -Encoding UTF8)) { $old[$row.keys] = $row.zh_CN }
}
$rows = foreach ($k in $keys) { [pscustomobject]@{ keys = $k; zh_CN = $(if ($old.ContainsKey($k)) { $old[$k] } else { '' }) } }
$added = @($keys | Where-Object { -not $old.ContainsKey($_) })
$dropped = @($old.Keys | Where-Object { -not $seen.ContainsKey($_) })
New-Item -ItemType Directory -Force (Split-Path $Csv) | Out-Null
$csvText = ($rows | ConvertTo-Csv -NoTypeInformation) -join "`n"
[IO.File]::WriteAllText((Join-Path (Get-Location) $Csv), $csvText + "`n", [Text.UTF8Encoding]::new($false))  # no BOM: Godot's importer reads the header as is
"{0} strings ({1} new, {2} no longer used, {3} untranslated)" -f $keys.Count, $added.Count, $dropped.Count, @($rows | Where-Object { $_.zh_CN -eq '' }).Count
