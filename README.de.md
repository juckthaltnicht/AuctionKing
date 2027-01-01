<img src="dev/logo-400.png" alt="" width="96" align="right">

# AuctionKing

Ein neues Auktionshaus für World of Warcraft: ein modernes Fenster zum Kaufen, Verkaufen, für Preise, Herstellung und deine Bilanz. Es öffnet sich bei jedem Auktionator von selbst. Vom Entwickler von [GifStrike](https://github.com/juckthaltnicht/GifStrike), [LootLaw](https://github.com/juckthaltnicht/LootLaw) und [XP Atelier](https://github.com/juckthaltnicht/XPAtelier).

![Die Übersicht mit Schnäppchen, Bilanz und steigenden Preisen](docs/overview.png)

**[Neueste Version herunterladen](https://github.com/juckthaltnicht/AuctionKing/releases/latest)** · [English](README.md)

## Was es kann

- **Kaufen:** alle Angebote mit üblichem Preis, Preisverlauf und der Gesamtsumme vor deinem Klick
- **Verkaufen:** mehrere Gegenstände markieren und nacheinander einstellen, mit einem Preisvorschlag für jeden. Bringt der Händler oder das Entzaubern mehr, warnt dich das Add-on.
- **Alarm:** Leg für einen Gegenstand einen Preis fest und du bekommst Bescheid, sobald er so viel oder weniger kostet. Der Alarm kann auch nach Angeboten weit unter dem üblichen Preis suchen.
- **Markt:** Schnäppchen, Gegenstände, die beim Händler oder entzaubert mehr wert sind, steigende und fallende Preise
- **Herstellen:** Kosten, Gewinn und fehlendes Material deiner Rezepte
- **Einkaufslisten und ein Kassenbuch** über alles, was du eingenommen und ausgegeben hast
- **Kategorien** links wie im normalen Auktionshaus
- **Arbeitet mit Mastercraft zusammen:** Hast du dieses Add-on installiert, erscheint seine Merkliste hier mit aktuellen Preisen, und sein Scan startet aus diesem Fenster.
- **Arbeitet mit Forever Leveling BiS zusammen:** Hast du dieses Add-on installiert, zeigt die Seite Verbesserungen Ausrüstung im Angebot, die dich besser macht.
- **Acht Designs** mit eigenen Bildern und Farben
- **Live-Preise:** Spieler mit diesem Add-on im selben Auktionshaus teilen jeden Scan miteinander, egal wo sie gerade sind. Freunde und Gruppen verbinden Spieler auf verschiedenen Servern. Du kannst das auf deine Gilde begrenzen oder abschalten.
- **Die neuesten Preise gewinnen immer:** dein Scan, der Scan eines anderen Spielers oder die stündliche Liste von [Forever AH](https://forever-ah.com). Diese Liste braucht das optionale [Begleitprogramm](#stündliche-preise-überall).
- **Preise in Tooltips**, überall im Spiel
- **Einstellungen** für fast alles, auch für jede Warnung
- **10 Sprachen**: Englisch, Deutsch, Französisch, Spanisch, Italienisch, Portugiesisch, Russisch, Koreanisch, vereinfachtes und traditionelles Chinesisch

| | |
| --- | --- |
| ![Kaufen mit Kategorien links](docs/categories.png) | ![Der Schnäppchen-Alarm](docs/alarm.png) |
| ![Angebote und Preisverlauf](docs/buy.png) | ![Mehrere Gegenstände verkaufen](docs/sell.png) |
| ![Der Markt mit Schnäppchen](docs/market.png) | ![Herstellungskosten und Gewinn](docs/crafting.png) |
| ![Die Seite für Mastercraft](docs/mastercraft.png) | ![Verbesserungen im Angebot](docs/upgrades.png) |

![Alle acht Designs](docs/themes.png)

Die Bilder auf dieser Seite sind gerenderte Vorschauen mit erfundenen Daten, keine Aufnahmen aus dem Spiel.

**Ohne deinen Klick wird nichts gekauft, verkauft oder zurückgeholt.** Das Add-on nutzt nur Funktionen, die das Spiel Add-ons anbietet.

## Installieren

AuctionKing ist für **WoW Forever** gemacht.

1. Lade `AuctionKing-<Version>.zip` auf der Seite **Releases** herunter.
2. Entpacke die Datei nach `World of Warcraft\_forever_\Interface\AddOns`.
3. Schalte andere Auktionshaus-Add-ons aus, sonst öffnen sich mehrere Fenster.
4. Starte das Spiel und sprich einen Auktionator an.

| Befehl | Was er macht |
| --- | --- |
| `/ak` | Öffnet oder schließt das Fenster, auch weit weg vom Auktionator |
| `/ak scan` | Scannt das Auktionshaus |
| `/ak <Gegenstand>` | Sucht nach einem Gegenstand |
| `/ak news` | Zeigt die Neuigkeiten |
| `/ak sync` | Zeigt, wer wie verbunden ist |
| `/ak data` | Zeigt, ob die stündlichen Preise ankommen |

Ein Knopf im Fenster bringt dich jederzeit zurück zum normalen Auktionshaus.

## Stündliche Preise, überall

Add-ons dürfen nicht ins Internet. Ein kleines optionales Programm für Windows holt deshalb einmal pro Stunde die Preise deines Auktionshauses von [Forever AH](https://forever-ah.com) und legt sie so ab, dass AuctionKing sie beim Spielen laden kann, auch weit weg vom Auktionshaus. Es braucht kein Konto und keinen Schlüssel. AuctionKing fragt dich einmal, ob du das möchtest, und zeigt in den Einstellungen, ob es läuft.

1. Logge dich einmal mit AuctionKing ein und wieder aus, damit das Programm dein Auktionshaus kennt.
2. Lade `AuctionKing-Companion-<Version>.zip` aus der [neuesten Version](https://github.com/juckthaltnicht/AuctionKing/releases/latest) herunter und entpacke die Datei an einen beliebigen Ort.
3. Doppelklicke auf `AuctionKing-Companion.cmd`.
4. Nur beim ersten Mal: Beende das Spiel ganz. Sobald im Fenster **Ready** steht, starte es wieder.

![Das Fenster des Begleitprogramms](docs/companion.png)

Das Programm ist auf Englisch. Sein Fenster lässt sich neben der Uhr verstecken. **Start with Windows** (mit Windows starten) ist aus, bis du es einschaltest, und lässt sich an derselben Stelle jederzeit wieder ausschalten. Windows warnt beim ersten Start vielleicht, weil das Programm kostenlos und nicht signiert ist.

Es reicht, wenn ein Spieler es laufen hat: AuctionKing gibt die Preise an alle verbundenen Spieler weiter, solange er online ist. Hat es niemand, kommen die Preise wie bisher aus Scans. Blizzard veröffentlicht etwa einmal pro Stunde eine neue Liste, viel älter sind die Preise also meist nicht.

Das Programm ist ein lesbares Skript: [Fenster](Companion/AuctionKing-Window.ps1) und [Abruf](Companion/AuctionKing-Companion.ps1). Es liest nur von forever-ah.com und sendet nichts über dich oder deine Charaktere. Es schreibt in die Ordner `AuctionKing_Live1` bis `12` neben dem Add-on und merkt sich seine Einstellungen in `%LOCALAPPDATA%\AuctionKing`. Wie du es entfernst, steht in der [Anleitung des Programms](Companion/LIESMICH.txt).

**Quelle der stündlichen Preise:** [Forever AH](https://forever-ah.com), Daten: Blizzard Battle.net API. AuctionKing gehört nicht zu Forever AH.

## Selbst bauen

Das steht in der [englischen README](README.md#build-it-yourself).

## Lizenz

[PolyForm Noncommercial 1.0.0](LICENSE). Kurz gesagt: Du darfst AuctionKing für nicht kommerzielle Zwecke nutzen, verändern und weitergeben und gibst dabei die Lizenz und ihre Zeile „Required Notice“ weiter. Es gilt der Lizenztext, nicht diese Zusammenfassung.

AuctionKing ist ein Fanprojekt. Es gehört nicht zu Blizzard Entertainment und wird nicht von Blizzard unterstützt. World of Warcraft ist eine Marke von Blizzard Entertainment, Inc.
