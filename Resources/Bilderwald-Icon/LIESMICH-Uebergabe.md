# Bilderwald – App-Icon, Reinzeichnung

Stand: 19.12.2026 · Motiv: Waldkauz auf einem Eichenast, Blick durch ein Guckloch in den abendlichen Wald.

## Inhalt

| Ordner | Inhalt | Wofür |
| --- | --- | --- |
| `1-Xcode/AppIcon.appiconset/` | `AppIcon-1024.png` (hell), `AppIcon-Dark-1024.png` (dunkel), `AppIcon-Tinted-1024.png` (getönt, Graustufen), `Contents.json` | Direkt in `Assets.xcassets` kopieren (vorhandenes `AppIcon.appiconset` ersetzen). Einzelgröße 1024 × 1024; Xcode erzeugt alle kleineren Größen selbst. |
| `2-Icon-Composer-Ebenen/` | drei Ebenen als SVG und PNG (1024 × 1024): `1-Hintergrund`, `2-Guckloch-Waldszene`, `3-Kauz-und-Eichenast` | Für ein Liquid-Glass-Icon ab iOS/iPadOS 26: in Icon Composer importieren, Ebenen in dieser Reihenfolge stapeln, als `.icon`-Datei speichern und dem Projekt hinzufügen. |
| `3-Master/` | `Bilderwald-Icon-Master.svg`, `Bilderwald-Icon-Dunkel.svg` | Vektor-Master für spätere Änderungen und Druck. |
| `4-Wortmarke/` | „Bilderwald“ in Rindenbraun, Tannengrün und Hell, als SVG (Pfade) und PNG (400 px hoch, transparent) | Startbildschirm, App Store, Website. Schrift in Pfade umgewandelt, keine Schriftdatei nötig. |
| `5-Vorschau/` | `Vorschau-Groessen.png` | Wie das Icon mit iOS-Maske in 300 bis 29 px aussieht. |

## Technische Angaben

- Format: PNG, sRGB, 1024 × 1024 px, ohne Transparenz (helle und dunkle Variante), ohne abgerundete Ecken – die Maske setzt iOS selbst.
- Kein Text im Icon.
- Die Eichenblätter links und rechts laufen bewusst über den Rand; die iOS-Maske schneidet sie an den Ecken an.
- Die Ebenen in `2-Icon-Composer-Ebenen` haben transparente Bereiche; das ist für Icon Composer so gewollt.

## Farben

| Name | Hex | Verwendung |
| --- | --- | --- |
| Tannengrün dunkel | `#2F4A2A` | Icon-Hintergrund, Vorschlag für den Startbildschirm |
| Moosgrün | `#4E6B3A` | Rand des Gucklochs, Akzentfarbe der App |
| Nachthimmel | `#1E3236` | Himmel im Guckloch |
| Rindenbraun | `#59402B` | Ast, Wortmarke |
| Kauzbraun | `#8A5A3B` | Gefieder |
| Mondgelb | `#E3C27A` | Mond |
| Ocker | `#D9A441` | Schnabel, Krallen |
| Papier | `#FBFAF4` | helle Flächen, Wortmarke hell |

## Schrift

Nunito ExtraBold (800) für Wortmarke und Überschriften – frei unter der SIL Open Font License, auch in Apps nutzbar. Fließtext in der App: Systemschrift (SF Pro) oder Nunito Semibold.

## Startbildschirm (Vorschlag)

In der `Info.plist` unter `UILaunchScreen`: Hintergrundfarbe `#2F4A2A` als Farb-Asset, mittig die Ebene `3-Kauz-und-Eichenast.png` oder die helle Wortmarke. Keine Animation, kein Ladetext.

## Noch offen

- Markenrecherche für „Bilderwald“ (DPMA, EUIPO, Klassen 9 und 41) vor der Veröffentlichung.
