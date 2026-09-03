# Entwurf für „Datensicherheit“ in Google Play

Dieser Entwurf muss vor dem Absenden mit der dann veröffentlichten
Datenschutzerklärung und der tatsächlichen Supabase-/Stripe-Konfiguration
abgeglichen werden.

## Grundangaben

- Die App erhebt Daten: ja
- Daten werden verschlüsselt übertragen: ja (HTTPS/TLS)
- Nutzer können die Löschung ihres Kontos beantragen: ja
- Externe Löschseite: https://angelschule.bayern/app/konto-loeschen/
- Werbung oder Werbe-SDKs: nein
- Standort, Kontakte, Kamera, Mikrofon oder Werbe-ID: nein

## Erhobene Daten

### Personenbezogene Daten

- Name
  - Zweck: Kontoverwaltung und App-Funktion
  - erforderlich für das Lernkonto
- E-Mail-Adresse
  - Zweck: Kontoverwaltung, Anmeldung und Wiederherstellung
  - erforderlich für das Lernkonto
- Nutzer-ID
  - Zweck: Kontoverwaltung, Synchronisierung und App-Funktion
  - erforderlich

### App-Aktivitäten

- App-Interaktionen und sonstige Nutzeraktivitäten
  - beantwortete Fragen
  - richtige und falsche Antworten
  - Lernfortschritt, Merkliste und Lernserie
  - Ergebnisse und Dauer von Prüfungssimulationen
  - Zweck: App-Funktion und Personalisierung des Lernfortschritts

### Finanzinformationen

- Kaufhistorie beziehungsweise Zugangsstatus
  - die Android-App verarbeitet keine Kartendaten und führt keine Zahlung aus
  - das Lernkonto erhält lediglich Zugangsart und Ablaufdatum eines außerhalb
    der App über Stripe erworbenen Zugangs
  - Zweck: App-Funktion und Kontoverwaltung

### Technische Daten

- IP-Adresse, Browser-/Geräteinformationen und technische Protokolldaten können
  durch Hosting- und Authentifizierungsdienste verarbeitet werden
  - Zweck: App-Funktion, Sicherheit und Fehlerbehebung

## Weitergabe

Die Verarbeitung durch Hosting-, Authentifizierungs- und Zahlungsdienstleister
ist anhand der Google-Definition für Dienstleister zu prüfen. Aktuell werden
Supabase sowie – ausschließlich außerhalb der Android-App – Stripe eingesetzt.

## Löschung

Die App enthält unter „Konto löschen“ einen sichtbaren Weg zur externen
Löschseite. Dort kann die Löschung per E-Mail angefordert werden. Gesetzlich
aufzubewahrende Vertrags- und Zahlungsunterlagen können bis zum Ablauf der
Aufbewahrungsfrist gesperrt gespeichert bleiben.
