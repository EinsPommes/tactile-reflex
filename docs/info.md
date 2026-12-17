## How it works

Artex von Innovate3D-Labs ist ein kleiner Tast-Reflex-Chip. Er ist ein kleiner "Rueckenmark"-Chip fuer Roboter-Greifer. Er bekommt die
Druckwerte von 4 Tastsensoren (je 8 Bit) per SPI und bildet pro Sample die Differenz zum
vorherigen Wert. Die Summe der Betraege ist die Vibrationsenergie. Beim Rutschen eines
Objekts steigt sie an. Ist Kontakt vorhanden (Summe der Kraefte >= Kontakt-Schwelle) und
die Energie >= Rutsch-Schwelle, setzt der Chip `slip_reflex` fuer 16 Samples. Der Hauptrechner
muss dafuer nicht eingreifen. Der Kraftsprung beim Beginn eines Kontakts wird ignoriert.

Latenz: 3 Takte nach dem Sample.

SPI Mode 0, SCK maximal clk/4. Frame mit 40 Bit, MSB zuerst, CS_N low waehrend des Frames:

- Bits 39..32: Befehl (0x01 Sample, 0x02 Rutsch-Schwelle, 0x03 Kontakt-Schwelle)
- Bits 31..0: bei Sample {Taxel3, Taxel2, Taxel1, Taxel0}, sonst Schwelle in Bits 11..0

Standard-Schwellen: Rutschen 40, Kontakt 100. Ein Frame mit falscher Laenge setzt `frame_error`.

## How to test

1. Reset aktivieren, dann Schwellen mit Befehl 0x02 und 0x03 setzen (optional).
2. Samples mit Befehl 0x01 senden. Bei stabilem Griff (z. B. 60, 62, 61, 60) geht `contact` auf 1.
3. Ein Sample mit grossen Spruengen (z. B. 90, 35, 85, 40) setzt `slip_reflex`.

## External hardware

Mikrocontroller (z. B. ESP32) als SPI-Master, der die Tastsensor-Werte liefert.
