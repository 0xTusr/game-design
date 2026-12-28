"""Colours and stuffs that several things share."""
from studio import *

MINT, MINT_DEEP, ICE, CREAM, CORAL, NAVY, YELLOW, PLUM, SKY, INK, WHITE, LIME = "#7fd8c4", "#4fae9d", "#cfeaf5", "#fff1dc", "#ff6f61", "#2f3a78", "#f7c548", "#6d4ab5", "#5cc3ea", "#2a2440", "#f7f3ea", "#b7e04a"


def brass(): return Stuff("#eab044", .32, METAL, second="#c98524", blotch=.35, spread=.22, edge=.45, dirt=.5, near=.03, bump=[("brushed", .02, .0006)], vary=.12)
def paint(color, second=None, rough=.52): return Stuff(color, rough, PLAIN, second=second, blotch=.22, spread=.8, edge=.42, dirt=.60, near=.055, bump=[("grain", .10, .0035), ("noise", .30, .004)], vary=.09)
def cloth(color, second=None, paint=None, rough=.88): return Stuff(color, rough, CLOTH, second=second, blotch=.28, spread=.35, edge=.12, dirt=.60, near=.06, bump=[("noise", .16, .008)], vary=.05, paint=paint)
def oak(): return Stuff("#c98a55", .55, PLAIN, second="#9c6238", blotch=.75, spread=.4, edge=.35, dirt=.6, near=.05, bump=[("grain_u", .07, .006)], vary=.13)


def lengthwise(tools, col):
    """Paint: the dark lines of wood along u."""
    return tools["mix"](tools["math"]("MULTIPLY", tools["math"]("SUBTRACT", tools["noisy"](.06, 4.0, tools["meter"], (.05, 1.0), .5), .45, clamp=True), 2.2, clamp=True), col, rgb("#8a5230"))


def upright(tools, col):
    return tools["mix"](tools["math"]("MULTIPLY", tools["math"]("SUBTRACT", tools["noisy"](.06, 4.0, tools["meter"], (1.0, .05), .5), .45, clamp=True), 2.2, clamp=True), col, rgb("#8a5230"))


def bands(color, wide, part=.5, along=1, shift=0.0):
    """Paint: stripes across a piece of clothing, `wide` metres from one to the next."""
    def go(t, col):
        sep = t["N"]("ShaderNodeSeparateXYZ"); t["L"](t["meter"], sep.inputs[0])
        w = t["math"]("FRACT", t["math"]("ADD", t["math"]("DIVIDE", sep.outputs[along], wide), shift))
        on = t["math"]("LESS_THAN", w, part)
        return t["mix"](on, col, rgb(color))
    return go
