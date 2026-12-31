"""Arma Vein Sans: dos pesos de Google Sans Flex con las puntas redondeadas.

    pip install fonttools
    python scripts/fonts.py GoogleSansFlex.ttf

El original está en https://github.com/google/fonts/tree/main/ofl/googlesansflex (OFL 1.1).
"""
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

OUT = Path(__file__).parent.parent / "assets" / "fonts"
WEIGHTS = {"Regular": 500, "Medium": 620}
RANGES = [(0x20, 0x250), (0x370, 0x530), (0x2000, 0x2070), (0x20A0, 0x20C0), (0x2100, 0x2270), (0x2300, 0x2400), (0x25CF, 0x25D0)]


def rename(font, style):
    """Un nombre propio: la marca Google no puede ir en una versión modificada."""
    names = font["name"]
    names.names = [n for n in names.names if n.nameID in (0, 5, 13, 14)]
    values = {1: "Vein Sans" if style == "Regular" else f"Vein Sans {style}", 2: "Regular", 3: f"VeinSans-{style}",
              4: f"Vein Sans {style}", 6: f"VeinSans-{style}", 16: "Vein Sans", 17: style}
    for key, value in values.items():
        names.setName(value, key, 3, 1, 0x409)


for style, weight in WEIGHTS.items():
    axes = {"opsz": 16, "wdth": 100, "wght": weight, "ROND": 100, "slnt": 0}
    font = instantiateVariableFont(TTFont(sys.argv[1]), axes)
    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    cut = subset.Subsetter(options)
    cut.populate(unicodes=[c for a, b in RANGES for c in range(a, b)])
    cut.subset(font)
    rename(font, style)
    font["OS/2"].usWeightClass = round(weight, -2)
    font.save(OUT / f"VeinSans-{style}.ttf")
