# Removed weapons (archived)

These 10 weapons were taken out of the game on 2026-11-27. Godot ignores this folder (.gdignore).
To bring one back: move its script to scripts/run/weapons/, add it to WEAPON_SCRIPTS in
scripts/run/player.gd, paste its entry back into WEAPONS in scripts/autoload/game_data.gd,
and paste its icon branch back into scripts/ui/weapon_icon.gd (plus its color in COLORS).

Original starting weapons: wren=bolt, pip=fan, brakka=orbit, vesper=lightning, solenne=nova,
kairo=bolt, mirela=flask, tock=mines, lumi=familiar, grimm=scythe, nyx=lance.

Icon colors: bolt 8fd3ff, fan b6ff9c, orbit ffb067, lightning d8c2ff, nova ffe07a, lance a98bff,
familiar 9ff0ff, mines c9a35a, scythe d0d6e6, flask 7ddc5a.
