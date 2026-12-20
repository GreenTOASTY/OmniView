"""OmniView Companion (Windows). Start: pythonw companion/app.py, or the built OmniViewCompanion.exe.

The window only shows and asks; all work runs elsewhere (tasks.py): the WoW check in a watcher thread
(process snapshot, milliseconds), reading and writing files in a separate work process. Everything is logged
(applog.py), including errors, crashes of the work process and stalls of the window.

Passive and local: it reads copies of the save files and the program names of the Windows process list,
nothing else. The only address it opens is the GitHub issue page, and only on the user's click.
"""
from datetime import date
import locale
import logging
import multiprocessing
import os
from pathlib import Path
import queue
import sys
import time

import applog
import cover

log = logging.getLogger("app")

# Colours of the in-game window (OmniView/UI/Theme.lua)
C = dict(panel="#0f141a", header="#141c21", side="#0b1014", card="#171f24", hover="#1f2930", line="#22363a",
         border="#29575c", accent="#40c7d1", accent_hi="#6bdbe3", accent_dim="#24666e", text="#ebf0f2",
         muted="#94a1ab", disabled="#5c6369", warning="#f2bd4d", danger="#f26b5c", dark="#0a0d0f", track="#253037")
LIMIT = 150_000  # about 262,143 distinct values at ~1.75 per event: WoW stops loading the file (PERFORMANCE.md)

TEXT = {
    "de": dict(
        lang="English", version="Version %s",
        nav_start="Übersicht", nav_exports="Exporte", nav_save="Spieldatei", nav_reports="Fehler & Prüfung",
        nav_storage="Speicher", nav_help="Hilfe",
        use_title="Was wie viel Platz braucht", use_text="Alles, was OmniView und der Companion auf diesem PC belegen.",
        use_measure="Neu messen", use_total="Zusammen %s", use_missing="nicht messbar", use_go="Verwalten",
        use_saves="Spieldatei", use_saves_hint="Einstellungen und neueste Daten. WoW lädt sie bei jedem Start.",
        use_history="Ältere Daten im Spiel", use_history_hint="Ausgelagerte Daten, die OmniView bei Bedarf nachlädt. Entsteht aus dem Archiv.",
        use_combat="Kampflogs von WoW", use_combat_hint="Schreibt das Spiel selbst.",
        use_combatArchive="Gesicherte Kampflogs", use_combatArchive_hint="Gepackte Kopien abgeschlossener Kampflogs.",
        use_archive="Archiv und Sicherungen", use_archive_hint="Alle je ausgelagerten Daten und frühere Stände der Spieldatei.",
        use_exports="Exporte", use_exports_hint="Deine Dateien für KI und Auswertung. Du kannst sie jederzeit löschen.",
        use_cache="Zwischenspeicher", use_cache_hint="Macht Exporte schneller. Wird bei Bedarf neu angelegt.",
        use_other="Berichte und Programm", use_other_hint="Protokolle, Selbstprüfungen und der Companion selbst.",
        use_clear="Leeren", use_clear_ask="Zwischenspeicher leeren?\n\nEs gehen keine Daten verloren. Der nächste Export dauert einmal länger.",
        use_cleared="Zwischenspeicher geleert: %s frei.",
        busy_storage_overview="Messe den Speicherplatz …", busy_clear_cache="Leere den Zwischenspeicher …",
        rem_title="Alte Daten löschen",
        rem_text="Schafft Platz, ohne dass andere Daten leiden. Du siehst vorher genau, was wegfällt. Danach liegt noch 30 Tage eine Sicherheitskopie bereit.",
        rem_older="Was älter ist als:", rem_0="Alles Ausgelagerte", rem_30="30 Tage", rem_90="90 Tage", rem_180="180 Tage", rem_365="1 Jahr",
        rem_show="Zeigen, was wegfällt …", rem_window="Alte Daten löschen: Auswahl", rem_choose="Alles vor dem %s. Wähle aus, was gelöscht werden soll.",
        rem_keep="Die neuesten Daten in der Spieldatei bleiben immer. Dein Gold, deine Beute, Quests, Kämpfe und Spielzeit bleiben ebenfalls. Exporte, die du schon erstellt hast, ändern sich nicht.",
        rem_rows="%s Einträge, %s", rem_files="%s Dateien, %s", rem_linked="%s weitere bleiben, weil andere Daten auf sie zeigen.", rem_newer="%s weitere liegen noch in der Spieldatei und bleiben vorerst.",
        rem_raw="Rohe Spielereignisse und Abfragen", rem_raw_hint="Danach fehlen: spätere Auswertungen aus Rohdaten für diese Zeit. Fertige Auswertungen bleiben.",
        rem_movement="Laufwege und Positionen", rem_movement_hint="Danach fehlen: Laufwege, Wege auf Karten und zurückgelegte Strecken dieser Zeit.",
        rem_chat="Chat und Systemmeldungen", rem_chat_hint="Danach fehlen: Chatverlauf und Meldungen dieser Zeit.",
        rem_players="Andere Spieler", rem_players_hint="Danach fehlen: Mitspieler, ihre Ausrüstung und Begegnungen dieser Zeit.",
        rem_collection="Erfolge, Statistiken und Sammlungen", rem_collection_hint="Danach fehlen: frühere Stände. Was du besitzt, wird im Spiel neu erfasst.",
        rem_addons="Daten anderer Add-ons und Preise", rem_addons_hint="Danach fehlen: frühere Auktionspreise und Angaben anderer Add-ons.",
        rem_combatlog="Kampflogs", rem_combatlog_hint="Danach fehlen: genauer Schaden, Heilung und Tode aus den Kampflogs dieser Zeit, auch die Dateien im Spielordner.",
        rem_none="Für diesen Zeitraum gibt es nichts zu löschen. Neuere Daten liegen noch in der Spieldatei und lassen sich erst später löschen.",
        rem_start="Ausgewähltes löschen",
        rem_ask="Das wird gelöscht:\n\n%s\n\nBis zum %s kannst du es hier rückgängig machen. Danach wird es endgültig entfernt, auch aus älteren Sicherungen der Spieldatei. Erst dann wird der Platz frei.\n\nJetzt löschen?",
        rem_done="Gelöscht. Sicherheitskopie bis %s.", rem_nothing="Es war nichts mehr zu löschen.",
        rem_copies="Sicherheitskopien", rem_copy="Gelöscht am %s: %s. Endgültig weg ab %s.",
        rem_undo="Rückgängig", rem_undo_tip="Es lässt sich immer nur die jüngste Löschung zurücknehmen.", rem_undone="Die gelöschten Daten sind wieder da.",
        rem_end="Jetzt endgültig löschen",
        rem_end_ask="Sicherheitskopie vom %s endgültig löschen?\n\nDie Daten lassen sich danach nicht wiederherstellen. Ältere Sicherungen der Spieldatei, die sie noch enthalten, werden mit entfernt. Der neueste Stand bleibt.",
        rem_ended="Endgültig gelöscht: %s frei.", rem_wow="Schließe zuerst WoW. Dann geht es weiter.",
        busy_removal_preview="Prüfe, was wegfallen würde …", busy_remove_data="Lösche alte Daten und prüfe das Archiv …",
        busy_undo_removal="Hole die gelöschten Daten zurück …", busy_purge_removed="Entferne die Sicherheitskopie …",
        mrg_title="Journale zusammenführen",
        mrg_text="Hast du eine Zeit lang ohne den Companion gespielt, neu angefangen oder Daten beiseitegelegt, gibt es mehrere Journale. Hier werden sie zu einem einzigen zusammengeführt, nach Zeit geordnet. Nichts geht verloren.",
        mrg_find="Nach Journalen suchen", mrg_folder="Ordner wählen …",
        mrg_none="Keine weiteren Journale gefunden. Wähle einen Ordner mit einer Sicherung oder einem alten Spielordner.",
        mrg_found="Gefunden: %s Journal(e) mit zusammen %s Einträgen. Dein jetziges Journal hat %s Einträge.",
        mrg_one="• %s Einträge, aus %s", mrg_pages="Seiten, Bausteine und Einstellungen:",
        mrg_new_only="Nur den neuen Stand behalten", mrg_old_too="Alte Seiten und Bausteine zusätzlich übernehmen (mit „(alt)“ im Namen)",
        mrg_start="Zusammenführen",
        mrg_ask="Die Journale werden zu einem zusammengeführt (%s Einträge).\n\nVorher werden alle OmniView-Spieldateien gesichert; du kannst es hier rückgängig machen. WoW muss geschlossen bleiben, bis es fertig ist. Das dauert bei großen Journalen einige Minuten.",
        mrg_done="Zusammengeführt: %s Einträge aus %s Journalen, %s Figuren.", mrg_undo="Zusammenführung rückgängig",
        mrg_undone="Der Stand vor der Zusammenführung ist wieder da.",
        busy_merge_find="Suche Journale …", busy_merge_journals="Führe die Journale zusammen und prüfe jede Zeile …",
        busy_undo_merge="Stelle den Stand vor der Zusammenführung wieder her …",
        split_button="Für KI teilen …", split_choose="Wähle in der Liste einen Export aus.", busy_split_export="Teile den Export und prüfe die Teile …",
        split_title="Export für einen KI-Chat teilen",
        split_text="Große Dateien nehmen KI-Chats oft nicht an. Hier entstehen Teile in einem eigenen Ordner, mit einem kurzen Hinweistext für die KI. Der Export selbst bleibt unverändert.",
        split_start="Teilen", split_chatgpt="ChatGPT", split_claude="Claude", split_gemini="Gemini", split_other="Andere KI",
        split_chatgpt_hint="Nimmt bis 512 MB je Datei, bei Textdateien aber nur rund 2 Millionen Wortteile. Textexporte werden deshalb in Teile zu 5 MB zerlegt.",
        split_claude_hint="Teile zu 28 MB, höchstens 20 Dateien je Chat. Claude muss Dateien mit Code auswerten dürfen (Einstellung im Chat), sonst passt nur ein kurzer Zeitraum.",
        split_gemini_hint="Teile zu 95 MB, höchstens 10 Dateien auf einmal.",
        split_other_hint="Vorsichtige Größe: Text 5 MB, andere Dateien 20 MB. Für Programme ohne Dateiauswertung wähle lieber einen kurzen Zeitraum.",
        split_as_of="Angaben der Anbieter vom 16.12.2026. Sie können sich ändern und hängen vom Tarif ab.",
        split_private="Deine Spieldaten verlassen dabei den PC erst, wenn du die Teile selbst hochlädst. Namen kannst du beim Textexport vorher ersetzen lassen.",
        split_done="%d Teile erstellt und geprüft: %s.", split_fits="%s passt bereits in einem Stück. Es wurde nichts geteilt.",
        split_many="Das sind mehr Dateien, als der Anbieter auf einmal annimmt. Ein kürzerer Zeitraum oder weniger Inhalte helfen.",
        trim_button="Inhalte entfernen …", trim_choose="Wähle in der Liste eine SQLite-Datei aus.",
        busy_export_contents="Lese den Export …", busy_trim_export="Erstelle und prüfe die kleinere Datei …",
        trim_title="Inhalte aus einem Export entfernen",
        trim_text="Wähle aus, was nicht mit soll. Es entsteht eine neue Datei. Der bisherige Export und deine gesammelten Daten bleiben unverändert.",
        trim_start="Neue Datei erstellen", trim_cancel="Abbrechen", trim_rows="%s Einträge",
        trim_done="Neue Datei erstellt: %s (%s statt %s).",
        trim_raw="Rohe Spielereignisse und Abfragen", trim_combatlog="Kampflog", trim_movement="Laufwege und Positionen",
        trim_chat="Chat und Systemmeldungen", trim_players="Andere Spieler (außer Kampflog)",
        trim_collection="Erfolge, Statistiken und Sammlungen", trim_addons="Daten anderer Add-ons und Preise",
        wow_unknown="WoW-Status wird geprüft", wow_running="WoW läuft",
        wow_stopped="WoW ist geschlossen",
        start_title="Übersicht",
        start_intro="OmniView zeichnet im Spiel auf, was passiert. Das Spiel selbst darf aber keine Dateien auf deinem "
                    "PC anlegen. Diesen Teil übernimmt der Companion: Er liest nach dem Spielen eine Kopie der "
                    "OmniView-Daten und erstellt daraus Exporte, Fehlerberichte und ein Archiv. Am Spiel verändert er "
                    "nichts.",
        tile_jobs="Exportwünsche", tile_jobs_sub="aus dem KI-Export im Spiel",
        tile_file="Spieldatei", tile_file_sub="Ereignisse · %s MB", tile_reports="Fehlerberichte",
        tile_reports_sub="aus „Fehler melden“", tile_checks="Selbstprüfung", tile_checks_ok="in Ordnung",
        tile_checks_warn="%d Fehler", tile_checks_warn_sub="nichts zu tun · Rückmeldung hilft", tile_checks_sub="%d Prüfungen im Spiel", tile_checks_none="noch keine", tile_checks_none_sub="kommt nach dem Spielen", waiting="%d warten", none_open="keine",
        reading="wird gelesen …", read_at="Stand %s", refresh="Neu einlesen", unreadable="nicht lesbar",
        install_title="WoW-Installation",
        install_text="Der Companion sucht WoW von selbst. Fehlt deine Installation, wähle den Ordner der Spielversion "
                     "(z. B. …\\World of Warcraft\\_forever_).",
        choose="Ordner wählen …", searching="Suche Installationen …",
        none="Keine WoW-Installation gefunden. Bitte den Ordner wählen.",
        no_addon="In dieser Installation ist OmniView nicht installiert.",
        files_title="OmniView-Spieldateien",
        files_text="Diese Dateien schreibt WoW beim Ausloggen in den Ordner WTF. Die Accountdatei enthält das "
                   "Journal. Der Companion liest immer nur eine Kopie und schreibt nie hinein.",
        col_account="Account", col_character="Charakter", col_size="Größe", account_file="Accountdatei (Journal)",
        auto_title="Nach dem Spielen automatisch erledigen",
        auto_text="Ist der Companion geöffnet (auch minimiert), erledigt er alles von selbst, sobald du WoW beendest: "
                  "wartende Exporte und Fehlerberichte erstellen, die Spieldatei verkleinern, die Selbstprüfung "
                  "zusammenfassen. Du musst dann nichts mehr anklicken.",
        exp_title="Exporte",
        exp_intro="Wähle Format und Zeitraum. Erst der Knopf darunter erstellt die Datei.",
        orders_running="WoW läuft: Was du gerade spielst, kommt erst beim Ausloggen oder nach /reload dazu.",
        res_reload_export="Nach /reload erledigt: %d Export(e) aus dem Spiel geschrieben.",
        res_waiting="%d Exportauftrag/-aufträge aus einem neueren Add-on warten auf ein Companion-Update.",
        upd_companion="Companion %s ist verfügbar.", upd_companion_b="Companion aktualisieren",
        upd_companion_blocked="Companion %s ist verfügbar, liest dein Add-on aber nicht mehr. Aktualisiere zuerst das Add-on.",
        upd_addon="OmniView %s ist verfügbar.", upd_addon_b="Add-on aktualisieren",
        upd_addon_blocked="OmniView %s ist verfügbar, braucht aber einen neueren Companion. Aktualisiere zuerst den Companion.",
        upd_compat_companion="Dein Add-on (%s) ist neuer, als dieser Companion lesen kann. Bitte den Companion aktualisieren.",
        upd_compat_addon="Dein Add-on (%s) ist zu alt für diesen Companion. Bitte das Add-on aktualisieren.",
        upd_dev="Nur das fertige Programm kann sich selbst aktualisieren.",
        upd_restart="Neue Version geprüft. Der Companion schließt sich und startet gleich neu.",
        upd_addon_done="OmniView %s installiert (Sicherung des alten Add-ons liegt bei den Sicherungen).",
        upd_addon_running="OmniView %s installiert. Gib im Spiel /reload ein, damit es wirkt; neue Dateien wirken erst nach einem Neustart von WoW.",
        upd_none="Alles aktuell: Companion und Add-on sind auf dem neuesten Stand.",
        upd_failed="Nach Updates suchen ging nicht: %s",
        upd_title="Nach Updates suchen", upd_text="Beim Start fragt der Companion bei GitHub nach neuen Versionen von Companion und Add-on. Es werden keine Daten von dir gesendet. Installiert wird nur auf deinen Klick.",
        upd_now="Jetzt suchen", upd_button="Nach Updates suchen", upd_idle="Companion %s", upd_busy="Suche nach Updates …", upd_fresh="Companion %s · Alles aktuell (geprüft um %s)",
        upd_offline="Update-Suche fehlgeschlagen. Bist du online?",
        busy_update_companion="Lade und prüfe den neuen Companion …",
        busy_update_addon="Lade, prüfe und installiere das Add-on …",
        pseudo_title="Namen ersetzen (pseudonymisieren)",
        pseudo_text="Spieler- und Charakternamen werden durch Platzhalter wie „Spieler-1“ ersetzt. Empfohlen, wenn "
                    "du die Datei weitergibst oder in einen Online-Dienst lädst.",
        recent_title="Fertige Dateien",
        recent_text="Doppelklick öffnet die Datei. Wähle eine Datei in der Liste, um sie für einen KI-Chat zu teilen. SQLite-Dateien kannst du auch als ZIP packen oder verkleinern.",
        recent_none="Noch keine Exporte.", open_folder="Ordner öffnen", col_file="Datei", col_date="Erstellt",
        save_title="Spieldatei",
        save_intro="OmniView speichert sein Journal in einer Datei im WoW-Ordner. WoW lädt diese Datei bei jedem "
                   "Einloggen und /reload komplett. Je mehr Ereignisse darin stehen, desto länger dauert der "
                   "Ladebildschirm, und ab etwa 150.000 Ereignissen kann WoW sie nicht mehr vollständig laden.",
        gauge_title="Ereignisse in der Spieldatei",
        gauge_legend="Weißer Strich: empfohlen bis %s (im Spiel unter Speicher einstellbar). Balken voll: Grenze "
                     "von WoW, etwa 150.000.",
        gauge_archived="%s ältere Ereignisse liegen bereits im Archiv auf deinem PC.",
        gauge_ok="Alles im grünen Bereich, Verkleinern ist nicht nötig.",
        gauge_over="Mehr als empfohlen: Verkleinern lohnt sich.", gauge_limit="Nahe an der Grenze: bitte verkleinern.",
        relieve_title="Spieldatei verkleinern (archivieren)",
        relieve_text="So funktioniert es: 1. Alle Ereignisse werden in ein Archiv auf deinem PC kopiert und geprüft. "
                     "2. Der Companion legt für das Add-on eine Quittung ab. 3. Beim nächsten Einloggen entfernt "
                     "OmniView nur die Abschnitte aus der Spieldatei, die nachweislich im Archiv liegen. Es geht nichts "
                     "verloren: Exporte und Auswertungen lesen das Archiv mit.",
        relieve_when="Die Automatik erledigt das nach dem Spielen. Verwende den Knopf bei geschlossenem WoW, "
                     "wenn die Automatik ausgeschaltet ist und du jetzt archivieren möchtest.",
        relieve_button="Jetzt verkleinern",
        relieve_blocked="Erst WoW beenden: Die Spieldatei wird beim Ausloggen geschrieben.",
        archive_folder="Archivordner öffnen",
        rep_title="Fehler & Prüfung",
        diagnostic_bundle="Fehlerbericht erstellen",
        diagnostic_intro="Speichert eine Datei mit der Selbstprüfung des Add-ons, vorhandenen Fehlerberichten und "
                         "technischen Angaben aus dem Protokoll. Für eine Rückmeldung brauchst du sie nicht: Dort "
                         "geht der Bericht automatisch mit.",
        diagnostic_saved="Fehlerbericht gespeichert.",
        diagnostic_after_exit="Der Companion wurde unerwartet beendet. Möchtest du einen lokalen Fehlerbericht erstellen?",
        busy_diagnostic_bundle="Erstelle den lokalen Fehlerbericht …",
        diagnostic_queued="Der Fehlerbericht wird nach dem laufenden Vorgang erstellt.",
        send_destination="Empfänger %s",
        fb_auto_sent="%d Meldung(en) aus dem Spiel gesendet. Danke!",
        busy_send_report="Sende Diagnose …",
        fb_button="Rückmeldung", fb_title="Rückmeldung an den Entwickler",
        fb_kind_bug="Fehler", fb_kind_idea="Vorschlag", fb_kind_crash="Absturz",
        fb_text="Was ist passiert, oder was wünschst du dir?",
        fb_log="Fehlerbericht mitschicken (Selbstprüfung, Fehler und Warnungen, ohne Namen und Pfade)",
        fb_preview="Genau dieser Text wird gesendet:",
        fb_large="Die Meldung ist zu groß (maximal 16 KiB einschließlich Diagnose). Bitte kürze sie oder sende sie in Teilen. Der Text bleibt erhalten.",
        fb_send="Senden", fb_save="Als Datei speichern",
        fb_none="Noch kein Empfänger eingerichtet. Speichere den Text als Datei und schicke ihn per Mail.",
        fb_saved="Gespeichert im Ordner für Fehlerberichte.",
        fb_sent="Danke! Deine Rückmeldung ist angekommen.",
        fb_failed="Die Rückmeldung konnte nicht gesendet werden. Sie bleibt gespeichert, du kannst es später erneut versuchen.\n\n%s",
        fb_auto_failed="%d Meldung(en) aus dem Spiel konnten nicht gesendet werden. Sie bleiben gespeichert; unter „Fehler & Prüfung“ kannst du es erneut versuchen.",
        checks_title="Selbstprüfung des Add-ons",
        checks_text="OmniView prüft sich im Spiel laufend selbst: Speichergröße, Ladezeit, Goldbilanz und Fehler. Der "
                    "Companion fasst die Ergebnisse in einer kurzen Datei zusammen, die bei der Fehlersuche hilft.",
        checks_button="Zusammenfassung erstellen",
        hist_title="Letzte Vorgänge", hist_text="Was der Companion seit dem Start getan hat.", hist_none="Noch nichts passiert.",
        help_title="Hilfe",
        faq=[("Wie gebe ich meine Daten einer KI?",
              "1. Schließe WoW.\n2. Klicke links auf „Exporte“, wähle „SQLite-Datenbank (empfohlen)“ und einen Zeitraum.\n"
              "3. Klicke auf „Export erstellen“, danach auf „Ordner öffnen“.\n"
              "4. Öffne deine KI im Browser (zum Beispiel ChatGPT, Claude oder Gemini) und ziehe die Datei in das "
              "Chatfenster. Alternativ nimmst du dort die Büroklammer oder das Plus.\n"
              "5. Schreibe dazu: „Das ist eine SQLite-Datenbank mit meinen Daten aus World of Warcraft. Sieh dir zuerst "
              "an, welche Tabellen es gibt. Dann beantworte mir: Womit verdiene ich am meisten Gold?“\n\n"
              "Nimmt die KI die Datei nicht an, wähle sie unter „Fertige Dateien“ aus und klicke auf „Für KI teilen …“. "
              "Für die Datenbank muss die KI Dateien auswerten können; das bieten nicht alle kostenlosen Zugänge."),
             ("Wie schaffe ich Platz, ohne etwas Wichtiges zu verlieren?",
              "1. Schließe WoW.\n2. Klicke links auf „Speicher“. Dort siehst du, was wie viel Platz braucht.\n"
              "3. Wähle unter „Alte Daten löschen“ ein Alter und klicke auf „Zeigen, was wegfällt …“.\n"
              "4. Hake an, was weg soll, und bestätige.\n\n"
              "30 Tage lang holst du mit „Rückgängig“ alles zurück. Erst danach wird der Platz frei."),
             ("Ich habe eine Zeit lang ohne den Companion gespielt. Wie kommen meine Daten zusammen?",
              "1. Schließe WoW.\n2. Klicke links auf „Speicher“ und unter „Journale zusammenführen“ auf „Nach Journalen suchen“. "
              "Liegen deine älteren Daten woanders (Sicherung, alter Spielordner), nimm „Ordner wählen …“.\n"
              "3. Wähle, ob nur dein jetziger Stand an Seiten und Bausteinen bleibt oder die alten dazukommen.\n"
              "4. Klicke auf „Zusammenführen“ und bestätige.\n\n"
              "Vorher werden alle OmniView-Spieldateien gesichert. Mit „Zusammenführung rückgängig“ kommt der alte Stand zurück."),
             ("Was kann ich die KI alles fragen?",
              "Auch Ungewöhnliches. Ein paar Anregungen:\n"
              "· „Vergleiche meinen letzten Monat mit dem davor: Gold, Erfahrung, Tode, Schaden.“\n"
              "· „Welche Fähigkeit macht bei mir wie viel Schaden, und was sollte ich öfter benutzen?“\n"
              "· „Ich glaube, dass ich abends schlechter spiele. Prüfe das.“\n"
              "· „Zeichne meine Laufwege und schlag mir eine kürzere Farmroute vor.“\n"
              "· „Welche Auktionen kosten mich nur Gebühren?“\n"
              "· „Such etwas Überraschendes, nach dem ich nie gefragt hätte.“\n\n"
              "Die KI kann nur beantworten, was aufgezeichnet wurde. Schaden und Heilung gibt es nur, wenn beim Spielen "
              "das Kampflog lief. Was im Spiel unter „Aufzeichnung“ ausgeschaltet ist, fehlt auch hier. Bitte die KI, "
              "fehlende Daten zu nennen statt zu raten, und lass dir wichtige Zahlen belegen."),
             ("SQLite, Textdatei oder Text aus dem Spiel: was nehme ich?",
              "SQLite: für große Fragen, lange Zeiträume und alles mit Kampf. Die KI sucht sich heraus, was sie braucht.\n"
              "Textdatei: wenn deine KI keine Datenbank öffnen kann. Ohne Kampflog; nimm kurze Zeiträume.\n"
              "Text aus dem Spiel („KI-Export“): für eine schnelle Frage zwischendurch. Kopieren, einfügen, fertig."),
             ("Was passiert mit meinen Daten bei der KI?",
              "Der Companion lädt nichts hoch. Erst wenn du eine Datei in einen Online-Dienst ziehst, hat dieser Anbieter "
              "sie. Schalte vorher „Namen ersetzen (pseudonymisieren)“ ein; dann stehen Platzhalter statt der "
              "Spielernamen darin."),
             ("Muss der Companion laufen, während ich spiele?",
              "Nein. Er wird erst nach dem Spielen gebraucht. Nutzt du die Automatik, lass ihn einfach minimiert "
              "offen."),
             ("Verändert der Companion mein Spiel?",
              "Nein. Er sieht in der Windows-Prozessliste nur nach, ob WoW läuft, und liest eine Kopie der "
              "OmniView-Spieldatei. Er greift nicht ins Spiel ein und liest keinen Spielspeicher. Ins Internet geht "
              "nur, was du selbst abschickst: eine Rückmeldung hier oder ein Bericht mit „Senden“ im Spiel."),
             ("Was ist ein Exportwunsch?",
              "Ein Auftrag, den du im Spiel unter KI-Export anlegst. Das Spiel darf keine Dateien schreiben, also "
              "erstellt der Companion die Datei nach dem Ausloggen."),
             ("Was passiert beim Verkleinern der Spieldatei?",
              "Ältere Ereignisse wandern geprüft in ein Archiv auf deinem PC, die Spieldatei wird beim nächsten "
              "Einloggen kleiner. Nichts geht verloren; Exporte enthalten das Archiv weiterhin."),
             ("Wo liegen meine Dateien?",
              "Unter „Speicherorte“ findest du die gewählten Ordner für Exporte und Diagnosedateien. Das Archiv "
              "liegt unter {backup}."),
             ("Der Companion hängt oder stürzt ab.",
              "Klicke oben rechts auf „Rückmeldung“ und beschreibe, was passiert ist. Der Fehlerbericht geht "
              "automatisch mit.")],
        busy_overview="Lese die Spieldatei …", busy_orders="Erstelle Exporte und Fehlerberichte …",
        busy_database_export="Erstelle die SQLite-Datenbank …",
        pack_sqlite="SQLite als ZIP packen", busy_pack_sqlite="Packe und prüfe das SQLite-ZIP …",
        pack_choose="Wähle zuerst einen SQLite-Export.", pack_done="ZIP geprüft: %s",
        db_auto="Nach dem Spielen automatisch", db_auto_full="Vollständige Datenbank",
        db_auto_30="Nur letzte 30 Tage", db_auto_7="Nur letzte 7 Tage",
        db_auto_manual="Nicht automatisch (Standard)",
        db_auto_changed="Der Companion erstellt nach dem Spielen nicht mehr von selbst eine SQLite-Datei. Archiv, "
                        "Kampflog und Farmkarten im Spiel bleiben automatisch aktuell. Vorhandene Dateien bleiben "
                        "liegen.\n\nWenn du die automatische Datei möchtest, schalte sie unter „Exporte“ ein.",
        farm_error="Die Farmkarten im Spiel konnten nicht aktualisiert werden. %s",
        db_date_hint="Damit Sitzungen zugeordnet werden können, enthält die Datei auch einzelne Sitzungs- und "
                     "Zeitangaben von vor dem ersten Tag.",
        db_counts="%s Journalereignisse, %s Kampfereignisse, %s einer Sitzung zugeordnet.",
        db_no_log="Kein offizielles Kampfprotokoll gefunden.", db_empty="Kein OmniView-Journal gefunden.",
        db_farm_map_error="Die SQLite-Datei wurde erstellt. Die Farmkarte konnte nicht aktualisiert werden. %s",
        db_archive_partial="SQLite erstellt. Kampflog-Archivdateien mit Prüffehler wurden übersprungen (%d).",
        db_running="WoW läuft: Beende das Spiel, um eine SQLite-Datei zu erstellen.",
        busy_full_export="Erstelle die Textdatei …", busy_relieve="Verkleinere die Spieldatei …",
        busy_self_checks="Fasse die Selbstprüfung zusammen …", busy_after_game="Erledige alles nach dem Spiel …",
        busy_after_game_wait="Warte auf die Spieldateien …",
        after_step="%d von %d Schritten abgeschlossen",
        phase_orders="Journal und Exportaufträge werden gelesen", phase_checks="Gespeicherte Daten werden geprüft",
        phase_backup="Rohdateien werden gesichert", after_backup="Rohdateien gelesen: %d %%",
        phase_upgrade="Ältere Daten werden platzsparend umgebaut", after_upgrade="Fertig: %d %%",
        phase_database_export="Kampflog wird verarbeitet und die Datenbank erstellt", phase_relieve="Historie wird archiviert",
        ready="Bereit", running_for="läuft seit %d s", wait_busy="Bitte warten, bis die laufende Arbeit fertig ist.",
        res_files="%d Datei(en) erstellt.", res_nojobs="Keine wartenden Exportwünsche gefunden.",
        res_reports="%d Fehlerbericht(e) erstellt.", res_noreports="Keine wartenden Fehlerberichte gefunden.",
        res_relieved="%s Ereignisse im Archiv gesichert. Beim nächsten Einloggen lädt OmniView weniger.",
        res_upgraded="Ältere Daten platzsparend umgebaut: Archiv vorher %s, jetzt %s. Jeder Wert wurde verglichen, nichts ging verloren.",
        res_converted="%s ältere Ereignisse in die neue, kleinere Form gebracht. Jeder Wert wurde verglichen, nichts ging verloren.",
        res_refused="WoW läuft. Bitte erst das Spiel beenden.", res_checks="Selbstprüfung: %s", checks_ok="alles in Ordnung.",
        checks_bad="%d Fehler im Add-on in den letzten 7 Tagen. Du musst nichts tun; Einzelheiten unter „Fehler & Prüfung“.",
        checks_state_ok="Alles in Ordnung: In den letzten 7 Tagen hat das Add-on keinen Fehler bemerkt. Die Selbstprüfung misst außerdem Speicher und Ladezeiten; diese Messwerte sind für die Entwicklung gedacht, du musst damit nichts tun.",
        checks_state_bad="In den letzten 7 Tagen hat das Add-on %s Fehler bei sich bemerkt. Das liegt nicht an dir und ist für deinen PC und dein Spiel nicht gefährlich; einzelne Einträge können in der Aufzeichnung fehlen. Du musst nichts tun. Wenn du helfen willst, schick oben rechts eine „Rückmeldung“; der technische Bericht geht automatisch mit, ohne Namen und Spieldaten.",
        res_nochecks="Keine Selbstprüfungen in der Spieldatei.",
        res_error="Das hat nicht geklappt: %s. Details stehen im Protokoll.",
        res_crash="Die Arbeit wurde unerwartet abgebrochen (Code %s). Der Companion läuft weiter; Details stehen im "
                  "Protokoll.",
        res_unclean="Der Companion wurde beim letzten Mal nicht normal beendet. Das Protokoll zeigt, was zuletzt "
                    "passiert ist.",
        res_ui_error="Interner Fehler im Fenster (%s). Er wurde protokolliert.",
        crash_blocked="WoW ist abgestürzt, ausgelöst durch die Abfrage %s. OmniView stellt sie nie wieder.",
        res_game_closed="WoW wurde beendet.", res_auto="Automatik: erledige alles nach dem Spiel.",
        open_file="Öffnen",
        c_ok="Alles in Ordnung", c_ok_sub="Wartet auf das nächste Spiel. Danach erledigt der Companion alles von selbst.",
        c_rec="WoW läuft", c_rec_sub="OmniView zeichnet auf. Nach dem Spielen erledigt der Companion den Rest.",
        c_manual_sub="Die Automatik ist aus. Einschalten unter Erweitert.",
        c_reading="Lese die Spieldatei …", c_wait="Einen Moment …",
        c_size="Die Spieldatei wird groß",
        c_size_sub="Ältere Einträge liegen sicher im Archiv. Verkleinern bereitet vor, dass OmniView sie beim nächsten Einloggen aus der Spieldatei nimmt – so bleibt der Ladebildschirm kurz und die Datei unter der Ladegrenze des Spiels. Es geht nichts verloren.",
        c_size_running="Sobald WoW ganz beendet ist, wird sie automatisch verkleinert. Nach dem Schließen speichert WoW oft noch bis zu einer halben Minute im Hintergrund.",
        c_relief_ready_sub="%s Ereignisse sind gesichert. OmniView lagert sie beim nächsten Einloggen aus.",
        c_ready="Bereit: Du kannst WoW starten",
        c_ready_relief_sub="Alles ist fertig und gesichert. Beim Einloggen räumt das Add-on selbst %s schon gesicherte Ereignisse aus der "
                           "Spieldatei, damit sie klein bleibt. Du musst nichts tun.",
        c_wow_running="● WoW läuft – OmniView zeichnet auf", c_wow_closed="○ WoW ist geschlossen",
        c_jobs="%d Export(e) warten", c_jobs_sub="Wünsche aus dem KI-Export im Spiel. Ein Klick erstellt die Dateien.",
        c_reports="Fehlerbericht bereit", c_reports_sub="Du kannst den Bericht ansehen.",
        c_error="Etwas ist schiefgelaufen", c_noinstall="Keine WoW-Installation gefunden",
        c_noinstall_sub="Unter Erweitert den Spielordner wählen.",
        c_auto_on="Automatische Verarbeitung an", c_auto_off="Automatische Verarbeitung aus",
        c_saved="Zuletzt verarbeitet um %s",
        b_export="Exporte erstellen", b_shrink="Jetzt verkleinern", b_report="Bericht ansehen",
        paths_exports_title="Exportdateien", paths_diagnostics_title="Diagnosedateien",
        path_exports="KI-Textdateien, SQLite und ZIP", path_reports="Fehlerberichte",
        path_checks="Selbstprüfungen", path_logs="Protokolle",
        export_names="Namen der Exportdateien",
        export_names_hint="Lege fest, wie die Dateien heißen. Ein leeres Feld verwendet den Standard.",
        export_name_request="KI-Export aus dem Spiel", export_name_full="Textdatei", export_name_sqlite="SQLite",
        export_name_save="Speichern",
        export_name_invalid="Höchstens 120 Zeichen, ohne \\ / : * ? \" < > |. Platzhalter: {datum}, {zeit}, {zeitraum}, "
                            "{konto}.",
        paths_data_title="Sicherungen",
        paths_data_text="Hier liegen deine verlustfreien Sicherungen. Du kannst sie an einen anderen Ort legen, z. B. auf eine größere Platte. Der Companion kopiert alles, vergleicht jede Datei und schaltet erst danach um. Der alte Ordner bleibt stehen, bis du ihn selbst löschst.",
        path_backups="Sicherungen und Journalarchiv", path_backups_hint="Journalarchiv, Verlaufsdatenbank, Installationssicherungen. Nicht löschen.",
        path_vault="Kampflog-Archiv", path_vault_hint="Verlustfrei gepackte Kampflogs aller Sitzungen. Nicht löschen.",
        path_cache="Zwischenspeicher", path_cache_hint="Wird bei Bedarf neu erstellt. Darf gelöscht werden.",
        path_unavailable="Archivordner derzeit nicht verfügbar.",
        path_default_hint="Der Standardordner muss leer sein oder exakt dieselben Dateien enthalten.",
        path_empty_hint="Der Zielordner muss leer sein.",
        path_move="Ordner verlegen …", path_move_confirm="Alles aus\n%s\nnach\n%s\nkopieren, jede Datei prüfen und dann umschalten?\n\nWoW muss geschlossen sein. Der alte Ordner bleibt erhalten.",
        path_moved="Verlegt: %d Dateien kopiert und geprüft. Der alte Ordner bleibt erhalten, bis du ihn selbst löschst: %s",
        path_move_wow="Erst WoW schließen, dann verlegen.", path_open_old="Alten Ordner öffnen", busy_move_folder="Ordner wird verlegt …",
        path_choose="Ordner wählen", path_default="Standard", path_restart="Protokollordner gilt ab dem nächsten Start.",
        b_log="Protokoll öffnen", b_folder="Exportordner", b_advanced="Erweitert ›", b_simple="‹ Einfache Ansicht",
        live_title="Kampfdaten schon während des Spielens",
        live_text="Nach jedem Kampf liest der Companion die neuen Zeilen des laufenden Kampflogs und legt Schaden, Heilung, Tode und "
                  "einzelne Treffer für das Add-on bereit. OmniView lädt sie kurz nach dem Kampf von selbst, spätestens nach "
                  "/reload. WoW muss dafür mitschreiben (/combatlog) und nach der Einrichtung einmal neu gestartet werden. "
                  "Ohne diesen Schalter kommen die Werte nach dem Spielen.",
        vault_title="Kampflog verlustfrei sichern",
        vault_text="Nach dem Spielen packt der Companion jede fertige Kampflogdatei verlustfrei in das "
                   "Kampflog-Archiv und prüft die Kopie. Die Originale im Logs-Ordner bleiben unverändert.",
        phase_farm_values="Farmkarten werden aktualisiert", phase_combatlog_vault="Kampflogdateien werden gesichert",
        res_vault="Kampflog gesichert: %s neue Datei(en), %s geprüft, keine verändert.",
        res_vault_deleted="Kampflog: %s alte Originaldatei(en) gelöscht (geprüft gesichert, jederzeit bytegleich wiederherstellbar).",
        vault_delete="Originale im Logs-Ordner löschen:",
        vault_delete_never="Nie (nur kopieren)", vault_delete_1="nach 1 Tag", vault_delete_7="nach 1 Woche",
        vault_delete_14="nach 2 Wochen", vault_delete_21="nach 3 Wochen", vault_delete_28="nach 4 Wochen",
        vault_delete_hint="Gelöscht wird nur, was geprüft im Kampflog-Archiv liegt, nie bei laufendem Spiel und nie die "
                          "neueste Datei. Jede Datei lässt sich bytegleich wiederherstellen. Wer Warcraft Logs o. Ä. "
                          "nutzt, wählt am besten „Nie“.",
        vault_restore="Gelöschte Kampflogs zurückholen", busy_combatlog_restore="Hole Kampflogs zurück …",
        res_restored="%s Kampflogdatei(en) bytegleich in den Logs-Ordner zurückgeholt.",
        vault_off_title="Kampflog nicht mehr sichern?",
        vault_off_text="Sind Sie sicher? Ohne Sicherung gibt es keinen Zugriff auf Kampfdaten dieser und früherer "
                       "Sitzungen, sobald die Originale im Logs-Ordner fehlen. Sie können es jederzeit wieder einschalten.",
        res_vault_failed="Kampflog: %s Datei(en) ließen sich nicht prüfen und wurden nicht übernommen.",
        startup_title="Mit Windows starten",
        startup_text="Der Companion startet beim Anmelden minimiert, damit die Automatik nach jedem Spiel greift.",
        res_startup_on="Startet ab jetzt mit Windows.", res_startup_off="Startet nicht mehr mit Windows.",
        startup_ask_title="Mit Windows starten?",
        startup_ask=("Soll der Companion automatisch mit Windows starten? Er startet dann beim Anmelden klein in der "
                     "Taskleiste und erledigt nach jedem Spiel alles von selbst, auch Exportaufträge nach /reload.\n\n"
                     "Ändern kannst du das jederzeit: „Erweitert ›“ unten rechts, dann Seite „Übersicht“, Bereich "
                     "„Nach dem Spielen automatisch erledigen“, Schalter „Mit Windows starten“."),
        exp_format="Was möchtest du erstellen?",
        exp_period="Zeitraum",
        exp_start="Export erstellen",
        fmt_sqlite="SQLite-Datenbank (empfohlen)",
        fmt_sqlite_text="Journal, Archiv und Kampflog in einer Datenbank. Am besten für viele Fragen und für KI, die "
                        "Dateien auswerten kann.",
        fmt_sqlite_tip="Pro WoW-Konto entsteht eine Datei. Ein neuer Export für denselben Zeitraum ersetzt die alte "
                       "Datei, andere Zeiträume bekommen eigene Dateien. WoW muss geschlossen sein. Das Kampflog "
                       "ist nur enthalten, wenn WoW eines geschrieben hat.",
        fmt_text="Textdatei",
        fmt_text_text="Journal und Archiv als lesbarer Text zum Hochladen in eine KI. Ohne Kampflog.",
        fmt_text_tip="Pro WoW-Konto entsteht eine Datei im Format OMNIVIEW-AI/1. Ein langer Zeitraum kann sehr "
                     "groß werden; für eine einzelne Frage reicht meist ein kurzer Zeitraum.",
        fmt_orders="Exportwünsche aus dem Spiel",
        fmt_orders_text="Dateien, die du im Spiel unter KI-Export bestellt hast. Zeitraum und Inhalt hast du dort "
                        "schon gewählt.",
        fmt_orders_tip="Das Spiel darf selbst keine Dateien schreiben. Der Companion erstellt sie deshalb nach dem "
                       "Spielen von allein. Hier brauchst du das nur, wenn die Automatik ausgeschaltet ist.",
        orders_waiting="%d Exportwünsche warten.",
        orders_none="Zurzeit wartet kein Exportwunsch.",
        per_all="Alles",
        per_7="Letzte 7 Tage",
        per_30="Letzte 30 Tage",
        per_dates="Eigener Zeitraum …",
        per_change="Ändern …",
        ask_folder="Möchtest du den Ordner jetzt öffnen?",
        db_auto_text="Der Companion kann nach jedem Spielen von selbst eine aktuelle SQLite-Datei erstellen. "
                     "Archiv, Kampflog und Farmkarten bleiben auch ohne sie aktuell.",
        gauge_events="%s Ereignisse in der Spieldatei",
        fb_report_wait="Der Fehlerbericht wird erstellt …",
        fb_report_missing="Die Spieldatei war nicht lesbar. Gesendet wird, was oben steht.",
        export_names_tip="Ein einfacher Text wird zum Namensanfang; Datum, Zeitraum und Kontokennung ergänzt der "
                         "Companion.\n\nFür ein eigenes Muster kannst du diese Platzhalter verwenden: {datum}, {zeit}, "
                         "{zeitraum}, {konto}. Beispiel: {datum} Mein Export {konto}\n\nKontokennung und ein begrenzter "
                         "Zeitraum stehen immer im Namen, damit sich verschiedene Dateien nicht überschreiben.",
        export_name_example="Beispiel: %s",
        old_title="Alte Ordner",
        old_button="Alte Ordner in den Papierkorb legen",
        old_text="Die Ordner des Companion haben jetzt englische Namen, damit sie in jeder Sprache stimmen. "
                 "Der Inhalt wurde kopiert und geprüft, die alten Ordner liegen noch daneben. Ältere "
                 "Companion-Versionen brauchen sie noch.",
        old_ask="Die Ordner des Companion haben jetzt englische Namen, damit sie in jeder Sprache stimmen. "
                "Alle Dateien wurden kopiert und geprüft.\n\nMöchtest du die alten Ordner in den Papierkorb "
                "legen?\n\nÄltere Companion-Versionen brauchen die alten Ordner noch. Bei „Nein“ bleiben sie "
                "liegen; du findest den Knopf später unter „Speicherorte“.",
        old_moved="Ordner umgestellt: %d Dateien kopiert und geprüft.",
        old_failed="Ein Ordner behält vorerst seinen alten Namen. %s",
        old_removed="%d alte Ordner liegen jetzt im Papierkorb.",
        old_kept="Ein alter Ordner ließ sich nicht in den Papierkorb legen. %s",
        busy_adopt_folders="Ordner werden umgestellt und geprüft …",
        busy_recycle_folders="Alte Ordner werden geprüft und in den Papierkorb gelegt …",
        busy_feedback_report="Erstelle den Fehlerbericht für deine Rückmeldung …",
        two_backups="Es wurden keine Daten geändert. Bitte prüfe die Sicherungsordner.",
        fatal="Der Companion ist auf einen Fehler gestoßen und wird beendet. Details: %s"),
    "en": dict(
        lang="Deutsch", version="Version %s",
        nav_start="Overview", nav_exports="Exports", nav_save="Save file", nav_reports="Errors & checks",
        nav_storage="Storage", nav_help="Help",
        use_title="What takes how much space", use_text="Everything OmniView and the Companion use on this PC.",
        use_measure="Measure again", use_total="%s in total", use_missing="cannot be measured", use_go="Manage",
        use_saves="Game file", use_saves_hint="Settings and the newest data. WoW loads it at every start.",
        use_history="Older data in the game", use_history_hint="Moved-out data OmniView loads when needed. Made from the archive.",
        use_combat="WoW combat logs", use_combat_hint="Written by the game itself.",
        use_combatArchive="Backed-up combat logs", use_combatArchive_hint="Packed copies of finished combat logs.",
        use_archive="Archive and backups", use_archive_hint="All data ever moved out and earlier states of the game file.",
        use_exports="Exports", use_exports_hint="Your files for AI and analysis. You can delete them at any time.",
        use_cache="Cache", use_cache_hint="Makes exports faster. Built again when needed.",
        use_other="Reports and program", use_other_hint="Logs, self-checks and the Companion itself.",
        use_clear="Clear", use_clear_ask="Clear the cache?\n\nNo data is lost. The next export takes longer once.",
        use_cleared="Cache cleared: %s free.",
        busy_storage_overview="Measuring the storage …", busy_clear_cache="Clearing the cache …",
        rem_title="Delete old data",
        rem_text="Makes room without harming other data. You see exactly what goes before anything happens. A safety copy then stays for 30 days.",
        rem_older="What is older than:", rem_0="Everything moved out", rem_30="30 days", rem_90="90 days", rem_180="180 days", rem_365="1 year",
        rem_show="Show what would go …", rem_window="Delete old data: choice", rem_choose="Everything before %s. Choose what to delete.",
        rem_keep="The newest data in the game file always stays. Your gold, loot, quests, fights and playtime stay as well. Exports you already made do not change.",
        rem_rows="%s entries, %s", rem_files="%s files, %s", rem_linked="%s more stay because other data points to them.", rem_newer="%s more are still in the game file and stay for now.",
        rem_raw="Raw game events and queries", rem_raw_hint="Missing afterwards: later evaluations from raw data for this time. Finished evaluations stay.",
        rem_movement="Paths and positions", rem_movement_hint="Missing afterwards: paths, routes on maps and distances of this time.",
        rem_chat="Chat and system messages", rem_chat_hint="Missing afterwards: chat history and messages of this time.",
        rem_players="Other players", rem_players_hint="Missing afterwards: group members, their gear and encounters of this time.",
        rem_collection="Achievements, statistics and collections", rem_collection_hint="Missing afterwards: earlier states. What you own is recorded again in the game.",
        rem_addons="Data of other add-ons and prices", rem_addons_hint="Missing afterwards: earlier auction prices and details from other add-ons.",
        rem_combatlog="Combat logs", rem_combatlog_hint="Missing afterwards: exact damage, healing and deaths from the combat logs of this time, including the files in the game folder.",
        rem_none="There is nothing to delete for this period. Newer data is still in the game file and can only be deleted later.",
        rem_start="Delete selected",
        rem_ask="This will be deleted:\n\n%s\n\nUntil %s you can undo it here. After that it is removed for good, also from earlier backups of the game file. Only then the space becomes free.\n\nDelete now?",
        rem_done="Deleted. Safety copy until %s.", rem_nothing="There was nothing left to delete.",
        rem_copies="Safety copies", rem_copy="Deleted on %s: %s. Gone for good from %s.",
        rem_undo="Undo", rem_undo_tip="Only the most recent deletion can be undone.", rem_undone="The deleted data is back.",
        rem_end="Delete for good now",
        rem_end_ask="Delete the safety copy of %s for good?\n\nThe data cannot be restored afterwards. Earlier backups of the game file that still contain it are removed too. The newest state stays.",
        rem_ended="Deleted for good: %s free.", rem_wow="Close WoW first. Then you can continue.",
        busy_removal_preview="Checking what would go …", busy_remove_data="Deleting old data and checking the archive …",
        busy_undo_removal="Bringing the deleted data back …", busy_purge_removed="Removing the safety copy …",
        mrg_title="Merge journals",
        mrg_text="If you played without the Companion for a while, started fresh or set data aside, there are several journals. Here they become one, ordered by time. Nothing is lost.",
        mrg_find="Look for journals", mrg_folder="Choose folder …",
        mrg_none="No other journals found. Choose a folder holding a backup or an old game folder.",
        mrg_found="Found: %s journal(s) with %s entries in total. Your current journal has %s entries.",
        mrg_one="• %s entries, from %s", mrg_pages="Pages, blocks and settings:",
        mrg_new_only="Keep only the current state", mrg_old_too="Also take over the old pages and blocks (marked “(alt)” in the name)",
        mrg_start="Merge",
        mrg_ask="The journals become one (%s entries).\n\nAll OmniView save files are backed up first; you can undo it here. Keep WoW closed until it is done. Large journals take a few minutes.",
        mrg_done="Merged: %s entries from %s journals, %s characters.", mrg_undo="Undo the merge",
        mrg_undone="The state before the merge is back.",
        busy_merge_find="Looking for journals …", busy_merge_journals="Merging the journals and checking every row …",
        busy_undo_merge="Restoring the state before the merge …",
        split_button="Split for AI …", split_choose="Select an export in the list.", busy_split_export="Splitting the export and checking the parts …",
        split_title="Split an export for an AI chat",
        split_text="AI chats often refuse large files. This creates parts in a folder of their own, with a short note for the AI. The export itself stays unchanged.",
        split_start="Split", split_chatgpt="ChatGPT", split_claude="Claude", split_gemini="Gemini", split_other="Other AI",
        split_chatgpt_hint="Accepts up to 512 MB per file, but only about 2 million tokens in a text file. Text exports are therefore cut into parts of 5 MB.",
        split_claude_hint="Parts of 28 MB, at most 20 files per chat. Claude must be allowed to analyse files with code (a setting in the chat), otherwise only a short period fits.",
        split_gemini_hint="Parts of 95 MB, at most 10 files at once.",
        split_other_hint="Careful sizes: text 5 MB, other files 20 MB. For programs that cannot analyse files, choose a short period instead.",
        split_as_of="Figures from the providers as of 16 December 2026. They can change and depend on your plan.",
        split_private="Your game data leaves this PC only when you upload the parts yourself. For the text export you can have names replaced first.",
        split_done="%d parts created and checked: %s.", split_fits="%s already fits in one piece. Nothing was split.",
        split_many="These are more files than the provider accepts at once. A shorter period or fewer contents help.",
        trim_button="Remove contents …", trim_choose="Select a SQLite file in the list.",
        busy_export_contents="Reading the export …", busy_trim_export="Creating and checking the smaller file …",
        trim_title="Remove contents from an export",
        trim_text="Choose what to leave out. This creates a new file. The existing export and your collected data stay unchanged.",
        trim_start="Create new file", trim_cancel="Cancel", trim_rows="%s entries",
        trim_done="New file created: %s (%s instead of %s).",
        trim_raw="Raw game events and queries", trim_combatlog="Combat log", trim_movement="Paths and positions",
        trim_chat="Chat and system messages", trim_players="Other players (except combat log)",
        trim_collection="Achievements, statistics and collections", trim_addons="Data of other add-ons and prices",
        wow_unknown="Checking WoW status", wow_running="WoW is running",
        wow_stopped="WoW is closed",
        start_title="Overview",
        start_intro="OmniView records what happens in the game. The game itself may not create files on your PC, so "
                    "the Companion does that part: after playing it reads a copy of OmniView's data and creates "
                    "exports, error reports and an archive from it. It changes nothing in the game.",
        tile_jobs="Export orders", tile_jobs_sub="from the AI export in the game",
        tile_file="Save file", tile_file_sub="events · %s MB", tile_reports="Error reports",
        tile_reports_sub="from \"Report an error\"", tile_checks="Self-check", tile_checks_ok="all fine",
        tile_checks_warn="%d errors", tile_checks_warn_sub="nothing to do · feedback helps", tile_checks_sub="%d checks in the game", tile_checks_none="none yet", tile_checks_none_sub="arrives after playing", waiting="%d waiting", none_open="none",
        reading="reading …", read_at="as of %s", refresh="Read again", unreadable="not readable",
        install_title="WoW installation",
        install_text="The Companion finds WoW by itself. If your installation is missing, choose the folder of the game "
                     "version (e.g. …\\World of Warcraft\\_forever_).",
        choose="Choose folder …", searching="Looking for installations …",
        none="No WoW installation found. Please choose the folder.",
        no_addon="OmniView is not installed in this installation.",
        files_title="OmniView save files",
        files_text="WoW writes these files into the WTF folder at logout. The account file holds the journal. The "
                   "Companion only ever reads a copy and never writes into it.",
        col_account="Account", col_character="Character", col_size="Size", account_file="account file (journal)",
        auto_title="Do everything automatically after playing",
        auto_text="While the Companion is open (minimized is fine), it does everything by itself as soon as you close "
                  "WoW: create waiting exports and error reports, shrink the save file, summarize the self-check. "
                  "No clicks needed.",
        exp_title="Exports",
        exp_intro="Choose a format and a period. Only the button below creates the file.",
        orders_running="WoW is running: what you are playing now is added at logout or after /reload.",
        res_reload_export="Done after /reload: %d export(s) from the game written.",
        res_waiting="%d export order(s) from a newer add-on wait for a Companion update.",
        upd_companion="Companion %s is available.", upd_companion_b="Update Companion",
        upd_companion_blocked="Companion %s is available but no longer reads your add-on. Update the add-on first.",
        upd_addon="OmniView %s is available.", upd_addon_b="Update add-on",
        upd_addon_blocked="OmniView %s is available but needs a newer Companion. Update the Companion first.",
        upd_compat_companion="Your add-on (%s) is newer than this Companion can read. Please update the Companion.",
        upd_compat_addon="Your add-on (%s) is too old for this Companion. Please update the add-on.",
        upd_dev="Only the packaged program can update itself.",
        upd_restart="New version checked. The Companion closes and starts again in a moment.",
        upd_addon_done="OmniView %s installed (the old add-on is kept with the backups).",
        upd_addon_running="OmniView %s installed. Enter /reload in the game to use it; new files need a restart of WoW.",
        upd_none="Up to date: Companion and add-on are the newest versions.",
        upd_failed="Checking for updates failed: %s",
        upd_title="Check for updates", upd_text="At start the Companion asks GitHub for new versions of the Companion and the add-on. Nothing of yours is sent. It installs only when you click.",
        upd_now="Check now", upd_button="Check for updates", upd_idle="Companion %s", upd_busy="Checking for updates …", upd_fresh="Companion %s · Up to date (checked at %s)",
        upd_offline="The update check failed. Are you online?",
        busy_update_companion="Downloading and checking the new Companion …",
        busy_update_addon="Downloading, checking and installing the add-on …",
        pseudo_title="Replace names (pseudonymize)",
        pseudo_text="Player and character names are replaced by placeholders like \"Person-1\". Recommended when you "
                    "pass the file on or upload it to an online service.",
        recent_title="Finished files",
        recent_text="Double-click to open a file. Select a file in the list to split it for an AI chat. You can also pack a SQLite file as a ZIP or make it smaller.",
        recent_none="No exports yet.", open_folder="Open folder", col_file="File", col_date="Created",
        save_title="Save file",
        save_intro="OmniView keeps its journal in a file in the WoW folder. WoW loads it completely at every login and "
                   "/reload. The more events it holds, the longer the loading screen, and from about 150,000 events "
                   "WoW can no longer load it completely.",
        gauge_title="Events in the save file",
        gauge_legend="White line: recommended up to %s (set in the game under Storage). Full bar: WoW limit, "
                     "about 150,000.",
        gauge_archived="%s older events are already in the archive on your PC.",
        gauge_ok="All fine, no need to shrink.", gauge_over="More than recommended: shrinking is worth it.",
        gauge_limit="Close to the limit: please shrink.",
        relieve_title="Shrink the save file (archive)",
        relieve_text="How it works: 1. All events are copied into an archive on your PC and verified. 2. The Companion "
                     "leaves a receipt for the add-on. 3. At the next login OmniView removes only the parts of the save "
                     "file that are proven to be in the archive. Nothing is lost: exports and analyses read the "
                     "archive too.",
        relieve_when="Automatic processing does this after playing. Use the button while WoW is closed if you "
                     "turned automatic processing off and want to archive now.",
        relieve_button="Shrink now", relieve_blocked="Close WoW first: the save file is written at logout.",
        archive_folder="Open archive folder",
        rep_title="Errors & checks",
        diagnostic_bundle="Create diagnostic report",
        diagnostic_intro="Saves one file with the add-on self-check, available error reports and technical log "
                         "details. You do not need it for feedback: the report is included there automatically.",
        diagnostic_saved="Diagnostic report saved.",
        diagnostic_after_exit="The Companion ended unexpectedly. Would you like to create a local diagnostic report?",
        busy_diagnostic_bundle="Creating the local diagnostic report …",
        diagnostic_queued="The diagnostic report will be created after the current task.",
        send_destination="Recipient %s",
        fb_auto_sent="%d report(s) from the game sent. Thank you!",
        busy_send_report="Sending diagnostic …",
        fb_button="Feedback", fb_title="Feedback to the developer",
        fb_kind_bug="Problem", fb_kind_idea="Suggestion", fb_kind_crash="Crash",
        fb_text="What happened, or what would you like?",
        fb_log="Include the diagnostic report (self-check, errors and warnings, without names and paths)",
        fb_preview="Exactly this text is sent:",
        fb_large="The report is too large (16 KiB including diagnostics). Shorten it or send it in parts. Your text is still here.",
        fb_send="Send", fb_save="Save as file",
        fb_none="No receiver set up yet. Save the text as a file and send it by mail.",
        fb_saved="Saved in the error reports folder.",
        fb_sent="Thank you! Your feedback has arrived.",
        fb_failed="The feedback could not be sent. It stays saved; you can try again later.\n\n%s",
        fb_auto_failed="%d report(s) from the game could not be sent. They stay saved; try again under \"Errors & checks\".",
        checks_title="Add-on self-check",
        checks_text="OmniView checks itself in the game: storage size, loading time, gold balance and errors. The "
                    "Companion summarizes the results in a short file that helps with bug hunting.",
        checks_button="Create summary",
        hist_title="Recent activity", hist_text="What the Companion did since it started.", hist_none="Nothing yet.",
        help_title="Help",
        faq=[("How do I hand my data to an AI?",
              "1. Close WoW.\n2. Click \"Exports\" on the left, choose \"SQLite database (recommended)\" and a period.\n"
              "3. Click \"Create export\", then \"Open folder\".\n"
              "4. Open your AI in the browser (for example ChatGPT, Claude or Gemini) and drag the file into the chat "
              "window, or use the paper clip or plus there.\n"
              "5. Write: \"This is an SQLite database with my data from World of Warcraft. First look at which tables "
              "there are. Then answer this: what earns me the most gold?\"\n\n"
              "If the AI does not accept the file, select it under the finished files and click \"Split for AI …\". For "
              "the database the AI has to be able to work with files; not every free plan offers that."),
             ("How do I make room without losing anything important?",
              "1. Close WoW.\n2. Click \"Storage\" on the left. It shows what takes how much space.\n"
              "3. Under \"Delete old data\" choose an age and click \"Show what would go …\".\n"
              "4. Tick what should go and confirm.\n\n"
              "For 30 days \"Undo\" brings everything back. Only then the space becomes free."),
             ("I played without the Companion for a while. How do my data come together?",
              "1. Close WoW.\n2. Click \"Storage\" on the left and, under \"Merge journals\", \"Look for journals\". "
              "If your older data lie elsewhere (a backup, an old game folder), use \"Choose folder …\".\n"
              "3. Choose whether only your current pages and blocks stay or the old ones come along.\n"
              "4. Click \"Merge\" and confirm.\n\n"
              "All OmniView save files are backed up first. \"Undo the merge\" brings the earlier state back."),
             ("What can I ask the AI?",
              "Unusual things too. Some ideas:\n"
              "· \"Compare my last month with the one before: gold, experience, deaths, damage.\"\n"
              "· \"How much damage does each of my abilities do, and what should I use more often?\"\n"
              "· \"I believe I play worse in the evening. Check that.\"\n"
              "· \"Draw my trails and suggest a shorter farming route.\"\n"
              "· \"Which auctions only cost me fees?\"\n"
              "· \"Look for something surprising I would never have asked about.\"\n\n"
              "The AI can only answer what was recorded. Damage and healing exist only if the combat log was running "
              "while you played. What is switched off under \"Recording\" in the game is missing here too. Ask the AI "
              "to name missing data instead of guessing, and have it prove important numbers."),
             ("SQLite, text file or text from the game: which one?",
              "SQLite: for big questions, long periods and everything about combat. The AI picks what it needs.\n"
              "Text file: if your AI cannot open a database. Without the combat log; use short periods.\n"
              "Text from the game (\"AI export\"): for a quick question in between. Copy, paste, done."),
             ("What happens to my data at the AI?",
              "The Companion uploads nothing. Only when you drag a file into an online service does that provider have "
              "it. Switch on replacing names (pseudonymize) first; then placeholders stand in for player names."),
             ("Does the Companion have to run while I play?",
              "No. It is needed after playing. With the automatic option, just leave it open and minimized."),
             ("Does the Companion change my game?",
              "No. It only checks the Windows process list for WoW and reads a copy of OmniView's save file. It does "
              "not touch the game and reads no game memory. Only what you send yourself goes to the internet: "
              "feedback from here or a report with \"Send\" in the game."),
             ("What is an export order?",
              "An order you create in the game under AI export. The game may not write files, so the Companion creates "
              "the file after logout."),
             ("What happens when the save file is shrunk?",
              "Older events move, verified, into an archive on your PC; the save file gets smaller at the next login. "
              "Nothing is lost; exports still contain the archive."),
             ("Where are my files?",
              "Storage locations shows the selected folders for exports and diagnostic files. The archive is "
              "under {backup}."),
             ("The Companion hangs or crashes.",
              "Click \"Feedback\" at the top right and describe what happened. The diagnostic report is included "
              "automatically.")],
        busy_overview="Reading the save file …", busy_orders="Creating exports and error reports …",
        busy_database_export="Building the SQLite database …",
        pack_sqlite="Pack SQLite as ZIP", busy_pack_sqlite="Packing and verifying the SQLite ZIP …",
        pack_choose="Select a SQLite export first.", pack_done="Verified ZIP: %s",
        db_auto="Automatically after playing", db_auto_full="Complete database",
        db_auto_30="Last 30 days only", db_auto_7="Last 7 days only",
        db_auto_manual="Not automatically (default)",
        db_auto_changed="The Companion no longer creates a SQLite file by itself after playing. The archive, the "
                        "combat log and the farm maps in the game stay up to date automatically. Existing files "
                        "are kept.\n\nIf you want the automatic file, turn it on under “Exports”.",
        farm_error="The farm maps in the game could not be updated. %s",
        db_date_hint="So that sessions can be matched, the file also contains a few session and time entries from "
                     "before the first day.",
        db_counts="%s journal events, %s combat events, %s linked to a session.",
        db_no_log="No official combat log found.", db_empty="No OmniView journal found.",
        db_farm_map_error="The SQLite file was created. The farm map could not be updated. %s",
        db_archive_partial="SQLite file created. Combat archive files with verification errors were skipped (%d).",
        db_running="WoW is running: close the game to create a SQLite file.",
        busy_full_export="Creating the text file …", busy_relieve="Shrinking the save file …",
        busy_self_checks="Summarizing the self-check …", busy_after_game="Doing everything after the game …",
        busy_after_game_wait="Waiting for the game save files …",
        after_step="%d of %d steps complete",
        phase_orders="Reading the journal and export orders", phase_checks="Checking the saved data",
        phase_backup="Backing up the raw files", after_backup="Raw files read: %d %%",
        phase_upgrade="Rebuilding older data to save space", after_upgrade="Done: %d %%",
        phase_database_export="Processing the combat log and building the database", phase_relieve="Archiving the history",
        ready="Ready", running_for="running for %d s", wait_busy="Please wait until the current work is done.",
        res_files="%d file(s) created.", res_nojobs="No waiting export orders found.",
        res_reports="%d error report(s) created.", res_noreports="No waiting error reports found.",
        res_relieved="%s events saved in the archive. OmniView loads less at the next login.",
        res_upgraded="Older data rebuilt to save space: archive before %s, now %s. Every value was compared, nothing was lost.",
        res_converted="%s older events brought into the new, smaller form. Every value was compared, nothing was lost.",
        res_refused="WoW is running. Please close the game first.", res_checks="Self-check: %s", checks_ok="all fine.",
        checks_bad="%d add-on error(s) in the last 7 days. Nothing to do for you; details under \"Errors & checks\".",
        checks_state_ok="All fine: the add-on noticed no error in the last 7 days. The self-check also measures memory and loading times; these measurements are meant for development, nothing to do for you.",
        checks_state_bad="In the last 7 days the add-on noticed %s error(s) of its own. This is not your fault and not dangerous for your PC or your game; single entries can be missing in the recording. Nothing to do for you. If you want to help, send \"Feedback\" at the top right; the technical report goes along automatically, without names or game data.",
        res_nochecks="No self-checks in the save file.",
        res_error="That did not work: %s. Details are in the log.",
        res_crash="The work stopped unexpectedly (code %s). The Companion keeps running; details are in the "
                  "log.",
        res_unclean="The Companion did not end normally last time. The log shows what happened last.",
        res_ui_error="Internal window error (%s). It was logged.",
        crash_blocked="WoW crashed, caused by the query %s. OmniView will never ask it again.",
        res_game_closed="WoW was closed.", res_auto="Automatic: doing everything after the game.",
        open_file="Open",
        c_ok="All fine", c_ok_sub="Waiting for the next game. Afterwards the Companion does everything by itself.",
        c_rec="WoW is running", c_rec_sub="OmniView is recording. After playing the Companion does the rest.",
        c_manual_sub="The automatic option is off. Turn it on under Advanced.",
        c_reading="Reading the save file …", c_wait="One moment …",
        c_size="The save file is getting big",
        c_size_sub="Older entries are safe in the archive. Shrinking prepares OmniView to take them out of the game file at the next login – this keeps the loading screen short and the file below the game's load limit. Nothing is lost.",
        c_size_running="It is shrunk automatically once WoW has fully closed. After you close it, WoW often keeps saving in the background for up to half a minute.",
        c_relief_ready_sub="%s events are archived. OmniView will offload them the next time you log in.",
        c_ready="Ready: you can start WoW",
        c_ready_relief_sub="Everything is done and backed up. At login the add-on itself clears %s already saved events out of the "
                           "game file to keep it small. You do not need to do anything.",
        c_wow_running="● WoW is running – OmniView is recording", c_wow_closed="○ WoW is closed",
        c_jobs="%d export(s) waiting", c_jobs_sub="Orders from the AI export in the game. One click creates the files.",
        c_reports="Error report ready", c_reports_sub="You can review the report.",
        c_error="Something went wrong", c_noinstall="No WoW installation found",
        c_noinstall_sub="Choose the game folder under Advanced.",
        c_auto_on="Automatic processing on", c_auto_off="Automatic processing off",
        c_saved="Last processed at %s",
        b_export="Create exports", b_shrink="Shrink now", b_report="Review report",
        paths_exports_title="Export files", paths_diagnostics_title="Diagnostic files",
        path_exports="AI text files, SQLite and ZIP", path_reports="Error reports",
        path_checks="Self checks", path_logs="Logs",
        export_names="Export file names",
        export_names_hint="Choose what the files are called. An empty field uses the default.",
        export_name_request="AI export from the game", export_name_full="Text file", export_name_sqlite="SQLite",
        export_name_save="Save",
        export_name_invalid="Up to 120 characters, without \\ / : * ? \" < > |. Placeholders: {date}, {time}, {period}, "
                            "{account}.",
        paths_data_title="Backups",
        paths_data_text="Your lossless backups live here. You can move them, e.g. to a larger drive. The Companion copies everything, compares every file and only then switches. The old folder stays until you delete it yourself.",
        path_backups="Backups and journal archive", path_backups_hint="Journal archive, history database, install backups. Do not delete.",
        path_vault="Combat log archive", path_vault_hint="Losslessly packed combat logs of every session. Do not delete.",
        path_cache="Temporary files", path_cache_hint="Rebuilt when needed. Safe to delete.",
        path_unavailable="Archive folder is currently unavailable.",
        path_default_hint="The default folder must be empty or contain exactly the same files.",
        path_empty_hint="The target folder must be empty.",
        path_move="Move folder …", path_move_confirm="Copy everything from\n%s\nto\n%s\n, check every file and then switch?\n\nWoW must be closed. The old folder is kept.",
        path_moved="Moved: %d files copied and checked. The old folder is kept until you delete it yourself: %s",
        path_move_wow="Close WoW first, then move.", path_open_old="Open old folder", busy_move_folder="Moving folder …",
        path_choose="Choose folder", path_default="Default", path_restart="The log folder takes effect next time the Companion starts.",
        b_log="Open log", b_folder="Export folder", b_advanced="Advanced ›", b_simple="‹ Simple view",
        live_title="Combat data while you are still playing",
        live_text="After each fight the Companion reads the new lines of the running combat log and prepares damage, healing, deaths "
                  "and single hits for the add-on. OmniView loads them by itself shortly after the fight, at the latest after "
                  "/reload. WoW must be writing the log (/combatlog) and needs one restart after the setup. "
                  "Without this switch the values arrive after you play.",
        vault_title="Back up the combat log losslessly",
        vault_text="After playing, the Companion packs every finished combat log file losslessly into the "
                   "combat log archive and verifies the copy. The originals in the Logs folder stay unchanged.",
        phase_farm_values="Updating the farm maps", phase_combatlog_vault="Backing up the combat log files",
        res_vault="Combat log backed up: %s new file(s), %s checked, none changed.",
        res_vault_deleted="Combat log: %s old original file(s) deleted (verified in the archive, restorable byte for byte at any time).",
        vault_delete="Delete originals in the Logs folder:",
        vault_delete_never="Never (copy only)", vault_delete_1="after 1 day", vault_delete_7="after 1 week",
        vault_delete_14="after 2 weeks", vault_delete_21="after 3 weeks", vault_delete_28="after 4 weeks",
        vault_delete_hint="Only files verified in the combat log archive are deleted, never while the game runs and never "
                          "the newest file. Every file can be restored byte for byte. If you use Warcraft Logs or similar, "
                          "choose “Never”.",
        vault_restore="Restore deleted combat logs", busy_combatlog_restore="Restoring combat logs …",
        res_restored="%s combat log file(s) restored byte for byte into the Logs folder.",
        vault_off_title="Stop backing up the combat log?",
        vault_off_text="Are you sure? Without the backup there is no access to combat data of this and earlier sessions "
                       "once the originals in the Logs folder are gone. You can switch it back on at any time.",
        res_vault_failed="Combat log: %s file(s) could not be verified and were not taken over.",
        startup_title="Start with Windows",
        startup_text="The Companion starts minimized at sign-in so the automatic option works after every game.",
        res_startup_on="Starts with Windows from now on.", res_startup_off="No longer starts with Windows.",
        startup_ask_title="Start with Windows?",
        startup_ask=("Should the Companion start with Windows? It then starts small in the taskbar when you sign in "
                     "and does everything after each game on its own, export orders after /reload included.\n\n"
                     "You can change this any time: \"Advanced ›\" at the bottom right, page \"Overview\", section "
                     "\"Do everything automatically after playing\", switch \"Start with Windows\"."),
        exp_format="What would you like to create?",
        exp_period="Period",
        exp_start="Create export",
        fmt_sqlite="SQLite database (recommended)",
        fmt_sqlite_text="Journal, archive and combat log in one database. Best for many questions and for AI that "
                        "can analyze files.",
        fmt_sqlite_tip="One file is created per WoW account. A new export for the same period replaces the old "
                       "file; other periods get their own files. WoW must be closed. The combat log is only "
                       "included if WoW wrote one.",
        fmt_text="Text file",
        fmt_text_text="Journal and archive as readable text for uploading to an AI. Without the combat log.",
        fmt_text_tip="One OMNIVIEW-AI/1 file is created per WoW account. A long period can get very large; a "
                     "short one is usually enough for a single question.",
        fmt_orders="Export orders from the game",
        fmt_orders_text="Files you ordered in the game under AI export. You already chose period and content there.",
        fmt_orders_tip="The game may not write files itself, so the Companion creates them on its own after "
                       "playing. You only need this here if automatic processing is turned off.",
        orders_waiting="%d export orders are waiting.",
        orders_none="No export order is waiting right now.",
        per_all="Everything",
        per_7="Last 7 days",
        per_30="Last 30 days",
        per_dates="Custom period …",
        per_change="Change …",
        ask_folder="Would you like to open the folder now?",
        db_auto_text="The Companion can create an up-to-date SQLite file by itself every time you finish playing. "
                     "The archive, combat log and farm maps stay up to date without it.",
        gauge_events="%s events in the save file",
        fb_report_wait="Creating the diagnostic report …",
        fb_report_missing="The save file could not be read. What you see above is sent.",
        export_names_tip="Plain text becomes the beginning of the name; the Companion adds date, period and account "
                         "identifier.\n\nFor your own pattern you can use these placeholders: {date}, {time}, {period}, "
                         "{account}. Example: {date} My export {account}\n\nThe account identifier and a limited period "
                         "are always part of the name so that different files never overwrite each other.",
        export_name_example="Example: %s",
        old_title="Old folders",
        old_button="Move old folders to the recycle bin",
        old_text="The Companion folders now have English names that fit every language. Their content was "
                 "copied and checked; the old folders are still next to them. Older Companion versions still "
                 "need them.",
        old_ask="The Companion folders now have English names that fit every language. All files were copied "
                "and checked.\n\nWould you like to move the old folders to the recycle bin?\n\nOlder Companion "
                "versions still need the old folders. If you choose No, they stay; you can find the button "
                "later under “Storage locations”.",
        old_moved="Folders renamed: %d files copied and checked.",
        old_failed="One folder keeps its old name for now. %s",
        old_removed="%d old folders are now in the recycle bin.",
        old_kept="An old folder could not be moved to the recycle bin. %s",
        busy_adopt_folders="Renaming and checking folders …",
        busy_recycle_folders="Checking old folders and moving them to the recycle bin …",
        busy_feedback_report="Creating the diagnostic report for your feedback …",
        two_backups="No data was changed. Please check the backup folders.",
        fatal="The Companion ran into an error and is closing. Details: %s"),
}


def system_lang():
    try:
        code = locale.getlocale()[0] or ""
    except ValueError:
        code = ""
    return "de" if code.lower().startswith(("de", "german")) else "en"


def size_text(n, lang):
    for unit, step in (("GB", 1 << 30), ("MB", 1 << 20)):
        if n >= step or unit == "MB":
            text = f"{n / step:.1f}" if n >= step / 10 else "0" if not n else "< 0.1"
            return (text.replace(".", ",") if lang == "de" else text) + " " + unit


def number(n, lang):
    text = f"{int(n):,}"
    return text.replace(",", ".") if lang == "de" else text


# Widgets in the look of the in-game window -----------------------------------------------------------------
def widgets(tk):
    class Button(tk.Label):
        STYLE = {"primary": ("accent", "dark", "accent_hi", "accent"), "default": ("card", "text", "hover", "border"),
                 "ghost": ("panel", "accent", "hover", "panel")}

        def __init__(self, parent, text, command, style="default", font=None, **kw):
            self.colors = [C[k] for k in self.STYLE[style]]
            bg, fg, _, border = self.colors
            super().__init__(parent, text=text, bg=bg, fg=fg, font=font, padx=16, pady=7, cursor="hand2",
                             highlightthickness=1, highlightbackground=border, highlightcolor=border, **kw)
            self.command, self.enabled = command, True
            self.bind("<Enter>", lambda _e: self.enabled and self.configure(bg=self.colors[2]))
            self.bind("<Leave>", lambda _e: self.paint())
            self.bind("<ButtonRelease-1>", self.click)

        def click(self, event):
            inside = 0 <= event.x < self.winfo_width() and 0 <= event.y < self.winfo_height()
            if self.enabled and inside and self.command:
                self.command()

        def paint(self):
            bg, fg, _, border = self.colors
            if self.enabled:
                self.configure(bg=bg, fg=fg, cursor="hand2", highlightbackground=border)
            else:
                self.configure(bg=C["card"], fg=C["disabled"], cursor="arrow", highlightbackground=C["line"])

        def set_enabled(self, on):
            self.enabled = bool(on)
            self.paint()

    class Toggle(tk.Canvas):
        def __init__(self, parent, value, command, bg):
            super().__init__(parent, width=46, height=24, bg=bg, highlightthickness=0, cursor="hand2")
            self.value, self.command = bool(value), command
            self.bind("<Button-1>", self.flip)
            self.draw()

        def flip(self, _e=None):
            self.value = not self.value
            self.draw()
            self.command(self.value)

        def draw(self):
            self.delete("all")
            fill = C["accent"] if self.value else C["track"]
            self.create_oval(1, 1, 23, 23, fill=fill, outline=fill)
            self.create_oval(23, 1, 45, 23, fill=fill, outline=fill)
            self.create_rectangle(12, 1, 34, 23, fill=fill, outline=fill)
            x = 34 if self.value else 12
            self.create_oval(x - 9, 3, x + 9, 21, fill=C["text"] if self.value else C["muted"], outline="")

    class Para(tk.Label):
        """Wrapping text that follows the width of its container."""

        def __init__(self, parent, text, fg=None, font=None, **kw):
            super().__init__(parent, text=text, bg=parent["bg"], fg=fg or C["muted"], font=font, justify="left",
                             anchor="w", **kw)
            self.wrapped = None
            self.bind("<Configure>", self.wrap)

        def wrap(self, e):
            width = max(e.width - 4, 100)
            if width != self.wrapped:       # each change lays the page out again
                self.wrapped = width
                self.configure(wraplength=width)

    class Scroll(tk.Frame):
        PAUSE = 40

        def __init__(self, parent, scrollbar):
            super().__init__(parent, bg=C["panel"])
            self.canvas = tk.Canvas(self, bg=C["panel"], highlightthickness=0, bd=0)
            self.bar = scrollbar(self, orient="vertical", command=self.canvas.yview, style="Dark.Vertical.TScrollbar")
            self.inner = tk.Frame(self.canvas, bg=C["panel"])
            self.window = self.canvas.create_window(0, 0, window=self.inner, anchor="nw")
            self.canvas.configure(yscrollcommand=self.bar.set)
            self.canvas.pack(side="left", fill="both", expand=True)
            self.bar.pack(side="right", fill="y")
            self.inner.bind("<Configure>", lambda _e: self.canvas.configure(scrollregion=self.canvas.bbox("all")))
            self.canvas.bind("<Configure>", self.resized)
            self.wide, self.wanted, self.timer, self.pause, self.since = None, None, None, self.PAUSE, 0

        def resized(self, e):
            """While the window is dragged the content follows with pauses; the last width always counts."""
            self.wanted = e.width
            if self.timer is None and self.wanted != self.wide:
                self.fit()

        def later(self):
            self.timer = None
            late = (time.monotonic() - self.since) * 1000 - self.pause
            self.pause = int(min(max(self.PAUSE, 3 * late), 200))      # a page with much on it follows less often
            if self.wanted != self.wide:
                self.fit()

        def fit(self):
            self.wide, self.since = self.wanted, time.monotonic()
            self.timer = self.after(self.pause, self.later)
            self.canvas.itemconfigure(self.window, width=self.wide)

        def destroy(self):
            if self.timer is not None:
                self.after_cancel(self.timer)
                self.timer = None
            super().destroy()

        def wheel(self, delta):
            if self.inner.winfo_height() > self.canvas.winfo_height():
                self.canvas.yview_scroll(int(-delta / 120) * 3, "units")

    class Tip(tk.Label):
        """A small info mark; its explanation appears while the mouse is over it."""

        def __init__(self, parent, text, font, width):
            super().__init__(parent, text="ⓘ", bg=parent["bg"], fg=C["accent"], font=font, cursor="question_arrow")
            self.words, self.font, self.width, self.window = text, font, width, None
            self.bind("<Enter>", self.open)
            self.bind("<Leave>", self.close)
            self.bind("<Destroy>", self.close)

        def open(self, _e=None):
            self.close()
            self.window = w = tk.Toplevel(self)
            w.withdraw()
            w.overrideredirect(True)
            tk.Label(w, text=self.words, bg=C["header"], fg=C["text"], font=self.font, justify="left",
                     wraplength=self.width, padx=10, pady=8, highlightthickness=1,
                     highlightbackground=C["border"]).pack()
            w.update_idletasks()
            x = min(self.winfo_rootx() + 18, self.winfo_screenwidth() - w.winfo_reqwidth() - 8)
            y = self.winfo_rooty() + self.winfo_height() + 4
            if y + w.winfo_reqheight() > self.winfo_screenheight():
                y = self.winfo_rooty() - w.winfo_reqheight() - 4
            w.geometry(f"+{x}+{y}")
            w.deiconify()

        def close(self, _e=None):
            if self.window is not None:
                window, self.window = self.window, None
                window.destroy()

    return Button, Toggle, Para, Scroll, Tip


class App:
    PAGES = ("start", "exports", "save", "storage", "reports", "help")

    def __init__(self, root, unclean=False):
        import tkinter as tk
        from tkinter import ttk
        import core
        import tasks
        self.tk, self.ttk, self.core, self.tasks = tk, ttk, core, tasks
        self.Button, self.Toggle, self.Para, self.Scroll, self.Tip = widgets(tk)
        self.root = root
        self.state = core.load_state()
        # used before, never chose a mode, not told yet: see announce_sqlite_default
        self.sqlite_notice = ("last_after_game" in self.state and "sqlite_auto" not in self.state
                              and "sqlite_default" not in self.state)
        if not self.sqlite_notice and "sqlite_default" not in self.state:
            self.remember(sqlite_default="manual")
        self.events = queue.Queue()
        self.runner = tasks.Runner(self.events, logs=applog.LOGS)
        self.watcher = tasks.Watcher(self.events)
        self.watchdog = applog.Watchdog()
        self.running = None
        self.installs = None
        self.game = None
        self.files = None
        self.over = None
        self.over_error = None
        self.usage = None
        self.results = {}
        self.history = []
        self.page = "start"
        self.cover = cover.Cover(root)
        self.built = None                  # the view the window was last built for
        self.mode = "full" if "--advanced" in sys.argv else "compact"
        self.alert = None
        self.report_paths = self.unseen_reports()
        self.pending = None
        self.diagnostic_requested = False
        self.diagnostic_after_exit_pending = unclean
        self.after_game_timer = None
        self.live_timer, self.live_seen = None, None
        self.live_size, self.live_started = None, float("-inf")
        self.save_timer, self.save_seen, self.save_due, self.auto_orders = None, None, False, False
        self.update_info, self.update_asked, self.update_manual = None, False, False
        self.update_state, self.update_at = "idle", None  # idle, busy, done, failed
        self.beat_timer = None
        self.live_runner = tasks.Runner(self.events, logs=applog.LOGS)
        self.logout_due = False
        self.seen_game_state = False
        self.after_progress = None
        self.after_game_active = False
        self.old_folders = 0
        self.feedback_ready = None
        self.spin = 0
        root.report_callback_exception = self.callback_error
        self.scale = max(root.winfo_fpixels("1i") / 96.0, 1.0)
        self.fonts()
        self.style()
        self.build()
        if unclean:
            self.note("warn", self.t("res_unclean"))
        tasks.background(self.events, "installs", core.find_installs, list(self.state.get("extra", [])))
        self.watcher.start()
        self.watchdog.start()
        self.pump_timer = root.after(100, self.pump)

    def brand_label(self, parent, height):
        """R4-116 (owner 14.12.2026): the real OmniView wordmark (from the add-on's Media/Wordmark.tga); the
        text stays as fallback where the picture cannot be loaded."""
        tk = self.tk
        try:
            base = Path(getattr(sys, "_MEIPASS", Path(__file__).resolve().parent)) / "Wordmark.png"
            image = tk.PhotoImage(master=self.root, file=str(base))
            step = max(1, round(image.height() / max(1, self.px(height))))
            image = image.subsample(step, step)
            self.brand_images = getattr(self, "brand_images", []) + [image]
            return tk.Label(parent, image=image, bg=C["header"], bd=0)
        except Exception as exc:  # noqa: BLE001 - never stop the window for a picture
            log.warning("wordmark: %s", exc)
            return tk.Label(parent, text="OMNIVIEW", bg=C["header"], fg=C["accent"], font=self.f_tag)

    # basics
    def lang(self):
        choice = self.state.get("lang", "auto")
        return choice if choice in TEXT else system_lang()

    def t(self, key):
        return TEXT[self.lang()][key]

    def px(self, n):
        return int(round(n * self.scale))

    def crash_check(self):
        """R4-106: after the game, a crash report naming an OmniView query puts it on the never-ask list."""
        try:
            import crash_guard
            state = {"crash_scan": self.state.get("crash_scan", 0), "crash_blocked": self.state.get("crash_blocked", [])}
            new = crash_guard.check(self.game, state)
        except Exception as exc:  # the guard must never stop the Companion
            log.warning("crash check: %s", exc)
            return
        self.remember(crash_scan=state["crash_scan"], crash_blocked=state.get("crash_blocked", []))
        if new:
            log.warning("crash report names queries: %s", ", ".join(new))
            self.note("warn", self.t("crash_blocked") % ", ".join(new))

    def remember(self, **changes):
        """Writes only these keys; the work process writes the order bookkeeping into the same file."""
        fresh = self.core.load_state()
        fresh.update(changes)
        self.core.save_state(fresh)
        self.state.update(changes)

    def fonts(self):
        self.f_body = ("Segoe UI", 10)
        self.f_small = ("Segoe UI", 9)
        self.f_bold = ("Segoe UI Semibold", 10)
        self.f_card = ("Segoe UI Semibold", 12)
        self.f_title = ("Segoe UI Semibold", 18)
        self.f_big = ("Segoe UI Semibold", 20)
        self.f_brand = ("Segoe UI Semibold", 15)
        self.f_tag = ("Segoe UI Semibold", 8)

    def style(self):
        st = self.ttk.Style(self.root)
        st.theme_use("clam")
        st.configure("Dark.Treeview", background=C["card"], fieldbackground=C["card"], foreground=C["text"],
                     bordercolor=C["line"], lightcolor=C["card"], darkcolor=C["card"], rowheight=self.px(26),
                     font=self.f_body)
        st.map("Dark.Treeview", background=[("selected", C["accent_dim"])], foreground=[("selected", C["text"])])
        st.configure("Dark.Treeview.Heading", background=C["header"], foreground=C["muted"], bordercolor=C["line"],
                     lightcolor=C["header"], darkcolor=C["header"], relief="flat", font=self.f_bold)
        st.map("Dark.Treeview.Heading", background=[("active", C["hover"])])
        st.layout("Dark.Treeview", [("Treeview.treearea", {"sticky": "nswe"})])
        st.configure("Dark.Vertical.TScrollbar", background=C["card"], troughcolor=C["panel"], bordercolor=C["panel"],
                     lightcolor=C["card"], darkcolor=C["card"], arrowcolor=C["muted"], gripcount=0)
        st.map("Dark.Vertical.TScrollbar", background=[("active", C["hover"])])
        st.configure("Dark.TCombobox", fieldbackground=C["card"], background=C["card"], foreground=C["text"],
                     arrowcolor=C["accent"], bordercolor=C["border"], lightcolor=C["card"], darkcolor=C["card"],
                     selectbackground=C["card"], selectforeground=C["text"], padding=self.px(5))
        st.map("Dark.TCombobox", fieldbackground=[("readonly", C["card"])], foreground=[("readonly", C["text"])],
               selectbackground=[("readonly", C["card"])], selectforeground=[("readonly", C["text"])])
        self.root.option_add("*TCombobox*Listbox.background", C["card"])
        self.root.option_add("*TCombobox*Listbox.foreground", C["text"])
        self.root.option_add("*TCombobox*Listbox.selectBackground", C["accent_dim"])
        self.root.option_add("*TCombobox*Listbox.font", self.f_body)

    def callback_error(self, kind, value, tb):
        import traceback
        log.error("window callback failed: %s", "".join(traceback.format_exception(kind, value, tb)))
        try:
            self.note("error", self.t("res_ui_error") % kind.__name__)
        except Exception:  # noqa: BLE001 - never raise from the error handler
            log.exception("could not show the window error")

    # layout
    def build(self):
        self.cover.hold(whole=True)
        for child in self.root.winfo_children():
            child.destroy()
        self.root.title("OmniView Companion")
        self.root.configure(bg=C["panel"])
        self.task_buttons = []
        self.slots = {}
        self.root.unbind_all("<MouseWheel>")
        if self.mode == "compact":
            self.root.minsize(1, 1)
            if self.root.state() == "zoomed":
                self.root.state("normal")
            self.resizable(False)
            self.build_compact()
            self.root.geometry("")
        else:
            self.resizable(True)
            # the size first: else every text wraps once for a tiny window and again for the real one. A rebuild of the
            # full view (other language, other folder) leaves the window as the user has sized it.
            if self.built != "full":
                self.root.geometry(f"{self.px(1060)}x{self.px(740)}")
            self.root.minsize(self.px(900), self.px(580))
            self.build_full()
        self.built = self.mode

    def resizable(self, on):
        """Tk makes a whole new window for this, even when nothing changes: white for a moment and without the dark
        title bar. So only on a change, out of sight, and Windows then gets its settings again."""
        if bool(self.root.resizable()[0]) == on:
            return
        hidden = self.cover.hidden and self.root.state() == "normal"
        if hidden:
            self.root.withdraw()
        self.root.resizable(on, on)
        dark_title_bar(self.root)
        if hidden:
            self.cover.hide(True)
            self.root.deiconify()

    def set_mode(self, mode):
        self.mode = mode
        log.info("view %s", mode)
        self.build()

    # the small window ---------------------------------------------------------------------------------------
    def build_compact(self):
        tk = self.tk
        w = self.px(470)
        frame = tk.Frame(self.root, bg=C["panel"])
        frame.pack(fill="both", expand=True)
        tk.Frame(frame, bg=C["panel"], width=w, height=0).pack()  # fixes the width of the small window
        head = tk.Frame(frame, bg=C["header"])
        head.pack(fill="x")
        self.brand_label(head, 26).pack(side="left", padx=(self.px(16), self.px(6)), pady=self.px(10))
        tk.Label(head, text="Companion", bg=C["header"], fg=C["text"], font=self.f_card).pack(side="left")
        self.lang_switch(head, short=True).pack(side="right", padx=self.px(10))
        self.Button(head, self.t("fb_button"), lambda: self.open_feedback(), "ghost", self.f_small).pack(side="right")
        tk.Frame(frame, bg=C["accent"], height=self.px(2)).pack(fill="x")
        self.update_bar = tk.Frame(frame, bg=C["panel"])
        self.update_bar.pack(fill="x", padx=self.px(16))
        self.render_update()

        body = tk.Frame(frame, bg=C["card"], highlightthickness=1, highlightbackground=C["line"])
        body.pack(fill="x", padx=self.px(16), pady=(self.px(16), self.px(4)))
        size = self.px(60)
        self.c_icon = tk.Canvas(body, width=size, height=size, bg=C["card"], highlightthickness=0)
        self.c_icon.pack(side="left", anchor="n", padx=(self.px(14), 0), pady=self.px(13))
        words = tk.Frame(body, bg=C["card"])
        words.pack(side="left", fill="x", expand=True, padx=self.px(12), pady=self.px(12))
        # 14.12.2026 (owner): text is never cut; long headings wrap
        self.c_head = tk.Label(words, bg=C["card"], fg=C["text"], font=("Segoe UI Semibold", 15), anchor="w",
                               justify="left", wraplength=w - size - self.px(90))
        self.c_head.pack(fill="x")
        self.c_sub = tk.Label(words, bg=C["card"], fg=C["muted"], font=self.f_small, anchor="w", justify="left",
                              wraplength=w - size - self.px(90))
        self.c_sub.pack(fill="x", pady=(self.px(3), 0))
        self.after_bar = self.ttk.Progressbar(words, mode="determinate")
        # QA-001: the bar of the detailed view belongs to the warning about the save file
        self.c_gauge_box = tk.Frame(words, bg=C["card"])
        self.c_gauge = tk.Canvas(self.c_gauge_box, height=self.px(14), width=1, bg=C["card"], highlightthickness=0)
        self.c_gauge.pack(fill="x", pady=(self.px(8), self.px(4)))
        self.c_gauge.bind("<Configure>", lambda _e: self.paint_gauge(self.c_gauge))
        self.c_gauge_value = tk.Label(self.c_gauge_box, bg=C["card"], fg=C["text"], font=self.f_bold, anchor="w")
        self.c_gauge_value.pack(fill="x")
        self.c_gauge_legend = tk.Label(self.c_gauge_box, bg=C["card"], fg=C["muted"], font=self.f_small, anchor="w",
                                       justify="left", wraplength=w - size - self.px(90))
        self.c_gauge_legend.pack(fill="x")

        self.c_wow = tk.Label(frame, bg=C["panel"], fg=C["muted"], font=self.f_bold, anchor="w")
        self.c_wow.pack(fill="x", padx=self.px(18), pady=(self.px(10), 0))
        status = tk.Frame(frame, bg=C["panel"])
        status.pack(fill="x", padx=self.px(18), pady=(self.px(6), 0))
        self.c_auto = tk.Label(status, bg=C["panel"], fg=C["muted"], font=self.f_small, anchor="w")
        self.c_auto.pack(side="left")
        self.c_saved = tk.Label(status, bg=C["panel"], fg=C["muted"], font=self.f_small, anchor="e")
        self.c_saved.pack(side="right")

        self.c_actions = tk.Frame(frame, bg=C["panel"])
        self.c_actions.pack(fill="x", padx=self.px(18), pady=(self.px(12), 0))

        tk.Frame(frame, bg=C["line"], height=1).pack(fill="x", pady=(self.px(12), 0))
        foot = tk.Frame(frame, bg=C["header"])
        foot.pack(fill="x")
        self.c_last = tk.Label(foot, bg=C["header"], fg=C["muted"], font=self.f_small, anchor="w")
        self.c_last.pack(side="left", fill="x", expand=True, padx=(self.px(14), 0), pady=self.px(6))
        self.Button(foot, self.t("b_advanced"), lambda: self.set_mode("full"), "ghost", self.f_small).pack(
            side="right", padx=(0, self.px(8)))
        self.Button(foot, self.t("b_folder"), lambda: self.open_folder(self.core.output_folder("exports", self.state)), "ghost", self.f_small).pack(
            side="right")
        frame.update_idletasks()
        self.c_actions_key = None
        self.render_compact()

    def after_game_pending(self):
        return self.after_game_timer is not None or (self.pending is not None and self.pending[0] == "after_game")

    def after_status(self):
        phase, completed, total, *meter = self.after_progress
        headline = self.t("phase_" + phase)
        sub = self.t("after_step") % (completed, total)
        if phase in ("backup", "upgrade") and meter[1]:
            sub += " · " + self.t("after_" + phase) % (meter[0] * 100 // meter[1])
        return headline, sub

    def compact_state(self):
        """(icon, headline, sub, colour, actions) of the small window, most important first."""
        o, t = self.over, self.t
        busy = self.runner.current or ("after_game" if self.after_game_active else None)
        if busy == "after_game" and self.after_progress:
            headline, sub = self.after_status()
            return "busy", headline, sub, C["accent"], []
        if busy:
            return "busy", t("busy_" + busy), t("c_wait"), C["accent"], []
        if self.running is None and self.game:
            return "idle", t("wow_unknown"), t("c_wait"), C["muted"], []
        if self.after_game_pending():
            return "busy", t("busy_after_game_wait"), t("c_wait"), C["accent"], []
        if self.alert:
            return "error", t("c_error"), self.alert, C["danger"], [(t("b_log"), self.open_log)]
        if self.installs is not None and not self.installs and not self.game:
            return "warn", t("c_noinstall"), t("c_noinstall_sub"), C["warning"], []
        # owner 12.12.2026: a report never blocks the state. Without a receiver nothing can be sent, so the
        # compact window does not mention local reports at all (they stay in the report folder).
        if self.report_paths and self.can_send():
            path = self.report_paths[0]
            return "warn", t("c_reports"), t("c_reports_sub"), C["warning"], [
                (t("b_report"), lambda: self.open_report(path))]
        ready = bool(o and o.get("relief_ready"))
        if ready and self.running is False:
            # R3-23 (owner 13.12.2026): say plainly that the user can play; the prepared relief is a detail
            return "ok", t("c_ready"), t("c_ready_relief_sub") % number(o["pending_relief"], self.lang()), C["accent"], []
        if o and self.big(o) and not ready:
            if self.running:
                return "warn", t("c_size"), t("c_size_running"), C["warning"], []
            return "warn", t("c_size"), t("c_size_sub"), C["warning"], [
                (t("b_shrink"), lambda: self.start("relieve", game=str(self.game)))]
        if o and o["jobs"] and not self.running:
            return "warn", t("c_jobs") % o["jobs"], t("c_jobs_sub"), C["accent"], [
                (t("b_export"), lambda: self.start("orders", game=str(self.game), lang=self.lang()))]
        auto = self.state.get("auto_archive", True)
        if self.running:
            return "rec", t("c_rec"), t("c_rec_sub") if auto else t("c_manual_sub"), C["accent"], []
        if o is None and self.game and not self.over_error:
            return "idle", t("c_reading"), t("c_wait"), C["muted"], []
        if self.over_error:
            return "error", t("c_error"), self.over_error, C["danger"], [(t("b_log"), self.open_log)]
        if self.running is False:
            return "ok", t("c_ready"), t("c_ok_sub") if auto else t("c_manual_sub"), C["accent"], []
        return "ok", t("c_ok"), t("c_ok_sub") if auto else t("c_manual_sub"), C["accent"], []

    def wow_line(self):
        """R3-23: the game state is always visible in the small window, whatever the headline says."""
        if self.running is None:
            return self.t("wow_unknown"), C["muted"]
        return (self.t("c_wow_running"), C["accent"]) if self.running else (self.t("c_wow_closed"), C["muted"])

    def render_compact(self):
        if self.mode != "compact" or not getattr(self, "c_icon", None) or not self.c_icon.winfo_exists():
            return
        tk = self.tk
        icon, head, sub, color, actions = self.compact_state()
        self.c_head.configure(text=head, fg=color if icon in ("warn", "error") else C["text"])
        self.c_sub.configure(text=sub)
        self.render_after_progress()
        if self.over and head == self.t("c_size"):
            lang = self.lang()
            self.c_gauge_value.configure(text=self.t("gauge_events") % number(self.over["in_file"], lang),
                                         fg=self.load_color(self.over))
            self.c_gauge_legend.configure(text=self.t("gauge_legend") % number(self.over["keep"], lang))
            self.c_gauge_box.pack(fill="x")
            self.paint_gauge(self.c_gauge)
        else:
            self.c_gauge_box.pack_forget()
        c, s = self.c_icon, self.px(60)
        c.delete("all")
        m = self.px(4)
        if icon == "busy":
            c.create_oval(m, m, s - m, s - m, outline=C["track"], width=self.px(4))
            c.create_arc(m, m, s - m, s - m, start=-self.spin * 24, extent=110, style="arc", outline=C["accent"],
                         width=self.px(4))
        else:
            c.create_oval(m, m, s - m, s - m, outline=color, width=self.px(3))
            if icon == "ok":
                c.create_line(s * 0.30, s * 0.52, s * 0.44, s * 0.66, s * 0.71, s * 0.36, fill=color,
                              width=self.px(4), capstyle="round", joinstyle="round")
            elif icon == "rec":
                r = s * (0.16 + 0.03 * (1 if (self.spin // 8) % 2 else 0))
                c.create_oval(s / 2 - r, s / 2 - r, s / 2 + r, s / 2 + r, fill=color, outline="")
            elif icon in ("warn", "error"):
                c.create_text(s / 2, s / 2, text="!", fill=color, font=("Segoe UI Semibold", 22))
        wow_text, wow_color = self.wow_line()
        self.c_wow.configure(text=wow_text, fg=wow_color)
        automatic = self.state.get("auto_archive", True)
        self.c_auto.configure(text=self.t("c_auto_on" if automatic else "c_auto_off"),
                              fg=C["accent"] if automatic else C["muted"])
        last = self.state.get("last_after_game")
        self.c_saved.configure(text=self.t("c_saved") % last if last else "")
        key = (icon, head, tuple(self.report_paths[:1]), tuple(label for label, _ in actions))
        if key != self.c_actions_key:
            self.c_actions_key = key
            for child in self.c_actions.winfo_children():
                child.destroy()
            for i, (label, command) in enumerate(actions):
                self.Button(self.c_actions, label, command, "primary" if i == 0 else "default", self.f_bold).pack(
                    side="left", padx=(0, self.px(8)))
            if not actions:
                tk.Frame(self.c_actions, bg=C["panel"], height=1).pack()
        self.c_last.configure(text=self.t("version") % applog.VERSION)

    def can_send(self):
        import feedback
        return bool(feedback.endpoint(self.state))

    def open_log(self):
        self.alert = None
        self.open_path(applog.LOG)
        self.render_compact()

    def open_report(self, filename):
        import feedback
        from report_delivery import diagnosis, report_words

        path = Path(filename)
        endpoint = feedback.endpoint(self.state)
        if not endpoint:
            self.open_path(path)
            if filename in self.report_paths:
                self.report_paths.remove(filename)
            seen = dict(self.state.get("viewed_reports", {}))
            seen[path.name] = True
            self.remember(viewed_reports=seen)
            self.render_compact()
            return
        try:
            kind, words = report_words(path)
            report = diagnosis(path)
        except (ValueError, OSError) as exc:
            self.note("error", str(exc))
            return
        self.open_feedback(kind, words, report=report, report_name=path.name)

    def open_feedback(self, kind="bug", words="", *, report=None, report_name=None):
        """R4-114: one window: type, own words, log yes/no, the exact text below; one click sends."""
        import feedback
        from report_delivery import endpoint_host

        tk = self.tk
        endpoint = feedback.endpoint(self.state)
        try:
            host = endpoint_host(endpoint) if endpoint else None
        except ValueError:
            host = None
        modal = tk.Toplevel(self.root, bg=C["panel"])
        modal.title(self.t("fb_title"))
        modal.transient(self.root)
        pad = self.px(14)
        choice = tk.StringVar(value=kind if kind in feedback.KINDS else "bug")
        row = tk.Frame(modal, bg=C["panel"])
        row.pack(fill="x", padx=pad, pady=(pad, 0))
        for k in feedback.KINDS:
            tk.Radiobutton(row, text=self.t("fb_kind_" + k), variable=choice, value=k, bg=C["panel"], fg=C["text"],
                           selectcolor=C["card"], activebackground=C["panel"], activeforeground=C["text"],
                           font=self.f_body, command=lambda: refresh()).pack(side="left", padx=(0, pad))
        self.Para(modal, self.t("fb_text")).pack(fill="x", padx=pad, pady=(self.px(8), self.px(4)))
        text = tk.Text(modal, width=70, height=5, wrap="word", bg=C["card"], fg=C["text"], insertbackground=C["text"],
                       relief="flat", font=self.f_body)
        text.insert("1.0", words or "")
        text.pack(fill="x", padx=pad)
        with_log = tk.BooleanVar(value=True)
        current = {"payload": "", "diagnostic": None, "state": "waiting"}
        tk.Checkbutton(modal, text=self.t("fb_log"), variable=with_log, bg=C["panel"], fg=C["text"],
                       selectcolor=C["card"], activebackground=C["panel"], activeforeground=C["text"],
                       font=self.f_small, wraplength=self.px(560), justify="left", anchor="w",
                       command=lambda: refresh()).pack(fill="x", padx=pad, pady=(self.px(6), 0))
        self.Para(modal, (self.t("send_destination") % host) if host else self.t("fb_none")).pack(
            fill="x", padx=pad, pady=(self.px(8), 0))
        self.Para(modal, self.t("fb_preview")).pack(fill="x", padx=pad, pady=(self.px(6), self.px(4)))
        preview = tk.Text(modal, width=70, height=12, wrap="word", bg=C["card"], fg=C["muted"], relief="flat",
                          font=self.f_small)
        preview.pack(fill="both", expand=True, padx=pad)

        def refresh(_event=None):
            current["payload"] = feedback.build(choice.get(), text.get("1.0", "end"), with_log=with_log.get(),
                                                report=report, diagnostic=current["diagnostic"])
            waiting = with_log.get() and current["state"] == "waiting"
            status.configure(text=self.t("fb_report_wait") if waiting else
                             self.t("fb_report_missing") if with_log.get() and current["state"] == "missing" else "")
            submit.set_enabled(not waiting)
            preview.configure(state="normal")
            preview.delete("1.0", "end")
            preview.insert("1.0", current["payload"])
            preview.configure(state="disabled")

        # The tick is enough: the report is built in the work process and shown here before it is sent.
        def ready(data):
            current.update(diagnostic=data, state="ready" if data else "missing")
            if modal.winfo_exists():
                refresh()

        def request():
            if not modal.winfo_exists() or current["state"] != "waiting":
                return
            if with_log.get() and not self.runner.current and not self.after_game_pending():
                self.feedback_ready = ready
                self.start("feedback_report", game=str(self.game) if self.game else None)
            else:
                modal.after(300, request)

        def confirm():
            refresh()
            if with_log.get() and current["state"] == "waiting":
                return
            if endpoint and feedback.too_large(current["payload"]):
                self.tell(self.t("fb_title"), self.t("fb_large"), error=True)
                return
            if not endpoint:
                dest = feedback.save(current["payload"], self.core.output_folder("reports", self.state),
                                     self.lang())
                modal.destroy()
                self.result("reports", "ok", self.t("fb_saved"),
                            [(self.t("open_folder"), lambda: self.open_folder(dest.parent))])
                return
            if self.runner.current:
                self.tell(self.t("fb_title"), self.t("wait_busy"), error=True)
                return
            modal.destroy()
            self.start("send_report", report_name=report_name or "", endpoint=endpoint, preview=current["payload"])

        status = tk.Label(modal, bg=C["panel"], fg=C["muted"], font=self.f_small, anchor="w")
        status.pack(side="left", padx=pad, pady=pad)
        submit = self.Button(modal, self.t("fb_send") if endpoint else self.t("fb_save"), confirm, "primary")
        submit.pack(side="right", padx=pad, pady=pad)
        text.bind("<KeyRelease>", refresh)
        refresh()
        request()
        modal.bind("<Escape>", lambda _: modal.destroy())
        modal.grab_set()
        text.focus_set()

    def done_send_report(self, result):
        self.report_paths = [p for p in self.report_paths if Path(p).name != result["name"]]
        self.result("reports", "ok", self.t("fb_sent"))
        self.tell(self.t("fb_title"), self.t("fb_sent"))

    def tell(self, title, text, error=False):
        """R4-128 (owner 14.12.2026: sent twice because nothing visibly happened): a clear window after sending."""
        if getattr(self, "quiet_dialogs", False):
            return
        try:
            from tkinter import messagebox
            (messagebox.showerror if error else messagebox.showinfo)(title, text, parent=self.root)
        except Exception as exc:  # noqa: BLE001 - a missing window must not stop the Companion
            log.warning("dialog: %s", exc)

    # the detailed window ------------------------------------------------------------------------------------
    def build_full(self):
        tk = self.tk

        header = tk.Frame(self.root, bg=C["header"], height=self.px(70))
        header.pack(side="top", fill="x")
        header.pack_propagate(False)
        tk.Frame(self.root, bg=C["border"], height=1).pack(side="top", fill="x")
        self.update_bar = tk.Frame(self.root, bg=C["panel"])
        self.update_bar.pack(side="top", fill="x", padx=self.px(20))
        # QA-007: only the wordmark on the left, "Companion" in the middle, shared buttons and WoW state right
        brand = self.brand_label(header, 34)
        brand.pack(side="left", padx=self.px(20))
        right = tk.Frame(header, bg=C["header"])
        right.pack(side="right", padx=(0, self.px(14)))
        # QA-013: feedback and language sit in the same corner as in the simple view
        self.lang_switch(right, short=True).pack(side="right", padx=(self.px(4), 0))
        self.Button(right, self.t("fb_button"), lambda: self.open_feedback(), "ghost", self.f_small).pack(side="right")
        pill = tk.Frame(right, bg=C["card"], highlightthickness=1, highlightbackground=C["line"])
        pill.pack(side="right", padx=(0, self.px(10)))
        self.dot = tk.Canvas(pill, width=self.px(14), height=self.px(14), bg=C["card"], highlightthickness=0)
        self.dot.pack(side="left", padx=(self.px(12), self.px(6)))
        self.wow_label = tk.Label(pill, bg=C["card"], fg=C["text"], font=self.f_bold)
        self.wow_label.pack(side="left", padx=(0, self.px(14)), pady=self.px(6))
        name = tk.Label(header, text="Companion", bg=C["header"], fg=C["text"], font=self.f_brand)
        self.header_parts = (brand, name, right)

        def center(_event=None):
            if not (brand.winfo_exists() and name.winfo_exists() and right.winfo_exists()):
                return  # the view is being rebuilt
            left = brand.winfo_x() + brand.winfo_width() + self.px(12)
            free = right.winfo_x() - self.px(12) - name.winfo_reqwidth()
            name.place(x=max(left, min((header.winfo_width() - name.winfo_reqwidth()) // 2, free)), rely=.5, anchor="w")

        for part in (header, right, brand):
            part.bind("<Configure>", center, add="+")

        status = tk.Frame(self.root, bg=C["header"], height=self.px(40))
        status.pack(side="bottom", fill="x")
        status.pack_propagate(False)
        tk.Frame(self.root, bg=C["line"], height=1).pack(side="bottom", fill="x")
        self.spinner = tk.Canvas(status, width=self.px(16), height=self.px(16), bg=C["header"], highlightthickness=0)
        self.spinner.pack(side="left", padx=(self.px(14), self.px(6)))
        self.busy_label = tk.Label(status, bg=C["header"], fg=C["text"], font=self.f_small)
        self.busy_label.pack(side="left")
        self.after_bar = self.ttk.Progressbar(status, mode="determinate", length=self.px(90))
        self.Button(status, self.t("b_simple"), lambda: self.set_mode("compact"), "ghost", self.f_small).pack(
            side="right", padx=(0, self.px(8)))
        self.last_label = tk.Label(status, bg=C["header"], fg=C["muted"], font=self.f_small, anchor="e")
        self.last_label.pack(side="right", padx=self.px(14))

        side = tk.Frame(self.root, bg=C["side"], width=self.px(210))
        side.pack(side="left", fill="y")
        side.pack_propagate(False)
        tk.Frame(self.root, bg=C["line"], width=1).pack(side="left", fill="y")
        self.nav = {}
        tk.Frame(side, bg=C["side"], height=self.px(14)).pack()
        for page in self.PAGES:
            item = tk.Frame(side, bg=C["side"], cursor="hand2")
            item.pack(fill="x")
            bar = tk.Frame(item, bg=C["side"], width=self.px(3))
            bar.pack(side="left", fill="y")
            label = tk.Label(item, text=self.t("nav_" + page), bg=C["side"], fg=C["muted"], font=self.f_bold,
                             anchor="w", padx=self.px(16), pady=self.px(9))
            label.pack(side="left", fill="x", expand=True)
            badge = tk.Label(item, text="", bg=C["side"], fg=C["dark"], font=self.f_tag, padx=self.px(6))
            badge.pack(side="right", padx=self.px(12))
            for w in (item, label, bar):
                w.bind("<Button-1>", lambda _e, p=page: self.show(p))
                w.bind("<Enter>", lambda _e, p=page: self.paint_nav(p, True))
                w.bind("<Leave>", lambda _e, p=page: self.paint_nav(p, False))
            self.nav[page] = (item, bar, label, badge)
        foot = tk.Frame(side, bg=C["side"])
        foot.pack(side="bottom", fill="x", pady=self.px(14))
        tk.Label(foot, text=self.t("version") % applog.VERSION, bg=C["side"], fg=C["disabled"],
                 font=self.f_small).pack(anchor="w", padx=self.px(16))

        body = tk.Frame(self.root, bg=C["panel"])
        body.pack(side="left", fill="both", expand=True)
        self.pages = {}
        for page in self.PAGES:
            scroll = self.Scroll(body, self.ttk.Scrollbar)
            self.pages[page] = scroll
            getattr(self, "page_" + page)(scroll.inner)
        self.root.bind_all("<MouseWheel>", lambda e: self.pages[self.page].wheel(e.delta))
        self.show(self.page)
        self.render()

    def paint_nav(self, page, hover=False):
        item, bar, label, badge = self.nav[page]
        active = page == self.page
        bg = C["card"] if active else (C["hover"] if hover else C["side"])
        for w in (item, label):
            w.configure(bg=bg)
        badge.configure(bg=badge.cget("bg") if badge.cget("text") else bg)
        bar.configure(bg=C["accent"] if active else bg)
        label.configure(fg=C["text"] if active or hover else C["muted"])

    def show(self, page):
        if self.mode == "compact":
            return
        if page != self.page:
            self.cover.hold()
        self.page = page
        # only the page in front takes part in the layout; all six made every step of a resize slow
        for name, scroll in self.pages.items():
            if name != page:
                scroll.place_forget()
        self.pages[page].place(relx=0, rely=0, relwidth=1, relheight=1)
        self.pages[page].canvas.yview_moveto(0)
        for p in self.PAGES:
            self.paint_nav(p)
        if page == "storage" and self.usage is None and self.game and not self.runner.current:
            self.measure_storage()

    # building blocks
    def head(self, parent, title, intro=None):
        tk = self.tk
        tk.Label(parent, text=title, bg=C["panel"], fg=C["text"], font=self.f_title, anchor="w").pack(
            fill="x", padx=self.px(28), pady=(self.px(22), self.px(4)))
        if intro:
            self.Para(parent, intro, font=self.f_body).pack(fill="x", padx=self.px(28), pady=(0, self.px(10)))

    def card(self, parent, title=None, text=None, side=None):
        tk = self.tk
        outer = tk.Frame(parent, bg=C["card"], highlightthickness=1, highlightbackground=C["line"])
        if side is None:
            outer.pack(fill="x", padx=self.px(28), pady=self.px(8))
        inner = tk.Frame(outer, bg=C["card"])
        inner.pack(fill="both", expand=True, padx=self.px(18), pady=self.px(14))
        if title:
            tk.Label(inner, text=title, bg=C["card"], fg=C["text"], font=self.f_card, anchor="w").pack(fill="x")
        if text:
            self.Para(inner, text, font=self.f_body).pack(fill="x", pady=(self.px(4), 0))
        return outer, inner

    def actions(self, parent):
        row = self.tk.Frame(parent, bg=parent["bg"])
        row.pack(fill="x", pady=(self.px(12), 0))
        return row

    def task_button(self, row, key, command, style="primary"):
        b = self.Button(row, self.t(key), command, style, self.f_bold)
        b.pack(side="left", padx=(0, self.px(8)))
        self.task_buttons.append(b)
        return b

    def slot(self, parent, key):
        frame = self.tk.Frame(parent, bg=parent["bg"])
        frame.pack(fill="x", pady=(self.px(8), 0))
        self.slots.setdefault(key, []).append(frame)
        return frame

    def switch(self, parent, title, text, value, command):
        tk = self.tk
        row = tk.Frame(parent, bg=parent["bg"])
        row.pack(fill="x", pady=(self.px(10), 0))
        toggle = self.Toggle(row, value, command, parent["bg"])
        toggle.pack(side="left", anchor="n", pady=self.px(2))
        words = tk.Frame(row, bg=parent["bg"])
        words.pack(side="left", fill="x", expand=True, padx=(self.px(12), 0))
        tk.Label(words, text=title, bg=parent["bg"], fg=C["text"], font=self.f_bold, anchor="w").pack(fill="x")
        self.Para(words, text, font=self.f_small).pack(fill="x")
        return toggle

    def tree(self, parent, columns, height):
        ttk = self.ttk
        tree = ttk.Treeview(parent, columns=[c for c, _, _ in columns], show="headings", height=height,
                            style="Dark.Treeview", selectmode="browse")
        for col, title, width in columns:
            tree.heading(col, text=title, anchor="w")
            tree.column(col, width=self.px(width), anchor="w", stretch=True)
        tree.pack(fill="x", pady=(self.px(10), 0))
        return tree

    # pages
    def page_start(self, p):
        tk = self.tk
        self.head(p, self.t("start_title"), self.t("start_intro"))
        tiles = tk.Frame(p, bg=C["panel"])
        tiles.pack(fill="x", padx=self.px(22), pady=(self.px(4), self.px(4)))
        self.tiles = {}
        for i, (key, page) in enumerate((("jobs", "exports"), ("file", "save"), ("reports", "reports"),
                                         ("checks", "reports"))):
            tiles.columnconfigure(i, weight=1, uniform="tile")
            box = tk.Frame(tiles, bg=C["card"], highlightthickness=1, highlightbackground=C["line"], cursor="hand2")
            box.grid(row=0, column=i, sticky="nsew", padx=self.px(6))
            name = tk.Label(box, text=self.t("tile_" + key).upper(), bg=C["card"], fg=C["muted"], font=self.f_tag,
                            anchor="w")
            name.pack(fill="x", padx=self.px(14), pady=(self.px(12), 0))
            value = tk.Label(box, text="–", bg=C["card"], fg=C["text"], font=self.f_title, anchor="w")
            value.pack(fill="x", padx=self.px(12))
            sub = self.Para(box, "", font=self.f_small)
            sub.pack(fill="x", padx=self.px(12), pady=(0, self.px(12)))
            for w in (box, name, value, sub):
                w.bind("<Button-1>", lambda _e, pg=page: self.show(pg))
            self.tiles[key] = (value, sub)
        row = tk.Frame(p, bg=C["panel"])
        row.pack(fill="x", padx=self.px(28), pady=(self.px(4), 0))
        self.read_label = tk.Label(row, bg=C["panel"], fg=C["muted"], font=self.f_small)
        self.read_label.pack(side="left")
        b = self.Button(row, self.t("refresh"), self.refresh_overview, "ghost", self.f_small)
        b.pack(side="right")
        self.task_buttons.append(b)

        _, auto = self.card(p)
        self.switch(auto, self.t("auto_title"), self.t("auto_text"), self.state.get("auto_archive", True),
                    lambda v: self.remember(auto_archive=v)).master.pack_configure(pady=0)
        holder = []
        holder.append(self.switch(auto, self.t("vault_title"), self.t("vault_text"),
                                  self.state.get("combatlog_vault", True), lambda v: self.set_vault(v, holder[0])))
        self.switch(auto, self.t("live_title"), self.t("live_text"), self.state.get("live_combat", True), self.set_live)
        # stage 2: deleting originals after a chosen period (owner's decision 12.12.2026; default never)
        del_row = self.tk.Frame(auto, bg=C["card"])
        del_row.pack(fill="x", pady=(self.px(8), 0))
        self.tk.Label(del_row, text=self.t("vault_delete"), bg=C["card"], fg=C["text"], font=self.f_small,
                      anchor="w").pack(side="left")
        choices = (None,) + self.DELETE_DAYS
        self.vault_delete = self.ttk.Combobox(del_row, state="readonly", style="Dark.TCombobox", font=self.f_small,
                                              values=[self.t(f"vault_delete_{d or 'never'}") for d in choices])
        self.vault_delete.current(choices.index(self.delete_days()))
        self.vault_delete.pack(side="left", fill="x", expand=True, padx=(self.px(10), 0))
        self.vault_delete.bind("<<ComboboxSelected>>",
                               lambda _e: self.remember(combatlog_delete=choices[self.vault_delete.current()]))
        self.vault_delete.bind("<MouseWheel>", self.wheel_passthrough)
        self.Para(auto, self.t("vault_delete_hint"), font=self.f_small).pack(fill="x", pady=(self.px(4), 0))
        self.task_button(self.actions(auto), "vault_restore", lambda: self.start("combatlog_restore", game=str(self.game)),
                         "default")
        self.switch(auto, self.t("startup_title"), self.t("startup_text"), startup_link().exists(),
                    self.set_startup)
        self.switch(auto, self.t("upd_title"), self.t("upd_text"), self.state.get("update_check", True),
                    self.set_update_check)
        self.task_button(self.actions(auto), "upd_now", lambda: self.check_updates(manual=True), "default")

        _, inst = self.card(p, self.t("install_title"), self.t("install_text"))
        row = tk.Frame(inst, bg=C["card"])
        row.pack(fill="x", pady=(self.px(10), 0))
        self.combo = self.ttk.Combobox(row, state="readonly", style="Dark.TCombobox", font=self.f_body)
        self.combo.pack(side="left", fill="x", expand=True)
        self.combo.bind("<<ComboboxSelected>>", lambda _e: self.choose(self.combo.get()))
        # BL-06: the mouse wheel scrolls the page and never changes the selected WoW installation
        self.combo.bind("<MouseWheel>", self.wheel_passthrough)
        self.Button(row, self.t("choose"), self.pick_folder, "default", self.f_bold).pack(side="left", padx=(self.px(8), 0))
        self.install_note = self.Para(inst, "", font=self.f_small)

        _, files = self.card(p, self.t("files_title"), self.t("files_text"))
        self.files_tree = self.tree(files, (("account", self.t("col_account"), 160),
                                            ("character", self.t("col_character"), 260),
                                            ("size", self.t("col_size"), 90)), 5)
        tk.Frame(p, bg=C["panel"], height=self.px(20)).pack()

    EXPORT_TASKS = {"sqlite": "database_export", "text": "full_export", "orders": "orders"}
    PERIODS = ("all", "7", "30", "dates")

    def export_choice(self):
        """What the one start button will create; kept for the next time."""
        saved = self.state.get("export_choice")
        saved = saved if isinstance(saved, dict) else {}
        out = dict(format=saved.get("format"), period=saved.get("period"), dates=None)
        if out["format"] not in self.EXPORT_TASKS:
            out["format"] = "sqlite"
        try:
            self.core.sqlite_dates(*saved["dates"])
            out["dates"] = tuple(saved["dates"])
        except (KeyError, TypeError, ValueError):
            pass
        if out["period"] not in self.PERIODS or (out["period"] == "dates" and not out["dates"]):
            out["period"] = "all"
        return out

    def set_export(self, **changes):
        self.remember(export_choice={**self.export_choice(), **changes})
        self.render_export_choice()
        self.render_busy()

    def radio(self, parent, text, variable, value, command):
        return self.tk.Radiobutton(parent, text=text, variable=variable, value=value, command=command,
                                   bg=parent["bg"], fg=C["text"], selectcolor=C["card"], activebackground=parent["bg"],
                                   activeforeground=C["text"], font=self.f_bold, anchor="w", highlightthickness=0)

    def page_exports(self, p):
        """QA-002: choose first, then one button starts. Nothing else on this page starts an export."""
        tk = self.tk
        self.head(p, self.t("exp_title"), self.t("exp_intro"))
        _, box = self.card(p, self.t("exp_format"))
        self.export_format = tk.StringVar(master=self.root)
        for name in self.EXPORT_TASKS:
            row = tk.Frame(box, bg=C["card"])
            row.pack(fill="x", pady=(self.px(8), 0))
            line = tk.Frame(row, bg=C["card"])
            line.pack(fill="x")
            self.radio(line, self.t("fmt_" + name), self.export_format, name,
                       lambda: self.set_export(format=self.export_format.get())).pack(side="left")
            self.Tip(line, self.t(f"fmt_{name}_tip"), self.f_small, self.px(380)).pack(side="left", padx=self.px(4))
            self.Para(row, self.t(f"fmt_{name}_text"), font=self.f_small).pack(fill="x", padx=(self.px(24), 0))

        self.export_options = tk.Frame(box, bg=C["card"])
        self.export_options.pack(fill="x")
        tk.Frame(self.export_options, bg=C["card"], height=1).pack()  # keeps the empty frame at its real height
        self.period_box = tk.Frame(self.export_options, bg=C["card"])
        line = tk.Frame(self.period_box, bg=C["card"])
        line.pack(fill="x", pady=(self.px(16), 0))
        tk.Label(line, text=self.t("exp_period"), bg=C["card"], fg=C["text"], font=self.f_card).pack(side="left")
        self.Tip(line, self.t("db_date_hint"), self.f_small, self.px(380)).pack(side="left", padx=self.px(6))
        line = tk.Frame(self.period_box, bg=C["card"])
        line.pack(fill="x", pady=(self.px(6), 0))
        self.export_period = tk.StringVar(master=self.root)
        for name in self.PERIODS:
            self.radio(line, self.t("per_" + name), self.export_period, name, self.choose_period).pack(
                side="left", padx=(0, self.px(14)))
        self.period_line = tk.Frame(self.period_box, bg=C["card"])
        self.period_text = tk.Label(self.period_line, bg=C["card"], fg=C["accent"], font=self.f_bold)
        self.period_text.pack(side="left", padx=(self.px(4), self.px(10)))
        self.Button(self.period_line, self.t("per_change"), self.choose_dates, "default", self.f_small).pack(side="left")
        self.pseudo_box = tk.Frame(self.export_options, bg=C["card"])
        self.switch(self.pseudo_box, self.t("pseudo_title"), self.t("pseudo_text"), self.state.get("pseudonymize", False),
                    lambda v: self.remember(pseudonymize=v)).master.pack_configure(pady=(self.px(16), 0))

        self.export_note = self.Para(box, "", fg=C["warning"], font=self.f_small)
        self.export_note.pack(fill="x", pady=(self.px(12), 0))
        row = self.actions(box)
        row.pack_configure(pady=(self.px(4), 0))
        self.export_button = self.task_button(row, "exp_start", self.start_export)
        for key in self.EXPORT_TASKS.values():
            self.slot(box, key)

        # what the automatic run after playing builds: a setting, no second way to start
        _, auto = self.card(p, self.t("db_auto"), self.t("db_auto_text"))
        modes = self.tasks.SQLITE_AUTO
        self.db_auto = self.ttk.Combobox(auto, state="readonly", style="Dark.TCombobox", font=self.f_body,
                                         values=[self.t(f"db_auto_{m}") for m in modes])
        self.db_auto.current(modes.index(self.sqlite_auto()))
        self.db_auto.pack(fill="x", pady=(self.px(10), 0))
        self.db_auto.bind("<<ComboboxSelected>>",
                          lambda _e: self.remember(sqlite_auto=modes[self.db_auto.current()]))
        self.db_auto.bind("<MouseWheel>", self.wheel_passthrough)

        _, recent = self.card(p, self.t("recent_title"), self.t("recent_text"))
        self.recent_tree = self.tree(recent, (("file", self.t("col_file"), 380), ("size", self.t("col_size"), 80),
                                              ("date", self.t("col_date"), 130)), 6)
        self.recent_tree.bind("<Double-1>", self.open_recent)
        self.recent_none = self.Para(recent, self.t("recent_none"), font=self.f_small)
        actions = self.actions(recent)
        self.Button(actions, self.t("open_folder"), lambda: self.open_folder(self.core.output_folder("exports", self.state)),
                    "default", self.f_bold).pack(side="left")
        self.task_button(actions, "pack_sqlite", self.pack_recent)
        self.task_button(actions, "trim_button", self.trim_recent, "default")
        self.task_button(actions, "split_button", self.split_recent, "default")
        self.Button(actions, self.t("nav_storage"), lambda: self.show("storage"), "ghost", self.f_small).pack(side="right")
        self.slot(recent, "pack_sqlite")
        self.slot(recent, "export_contents")
        self.slot(recent, "trim_export")
        self.slot(recent, "split_export")
        self.tk.Frame(p, bg=C["panel"], height=self.px(20)).pack()

    def render_export_choice(self):
        """Show only what matters for the chosen format."""
        if self.mode == "compact":
            return
        choice = self.export_choice()
        self.export_format.set(choice["format"])
        self.export_period.set(choice["period"])
        for frame in (self.period_box, self.pseudo_box, self.period_line):
            frame.pack_forget()
        if choice["format"] != "orders":
            self.period_box.pack(fill="x")
        if choice["period"] == "dates":
            from calendar_view import period_text
            first, last = map(date.fromisoformat, choice["dates"])
            self.period_text.configure(text=period_text(first, last, self.lang()))
            self.period_line.pack(fill="x", pady=(self.px(8), 0))
        if choice["format"] == "text":
            self.pseudo_box.pack(fill="x")
        note = ""
        if self.running:
            note = self.t("db_running" if choice["format"] == "sqlite" else "orders_running")
        elif choice["format"] == "orders" and self.over:
            note = self.t("orders_waiting") % self.over["jobs"] if self.over["jobs"] else self.t("orders_none")
        self.export_note.configure(text=note, fg=C["warning"] if self.running else C["muted"])

    def choose_period(self):
        if self.export_period.get() == "dates":
            self.choose_dates()
        else:
            self.set_export(period=self.export_period.get())

    def choose_dates(self):
        """QA-003: the calendar only sets the period; closing it without a choice keeps the old one."""
        from calendar_view import PeriodDialog

        choice = self.export_choice()
        first, last = map(date.fromisoformat, choice["dates"]) if choice["dates"] else (None, None)
        self.render_export_choice()
        return PeriodDialog(self, C, lambda a, b: self.set_export(period="dates", dates=[a.isoformat(), b.isoformat()]),
                            first, last, hint=self.t("db_date_hint"))

    def start_export(self):
        choice = self.export_choice()
        if self.runner.current or self.after_game_pending() or self.after_game_active:
            self.note("warn", self.t("wait_busy"))
            return
        for key in self.EXPORT_TASKS.values():
            self.results.pop(key, None)
        kwargs = dict(game=str(self.game))
        if choice["format"] != "orders":
            if choice["period"] == "dates":
                kwargs["dates"] = choice["dates"]
            elif choice["period"] != "all":
                kwargs["days"] = int(choice["period"])
        if choice["format"] != "sqlite":
            kwargs["lang"] = self.lang()
        if choice["format"] == "text":
            kwargs["pseudonymize"] = bool(self.state.get("pseudonymize", False))
        self.start(self.EXPORT_TASKS[choice["format"]], **kwargs)

    def ask(self, title, text):
        from tkinter import messagebox
        if getattr(self, "quiet_dialogs", False):
            return False
        self.watchdog.pause()
        try:
            return messagebox.askyesno(title, text, parent=self.root)
        finally:
            self.watchdog.beat()

    def offer_folder(self, files):
        """QA-004: after an export the user started, offer the folder the files really are in."""
        if not files:
            return
        folder = Path(files[0]["path"]).parent

        def offer():
            if self.ask(self.t("exp_title"), self.files_text(files) + "\n\n" + self.t("ask_folder")):
                self.open_folder(folder)
        self.root.after_idle(offer)

    def page_save(self, p):
        tk = self.tk
        self.head(p, self.t("save_title"), self.t("save_intro"))
        _, gauge = self.card(p, self.t("gauge_title"))
        self.gauge_value = tk.Label(gauge, bg=C["card"], fg=C["text"], font=self.f_big, anchor="w")
        self.gauge_value.pack(fill="x", pady=(self.px(4), 0))
        self.gauge = tk.Canvas(gauge, height=self.px(16), bg=C["card"], highlightthickness=0)
        self.gauge.pack(fill="x", pady=(self.px(8), self.px(6)))
        self.gauge.bind("<Configure>", lambda _e: self.paint_gauge(self.gauge))
        self.gauge_legend = self.Para(gauge, "", font=self.f_small)
        self.gauge_legend.pack(fill="x")
        self.gauge_state = self.Para(gauge, "", fg=C["text"], font=self.f_bold)
        self.gauge_state.pack(fill="x", pady=(self.px(6), 0))
        self.gauge_archived = self.Para(gauge, "", font=self.f_small)
        self.gauge_archived.pack(fill="x")

        _, rel = self.card(p, self.t("relieve_title"), self.t("relieve_text"))
        self.Para(rel, self.t("relieve_when"), fg=C["text"], font=self.f_small).pack(fill="x", pady=(self.px(8), 0))
        row = self.actions(rel)
        self.relieve_button = self.task_button(row, "relieve_button", lambda: self.start("relieve", game=str(self.game)))
        self.Button(row, self.t("archive_folder"), self.open_archive, "default", self.f_bold).pack(side="left")
        self.relieve_blocked = self.Para(rel, "", fg=C["warning"], font=self.f_small)
        self.relieve_blocked.pack(fill="x", pady=(self.px(8), 0))
        self.slot(rel, "relieve")
        tk.Frame(p, bg=C["panel"], height=self.px(20)).pack()

    def unseen_reports(self):
        seen = set(self.state.get("sent_reports", {})) | set(self.state.get("viewed_reports", {}))
        folder = self.core.output_folder("reports", self.state)
        return [str(p) for p in self.core.report_files(folder) if p.name not in seen][:10]

    def set_output_folder(self, kind, path):
        if self.runner.current or self.after_game_pending() or self.after_game_active:
            self.note("warn", self.t("wait_busy"))
            return
        saved = self.state.get("output_folders", {})
        folders = dict(saved) if isinstance(saved, dict) else {}
        if path:
            folders[kind] = str(Path(path).resolve())
        else:
            folders.pop(kind, None)
        self.remember(output_folders=folders)
        field = self.output_labels[kind]
        field.configure(text=str(self.core.output_folder(kind, self.state)))
        if kind == "reports":
            self.report_paths = self.unseen_reports()
        self.render_recent()

    def choose_data_folder(self, kind, use_default=False):
        from tkinter import filedialog, messagebox

        if self.runner.current or self.after_game_pending() or self.after_game_active:
            self.note("warn", self.t("wait_busy"))
            return
        current = self.core.data_folder(kind, self.state)
        self.watchdog.pause()
        try:
            if use_default:
                path = str(self.core.data_folder(kind, {}))
                if Path(path) == current:
                    return
            else:
                path = filedialog.askdirectory(parent=self.root, mustexist=False,
                                               initialdir=str(current) if current.is_dir() else None)
                if not path:
                    return
            text = self.t("path_move_confirm") % (current, path)
            text += "\n\n" + self.t("path_default_hint" if use_default else "path_empty_hint")
            if not messagebox.askyesno(self.t("path_move"), text, default=messagebox.NO, parent=self.root):
                return
        finally:
            self.watchdog.beat()
        self.start("move_folder", kind=kind, target=path, game=str(self.game) if self.game else None,
                   use_default=use_default)

    def store_data_folder(self, kind, target):
        saved = self.state.get("data_folders", {})
        folders = dict(saved) if isinstance(saved, dict) else {}
        if target is None:
            folders.pop(kind, None)
        else:
            folders[kind] = str(target)
        self.remember(data_folders=folders)
        if hasattr(self, "data_labels") and kind in self.data_labels:
            self.data_labels[kind].configure(text=self.data_path_text(kind))

    def data_path_text(self, kind):
        if kind == "cache":
            return str(self.core.cache_folder(self.state))
        path = self.core.data_folder(kind, self.state)
        if path != self.core.data_folder(kind, {}) and not path.is_dir():
            return f"{path}\n{self.t('path_unavailable')}"
        return str(path)

    def open_data_folder(self, kind, child=None):
        try:
            folder = self.core.data_folder(kind, self.state, available=True)
        except OSError:
            self.note("warn", self.t("path_unavailable"))
            return
        self.open_folder(folder / child if child else folder)

    def choose_cache_folder(self, use_default=False):
        from tkinter import filedialog

        if self.runner.current or self.after_game_pending() or self.after_game_active:
            self.note("warn", self.t("wait_busy"))
            return
        try:
            target = None
            if not use_default:
                self.watchdog.pause()
                try:
                    path = filedialog.askdirectory(parent=self.root, mustexist=True)
                finally:
                    self.watchdog.beat()
                if not path:
                    return
                target = self.core.folder_target("cache", path, self.state, self.game)
            self.store_data_folder("cache", target)
        except (OSError, ValueError) as exc:
            self.note("error", self.t("res_error") % applog.clean(exc))

    def done_move_folder(self, r):
        if r.get("refused"):
            self.result("move_folder", "warn", self.t("path_move_wow"))
            return
        try:
            self.store_data_folder(r["kind"], None if r["use_default"] else r["target"])
        except OSError as exc:
            self.result("move_folder", "error", self.t("res_error") % applog.clean(exc),
                        [(self.t("open_folder"), lambda: self.open_path(r["target"]))])
            return
        self.result("move_folder", "ok", self.t("path_moved") % (r["files"], r["old"]),
                    [(self.t("path_open_old"), lambda: self.open_path(r["old"])),
                     (self.t("open_folder"), lambda: self.open_path(r["target"]))])

    def choose_output_folder(self, kind):
        from tkinter import filedialog

        current = self.core.output_folder(kind, self.state)
        self.watchdog.pause()
        try:
            path = filedialog.askdirectory(parent=self.root, initialdir=str(current) if current.is_dir() else None)
        finally:
            self.watchdog.beat()
        if path:
            self.set_output_folder(kind, path)

    def page_reports(self, p):
        self.head(p, self.t("rep_title"))
        self.checks_state = self.Para(p, "", font=self.f_small)
        self.checks_state.pack(fill="x", padx=self.px(28), pady=(0, self.px(6)))
        _, report = self.card(p, self.t("diagnostic_bundle"), self.t("diagnostic_intro"))
        row = self.actions(report)
        self.Button(row, self.t("diagnostic_bundle"), self.create_diagnostic, "primary", self.f_bold).pack(
            side="left", padx=(0, self.px(8)))
        self.Button(row, self.t("open_folder"), lambda: self.open_folder(self.core.output_folder("reports", self.state)),
                    "default", self.f_bold).pack(side="left")
        self.review_report_button = self.Button(row, self.t("b_report"), self.review_latest_report, "default", self.f_small)
        self.review_report_button.pack(side="left", padx=(self.px(8), 0))
        self.slot(report, "diagnostic_bundle")
        self.slot(report, "reports")
        self.slot(report, "self_checks")
        # R4-96: the former history page
        _, recent = self.card(p, self.t("hist_title"), self.t("hist_text"))
        self.history_box = self.tk.Frame(recent, bg=C["card"])
        self.history_box.pack(fill="x", pady=(self.px(8), 0))
        self.tk.Frame(p, bg=C["panel"], height=self.px(20)).pack()

    def review_latest_report(self):
        if self.report_paths:
            self.open_report(self.report_paths[0])

    def create_diagnostic(self):
        if self.runner.current:
            if self.runner.current != "diagnostic_bundle":
                self.diagnostic_requested = True
                self.note("info", self.t("diagnostic_queued"))
            return
        self.start("diagnostic_bundle", game=str(self.game) if self.game else None, lang=self.lang())

    def offer_diagnostic_after_exit(self):
        from tkinter import messagebox

        self.watchdog.pause()
        try:
            create = messagebox.askyesno(self.t("diagnostic_bundle"), self.t("diagnostic_after_exit"),
                                         default=messagebox.NO, parent=self.root)
        finally:
            self.watchdog.beat()
        if create:
            self.create_diagnostic()

    def save_export_prefix(self, kind, value):
        if self.runner.current or self.after_game_pending() or self.after_game_active:
            self.note("warn", self.t("wait_busy"))
            return
        prefix = value.get().strip()
        if not self.core.valid_export_prefix(prefix):
            self.note("warn", self.t("export_name_invalid"))
            return
        saved = self.state.get("export_prefixes", {})
        prefixes = dict(saved) if isinstance(saved, dict) else {}
        if prefix and prefix != self.core.EXPORT_PREFIXES[self.lang()][kind]:
            prefixes[kind] = prefix
        else:
            prefixes.pop(kind, None)
        self.remember(export_prefixes=prefixes)
        value.set(self.core.export_prefix(kind, self.state))

    def name_example(self, kind, value):
        prefix = value.strip()
        if not self.core.valid_export_prefix(prefix):
            return self.t("export_name_invalid")
        name = self.core.export_name(kind, dict(lang=self.lang(), export_prefixes={kind: prefix}), "1a2b3c4d5e6f7a8b",
                                     job="1" if kind == "request" else "")
        return self.t("export_name_example") % (name + (".sqlite" if kind == "sqlite" else ".txt"))

    def render_old_folders(self):
        if self.mode == "compact":
            return
        for child in self.old_box.winfo_children():
            child.destroy()
        self.old_box.configure(height=1)
        if self.old_folders:
            _, box = self.card(self.old_box, self.t("old_title"), self.t("old_text"))
            self.Button(self.actions(box), self.t("old_button"), lambda: self.start("recycle_folders"), "default",
                        self.f_bold).pack(side="left")

    def page_storage(self, p):
        self.head(p, self.t("nav_storage"))
        self.old_box = self.tk.Frame(p, bg=C["panel"])
        self.old_box.pack(fill="x")
        self.render_old_folders()
        _, use = self.card(p, self.t("use_title"), self.t("use_text"))
        self.use_total = self.tk.Label(use, bg=C["card"], fg=C["text"], font=self.f_big, anchor="w")
        self.use_total.pack(fill="x", pady=(self.px(6), 0))
        self.use_rows = {}
        manage = dict(saves=("use_go", lambda: self.show("save")), combatArchive=("use_go", lambda: self.show("start")),
                      exports=("use_go", lambda: self.show("exports")), cache=("use_clear", self.clear_cache))
        for key in self.core.STORAGE_PARTS:
            row = self.tk.Frame(use, bg=C["card"])
            row.pack(fill="x", pady=(self.px(12), 0))
            line = self.tk.Frame(row, bg=C["card"])
            line.pack(fill="x")
            self.tk.Label(line, text=self.t("use_" + key), bg=C["card"], fg=C["text"], font=self.f_bold).pack(side="left")
            self.Button(line, self.t("open_folder"), lambda k=key: self.open_part(k), "ghost", self.f_small).pack(side="right")
            if key in manage:
                label, command = manage[key]
                self.Button(line, self.t(label), command, "default", self.f_small).pack(side="right", padx=self.px(6))
            value = self.tk.Label(line, bg=C["card"], fg=C["accent"], font=self.f_bold)
            value.pack(side="right", padx=self.px(8))
            bar = self.tk.Canvas(row, height=self.px(6), bg=C["track"], highlightthickness=0)
            bar.pack(fill="x", pady=(self.px(4), self.px(2)))
            bar.bind("<Configure>", lambda _e, k=key: self.paint_part(k))
            self.Para(row, self.t("use_" + key + "_hint"), font=self.f_small).pack(fill="x")
            self.use_rows[key] = (value, bar)
        self.task_button(self.actions(use), "use_measure", self.measure_storage, "default")
        self.slot(use, "storage_overview")
        self.render_usage()
        self.removal_card(p)
        self.merge_card(p)
        _, exports = self.card(p, self.t("paths_exports_title"))
        _, names = self.card(p, self.t("export_names"), self.t("export_names_hint"))
        for kind in self.core.EXPORT_PREFIXES[self.lang()]:
            line = self.tk.Frame(names, bg=C["card"])
            line.pack(fill="x", pady=(self.px(10), 0))
            self.tk.Label(line, text=self.t("export_name_" + kind), bg=C["card"], fg=C["text"], font=self.f_bold).pack(
                side="left")
            self.Tip(line, self.t("export_names_tip"), self.f_small, self.px(400)).pack(side="left", padx=self.px(4))
            row = self.actions(names)
            value = self.tk.StringVar(master=row, value=self.core.export_prefix(kind, self.state))
            entry = self.tk.Entry(row, bg=C["panel"], fg=C["text"], insertbackground=C["text"],
                                  font=self.f_body, textvariable=value)
            entry.pack(side="left", fill="x", expand=True, padx=(0, self.px(8)))
            entry.bind("<Return>", lambda _event, k=kind, v=value: self.save_export_prefix(k, v))
            self.Button(row, self.t("export_name_save"), lambda k=kind, v=value: self.save_export_prefix(k, v),
                        "default", self.f_small).pack(side="left")
            example = self.Para(names, self.name_example(kind, value.get()), font=self.f_small)
            example.pack(fill="x", pady=(self.px(3), 0))
            value.trace_add("write", lambda *_a, k=kind, v=value, e=example: e.configure(text=self.name_example(k, v.get())))
        _, data = self.card(p, self.t("paths_data_title"), self.t("paths_data_text"))
        self.data_labels = {}
        for kind in self.core.DATA_FOLDERS:
            self.Para(data, self.t("path_" + kind), font=self.f_bold).pack(fill="x", pady=(self.px(7), 0))
            self.Para(data, self.t("path_" + kind + "_hint"), font=self.f_small).pack(fill="x")
            value = self.Para(data, self.data_path_text(kind), fg=C["muted"])
            value.pack(fill="x")
            self.data_labels[kind] = value
            buttons = self.actions(data)
            self.Button(buttons, self.t("open_folder"), lambda k=kind: self.open_data_folder(k),
                        "default", self.f_small).pack(side="left", padx=(0, self.px(8)))
            self.Button(buttons, self.t("path_move"), lambda k=kind: self.choose_data_folder(k),
                        "default", self.f_small).pack(side="left", padx=(0, self.px(8)))
            self.Button(buttons, self.t("path_default"), lambda k=kind: self.choose_data_folder(k, use_default=True),
                        "default", self.f_small).pack(side="left")
        self.slot(data, "move_folder")
        _, diagnostics = self.card(p, self.t("paths_diagnostics_title"), self.t("path_restart"))
        self.Para(diagnostics, self.t("path_cache"), font=self.f_bold).pack(fill="x", pady=(self.px(7), 0))
        self.Para(diagnostics, self.t("path_cache_hint"), font=self.f_small).pack(fill="x")
        value = self.Para(diagnostics, self.data_path_text("cache"), fg=C["muted"])
        value.pack(fill="x")
        self.data_labels["cache"] = value
        buttons = self.actions(diagnostics)
        self.Button(buttons, self.t("open_folder"), lambda: self.open_folder(self.core.cache_folder(self.state)),
                    "default", self.f_small).pack(side="left", padx=(0, self.px(8)))
        self.Button(buttons, self.t("path_choose"), self.choose_cache_folder,
                    "default", self.f_small).pack(side="left", padx=(0, self.px(8)))
        self.Button(buttons, self.t("path_default"), lambda: self.choose_cache_folder(use_default=True),
                    "default", self.f_small).pack(side="left")
        self.output_labels = {}
        for output, kind in ((exports, "exports"), (diagnostics, "reports"),
                             (diagnostics, "checks"), (diagnostics, "logs")):
            self.Para(output, self.t("path_" + kind), font=self.f_bold).pack(fill="x", pady=(self.px(7), 0))
            value = self.Para(output, str(self.core.output_folder(kind, self.state)), fg=C["muted"])
            value.pack(fill="x")
            self.output_labels[kind] = value
            buttons = self.actions(output)
            self.Button(buttons, self.t("open_folder"),
                        lambda k=kind: self.open_folder(self.core.output_folder(k, self.state)),
                        "default", self.f_small).pack(side="left", padx=(0, self.px(8)))
            self.Button(buttons, self.t("path_choose"), lambda k=kind: self.choose_output_folder(k), "default",
                        self.f_small).pack(side="left")
            self.Button(buttons, self.t("path_default"), lambda k=kind: self.set_output_folder(k, None), "ghost",
                        self.f_small).pack(side="left")
        self.tk.Frame(p, bg=C["panel"], height=self.px(20)).pack()

    # QA-015: the storage overview
    def measure_storage(self):
        self.start("storage_overview", game=str(self.game))

    def render_usage(self):
        usage, lang = self.usage, self.lang()
        self.use_total.configure(text=self.t("use_total") % size_text(usage["total"], lang) if usage else "–")
        sizes = {part["key"]: part["bytes"] for part in usage["parts"]} if usage else {}
        for key, (value, _bar) in self.use_rows.items():
            size = sizes.get(key)
            value.configure(text="–" if not usage else self.t("use_missing") if size is None else size_text(size, lang))
            self.paint_part(key)

    def paint_part(self, key):
        bar = self.use_rows[key][1]
        bar.delete("all")
        if self.usage:
            sizes = {part["key"]: part["bytes"] or 0 for part in self.usage["parts"]}
            width = int(max(bar.winfo_width(), 10) * sizes.get(key, 0) / max(max(sizes.values()), 1))
            bar.create_rectangle(0, 0, max(width, 2 if sizes.get(key) else 0), max(bar.winfo_height(), 4),
                                 fill=C["accent"], outline="")

    def open_part(self, key):
        folder = next((part["folder"] for part in self.usage["parts"] if part["key"] == key), None) if self.usage else None
        if folder:
            self.open_path(folder)
        else:
            self.measure_storage()

    def done_storage_overview(self, r):
        self.usage = r
        if self.mode != "compact":
            self.render_usage()

    def clear_cache(self):
        if self.runner.current:
            self.note("warn", self.t("wait_busy"))
        elif self.ask(self.t("use_cache"), self.t("use_clear_ask")):
            self.start("clear_cache")

    def done_clear_cache(self, r):
        self.usage = None
        self.render_usage()
        self.result("storage_overview", "ok", self.t("use_cleared") % size_text(r["bytes"], self.lang()))

    # QA-011: a finished export without some of its contents, as a new file
    def trim_recent(self):
        path = self.selected_sqlite()
        if path:
            self.start("export_contents", source=str(path))
        else:
            self.note("warn", self.t("trim_choose"))

    def done_export_contents(self, r):
        if self.mode == "compact":
            return
        tk, pad = self.tk, self.px(16)
        modal = tk.Toplevel(self.root, bg=C["panel"])
        self.trim_window = modal
        modal.title(self.t("trim_title"))
        modal.transient(self.root)
        tk.Label(modal, text=r["name"], bg=C["panel"], fg=C["text"], font=self.f_bold, anchor="w").pack(
            fill="x", padx=pad, pady=(pad, 0))
        self.Para(modal, self.t("trim_text"), font=self.f_body).pack(fill="x", padx=pad, pady=self.px(6))
        self.trim_choice = {}
        for group, rows in r["groups"].items():
            if not rows:
                continue
            line = tk.Frame(modal, bg=C["panel"])
            line.pack(fill="x", padx=pad)
            self.trim_choice[group] = tk.BooleanVar(master=modal)
            tk.Checkbutton(line, text=self.t("trim_" + group), variable=self.trim_choice[group], bg=C["panel"], fg=C["text"],
                           selectcolor=C["card"], activebackground=C["panel"], activeforeground=C["text"], font=self.f_body,
                           anchor="w").pack(side="left")
            tk.Label(line, text=self.t("trim_rows") % number(rows, self.lang()), bg=C["panel"], fg=C["muted"],
                     font=self.f_small).pack(side="right", padx=(self.px(24), 0))

        def confirm():
            remove = [g for g, v in self.trim_choice.items() if v.get()]
            if remove and not self.runner.current:
                modal.destroy()
                self.start("trim_export", source=r["path"], remove=remove, lang=self.lang())
        self.trim_confirm = confirm
        row = tk.Frame(modal, bg=C["panel"])
        row.pack(fill="x", padx=pad, pady=pad)
        self.Button(row, self.t("trim_start"), confirm, "primary", self.f_bold).pack(side="right")
        self.Button(row, self.t("trim_cancel"), modal.destroy, "default", self.f_bold).pack(side="right", padx=self.px(8))
        modal.bind("<Escape>", lambda _e: modal.destroy())

    def done_trim_export(self, r):
        lang = self.lang()
        self.result("trim_export", "ok", self.t("trim_done") % (r["name"], size_text(r["bytes"], lang), size_text(r["before"], lang)),
                    [(self.t("open_folder"), lambda: self.open_folder(r["folder"]))])

    # QA-010: old data goes only after a preview and a question, and stays 30 days as a safety copy
    REMOVAL_DAYS = (30, 90, 180, 365, 0)

    def removal_card(self, p):
        tk = self.tk
        _, box = self.card(p, self.t("rem_title"), self.t("rem_text"))
        tk.Label(box, text=self.t("rem_older"), bg=C["card"], fg=C["text"], font=self.f_bold, anchor="w").pack(
            fill="x", pady=(self.px(10), 0))
        line = tk.Frame(box, bg=C["card"])
        line.pack(fill="x", pady=(self.px(4), 0))
        self.removal_days = tk.IntVar(master=self.root, value=365)
        for days in self.REMOVAL_DAYS:
            self.radio(line, self.t(f"rem_{days}"), self.removal_days, days, None).pack(side="left", padx=(0, self.px(12)))
        self.task_button(self.actions(box), "rem_show", self.preview_removal, "default")
        self.removal_box = tk.Frame(box, bg=C["card"])
        self.removal_box.pack(fill="x")
        for name in ("removal_preview", "remove_data", "undo_removal", "purge_removed"):
            self.slot(box, name)
        self.render_removals()

    def day_text(self, at):
        return time.strftime("%d.%m.%Y" if self.lang() == "de" else "%Y-%m-%d", time.localtime(at))

    def render_removals(self):
        if self.mode == "compact" or not hasattr(self, "removal_box"):
            return
        for child in self.removal_box.winfo_children():
            child.destroy()
        self.removal_box.configure(height=1)
        copies = self.core.removals(self.state)
        if not copies:
            return
        self.tk.Label(self.removal_box, text=self.t("rem_copies"), bg=C["card"], fg=C["text"], font=self.f_bold,
                      anchor="w").pack(fill="x", pady=(self.px(14), 0))
        for i, copy in enumerate(copies):
            names = ", ".join(self.t("rem_" + g) for g in copy["groups"])
            self.Para(self.removal_box, self.t("rem_copy") % (self.day_text(copy["at"]), names, self.day_text(copy["until"])),
                      font=self.f_small).pack(fill="x", pady=(self.px(6), 0))
            row = self.actions(self.removal_box)
            if i == 0:
                self.Button(row, self.t("rem_undo"), lambda c=copy: self.start("undo_removal", game=str(self.game), name=c["id"]),
                            "default", self.f_small).pack(side="left", padx=(0, self.px(8)))
                self.Tip(row, self.t("rem_undo_tip"), self.f_small, self.px(300)).pack(side="left", padx=(0, self.px(8)))
            self.Button(row, self.t("rem_end"), lambda c=copy: self.end_removal(c), "ghost", self.f_small).pack(side="left")

    def end_removal(self, copy):
        if self.runner.current:
            self.note("warn", self.t("wait_busy"))
        elif self.ask(self.t("rem_end"), self.t("rem_end_ask") % self.day_text(copy["at"])):
            self.start("purge_removed", names=[copy["id"]])

    def preview_removal(self):
        if self.running is not False:
            self.note("warn", self.t("rem_wow"))
            return
        self.start("removal_preview", game=str(self.game), days=self.removal_days.get())

    def done_removal_preview(self, r):
        if r.get("refused"):
            self.result("removal_preview", "warn", self.t("rem_wow"))
            return
        if self.mode == "compact":
            return
        lang = self.lang()
        found = {g: (self.t("rem_rows") % (number(c["rows"], lang), size_text(c["bytes"], lang)), c["linked"], c["newer"])
                 for g, c in r["groups"].items() if c["rows"]}
        if r["logs"]["files"]:
            found["combatlog"] = (self.t("rem_files") % (number(r["logs"]["files"], lang), size_text(r["logs"]["bytes"], lang)), 0, 0)
        if not found:
            self.result("removal_preview", "info", self.t("rem_none"))
            return
        tk, pad = self.tk, self.px(16)
        modal = tk.Toplevel(self.root, bg=C["panel"])
        self.removal_window = modal
        modal.title(self.t("rem_window"))
        modal.transient(self.root)
        self.Para(modal, self.t("rem_choose") % self.day_text(r["before"]), fg=C["text"], font=self.f_bold).pack(
            fill="x", padx=pad, pady=(pad, 0))
        self.Para(modal, self.t("rem_keep"), font=self.f_small).pack(fill="x", padx=pad, pady=self.px(6))
        self.removal_choice = {}
        for group, (amount, linked, newer) in found.items():
            line = tk.Frame(modal, bg=C["panel"])
            line.pack(fill="x", padx=pad, pady=(self.px(6), 0))
            self.removal_choice[group] = tk.BooleanVar(master=modal)
            tk.Checkbutton(line, text=self.t("rem_" + group), variable=self.removal_choice[group], bg=C["panel"],
                           fg=C["text"], selectcolor=C["card"], activebackground=C["panel"], activeforeground=C["text"],
                           font=self.f_bold, anchor="w").pack(side="left")
            tk.Label(line, text=amount, bg=C["panel"], fg=C["accent"], font=self.f_small).pack(
                side="right", padx=(self.px(24), 0))
            hint = self.t(f"rem_{group}_hint")
            if linked:
                hint += " " + self.t("rem_linked") % number(linked, lang)
            if newer:
                hint += " " + self.t("rem_newer") % number(newer, lang)
            self.Para(modal, hint, font=self.f_small).pack(fill="x", padx=(pad + self.px(24), pad))

        def confirm():
            groups = [g for g, v in self.removal_choice.items() if v.get()]
            if not groups:
                return
            if self.runner.current:
                self.note("warn", self.t("wait_busy"))
                return
            listing = "\n".join(f"• {self.t('rem_' + g)}: {found[g][0]}" for g in groups)
            if self.ask(self.t("rem_title"), self.t("rem_ask") % (listing, self.day_text(time.time() + 30 * 86400))):
                modal.destroy()
                self.start("remove_data", game=str(self.game), before=r["before"], groups=groups)
        self.removal_confirm = confirm
        row = tk.Frame(modal, bg=C["panel"])
        row.pack(fill="x", padx=pad, pady=pad)
        self.Button(row, self.t("rem_start"), confirm, "primary", self.f_bold).pack(side="right")
        self.Button(row, self.t("trim_cancel"), modal.destroy, "default", self.f_bold).pack(side="right", padx=self.px(8))
        modal.bind("<Escape>", lambda _e: modal.destroy())

    def removal_result(self, name, r, text):
        if r.get("refused"):
            self.result(name, "warn", self.t("rem_wow"))
        else:
            self.usage = None
            self.result(name, "ok", text)
        self.render_removals()

    def done_remove_data(self, r):
        self.removal_result("remove_data", r, self.t("rem_nothing") if r.get("nothing") or "until" not in r
                            else self.t("rem_done") % self.day_text(r["until"]))

    def done_undo_removal(self, r):
        self.removal_result("undo_removal", r, self.t("rem_undone"))

    def done_purge_removed(self, r):
        self.removal_result("purge_removed", r, self.t("rem_ended") % size_text(r["bytes"], self.lang()))

    # PLAN block 28 (R4-169, owner 19.12.2026): merge several journals, asked whether old pages come along
    def merge_card(self, p):
        tk = self.tk
        _, box = self.card(p, self.t("mrg_title"), self.t("mrg_text"))
        row = self.actions(box)
        self.task_button(row, "mrg_find", lambda: self.find_journals(None), "default")
        self.Button(row, self.t("mrg_folder"), self.choose_merge_folder, "ghost", self.f_small).pack(
            side="left", padx=(self.px(8), 0))
        self.merge_box = tk.Frame(box, bg=C["card"])
        self.merge_box.pack(fill="x")
        self.merge_pages = tk.BooleanVar(master=self.root, value=False)
        self.merge_folders, self.merge_found = [], None
        backups = self.core.merge_backups(self.state)
        self.merge_backup = backups[0]["backup"] if backups else None
        for name in ("merge_find", "merge_journals", "undo_merge"):
            self.slot(box, name)
        self.render_merge()

    def choose_merge_folder(self):
        from tkinter import filedialog
        path = filedialog.askdirectory(parent=self.root, mustexist=True)
        if path:
            self.merge_folders = list(dict.fromkeys(self.merge_folders + [path]))
            self.find_journals(self.merge_folders)

    def find_journals(self, folders):
        if self.runner.current:
            self.note("warn", self.t("wait_busy"))
            return
        self.start("merge_find", game=str(self.game), folders=folders)

    def done_merge_find(self, r):
        self.merge_found = r
        self.render_merge()

    def render_merge(self):
        if self.mode == "compact" or not hasattr(self, "merge_box"):
            return
        tk, lang = self.tk, self.lang()
        for child in self.merge_box.winfo_children():
            child.destroy()
        self.merge_box.configure(height=1)
        if self.merge_backup:
            row = self.actions(self.merge_box)
            self.Button(row, self.t("mrg_undo"), lambda: self.start("undo_merge", game=str(self.game),
                                                                   backup=self.merge_backup), "default", self.f_small).pack(side="left")
        r = self.merge_found
        if not r:
            return
        others = r.get("others") or []
        if not others or not r.get("current"):
            self.Para(self.merge_box, self.t("mrg_none"), font=self.f_small).pack(fill="x", pady=(self.px(10), 0))
            return
        total = sum(o["rows"] for o in others)
        self.Para(self.merge_box, self.t("mrg_found") % (number(len(others), lang), number(total, lang),
                                                          number(r["current"]["rows"], lang)),
                  fg=C["text"], font=self.f_bold).pack(fill="x", pady=(self.px(10), 0))
        for o in others:
            self.Para(self.merge_box, self.t("mrg_one") % (number(o["rows"], lang), o["account"]), font=self.f_small).pack(
                fill="x", pady=(self.px(2), 0))
        tk.Label(self.merge_box, text=self.t("mrg_pages"), bg=C["card"], fg=C["text"], font=self.f_bold, anchor="w").pack(
            fill="x", pady=(self.px(10), 0))
        for value, key in ((False, "mrg_new_only"), (True, "mrg_old_too")):
            self.radio(self.merge_box, self.t(key), self.merge_pages, value, None).pack(anchor="w")
        row = self.actions(self.merge_box)
        self.Button(row, self.t("mrg_start"), lambda: self.confirm_merge(others, total + r["current"]["rows"]),
                    "primary", self.f_bold).pack(side="left")

    def confirm_merge(self, others, total):
        if self.running is not False:
            self.note("warn", self.t("rem_wow"))
        elif self.runner.current:
            self.note("warn", self.t("wait_busy"))
        elif self.ask(self.t("mrg_title"), self.t("mrg_ask") % number(total, self.lang())):
            self.start("merge_journals", game=str(self.game), others=others, old_pages=bool(self.merge_pages.get()))

    def done_merge_journals(self, r):
        if r.get("refused"):
            self.result("merge_journals", "warn", self.t("rem_wow"))
            return
        lang = self.lang()
        self.usage, self.merge_found, self.merge_backup = None, None, r.get("backup")
        self.result("merge_journals", "ok", self.t("mrg_done") % (number(r["rows"], lang), number(r["journals"], lang),
                                                                   number(r["characters"], lang)))
        self.render_merge()

    def done_undo_merge(self, r):
        if r.get("refused"):
            self.result("undo_merge", "warn", self.t("rem_wow"))
            return
        self.usage, self.merge_backup = None, None
        self.result("undo_merge", "ok", self.t("mrg_undone"))
        self.render_merge()

    # Owner 16.12.2026: parts an AI chat accepts, with a hint for every provider
    def split_recent(self):
        selected = self.recent_tree.selection()
        path = self.recent_paths.get(selected[0]) if selected else None
        if not path:
            self.note("warn", self.t("split_choose"))
            return
        import ai_split
        tk, pad = self.tk, self.px(16)
        modal = tk.Toplevel(self.root, bg=C["panel"])
        self.split_window = modal
        modal.title(self.t("split_title"))
        modal.transient(self.root)
        tk.Label(modal, text=path.name, bg=C["panel"], fg=C["text"], font=self.f_bold, anchor="w").pack(
            fill="x", padx=pad, pady=(pad, 0))
        self.Para(modal, self.t("split_text"), font=self.f_body).pack(fill="x", padx=pad, pady=self.px(6))
        self.split_provider = tk.StringVar(master=modal, value=self.state.get("split_provider", "chatgpt"))
        if self.split_provider.get() not in ai_split.PROVIDERS:
            self.split_provider.set("chatgpt")
        for name in ai_split.PROVIDERS:
            self.radio(modal, self.t("split_" + name), self.split_provider, name, None).pack(
                anchor="w", padx=pad, pady=(self.px(6), 0))
            self.Para(modal, self.t(f"split_{name}_hint"), font=self.f_small).pack(fill="x", padx=(pad + self.px(24), pad))
        self.Para(modal, self.t("split_as_of") + " " + self.t("split_private"), font=self.f_small).pack(
            fill="x", padx=pad, pady=(self.px(12), 0))

        def confirm():
            if not self.runner.current:
                provider = self.split_provider.get()
                self.remember(split_provider=provider)
                modal.destroy()
                self.start("split_export", source=str(path), provider=provider, lang=self.lang())
        self.split_confirm = confirm
        row = tk.Frame(modal, bg=C["panel"])
        row.pack(fill="x", padx=pad, pady=pad)
        self.Button(row, self.t("split_start"), confirm, "primary", self.f_bold).pack(side="right")
        self.Button(row, self.t("trim_cancel"), modal.destroy, "default", self.f_bold).pack(side="right", padx=self.px(8))
        modal.bind("<Escape>", lambda _e: modal.destroy())

    def done_split_export(self, r):
        if r.get("fits"):
            self.result("split_export", "info", self.t("split_fits") % r["name"])
            return
        text = self.t("split_done") % (r["parts"], r["name"])
        if r["many"]:
            text += " " + self.t("split_many")
        self.result("split_export", "warn" if r["many"] else "ok", text,
                    [(self.t("open_folder"), lambda: self.open_folder(r["folder"]))])

    def page_help(self, p):
        tk = self.tk
        self.head(p, self.t("help_title"))
        for q, a in self.t("faq"):
            a = a.replace("{backup}", str(self.core.data_folder("backups", self.state)))
            _, box = self.card(p)
            tk.Label(box, text=q, bg=C["card"], fg=C["accent"], font=self.f_bold, anchor="w").pack(fill="x")
            self.Para(box, a, fg=C["text"], font=self.f_body).pack(fill="x", pady=(self.px(4), 0))
        tk.Frame(p, bg=C["panel"], height=self.px(20)).pack()

    # showing the model
    def render(self):
        if self.mode == "compact":
            return self.render_compact()
        self.render_wow()
        self.render_files()
        self.render_overview()
        self.render_recent()
        self.render_history()
        self.render_busy()
        for key in self.slots:
            self.render_slot(key)

    def render_wow(self):
        if self.mode == "compact":
            return self.render_compact()
        key = "unknown" if self.running is None else ("running" if self.running else "stopped")
        color = {"unknown": C["muted"], "running": C["warning"], "stopped": C["accent"]}[key]
        self.dot.delete("all")
        s = self.px(14)
        self.dot.create_oval(2, 2, s - 2, s - 2, fill=color, outline="")
        self.wow_label.configure(text=self.t("wow_" + key))
        self.render_export_choice()
        self.render_busy()

    def render_files(self):
        if self.mode == "compact":
            return self.render_compact()
        tree = self.files_tree
        tree.delete(*tree.get_children())
        if self.installs is None:
            self.note_install(self.t("searching"), C["muted"])
            return
        self.combo.configure(values=[str(i["path"]) for i in self.installs])
        if self.game:
            self.combo.set(str(self.game))
        if not self.installs and not self.game:
            self.note_install(self.t("none"), C["warning"])
        else:
            found = next((i for i in self.installs if str(i["path"]) == str(self.game)), None)
            missing = found is not None and not found["has_addon"]
            self.note_install(self.t("no_addon") if missing else "", C["warning"])
        for f in self.files or []:
            tree.insert("", "end", values=(f["account"], f.get("character") or self.t("account_file"),
                                           f"{f['size'] / 1048576:.1f} MB"))

    def note_install(self, text, color):
        self.install_note.configure(text=text, fg=color)
        if text:
            self.install_note.pack(fill="x", pady=(self.px(6), 0))
        else:
            self.install_note.pack_forget()

    def render_overview(self):
        if self.mode == "compact":
            return self.render_compact()
        o, lang = self.over, self.lang()
        values = {k: v for k, v in self.tiles.items()}
        if o is None:
            text = self.t("unreadable") if self.over_error else self.t("reading")
            for value, sub in values.values():
                value.configure(text="–", fg=C["muted"])
                sub.configure(text=text)
            self.read_label.configure(text=self.over_error or "")
        else:
            v, s = values["jobs"]
            v.configure(text=self.t("waiting") % o["jobs"] if o["jobs"] else self.t("none_open"),
                        fg=C["accent"] if o["jobs"] else C["text"])
            s.configure(text=self.t("tile_jobs_sub"))
            v, s = values["file"]
            v.configure(text=number(o["in_file"], lang), fg=self.load_color(o))
            s.configure(text=self.t("tile_file_sub") % f"{o['size'] / 1048576:.1f}".replace(".", "," if lang == "de" else "."))
            v, s = values["reports"]
            v.configure(text=self.t("waiting") % o["reports"] if o["reports"] else self.t("none_open"),
                        fg=C["accent"] if o["reports"] else C["text"])
            s.configure(text=self.t("tile_reports_sub"))
            v, s = values["checks"]
            # owner 19.12.2026: measurements are no hints for the player; only events the add-on could not save count
            notes = o.get("lost", o["errors"])
            if not o["checks"] and not notes:
                v.configure(text=self.t("tile_checks_none"), fg=C["muted"])
                s.configure(text=self.t("tile_checks_none_sub"))
            else:
                v.configure(text=self.t("tile_checks_warn") % notes if notes else self.t("tile_checks_ok"),
                            fg=C["warning"] if notes else C["text"])
                s.configure(text=self.t("tile_checks_warn_sub") if notes else self.t("tile_checks_sub") % o["checks"])
            if hasattr(self, "checks_state"):
                self.checks_state.configure(text=self.t("checks_state_bad") % number(notes, lang) if notes
                                            else self.t("checks_state_ok"), fg=C["warning"] if notes else C["muted"])
            self.read_label.configure(text=self.t("read_at") % o["read_at"])
        for page, count in (("exports", o and o["jobs"]), ("reports", o and o["reports"])):
            badge = self.nav[page][3]
            badge.configure(text=str(count) if count else "", bg=C["accent"] if count else badge.master["bg"])
        self.render_gauge_text()
        self.paint_gauge(self.gauge)
        self.render_export_choice()

    @staticmethod
    def big(o):
        """Clearly above the retention: between two games the file is normally a little above it, the next
        relief brings it back."""
        n = o.get("largest", o["in_file"])  # R4-168: per file, several accounts are not added up
        return n > o["keep"] * 1.5 or n >= LIMIT * 0.8

    def load_color(self, o):
        if o.get("largest", o["in_file"]) >= LIMIT * 0.8:
            return C["danger"]
        return C["warning"] if self.big(o) else C["text"]

    def render_gauge_text(self):
        o, lang = self.over, self.lang()
        if o is None:
            self.gauge_value.configure(text="–", fg=C["muted"])
            for w in (self.gauge_legend, self.gauge_state, self.gauge_archived):
                w.configure(text="")
            return
        self.gauge_value.configure(text=number(o["in_file"], lang), fg=self.load_color(o))
        self.gauge_legend.configure(text=self.t("gauge_legend") % number(o["keep"], lang))
        state = "gauge_limit" if o.get("largest", o["in_file"]) >= LIMIT * 0.8 else ("gauge_over" if self.big(o) else "gauge_ok")
        if o.get("relief_ready"):
            self.gauge_state.configure(text=self.t("c_relief_ready_sub") % number(o["pending_relief"], lang), fg=C["accent"])
        else:
            self.gauge_state.configure(text=self.t(state), fg=self.load_color(o) if state != "gauge_ok" else C["accent"])
        self.gauge_archived.configure(text=self.t("gauge_archived") % number(o["offloaded"], lang) if o["offloaded"] else "")

    def paint_gauge(self, g):
        g.delete("all")
        w, h = max(g.winfo_width(), 10), max(g.winfo_height(), 10)
        g.create_rectangle(0, 0, w, h, fill=C["track"], outline="")
        o = self.over
        if not o:
            return
        top = LIMIT

        def x(v):
            return int(min(v, top) / top * w)
        filled = x(o["in_file"])
        g.create_rectangle(0, 0, min(filled, x(o["keep"])), h, fill=C["accent"], outline="")
        if filled > x(o["keep"]):
            g.create_rectangle(x(o["keep"]), 0, filled, h, fill=C["warning"], outline="")
        if filled > x(LIMIT * 0.8):
            g.create_rectangle(x(LIMIT * 0.8), 0, filled, h, fill=C["danger"], outline="")
        kx = x(o["keep"])
        g.create_rectangle(kx - 1, 0, kx + 1, h, fill=C["text"], outline="")

    def render_recent(self):
        if self.mode == "compact":
            return self.render_compact()
        tree = self.recent_tree
        tree.delete(*tree.get_children())
        folder = Path(self.core.output_folder("exports", self.state))
        try:
            items = sorted((p for p in folder.iterdir() if p.suffix in {".txt", ".sqlite", ".zip"} and p.is_file()),
                           key=lambda q: q.stat().st_mtime, reverse=True)[:30]
        except OSError:
            items = []
        self.recent_paths = {}
        for path in items:
            try:
                st = path.stat()
            except OSError:
                continue
            iid = tree.insert("", "end", values=(path.name, f"{st.st_size / 1048576:.1f} MB",
                                                 time.strftime("%d.%m. %H:%M", time.localtime(st.st_mtime))))
            self.recent_paths[iid] = path
        if items:
            self.recent_none.pack_forget()
        else:
            self.recent_none.pack(fill="x", pady=(self.px(6), 0), before=tree)

    def render_history(self):
        if self.mode == "compact":
            return self.render_compact()
        tk = self.tk
        box = self.history_box
        for child in box.winfo_children():
            child.destroy()
        if not self.history:
            self.Para(box, self.t("hist_none"), font=self.f_body).pack(fill="x")
            return
        for when, kind, text, action in reversed(self.history[-30:]):
            row = tk.Frame(box, bg=C["card"])
            row.pack(fill="x", pady=self.px(3))
            color = {"ok": C["accent"], "warn": C["warning"], "error": C["danger"]}.get(kind, C["muted"])
            tk.Label(row, text="●", bg=C["card"], fg=color, font=self.f_small).pack(side="left", anchor="n")
            tk.Label(row, text=when, bg=C["card"], fg=C["muted"], font=self.f_small).pack(side="left", anchor="n",
                                                                                         padx=(self.px(6), self.px(10)))
            if action:
                self.Button(row, action[0], action[1], "ghost", self.f_small).pack(side="right", anchor="n")
            self.Para(row, text, fg=C["text"], font=self.f_small).pack(side="left", fill="x", expand=True)

    QUIET_SLOTS = ("full_export", "database_export", "reports", "self_checks")  # share a card with another slot

    def render_slot(self, key):
        if self.mode == "compact":
            return self.render_compact()
        tk = self.tk
        for frame in self.slots.get(key, []):
            for child in frame.winfo_children():
                child.destroy()
            busy = self.runner.current
            if busy and (busy == key or (busy == "orders" and key == "reports")
                         or (busy == "after_game" and key not in self.QUIET_SLOTS)):
                tk.Label(frame, text=self.t("busy_" + busy), bg=frame["bg"], fg=C["accent"], font=self.f_small,
                         anchor="w").pack(fill="x")
                continue
            result = self.results.get(key)
            if not result:
                continue
            kind, text, actions = result
            color = {"ok": C["accent"], "warn": C["warning"], "error": C["danger"]}.get(kind, C["muted"])
            line = tk.Frame(frame, bg=C["dark"], highlightthickness=1, highlightbackground=C["line"])
            line.pack(fill="x")
            tk.Frame(line, bg=color, width=self.px(3)).pack(side="left", fill="y")
            self.Para(line, text, fg=C["text"], font=self.f_small).pack(side="left", fill="x", expand=True,
                                                                         padx=self.px(10), pady=self.px(8))
            for label, command in actions:
                self.Button(line, label, command, "ghost", self.f_small).pack(side="right", padx=self.px(4))

    def render_after_progress(self):
        if not self.after_game_active or not self.after_progress:
            self.after_bar.pack_forget()
            return
        _, completed, total = self.after_progress[:3]
        self.after_bar.configure(value=completed, maximum=total)
        if not self.after_bar.winfo_manager():
            if self.mode == "compact":
                self.after_bar.pack(fill="x", pady=(self.px(5), 0))
            else:
                self.after_bar.pack(side="left", padx=self.px(8))

    def render_busy(self):
        if self.mode == "compact":
            return self.render_compact()
        name = self.runner.current or ("after_game" if self.after_game_active else None)
        self.render_after_progress()
        can = bool(self.game) and name is None and not self.after_game_pending()
        self.review_report_button.set_enabled(bool(self.report_paths) and name is None)
        for b in self.task_buttons:
            b.set_enabled(can)
        # a SQLite file needs the closed game; the note above the button says so
        self.export_button.set_enabled(can and not (self.running and self.export_choice()["format"] == "sqlite"))
        if getattr(self, "relieve_button", None) is not None:
            ready = bool(self.over and self.over.get("relief_ready"))
            self.relieve_button.set_enabled(can and self.running is False and not ready)
            if self.running:
                text = self.t("relieve_blocked")
            elif ready:
                text = self.t("c_relief_ready_sub") % number(self.over["pending_relief"], self.lang())
            else:
                text = ""
            self.relieve_blocked.configure(text=text)
        self.spinner.delete("all")
        if name or self.after_game_pending():
            s = self.px(16)
            self.spinner.create_oval(2, 2, s - 2, s - 2, outline=C["track"], width=2)
            self.spinner.create_arc(2, 2, s - 2, s - 2, start=-self.spin * 30, extent=100, style="arc",
                                    outline=C["accent"], width=2)
            if name:
                seconds = int(time.monotonic() - (self.runner.started or time.monotonic()))
                if name == "after_game" and self.after_progress:
                    headline, sub = self.after_status()
                    text = f"{headline}  ·  {sub}"
                else:
                    text = f"{self.t('busy_' + name)}  ·  {self.t('running_for') % seconds}"
                self.busy_label.configure(text=text)
            else:
                self.busy_label.configure(text=self.t("busy_after_game_wait"))
        else:
            self.busy_label.configure(text=self.t("ready"))
        last = self.history[-1] if self.history else None
        self.last_label.configure(text=f"{last[0]}  {last[2][:90]}" if last else "")

    # events
    def pump(self):
        self.watchdog.beat()
        for event in self.tasks.drain(self.events):
            try:
                self.handle(event)
            except Exception:  # noqa: BLE001 - logged, the window keeps running
                log.exception("handling %s failed", event[0])
        self.spin += 1
        if self.runner.current or self.after_game_pending() or (self.mode == "compact" and self.running and self.spin % 8 == 0):
            self.render_busy()
        self.pump_timer = self.root.after(100, self.pump)

    def handle(self, event):
        kind = event[0]
        if kind == "installs":
            self.installs = event[1]
            log.info("installations found=%d with add-on=%d", len(self.installs),
                     sum(1 for i in self.installs if i["has_addon"]))
            preferred = [i for i in self.installs if i["has_addon"]] or self.installs
            last = self.state.get("game")
            chosen = next((i for i in self.installs if str(i["path"]) == last), None) or (preferred[0] if preferred else None)
            if chosen:
                self.choose(str(chosen["path"]))
            else:
                self.render_files()
        elif kind == "installs-error":
            self.installs = []
            self.note("error", self.t("res_error") % event[1])
            self.render_files()
        elif kind == "files":
            self.files = event[1]
            self.render_files()
        elif kind == "files-error":
            self.files = []
            self.note("error", self.t("res_error") % event[1])
            self.render_files()
        elif kind == "wow":
            before = self.running
            self.running = event[1]
            # owner 14.12.2026: started after playing, the Companion still does the automatic run once
            # (before: only after it had seen the game running, so "Jetzt verkleinern" had to be clicked).
            if (before is None and not self.seen_game_state and self.running is False and self.game
                    and self.state.get("auto_archive", True)):
                self.logout_due = True
            if self.running is not None:
                self.seen_game_state = True
            if self.running is False and self.game:
                self.crash_check()
            if self.running is not False:
                self.cancel_after_game_timer()
            if self.running is True:
                self.logout_due = True
                if self.pending and self.pending[0] == "after_game":
                    self.pending = None
            elif self.running is False and self.logout_due and self.after_game_timer is None:
                # The client writes its save files at logout, before its process ends; a short margin is enough
                # (owner 14.12.2026: 5 s after closing felt slow; the process check now runs every 0.5 s).
                self.after_game_timer = self.root.after(1500, self.after_game)
                self.note("info", self.t("res_game_closed"))
            self.schedule_live(5000)
            self.schedule_saves()
            self.render_wow()
        elif kind == "beat-error":
            log.warning("heartbeat not written: %s", event[1])
        elif kind == "beat":
            pass
        elif kind == "update":
            self.updates_found(event[1])
        elif kind == "update-error":
            log.warning("update check failed: %s", event[1])
            if self.update_manual:
                self.note("warn", self.t("upd_failed") % event[1])
            self.update_manual = False
            self.update_state = "failed"
            self.render_update()
        elif kind in ("saves", "saves-error"):
            self.saves_checked(event[1] if kind == "saves" else None)
        elif kind == "progress":
            self.after_progress = event[1:]
            self.render_busy()
        elif kind == "task" and event[1] == "live_combat":
            self.finish_live(*event[2:4])
        elif kind == "task":
            self.finish(*event[1:])
        elif kind == "startup":
            self.note("ok", self.t("res_startup_on") if event[1] else self.t("res_startup_off"))
        elif kind == "startup-error":
            self.note("error", self.t("res_error") % event[1])

        if kind in ("installs", "installs-error") and self.diagnostic_after_exit_pending:
            self.diagnostic_after_exit_pending = False
            self.root.after_idle(self.offer_diagnostic_after_exit)

    def cancel_after_game_timer(self):
        if self.after_game_timer is not None:
            self.root.after_cancel(self.after_game_timer)
            self.after_game_timer = None

    def after_game(self):
        self.cancel_after_game_timer()
        if self.running is not False:
            self.render_busy()
            return
        self.logout_due = False
        if not self.game:
            self.render_busy()
            return
        if self.state.get("auto_archive", True):
            vault = bool(self.state.get("combatlog_vault", True))
            self.start("after_game", game=str(self.game), lang=self.lang(), archive=True, sqlite=self.sqlite_auto(),
                       vault=vault, delete_days=self.delete_days() if vault else None)
            self.note("info", self.t("res_auto"))
        else:
            self.refresh_overview()

    def start(self, name, **kwargs):
        if not self.game and name not in ("send_report", "diagnostic_bundle", "move_folder", "feedback_report",
                                      "update_companion",
                                      "adopt_folders", "recycle_folders", "clear_cache", "export_contents", "trim_export", "split_export",
                                      "purge_removed"):
            return
        if self.runner.current:
            if name == "after_game" or (name == "overview" and not self.after_game_pending()):
                self.pending = (name, kwargs)
                self.render_busy()
            elif name == "overview":
                return
            else:
                self.note("warn", self.t("wait_busy"))
            return
        if name != "overview":
            self.results.pop("reports" if name == "orders" else name, None)
        if name == "after_game":
            self.after_progress = None
            self.after_game_active = True
        self.runner.start(name, **kwargs)
        self.render_busy()
        for key in self.slots:
            self.render_slot(key)

    def refresh_overview(self):
        if self.game:
            self.start("overview", game=str(self.game))

    def finish(self, name, status, payload, seconds):
        log.info("task %s finished status=%s in %.1f s", name, status, seconds)
        if name == "after_game":
            self.after_progress = None
            self.after_game_active = False
        if name != "overview":
            self.alert = None
        if name == "orders" and status != "ok":
            self.auto_orders = False
        if status == "ok":
            getattr(self, "done_" + name)(payload)
        elif status == "error":
            text = f"{payload.get('type')}: {payload.get('message')}"
            if name == "feedback_report":
                self.done_feedback_report(dict(data=None))
            elif name == "overview":
                self.over, self.over_error = None, self.t("res_error") % text
            else:
                result_key = "reports" if name == "send_report" else name
                self.result(result_key, "error", self.t("res_error") % text)
                if name == "send_report":
                    self.tell(self.t("fb_title"), self.t("fb_failed") % text, error=True)
                self.alert = self.t("res_error") % text
        elif name == "feedback_report":
            self.done_feedback_report(dict(data=None))
        else:
            self.result(name, "error", self.t("res_crash") % payload.get("exitcode"))
            self.alert = self.t("res_crash") % payload.get("exitcode")
        self.render_busy()
        for key in self.slots:
            self.render_slot(key)
        self.render_recent()
        if self.pending:
            pending, self.pending = self.pending, None
            if pending[0] == "after_game" and self.running is not False:
                self.logout_due = True
                self.render_busy()
            else:
                self.start(pending[0], **pending[1])
        elif self.diagnostic_requested:
            self.diagnostic_requested = False
            self.create_diagnostic()
        elif name not in ("overview", "feedback_report", "storage_overview", "clear_cache", "export_contents", "trim_export", "split_export",
                          "removal_preview"):
            self.refresh_overview()

    def result(self, key, kind, text, actions=(), quiet=False):
        self.results[key] = (kind, text, list(actions))
        if not quiet:
            self.note(kind, text, actions[0] if actions else None)
        self.render_slot(key)

    def note(self, kind, text, action=None):
        self.history.append((time.strftime("%H:%M:%S"), kind, text, action))
        del self.history[:-200]
        self.render_history()
        self.render_busy()

    # results
    def done_overview(self, o):
        self.over, self.over_error = o, None
        self.render_overview()

    def files_text(self, files):
        names = ", ".join(f["name"] for f in files[:3]) + (" …" if len(files) > 3 else "")
        return f"{self.t('res_files') % len(files)} {names}"

    def done_orders(self, r, manual=None):
        if manual is None:
            manual, self.auto_orders = not self.auto_orders, False
        if r.get("waiting"):
            self.note("warn", self.t("res_waiting") % r["waiting"])
        if not manual and not r["files"] and not r["reports"]:
            return  # after /reload without open orders: nothing to say
        if not manual and r["files"]:
            self.note("ok", self.t("res_reload_export") % len(r["files"]))
        folder = r["folder"]
        if r["files"]:
            self.result("orders", "ok", self.files_text(r["files"]),
                        [(self.t("open_folder"), lambda: self.open_folder(folder)),
                         (self.t("open_file"), lambda p=r["files"][0]["path"]: self.open_path(p))])
            if manual:
                self.offer_folder(r["files"])
        else:
            self.result("orders", "info", self.t("res_nojobs"), quiet=True)
        if r.get("sent"):
            self.note("info", self.t("fb_auto_sent") % r["sent"])
            self.tell(self.t("fb_title"), self.t("fb_auto_sent") % r["sent"])
        if r.get("send_failed"):
            self.tell(self.t("fb_title"), self.t("fb_auto_failed") % r["send_failed"], error=True)
        r = dict(r, reports=[rep for rep in r["reports"] if not rep.get("sent")])
        if r["reports"]:
            actions = [(f"{self.t('b_report')} ({rep['name'][-14:-4]})", lambda p=rep["path"]: self.open_report(p))
                       for rep in r["reports"]] if self.can_send() else []
            actions.append((self.t("open_folder"), lambda f=r["report_folder"]: self.open_folder(f)))
            self.result("reports", "ok", self.t("res_reports") % len(r["reports"]), actions)
            if self.can_send():
                self.report_paths = list(dict.fromkeys([rep["path"] for rep in r["reports"]] + self.report_paths))
                self.show("reports")
        else:
            self.result("reports", "info", self.t("res_noreports"), quiet=True)
        if not r["files"] and not r["reports"]:
            self.note("info", self.t("res_nojobs"))

    def done_full_export(self, r):
        folder = r["folder"]
        self.result("full_export", "ok", self.files_text(r["files"]),
                    [(self.t("open_folder"), lambda: self.open_folder(folder))] +
                    ([(self.t("open_file"), lambda p=r["files"][0]["path"]: self.open_path(p))] if r["files"] else []))
        self.offer_folder(r["files"])

    def done_adopt_folders(self, r):
        self.old_folders = r["removable"]
        for text in r["failed"]:
            self.note("warn", self.t("old_failed") % text)
        if r["moved"]:
            self.note("ok", self.t("old_moved") % r["files"])
            self.build()  # every page shows the new places
        else:
            self.render_old_folders()
        if self.old_folders and not self.state.get("old_folders_asked") and self.root.state() != "iconic":
            self.remember(old_folders_asked=True)

            def offer():
                if self.ask("OmniView Companion", self.t("old_ask")):
                    self.start("recycle_folders")
            self.root.after_idle(offer)

    def done_recycle_folders(self, r):
        self.old_folders = len(r["failed"])
        self.render_old_folders()
        for text in r["failed"]:
            self.note("warn", self.t("old_kept") % text)
        if r["removed"]:
            self.note("ok", self.t("old_removed") % r["removed"])

    def done_feedback_report(self, r):
        ready, self.feedback_ready = self.feedback_ready, None
        if ready:
            ready(r["data"])

    def done_diagnostic_bundle(self, r):
        self.result("diagnostic_bundle", "ok", self.t("diagnostic_saved"),
                    [(self.t("open_folder"), lambda: self.open_folder(r["folder"])),
                     (self.t("open_file"), lambda: self.open_path(r["path"]))])
        if self.mode == "compact":
            self.tell(self.t("diagnostic_bundle"), self.t("diagnostic_saved"))

    def done_pack_sqlite(self, r):
        self.result("pack_sqlite", "ok", self.t("pack_done") % r["name"],
                    [(self.t("open_folder"), lambda: self.open_folder(r["folder"]))])
        self.offer_folder([r])

    def sqlite_auto(self):
        value = self.state.get("sqlite_auto", "manual")
        return value if value in self.tasks.SQLITE_AUTO else "manual"

    def announce_sqlite_default(self):
        """QA-006: one notice for owners who used the Companion before the automatic file was off by default."""
        if not self.sqlite_notice:
            return
        self.sqlite_notice = False
        self.remember(sqlite_default="manual")
        self.note("info", self.t("db_auto_changed").replace("\n\n", " "))
        self.tell("OmniView Companion", self.t("db_auto_changed"))

    def done_database_export(self, r, manual=True):
        if r.get("combat_archive_failures"):
            self.note("warn", self.t("db_archive_partial") % r["combat_archive_failures"])
        if r.get("farm_map_error"):
            self.note("warn", self.t("db_farm_map_error") % r["farm_map_error"])
        if r.get("skipped"):
            self.results.pop("database_export", None)
            self.render_slot("database_export")
        elif r.get("error"):
            self.result("database_export", "error", self.t("res_error") % r["error"])
        elif r.get("refused"):
            self.result("database_export", "warn", self.t("db_running"))
        elif r["files"]:
            counts = tuple(number(sum(f[key] for f in r["files"]), self.lang()) for key in ("rows", "combat_rows", "matched"))
            text = self.files_text(r["files"]) + " " + self.t("db_counts") % counts
            if not any(f["log_files"] for f in r["files"]):
                text += " " + self.t("db_no_log")
            self.result("database_export", "ok", text,
                        [(self.t("open_folder"), lambda: self.open_folder(r["folder"]))])
            if manual:
                self.offer_folder(r["files"])
        else:
            self.result("database_export", "info", self.t("db_empty"), quiet=True)

    def done_relieve(self, r):
        if r.get("refused"):
            self.result("relieve", "warn", self.t("res_refused"))
        elif r.get("error"):
            self.result("relieve", "error", self.t("res_error") % r["error"])
        else:
            text, u = self.t("res_relieved") % number(r["archived"], self.lang()), r.get("upgraded")
            if u and u["files"]:
                text += " " + self.t("res_upgraded") % (size_text(u["before"], self.lang()), size_text(u["after"], self.lang()))
            elif u and u["rows"]:
                text += " " + self.t("res_converted") % number(u["rows"], self.lang())
            self.result("relieve", "ok", text)

    def verdict(self, f):
        """R4-122 (owner 14.12.2026: English line in the German window): worded here, in the window's language."""
        lost = f.get("lost")
        if not isinstance(lost, int):
            return f.get("verdict", "")
        return self.t("checks_ok") if not lost else self.t("checks_bad") % lost

    def done_self_checks(self, r, quiet=False):
        self.last_checks = r
        if r.get("error"):
            self.result("self_checks", "error", self.t("res_error") % r["error"])
        elif r["files"]:
            folder = r["folder"]
            self.result("self_checks", "ok", " ".join(self.t("res_checks") % self.verdict(f) for f in r["files"]),
                        [(self.t("open_folder"), lambda: self.open_folder(folder))], quiet=quiet)
        else:
            self.result("self_checks", "info", self.t("res_nochecks"))

    def done_after_game(self, r):
        if r and not any(step.get("error") or step.get("refused") for step in r.values()):
            self.remember(last_after_game=time.strftime("%H:%M"))
        if "orders" in r:
            if r["orders"].get("error"):
                self.result("orders", "error", self.t("res_error") % r["orders"]["error"])
                self.alert = self.t("res_error") % r["orders"]["error"]
            else:
                self.done_orders(r["orders"], manual=False)
        if "database_export" in r:
            self.done_database_export(r["database_export"], manual=False)
        if "relieve" in r:
            self.done_relieve(r["relieve"])
        if "checks" in r:
            self.done_self_checks(r["checks"])
        if "combatlog_vault" in r:
            self.done_combatlog_vault(r["combatlog_vault"])
        if r.get("farm_values", {}).get("error"):
            self.note("warn", self.t("farm_error") % r["farm_values"]["error"])
        if r.get("database_export", {}).get("skipped"):
            self.announce_sqlite_default()

    DELETE_DAYS = (1, 7, 14, 21, 28)

    def delete_days(self):
        value = self.state.get("combatlog_delete")
        return value if value in self.DELETE_DAYS else None

    def confirm(self, title, text):
        from tkinter import messagebox
        return messagebox.askyesno(title, text, icon="warning", default="no", parent=self.root)

    def set_live(self, value):
        self.remember(live_combat=value)
        self.schedule_live(1000)

    # R4-89: a runner of its own, so the buttons of the window stay free while the log is read
    LIVE_EVERY = 60_000      # R4-177: only the new lines of the log are read
    LIVE_LOOK = 5_000        # R4-226: how often the size of the log is looked at; at rest again = the fight is over

    # Owner 18.12.2026: "ein export müsste doch auch schon durch einen /reload angestoßen werden, sodass er
    # nicht zwangsläufig wow schließen muss". WoW writes the save files at /reload; once they are written and
    # unchanged for one more check, the open export orders run while the game keeps running.
    SAVE_EVERY = 3000

    def schedule_saves(self):
        if self.save_timer is not None:
            self.root.after_cancel(self.save_timer)
            self.save_timer = None
        if self.running is True and self.game:
            self.save_timer = self.root.after(self.SAVE_EVERY, self.poll_saves)
        else:
            self.save_seen, self.save_due = None, False

    def poll_saves(self):
        self.save_timer = None
        if self.running is True and self.game:
            self.tasks.background(self.events, "saves", self.tasks.save_stamps, str(self.game))

    def saves_checked(self, stamps):
        if stamps is not None and self.running is True:
            if self.save_seen is None:
                self.save_seen = stamps
            elif stamps != self.save_seen:
                self.save_seen, self.save_due = stamps, True
            elif self.save_due and not (self.runner.current or self.after_game_pending() or self.after_game_active):
                self.save_due = False
                log.info("save files written while the game runs: export orders")
                self.auto_orders = True
                self.start("orders", game=str(self.game), lang=self.lang())
        self.schedule_saves()

    def schedule_live(self, delay=None):
        if self.live_timer is not None:
            self.root.after_cancel(self.live_timer)
            self.live_timer = None
        if self.running is True and self.state.get("live_combat", True):
            self.live_timer = self.root.after(delay or self.LIVE_EVERY, self.run_live)

    def run_live(self):
        self.live_timer = None
        if self.running is True and self.game and self.state.get("live_combat", True):
            if not self.live_ready():
                self.schedule_live(self.LIVE_LOOK)
                return
            self.live_runner.start("live_combat", game=str(self.game), seen=self.live_seen)

    def live_ready(self):
        """Read the log now? Not while nothing was added, and while it grows only once every LIVE_EVERY."""
        try:
            newest = max(((p.stat().st_mtime, p.name, p.stat().st_size) for p in (Path(self.game) / "Logs").glob("WoWCombatLog*.txt")),
                         default=None)
        except OSError:
            newest = None
        now, before = newest and newest[1:], self.live_size
        self.live_size = now
        if now is None or self.live_seen is not None and tuple(self.live_seen) == now:
            return False
        if now != before and time.monotonic() - self.live_started < self.LIVE_EVERY / 1000:
            return False
        self.live_started = time.monotonic()
        return True

    def finish_live(self, status, payload):
        if status == "ok" and payload:
            self.live_seen = payload["seen"]
        elif status != "ok":
            log.warning("live combat failed: %s", payload)
        self.schedule_live(self.LIVE_LOOK if status == "ok" else None)

    def set_vault(self, value, toggle):
        if not value and not self.confirm(self.t("vault_off_title"), self.t("vault_off_text")):
            toggle.value = True
            toggle.draw()
            return
        self.remember(combatlog_vault=value)

    def done_combatlog_restore(self, r):
        if r.get("refused"):
            self.note("warn", self.t("res_refused"))
        else:
            self.note("info", self.t("res_restored") % number(r["restored"], self.lang()))

    def done_combatlog_vault(self, r):
        if r.get("error"):
            self.note("error", self.t("res_error") % r["error"])
        elif r.get("refused"):
            return
        elif r.get("failed"):
            self.note("warn", self.t("res_vault_failed") % number(r["failed"], self.lang()))
        elif r.get("stored"):
            self.note("info", self.t("res_vault") % (number(r["stored"], self.lang()), number(r["checked"], self.lang())))
        if r.get("deleted"):
            self.note("info", self.t("res_vault_deleted") % number(r["deleted"], self.lang()))

    # actions
    def choose(self, path):
        self.game = Path(path)
        if self.state.get("game") != str(self.game):
            self.remember(game=str(self.game))
        self.files, self.over, self.over_error = None, None, None
        self.render_files()
        self.render_overview()
        self.render_busy()
        self.tasks.background(self.events, "files", self.tasks.save_file_list, str(self.game))
        self.refresh_overview()
        self.render_update()
        if not self.update_asked and self.state.get("update_check", True):
            self.check_updates()
        self.beat()

    # R4-165 (owner 18.12.2026): "das addon sollte in der lage sein spätestens nach einem reload zu erkennen ob
    # aktuell der companion läuft". A heartbeat in the data file the add-on reads at login and /reload.
    BEAT_EVERY = 120_000

    def beat(self):
        if self.beat_timer is not None:
            self.root.after_cancel(self.beat_timer)
            self.beat_timer = None
        if self.game:
            self.tasks.background(self.events, "beat", self.tasks.heartbeat, str(self.game))
            self.beat_timer = self.root.after(self.BEAT_EVERY, self.beat)

    # R4-162 (owner 18.12.2026): updates on click, compatible builds instead of equal builds -----------------
    def check_updates(self, manual=False):
        if self.update_state == "busy":
            self.update_manual = self.update_manual or manual
            return
        self.update_asked, self.update_manual, self.update_state = True, manual, "busy"
        self.render_update()
        self.tasks.background(self.events, "update", self.tasks.update_check, str(self.game) if self.game else None)

    def set_update_check(self, value):
        self.remember(update_check=value)
        if value:
            self.check_updates()

    def updates_found(self, info):
        self.update_info = info
        self.update_state, self.update_at = "done", time.strftime("%H:%M")
        if self.update_manual and not info.get("companion") and not info.get("addon"):
            self.note("ok", self.t("upd_none"))
        self.update_manual = False
        self.render_update()

    def update_lines(self):
        """(text, colour, action) lines of the update bar: compatibility first, then the offers."""
        import compat
        lines = []
        installed = compat.installed_addon(self.game) if self.game else None
        if installed:
            verdict = compat.verdict(installed[1])
            if verdict != "ok":
                key = "upd_compat_companion" if verdict == "companion_old" else "upd_compat_addon"
                lines.append((self.t(key) % (installed[0] or "?"), C["warning"], None))
        info = self.update_info or {}
        offer = info.get("companion")
        if offer:
            if offer.get("reads_addon"):
                lines.append((self.t("upd_companion") % offer["build"], C["accent"],
                              (self.t("upd_companion_b"), lambda o=offer: self.update_companion(o))))
            else:
                lines.append((self.t("upd_companion_blocked") % offer["build"], C["warning"], None))
        offer = info.get("addon")
        if offer and self.game:
            if offer.get("readable"):
                lines.append((self.t("upd_addon") % offer["version"], C["accent"],
                              (self.t("upd_addon_b"), lambda o=offer: self.start("update_addon", game=str(self.game),
                                                                               offer=o))))
            else:
                lines.append((self.t("upd_addon_blocked") % offer["version"], C["warning"], None))
        return lines

    def render_update(self):
        bar = getattr(self, "update_bar", None)
        if bar is None or not bar.winfo_exists():
            return
        for child in bar.winfo_children():
            child.destroy()
        lines = self.update_lines()
        for text, color, action in lines:
            line = self.tk.Frame(bar, bg=C["dark"], highlightthickness=1, highlightbackground=C["line"])
            line.pack(fill="x", pady=(self.px(8), 0))
            self.tk.Frame(line, bg=color, width=self.px(3)).pack(side="left", fill="y")
            if action:
                self.Button(line, action[0], action[1], "primary", self.f_small).pack(
                    side="right", padx=self.px(6), pady=self.px(6))
            self.Para(line, text, fg=C["text"], font=self.f_small).pack(side="left", fill="x", expand=True,
                                                                         padx=self.px(10), pady=self.px(8))
        # R4-223 (owner 20.12.2026): "der companion brauch einen check for updates button" - always in sight
        line = self.tk.Frame(bar, bg=C["panel"])
        line.pack(fill="x", pady=(self.px(6), 0))
        self.update_button = self.Button(line, self.t("upd_button"), lambda: self.check_updates(manual=True), "default",
                                         self.f_small)
        self.update_button.pack(side="right")
        self.update_button.set_enabled(self.update_state != "busy")
        self.update_note = self.tk.Label(line, text=self.update_status(), bg=C["panel"], fg=C["muted"],
                                         font=self.f_small, anchor="w")
        self.update_note.pack(side="left", fill="x", expand=True)

    def update_status(self):
        build = applog.VERSION.rsplit(".", 1)[-1]
        info = self.update_info or {}
        if self.update_state == "busy":
            return self.t("upd_busy")
        if self.update_state == "failed":
            return self.t("upd_offline")
        if self.update_state == "done" and not info.get("companion") and not info.get("addon"):
            return self.t("upd_fresh") % (build, self.update_at)
        return self.t("upd_idle") % build

    def update_companion(self, offer):
        if not getattr(sys, "frozen", False):
            self.note("warn", self.t("upd_dev"))
            return
        self.start("update_companion", offer=offer)

    def done_update_companion(self, r):
        import updater
        self.note("ok", self.t("upd_restart"))
        updater.start_finish(r["staged"], r["target"])
        self.root.after(300, self.close)

    def done_update_addon(self, r):
        self.note("ok", self.t("upd_addon_running" if r.get("running") else "upd_addon_done") % r.get("version"))
        if self.update_info:
            self.update_info = dict(self.update_info, addon=None)
        self.render_update()

    def wheel_passthrough(self, event):
        page = self.pages.get(self.page)
        if page is not None:
            page.wheel(event.delta)
        return "break"

    def pick_folder(self):
        from tkinter import filedialog
        self.watchdog.pause()
        path = filedialog.askdirectory(parent=self.root)
        self.watchdog.beat()
        if not path:
            return
        extra = list(self.state.get("extra", []))
        if path not in extra:
            extra.append(path)
            self.remember(extra=extra)
        self.installs = None
        self.render_files()
        self.tasks.background(self.events, "installs", self.core.find_installs, extra)
        self.game = Path(path)
        self.remember(game=path)

    def set_startup(self, on):
        self.tasks.background(self.events, "startup", set_startup, bool(on))

    def ask_startup(self):
        """Owner 18.12.2026: "der nutzer wird am anfang bei erster ausführung einmal gefragt und ihm wird gesagt
        wo er die option später ändern kann". Asked once; an existing start link counts as answered."""
        if self.state.get("startup_asked"):
            return
        self.remember(startup_asked=True)
        if startup_link().exists():
            return
        if self.ask(self.t("startup_ask_title"), self.t("startup_ask")):
            self.set_startup(True)

    def flag(self, parent, code, bg):
        """R4-93: the flag of the offered language, drawn (Windows shows no flag emojis, only letters)."""
        tk = self.tk
        w, h = self.px(22), self.px(14)
        c = tk.Canvas(parent, width=w, height=h, bg=bg, highlightthickness=1, highlightbackground=C["line"],
                      cursor="hand2")
        if code == "de":
            for i, colour in enumerate(("#000000", "#DD0000", "#FFCE00")):
                c.create_rectangle(0, i * h / 3, w + 1, (i + 1) * h / 3 + 1, fill=colour, width=0)
        else:
            c.create_rectangle(0, 0, w + 1, h + 1, fill="#012169", width=0)
            for x0, y0, x1, y1 in ((0, 0, w, h), (0, h, w, 0)):
                c.create_line(x0, y0, x1, y1, fill="#FFFFFF", width=max(2, h // 5))
                c.create_line(x0, y0, x1, y1, fill="#C8102E", width=1)
            c.create_rectangle(0, h / 2 - h / 6, w + 1, h / 2 + h / 6, fill="#FFFFFF", width=0)
            c.create_rectangle(w / 2 - h / 6, 0, w / 2 + h / 6, h + 1, fill="#FFFFFF", width=0)
            c.create_rectangle(0, h / 2 - h / 10, w + 1, h / 2 + h / 10, fill="#C8102E", width=0)
            c.create_rectangle(w / 2 - h / 10, 0, w / 2 + h / 10, h + 1, fill="#C8102E", width=0)
        c.bind("<Button-1>", lambda _e: self.switch_lang())
        return c

    def lang_switch(self, parent, short=False):
        """R4-93 (owner 14.12.2026): flag and short code (DE / EN) of the language the button switches to."""
        tk = self.tk
        target = "en" if self.lang() == "de" else "de"
        bg = parent.cget("bg")
        box = tk.Frame(parent, bg=bg)
        self.flag(box, target, bg).pack(side="left", padx=(0, self.px(6)))
        text = target.upper() if short else target.upper() + " · " + self.t("lang")
        self.Button(box, text, self.switch_lang, "ghost" if short else "default", self.f_small).pack(side="left")
        return box

    def switch_lang(self):
        self.remember(lang="en" if self.lang() == "de" else "de")
        log.info("language %s", self.lang())
        if getattr(self, "last_checks", None) and not self.last_checks.get("error"):
            self.done_self_checks(self.last_checks, quiet=True)
        self.build()

    def open_path(self, path):
        try:
            os.startfile(Path(path))  # noqa: S606 - the user's own file or folder in Explorer
        except OSError as exc:
            log.warning("could not open %s: %s", path, exc)
            self.note("error", self.t("res_error") % applog.clean(exc))

    def open_folder(self, folder):
        try:
            Path(folder).mkdir(parents=True, exist_ok=True)
        except OSError:
            pass
        self.open_path(folder)

    def open_archive(self):
        self.open_data_folder("backups", self.core.backup_paths.journal_archive(
            self.core.data_folder("backups", self.state)).name)

    def selected_sqlite(self):
        selected = self.recent_tree.selection()
        path = self.recent_paths.get(selected[0]) if selected else None
        return path if path and path.suffix.lower() == ".sqlite" else None

    def pack_recent(self):
        path = self.selected_sqlite()
        if not path:
            self.note("warn", self.t("pack_choose"))
            return
        self.start("pack_sqlite", source=str(path))

    def open_recent(self, _event):
        sel = self.recent_tree.selection()
        if sel and sel[0] in self.recent_paths:
            self.open_path(self.recent_paths[sel[0]])

    def close(self):
        log.info("window closed%s", f" while {self.runner.current} was running" if self.runner.current else "")
        self.cancel_after_game_timer()
        self.root.after_cancel(self.pump_timer)
        self.watcher.stop.set()
        self.watchdog.stop.set()
        if self.live_timer is not None:
            self.root.after_cancel(self.live_timer)
        if self.beat_timer is not None:
            self.root.after_cancel(self.beat_timer)
            self.beat_timer = None
        if self.game:
            try:  # the add-on sees at its next /reload that the Companion has ended
                self.tasks.heartbeat(str(self.game), closed=True)
            except Exception as exc:  # noqa: BLE001 - closing never fails on it
                log.warning("closing heartbeat not written: %s", exc)
        live = self.live_runner.process
        if live is not None and live.is_alive():
            live.terminate()
        proc = self.runner.process
        if proc is not None and proc.is_alive() and self.runner.current != "relieve":
            proc.terminate()
        self.root.destroy()


def startup_link():
    return Path(os.environ.get("APPDATA", str(Path.home()))) / "Microsoft/Windows/Start Menu/Programs/Startup" / \
        "OmniView Companion.lnk"


def set_startup(on, link=None, run=None):
    """Shortcut in the user's Startup folder (start minimized at sign-in), or remove it. Only on the user's
    own switch in the window."""
    import subprocess
    link = Path(link or startup_link())
    if not on:
        if link.exists():
            link.unlink()
        log.info("start with windows off")
        return False
    if getattr(sys, "frozen", False):
        target, args = sys.executable, "--minimized"
    else:
        target, args = str(Path(sys.executable).with_name("pythonw.exe")), f'"{Path(__file__).resolve()}" --minimized'
    env = dict(os.environ, DC_LINK=str(link), DC_TARGET=target, DC_ARGS=args, DC_DIR=str(Path(target).parent))
    script = ("$s=(New-Object -ComObject WScript.Shell).CreateShortcut($env:DC_LINK);$s.TargetPath=$env:DC_TARGET;"
              "$s.Arguments=$env:DC_ARGS;$s.WorkingDirectory=$env:DC_DIR;$s.Save()")
    link.parent.mkdir(parents=True, exist_ok=True)
    (run or subprocess.run)(["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", script], env=env,
                            check=True, capture_output=True, timeout=60,
                            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    log.info("start with windows on")
    return True


def dark_title_bar(root):
    try:
        import ctypes
        hwnd = ctypes.windll.user32.GetParent(root.winfo_id())
        value = ctypes.c_int(1)
        ctypes.windll.dwmapi.DwmSetWindowAttribute(hwnd, 20, ctypes.byref(value), ctypes.sizeof(value))
        # repaint the frame so the dark title bar shows at once
        ctypes.windll.user32.SetWindowPos(hwnd, 0, 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0004 | 0x0020)
    except Exception:  # noqa: BLE001 - cosmetic, older Windows
        pass


def selftest(path):
    """Offline smoke test of a build: no window, reads only; writes counts (no names, no paths) to path."""
    lines = []
    try:
        import core
        import tasks
        catalog = core.load_catalog(None)
        lines.append(f"catalog ok {len(catalog[0]) if isinstance(catalog, tuple) else len(catalog)}")
        installs = core.find_installs()
        lines.append(f"installs {len(installs)}")
        for found in installs:
            game = found["path"]
            lines.append(f"{found['flavor']} addon={found['has_addon']} save files {len(core.save_files(game))}")
            if found["has_addon"]:
                core.load_catalog(game)
                lines.append("installed catalog ok")
        started = time.monotonic()
        lines.append(f"wow running {bool(core.wow_running())} in {int((time.monotonic() - started) * 1000)} ms")
        from tempfile import TemporaryDirectory
        import journal_offload  # noqa: F401  bundled for relieve()
        import combatlog_vault
        with TemporaryDirectory(prefix="OmniView-Vault-Selftest-") as temp:
            logs = Path(temp) / "Logs"
            logs.mkdir()
            (logs / "WoWCombatLog.txt").write_bytes(b"12/13/2026 00:00:00.0000  ZONE_CHANGE,1,\"Test\",0\n" * 50)
            stored = combatlog_vault.store(logs, Path(temp) / "Vault")
            assert stored["stored"] == 1 and combatlog_vault.covered(logs / "WoWCombatLog.txt", Path(temp) / "Vault")
            import combatlog_ingame
            died = (b"12/13/2026 00:00:01.0000  UNIT_DIED,0000000000000000,nil,0x80000000,0x80000000,"
                    b"Player-1-A,\"Selbsttest\",0x511,0x0,0\n")
            (logs / "WoWCombatLog-121326_000000.txt").write_bytes(died)
            combatlog_vault.store(logs, Path(temp) / "Vault")
            found = combatlog_ingame.collect(Path(temp) / "Vault", Path(temp))
            assert found.sessions and len(found.deaths) == 1
            assert combatlog_ingame.data_lua(found)[0].startswith(b"-- Combat log")
        lines.append("combat log vault ok")
        from contextlib import closing
        from journal_sqlite import build, connect
        with closing(connect(":memory:")) as db:
            build([], db, [])
            assert db.execute("SELECT count(*) FROM combatlog").fetchone()[0] == 0
            assert db.execute("SELECT count(*) FROM quest_critical_hits").fetchone()[0] == 0
            assert db.execute("SELECT count(*) FROM money_receipt_details").fetchone()[0] == 0
        from combatlog_cache import cached
        with TemporaryDirectory(prefix="OmniView-Cache-Selftest-") as temp:
            sample = Path(temp) / "combat.txt"
            sample.write_text('01/01/2026 20:00:00.5000  UNIT_DIED,0,nil,0x0,0x0,Creature-0-1-2-3-99-X,"Wolf",0x800,0x0\n',
                              encoding="utf-8")
            loader = cached(Path(temp) / "cache.sqlite", [sample], None)
            with closing(connect(":memory:")) as db:
                build([], db, combat_loader=loader)
                assert db.execute("SELECT dst_name FROM combatlog").fetchall() == [("Wolf",)]
        lines.append("sqlite ok; combat cache ok")
        import compat
        import updater
        assert compat.verdict(compat.ADDON_LEVELS[1]) == "ok" and updater.companion_build(applog.VERSION)
        lines.append(f"update ok; add-on interface {compat.ADDON_LEVELS[0]}-{compat.ADDON_LEVELS[1]}")
        lines.append("modules ok")
        events = queue.Queue()
        runner = tasks.Runner(events, logs=applog.LOGS)
        with_addon = [i for i in installs if i["has_addon"]]
        if with_addon:
            runner.start("overview", game=str(with_addon[0]["path"]))
            name, status, payload, seconds = events.get(timeout=300)[1:]
            lines.append(f"work process {status} in {seconds:.1f} s" + (
                f" accounts={payload['accounts']} jobs={payload['jobs']}" if status == "ok" else ""))
            if status == "ok" and payload.get("relief_ready"):
                lines.append(f"relief ready {payload['pending_relief']}")
    except Exception as exc:  # report, never raise: the test result is the file
        lines.append(f"error {type(exc).__name__}: {applog.clean(exc)}")
    Path(path).write_text("\n".join(lines) + "\n", encoding="utf-8")


def main():
    multiprocessing.freeze_support()
    if len(sys.argv) == 4 and sys.argv[1] == "--finish-update":
        # R4-162: this is the checked new program in its temporary folder; it replaces the program folder
        import tempfile
        import updater
        applog.setup("update", Path(tempfile.gettempdir()) / "OmniView-Update-Log")
        try:
            updater.finish_update(sys.argv[2], int(sys.argv[3]))
            log.info("program folder updated")
        except Exception as exc:  # noqa: BLE001 - the old program stays in place
            log.exception("update failed")
            from tkinter import messagebox
            messagebox.showerror("OmniView Companion", f"Update failed, the previous version is kept.\n{exc}")
        return
    if len(sys.argv) == 3 and sys.argv[1] == "--selftest":
        import tempfile
        # never the owner's folders: a log folder made here would get in the way of adopt_folders
        applog.setup("selftest", Path(tempfile.gettempdir()) / "OmniView-Selftest")
        selftest(sys.argv[2])
        return
    try:
        import core
    except FileExistsError as exc:
        from tkinter import messagebox
        messagebox.showerror("OmniView Companion", str(exc) + "\n" + TEXT[system_lang()]["two_backups"])
        return

    try:
        moved = core.adopt_legacy_home()
    except OSError:
        moved = None
    try:
        core.adopt_folders(only={core.PROTOCOLS})  # small, and the log file is open from here on
    except OSError:
        pass  # the old folder stays in use
    logs = core.output_folder("logs")
    try:
        unclean = applog.setup("app", logs)
    except OSError:
        if logs == core.standard_folder("PROTOCOLS"):
            raise
        unclean = applog.setup("app", core.standard_folder("PROTOCOLS"))
        log.warning("Configured log folder unavailable; using the default folder")
    if moved is not None:
        log.info("legacy home %s", "moved" if moved else "not present")
    else:
        log.warning("legacy home could not be moved (in use?)")
    legacy_link = startup_link().with_name(core.backup_paths.OLD_NAME + " Companion.lnk")
    if legacy_link.exists():
        try:
            legacy_link.unlink()
            set_startup(True)
        except OSError:
            log.warning("legacy start link could not be replaced")
    if getattr(sys, "frozen", False):
        try:
            import updater
            updater.clean_after_update()
        except Exception:  # noqa: BLE001 - leftovers only cost space
            log.warning("old update folders could not be removed")
    try:
        import ctypes
        ctypes.windll.shcore.SetProcessDpiAwareness(1)
    except Exception:  # noqa: BLE001 - older Windows: blurry but working
        pass
    try:
        import tkinter as tk
        root = tk.Tk()
        root.withdraw()
        try:  # R4-16: eagle as window and taskbar icon (bundled next to the program, else in companion/)
            icon = Path(getattr(sys, "_MEIPASS", Path(__file__).resolve().parent)) / "OmniView.ico"
            if icon.exists():
                root.iconbitmap(default=str(icon))
        except Exception:  # noqa: BLE001 - only cosmetic
            log.info("window icon not set")
        app = App(root, unclean)
        if core.old_folders():
            app.start("adopt_folders")
        root.protocol("WM_DELETE_WINDOW", app.close)
        app.cover.hide(True)               # shown once everything is in its place
        root.deiconify()
        root.update_idletasks()
        dark_title_bar(root)
        app.cover.reveal()
        if "--minimized" in sys.argv:
            root.iconify()
        else:
            root.after(1200, app.ask_startup)
        root.mainloop()
    except Exception:
        log.critical("the window failed", exc_info=True)
        try:
            from tkinter import messagebox
            messagebox.showerror("OmniView Companion", TEXT[core.language()]["fatal"] % applog.LOG)
        except Exception:  # noqa: BLE001
            pass
        raise
    finally:
        applog.finish()


if __name__ == "__main__":
    main()
