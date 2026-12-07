# 3D-Anatomie-Modell erzeugen

Quelle: **BodyParts3D**, © 2008 Life Science Integrated Database Center (DBCLS),
Lizenz **CC BY-SA 2.1 Japan**. Die STL-Dateien liegen gespiegelt in
`github.com/Kevin-Mattheus-Moerman/BodyParts3D` (`assets/BodyParts3D_data/stl`, Teilenamen in `parts_list_e.txt`).
Das erzeugte `Anatomy.dat` ist ein abgeleitetes Werk und steht ebenfalls unter CC BY-SA 2.1 JP
(Quellenangabe in der App: Profil → Quellen und im Vollbild-Körper).

```bash
pip install trimesh fast-simplification scipy numpy pillow
B=https://raw.githubusercontent.com/Kevin-Mattheus-Moerman/BodyParts3D/HEAD/assets/BodyParts3D_data
mkdir -p work/stl && curl -sfL "$B/parts_list_e.txt" -o work/parts_list_e.txt
# Namen-Tabelle (id<TAB>Name) für alle vorhandenen STL-Dateien anlegen und die gewünschten Teile laden:
#   python3 classify.py work/stlnames.tsv   (zeigt die Zuordnung zu den 17 Regionen)
python3 build.py work/stl work/stlnames.tsv ../../GymTracker/GymTracker/Resources/Anatomy.dat
python3 preview.py ../../GymTracker/GymTracker/Resources/Anatomy.dat vorschau.png chest,lats,quads
```

- `classify.py` ordnet jedes Teil einer Muskelregion der App (`Muscle`-rawValues), `muscle` (übrige Muskeln),
  `bone`, `skin` oder gar nicht (Organe, Gefäße, Gehirn …) zu.
- `build.py` lässt verdeckte Tiefenmuskeln weg, vereinfacht nach Oberfläche (~130 000 Dreiecke),
  dreht in SceneKit-Achsen (Meter, y oben, +z vorne) und schreibt das Binärformat (siehe `Support/AnatomyModel.swift`).
