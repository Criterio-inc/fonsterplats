# Fönsterplats

Lägger fönstren på Macen i delar som passar ihop, med kortkommandon. Varje skärm
har sin egen layout, och appen ligger i menyraden.

| Tangent | Gör |
|---|---|
| ⌃⌥1, 2, 3 | Lägger det aktiva fönstret i del 1, 2 eller 3 på skärmen där det ligger |
| ⌃⌥4, ⌃⌥5 | Över del 1 och 2, eller del 2 och 3 |
| ⌃⌥A | Ordnar de främsta fönstren på alla skärmar. Det främsta får den stora delen |
| ⌃⌥L | Byter layout på skärmen med det aktiva fönstret |
| ⌃⌥← → | Flyttar fönstret till skärmen bredvid |
| ⌃⌥↑ ↓ | Gör den stora delen större eller mindre, 5 procent i taget |

Layouter: Bred mitt, Tre lika, Stor vänster, Stor höger, Tre rader, Två delar.
Skärmar som är minst dubbelt så breda som höga börjar med Bred mitt, andra med
Två delar. I layouter utan tre spalter eller rader ger ⌃⌥4 och ⌃⌥5 två
tredjedelar av bredden från vänster eller höger.

Vissa fönster går inte att göra hur smala som helst. Då får de den bredd de behöver,
och fönstret bredvid blir så mycket smalare.

Fönster som Fönsterplats har lagt på plats följer med när layouten eller bredden
ändras. Flyttar man ett fönster själv släpper Fönsterplats det.

Appen behöver behörighet att styra andra appar, annars kan den inte flytta deras
fönster. Från macOS 27.3 ger du den under Systeminställningar > Integritet och
säkerhet > Förbigå skydd för system och appar: klicka på +, välj Fönsterplats och
sedan Förbigå systemskydd för alla appar, eller Välj appar för några utvalda. I äldre
macOS heter det Hjälpmedel. Behörigheten är bred och macOS har ingen mindre som räcker
för alla appar. Appen använder den bara till att läsa var fönstren ligger och flytta
dem, och den gör inga nätanrop.

## Bygga

```bash
scripts/bygg.sh               # bygg och signera med Developer ID
scripts/bygg.sh --installera  # dessutom installera i /Applications och starta
scripts/release.sh            # notariserad skivavbild på skrivbordet
cd Karna && swift test        # layouterna och skärmgeometrin
```

`Fonsterplats --prov-fonster` öppnar ett eget fönster och lägger det i alla delar på
alla skärmar. `Fonsterplats --prov-bild <mapp>` ritar skyltarna till bilder.

`Karna/` är logiken utan gränssnitt. `App/Fonster.swift` läser och flyttar
fönster, `App/Ordnare.swift` utför kommandona, `App/Skylt.swift` är rutan som
visar layouten.

## Öppen källkod

Koden får du använda, ändra och dela enligt MIT-licensen i `LICENSE`. Gör du en
egen version, ge den ett eget namn och en egen ikon så att ingen blandar ihop den
med [originalet](https://appar.critero.se/fonsterplats/).

För att bygga själv behöver du Xcode och
[XcodeGen](https://github.com/yonaskolb/XcodeGen), och för en signerad app ett eget
Developer ID. Signeringen och notariseringen i `scripts/` är skrivna för vårt eget
certifikat och behöver bytas mot ditt.

Hittar du ett fel kan du öppna ett ärende här eller mejla
kontakt@criteroconsulting.se.
