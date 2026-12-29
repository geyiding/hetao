"""Build OFL subsets. Arguments are paths to Ma Shan Zheng Regular and Noto Serif SC variable."""
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools import subset
from fontTools.varLib.instancer import instantiateVariableFont
import sys
text="".join(f.read_text(encoding="utf-8") for f in Path("scripts").rglob("*.lua"))
text+="0123456789.,-/+!?%¥×  · 甲乙丙丁"
for path,name in zip(sys.argv[1:],("Brush","Serif")):
    f=TTFont(path)
    sub=subset.Subsetter()
    sub.populate(text=text)
    sub.subset(f)
    if "fvar" in f: f=instantiateVariableFont(f,{"wght":680})
    f.save("assets/Fonts/Market"+name+".ttf")