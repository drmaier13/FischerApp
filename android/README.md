# Fischerprüfung Bayern – Android

Die Android-App ist eine kostenlose Verbrauchs-App für Google Play. Sie lädt
die bestehende PrüfungsApp unter `https://angelschule.bayern/app/` und
kennzeichnet sich mit dem User-Agent `FischerKlarAndroid/1.0`.

Die Web-App blendet für diesen User-Agent den Kaufvorgang aus. Nutzer können
ihren Jahreszugang außerhalb der App über die Website erwerben und anschließend
in der App mit „Zugang erneut prüfen“ synchronisieren.

## Technische Eckdaten

- Paketname: `de.angelschule.bayern.fischerpruefung`
- Mindestversion: Android 8.0 (API 26)
- Zielversion: Android 16 (API 36)
- App-Version: 1.0.1 (Version Code 2)
- Berechtigungen: Internet und Netzwerkstatus
- Keine Werbung, Ortung, Kamera, Mikrofon oder Gerätekontakte

Vor dem ersten Play-Upload muss ein privater Upload-Schlüssel erzeugt und die
Release-Signierung lokal eingerichtet werden. Schlüssel und Passwörter dürfen
nicht in das Repository aufgenommen werden.
