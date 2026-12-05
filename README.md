# Fokus

Instagram och YouTube utan Reels, Shorts och flöden, i en egen iPhone-app.

## Ladda ner

Hämta **Fokus.ipa** under [Releases → latest](../../releases/latest). GitHub bygger appen automatiskt varje gång koden ändras.

## Installera på iPhone med AltStore (EU)

1. Installera **AltStore PAL** från altstore.io i Safari.
2. Installera **AltStore Classic** från AltStore PAL och logga in med ditt Apple-ID.
3. Ladda ner `Fokus.ipa` på telefonen. Öppna AltStore Classic → **My Apps** → **+** och välj filen.
4. Med ett gratis Apple-ID måste appen förnyas var 7:e dag. Det gör du under **My Apps** → tryck på dagräknaren.

## Bygga själv

Byggs med GitHub Actions på macOS med [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`project.yml`). Lokalt på en Mac:

```sh
brew install xcodegen
xcodegen generate
open Fokus.xcodeproj
```

Filtren finns i `filter.js`. Kör `./make.sh` efter ändringar för att uppdatera `Fokus/FilterScript.swift`.
`fokus.user.js` är samma filter som Safari-skript för appen Userscripts.
