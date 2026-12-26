"""Does Windows call our program by its name? Usage: python check_name.py PartyInvaders.exe
Without this Windows shows "Godot Engine" when it asks about the network."""
import sys

with open(sys.argv[1], "rb") as program:
    ours = "FileDescription\0".encode("utf-16-le") in (start := program.read(120_000_000)) and "Party Invaders".encode("utf-16-le") in start
print("ok: Windows calls it Party Invaders" if ours else "FAIL: the program does not carry our name (export_presets.cfg, application/modify_resources)")
sys.exit(0 if ours else 1)
