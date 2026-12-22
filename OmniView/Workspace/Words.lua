-- OmniView - (c) 2026 GreenTOASTY - MIT License
-- R4-221 (owner 20.12.2026: "alle daten sollen aufbereitet sein, rohform ist kacke"): the client names its values
-- "maxSkillLevel" or "isLocalPlayer". This file turns any such name into words of the player's language, so that a
-- field, a question to the game and a fixed choice of the client read like everything else in OmniView.
-- N: things ("level=Stufe"), A: qualities, put in brackets behind the thing ("current=aktuell" -> "Stufe (aktuell)"),
-- V: what can be done ("Kann verkaufen"). "-" inside a German word stands for a space. Words that are missing keep the
-- client's word; tests/meaning.lua counts them.
local _,ns=...
local M={}
ns.WorkspaceWords=M

local N=[[
pois=Kartenpunkte gx=Grafik sp=Zaubermacht de=Entzaubern sdhd=SD/HD wow=WoW w=Breite
ai=KI debug=Fehlersuche dpi=Pixeldichte led=LED hex=Hexwert recasts=erneute-Wirkvorgänge rgbb=Blauanteil rgbg=Grünanteil rgbr=Rotanteil seq=Journalnummer what=was who=wer
info=Angaben item=Gegenstand items=Gegenstände quest=Quest quests=Quests spell=Zauber spells=Zauber type=Art types=Arten name=Name names=Namen
data=Daten widget=Anzeige widgets=Anzeigen unit=Einheit level=Stufe levels=Stufen slot=Platz slots=Plätze map=Karte maps=Karten guild=Gilde player=Spieler
players=Spieler faction=Fraktion factions=Fraktionen display=Darstellung text=Text pet=Begleiter pets=Begleiter reward=Belohnung rewards=Belohnungen time=Zeit
bar=Leiste bars=Leisten skill=Fertigkeit skills=Fertigkeiten index=Stelle indices=Stellen currency=Währung currencies=Währungen set=Set sets=Sets event=Ereignis events=Ereignisse
icon=Symbol icons=Symbole line=Linie lines=Zeilen source=Quelle sources=Quellen recipe=Rezept recipes=Rezepte power=Kraft powers=Kräfte id=Nummer ids=Nummern
spec=Spezialisierung specs=Spezialisierungen ui=Oberfläche lfg=Gruppensuche group=Gruppe groups=Gruppen texture=Bild textures=Bilder action=Aktion actions=Aktionen
category=Kategorie categories=Kategorien link=Link links=Links pvp=PvP bank=Bank color=Farbe colors=Farben class=Klasse classes=Klassen search=Suche state=Zustand states=Zustände
achievement=Erfolg achievements=Erfolge talent=Talent talents=Talente dungeon=Dungeon dungeons=Dungeons log=Protokoll scenario=Szenario scenarios=Szenarien
artifact=Artefakt artifacts=Artefakte loot=Beute mode=Modus modes=Modi result=Ergebnis results=Ergebnisse activity=Aktivität activities=Aktivitäten book=Buch entry=Eintrag
entries=Einträge inventory=Inventar count=Anzahl counts=Anzahlen scene=Szene use=Nutzung uses=Nutzungen account=Account bonus=Bonus choice=Auswahl choices=Auswahlen
difficulty=Schwierigkeit model=Modell models=Modelle description=Beschreibung cost=Kosten costs=Kosten leader=Anführer leaders=Anführer node=Punkt nodes=Punkte title=Titel titles=Titel
appearance=Aussehen appearances=Aussehen tracking=Verfolgung party=Gruppe parties=Gruppen amount=Menge profession=Beruf professions=Berufe prof=Beruf size=Größe sizes=Größen tree=Baum
key=Schlüssel keys=Schlüssel override=Ersatz overrides=Ersatz game=Spiel games=Spiele list=Liste money=Geld quality=Qualität qualities=Qualitäten war=Krieg instance=Instanz instances=Instanzen
kit=Satz raid=Schlachtzug tab=Reiter tabs=Reiter tooltip=Tooltip tip=Hinweis camera=Kamera creature=Kreatur creatures=Kreaturen points=Punkte point=Punkt criteria=Kriterien criterion=Kriterium
match=Spiel matches=Spiele role=Rolle roles=Rollen arena=Arena arenas=Arenen battleground=Schlachtfeld battlegrounds=Schlachtfelder bg=Schlachtfeld combat=Kampf filter=Filter filters=Filter
guid=Kennung quantity=Stückzahl qty=Stückzahl rank=Rang ranks=Ränge season=Saison world=Welt container=Behälter outfit=Outfit outfits=Outfits progress=Fortschritt race=Volk races=Völker
toast=Einblendung base=Basis mount=Reittier mounts=Reittiere visualization=Darstellung brawl=Schlägerei channel=Kanal channels=Kanäle month=Monat months=Monate order=Reihenfolge orders=Aufträge
start=Beginn starts=Beginn art=Grafik attack=Angriff auction=Auktion auctions=Auktionen bid=Gebot bids=Gebote bidder=Bieter header=Überschrift invite=Einladung invites=Einladungen
options=Optionen option=Option button=Knopf buttons=Knöpfe encounter=Bosskampf encounters=Bosskämpfe expansion=Erweiterung expansions=Erweiterungen target=Ziel targets=Ziele tier=Stufe tiers=Stufen
value=Wert values=Werte zone=Gebiet chat=Chat date=Datum dye=Farbstoff equipment=Ausrüstung string=Text strings=Texte actor=Figur actors=Figuren aura=Aura auras=Auren battlefield=Schlachtfeld battlefields=Schlachtfelder
duration=Dauer specialization=Spezialisierung specializations=Spezialisierungen upgrade=Aufwertung upgrades=Aufwertungen area=Bereich character=Charakter char=Charakter stat=Wert stats=Werte step=Schritt steps=Schritte
trainer=Lehrer vehicle=Fahrzeug vehicles=Fahrzeuge background=Hintergrund rating=Wertung reputation=Ruf reputations=Ruf rep=Ruf x=X y=Y z=Z file=Datei files=Dateien queue=Warteschlange queues=Warteschlangen status=Status
theme=Design cast=Zauber casting=Zaubern config=Einstellung configuration=Einstellung merchant=Händler vendor=Händler poi=Kartenpunkt score=Punktzahl scores=Punktzahlen session=Sitzung sessions=Sitzungen transmog=Transmogrifikation
transmogs=Transmogrifikationen honor=Ehre news=Neuigkeiten reagent=Reagenz reagents=Reagenzien cond=Bedingung condition=Bedingung details=Einzelheiten detail=Einzelheit health=Gesundheit members=Mitglieder member=Mitglied modifier=Zusatz modifiers=Zusätze
attributes=Werte attribute=Wert build=Zusammenstellung change=Änderung changes=Änderungen cursor=Mauszeiger damage=Schaden error=Fehler lock=Sperre offset=Versatz position=Position positions=Positionen pos=Position reason=Grund
socket=Sockel sockets=Sockel trade=Handel ability=Fähigkeit abilities=Fähigkeiten abil=Fähigkeit day=Tag days=Tage portrait=Porträt service=Dienst services=Dienste shuffle=Wechsel sound=Ton system=System xp=Erfahrung
battle=Schlacht buyback=Rückkauf control=Kontrolle controls=Steuerung experience=Erfahrung form=Gestalt forms=Gestalten glyph=Glyphe height=Höhe range=Reichweite server=Server training=Training trait=Merkmal visual=Effekt
weapon=Waffe atlas=Bild atlases=Bilder flags=Kennzeichen flag=Kennzeichen keystone=Schlüsselstein limit=Grenze limits=Grenzen macro=Makro macros=Makros owner=Besitzer percent=Prozent percentage=Prozent pct=Prozent pin=Markierung pins=Markierungen
realm=Realm regen=Regeneration rounds=Runden script=Skript scripts=Skripte speed=Tempo timer=Zeitgeber timers=Zeitgeber waypoint=Wegpunkt challenge=Herausforderung challenges=Herausforderungen chance=Chance collection=Sammlung
enchant=Verzauberung enchants=Verzauberungen enchantment=Verzauberung enchanting=Verzauberkunst inbox=Posteingang ms=Millisekunden seconds=Sekunden sec=Sekunden stack=Stapel stacks=Stapel style=Stil user=Benutzer winner=Gewinner year=Jahr
completion=Abschluss end=Ende entrance=Eingang entrances=Eingänge expiration=Ablauf family=Familie healer=Heiler healers=Heiler mail=Post reaction=Gesinnung schematic=Bauplan screen=Bildschirm tank=Tank tanks=Tanks view=Ansicht
anchor=Anker child=Unterpunkt children=Unterpunkte companion=Begleiter confirmation=Bestätigung customer=Kunde delve=Tiefe delves=Tiefen deserter=Deserteur effect=Wirkung effects=Wirkungen font=Schrift fonts=Schriften frame=Fenster frames=Fenster
layout=Anordnung layouts=Anordnungen locale=Sprache location=Ort locations=Orte loc=Ort npc=NPC output=Ergebnis pack=Paket price=Preis roll=Wurf selection=Auswahl shapeshift=Gestaltwandel taxi=Flugmeister
threshold=Schwelle totem=Totem update=Aktualisierung warning=Warnung warnings=Warnungen weekday=Wochentag applicant=Bewerber application=Bewerbung applications=Bewerbungen definition=Festlegung gossip=Gespräch ground=Boden grounds=Gelände hour=Stunde
hyperlink=Link lfd=Dungeonsuche offhand=Nebenhand parent=Oberpunkt penalty=Abzug relic=Relikt relics=Relikte self=Selbst tabard=Wappenrock tag=Kürzel tutorial=Einführung tutorials=Einführungen
anim=Animation animation=Animation animations=Animationen bag=Tasche bags=Taschen border=Rand bounty=Kopfgeld bounties=Kopfgelder buff=Stärkungszauber buffs=Stärkungszauber charge=Aufladung charges=Aufladungen client=Spielprogramm comparison=Vergleich
crafting=Herstellung craft=Herstellung emblem=Wappen engraving=Runengravur extra=Zusatz feature=Funktion features=Funktionen filename=Name flyout=Aufklappmenü flyouts=Aufklappmenüs fog=Nebel gamepad=Gamepad minute=Minute mod=Zusatz
playstyle=Spielstil rbg=Schlachtfeld storage=Lager token=Kennung tokens=Marken vote=Abstimmung votes=Stimmen width=Breite window=Fenster windows=Fenster battlemaster=Kampfmeister blitz=Blitz campaign=Kampagne campaigns=Kampagnen
debuff=Schwächungszauber discount=Rabatt expertise=Waffenkunde forge=Schmiede hand=Hand holiday=Feiertag infos=Angaben interaction=Interaktion message=Nachricht messages=Nachrichten objective=Ziel objectives=Ziele petition=Petition
purchase=Kauf purchases=Käufe requirements=Voraussetzungen requirement=Voraussetzung req=Voraussetzung prereqs=Voraussetzungen rune=Rune runes=Runen runeforge=Runenschmiede runeforging=Runenschmieden seat=Sitz seats=Sitze summon=Beschwörung task=Aufgabe tasks=Aufgaben team=Team teams=Teams
archaeology=Archäologie bind=Bindung binding=Tastenbelegung buyout=Sofortkauf center=Mitte command=Befehl commands=Befehle crafter=Hersteller crit=Kritisch critical=Kritisch device=Gerät dps=Schadensklasse finder=Suche gear=Ausrüstung gem=Edelstein gems=Edelsteine giver=Geber hit=Treffer
lockout=Instanzsperre logo=Logo note=Notiz notes=Notizen number=Nummer numbers=Nummern object=Objekt objects=Objekte officer=Offizier preview=Vorschau priority=Rangfolge release=Veröffentlichung repair=Reparatur restrictions=Einschränkungen restriction=Einschränkung rotation=Drehung scale=Maßstab
table=Tabelle toggle=Schalter toggles=Schalter version=Fassung watermark=Höchststand win=Sieg wins=Siege affix=Affix affixes=Affixe alert=Hinweis alerts=Hinweise alt=Nebencharakter cinematic=Filmsequenz cinematics=Filmsequenzen console=Konsole content=Inhalt contents=Inhalte cpu=Prozessor
glue=Anmeldebildschirm haste=Tempo language=Sprache languages=Sprachen layer=Ebene layers=Ebenen loss=Verlust loyalty=Treue mana=Mana mastery=Meisterschaft proposal=Vorschlag record=Rekord reset=Zurücksetzung response=Antwort responses=Antworten run=Lauf second=Sekunde
settings=Einstellungen setting=Einstellung skirmish=Geplänkel story=Geschichte transfer=Übertragung watch=Beobachtung watches=Beobachtungen armor=Rüstung backpack=Rucksack bucket=Gruppe buckets=Gruppen calendar=Kalender classification=Einstufung cod=Nachnahme context=Zusammenhang cooldown=Abklingzeit
coords=Koordinaten death=Tod deaths=Tode drops=Beute drop=Beute favorites=Favoriten flash=Blinken follower=Anhänger friend=Freund friends=Freunde hero=Held highlight=Hervorhebung highlights=Hervorhebungen history=Verlauf illusion=Illusion illusions=Illusionen leaver=Abbrecher leavers=Abbrecher lfr=Schlachtzugsuche
look=Aussehen marker=Markierung metric=Messwert minimap=Minikarte moderator=Moderator recap=Zusammenfassung recraft=Neuherstellung resistance=Widerstand resistances=Widerstände shortage=Mangel standing=Ansehen test=Test threat=Bedrohung threats=Bedrohungen throttle=Drosselung tradeskill=Beruf usage=Nutzung voice=Sprachchat withdraw=Entnahme withdrawals=Entnahmen
ally=Verbündeter allies=Verbündete alliance=Allianz horde=Horde anima=Anima assistant=Assistent banner=Banner banners=Banner blob=Fläche boss=Boss bosses=Bosse comment=Kommentar commentator=Kommentator commodity=Massenware corpse=Leiche creation=Erstellung dependencies=Abhängigkeiten deps=Abhängigkeiten durability=Haltbarkeit
element=Element elements=Elemente field=Feld glow=Leuchten graveyard=Friedhof graveyards=Friedhöfe cemetery=Friedhof increment=Erhöhung interface=Schnittstelle invasion=Invasion invasions=Invasionen journal=Nachschlagewerk junk=Plunder kills=Siege killing=Siege mask=Maske mentor=Mentor method=Verfahren methods=Verfahren mmr=Spielstärke mouse=Maus
movie=Film notch=Aussparung origin=Ursprung os=Betriebssystem pop=Zählung prompt=Abfrage prompts=Abfragen purse=Geldbeutel rarity=Seltenheit reminder=Erinnerung reminders=Erinnerungen resource=Ressource resources=Ressourcen scaling=Anpassung secrecy=Schutz section=Abschnitt sex=Geschlecht gender=Geschlecht species=Tierart stagger=Staffelung
subgroup=Untergruppe subtext=Zusatztext subtitle=Untertitel suffix=Zusatz prefixes=Vorsilben toy=Spielzeug track=Weg transactions=Vorgänge transaction=Vorgang var=Variable vars=Variablen week=Woche weeks=Wochen weight=Gewicht zoom=Vergrößerung addon=Add-on ap=Angriffskraft body=Körper bracket=Wertungsgruppe column=Spalte columns=Spalten
combo=Kombination consumable=Verbrauchsgut contribution=Beitrag corruption=Verderbnis counter=Zähler credits=Abspann datacenter=Rechenzentrum degrees=Grad angle=Winkel delta=Unterschied direction=Richtung distance=Entfernung dodge=Ausweichen empower=Ermächtigung failure=Fehler flight=Flug food=Futter
friendship=Freundschaft gain=Zuwachs happiness=Zufriedenheit healing=Heilung help=Hilfe hk=Ehrensiege indicator=Anzeige indicators=Anzeigen insets=Ränder inset=Rand invoice=Rechnung label=Beschriftung lair=Unterschlupf locality=Region region=Region lockdown=Sperre mirror=Spiegel opponent=Gegner opponents=Gegner enemy=Gegner parry=Parieren ping=Kartensignal
pings=Kartensignale pitch=Neigung pose=Haltung product=Produkt rate=Rate reduction=Verringerung refund=Erstattung refunds=Erstattungen research=Forschung respec=Umlernen rgb=Farbe row=Zeile rule=Regel rules=Regeln ruleset=Regelwerk sender=Absender senders=Absender sequence=Abfolge shield=Schild shortcut=Kurzwahl shortcuts=Kurzwahlen
site=Fundstätte sites=Fundstätten spark=Funke spirit=Willenskraft stationery=Briefpapier suggestion=Vorschlag suggestions=Vorschläge teleport=Teleport tint=Tönung variant=Variante victory=Sieg vignette=Vignette vignettes=Vignetten yaw=Drehung answer=Antwort array=Liste asset=Datei assignment=Zuordnung axis=Achse azerite=Azerit
block=Block board=Brett boards=Bretter boost=Aufwertung bottom=Unterseite top=Oberseite breakpoints=Stufen burst=Stoß calling=Aufruf cap=Obergrenze charter=Satzung cheats=Schummeln city=Stadt club=Community community=Community communities=Communitys collision=Zusammenstoß consortium=Konsortium controller=Steuergerät crowd=Menge cycle=Runde
decor=Einrichtung defeat=Niederlage delay=Verzögerung demand=Nachfrage deposit=Anzahlung depth=Tiefe dropdown=Auswahlliste edge=Rand eta=Restzeit exhaustion=Erschöpfung exit=Ausgang factor=Faktor fallback=Ersatz fishing=Angeln flavor=Beitext floor=Stockwerk focus=Fokus format=Format frequency=Häufigkeit garden=Garten gathering=Sammeln ghost=Geist
gold=Gold greed=Gier need=Bedarf greeting=Begrüßung handler=Verarbeitung hearth=Ruhestein hearthstone=Ruhestein heirloom=Erbstück hunter=Jäger identity=Identität ignore=Ignorieren ignores=Ignorierte image=Bild images=Bilder input=Eingabe interrupt=Unterbrechung interrupts=Unterbrechungen dispels=Bannungen absorbs=Absorptionen ip=Gegenstandsstufe island=Insel islands=Inseln isles=Inseln keyring=Schlüsselbund
listing=Angebot loadout=Zusammenstellung mainhand=Haupthand material=Material maw=Schlund medals=Medaillen mob=Kreatur monitoring=Überwachung motd=Tagesnachricht movement=Bewegung motion=Bewegung nameplate=Namensplakette nameplates=Namensplaketten plate=Plakette plates=Plaketten net=Netz newcomer=Neuling npe=Neulingsbereich offer=Angebot offers=Angebote
opacity=Deckkraft operation=Vorgang originator=Urheber pad=Gamepad padding=Abstand page=Seite panel=Bereich patch=Patch penetration=Durchschlag period=Zeitraum perks=Vorteile perk=Vorteil playlist=Spielliste preset=Vorgabe prey=Beute project=Projekt protocol=Protokoll pulse=Takt push=Übergabe question=Frage quote=Kostenvoranschlag ranking=Rangliste
relationship=Beziehung renown=Ruhm rerolls=Neuwürfe resurrection=Wiederbelebung resurrections=Wiederbelebungen res=Wiederbelebung retention=Aufbewahrung roster=Liste routes=Strecken scan=Suchlauf scroll=Bildlauf security=Sicherheit shard=Splitter sickness=Krankheit sign=Zeichen signature=Unterschrift signatures=Unterschriften situation=Lage situations=Lagen skin=Haut
stage=Abschnitt stages=Abschnitte stance=Haltung statistic=Statistik statistics=Statistiken store=Shop strata=Ebene subclass=Unterklasse subtype=Unterart success=Erfolg summary=Übersicht summoner=Beschwörer supplies=Vorräte swap=Tausch swaps=Tausche swatch=Farbfeld switch=Schalter templates=Vorlagen tile=Kachel tower=Turm tracker=Verfolger
turn=Zug uniqueness=Einmaligkeit url=Adresse variation=Abwandlung visibility=Sichtbarkeit abbreviation=Abkürzung access=Zugang adapter=Grafikkarte adapters=Grafikkarten addition=Zugabe age=Alter aggressiveness=Angriffslust aid=Hilfe alignment=Ausrichtung align=Ausrichtung ambiance=Stimmung ammo=Munition arrow=Pfeil attachment=Anhang attempt=Versuch availability=Verfügbarkeit
award=Auszeichnung awards=Auszeichnungen backdrop=Hintergrund badge=Abzeichen bandwidth=Bandbreite benchmark=Messlauf blows=Todesstöße bounds=Grenzen box=Kasten bullet=Aufzählung bundle=Paket candidate=Kandidat checkmark=Haken chest=Brust claim=Anspruch coefficient=Beiwert coin=Münze collector=Sammler collectors=Sammler commission=Provision consignment=Einlieferung consolidate=Zusammenfassung
continent=Kontinent continuation=Fortsetzung conversion=Umwandlung convergence=Zusammenlauf cooking=Kochkunst covenant=Pakt creator=Ersteller curio=Kuriosum cut=Anteil dampening=Dämpfung danger=Gefahr defaults=Vorgaben defense=Verteidigung demon=Dämon density=Dichte dimensions=Maße diversion=Ablenkung dueler=Duellant dummy=Platzhalter edits=Bearbeitungen endgame=Endspiel
favor=Gunst filling=Füllung function=Funktion gate=Tor glide=Gleiten handlers=Verarbeitungen hash=Prüfwert head=Kopf hides=Verstecke hover=Überfahren hp=Gesundheit hubs=Knoten human=Mensch hunt=Jagd identifier=Kennung instruction=Anweisung intensity=Stärke invitee=Eingeladener lead=Führung leaderboard=Rangliste len=Länge length=Länge lieutenant=Leutnant lifesteal=Lebensraub lighting=Licht
locales=Sprachen looter=Plünderer mates=Mitspieler matchmaking=Spielersuche maximum=Höchstwert minimum=Mindestwert memory=Speicher messaging=Nachrichten metadata=Zusatzangaben meter=Messer microphone=Mikrofon minion=Diener moment=Augenblick multiplier=Faktor music=Musik nav=Navigation occupant=Insasse offerer=Anbieter others=Andere outcome=Ausgang outline=Umriss overkill=Überschuss
params=Angaben parameters=Angaben passenger=Mitfahrer path=Weg permissions=Rechte phase=Phase pixels=Bildpunkte platform=Plattform practice=Übung preference=Vorliebe profile=Profil query=Anfrage quiver=Köcher radio=Auswahl radius=Umkreis rect=Rechteck redundancy=Reserve reply=Antwort resilience=Abhärtung rest=Erholung root=Wurzel sale=Verkauf salvage=Verwertung sanctuary=Zuflucht
school=Schule seal=Siegel separate=Trennung sheath=Scheide shutdown=Abschaltung sibling=Nachbar sig=Signatur sort=Sortierung spacer=Abstand spacing=Abstand speaker=Lautsprecher stamina=Ausdauer stick=Stick strangers=Fremde streaming=Nachladen sturdiness=Stabilität subject=Betreff surname=Nachname swim=Schwimmen ticks=Takte timeline=Zeitleiste timewalker=Zeitwanderer
tournament=Turnier transition=Übergang translation=Übersetzung travelers=Reisende treasure=Schatz treasures=Schätze trigger=Auslöser underlay=Unterlage vec=Richtung versatility=Vielseitigkeit warband=Kriegsmeute warboard=Kriegsbrett water=Wasser weather=Wetter fov=Sichtfeld gm=Spielleiter overlay=Überlagerung physical=Körperlich backfill=Auffüllung lifetime=Lebenszeit
max=Höchstwert h=Höhe l=Länge fg=Vordergrund inv=Inventar r=R g=G b=B a=A d=D x=X e=E k=K garr=Garnison ants=Laufrahmen marching=Laufrahmen rf=Schlachtzugssuche lua=Lua needs=Bedarf rolesets=Rollensätze jailers=Kerkermeister src=Quelle promo=Aktion pde=Drachenessenz rec=Empfehlung dst=Ziel dragon=Drachen hook=Haken mainline=Hauptversion connection=Verbindung circle=Kreis api=Schnittstelle addons=Addons sheathe=Halterung ups=Aufstiege logging=Aufzeichnung customization=Anpassung db=Datenbank filtering=Filterung superceding=Ablösung square=Quadrat lerp=Übergang micro=Kleinmenü
me=Ich sd=Standardauflösung locklist=Sperrliste num=Anzahl scoreboard=Punktetafel document=Dokument blend=Mischung splash=Startbild serialization=Speicherform ima=Aufruf mine=Meines gliding=Gleiten navbar=Navigationsleiste cascade=Kaskade lvl=Stufe checks=Prüfungen higlight=Hervorhebung linux=Linux vas=Zusatzdienst mac=Mac cleanup=Aufräumen cart=Warenkorb posting=Einstellen removal=Entfernung handheld=Handgerät rpe=Wiedereinstieg swing=Schlag digsites=Grabungsstätten digs=Grabungen barber=Friseur barbers=Friseure binder=Bindung conduit=Medium camelot=Forever stun=Betäubung stablemaster=Stallmeister postmatch=Nachbereitung prematch=Vorbereitung sanctum=Sanktum cvar=Spieleinstellung knockback=Rückstoß lairs=Unterschlüpfe runecarver=Runenschnitzer
ao=Umgebungsverdeckung rpc=Fernaufruf cinemascope=Breitbild taunt=Spott wrath=Zorn zeroes=Nullen hud=Hud ev=Ereignis signup=Anmeldung warglaives=Kriegsgleven guids=Kennungen diamond=Diamant transmogrifier=Transmogrifizierer np=Plakette foci=Fokusse softlock=Zielhilfe architect=Architekt shards=Splitter ilvl=Gegenstandsstufe mkb=Maus-und-Tastatur chr=Figur overlays=Überlagerungen commerce=Handel pbr=Material flightpoint=Flugpunkt weaponoffhand=Nebenhandwaffe weaponmainhand=Haupthandwaffe hweapon=Waffe dk=Todesritter nmae=Name cornerstone=Grundstein pathing=Wegfindung phasing=Phasen minigame=Minispiel battlepet=Kampfhaustier val=Wert characterbanktab=Bankfach accountbanktab=Accountfach enlistment=Anwerbung
demonic=Dämonisch pvppoi=Pvp-Ort adamant=Adamant profanity=Schimpfwort mcr=Meldung cataclysm=Cataclysm wrapper=Hülle mists=Mists pvpui=Pvp-Fenster digit=Stelle orphan=Waise posx=X posy=Y pedestal=Sockel embers=Glut transmoglink=Transmoglink support=Unterstützung crusade=Burning-Crusade apppearances=Aussehen alpha=Deckkraft soulbinds=Seelenbande soulbind=Seelenband standby=Bereitschaft vo=Sprachausgabe vender=Händler masterlooter=Plündermeister freeforall=Jeder-gegen-jeden needbeforegreed=Bedarf-vor-Gier roundrobin=Reihum evict=Räumung tabardvendor=Wappenrock untrainer=Verlerner hwt=Transparenz sdk=Programm ml=Plündermeister ossuary=Gebeinhaus cosmic=Kosmisch lounging=Entspannung
timeleft=Restzeit reqitem=Pflichtgegenstand arenarating=Arenawertung countdown=Countdown sub=Unterbereich fill=Füllung blueprint=Bauplan fixture=Einrichtungsstück fixtures=Einrichtungsstücke hundred=hundert pages=Seiten ticket=Ticket tickets=Tickets stream=Datenstrom paragon=Paragon carrier=Träger mismatch=Unstimmigkeit plunderstorm=Beutesturm chromie=Chromie force=Kraft placement=Platzierung garrison=Garnison shift=Umschalttaste banker=Bankier requests=Anfragen request=Anfrage orb=Kugel orbs=Kugeln trial=Probe
proxy=Vertreter questline=Questreihe port=Anschluss capstone=Schlussstein starter=Beginn discord=Discord mouseover=Überfahren roof=Dach destination=Ziel chamber=Kammer chambers=Kammern fanfare=Hinweis dragonriding=Drachenreiten verb=Verb shop=Shop auctioneer=Auktionator utterance=Äußerung budget=Budget light=Licht engine=Grafik sync=Abgleich assassin=Attentäter runner=Läufer own=Besitz card=Karte door=Tür program=Programm adventure=Abenteuer fun=Spaß veteran=Veteran callstack=Aufrufliste
bubbles=Sprechblasen timerunning=Zeitläufer reservation=Reservierung talk=Gespräch blips=Punkte void=Leere whisper=Flüstern mailbox=Briefkasten fracture=Bruch accounts=Accounts snow=Schnee rain=Regen sandstorm=Sandsturm zero=Null miscellaneous=Verschiedenes slayer=Bezwinger export=Export potency=Wirkung guide=Ratgeber avoidance=Vermeidung branches=Zweige alchemy=Alchemie violation=Verstoß leatherworking=Lederverarbeitung partner=Partner catacombs=Katakomben
bookmark=Lesezeichen legion=Legion curse=Fluch inscription=Inschriftenkunde viewer=Betrachter front=Vorderseite authenticator=Authenticator import=Import district=Bezirk letterbox=Briefkasten possession=Übernahme disease=Krankheit poison=Gift rooms=Räume logout=Abmeldung manager=Verwaltung verification=Prüfung fist=Faustwaffe market=Markt graphics=Grafik mining=Bergbau vanilla=Classic jewelcrafting=Juwelierskunst sells=Verkäufe orbit=Umlauf plots=Grundstücke soul=Seele corridors=Gänge
shipment=Lieferung core=Kern utility=Nutzen trophy=Trophäe stranger=Fremder products=Produkte registrar=Standesamt description=Beschreibung desc=Beschreibung herbalism=Kräuterkunde tool=Werkzeug bleed=Blutung endurance=Ausdauer meeting=Treffen consumables=Verbrauchsgüter recovery=Erholung tailoring=Schneiderei engineering=Ingenieurskunst blacksmithing=Schmiedekunst skinning=Kürschnerei enchantments=Verzauberungen grave=Grab machine=Maschine bulletin=Aushang magic=Magie behavior=Verhalten plunder=Plünderung
code=Code halls=Hallen hall=Halle capacity=Fassungsvermögen mission=Auftrag capacityleft=Platz allocation=Zuteilung funds=Mittel login=Anmeldung proficiency=Übung reports=Berichte racing=Rennen characters=Charaktere recruitment=Anwerbung component=Teil balance=Guthaben pain=Schmerz innkeeper=Gastwirt database=Datenbank chimney=Schornstein home=Zuhause privileges=Rechte clubs=Communitys goods=Waren assault=Angriff side=Seite argument=Argument screenshot=Bildschirmfoto vaults=Gewölbe
building=Gebäude guardian=Wächter ownership=Besitz placeholder=Platzhalter duo=Duo trio=Trio mic=Mikrofon invitations=Einladungen digits=Stellen tradeskills=Berufe blood=Blut menu=Menü part=Teil scheduler=Planer heart=Herz finesse=Geschick trading=Handel package=Paket rider=Reiter emote=Emote sharding=Aufteilung expectations=Erwartungen pages=Seiten yards=Yards round=Runde overlap=Überschneidung tamers=Zähmer bans=Sperren grid=Raster texts=Texte
house=Haus housing=Wohnen neighborhood=Nachbarschaft plot=Grundstück room=Raum photo=Foto upload=Hochladen party=Gruppe warlock=Hexenmeister warrior=Krieger paladin=Paladin rogue=Schurke priest=Priester shaman=Schamane mage=Magier monk=Mönch druid=Druide evoker=Rufer hearts=Herzen rage=Wut energy=Energie fury=Furor runic=Runenmacht insanity=Wahnsinn maelstrom=Mahlstrom chi=Chi essence=Essenz holy=Heilig
fire=Feuer frost=Frost nature=Natur shadow=Schatten arcane=Arkan neck=Hals shoulder=Schulter shoulders=Schultern waist=Taille legs=Beine feet=Füße wrist=Handgelenk wrists=Handgelenke hands=Hände finger=Finger trinket=Schmuck trinkets=Schmuck back=Rücken cloak=Umhang shirt=Hemd robe=Robe bow=Bogen gun=Schusswaffe staff=Stab sword=Schwert axe=Axt mace=Streitkolben dagger=Dolch wand=Zauberstab polearm=Stangenwaffe thrown=Wurfwaffe crossbow=Armbrust
left=Links right=Rechts north=Norden south=Süden east=Osten west=Westen cm=Gold permission=Recht denial=Ablehnung limitation=Begrenzung overflow=Überlauf timeout=Zeitüberschreitung storefront=Shop subscription=Abonnement membership=Mitgliedschaft invitation=Einladung raidgroup=Schlachtzug waypoints=Wegpunkte treeview=Baumansicht gametime=Spielzeit hyperlinks=Links recency=Aktualität loc=Ort pointer=Zeiger cloth=Stoff leather=Leder plateware=Platte
]]
local A=[[
above=oberhalb currently=aktuell dont=nicht neg=negativ overlayed=hervorgehoben takeable=entnehmbar turnin=Abgabe very=sehr
active=aktiv available=verfügbar enabled=eingeschaltet disabled=ausgeschaltet current=aktuell curr=aktuell next=nächster rated=gewertet unrated=ungewertet required=benötigt valid=gültig auto=automatisch pending=ausstehend owned=im-Besitz unowned=nicht-im-Besitz
total=gesamt default=Standard random=zufällig equipped=angelegt unequipped=nicht-angelegt selected=ausgewählt best=bester secret=geschützt solo=allein watched=beobachtet completed=abgeschlossen complete=vollständig first=erster last=letzter hide=versteckt hidden=versteckt
full=voll locked=gesperrt unlocked=freigeschaltet weekly=wöchentlich daily=täglich monthly=monatlich new=neu played=gespielt allowed=erlaubt ranged=Fernkampf melee=Nahkampf down=unten up=oben secondary=zweitrangig primary=Haupt tracked=verfolgt custom=eigen favorite=Favorit favourite=Favorit ready=bereit remaining=verbleibend
shown=sichtbar visible=sichtbar won=gewonnen bound=gebunden saved=gespeichert super=besonders collected=gesammelt uncollected=nicht-gesammelt filtered=gefiltert linked=verknüpft local=eigen supported=unterstützt earned=verdient high=hoch higher=höher known=bekannt unknown=unbekannt displayed=angezeigt learned=gelernt unlearned=nicht-gelernt normal=normal heroic=heroisch mythic=mythisch legendary=legendär elite=Elite epic=episch
personal=persönlich checked=angehakt purchasable=käuflich raw=ungerundet stable=im-Stall trivial=unbedeutend wide=breit today=heute yesterday=gestern alternate=alternativ deadly=tödlich eligible=berechtigt ineligible=nicht-berechtigt general=allgemein legacy=alt off=aus overall=gesamt preferred=bevorzugt restricted=eingeschränkt special=besonders unspent=nicht-verteilt spent=verteilt assigned=zugewiesen
ignored=ignoriert loose=lose master=Haupt meta=Meta modified=geändert most=meiste only=nur premade=vorgefertigt passive=passiv purchased=gekauft short=kurz long=lang collapsed=eingeklappt expanded=ausgeklappt failed=fehlgeschlagen free=frei inactive=inaktiv loaded=geladen low=niedrig lower=niedriger major=groß minor=klein my=eigen native=nativ public=öffentlich private=privat relative=relativ specific=bestimmt
tiered=gestuft usable=benutzbar unusable=nicht-benutzbar applied=angewendet effective=wirksam exists=vorhanden exist=vorhanden harmful=schädlich helpful=hilfreich horizontal=waagerecht vertical=senkrecht localized=übersetzt maxed=auf-Höchststand open=offen original=ursprünglich other=anderer queued=eingereiht registered=angemeldet slotted=eingesetzt suggested=vorgeschlagen temp=vorübergehend temporary=vorübergehend
assisted=unterstützt average=Durchschnitt avg=Durchschnitt cached=zwischengespeichert compleated=abgeschlossen connected=verbunden controlled=gesteuert defensive=defensiv dual=doppelt double=doppelt dynamic=veränderlich existing=vorhanden flagged=markiert important=wichtig increased=erhöht limited=begrenzt unlimited=unbegrenzt multi=mehrfach optional=freiwillig proposed=vorgeschlagen pushable=teilbar refundable=erstattungsfähig smart=klug smooth=weich viewed=angesehen zoomed=vergrößert
actual=tatsächlich advanced=erweitert attached=angehängt corrupted=verdorben dead=tot alive=lebendig desired=gewünscht disable=ausgeschaltet done=erledigt dressable=anprobierbar elapsed=vergangen english=englisch engravable=gravierbar external=extern facing=Blickrichtung finished=fertig unfinished=unfertig fixed=fest found=gefunden granted=gewährt highest=höchster lowest=niedrigster honorable=ehrenhaft dishonorable=unehrenhaft incoming=eingehend outgoing=ausgehend
joined=beigetreten latest=neuester main=Haupt neutral=neutral friendly=freundlich hostile=feindlich present=anwesend previous=vorheriger prev=vorheriger readable=lesbar real=echt redirected=umgeleitet repeatable=wiederholbar staged=gestuft suspended=ausgesetzt trackable=verfolgbar tradeable=handelbar transferable=übertragbar upper=oberer viewable=ansehbar accessible=zugänglich achieved=erreicht additional=zusätzlich authenticated=bestätigt basic=einfach big=groß
blocked=blockiert broken=kaputt charged=aufgeladen claimed=beansprucht conditional=bedingt craftable=herstellbar crafted=hergestellt cumulative=aufsummiert downloaded=geladen effectively=wirksam exotic=exotisch extended=verlängert factional=fraktionsweise flyable=fliegbar gained=erhalten global=allgemein immersive=immersiv increasing=steigend initialized=eingerichtet inside=innen joinable=beitretbar leading=führend loadable=ladbar lost=verloren
navigable=ansteuerbar near=nah needed=benötigt negative=negativ positive=positiv normalized=anteilig obtained=erhalten occupied=besetzt opaque=deckend outer=äußerer partial=teilweise playable=spielbar populated=gefüllt pressed=gedrückt rare=selten recent=kürzlich recently=kürzlich recharging=lädt-auf recommended=empfohlen refunded=erstattet related=zugehörig reserved=reserviert responded=beantwortet same=gleicher seen=gesehen selectable=wählbar single=einzeln
slowest=langsamster stabled=im-Stall started=begonnen stored=gelagert suppressed=unterdrückt swapped=getauscht throttled=gedrosselt unmet=nicht-erfüllt met=erfüllt unresolved=ungelöst upgraded=aufgewertet waiting=wartend abandonable=abbrechbar accepted=angenommen declined=abgelehnt added=hinzugefügt removed=entfernt affected=betroffen afk=abwesend dnd=nicht-stören alternative=alternativ avoidable=vermeidbar cancelled=abgebrochen capped=begrenzt
castable=wirkbar changed=geändert charmed=bezaubert classic=klassisch combined=zusammen cosmetic=kosmetisch created=erstellt dangerous=gefährlich dark=dunkel deposited=eingezahlt desaturated=entfärbt detailed=ausführlich disconnected=getrennt discovered=entdeckt undiscovered=unentdeckt displayable=anzeigbar ended=beendet equippable=anlegbar exclusive=ausschließlich falling=fallend flying=fliegend forced=erzwungen forever=dauerhaft formatted=formatiert forward=vorwärts
fulfilled=erfüllt green=grün red=rot blue=blau hardcore=Hardcore incomplete=unvollständig indoors=drinnen outdoors=draußen outdoor=draußen indoor=drinnen instant=sofort internal=intern invalid=ungültig invited=eingeladen killed=getötet logged=angemeldet longest=längster mapped=zugeordnet mixed=gemischt mounted=beritten multiple=mehrfach old=alt once=einmalig ongoing=laufend online=online offline=offline ordered=bestellt overridden=ersetzt paid=bezahlt
passed=bestanden permanent=dauerhaft permitted=erlaubt playing=spielt possessed=übernommen ranked=gewertet reduced=verringert repurchasable=zurückkaufbar resettable=zurücksetzbar resting=ausruhend returned=zurückgegeben reverse=umgekehrt reversed=umgekehrt rewarded=belohnt running=läuft salvagable=verwertbar scheduled=geplant secure=sicher shared=geteilt silent=still small=klein large=groß medium=mittel tiny=winzig huge=riesig soft=weich sorted=sortiert soulbound=seelengebunden
stacked=gestapelt standard=Standard stealthed=verstohlen steady=ruhig submerged=untergetaucht sufficient=ausreichend swimming=schwimmend three=drei two=zwei tied=unentschieden transmogrified=transmogrifiziert unconscious=bewusstlos undone=rückgängig unique=einzigartig universal=überall unused=unbenutzt used=benutzt upgradeable=aufwertbar virtual=virtuell thisweek=diese-Woche lastweek=letzte-Woche censored=gesperrt consolidated=zusammengefasst outside=außen
european=europäisch fractional=anteilig generic=allgemein hybrid=gemischt linear=gleichmäßig minimal=minimal scripted=gesteuert scalar=anteilig uninteractable=nicht-benutzbar interactable=benutzbar loading=lädt always=immer never=nie none=keine no=keine non=nicht not=nicht pre=vorher socketed=gesockelt sparse=lückenhaft excellent=ausgezeichnet fair=mittel good=gut poor=schlecht common=gewöhnlich uncommon=ungewöhnlich all=alle any=beliebig taken=erlitten dealt=verursacht
one=eins ten=zehn twenty=zwanzig thirty=dreißig forty=vierzig fifty=fünfzig sixty=sechzig seventy=siebzig eighty=achtzig ninety=neunzig ninty=neunzig six=sechs four=vier some=einige few=wenige both=beide either=eines neither=keines every=jeder everyone=jeder nothing=nichts anything=irgendetwas many=viele much=viel more=mehr too=zu plus=zuzüglich connected=verbunden considered=berücksichtigt discrete=einzeln serious=ernst returning=zurückkehrend convertible=umwandelbar parental=Jugendschutz- spectating=zuschauend micro=klein handed=händig signedup=angemeldet preceding=vorherig swing=schwingend appropriate=passend incompatible=nicht-passend
disorient=desorientiert burning=brennend far=weit additive=zusätzlich rangedright=rechts uncategorized=ohne-Gruppe fulfillable=erfüllbar destroyable=zerstörbar learning=lernend starting=beginnend mobile=mobil shrunken=geschrumpft drivable=fahrbar ejectable=auswerfbar unholy=unheilig enqueued=eingereiht delisted=entfernt turned=gedreht conjured=herbeigezaubert exiled=verbannt insecure=unsicher wielding=tragend received=erhalten prebuilt=vorbereitet recurring=wiederkehrend discounted=verbilligt outlaw=gesetzlos current=aktuell manual=von-Hand chromatic=mehrfarbig unmodified=unverändert offensive=anstößig tertiary=tertiär matchmade=zugelost translations=übersetzt biweekly=zweiwöchentlich talking=sprechend clicked=angeklickt prohibited=untersagt
missing=fehlend last=letzter wrong=falsch exterior=außen interior=innen insufficient=nicht-genug reached=erreicht deprecated=veraltet placed=aufgestellt unauthorized=nicht-erlaubt cold=kalt hot=heiß warm=warm collectable=sammelbar banned=gesperrt rejected=abgelehnt
forbidden=verboten destroyed=zerstört unable=nicht-möglich enough=genug replayed=wiederholt black=schwarz white=weiß yellow=gelb orange=orange purple=lila brown=braun cyan=türkis bronze=bronze sequenced=nacheinander disallowed=nicht-erlaubt weighted=gewichtet replayable=wiederholbar aborted=abgebrochen incorrect=falsch serious=ernst casual=locker expert=erfahren final=letzter
executed=ausgeführt acquired=erworben impossible=unmöglich enhanced=verstärkt obsolete=überholt automatic=automatisch explored=erkundet allied=verbündet newest=neuester oldest=ältester exceeded=überschritten mismatched=unpassend captured=eingenommen refused=abgelehnt confirmed=bestätigt forgotten=vergessen least=wenigste requested=angefragt unreachable=unerreichbar reachable=erreichbar
tentative=vorläufig future=künftig wrapped=verpackt static=unveränderlich canceled=abgebrochen infinite=endlos bright=hell relaxed=entspannt necessary=nötig redeemed=eingelöst unexpected=unerwartet vacant=frei docked=angedockt stopped=angehalten occluded=verdeckt implemented=vorhanden relinquished=abgegeben unassigned=nicht-zugewiesen centered=mittig quick=schnell silenced=verstummt paired=gekoppelt
circular=rund updated=aktualisiert engaged=im-Kampf possible=möglich optimal=optimal unfiltered=ungefiltert sticky=haftend extremely=sehr modern=modern easy=leicht difficult=schwer torment=Qual completable=abschließbar useable=benutzbar equipablespell=anlegbar undeletable=unlöschbar holdable=haltbar expiring=ablaufend upcoming=kommend female=weiblich male=männlich beta=Beta already=bereits yet=schon
unsold=unverkauft sold=verkauft expired=abgelaufen denied=abgelehnt empty=leer hostile=feindlich hated=verhasst honored=wohlwollend revered=respektvoll exalted=ehrfürchtig unfriendly=unfreundlich suspicious=verdächtig unavailable=nicht-verfügbar unsupported=nicht-unterstützt busy=beschäftigt ok=in-Ordnung okay=in-Ordnung successful=erfolgreich
]]
local V=[[
are=sind cannot=kann-nicht have=haben is=ist leads=leitet you=du
cross=überqueren get=holen ban=sperren wait=warten do=tun limiting=begrenzen suppressing=unterdrücken controlling=steuern interacting=benutzen replacing=ersetzen needing=benötigen skipping=überspringen squelch=stummschalten flashing=blinken autosort=sortieren due=fällig finishing=beenden activating=einschalten sent=senden normalize=angleichen rejecting=ablehnen incapacitate=lähmen cleanse=reinigen modifying=ändern consumed=verbrauchen disarm=entwaffnen fade=verblassen recrafting=neu-herstellen fulfilling=erfüllen strafe=seitwärts-gehen hack=umgehen hardlock=feststellen categorize=einordnen canceling=abbrechen affecting=wirken provides=liefern claiming=abholen drag=ziehen resync=abgleichen flex=anpassen extending=verlängern buring=brennen reuse=wiederverwenden releasing=freigeben creating=erstellen silence=verstummen subscribe=abonnieren expire=ablaufen reaches=erreichen forging=schmieden reveal=aufdecken applies=anwenden enrage=wütend-machen recheck=nachprüfen disconnect=trennen colliding=zusammenstoßen
exclude=ausschließen enqueue=einreihen respond=antworten destroy=zerstören spend=ausgeben filter=filtern limit=begrenzen translate=übersetzen flash=blinken customize=anpassen suppress=unterdrücken reject=ablehnen animate=bewegen enumerate=aufzählen redeem=einlösen spectate=zusehen scrap=verwerten autocast=selbst-wirken outbid=überbieten activate=aktivieren duplicate=verdoppeln float=schweben dissolve=auflösen leveled=aufsteigen repurchase=zurückkaufen undo=rückgängig-machen connect=verbinden expand=ausklappen mute=stummschalten revoke=widerrufen hide=verstecken opt=wählen
add=hinzufügen send=senden show=zeigen select=auswählen edit=bearbeiten create=erstellen equip=anlegen find=finden wait=warten hold=halten accept=annehmen load=laden unlock=freischalten extend=verlängern replicate=abgleichen allow=erlauben browse=durchsuchen capture=einnehmen collect=sammeln draw=zeichnen possess=übernehmen post=einstellen require=brauchen sell=verkaufen speak=sprechen afford=bezahlen boot=entfernen call=rufen enter=betreten join=beitreten
leave=verlassen meet=erfüllen play=spielen repeat=wiederholen wield=führen activate=aktivieren affect=beeinflussen avoid=vermeiden cancel=abbrechen clear=leeren close=schließen commit=übernehmen complain=beschweren confirm=bestätigen demote=herabstufen dig=graben disenchant=entzaubern dismiss=entlassen eat=essen grant=gewähren know=kennen launch=starten learn=lernen move=bewegen pay=bezahlen populate=füllen press=drücken promote=befördern read=lesen remove=entfernen rename=umbenennen
replace=ersetzen restrict=einschränken solve=lösen surrender=aufgeben treat=behandeln walk=gehen adjust=anpassen appear=erscheinen apply=anwenden approve=genehmigen assist=helfen attach=anhängen begin=beginnen buy=kaufen choose=wählen click=anklicken collapse=einklappen compare=vergleichen contain=enthalten convert=umwandeln cooperate=mitmachen decline=ablehnen download=herunterladen earn=verdienen eject=auswerfen enable=einschalten feign=vortäuschen fulfill=erfüllen go=gehen increase=erhöhen
insert=einsetzen inspect=betrachten interact=benutzen keep=behalten kick=entfernen lose=verlieren modify=ändern occupy=besetzen pick=wählen prefer=bevorzugen provide=liefern recharge=aufladen recover=erholen reforge=umschmieden reinforce=verstärken rotate=drehen save=speichern skip=überspringen stop=anhalten suspend=aussetzen tap=antippen transmogrify=transmogrifizieren tug=ziehen purchase=kaufen abandon=abbrechen resurrect=wiederbeleben queue=einreihen invite=einladen trade=handeln use=benutzen attack=angreifen
change=ändern craft=herstellen upgrade=aufwerten reset=zurücksetzen repair=reparieren withdraw=entnehmen deposit=einzahlen roll=würfeln bid=bieten cast=wirken track=verfolgen set=setzen control=steuern toggle=umschalten unequip=ablegen log=anmelden check=prüfen complete=abschließen ping=markieren kill=töten swim=schwimmen summon=beschwören tame=zähmen pass=passen drop=fallenlassen delete=löschen search=suchen open=öffnen respond=antworten report=melden refresh=erneuern return=zurückgeben
]]
-- small words between things; each side is read on its own ("Quest für Karte")
local LINK={["for"]="für",from="aus",of="von",["in"]="in",on="auf",by="nach",with="mit",to="für",at="bei",["or"]="oder",["and"]="und",per="je",["until"]="bis",after="nach",before="vor",using="mit",against="gegen",
    without="ohne",below="unter",via="über",within="innerhalb",under="unter",out="außerhalb",when="wenn",["if"]="wenn",across="über"}
local DROP={get=true,the=true,a=true,be=true,i=true,fetch=true,ds=true,this=true,as=true,enum=true,c=true,cannot_=true}
local ASK={is="Ist",are="Sind",was="War",has="Hat",have="Hat",had="Hatte",can="Kann",should="Soll",does="Ob",did="Ob",will="Wird",needs="Braucht",requires="Braucht",knows="Kennt",uses="Nutzt",contains="Enthält",
    ignores="Ignoriert",meets="Erfüllt",shows="Zeigt",supports="Unterstützt",includes="Enthält",cannot="Kann nicht"}
local ENGLISH={num="number of",guid="identifier",id="number",ids="numbers",info="details",infos="details",qty="quantity",max="highest",min="lowest",avg="average",pct="percent",xp="experience",bg="battleground",rep="reputation",
    spec="specialization",specs="specializations",lfg="group finder",lfd="dungeon finder",lfr="raid finder",char="character",prof="profession",pos="position",loc="location",curr="current",prev="previous",hk="honorable kills",
    req="requirement",cond="condition",config="configuration",poi="map point",anim="animation",sec="seconds",ms="milliseconds",res="resurrection",abil="ability",crit="critical",temp="temporary",deps="dependencies",
    atlas="picture",texture="picture",textures="pictures",rbg="battleground",cod="cash on delivery",pvp="PvP",npc="NPC",ui="interface"}

local words
local function read()
    words={}
    local function add(text,kind)
        for en,de in text:gmatch("(%S+)=(%S+)") do
            words[en]=words[en] or {}
            words[en][kind]=de=="Add-on" and de or de:gsub("%-"," ")
        end
    end
    add(N,"n"); add(A,"a"); add(V,"v")
end
-- "combatSpellDetails_maxItemLevel" -> {{"combat","spell","details"},{"max","item","level"}}
local function pieces(name)
    local out={}
    for part in tostring(name):gmatch("[^_%.]+") do
        local list={}
        part=part:gsub("PvP","Pvp"):gsub("WoW","Wow"):gsub("^lFD","Lfd"):gsub("LFD","Lfd"):gsub("POI(s?)","Poi%1"):gsub("SPEffects","SpEffects"):gsub("GUID","Guid"):gsub("AddOn","Addon"):gsub("LFGList","Lfg"):gsub("DPI","Dpi"):gsub("ID(s?)$","Id%1"):gsub("IDs?(%u)","Id%1"):gsub("(%l)(%u)","%1 %2"):gsub("(%u)(%u%l)","%1 %2"):gsub("(%a)(%d)","%1 %2"):gsub("(%d)(%a)","%1 %2")
        for w in part:gmatch("%S+") do list[#list+1]=w:lower() end
        if #list>0 then out[#out+1]=list end
    end
    return out
end
M.pieces=pieces
M.missing={}
local BIG={["ä"]="Ä",["ö"]="Ö",["ü"]="Ü"}
local function upper(s) return BIG[s:sub(1,2)] and BIG[s:sub(1,2)]..s:sub(3) or s:sub(1,1):upper()..s:sub(2) end
local function missing(w) if not tonumber(w) then M.missing[w]=(M.missing[w] or 0)+1 end return upper(w) end

local function german(list,from,to)
    if from>to then return "" end
    local first=list[from]
    if ASK[first] and to>from then
        local rest={}
        for i=from+1,to do
            local w=list[i]
            if LINK[w] then rest[#rest+1]=LINK[w]
            elseif not DROP[w] or i==from+1 and to==i then
                local e=words[w]
                rest[#rest+1]=not e and missing(w) or first=="can" and (e.v or e.n or e.a) or first=="has" and (e.n or e.a or e.v) or (e.a or e.n or e.v)
            end
        end
        -- "Kann Gegenstand verkaufen": what is done stands at the end
        local verb=words[list[from+1]]
        if (first=="can" or first=="cannot" or first=="should" or first=="will") and #rest>1 and verb and verb.v then
            table.remove(rest,1); rest[#rest+1]=verb.v
        end
        return ASK[first].." "..table.concat(rest," ")
    end
    -- "unitIsFriend", "playerCanCollect": the question stands behind what it is about
    for i=from+1,to-1 do
        if ASK[list[i]] and not LINK[list[i-1]] then
            local turned={list[i]}
            for j=from,to do if j~=i then turned[#turned+1]=list[j] end end
            return german(turned,1,#turned)
        end
    end
    for i=from+1,to-1 do
        if LINK[list[i]] then
            local a,b=german(list,from,i-1),german(list,i+1,to)
            if a~="" and b~="" then return a.." "..LINK[list[i]].." "..b end
        end
    end
    local things,marks,number={},{},false
    for i=from,to do
        local w=list[i]
        local e=words[w]
        if DROP[w] and to>from then
        elseif w=="num" or w=="count" and to>from then number=true
        elseif (w=="max" or w=="maximum") and to>from then marks[#marks+1]="höchstens"
        elseif (w=="min" or w=="minimum") and to>from then marks[#marks+1]="mindestens"
        elseif w=="max" then things[#things+1]="Höchstwert"
        elseif w=="min" then things[#things+1]="Mindestwert"
        elseif tonumber(w) then marks[#marks+1]=w
        elseif LINK[w] then marks[#marks+1]=LINK[w]
        elseif e then
            if e.a and (not e.n or to>from) then marks[#marks+1]=e.a else things[#things+1]=e.n or upper(e.v or e.a) end
        else things[#things+1]=missing(w) end
    end
    local head=table.remove(things)
    if not head then
        if #marks==0 then return number and "Anzahl" or "" end
        head=upper(table.remove(marks,1))
    end
    local behind={}
    if #things>0 then behind[1]=table.concat(things," ") end
    for _,m in ipairs(marks) do behind[#behind+1]=m end
    if number and head~="Anzahl" then head="Anzahl "..head end
    return #behind>0 and head.." ("..table.concat(behind,", ")..")" or head
end
local function english(list)
    local out={}
    for i,w in ipairs(list) do
        if not (#list>1 and (w=="get" or w=="ds" or w=="fetch") or w=="") then out[#out+1]=ENGLISH[w] or w end
    end
    return table.concat(out," ")
end
local cache={de={},en={}}
-- Words for a name of the client. named: the value is shown by its name, so "ID" at the end says nothing.
function M.label(name,lang,named)
    lang=lang=="en" and "en" or "de"
    local key=tostring(name)..(named and "\1" or "")
    local known=cache[lang][key]
    if known then return known end
    if not words then read() end
    local parts=pieces(name)
    local out={}
    for p=#parts,1,-1 do
        local list=parts[p]
        if p==#parts and named and #list>1 and (list[#list]=="id" or list[#list]=="ids") then list[#list]=nil end
        -- "info_…" and "data_…" only say that the value came in a table
        if p==#parts or not (#list==1 and (list[1]=="info" or list[1]=="data" or tonumber(list[1]))) then
            if p<#parts and #list>1 and (list[#list]=="info" or list[#list]=="data" or list[#list]=="details") then list[#list]=nil end
            local text=lang=="en" and english(list) or german(list,1,#list)
            if text~="" then out[#out+1]=upper(text) end
        end
    end
    local text=#out>0 and table.concat(out," · ") or tostring(name)
    cache[lang][key]=text
    return text
end
-- "C_DamageMeter.GetCombatSessionFromID" or "PLAYER_LEVEL_UP" as words; two that read the same keep the client's name behind
-- (the names of sources are worked out when first shown, so which one keeps the plain words is fixed here and does not
-- depend on which is shown first; tests/workspace.lua compares the list with all names of the client)
local said={de={},en={}}
M.TWINS={}
for name in ([[C_CombatAudioAlert.IsEnabled C_GamePad.IsEnabled C_Item.GetItemCooldown C_MerchantFrame.GetItemInfo
    C_MountJournal.IsUsingDefaultFilters C_PartyInfo.GetMinItemLevel C_PartyInfo.IsChallengeModeActive
    C_PetJournal.IsUsingDefaultFilters C_QuestLog.GetNextWaypointForMap C_QuestLog.GetQuestRewardCurrencies
    C_QuestLog.IsComplete C_QuestOffer.GetQuestRewardCurrencyInfo C_RaidLocks.IsEncounterComplete
    C_RemixArtifactUI.GetArtifactArtInfo C_Spell.GetItemCooldown C_SpellDiminish.IsSystemSupported
    C_TaskQuest.GetQuestsOnMap C_ToyBoxInfo.IsUsingDefaultFilters C_TradeSkillUI.GetChildProfessionInfos
    C_TransmogCollection.IsUsingDefaultFilters C_TransmogSets.GetIsFavorite GetBaseDifficultyID IsActive IsXPUserDisabled
    UNIT_ATTACK_POWER UNIT_ATTACK_SPEED UNIT_DAMAGE UNIT_RANGED_ATTACK_POWER UNIT_SPELL_HASTE]]):gmatch("%S+") do
    M.TWINS[name]="both"
end
for _,name in ipairs({"C_ItemUpgrade.GetItemHyperlink","GetSpecializationRoleEnum","UnitGroupRolesAssignedEnum"}) do M.TWINS[name]="de" end
function M.source(name,event,lang)
    lang=lang=="en" and "en" or "de"
    local short=tostring(name):gsub("^.*%.","")
    if event then short=short:lower():gsub("_(%a)",function(c) return c:upper() end):gsub("^%l",string.upper) end
    local text=M.label(short,lang)
    local owner,twin=said[lang][text],M.TWINS[name]
    if twin=="both" or twin==lang or owner and owner~=name then text=text.." ["..tostring(name):gsub("^C_","").."]" else said[lang][text]=name end
    return text
end
function M.known(word)
    if not words then read() end
    return words[word]~=nil or LINK[word]~=nil or DROP[word]~=nil or ASK[word]~=nil or word=="num" or tonumber(word)~=nil
end
