"""Fredoka at its boldest as a file of its own, because Blender does not read variable fonts. Prints how wide the letters are."""
import json, sys
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
font = TTFont(sys.argv[1])
axes = {axis.axisTag: axis.defaultValue for axis in font["fvar"].axes}
font = instantiateVariableFont(font, {**axes, "wght": 700})
font.save(sys.argv[2])
em, names = font["head"].unitsPerEm, font.getBestCmap()
print(json.dumps({c: font["hmtx"][names[ord(c)]][0] / em for c in "ABCDEFGHIJKLMNOPQRSTUVWXYZ"}))
