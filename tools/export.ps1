# Versioned Windows export (feedback 2026-12-01, item 20).
#
#   powershell -File tools/export.ps1
#
# 1. Reads the version from project.godot (application/config/version, e.g. 0.1.6).
# 2. Finds that version's entry in data/patch_notes.json (the changes since the last export) and
#    stops if there is none: write the notes first. The same entry is what MRL Fanclub Bot posts
#    in Parley's patch-notes channel in the game.
# 3. Writes "MRL-Survivors v<version> patch notes.txt" into build/windows/.
# 4. Exports the "Windows Desktop" preset (release) to "build/windows/MRL-Survivors v<version>.exe".
#
# Run it from the project folder or anywhere (it finds the project from its own location).
# -Godot overrides the Godot executable; -Debug exports a debug build instead of a release one;
# -NotesOnly writes the patch notes file and stops (a check, no export).

param(
    [string]$Godot = "C:\Program Files\Godot\Godot.exe",
    [switch]$Debug,
    [switch]$NotesOnly
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

# 1. Version
$proj = Get-Content (Join-Path $root "project.godot") -Raw
if ($proj -notmatch '(?m)^config/version="([^"]+)"') {
    throw "project.godot has no application/config/version. Set it (Project Settings > Application > Config > Version)."
}
$version = $Matches[1]

# 2. Patch notes for this version
$notesPath = Join-Path $root "data\patch_notes.json"
$data = Get-Content $notesPath -Raw -Encoding UTF8 | ConvertFrom-Json
$entry = $data.versions | Where-Object { $_.version -eq $version } | Select-Object -First 1
if ($null -eq $entry) {
    throw "data/patch_notes.json has no entry for $version. Add one (the changes since the last export) before exporting."
}
$lines = @($entry.notes.en)
if ($lines.Count -eq 0) {
    throw "The $version entry in data/patch_notes.json has no English notes."
}

# 3. The patch notes file
$outDir = Join-Path $root "build\windows"
New-Item -ItemType Directory -Force $outDir | Out-Null
$name = "MRL-Survivors v$version"
$txt = @("MRL-Survivors v$version ($($entry.date))", "", "Changes since the last build:") + ($lines | ForEach-Object { "- $_" })
$notesOut = Join-Path $outDir "$name patch notes.txt"
[IO.File]::WriteAllText($notesOut, ($txt -join "`r`n") + "`r`n", (New-Object Text.UTF8Encoding $false))
Write-Output "Patch notes: $notesOut"
if ($NotesOnly) { return }

# 4. Export
$exe = Join-Path $outDir "$name.exe"
$mode = if ($Debug) { "--export-debug" } else { "--export-release" }
$gargs = @("--headless", "--path", "`"$root`"", $mode, "`"Windows Desktop`"", "`"$exe`"")
$p = Start-Process -FilePath $Godot -ArgumentList $gargs -NoNewWindow -PassThru -Wait
if ($p.ExitCode -ne 0 -or -not (Test-Path $exe)) {
    throw "Godot export failed (exit $($p.ExitCode))."
}
$mb = [math]::Round((Get-Item $exe).Length / 1MB, 1)
Write-Output "Exported: $exe ($mb MB)"
