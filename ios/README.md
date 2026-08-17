# Fischerprüfung Bayern für iPhone

Die iPhone-App verwendet dieselben Lernkonten, Testfragen und synchronisierten
Lernstände wie Website und Android-App. Käufe innerhalb der iPhone-App laufen
ausschließlich über StoreKit/Apple In-App Purchase.

Die App enthält einen eigenen Lade- und Verbindungsfehler-Bildschirm und
übernimmt auch nachträglich von Apple freigegebene Käufe automatisch. Die
Datenschutzmanifest-Datei beschreibt die für Lernkonto, Lernfortschritt und
Jahreszugang verarbeiteten Daten; Tracking findet nicht statt.

## Kennungen

- Bundle-ID: `de.angelschule.bayern.fischerpruefung`
- Team-ID: `24H3NFT82C`
- Produkt-ID: `de.angelschule.bayern.fischerpruefung.jahreszugang365`
- App-Store-Apple-ID: `6800819374`
- Jahreszugang-Apple-ID: `6800820033`
- Produktart: nicht verlängerndes Abonnement, 365 Tage
- Deutscher Apple-Preis: 14,99 €

## Xcode-Projekt

Das vollständige Projekt liegt unter `FischerpruefungBayern.xcodeproj` und kann
direkt mit Xcode oder Xcode Cloud gebaut werden. `project.yml` bleibt zusätzlich
als reproduzierbare Projektdefinition für XcodeGen erhalten.

Für die serverseitige Kaufprüfung benötigt die Supabase-Funktion
`verify-apple-purchase` die Geheimnisse `APPLE_ISSUER_ID`, `APPLE_KEY_ID`,
`APPLE_PRIVATE_KEY` und `APPLE_BUNDLE_ID`.
