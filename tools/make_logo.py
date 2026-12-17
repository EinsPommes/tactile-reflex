#!/usr/bin/env python3
"""Erzeugt das Silizium-Logo 'ARTEX / INNOVATE3D-LABS' als GDS + LEF (SKY130, met4).
Jedes Pixel ist ein Quadrat auf met4 (GDS 71/20). Aufruf: python3 tools/make_logo.py"""
import gdstk

NAME = "artex_logo"
LAYER, DT = 71, 20          # met4 drawing (SKY130)
PR_LAYER, PR_DT = 235, 4    # prBoundary

F = {  # 5x7 Pixelfont
 'A':["01110","10001","10001","11111","10001","10001","10001"],
 'R':["11110","10001","10001","11110","10100","10010","10001"],
 'T':["11111","00100","00100","00100","00100","00100","00100"],
 'E':["11111","10000","10000","11110","10000","10000","11111"],
 'X':["10001","10001","01010","00100","01010","10001","10001"],
 'I':["01110","00100","00100","00100","00100","00100","01110"],
 'N':["10001","11001","10101","10101","10011","10001","10001"],
 'O':["01110","10001","10001","10001","10001","10001","01110"],
 'V':["10001","10001","10001","10001","10001","01010","00100"],
 '3':["11110","00001","00001","01110","00001","00001","11110"],
 'D':["11110","10001","10001","10001","10001","10001","11110"],
 '-':["00000","00000","00000","11111","00000","00000","00000"],
 'L':["10000","10000","10000","10000","10000","10000","11111"],
 'B':["11110","10001","10001","11110","10001","10001","11110"],
 'S':["01111","10000","10000","01110","00001","00001","11110"],
 ' ':["00000"]*7,
}

def text_rects(text, pitch, size, x0, y0):
    """Pixel-Quadrate; y0 = Unterkante der Zeile."""
    rects = []
    for ci, ch in enumerate(text):
        g = F[ch]
        for r in range(7):
            for c in range(5):
                if g[r][c] == '1':
                    x = x0 + (ci*6 + c) * pitch
                    y = y0 + (6 - r) * pitch
                    rects.append((x, y, x+size, y+size))
    return rects

W = 130.0
M = 3.0   # Rand
p1, s1 = 2.2, 1.9           # grosse Zeile
p2, s2 = 1.4, 1.1           # kleine Zeile
h1 = 7*p1; h2 = 7*p2
H = round(M + h2 + 5 + h1 + M, 2)

w1 = len("ARTEX")*6*p1 - p1 + s1
w2 = len("INNOVATE3D-LABS")*6*p2 - p2 + s2
rects = text_rects("INNOVATE3D-LABS", p2, s2, (W-w2)/2, M)
rects += text_rects("ARTEX", p1, s1, (W-w1)/2, M + h2 + 5)

lib = gdstk.Library(unit=1e-6, precision=1e-9)
cell = lib.new_cell(NAME)
cell.add(gdstk.rectangle((0, 0), (W, H), layer=PR_LAYER, datatype=PR_DT))
for x0, y0, x1, y1 in rects:
    cell.add(gdstk.rectangle((x0, y0), (x1, y1), layer=LAYER, datatype=DT))
lib.write_gds(f"macros/{NAME}.gds")

lef = f"""VERSION 5.7 ;
NAMESCASESENSITIVE ON ;
DIVIDERCHAR "/" ;
BUSBITCHARS "[]" ;
UNITS
  DATABASE MICRONS 1000 ;
END UNITS

MACRO {NAME}
  CLASS BLOCK ;
  FOREIGN {NAME} 0 0 ;
  ORIGIN 0 0 ;
  SIZE {W:.3f} BY {H:.3f} ;
  SYMMETRY X Y ;
  OBS
    LAYER met4 ;
      RECT 0 0 {W:.3f} {H:.3f} ;
  END
END {NAME}

END LIBRARY
"""
open(f"macros/{NAME}.lef", "w").write(lef)
print(f"{NAME}: {W} x {H} um, {len(rects)} Pixel")
