"""Run after changing any in-game string. Pass an LXGW WenKai Regular TTF."""
import sys
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont

game = Path(__file__).resolve().parents[1] / "unruly_words"
text = "".join(p.read_text(encoding="utf-8") for p in (game / "scripts").glob("*.gd"))
font = TTFont(sys.argv[1])
opts = subset.Options()
opts.name_IDs = ["*"]
sub = subset.Subsetter(options=opts)
chars = set(range(32, 127)) | {ord(c) for c in text if ord(c) > 127}
missing = chars - font.getBestCmap().keys()
if missing:
    print("Outside font:", "".join(chr(cp) for cp in sorted(missing)))
sub.populate(unicodes=chars)
sub.subset(font)
family = "Paper Desk"
names = {1:family, 2:"Regular", 3:"PaperDesk-Regular", 4:family, 6:"PaperDesk-Regular", 16:family, 17:"Regular"}
for record in font["name"].names:
    if record.nameID in names:
        record.string = names[record.nameID].encode(record.getEncoding())
font.save(game / "assets/fonts/PaperDesk.ttf")
