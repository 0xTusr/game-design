"""The plain white signs for buttons and stands: game/assets/icons/ui/<name>.svg. One shape, thick and round, readable at 24 pixels.
Run: python tools/icons/signs.py, then `godot --headless --path game --import`."""
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "game/assets/icons/ui"
LINE = 'fill="none" stroke="#fff" stroke-width="13" stroke-linecap="round" stroke-linejoin="round"'
FULL = 'fill="#fff" stroke="#fff" stroke-width="6" stroke-linejoin="round"'


def line(*paths, wide=13): return "".join(f'<path d="{p}" {LINE.replace("13", str(wide), 1)}/>' for p in paths)
def full(*paths): return "".join(f'<path d="{p}" {FULL}/>' for p in paths)
def dot(x, y, r): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="#fff"/>'


SIGNS = {
    # what the alien does
    "jump": line("M64 92V28", "M36 54L64 26L92 54", "M34 108H94"),
    "lunge": line("M22 64H100", "M74 34L104 64L74 94", "M14 40H46", "M14 88H46", wide=12),
    "shove": full("M22 50h12v44h-12z", "M42 46q0-10 10-10h40q14 0 14 12v34q0 16-16 16H56q-14 0-14-12z") + '<path d="M66 40v26M84 40v26M48 66h54" stroke="#0005" stroke-width="5" fill="none"/>',
    "grab": full("M44 108C30 92 22 78 20 66q0-9 8-9q5 0 11 9l5 6V34q0-8 7-8t7 8v24V26q0-8 7-8t7 8v32V32q0-8 7-8t7 8v30V44q0-7 7-7t7 7v34q0 18-14 30z"),
    "block": full("M64 14L104 28V62Q104 94 64 114Q24 94 24 62V28Z") + '<path d="M64 30V96Q40 82 40 60V38Z" fill="#0004"/>',
    "throw": line("M26 100Q40 40 92 40", "M72 20L94 40L72 62") + dot(30, 96, 16),
    "shoot": line("M64 12V34M64 94V116M12 64H34M94 64H116", "M64 34A30 30 0 1 1 63.9 34", wide=11) + dot(64, 64, 9),
    "use": line("M30 66L54 90L100 38", wide=16),
    "down": line("M64 20V92", "M36 66L64 94L92 66", "M34 110H94"),
    "pause": line("M46 34V94", "M82 34V94", wide=18),
    # what the stands offer
    "shuffle": line("M16 38H36Q50 38 64 64T92 90H108", "M94 74L110 90L94 106", "M16 90H36Q46 90 54 78", "M74 50Q82 38 92 38H108", "M94 22L110 38L94 54", wide=12),
    "cards": full("M18 26h40v32H18z", "M70 26h40v32H70z", "M18 70h40v32H18z", "M70 70h40v32H70z"),
    "plus": line("M64 26V102", "M26 64H102", wide=20),
    "minus": line("M26 64H102", wide=20),
    "level": full("M20 78h20v28H20z", "M54 52h20v54H54z", "M88 24h20v82H88z"),
    "gear": line("M64 44A20 20 0 1 1 63.9 44", "M64 14V28M64 100V114M14 64H28M100 64H114M29 29L39 39M89 89L99 99M99 29L89 39M39 89L29 99", wide=17),
    "call": full("M20 52h20L82 26V98L40 74H20z", "M34 76h18l6 28H44z") + line("M98 48Q106 62 98 78", wide=11),
    "look": line("M64 44V36Q80 34 78 22Q74 12 62 14Q54 16 52 24", "M64 46L112 84Q118 94 106 96H22Q10 94 16 84Z", wide=12),
    "trophy": full("M40 18h48v28q0 26-24 26T40 46z", "M58 72h12v18H58z", "M42 92h44v14H42z") + line("M38 28H22Q22 54 42 56", "M90 28h16Q106 54 86 56", wide=9),
    "test": line("M50 18H78", "M56 20V52L28 98Q24 110 38 110H90Q104 110 100 98L72 52V20", wide=11) + full("M42 86h44l8 16H34z"),
    "board": line("M22 96V58Q22 30 50 30H64", "M64 30H78Q106 30 106 58V96", wide=11) + dot(22, 100, 15) + dot(64, 30, 15) + dot(106, 100, 15),
    "back": line("M100 64H30", "M58 32L26 64L58 96", wide=16),
    "home": line("M20 62L64 24L108 62", "M34 58V104H94V58", wide=13),
}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, body in SIGNS.items():
        (OUT / f"{name}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">{body}</svg>\n', encoding="utf-8")
    print(len(SIGNS), "signs")
