local _,ns=...
-- QA-092 (owner 16.12.2026: "es sollen lieber zu viele als zu wenige tooltips und erklärungen vorhanden sein").
-- Explanations found by the label of a button, checkbox or menu line: data categories, data types, sources
-- and fields explain themselves from the catalog and the field dictionary, everything else from TEXT below.
local L=ns.Locale

-- One line per label: German label|German|English. "label=English label" where the label has no text key;
-- "*" at the end matches the beginning, "%d" any number.
local TEXT=[[
Händlerpreis|Rechnet mit dem, was ein Händler bezahlt. Immer verfügbar.|Uses what a merchant pays. Always available.
Auktionshaus (sonst Händler)|Rechnet mit dem Auktionshauspreis. Fehlt er, gilt der Händlerpreis. Braucht ein Preis-Add-on.|Uses the auction house price, or the merchant price where none is known. Needs a price add-on.
Höherer Wert|Nimmt je Gegenstand den höheren von Händler- und Auktionspreis.|Takes the higher of merchant and auction price for every item.
Nicht zählen|Diese Seltenheit zählt beim Wert nicht mit.|This rarity does not count towards the value.
Regel des Bausteins|Nimmt die Bewertung, mit der die Komponente gebaut wurde.|Uses the valuation the component was built with.
Je Seltenheit (Grau/Weiß Händler, sonst Auktion −5 %)=By quality (grey/white vendor, else auction −5 %)|Graue und weiße Gegenstände zählen zum Händlerpreis, alles Bessere zum Auktionspreis abzüglich fünf Prozent Gebühr.|Grey and white items count at merchant price, everything better at auction price minus the five percent cut.
Bewertung*|Mit welchem Preis Beute in Gold umgerechnet wird. Klick öffnet die Auswahl.|Which price turns loot into money. Click to choose.
Frei zeichnen …|Zeichne den Umriss mit der Maus. Das Element nimmt genau diese Form an.|Draw the outline with the mouse. The element takes exactly this shape.
Aussehen|Farben und Form kopieren, auf andere Elemente übertragen oder ohne Inhalt teilen.|Copy colours and shape, put them on other elements or share them without contents.
Aussehen kopieren|Merkt sich Farben und Form dieses Elements.|Remembers the colours and shape of this element.
Aussehen einfügen|Gibt diesem Element das gemerkte Aussehen. Inhalt und Zeitraum bleiben.|Gives this element the remembered look. Contents and period stay.
Auf alle Elemente der Seite|Alle Elemente dieser Seite sehen danach aus wie dieses.|All elements of this page then look like this one.
Aussehen zurücksetzen|Entfernt eigene Farben, Form und Drehung.|Removes own colours, shape and turning.
Achteck|Macht die Karte achteckig.|Makes the card an octagon.
Dreieck|Macht die Karte dreieckig.|Makes the card a triangle.
Fünfeck|Macht die Karte fünfeckig.|Makes the card a pentagon.
Sechseck|Macht die Karte sechseckig.|Makes the card a hexagon.
Raute|Macht die Karte rautenförmig.|Makes the card a diamond.
Rund|Macht die Karte rund.|Makes the card round.
Schild|Gibt der Karte die Form eines Schilds.|Gives the card the shape of a shield.
Stern|Gibt der Karte oder dem Symbol die Form eines Sterns.|Gives the card or icon the shape of a star.
Ohne Fläche|Nimmt den Hintergrund weg. Nur die Inhalte bleiben sichtbar.|Removes the background. Only the content stays visible.
Kreis|Runde Form oder rundes Symbol.|Round shape or icon.
Quadrat|Quadratisches Symbol.|Square icon.
Kreuz|Symbol: Kreuz.|Icon: cross.
Mond|Symbol: Mond.|Icon: moon.
Münze|Symbol: Münze.|Icon: coin.
Fahne|Symbol: Fahne.|Icon: flag.
Frage|Symbol: Fragezeichen.|Icon: question mark.
Totenkopf|Symbol: Totenkopf.|Icon: skull.
Ebene|Fügt der Karte eine weitere Schicht hinzu, etwa einen Weg oder Kills.|Adds another layer to the map, such as a trail or kills.
Form|Fügt ein Rechteck, einen Kreis oder eine Linie hinzu.|Adds a rectangle, a circle or a line.
Form %d*|Diese Form bearbeiten: Farbe, Linie, Ecken und Ebene.|Edit this shape: colour, line, corners and layer.
Kennzahl|Eine einzelne Zahl, zum Beispiel Kills oder Gold pro Stunde.|A single number, such as kills or gold per hour.
Komponente erstellen|Öffnet den Baukasten. Schneller geht es meist mit deiner KI: Der Hinweis „Lass deine KI bauen“ zeigt, wie.|Opens the creator. Your AI is usually faster: the hint "Let your AI build it" shows how.
Operand|Fügt der Rechnung einen weiteren Wert hinzu.|Adds another value to the calculation.
Operand %d*|Ein Wert der Rechnung. Klick wählt ihn aus.|One value of the calculation. Click to choose it.
Pfeil|Fügt einen Pfeil hinzu, mit dem du auf etwas zeigst.|Adds an arrow to point at something.
Symbol|Fügt ein kleines Bild hinzu.|Adds a small picture.
Text|Fügt eine eigene Beschriftung hinzu.|Adds your own caption.
1 Daten=1 Data|Schritt 1: Worum geht es? Kills, Gold, Beute und so weiter.|Step 1: what is it about? Kills, gold, loot and so on.
2 Filter=2 Filter|Schritt 2: Was soll mitzählen und was nicht?|Step 2: what should count and what not?
3 Rechnen=3 Calculate|Schritt 3: Summe, Anzahl oder Durchschnitt, und wofür je eine Zeile.|Step 3: sum, count or average, and one row for each what.
4 Sortieren=4 Order|Schritt 4: Was oben steht und wie viele Zeilen erscheinen.|Step 4: what comes first and how many rows appear.
5 Bedienung=5 Controls|Schritt 5: Knöpfe und Felder, mit denen du die Komponente später steuerst.|Step 5: buttons and fields to steer the component later.
1. Spezifikation kopieren|Zeigt den Text, den deine KI braucht, um Komponenten für OmniView zu bauen. Kopiere ihn mit Strg+C.|Shows the text your AI needs to build components for OmniView. Copy it with Ctrl+C.
5. Antwort einfügen|Öffnet das Fenster, in das du die Antwort deiner KI einfügst.|Opens the window where you paste your AI's answer.
2D-Netz|Zeigt Verbindungen zwischen Einträgen als Netz.|Shows links between entries as a network.
Wann anzeigen …|Legt fest, wo oder wann diese Anzeige erscheint: in der Stadt, auf einem Schlachtfeld oder kurz nach einem Ereignis.|Sets where or when this display appears: in a city, on a battleground or briefly after something happens.
Wann …|Legt fest, wo oder wann diese Anzeige erscheint.|Sets where or when this display appears.
Gruppe|Öffnet die Auswahl für die Gruppenfiguren.|Opens the choices for the group figures.
Eigene Figur mit anzeigen|Stellt deinen Charakter zu den Figuren der Gruppe.|Puts your character next to the figures of the group.
Eigene Figur ausblenden|Zeigt nur die anderen Gruppenmitglieder.|Shows only the other group members.
3D-Figur|Zeigt einen Spieler als drehbare Figur.|Shows a player as a figure you can turn.
Balken|Zeigt die Werte als Balken, längster oben.|Shows the values as bars, longest first.
Boxplot|Zeigt, wie sich Werte verteilen: Mitte, übliche Spanne und Ausreißer.|Shows how values spread: middle, usual range and outliers.
Heatmap|Zeigt Häufungen als Farbfelder, zum Beispiel Wochentag und Stunde.|Shows clusters as coloured cells, such as weekday and hour.
Histogramm|Zeigt, wie oft Werte in einem Bereich vorkommen.|Shows how often values fall into a range.
Sankey|Zeigt, wohin Mengen fließen, zum Beispiel Gold nach Anlass.|Shows where amounts flow, such as money by cause.
Streudiagramm|Zeigt zwei Werte gegeneinander als Punkte.|Shows two values against each other as dots.
Streuung|Wie stark die Werte um den Durchschnitt schwanken.|How much the values vary around the average.
Varianz|Streuung im Quadrat. Für Rechnungen gedacht, schwer abzulesen.|Spread squared. Meant for calculations, hard to read.
Median|Der mittlere Wert. Ausreißer verfälschen ihn nicht.|The middle value. Outliers do not distort it.
Perzentil|Der Wert, unter dem ein gewählter Anteil liegt, etwa 90 Prozent.|The value below which a chosen share lies, such as 90 percent.
Spannweite|Abstand zwischen dem kleinsten und dem größten Wert.|Distance between the smallest and the largest value.
Summe|Zählt alle Werte zusammen.|Adds up all values.
Größter Wert|Nimmt den höchsten Wert.|Takes the highest value.
Kleinster Wert zuerst|Sortiert vom kleinsten zum größten Wert, etwa was zuerst abläuft.|Sorts from the smallest to the largest value, such as what runs out first.
Uhr: aus|Nimmt den Wert so, wie er aufgezeichnet wurde.|Takes the value as it was recorded.
Restzeit (läuft weiter)|Zählt eine aufgezeichnete Restzeit von jetzt an herunter. Abgelaufenes fällt weg.|Counts a recorded remaining time down from now. What has run out drops out.
Zeit bis dahin|Zeigt, wie lange es noch bis zu einem Zeitpunkt dauert. Vergangenes fällt weg.|Shows how long it still takes until a point in time. What is past drops out.
Zeit seitdem|Zeigt, wie viel Zeit seit einem Zeitpunkt vergangen ist.|Shows how much time has passed since a point in time.
Größter Wert zuerst|Sortiert vom größten zum kleinsten Wert.|Sorts from the largest to the smallest value.
Kleinster Wert|Nimmt den niedrigsten Wert.|Takes the lowest value.
Neuester Wert|Nimmt den zuletzt aufgezeichneten Wert.|Takes the most recently recorded value.
Änderung zum vorigen|Zeigt, um wie viel sich der Wert gegenüber dem Eintrag davor geändert hat.|Shows how much the value changed from the entry before.
Abstand zum vorigen (s)|Zeigt, wie viele Sekunden seit dem Eintrag davor vergangen sind.|Shows how many seconds passed since the entry before.
Tabelle|Zeigt die Werte als Tabelle mit Spalten.|Shows the values as a table with columns.
Karte|Zeigt die Einträge auf der Gebietskarte.|Shows the entries on the zone map.
Stoppuhr|Misst Zeit, von Hand oder durch Ereignisse gestartet.|Measures time, started by hand or by events.
7 Tage|Die letzten sieben Tage.|The last seven days.
30 Tage|Die letzten 30 Tage.|The last 30 days.
Heute|Alles seit Mitternacht.|Everything since midnight.
Gestern|Der ganze gestrige Tag.|All of yesterday.
Diese Woche|Seit Montag dieser Woche.|Since Monday of this week.
Letzte Woche|Montag bis Sonntag der vorigen Woche.|Monday to Sunday of last week.
Dieser Monat|Seit dem Ersten dieses Monats.|Since the first of this month.
Letzter Monat|Der ganze vorige Monat.|All of last month.
Letzte 3 Stunden=Last 3 hours|Die letzten drei Stunden, laufend aktualisiert.|The last three hours, updated as you go.
Letzte 24 Stunden=Last 24 hours|Die letzten 24 Stunden, laufend aktualisiert.|The last 24 hours, updated as you go.
Letzte N Minuten=Last N minutes|Du gibst an, wie viele Minuten zurück gezählt wird.|You choose how many minutes back to count.
Letzte N Stunden=Last N hours|Du gibst an, wie viele Stunden zurück gezählt wird.|You choose how many hours back to count.
Letzte N Tage=Last N days|Du gibst an, wie viele Tage zurück gezählt wird.|You choose how many days back to count.
Letzte Minuten aus*=Last minutes from*|Wie weit zurück gezählt wird, stellt ein Bedienelement ein.|A control sets how far back to count.
Letzte Stunden aus*=Last hours from*|Wie weit zurück gezählt wird, stellt ein Bedienelement ein.|A control sets how far back to count.
Ein Tag, so weit zurück*=One day, this far back*|Zeigt einen einzelnen Tag. Die Zahl sagt, wie viele Tage er zurückliegt: 0 ist heute.|Shows a single day. The number says how many days ago it was: 0 is today.
Letzte Tage aus*=Last days from*|Wie weit zurück gezählt wird, stellt ein Bedienelement ein.|A control sets how far back to count.
Zeitraum aus*=Period from*|Den Zeitraum stellt ein Bedienelement ein.|A control sets the period.
Zeitraum wählen|Legt fest, aus welcher Zeit die Daten stammen.|Sets which time the data comes from.
Zeitraum anwenden|Übernimmt den gewählten Anfang und das gewählte Ende.|Applies the chosen start and end.
Wie Workspace|Nimmt die Einstellung, die oben für den ganzen Workspace gilt.|Uses the setting at the top that applies to the whole workspace.
Nur auf diesem Charakter|Zeigt die HUD-Anzeige nur, wenn du mit diesem Charakter spielst.|Shows the HUD display only while you play this character.
Alle Charaktere|Zählt alle deine aufgezeichneten Charaktere zusammen.|Counts all your recorded characters together.
Dieser Charakter|Zählt nur den Charakter, mit dem du gerade spielst.|Counts only the character you are playing.
Aufgezeichnete Charaktere|Wähle einen deiner Charaktere, von dem OmniView Daten hat.|Choose one of your characters OmniView has data of.
Spieler wählen|Wähle den Spieler, um den es gehen soll.|Choose the player concerned.
<|Kleiner als der angegebene Wert.|Less than the given value.
>|Größer als der angegebene Wert.|Greater than the given value.
=|Genau gleich dem angegebenen Wert.|Exactly the given value.
≠|Alles außer dem angegebenen Wert.|Everything except the given value.
≤|Kleiner oder gleich dem angegebenen Wert.|Less than or equal to the given value.
≥|Größer oder gleich dem angegebenen Wert.|Greater than or equal to the given value.
ist=is|Zählt nur Einträge, bei denen der Wert genau so lautet.|Counts only entries where the value is exactly this.
kleiner als=less than|Zählt nur Einträge unter diesem Wert.|Counts only entries below this value.
enthält / contains=enthält / contains|Der Text muss irgendwo vorkommen. Groß- und Kleinschreibung ist egal.|The text has to appear somewhere. Upper and lower case do not matter.
einer von / one of=einer von / one of|Mehrere Werte sind erlaubt. Einer davon muss passen.|Several values are allowed. One of them has to match.
von Wert bis Wert|Zählt alles zwischen zwei Werten.|Counts everything between two values.
Ja=Yes|Nur Einträge, auf die das zutrifft.|Only entries this is true for.
Nein=No|Nur Einträge, auf die das nicht zutrifft.|Only entries this is not true for.
Ab Verknüpfung %d entfernen|Entfernt diese Verknüpfung und alle, die danach kommen.|Removes this link and all links after it.
Verknüpfen (%d)*|Verbindet zwei Datenarten, zum Beispiel Kills mit der Beute danach.|Connects two kinds of data, such as kills with the loot after them.
Zeitlich verknüpfen|Verbindet Einträge, die zeitlich zusammengehören.|Connects entries that belong together in time.
Art der Zeitverknüpfung|Legt fest, welcher Eintrag zeitlich dazugehört: der davor, der danach oder der nächste.|Sets which entry belongs in time: the one before, after or the closest.
Zeitfenster*|Wie weit die beiden Einträge höchstens auseinanderliegen dürfen.|How far apart the two entries may be at most.
Paare*|Ob jeder passende Eintrag zählt oder nur der beste.|Whether every matching entry counts or only the best one.
Zeilen ohne Treffer behalten|Zeigt auch Einträge, zu denen nichts Passendes gefunden wurde.|Also shows entries without a match.
Weiteres Feldpaar|Beide Einträge müssen zusätzlich in einem weiteren Wert übereinstimmen.|Both entries also have to match in another value.
danach (Zeitfenster)|Sucht den passenden Eintrag nach dem ersten.|Looks for the matching entry after the first one.
davor (Zeitfenster)|Sucht den passenden Eintrag vor dem ersten.|Looks for the matching entry before the first one.
letzter Eintrag davor|Nimmt den letzten Eintrag, der davor liegt.|Takes the last entry before it.
bis zum nächsten|Reicht bis zum nächsten Eintrag derselben Art.|Lasts until the next entry of the same kind.
mit kleinem Abstand|Nimmt Einträge, die fast gleichzeitig liegen.|Takes entries that are almost at the same time.
alle Treffer|Jeder passende Eintrag zählt.|Every matching entry counts.
beliebig weit|Ohne Begrenzung der Zeit dazwischen.|No limit on the time between.
und in|Beide Bedingungen müssen zugleich gelten.|Both conditions have to be true at once.
oder in|Es genügt, wenn eine der Bedingungen gilt.|One of the conditions is enough.
Zeitspannen bilden|Macht aus Beginn und Ende eine Zeitspanne, zum Beispiel vom Pull bis zum Kampfende.|Turns a start and an end into a time span, such as from pull to end of combat.
Beginn bei|Welches Ereignis die Zeitspanne beginnt.|Which event starts the time span.
Ende bei|Welches Ereignis die Zeitspanne beendet.|Which event ends the time span.
Abbrechen|Schließt ohne zu speichern.|Closes without saving.
Schließen|Schließt dieses Fenster.|Closes this window.
Zurück|Einen Schritt zurück.|One step back.
Weiter|Zum nächsten Schritt.|To the next step.
Löschen|Löscht diesen Eintrag.|Deletes this entry.
Entfernen|Nimmt diesen Eintrag heraus.|Takes this entry out.
Hinzufügen|Fügt diesen Eintrag hinzu.|Adds this entry.
Leeren|Macht das Feld wieder leer.|Empties the field.
Prüfen|Prüft den eingefügten Text und zeigt, was er enthält. Gespeichert wird noch nichts.|Checks the pasted text and shows what it holds. Nothing is saved yet.
Setzen|Übernimmt den Wert.|Applies the value.
Duplizieren|Legt eine Kopie an, die du unabhängig ändern kannst.|Makes a copy you can change on its own.
Alles|Nimmt alles.|Takes everything.
Alle entfernen|Entfernt alle Einträge dieser Liste.|Removes all entries of this list.
Alle ausblenden|Blendet alle auf einmal aus.|Hides all at once.
Alle einblenden|Zeigt alle auf einmal wieder.|Shows all again at once.
Alle ausschalten|Schaltet alle sichtbaren Datentypen ab. Technisch nötige bleiben an.|Switches off all visible data types. Technically required ones stay on.
Alle einschalten|Schaltet alle sichtbaren Datentypen ein.|Switches on all visible data types.
Alles aufklappen|Öffnet alle Gruppen der Liste.|Opens all groups of the list.
Alles zuklappen|Schließt alle Gruppen der Liste.|Closes all groups of the list.
Alle erfassten Daten=All recorded data|Alles, was OmniView aufzeichnet, nach Themen geordnet.|Everything OmniView records, sorted by topic.
Als Ansicht|Speichert die aktuelle Einstellung als eigene Ansicht.|Saves the current setting as a view of its own.
Als Kartenbaustein speichern|Legt die Karte mit deinen Zeichnungen in die Bibliothek.|Puts the map with your drawings into the library.
Achsen zeigen|Zeigt Titel, Wertelinien mit Beträgen und den ersten und letzten Eintrag.|Shows the title, value lines with amounts and the first and last entry.
Achsen ausblenden|Zeigt nur die Linie oder die Säulen, ohne Beschriftung.|Shows only the line or the columns, without labels.
Als Säulen zeigen|Zeichnet den Verlauf als Säulen statt als Linie.|Draws the course as columns instead of a line.
Als Tabelle|Zeigt dieselben Daten als Tabelle.|Shows the same data as a table.
Als Text öffnen|Zeigt den Inhalt als Text, den du mit Strg+C kopieren kannst.|Shows the content as text you can copy with Ctrl+C.
Gruppe|Für deine Gruppe.|For your party.
Schlachtzug|Für deinen Schlachtzug.|For your raid.
Aus dem Chat holen|Holt eine Komponente, die jemand im Chat angeboten hat.|Fetches a component someone offered in chat.
An neue Form anpassen|Rückt alle Teile so, dass sie in die neue Form passen.|Moves all parts so they fit the new shape.
Positionen beibehalten|Ändert nur die Form. Alle Teile bleiben, wo sie sind.|Changes only the shape. All parts stay where they are.
Ansicht*=View: *|Wie die Liste geordnet wird: nach Themen oder als eine Tabelle.|How the list is arranged: by topic or as one table.
Anzeigen|Zeigt dieses Teil wieder.|Shows this part again.
Einblenden|Zeigt dieses Teil wieder.|Shows this part again.
Diagramm %d*|Diesen Baustein öffnen: Daten, Farbe, Größe und Ebene.|Open this piece: data, colour, size and layer.
Zahl %d*|Diesen Baustein öffnen: Daten, Farbe, Größe und Ebene.|Open this piece: data, colour, size and layer.
Checkliste %d*|Diesen Baustein öffnen: Aufgaben, Farbe, Größe und Ebene.|Open this piece: tasks, colour, size and layer.
Tabelle %d*|Diesen Baustein öffnen: Daten, Spalten, Farbe und Ebene.|Open this piece: data, columns, colour and layer.
3D-Figur %d*|Diesen Baustein öffnen: einzelne Teile, Größe und Ebene.|Open this piece: single parts, size and layer.
Karte und Ausschnitt|Karte wählen, zuschneiden, Ebenen und Laufwege.|Choose the map, cut it, layers and routes.
Karte wählen|Zeigt eine andere Landkarte in diesem Element.|Shows another map in this element.
Diese Karte zuschneiden|Zeichne einen Umriss. Dieses Element zeigt danach nur noch den Ausschnitt.|Draw an outline. This element then shows only that part.
Einfügen|Text, Pfeil, Zahl oder Form zu diesem Element hinzufügen.|Add text, an arrow, a number or a shape to this element.
Inhalt bearbeiten|Alles, was diesen Baustein selbst betrifft: Wortlaut, Daten, Spalten, Bedingungen.|Everything about this piece itself: wording, data, columns, conditions.
Inhalt und Daten|Was dieses Element zeigt: Filter, Zeitleiste, Regeln und Darstellung der Werte.|What this element shows: filters, timeline, rules and how values are written.
Teile und Ebenen|Alle Teile dieses Elements: auswählen, ordnen, einzeln bearbeiten oder wieder einblenden.|All parts of this element: pick, stack, edit one by one or show again.
Schrift|Ausrichtung, Farbe und Größe der Schrift.|Alignment, colour and size of the writing.
Sichtbarkeit|Wann, wo und für welchen Charakter die Anzeige zu sehen ist.|When, where and for which character the display is visible.
Speichern und teilen|Als Link in den Chat setzen, als Text kopieren oder als eigene Komponente aufheben.|Put a link into chat, copy as text or keep as a component of your own.
Einzelne Teile|Jeder Text, Knopf und jede Spalte dieses Elements einzeln: umformulieren, verschieben, färben, ausblenden oder löschen.|Every text, button and column of this element by itself: reword, move, colour, hide or delete.
Nur die Figur zeigen|Blendet alle Texte, Knöpfe und den Hintergrund aus. „Standardanordnung“ holt alles zurück.|Hides all texts, buttons and the background. "Default arrangement" brings everything back.
Nur das Diagramm zeigen|Blendet alle Texte, Knöpfe und den Hintergrund aus. „Standardanordnung“ holt alles zurück.|Hides all texts, buttons and the background. "Default arrangement" brings everything back.
Nur die Zahl zeigen|Blendet alle Texte und den Hintergrund aus. „Standardanordnung“ holt alles zurück.|Hides all texts and the background. "Default arrangement" brings everything back.
Einzelteile anordnen (Doppelklick)|Namen, Werte, Spalten oder Achsentexte bekommen eigene Rahmen und lassen sich getrennt verschieben.|Names, values, columns or axis texts get frames of their own and can be moved separately.
Eigenen Text entfernen|Zeigt wieder den Text von OmniView.|Shows OmniView's own text again.
Knopfrahmen ausblenden|Lässt nur die Schrift des Knopfes stehen. Er funktioniert weiter.|Leaves only the writing of the button. It goes on working.
Knopfrahmen zeigen|Zeigt den Knopf wieder mit Rahmen.|Shows the button with its frame again.
Ausblenden|Versteckt dieses Teil. Es geht nichts verloren.|Hides this part. Nothing is lost.
Art: Fehler=Type: problem|Du meldest etwas, das nicht richtig funktioniert.|You report something that does not work properly.
Art: Vorschlag=Type: suggestion|Du schlägst etwas Neues vor.|You suggest something new.
Speichern|Übernimmt deine Eingabe.|Keeps what you entered.
+ Zeile|Hängt unten eine leere Zeile an.|Adds an empty row at the end.
Letzte Zeile löschen|Entfernt die unterste Zeile samt Inhalt.|Removes the last row and its content.
Alles als Text bearbeiten …|Öffnet alle Zeilen als Text. So lassen sich lange Listen einfügen oder auf einmal ändern.|Opens all lines as text, so long lists can be pasted or changed at once.
Kopfzeile zeigen|Zeigt die Spaltennamen über der Tabelle.|Shows the column names above the table.
Kopfzeile ausblenden|Nimmt die Spaltennamen weg.|Hides the column names.
Spaltenname|Ändert den Namen der Spalte.|Changes the name of the column.
Freie Tabelle*|Eine Tabelle, die du selbst ausfüllst. Doppelklick auf eine Zelle zum Schreiben.|A table you fill in yourself. Double-click a cell to write.
Aufgaben bearbeiten|Ändert die Zeilen deiner Checkliste.|Changes the lines of your checklist.
Haken zurücksetzen|Entfernt alle Haken oder stellt ein, wann das von selbst geschieht.|Removes all ticks or sets when that happens by itself.
Symbole*=Symbols*|Welche Zeichen du in der Tabelle durchklicken kannst.|Which signs you can click through in the table.
Aufzeichnung|Was OmniView mitschreibt und was nicht.|What OmniView records and what not.
Aus Workspace entfernen|Nimmt die Karte von dieser Seite. In der Bibliothek bleibt sie erhalten.|Takes the card off this page. It stays in the library.
Auswahl|Eine Auswahl zum Durchklicken.|A choice to click through.
Auswahl:*=Selection:*|Dieser Filter kommt von einem Klick in einer Karte. Klick hebt ihn auf.|This filter comes from a click in a card. Click to remove it.
Automatisch|OmniView entscheidet passend zu deinem Spiel.|OmniView decides to suit your game.
Baustein löschen|Löscht diese Komponente aus deiner Bibliothek.|Deletes this component from your library.
Bausteinfarben|Ändert die Farben dieser Karte.|Changes the colours of this card.
Bearbeitung beenden|Fertig: Karten lassen sich nicht mehr versehentlich verschieben.|Done: cards can no longer be moved by accident.
Layout bearbeiten|Danach kannst du Karten verschieben und ihre Größe ändern.|Lets you move cards and change their size.
Bedienelemente=Controls|Schalter, Auswahl, Zahl und Text, mit denen du Karten steuerst.|Switch, choice, number and text to steer cards.
Neues Bedienelement|Legt einen Schalter, eine Auswahl oder ein Eingabefeld an.|Creates a switch, a choice or an input field.
Beenden beim Verlassen des Gebiets|Die Stoppuhr hält an, sobald du das Gebiet verlässt.|The stopwatch stops when you leave the zone.
Adresse kopieren=Copy address|Öffnet die Feedback-Adresse zum Kopieren mit Strg+C.|Opens the feedback email address for copying with Ctrl+C.
Vormerken=Save draft|Speichert einen lokalen Entwurf für den Companion. Du verschickst die E-Mail selbst.|Saves a local draft for the Companion. You send the email yourself.
Beschriftung|Der Text, der am Element steht.|The text shown on the element.
Beute (vermutet)|Goldzuwachs, den OmniView aus dem Ablauf als Beute erkennt, obwohl das Spiel ihn nicht so meldet.|Money OmniView recognises as loot from the sequence, although the game does not report it as such.
Checkliste*|Liste zum Abhaken.|List to tick off.
Daten bearbeiten=Edit data|Öffnet den Baukasten für die Daten dieser Karte.|Opens the creator for the data of this card.
Daten übernehmen=Apply data|Übernimmt die gewählten Daten in die Karte.|Takes the chosen data into the card.
Datenreihe ergänzen=Add series|Zeichnet eine zweite Linie in dasselbe Diagramm.|Draws a second line into the same chart.
Tabellendaten wählen|Legt fest, welche Daten die Tabelle füllt.|Sets which data fills the table.
Experimentiermodus einschalten …=Turn on experiment mode …|Nur für die Entwicklung: fragt auch ungeprüfte Abfragen. Kann das Spiel abstürzen lassen. Braucht den Companion.|Development only: also asks unchecked queries. Can crash the game. Needs the Companion.
Experimentiermodus ausschalten=Turn off experiment mode|Fragt wieder nur geprüfte Abfragen.|Asks checked queries only again.
Vorheriger Teil=Previous part|Zeigt den vorigen Teil des Exports noch einmal.|Shows the previous part of the export again.
Nächster Teil=Next part|Zeigt den nächsten Teil. Erst klicken, wenn der jetzige in der KI angekommen ist.|Shows the next part. Click it only after the current one has reached the AI.
Vorauswahl wiederherstellen=Restore preset|Setzt die Themen zurück auf die Vorauswahl: alle Themen außer Technik und Schadensmesser, ohne eigene Einzelhäkchen.|Sets the topics back to the preset: every topic except Technical and Damage meter, without single boxes of your own.
Zeitraum optimieren=Optimize period|Sucht den Abschnitt mit der meisten Spielzeit, der in eine Chatnachricht passt, und übernimmt ihn. Zeit, in der du ausgeloggt warst, zählt nicht. Mit gewählten Sitzungen sucht er nur in diesen.|Finds the part with the most play time that fits into one chat message and selects it. Time you were logged out does not count. With chosen sessions it searches only those.
Sitzungen: alle=Sessions: all|Öffnet die Liste der erkannten Sitzungen, also jedes Einloggen mit Figur, Uhrzeit und Dauer. Wähle eine oder mehrere; der Export enthält dann nur diese.|Opens the list of detected sessions: each login with character, time and length. Choose one or more; the export then holds only those.
Alle Sitzungen=All sessions|Hebt die Sitzungsauswahl auf. Der Export nimmt wieder alle Sitzungen im Zeitraum.|Clears the session choice. The export takes every session in the period again.
Download-Link anzeigen|Zeigt die Adresse, unter der du den Companion bekommst.|Shows the address where you get the Companion.
Link kopieren=Copy link|Zeigt die Adresse markiert an. Kopiere sie mit Strg+C.|Shows the address selected. Copy it with Ctrl+C.
+15°|Dreht um 15 Grad nach rechts.|Turns 15 degrees to the right.
-15°|Dreht um 15 Grad nach links.|Turns 15 degrees to the left.
0°|Stellt das Teil wieder gerade.|Makes the part straight again.
Ebene: ganz hinten=Layer: back|Die Anzeige liegt hinter allen anderen Teilen deines Bildschirms.|The display lies behind everything else on your screen.
Ebene: normal=Layer: normal|Die Anzeige liegt auf der üblichen Höhe.|The display lies at the usual level.
Ebene: vorne=Layer: front|Die Anzeige liegt vor den meisten anderen Teilen.|The display lies in front of most other parts.
Ebene: ganz vorne=Layer: top|Die Anzeige liegt vor allem anderen.|The display lies in front of everything.
Ebenen (vorne zuerst)|Alle Teile der Reihe nach. Das oberste verdeckt die anderen.|All parts in order. The first one covers the others.
Ebenenreihenfolge|Legt fest, welches Teil vor den anderen liegt.|Sets which part lies in front of the others.
Eine Ebene nach hinten|Schiebt das Teil hinter das nächste.|Moves the part behind the next one.
Eine Ebene nach vorn|Schiebt das Teil vor das nächste.|Moves the part in front of the next one.
Ganz nach hinten|Schiebt das Teil hinter alle anderen.|Moves the part behind all others.
Ganz nach vorn|Schiebt das Teil vor alle anderen.|Moves the part in front of all others.
Eigener Weg=Own trail|Zeigt, wo du entlanggelaufen bist.|Shows where you walked.
Eigene Zeitspannen (alle)|Alle Zeitspannen, die du selbst angelegt hast.|All time spans you created yourself.
Lektion beenden|Beendet diese Lektion. Was du schon gebaut hast, bleibt.|Ends this lesson. What you have built stays.
Lektionen öffnen|Öffnet kurze Übungen zu jedem Diagramm und jeder wichtigen Funktion.|Opens short exercises for every chart and every important feature.
Entsperren|Danach lässt sich die Anzeige wieder verschieben.|Lets you move the display again.
Sperren|Hält die Anzeige an ihrem Platz fest.|Keeps the display in place.
Fixieren|Hält die Anzeige fest und lässt Klicks ins Spiel durch.|Keeps the display in place and lets clicks through to the game.
Fixiert (klickdurchlässig)|Die Anzeige bleibt stehen und Klicks gehen ins Spiel durch.|The display stays put and clicks go through to the game.
Erweiterter Export|Öffnet die Seite mit allen Einstellungen für den Export.|Opens the page with all export settings.
Text-Auftrag und neu laden|Merkt den Textexport für den Companion vor und lädt die Oberfläche neu. Ein laufender Companion schreibt die Textdatei danach von selbst.|Leaves the text export to the Companion and reloads the interface. A running Companion then writes the text file on its own.
SQLite-Auftrag und neu laden|Merkt eine SQLite-Datenbank des Zeitraums für den Companion vor und lädt die Oberfläche neu. Die Datei enthält alle Einzelheiten und eignet sich für KI mit Dateiauswertung.|Leaves a SQLite database of the period to the Companion and reloads the interface. The file holds every detail and suits an AI that can read files.
KI-Export|Deine Daten als Text für ChatGPT, Claude, Gemini und andere.|Your data as text for ChatGPT, Claude, Gemini and others.
KI-Export erstellen|Erstellt den Text aus deiner Auswahl. Danach kopierst du ihn mit Strg+C und fügst ihn bei deiner KI ein.|Creates the text from your selection. Then copy it with Ctrl+C and paste it into your AI.
Namen pseudonymisieren|Ersetzt die Namen anderer Spieler durch Platzhalter. Empfohlen, bevor du den Text weitergibst.|Replaces the names of other players with placeholders. Recommended before you pass on the text.
Ziel*=Target: *|Wie lang der Text höchstens werden soll, damit deine KI ihn ganz lesen kann.|How long the text may get so your AI can read all of it.
Farbe|Ändert die Farbe.|Changes the colour.
Farbwähler|Öffnet den Farbkreis des Spiels.|Opens the game's colour wheel.
Füllfarbe|Farbe im Inneren der Form.|Colour inside the shape.
Linienfarbe|Farbe der Linie.|Colour of the line.
Linienstärke|Wie dick die Linie ist.|How thick the line is.
Linie|Zeichnet eine gerade Linie.|Draws a straight line.
Linie löschen|Löscht diese Linie von der Karte.|Deletes this line from the map.
Pin löschen|Löscht diesen Pin von der Karte.|Deletes this pin from the map.
Akzentfarbe wählen|Farbe für markierte und wichtige Stellen.|Colour for selected and important parts.
Hauptfarbe wählen|Grundfarbe des ganzen Fensters.|Base colour of the whole window.
Menüfarbe wählen|Farbe der Menüs und Ränder.|Colour of menus and borders.
Obsidian · Kupfer=Obsidian · Copper|Farbschema: dunkelgrau mit Kupfer.|Colour scheme: dark grey with copper.
Forest · Salbei=Forest · Sage|Farbschema: dunkelgrün mit Salbei.|Colour scheme: dark green with sage.
Midnight · Violett=Midnight · Violet|Farbschema: nachtblau mit Violett.|Colour scheme: midnight blue with violet.
Glacier · Blau=Glacier · Blue|Farbschema: eisblau.|Colour scheme: ice blue.
Türkis=Turquoise|Farbschema: türkis.|Colour scheme: turquoise.
Filter aufheben|Entfernt die Filter. Danach zählt wieder alles.|Removes the filters. Everything counts again.
Keine Filter: alle Einträge zählen|Im Moment zählt alles mit. Klick legt einen Filter an.|Everything counts at the moment. Click to add a filter.
Ganze Karte zeigen|Passt die Landkarte vollständig in das Feld ein.|Fits the whole map into the frame.
Karte füllt das Element|Füllt das Feld ganz aus. Ränder der Landkarte werden abgeschnitten.|Fills the frame. The edges of the map are cut off.
Kein Ausschnitt|Zeigt wieder die ganze Karte statt deines Ausschnitts.|Shows the whole map again instead of your section.
Karte %d*|Landkarte eines Gebiets.|Map of a zone.
Kartenwert=Card value|Welche Zahl auf der Karte gezeigt wird.|Which number the map shows.
Live-Karte: aus=Live map: off|Die Karte folgt dir nicht.|The map does not follow you.
Live-Karte: Weg=Live map: trail|Die Karte folgt dir und zeichnet deinen Weg mit.|The map follows you and draws your trail.
Live-Karte: Weg und Kämpfe=Live map: trail and fights|Dein Weg und wo du gekämpft hast.|Your trail and where you fought.
Live-Karte: Weg, Kämpfe und Gold=Live map: trail, fights and gold|Dein Weg, deine Kämpfe und wo du Gold bekommen hast.|Your trail, your fights and where you got money.
Meine Karte|Deine eigene Karte mit Pins und Linien.|Your own map with pins and lines.
Gesamt anzeigen|Zeigt zusätzlich die Summe über alle Zeilen.|Also shows the sum of all rows.
Pro Stunde*=Per hour*|Rechnet den Wert auf eine Stunde Spielzeit um.|Converts the value to one hour of play.
Pro Stunde anzeigen|Rechnet den Wert auf eine Stunde Spielzeit um.|Converts the value to one hour of play.
Auf ganze Zahl abrunden|Zeigt nur volle Einheiten, zum Beispiel wie viele Tränke du brauen kannst.|Shows whole units only, for example how many potions you can brew.
Nicht mehr abrunden|Zeigt wieder den genauen Wert.|Shows the exact value again.
Rahmen blinken lassen|Um die Anzeige pulsiert ein Rahmen, solange die Warnung gilt.|A frame pulses around the display while the warning holds.
Wenigstes Leben zuerst|Wer am wenigsten Leben hat, steht oben. Im Kampf gibt das Spiel die Zahlen teils nicht her, dann bleibt die Reihenfolge der Gruppe.|Whoever has the least health stands on top. In a fight the game partly locks the numbers, then the order of the group stays.
Reihenfolge der Gruppe|Die Mitglieder stehen wieder so, wie sie in der Gruppe sind.|The members stand as they are in the group again.
nicht mehr blinken|Die Warnung gilt weiter, der Rahmen steht still.|The warning still holds, the frame stands still.
HUD|Anzeigen direkt auf deinem Bildschirm, auch bei geschlossenem OmniView.|Displays right on your screen, even while OmniView is closed.
Vom HUD entfernen|Nimmt die Anzeige vom Bildschirm. Die Karte im Workspace bleibt.|Takes the display off your screen. The card in the workspace stays.
Nur Wert anzeigen (Mini-HUD)|Zeigt nur die Zahl, ohne Titel und Rahmen.|Shows only the number, without title and frame.
Transparenter Hintergrund|Macht den Hintergrund der Anzeige unsichtbar.|Makes the background of the display invisible.
Menüknopf auf dem HUD|Zeigt an jeder Anzeige einen kleinen Knopf für ihr Menü.|Shows a small menu button on every display.
OmniView schließen und HUD ansehen|Schließt das Fenster, damit du deine Anzeigen siehst.|Closes the window so you can see your displays.
Verschieben|Ziehen verschiebt die Anzeige.|Drag to move the display.
Hilfe|Kurze Erklärungen zu allem und Anleitungen für deine KI.|Short explanations of everything and guides for your AI.
Hintergrund|Fläche hinter dem Inhalt.|Area behind the content.
Hintergrund ausblenden|Macht die Fläche hinter dem Inhalt unsichtbar.|Makes the area behind the content invisible.
Hintergrund zeigen|Zeigt die Fläche hinter dem Inhalt wieder.|Shows the area behind the content again.
Hintergrund der Fläche|Farbe, Form und Deckkraft der Fläche.|Colour, shape and opacity of the area.
Hintergrundmenü|Öffnet das Menü der Fläche, auch wenn Teile sie verdecken.|Opens the menu of the area, even where parts cover it.
Im Expertenmodus öffnen|Öffnet dieselbe Komponente im Experten-Baukasten mit allen Möglichkeiten.|Opens the same component in the expert creator with all options.
Advanced=Advanced|Alle Möglichkeiten in fünf Schritten. Für Leute, die gern selbst bauen.|All options in five steps. For people who like to build themselves.
Simple=Simple|Ein Satz aus zwei Auswahlen. Damit ist eine einfache Anzeige in Sekunden fertig.|One sentence from two selections. A simple display is ready in seconds.
Einfach=Simple|Ein Satz aus zwei Auswahlen. Damit ist eine einfache Anzeige in Sekunden fertig.|One sentence from two selections. A simple display is ready in seconds.
Experte=Expert|Alle Möglichkeiten in fünf Schritten. Für Leute, die gern selbst bauen.|All options in five steps. For people who like to build themselves.
Im Workspace speichern|Speichert und legt die Karte auf die aktuelle Seite.|Saves and puts the card on the current page.
In Bibliothek speichern|Speichert nur in der Bibliothek, ohne die Karte abzulegen.|Saves to the library only, without placing the card.
Speichern {and} platzieren|Speichert die Komponente und legt sie in deinen Workspace.|Saves the component and puts it into your workspace.
Import|Fügt eine Komponente ein, die du von deiner KI oder einem Freund hast.|Adds a component you got from your AI or a friend.
Importieren|Hier fügst du ein, was dir deine KI oder ein Freund geschickt hat.|Paste what your AI or a friend sent you here.
Importziel=Import target|Wohin das Eingefügte kommt.|Where the pasted content goes.
In aktuellen Workspace|Legt das Eingefügte auf die offene Seite.|Puts the pasted content on the open page.
In anderen Workspace|Wähle einen anderen Workspace als Ziel.|Choose another workspace as the target.
Jetzt Oberfläche neu laden|Lädt die Oberfläche neu. Das Spiel schreibt dabei deine Daten in die Datei.|Reloads the interface. The game writes your data to its file.
Klasse ≥ %d*|Zeigt nur Datentypen, die mindestens so viel Platz brauchen.|Shows only data types that need at least this much space.
Klasse %d*|Wie viel Platz ein Datentyp braucht: 1 sehr wenig, 5 sehr viel.|How much space a data type needs: 1 very little, 5 a lot.
nur Klasse %d*=class %d only|Zeigt nur Datentypen mit dem größten Platzbedarf.|Shows only data types that need the most space.
alle Klassen|Zeigt alle Datentypen, egal wie viel Platz sie brauchen.|Shows all data types, however much space they need.
Zeigen*=Show: *|Filtert die Liste nach dem Platzbedarf.|Filters the list by the space needed.
Komponente …*|Wähle eine vorhandene Komponente aus.|Choose an existing component.
Komponenten exportieren|Zeigt die Komponenten dieser Seite als Text zum Weitergeben.|Shows the components of this page as text to pass on.
Workspace teilen|Gibt diese Seite mit ihrem Aufbau weiter. Deine Daten sind nicht dabei.|Passes on this page with its layout. Your data is not included.
Workspace teilen (mit Layout)|Gibt diese Seite mit ihrem Aufbau weiter. Deine Daten sind nicht dabei.|Passes on this page with its layout. Your data is not included.
Workspace importieren|Fügt eine ganze Seite ein, die du bekommen hast.|Adds a whole page you received.
Workspace umbenennen|Gibt diesem Workspace einen anderen Namen.|Gives this workspace another name.
Workspace|Deine Seiten mit allen Karten.|Your pages with all cards.
Leerer Workspace|Legt eine leere Seite an.|Creates an empty page.
jedes Mal fragen|Beim Einloggen fragt OmniView, ob das Kampflog laufen soll.|At login OmniView asks whether the combat log should run.
immer starten|Schaltet das Kampflog jetzt und bei jedem Login ein, ohne zu fragen.|Switches the combat log on now and at every login without asking.
nie starten|OmniView fragt nicht mehr und schaltet das Kampflog nicht ein.|OmniView no longer asks and does not switch the combat log on.
Spezifikation für KI|Der Bauplan für deine KI. Kopiere ihn in den Chat mit der KI und schreibe darunter, was du sehen möchtest.|The building plan for your AI. Copy it into the chat with the AI and write below it what you want to see.
Kräuter (Handwerkswaren)=Herbs (trade goods)|Zählt nur Kräuter.|Counts only herbs.
Links|Linksbündig.|Aligned left.
Links ausrichten|Setzt den Text an den linken Rand.|Puts the text at the left edge.
Mitte|In der Mitte.|In the middle.
Mittig ausrichten|Setzt den Text in die Mitte.|Puts the text in the middle.
Rechts|Rechtsbündig.|Aligned right.
Rechts ausrichten|Setzt den Text an den rechten Rand.|Puts the text at the right edge.
Oben|Am oberen Rand.|At the top.
Unten|Am unteren Rand.|At the bottom.
Minimap-Knopf*=Minimap button*|Zeigt oder versteckt den OmniView-Knopf an der Minikarte. /omniview öffnet das Fenster immer.|Shows or hides the OmniView button at the minimap. /omniview always opens the window.
Name (für Filter und Formeln)|Unter diesem Namen findest du das Bedienelement bei Filtern und Formeln wieder.|You find the control under this name in filters and formulas.
Nicht mehr fragen (Auswahl für diesen Charakter merken)=Do not ask again (remember the choice for this character)|Merkt sich deine Antwort für diesen Charakter. Unter „Optionen“ änderbar.|Remembers your answer for this character. Change it under "Options".
Nicht starten=Do not start|Das Kampflog bleibt aus. Schaden und Heilung fehlen dann in der Auswertung.|The combat log stays off. Damage and healing are then missing from the evaluation.
Als Text kopieren=Copy as text|Zeigt den Aufbau als Text zum Kopieren, zum Beispiel für Discord.|Shows the setup as text to copy, for example for Discord.
Als neuen Workspace=As a new workspace|Legt den geteilten Workspace als eigenen Workspace an. Deine bleiben, wie sie sind.|Adds the shared workspace as one of its own. Yours stay as they are.
In einen neuen Workspace=Into a new workspace|Legt einen neuen Workspace an und setzt das Element hinein.|Creates a new workspace and puts the element into it.
Weitere …=More …|Zeigt die übrigen Workspaces.|Shows the other workspaces.
Anflüstern=Whisper|Flüstert dem eingetragenen Spieler den Link. Abgeschickt wird mit Enter.|Whispers the link to the player entered. Press Enter to send it.
Mein Ziel anflüstern=Whisper my target|Flüstert den Link an den Spieler, den du im Ziel hast. Abgeschickt wird mit Enter.|Whispers the link to the player you have targeted. Press Enter to send it.
In die offene Chatzeile=Into the open chat line|Hängt den Link an das an, was du gerade im Chat schreibst.|Adds the link to what you are writing in chat.
Nur Aussehen=Look only|Teilt Farben, Form und Schrift, nicht den Inhalt.|Shares colours, shape and text style, not the content.
Nur Farben=Colours only|Teilt die Farben und Formen dieses Workspaces.|Shares the colours and shapes of this workspace.
Nur Anordnung=Arrangement only|Teilt, wo auf den Seiten was steht.|Shares what stands where on the pages.
Ohne Anordnung=Without arrangement|Teilt alle Elemente, der andere ordnet sie selbst an.|Shares all elements, the other player arranges them.
Kampfmesser=Combat meter|Was das Schadensmesser des Spiels und das Kampflog je Kampf festhalten.|What the game's damage meter and the combat log keep for each fight.
Verursachter Schaden=Damage done|Schaden, den du gemacht hast.|Damage you did.
Übersicht=Overview|Der Name dieses Workspaces.|The name of this workspace.
Starten=Start|Schaltet das Kampflog des Spiels ein. Der Companion liest es später aus.|Switches on the game's combat log. The Companion reads it later.
Nur dann sichtbar=Visible only then|Das Teil erscheint nur, wenn die Bedingung stimmt.|The part appears only when the condition is true.
Nur zeigen, wenn|Blendet das Teil abhängig von einem Bedienelement ein und aus.|Shows and hides the part depending on a control.
Optionen|Sprache, Farben, Rundgang und weitere Einstellungen.|Language, colours, tour and more settings.
Speicher|Wie voll die Spieldatei ist und was der Companion sichert.|How full the game file is and what the Companion backs up.
Pause|Hält die Stoppuhr an. Start setzt sie fort.|Pauses the stopwatch. Start continues it.
Start|Startet die Stoppuhr.|Starts the stopwatch.
Stopp|Beendet die Messung.|Ends the measurement.
Pivot · Spalten nach=Pivot · Columns by|Macht aus den Werten eines Feldes eigene Spalten.|Turns the values of a field into columns.
Gold (netto)=Gold (net)|Einnahmen minus Ausgaben.|Income minus expenses.
Gemeinsame Sichtungen=Shared sightings|Spieler, die du mehrmals gesehen hast.|Players you saw several times.
Rundgang beenden|Schließt den Rundgang. Du kannst ihn unter „Hilfe“ jederzeit neu starten.|Closes the tour. You can start it again any time under "Help".
Fertig|Beendet und schließt.|Finishes and closes.
Rundgang starten|Ein Rahmen zeigt dir Schritt für Schritt, wo du klickst und was jeder Punkt bedeutet. Du kannst jederzeit aufhören.|A frame shows you step by step where to click and what everything means. You can stop at any time.
Raster|Karten rasten an einem Gitter ein. Ordentlich und einfach.|Cards snap to a grid. Tidy and simple.
Frei|Karten liegen frei und dürfen sich überdecken.|Cards are placed freely and may overlap.
Schriftgröße|Wie groß der Text ist.|How large the text is.
Schriftart=Typeface|Wählt eine der vier Schriften des Spiels oder einen Umriss um die Buchstaben.|Chooses one of the four typefaces of the game or an outline around the letters.
Schreibschrift=Handwriting|Die geschwungene Schrift der Questtexte.|The curved writing of the quest texts.
Plakatschrift=Poster type|Die dicke Schrift der Kampfzahlen.|The bold type of the combat numbers.
Anzeigeform=Display form|Zeigt die Zahl als Balken, Säule, Ring, Tacho oder Kästchen.|Shows the number as a bar, column, ring, speedometer or boxes.
Voll bei …=Full at …|Bei diesem Wert ist der Balken, Ring oder Tacho ganz gefüllt.|At this value the bar, ring or speedometer is completely filled.
Dicker Ring=Thicker ring|Macht Ring oder Tacho kräftiger.|Makes the ring or speedometer stronger.
Zahl anzeigen=Show the number|Zeigt oder versteckt die Zahl in der Anzeige.|Shows or hides the number in the display.
Farbe des leeren Teils=Colour of the empty part|Die Farbe hinter der Füllung.|The colour behind the filling.
Anzahl Kästchen=Number of boxes|In wie viele Kästchen der volle Wert geteilt wird.|Into how many boxes the full value is divided.
Immer kreisrund=Always a true circle|Der Kreis bleibt rund, auch wenn das Element breit oder hoch gezogen wird.|The circle stays round even when the element is drawn wide or tall.
Form halten beim Ziehen=Keep the form when resized|Teile mit diesem Haken liegen zusammen in einem Quadrat in der Mitte. Ein Bild aus mehreren Formen bleibt so heil, wenn du das Element breiter oder höher ziehst.|Parts with this tick lie together in a square in the middle. So a picture made of several shapes stays whole when you draw the element wider or taller.
Trennlinien zeigen=Show dividing lines|Die Linie unter der Kopfzeile der Tabelle.|The line below the heading of the table.
Schriftfarbe=Text colour|Farbe der Werte in dieser Spalte.|Colour of the values in this column.
Balkenfarbe=Bar colour|Farbe des Balkens in dieser Spalte.|Colour of the bar in this column.
Balken hinter der ganzen Zeile=Bar behind the whole row|Der Balken läuft hinter allen Spalten der Zeile.|The bar runs behind all columns of the row.
Symbol wählen=Choose a symbol|Stern, Kreis, Totenkopf, Münze und andere Zeichen.|Star, circle, skull, coin and other signs.
Bild eines Gegenstands (Nummer) …=Picture of an item (number) …|Zeigt das Bild des Gegenstands mit dieser Nummer.|Shows the picture of the item with this number.
Bild einer Fähigkeit (Nummer) …=Picture of an ability (number) …|Zeigt das Bild der Fähigkeit mit dieser Nummer.|Shows the picture of the ability with this number.
Rundes Bild=Round picture|Schneidet das Bild kreisrund zu.|Cuts the picture to a circle.
Beginnt eingeklappt=Starts folded|Ein neu eingesetztes Element zeigt zuerst nur den eingeklappten Teil.|An element put down anew first shows only its folded part.
Diese Größe als Startgröße merken=Remember this size as the starting size|Wer dieses Element neu einsetzt oder importiert, bekommt es in der jetzigen Größe.|Whoever puts down or imports this element gets it in the present size.
Seite %d*=Page %d*|Springt zu dieser Seite des Workspace.|Goes to this page of the workspace.
Spalte %d*=Column %d*|Eine Spalte der Tabelle.|A column of the table.
Spalten bearbeiten|Spalten hinzufügen, umbenennen oder entfernen.|Add, rename or remove columns.
Tabelle %d*|Eine Tabelle auf dieser Fläche.|A table on this surface.
Zahl %d*|Eine Zahl auf dieser Fläche.|A number on this surface.
Standard|Die mitgelieferten Komponenten oder die übliche Einstellung.|The included components or the usual setting.
Einzelteile ausblenden, Anordnung behalten|Schließt die Rahmen um die Einzelteile. Alles bleibt, wo du es hingeschoben hast.|Closes the frames around the single parts. Everything stays where you moved it.
Alle Texte|Schriftgröße und Farbe für alle Texte dieses Elements auf einmal.|Font size and colour for all texts of this element at once.
Wieder zusammenfügen|Setzt Namen, Werte, Spaltenköpfe und Achsentexte zurück an ihren Platz im Diagramm oder in der Liste. Farben, Schriftgrößen und eigene Texte bleiben.|Puts names, values, headings and axis texts back to their place in the chart or list. Colours, font sizes and own texts stay.
Standardanordnung|Setzt alle Teile auf ihren ursprünglichen Platz.|Puts all parts back to their original place.
Text bearbeiten|Ändert den Text.|Changes the text.
Text bearbeiten (Doppelklick)|Ändert den Text. Ein Doppelklick auf das Teil geht schneller.|Changes the text. A double click on the part is quicker.
Verlauf wählen|Wähle, welcher Verlauf gezeigt wird.|Choose which course is shown.
Verschiedene|Zählt, wie viele unterschiedliche Werte vorkommen.|Counts how many different values occur.
Beim Hineinziehen …=When something is dropped …|Was sofort passiert, wenn du etwas in das Feld ziehst, zum Beispiel auf eine Liste setzen.|What happens at once when you drag something into the field, for example put it on a list.
Nummer oder Link eingeben …=Enter a number or link …|Füllt das Feld ohne Ziehen, etwa für Gegenstände, die du nicht dabei hast.|Fills the field without dragging, for example for items you do not carry.
Feld leeren=Empty the field|Nimmt den Gegenstand oder die Fähigkeit wieder heraus.|Takes the item or ability out again.
Feld zum Hineinziehen=Field to drag into|Zieh einen Gegenstand oder eine Fähigkeit hinein. Alles, was dieses Feld benutzt, richtet sich danach.|Drag an item or an ability into it. Everything that uses this field follows it.
Textzeile=Line of text|Zeigt die Auswahl als Text mit einem Kreuz zum Aufheben.|Shows the choice as text with a cross to clear it.
Wert wählen|Wähle, welche Zahl gezeigt wird.|Choose which number is shown.
Wert|Eine einzelne Zahl.|A single number.
Zähler wählen|Wähle, was gezählt wird.|Choose what is counted.
^|Potenz: der erste Wert hoch den zweiten.|Power: the first value to the power of the second.
aus|Ausgeschaltet.|Switched off.
gesamt|Ein Wert für den ganzen Zeitraum.|One value for the whole period.
je Anlass|Eine Zeile für jeden Anlass, etwa Beute, Händler oder Post.|One row for every cause, such as loot, merchant or mail.
je Gebiet|Eine Zeile für jedes Gebiet.|One row for every zone.
je Gegenstand|Eine Zeile für jeden Gegenstand.|One row for every item.
je Gegner|Eine Zeile für jede Gegnerart.|One row for every kind of enemy.
je Quest|Eine Zeile für jede Quest.|One row for every quest.
je Sitzung|Eine Zeile für jede Spielsitzung.|One row for every play session.
je Minute|Ein Wert für jede Minute der Uhrzeit.|One value for every minute of the time of day.
je Stunde|Ein Wert für jede Stunde des Tages.|One value for every hour of the day.
je Tag|Ein Wert für jeden Kalendertag.|One value for every calendar day.
je Woche|Ein Wert für jede Kalenderwoche, benannt nach dem Montag.|One value for every calendar week, named by its Monday.
je Monat|Ein Wert für jeden Monat.|One value for every month.
je Wochentag|Ein Wert für jeden Wochentag.|One value for every weekday.
je Uhrzeit|Ein Wert für jede Stunde des Tages, alle Tage zusammen.|One value for every hour of the day, all days together.
pro Stunde|Rechnet den Wert auf eine Stunde aktive Spielzeit um.|Converts the value to one hour of active play.
pro Kill|Teilt den Wert durch die Zahl deiner Kills.|Divides the value by the number of your kills.
jeden Eintrag|Eine Zeile für jeden einzelnen Eintrag.|One row for every single entry.
keine|Nichts davon.|None of these.
nur von Hand weiter|Die Stoppuhr läuft erst weiter, wenn du klickst.|The stopwatch only continues when you click.
weiter bei Aktivität|Die Stoppuhr läuft weiter, sobald du wieder etwas tust.|The stopwatch continues as soon as you do something.
weiter beim nächsten Kampf|Die Stoppuhr läuft mit dem nächsten Kampf weiter.|The stopwatch continues with the next fight.
wie Seite|Nimmt die Einstellung der ganzen Seite.|Uses the setting of the whole page.
wie die Komponente|Nimmt die Einstellung der Komponente.|Uses the setting of the component.
– (alle Einträge)|Ohne Aufteilung: ein Wert für alles.|Without a split: one value for everything.
– (alle zusammen)|Ohne Aufteilung: ein Wert für alles zusammen.|Without a split: one value for everything together.
–|Weniger.|Less.
+|Mehr oder hinzufügen.|More or add.
− more=− more|Klappt die zusätzlichen Einstellungen zu.|Folds the additional settings.
more=more|Zeigt weitere Einstellungen.|Shows more settings.
×|Entfernen oder schließen.|Remove or close.
x|Entfernen oder schließen.|Remove or close.
…|Weitere Möglichkeiten.|More options.
‹|Zurück.|Back.
›|Weiter.|Forward.
Kampflog*=Combat log*|Daten aus dem Kampflog des Spiels. Der Companion bereitet sie auf.|Data from the game's combat log. The Companion prepares it.
Einzelne Treffer und Ereignisse (Kampflog)=Single hits and events (combat log)|Jeder einzelne Treffer aus dem Kampflog. Der Companion bereitet die Daten auf.|Every single hit from the combat log. The Companion prepares the data.
Fähigkeitsschaden (Kampflog)=Ability damage (combat log)|Schaden je Fähigkeit aus dem Kampflog. Der Companion bereitet die Daten auf.|Damage per ability from the combat log. The Companion prepares the data.
Schaden und Heilung je Spieler (Kampflog)=Damage and healing by player (combat log)|Schaden und Heilung aller Beteiligten aus dem Kampflog. Der Companion bereitet die Daten auf.|Damage and healing of everyone involved from the combat log. The Companion prepares the data.
Tode laut Kampflog=Deaths from the combat log|Wer woran gestorben ist, laut Kampflog. Der Companion bereitet die Daten auf.|Who died of what, according to the combat log. The Companion prepares the data.
Schaden und Heilung=Damage and healing|Werte aus dem Kampflog. Braucht den Companion.|Values from the combat log. Needs the Companion.
Tode, Abwehr und Effekte=Deaths, avoidance and effects|Tode, ausgewichene Treffer und Effekte aus dem Kampflog. Braucht den Companion.|Deaths, avoided hits and effects from the combat log. Needs the Companion.
Gold und Beute=Gold and loot|Einnahmen, Ausgaben und was du erbeutet hast.|Income, expenses and what you looted.
Sammeln, Taschen und Bank=Gathering, bags and bank|Gesammeltes und was in Taschen und Bank liegt.|What you gathered and what is in bags and bank.
+ Aufgabe=+ Task|Fügt eine Zeile zum Abhaken hinzu.|Adds a line to tick off.
Beute und Handwerk=Loot and crafting|Erbeutete und selbst hergestellte Gegenstände.|Looted and crafted items.
Soziales und Chat=Social and chat|Gruppe, Gilde, Freunde und Chat.|Group, guild, friends and chat.
Spieler gegen Spieler=Player versus player|Schlachtfelder, Ehre und Duelle.|Battlegrounds, honor and duels.
Spieler und PvP=Players and PvP|Andere Spieler, Gruppe und Schlachtfelder.|Other players, group and battlegrounds.
Unterwegs=Travel|Gebiete, Wege und Zeit.|Zones, trails and time.
Sonstiges=Other|Alles, was in keine andere Gruppe passt.|Everything that fits no other group.
Zeit=Time|Felder rund um Datum und Uhrzeit.|Fields about date and time.
Wert und Menge=Value and amount|Felder mit Zahlen, die sich summieren lassen.|Fields with numbers that can be added up.
Abwesend, Nicht stören, Kanalhinweise=Away, do not disturb, channel notes|Automatische Hinweise im Chat.|Automatic notes in chat.
Emotes=Emotes|Emotes wie /winken.|Emotes such as /wave.
Flüstern (ein und aus)=Whispers (in and out)|Nachrichten an dich und von dir.|Messages to you and from you.
Kanal*=Channel*|Dieser Chatkanal. Ein Haken bedeutet: wird aufgezeichnet.|This chat channel. A tick means it is recorded.
Offiziere=Officers|Offizierschat deiner Gilde.|Officer chat of your guild.
Sagen=Say|Was in deiner Nähe gesagt wird.|What is said near you.
Schreien=Yell|Was in der Umgebung geschrien wird.|What is yelled around you.
Instanz=Instance|Chat deiner Instanzgruppe.|Chat of your instance group.
Schlachtfeld=Battleground|Chat deines Schlachtfelds.|Chat of your battleground.
Schlachtzug und Warnungen=Raid and warnings|Chat und Warnungen deines Schlachtzugs.|Chat and warnings of your raid.
]]
local static={de={exact={},prefix={}},en={exact={},prefix={}}}
L.unknownTipLabels={}
local function parse()
    if not TEXT then return end
    local keys={}
    for k,v in pairs(L.TEXT.de) do if type(v)=="string" then
        local p=L.plainLabel(v); keys[p]=keys[p] or {}; table.insert(keys[p],k)
        local full=v:match("^%s*(.-)%s*$"); if full~=p then keys[full]=keys[full] or {}; table.insert(keys[full],k) end
    end end
    -- names of the simple mode have no text key, but a pair of their own
    local pairsOf={}
    for _,list in ipairs(ns.WorkspaceSimple and {ns.WorkspaceSimple.PER,ns.WorkspaceSimple.VALUES} or {}) do
        for _,x in ipairs(list) do pairsOf[x.de]=x.en end
    end
    local function add(lang,label,tip)
        local s=static[lang]
        if label:sub(-1)=="*" or label:find("%d",1,true) then
            local open=label:sub(-1)=="*"
            local pattern=label:gsub("%*$","")
            pattern=pattern:gsub("%s+$","")
            pattern=pattern:gsub("%%d","\1"):gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]","%%%0"):gsub("\1","%%d+")
            s.prefix[#s.prefix+1]={"^"..pattern..(open and "" or "$"),tip,#label}
        else s.exact[label]=tip end
    end
    for line in TEXT:gmatch("[^\n]+") do
        local label,de,en=line:match("^(.-)|([^|]+)|([^|]+)$")
        label=label:gsub("{and}","\38")
        local german,english=label:match("^(.-[^=])=([^=].*)$")
        german=german or label
        add("de",german,de)
        english=english or pairsOf[german]
        if not english and german:sub(-1)=="*" then
            local stem=german:gsub("%*$",""):gsub("%s*%%d$","")
            for label,ks in pairs(keys) do
                local e=label:sub(1,#stem)==stem and L.TEXT.en[ks[1]]
                e=type(e)=="string" and L.plainLabel(e:match("^[^:%%]*"))
                if e and e~="" then english=e.."*"; break end
            end
        end
        if english then add("en",english,en)
        else
            local found=keys[german] or keys[(german:gsub("%*$",""))]
            for _,k in ipairs(found or {}) do
                local e=L.TEXT.en[k]
                if type(e)=="string" then add("en",german:sub(-1)=="*" and L.plainLabel(e).."*" or L.plainLabel(e)=="" and e or L.plainLabel(e),en) end
            end
            if not found then
                -- signs and numbers read the same in both languages
                if not german:find("%a%a") then add("en",german,en) else L.unknownTipLabels[#L.unknownTipLabels+1]=german end
            end
        end
    end
    for _,s in pairs(static) do table.sort(s.prefix,function(a,b) return a[3]>b[3] end) end
    TEXT=nil
end

-- Names the player sees as data: category, data type, source, field, ready-made block.
local index
local function names(lang)
    local P=ns.WorkspaceProvider
    local revision=P and P.rawFieldRevision
    if index and index.lang==lang and index.revision==revision then return index end
    index={lang=lang,revision=revision}
    local i=lang=="en" and 2 or 1
    local function put(label,tip)
        if type(label)=="string" and type(tip)=="string" and tip~="" then
            label=L.plainLabel(label)
            index[label]=index[label] or tip
        end
    end
    local S=ns.WorkspaceSimple
    for _,list in ipairs(S and {S.VALUES,S.PER} or {}) do
        for _,x in ipairs(list) do local ok,tip=pcall(S.tip,x.id,lang); put(x[lang],ok and tip or nil) end
    end
    if P then
        local ids={}
        for id in pairs(P.sources) do ids[#ids+1]=id end
        table.sort(ids)
        for _,id in ipairs(ids) do local src=P.sources[id]; if not src.generic then put(src.label and src.label[i],P.sourceTip(id,lang)) end end
    end
    local C=ns.Catalog
    if C then
        for _,id in ipairs(C.order) do local c=C.categories[id]; put(c[lang],c[i==2 and "descEn" or "descDe"]) end
        for _,t in pairs(C.types) do put(t[lang],t[i==2 and "descEn" or "descDe"]) end
    end
    local Spec=ns.WorkspaceSpec
    for _,list in ipairs(Spec and P and {Spec.BUILTIN,Spec.PREMADE} or {}) do
        for _,d in ipairs(list) do
            local source=Spec.sourceOf(d)
            put(Spec.titleOf(d,nil,lang),d.descriptions and d.descriptions[lang] or source and P.sourceTip(source,lang))
        end
    end
    if P and ns.WorkspaceFieldHelp then
        for field,label in pairs(P.FIELD_LABELS or {}) do put(label[i],ns.WorkspaceFieldHelp.field("",field,lang)) end
    end
    return index
end
L.resolveTip=function(label,lang,raw)
    parse()
    local s=static[lang] or static.en
    local tip=s.exact[raw] or s.exact[label]
    if tip then return tip end
    if raw:find("^×%s") or raw:find("%s×$") then
        return lang=="de" and "Dieser Filter ist aktiv. Klick entfernt ihn." or "This filter is active. Click to remove it."
    end
    tip=names(lang)[label]
    if tip then return tip end
    if label:find(" = ",1,true) or label:find(" einer von / one of ",1,true) then
        return lang=="de" and "Dieser Filter bestimmt, was mitzählt. Klick ändert ihn." or "This filter decides what counts. Click to change it."
    end
    for _,p in ipairs(s.prefix) do if label:find(p[1]) or raw:find(p[1]) then return p[2] end end
end
