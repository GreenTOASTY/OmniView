"""P5.34 - Derived history tables on top of journal_sqlite (Fragenkatalog L1-L4, L7-L10, L16, L17).

Every derived row names how it was obtained (column quality/source/basis); nothing is presented as
observed when it is inferred. Input: decoded journal events, the SQLite database built by
journal_sqlite.build and the economy projection. All tables are private and local.

  kills (source='combatlog')  kills inside instances, where the client does not deliver PARTY_KILL or
                              UNIT_DIED to add-ons; taken from the combat log file (L1)
  instance_runs, instance_run_summary   every dungeon, raid or battleground visit as one unit (L2)
  money cause tiers           amount-match, event-match, invoice-match, window (L3)
  item_prices, loot_valuation price per source with scan time and age; realized own sale prices (L4)
  item_changes, item_consumption        every measured bag change with its evidence (L16)
  time_budget, time_budget_summary      session time split into activities and places (L8)
  encounters, encounter_timeline, encounter_boss_health, encounter_summary (L9)
  npc_profile, npc_groups, npc_model_clusters, kills_by_group (L7)
  gear, gear_level            equipped items and their item level over time (L17)
  xp.rested_bonus             rested share of every experience gain (L10)
  quest_kill_links, quest_kill_events, quest_critical_hits   objective evidence and recorded hits (R3-11)
"""
from bisect import bisect_left, bisect_right
import csv
from collections import OrderedDict, defaultdict, deque
from itertools import chain, pairwise
import json
from pathlib import Path
import re

from session_windows import SessionWindows

INSTANCE_TYPES = ("party", "raid", "pvp", "arena", "scenario")
MAIL_ACTS = ("send-request", "sent", "take-money-request", "take-all-request", "take-item-request")
WINDOW_KINDS = ("auction", "mail", "merchant", "taxi", "trade", "trainer", "bank", "guildbank", "craft", "loot")
SAMPLE_CAP_MS = 11500   # the sampler writes a heartbeat row every 10 s while nothing changes
FLAG = dict(falling=1, flying=2, swimming=4, submerged=8, mounted=16, indoors=32, taxi=64, combat=128, dead=256,
            resting=512, stealth=1024, afk=2048)
PRICE_SOURCES = ("auctionator", "tsm-dbmarket", "own-auction-view", "vendor")

SCHEMA = """
CREATE TABLE instance_runs(run INTEGER PRIMARY KEY, session INTEGER, kind TEXT, name TEXT, instance INTEGER,
    difficulty INTEGER, start_ms INTEGER, end_ms INTEGER, end_reason TEXT);
CREATE TABLE quest_kill_links(objective_seq INTEGER PRIMARY KEY, kill_seq INTEGER NOT NULL,
    quest INTEGER NOT NULL, creature_type TEXT, quality TEXT NOT NULL);
CREATE INDEX quest_kill_links_kill ON quest_kill_links(kill_seq);
CREATE VIEW quest_kill_events AS
    SELECT k.seq AS kill_seq, k.session, e.actor, k.guid, k.npc, k.name, k.time, k.credit,
           l.creature_type, l.quality
    FROM (SELECT kill_seq, max(creature_type) AS creature_type, min(quality) AS quality
          FROM quest_kill_links GROUP BY kill_seq) l
    JOIN events e ON e.seq = l.kill_seq
    JOIN kills k ON k.session = e.session AND k.guid = json_extract(e.fields, '$.guid') AND k.seq = e.seq;
CREATE VIEW quest_critical_hits AS
    SELECT k.kill_seq, k.session, k.actor, k.npc, k.guid, k.creature_type, c.t_ms, c.event,
           c.spell, c.spell_name, c.amount
    FROM quest_kill_events k JOIN combatlog c ON c.session = k.session AND c.dst_guid = k.guid
    WHERE k.credit = 'own' AND c.src_role = 'me' AND c.crit = 1 AND c.amount IS NOT NULL
          AND (c.event GLOB '*_DAMAGE' OR c.event IN ('DAMAGE_SHIELD', 'DAMAGE_SPLIT'))
          AND c.t_ms < (k.time + 1) * 1000;
CREATE VIEW money_receipt_details AS
    SELECT m.seq, m.time, m.session, m.actor, m.delta, m.cause, m.status, m.quality,
           r.seq AS receipt_seq, r.type AS receipt_type,
           CASE WHEN r.type = 'quest.state@1' THEN 'quest-turn-in'
                ELSE json_extract(r.fields, '$.kind') END AS receipt_kind,
           json_extract(r.fields, '$.quest') AS quest,
           json_extract(r.fields, '$.item') AS item, json_extract(r.fields, '$.itemID') AS item_id,
           json_extract(r.fields, '$.quantity') AS quantity
    FROM money m LEFT JOIN events r
      ON r.seq = m.evidence AND r.session IS m.session AND r.actor IS m.actor
      AND m.quality IN ('reconciled', 'amount-match')
      AND (r.type = 'economy.receipt@1' OR (r.type = 'quest.state@1' AND json_extract(r.fields, '$.state') = 'turned-in'));
CREATE TABLE encounters(encounter INTEGER PRIMARY KEY, session INTEGER, id TEXT, name TEXT, difficulty INTEGER,
    size INTEGER, start_ms INTEGER, end_ms INTEGER, success INTEGER);
CREATE TABLE item_prices(item INTEGER, source TEXT, unit_price INTEGER, observed_ms INTEGER, recorded_ms INTEGER,
    basis TEXT, evidence INTEGER);
CREATE INDEX item_prices_item ON item_prices(item, source, recorded_ms);
CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT);
CREATE TABLE item_changes(batch INTEGER, time INTEGER, session INTEGER, actor INTEGER, variant INTEGER, item INTEGER,
    sign INTEGER, quantity INTEGER, status TEXT, cause TEXT, quality TEXT, evidence TEXT);
CREATE TABLE stock_lots(id INTEGER PRIMARY KEY, owner INTEGER, variant INTEGER, item INTEGER,
    quantity INTEGER, remaining INTEGER, acquired INTEGER, batch INTEGER, source TEXT,
    unit_cost REAL, origin INTEGER, acquisition_quality TEXT, cost_quality TEXT, acquisition_evidence INTEGER);
CREATE TABLE stock_loot_locations(origin INTEGER PRIMARY KEY, evidence INTEGER, map INTEGER, x REAL, y REAL);
CREATE TABLE stock_consumptions(lot INTEGER, batch INTEGER, time INTEGER, actor INTEGER, owner INTEGER,
    variant INTEGER, item INTEGER, quantity INTEGER, reason TEXT, evidence_status TEXT, unit_cost REAL,
    average_unit_cost REAL, method TEXT, evidence INTEGER);
CREATE INDEX stock_consumptions_evidence ON stock_consumptions(evidence);
CREATE TABLE vendor_proceeds(receipt INTEGER PRIMARY KEY, wallet INTEGER, quantity INTEGER, copper INTEGER);
CREATE TABLE auction_sales(invoice INTEGER PRIMARY KEY, wallet INTEGER, actor INTEGER, variant INTEGER, item INTEGER,
    item_name TEXT, invoice_observed_at INTEGER, paid_at INTEGER, quantity INTEGER, mail_copper INTEGER,
    net_copper INTEGER, payment_evidence TEXT);
CREATE TABLE farm_sale_parts(channel TEXT, receipt INTEGER, origin INTEGER, quantity INTEGER, net_copper REAL,
    cost_copper REAL, seconds_to_invoice_observation INTEGER, assumed_auction_return INTEGER,
    acquisition_source TEXT, average_cost_copper REAL);
CREATE INDEX farm_sale_parts_origin ON farm_sale_parts(origin);
CREATE TABLE rolling_stock_costs(owner INTEGER, variant INTEGER, item INTEGER, quantity INTEGER, average_unit_cost REAL);
CREATE INDEX stock_consumptions_reason ON stock_consumptions(reason, evidence_status, time);
CREATE TABLE time_budget(session INTEGER, start_ms INTEGER, end_ms INTEGER, activity TEXT, place TEXT, zone TEXT);
CREATE TABLE npc_profile(npc INTEGER PRIMARY KEY, name TEXT, creature_type TEXT, family TEXT, classification TEXT,
    min_level INTEGER, max_level INTEGER, model INTEGER, sightings INTEGER, first_seen INTEGER, last_seen INTEGER);
CREATE TABLE npc_groups(npc INTEGER, grp TEXT, source TEXT);
CREATE TABLE gear(time INTEGER, session INTEGER, snapshot INTEGER, slot INTEGER, item INTEGER, link TEXT,
    item_level INTEGER);
CREATE TABLE gear_average(snapshot INTEGER, average REAL, equipped REAL);
CREATE TABLE appearances_seen(time INTEGER, session INTEGER, item INTEGER, context TEXT, appearance INTEGER,
    source INTEGER, collected INTEGER, source_collected INTEGER, seq INTEGER);
CREATE TABLE pvp_matches(seq INTEGER, time INTEGER, session INTEGER, instance TEXT, map INTEGER, winner INTEGER,
    seconds INTEGER, players INTEGER, own_faction INTEGER, won INTEGER, killing_blows INTEGER, honorable_kills INTEGER,
    deaths INTEGER, honor INTEGER, damage INTEGER, healing INTEGER, rank_damage INTEGER);
CREATE VIEW appearances_missed AS
    SELECT a.*, EXISTS (SELECT 1 FROM loot_receipts l WHERE l.item = a.item AND l.session = a.session
                        AND l.received IS NOT NULL AND l.time BETWEEN a.time - 5 AND a.time + 600) AS received_soon,
           EXISTS (SELECT 1 FROM unlocks u WHERE u.kind = 'appearance' AND u.time >= a.time
                   AND u.id = a.source) AS source_unlocked_later
    FROM appearances_seen a WHERE a.source_collected = 0 OR a.collected = 0;

CREATE VIEW instance_run_summary AS
    SELECT r.*, (r.end_ms - r.start_ms) / 1000 AS seconds,
      (SELECT count(*) FROM kills k WHERE k.session = r.session AND k.time * 1000 BETWEEN r.start_ms AND r.end_ms) AS kills,
      (SELECT group_concat(e.name, ', ') FROM encounters e WHERE e.session = r.session
         AND e.start_ms BETWEEN r.start_ms AND r.end_ms AND e.success = 1) AS bosses_killed,
      (SELECT count(*) FROM encounters e WHERE e.session = r.session
         AND e.start_ms BETWEEN r.start_ms AND r.end_ms AND e.success = 0) AS wipes,
      (SELECT count(*) FROM events v WHERE v.type = 'player.life@1' AND v.session = r.session
         AND json_extract(v.fields, '$.state') = 'dead' AND v.time * 1000 BETWEEN r.start_ms AND r.end_ms) AS my_deaths,
      (SELECT count(*) FROM combatlog c WHERE c.event = 'UNIT_DIED' AND c.dst_role = 'group-player'
         AND c.t_ms BETWEEN r.start_ms AND r.end_ms) AS group_deaths,
      (SELECT sum(l.received) FROM loot_receipts l WHERE l.session = r.session
         AND l.time * 1000 BETWEEN r.start_ms AND r.end_ms) AS items_received,
      (SELECT sum(v.vendor_value) FROM loot_valuation v WHERE v.session = r.session
         AND v.time * 1000 BETWEEN r.start_ms AND r.end_ms) AS loot_vendor_value,
      (SELECT sum(v.market_value) FROM loot_valuation v WHERE v.session = r.session
         AND v.time * 1000 BETWEEN r.start_ms AND r.end_ms) AS loot_market_value,
      (SELECT count(*) FROM events v WHERE v.type LIKE 'loot.rollresult%' AND v.session = r.session
         AND v.time * 1000 BETWEEN r.start_ms AND r.end_ms) AS rolls,
      (SELECT sum(m.delta) FROM money m WHERE m.session = r.session AND m.time * 1000 BETWEEN r.start_ms AND r.end_ms) AS money,
      (SELECT sum(x.delta) FROM xp x WHERE x.session = r.session AND x.time * 1000 BETWEEN r.start_ms AND r.end_ms) AS xp,
      (SELECT sum(c.amount) FROM combatlog c WHERE c.src_role IN ('me', 'pet') AND c.event LIKE '%DAMAGE'
         AND c.t_ms BETWEEN r.start_ms AND r.end_ms) AS my_damage,
      (SELECT sum(c.amount) FROM combatlog c WHERE c.src_role IN ('group-player', 'group-pet') AND c.event LIKE '%DAMAGE'
         AND c.t_ms BETWEEN r.start_ms AND r.end_ms) AS group_damage,
      (SELECT -m.delta FROM money m WHERE m.session = r.session AND m.cause = 'repair-request' AND m.time * 1000 > r.end_ms
         ORDER BY m.time LIMIT 1) AS next_repair_copper,
      (SELECT sum(i.quantity) FROM item_consumption i WHERE i.session = r.session
         AND i.time * 1000 BETWEEN r.start_ms AND r.end_ms) AS items_consumed
    FROM instance_runs r;

CREATE VIEW loot_valuation AS
    WITH pick AS (SELECT value AS source FROM settings WHERE key = 'price_source')
    SELECT l.seq, l.time, l.session, l.source_guid, l.item, l.received, l.evidence,
      (SELECT p.unit_price FROM item_prices p WHERE p.item = l.item AND p.source = 'vendor' LIMIT 1) AS vendor_unit,
      (SELECT p.unit_price FROM item_prices p WHERE p.item = l.item AND p.source = 'vendor' LIMIT 1) * l.received AS vendor_value,
      (SELECT p.source FROM item_prices p, pick WHERE p.item = l.item AND p.source = pick.source
         AND p.recorded_ms <= (l.time + 86400) * 1000 ORDER BY p.recorded_ms DESC LIMIT 1) AS market_source,
      (SELECT p.unit_price FROM item_prices p, pick WHERE p.item = l.item AND p.source = pick.source
         AND p.recorded_ms <= (l.time + 86400) * 1000 ORDER BY p.recorded_ms DESC LIMIT 1) AS market_unit,
      (SELECT p.unit_price FROM item_prices p, pick WHERE p.item = l.item AND p.source = pick.source
         AND p.recorded_ms <= (l.time + 86400) * 1000 ORDER BY p.recorded_ms DESC LIMIT 1) * l.received AS market_value,
      (SELECT round((l.time * 1000 - p.observed_ms) / 3600000.0, 1) FROM item_prices p, pick WHERE p.item = l.item
         AND p.source = pick.source AND p.recorded_ms <= (l.time + 86400) * 1000
         ORDER BY p.recorded_ms DESC LIMIT 1) AS market_scan_age_hours,
      (SELECT p.basis FROM item_prices p, pick WHERE p.item = l.item AND p.source = pick.source
         AND p.recorded_ms <= (l.time + 86400) * 1000 ORDER BY p.recorded_ms DESC LIMIT 1) AS market_basis,
      (SELECT round(avg(p.unit_price)) FROM item_prices p WHERE p.item = l.item AND p.source = 'own-listing'
         AND p.recorded_ms >= l.time * 1000) AS later_listing_unit,
      (SELECT round(avg(p.unit_price)) FROM item_prices p WHERE p.item = l.item AND p.source = 'own-sale'
         AND p.recorded_ms >= l.time * 1000) AS later_sale_unit
    FROM loot_receipts l WHERE l.received IS NOT NULL;

CREATE VIEW item_consumption AS SELECT * FROM item_changes WHERE sign = -1
    AND cause IN ('consumed', 'ammunition', 'craft-input', 'disenchant-input', 'used-model', 'quest-turnin-model');

CREATE VIEW fifo_vendor_sale_lots AS
    SELECT c.*, l.source AS acquisition_source, l.acquired, l.acquisition_quality, l.origin,
           CASE WHEN l.source IN ('loot', 'loot-message') AND c.time >= l.acquired
                THEN c.time - l.acquired END AS loot_to_sale_seconds
    FROM stock_consumptions c LEFT JOIN stock_lots l ON l.id = c.lot
    WHERE c.reason = 'vendor-buyback-added' AND c.evidence_status = 'explained';

CREATE VIEW fifo_vendor_holding_time AS
    SELECT actor, variant, item, sum(quantity) AS sold_quantity,
           sum(CASE WHEN loot_to_sale_seconds IS NOT NULL THEN quantity ELSE 0 END) AS timed_loot_quantity,
           sum(CASE WHEN acquisition_source IS NULL OR acquisition_source IN
                    ('unobserved', 'unexplained', 'reconciliation', 'ambiguous', 'mail-received')
                    THEN quantity ELSE 0 END) AS unknown_origin_quantity,
           1.0 * sum(quantity * loot_to_sale_seconds)
               / nullif(sum(CASE WHEN loot_to_sale_seconds IS NOT NULL THEN quantity ELSE 0 END), 0)
               AS average_loot_to_sale_seconds
    FROM fifo_vendor_sale_lots GROUP BY actor, variant, item;

CREATE VIEW vendor_sale_parts AS
    WITH complete AS (
        SELECT l.evidence AS receipt
        FROM fifo_vendor_sale_lots l JOIN vendor_proceeds p ON p.receipt = l.evidence
        GROUP BY l.evidence HAVING sum(l.quantity) = max(p.quantity)
    )
    SELECT l.*, p.receipt, p.wallet, 1.0 * p.copper * l.quantity / p.quantity AS proceeds_copper
    FROM complete c JOIN vendor_proceeds p ON p.receipt = c.receipt
    JOIN fifo_vendor_sale_lots l ON l.evidence = p.receipt;

CREATE VIEW vendor_sale_loot_locations AS
    SELECT p.receipt, p.item, p.variant, p.actor, p.time AS sold_at, p.acquired, p.origin,
           p.acquisition_source, p.quantity, p.proceeds_copper, g.map, g.x, g.y, g.evidence AS position_evidence,
           p.method AS attribution_method
    FROM vendor_sale_parts p LEFT JOIN stock_loot_locations g ON g.origin = p.origin;

CREATE VIEW vendor_sale_results AS
    WITH portions AS (
        SELECT receipt, wallet, actor, variant, item, acquisition_source, max(time) AS time,
               sum(quantity) AS quantity, sum(proceeds_copper) AS proceeds_copper,
               CASE WHEN count(unit_cost) = count(*) THEN sum(quantity * unit_cost) END AS fifo_cost_copper,
               CASE WHEN count(average_unit_cost) = count(*) THEN sum(quantity * average_unit_cost) END
                   AS average_cost_copper
        FROM vendor_sale_parts
        GROUP BY receipt, actor, variant, item, acquisition_source
    )
    SELECT *, proceeds_copper - fifo_cost_copper AS fifo_profit_copper,
              proceeds_copper - average_cost_copper AS average_profit_copper
    FROM portions;

-- W04, auction house: net_copper is the collected mail after commission and without the returned deposit.
-- Deposits lost on expired listings cannot be assigned to one sale and are not subtracted here.
CREATE VIEW auction_sale_results AS
    WITH portions AS (
        SELECT a.invoice AS receipt, a.wallet, a.actor, a.variant, a.item, p.acquisition_source, a.paid_at AS time,
               sum(p.quantity) AS quantity,
               CASE WHEN count(p.net_copper) = count(*) THEN sum(p.net_copper) END AS proceeds_copper,
               CASE WHEN count(p.cost_copper) = count(*) THEN sum(p.cost_copper) END AS fifo_cost_copper,
               CASE WHEN count(p.average_cost_copper) = count(*) THEN sum(p.average_cost_copper) END AS average_cost_copper,
               sum(CASE WHEN p.assumed_auction_return THEN p.quantity ELSE 0 END) AS modeled_return_quantity
        FROM farm_sale_parts p JOIN auction_sales a ON a.invoice = p.receipt
        WHERE p.channel = 'auction' GROUP BY a.invoice, p.acquisition_source
    )
    SELECT *, proceeds_copper - fifo_cost_copper AS fifo_profit_copper,
              proceeds_copper - average_cost_copper AS average_profit_copper
    FROM portions;
CREATE VIEW sale_results AS
    SELECT 'vendor' AS channel, receipt, wallet, actor, variant, item, acquisition_source, time, quantity,
           proceeds_copper, fifo_cost_copper, average_cost_copper, fifo_profit_copper, average_profit_copper
    FROM vendor_sale_results
    UNION ALL SELECT 'auction', receipt, wallet, actor, variant, item, acquisition_source, time, quantity,
           proceeds_copper, fifo_cost_copper, average_cost_copper, fifo_profit_copper, average_profit_copper
    FROM auction_sale_results;

CREATE VIEW farm_loot_values AS
    WITH sold AS (
        SELECT origin, sum(quantity) AS quantity,
               sum(CASE WHEN assumed_auction_return THEN quantity ELSE 0 END) AS modeled_return_quantity,
               sum(CASE WHEN net_copper IS NOT NULL THEN quantity ELSE 0 END) AS priced_quantity,
               sum(net_copper) AS net_copper
        FROM farm_sale_parts GROUP BY origin
    ), valued AS (
        SELECT l.id AS origin, l.owner AS actor, l.variant, l.item, l.acquired, l.quantity,
               g.map, g.x, g.y, (SELECT p.unit_price FROM item_prices p
                 WHERE p.item = l.item AND p.source = (SELECT value FROM settings WHERE key='price_source')
                   AND p.source IN ('auctionator', 'tsm-dbmarket', 'own-auction-view')
                   AND p.observed_ms <= l.acquired * 1000 AND p.recorded_ms <= l.acquired * 1000
                 ORDER BY p.observed_ms DESC, p.recorded_ms DESC, p.evidence DESC LIMIT 1) AS historical_unit_copper
        FROM stock_lots l LEFT JOIN stock_loot_locations g ON g.origin = l.id
        WHERE l.id = l.origin AND l.source IN ('loot', 'loot-message')
    )
    SELECT v.*, v.quantity * v.historical_unit_copper AS historical_market_copper,
           coalesce(s.quantity, 0) AS sold_quantity, coalesce(s.priced_quantity, 0) AS priced_sale_quantity,
           v.quantity - coalesce(s.quantity, 0) AS open_sale_quantity,
           s.net_copper AS observed_net_copper,
           coalesce(s.modeled_return_quantity, 0) AS sale_quantity_after_assumed_return
    FROM valued v LEFT JOIN sold s ON s.origin = v.origin;

CREATE VIEW time_budget_summary AS SELECT session, activity, place, sum(end_ms - start_ms) / 1000.0 AS seconds
    FROM time_budget GROUP BY session, activity, place;

CREATE VIEW encounter_timeline AS
    SELECT e.encounter, e.name AS boss, c.t_ms, c.t_ms - e.start_ms AS offset_ms, c.event, c.src_role, c.src_name,
           c.dst_role, c.dst_name, c.spell, c.spell_name, c.extra_name, c.amount
    FROM encounters e JOIN combatlog c ON c.t_ms BETWEEN e.start_ms AND e.end_ms
    WHERE c.event IN ('UNIT_DIED', 'SPELL_INTERRUPT', 'SPELL_DISPEL', 'SPELL_STOLEN', 'SPELL_RESURRECT')
       OR (c.event = 'SPELL_CAST_SUCCESS' AND c.src_role IN ('me', 'pet', 'group-player', 'group-pet'))
       OR (c.event = 'SPELL_AURA_APPLIED' AND c.dst_role IN ('me', 'group-player') AND c.src_role = 'npc');
CREATE VIEW encounter_boss_health AS
    WITH units AS (SELECT e.encounter, u.guid, max(u.max_hp) AS top FROM encounters e
                   JOIN unit_states u ON u.t_ms BETWEEN e.start_ms AND e.end_ms AND u.role = 'npc' GROUP BY e.encounter, u.guid),
         boss AS (SELECT encounter, guid FROM units u WHERE top = (SELECT max(top) FROM units v WHERE v.encounter = u.encounter))
    SELECT e.encounter, e.name AS boss, b.guid, u.t_ms, u.t_ms - e.start_ms AS offset_ms, u.hp, u.max_hp,
           round(100.0 * u.hp / u.max_hp, 1) AS pct
    FROM encounters e JOIN boss b ON b.encounter = e.encounter
    JOIN unit_states u ON u.guid = b.guid AND u.t_ms BETWEEN e.start_ms AND e.end_ms;
CREATE VIEW encounter_summary AS
    SELECT e.*, (e.end_ms - e.start_ms) / 1000.0 AS seconds,
      (SELECT count(*) FROM combatlog c WHERE c.event = 'UNIT_DIED' AND c.dst_role IN ('me', 'group-player')
         AND c.t_ms BETWEEN e.start_ms AND e.end_ms) AS deaths,
      (SELECT sum(c.amount) FROM combatlog c WHERE c.src_role IN ('me', 'pet') AND c.event LIKE '%DAMAGE'
         AND c.t_ms BETWEEN e.start_ms AND e.end_ms) AS my_damage,
      (SELECT sum(c.amount) FROM combatlog c WHERE c.src_role IN ('group-player', 'group-pet') AND c.event LIKE '%DAMAGE'
         AND c.t_ms BETWEEN e.start_ms AND e.end_ms) AS group_damage,
      (SELECT sum(c.amount) FROM combatlog c WHERE c.dst_role = 'me' AND c.event LIKE '%DAMAGE'
         AND c.t_ms BETWEEN e.start_ms AND e.end_ms) AS my_damage_taken,
      (SELECT count(*) FROM combatlog c WHERE c.event = 'SPELL_INTERRUPT' AND c.t_ms BETWEEN e.start_ms AND e.end_ms) AS interrupts,
      (SELECT count(*) FROM item_consumption i WHERE i.time * 1000 BETWEEN e.start_ms - 60000 AND e.end_ms) AS items_consumed_from_pull_minus_60s
    FROM encounters e;

CREATE VIEW npc_model_clusters AS SELECT model, count(*) AS npcs, group_concat(name, ' | ') AS names
    FROM npc_profile WHERE model IS NOT NULL GROUP BY model;
CREATE VIEW kills_by_group AS
    SELECT g.grp, g.source, count(*) AS kills, count(DISTINCT k.npc) AS npc_kinds
    FROM kills k JOIN npc_groups g ON g.npc = k.npc GROUP BY g.grp, g.source;
CREATE VIEW gear_level AS SELECT g.time, g.session, g.snapshot, round(avg(g.item_level), 1) AS average_item_level,
    count(g.item_level) AS slots_with_level, count(*) AS slots,
    (SELECT a.equipped FROM gear_average a WHERE a.snapshot = g.snapshot) AS client_equipped_average
    FROM gear g WHERE g.slot NOT IN (4, 19) GROUP BY g.snapshot;
"""


def ms_of(e, anchors):
    a = anchors.get(e.f.get("anchor"))
    if a is not None and e.f.get("ms") is not None:
        return a * 1000 + e.f["ms"]
    return e.time * 1000 if e.time is not None else None


def session_bounds(ev):
    """First and last second of every session. journal_sqlite.Kept has them of all rows, not only of those it holds."""
    return SessionWindows(ev).bounds if getattr(ev, "spans", None) is None else ev.spans


def recorded(ev):
    """(actor, session) with rows beyond the economy."""
    if getattr(ev, "full", None) is not None:
        return ev.full
    return {(e.actor, e.session) for e in ev if beyond(e.kind)}


def beyond(kind):
    return not kind.startswith(("economy.", "session.", "identity.", "journal."))


def combat_kills(db):
    """L1: add combat log kills the journal lacks; only units the player, pet or group engaged."""
    # without it every candidate scans all kills: quadratic, the slowest step of a long history (BL-15)
    db.execute("CREATE INDEX IF NOT EXISTS kills_session_guid ON kills(session, guid)")
    db.execute("""
        INSERT INTO kills(seq, time, session, guid, npc, name, credit, xp, looted, source)
        SELECT NULL, min(c.t_ms) / 1000, c.session, c.dst_guid, max(c.dst_npc), max(c.dst_name),
          CASE WHEN max(c.event = 'PARTY_KILL' AND c.src_role IN ('me', 'pet')) THEN 'own'
               WHEN max(c.event = 'PARTY_KILL' AND c.src_role IN ('group-player', 'group-pet')) THEN 'group'
               ELSE 'observed' END, NULL, NULL, 'combatlog'
        FROM combatlog c
        WHERE c.event IN ('PARTY_KILL', 'UNIT_DIED') AND c.session IS NOT NULL
          AND (c.dst_guid LIKE 'Creature-%' OR c.dst_guid LIKE 'Vehicle-%')
          AND NOT EXISTS (SELECT 1 FROM kills k WHERE k.session = c.session AND k.guid = c.dst_guid)
        GROUP BY c.session, c.dst_guid
        HAVING max(c.event = 'PARTY_KILL' AND c.src_role IN ('me', 'pet', 'group-player', 'group-pet'))
            OR EXISTS (SELECT 1 FROM combatlog d WHERE d.session = c.session AND d.dst_guid = c.dst_guid
                       AND d.src_role IN ('me', 'pet', 'group-player', 'group-pet')
                       AND (d.event LIKE '%DAMAGE' OR d.event LIKE '%MISSED'))""")
    db.execute("""UPDATE kills SET credit = (SELECT CASE WHEN max(c.src_role IN ('me', 'pet')) THEN 'own' ELSE 'group' END
            FROM combatlog c WHERE c.session = kills.session AND c.dst_guid = kills.guid AND c.event = 'PARTY_KILL'
              AND c.src_role IN ('me', 'pet', 'group-player', 'group-pet')), source = 'journal+combatlog'
        WHERE source = 'journal' AND credit = 'observed' AND EXISTS (SELECT 1 FROM combatlog c WHERE c.session = kills.session
              AND c.dst_guid = kills.guid AND c.event = 'PARTY_KILL' AND c.src_role IN ('me', 'pet', 'group-player', 'group-pet'))""")
    db.execute("""UPDATE kills SET looted = 1 WHERE source = 'combatlog'
        AND EXISTS (SELECT 1 FROM loot_sources s WHERE s.source_guid = kills.guid AND s.session = kills.session)""")


def instance_runs(ev, db):
    """L2: a run lasts from the first zone row inside an instance until the instance or the session changes."""
    bounds, current, runs = session_bounds(ev), None, []
    def close(end, reason):
        nonlocal current
        if current:
            runs.append((*current, end, reason))
        current = None
    last_session = None
    for e in ev:
        if e.kind not in ("world.zone@1", "session.ended@1") or e.time is None:
            continue
        if current and e.session != last_session:
            close(bounds[last_session][1] * 1000, "session-end")
        last_session = e.session
        if e.kind == "session.ended@1":
            close(e.time * 1000, "session-end")
            continue
        f = e.f
        kind, name = f.get("instanceType"), f.get("instanceName")
        key = (e.session, kind, name, f.get("instance"))
        if kind in INSTANCE_TYPES and name:
            if current and tuple(current[:4]) != key:
                close(e.time * 1000, "instance-change")
            if not current:
                current = [*key, f.get("difficulty"), e.time * 1000]
            elif f.get("difficulty"):
                current[4] = f["difficulty"]
        elif current:
            close(e.time * 1000, "left")
    if current:
        close(bounds[last_session][1] * 1000, "session-end")
    db.executemany("INSERT INTO instance_runs(session, kind, name, instance, difficulty, start_ms, end_ms, end_reason) "
                   "VALUES(?,?,?,?,?,?,?,?)", [tuple(r) for r in runs])


def encounters(ev, anchors, db):
    """L9: encounter start/end pairs on the millisecond time axis."""
    open_ = {}
    for e in ev:
        if e.kind != "encounter.state@1":
            continue
        t = ms_of(e, anchors)
        key = (e.session, str(e.f.get("id")))
        if e.f.get("state") == "start":
            open_[key] = (e, t)
        elif e.f.get("state") == "end" and key in open_:
            s, t0 = open_.pop(key)
            db.execute("INSERT INTO encounters(session, id, name, difficulty, size, start_ms, end_ms, success) "
                       "VALUES(?,?,?,?,?,?,?,?)", (e.session, key[1], s.f.get("name"), s.f.get("difficulty"),
                                                    s.f.get("size"), t0, t, 1 if e.f.get("success") else 0))


RECEIPT_SIGN = {"repair-request": -1, "taxi-request": -1, "trainer-request": -1, "vendor-buyback-added": 1,
                "vendor-buyback-request": -1, "quest-reward": 1, "loot-money-message": 1, "loot-money-share": 1}
RECEIPT_CAUSE = {"vendor-buyback-added": "vendor-sale", "vendor-buyback-request": "vendor-buyback"}


def money_tiers(ev, db, economy):
    """Prefer receipts and interaction evidence; use timing alone as the last resort."""
    by_seq = {e.seq: e for e in ev}
    flows = {w["seq"]: w for w in economy["wallet"]}
    claims, wallet_times, loot_signals = defaultdict(list), defaultdict(list), defaultdict(list)
    windows, purchased, buyer_bids = defaultdict(list), defaultdict(list), defaultdict(set)
    seller_mails, seller_invoices, mail_acts = set(), set(), defaultdict(list)
    opened, turnins = {}, []
    for seq, flow in flows.items():
        row = by_seq[seq]
        if row.time is not None:
            wallet_times[row.actor, row.session, flow["net"]].append(row.time)
    for amounts in wallet_times.values():
        amounts.sort()

    for e in ev:
        f, k = e.f, e.kind
        if e.time is None:
            continue
        scope = e.actor, e.session
        if e.actor and e.session and (k in ("item.lootsource@1", "combat.kill@1")
                or (k == "item.action@1" and f.get("kind") == "loot")
                or (k == "economy.interaction@1" and f.get("kind") == "loot" and f.get("state") == "open")):
            loot_signals[scope].append(e.time)
        if k == "economy.receipt@1" and f.get("amount") is not None:
            kind = f["kind"]
            if kind == "repair-request" and f.get("guild"):
                continue
            if kind == "vendor-purchase-request" and f.get("quantity"):
                # the price is that of one stack as the merchant offers it
                packs = max(1, -(-f["quantity"] // max(1, f.get("stack") or 1)))
                claims[scope, -f["amount"] * packs].append((e.time, "vendor-purchase", e.seq))
            elif kind in RECEIPT_SIGN:
                claims[scope, RECEIPT_SIGN[kind] * f["amount"]].append(
                    (e.time, RECEIPT_CAUSE.get(kind, kind), e.seq))
        elif k == "quest.state@1" and f.get("state") == "turned-in" and (f.get("money") or 0) > 0:
            turnins.append(e)
        elif k == "economy.auction@1":
            if f.get("state") == "post-request" and f.get("depositQuote"):
                claims[scope, -f["depositQuote"]].append((e.time, "auction-deposit", e.seq))
            elif f.get("state") == "bid-request" and f.get("bid"):
                claims[scope, -f["bid"]].append((e.time, "auction-bid", e.seq))
            elif f.get("state") == "commodity-quote" and f.get("buyout"):
                claims[scope, -f["buyout"]].append((e.time, "auction-purchase", e.seq))
            elif f.get("state") == "purchased":
                purchased[scope].append((e.time, e.seq))
        elif k == "economy.trade@1" and f.get("state") == "completed":
            offer = by_seq.get(f.get("offer"))
            if offer and "incoming" in offer.f and "outgoing" in offer.f:
                claims[scope, offer.f["incoming"] - offer.f["outgoing"]].append((e.time, "trade", e.seq))
        if k == "economy.mail@1" and f.get("state") in MAIL_ACTS and e.time is not None:
            mail_acts[scope].append(e.time)
        if k == "economy.mail@1" and f.get("state") in ("take-money-request", "take-all-request"):
            mail = by_seq.get(f.get("basis"))
            if mail and mail.f.get("amount"):
                kind = "auction-sale" if f.get("basis") in seller_mails else "mail-collection"
                claims[scope, mail.f["amount"]].append((e.time, kind, e.seq))
        elif k == "economy.invoice@1" and f.get("role") in ("seller", "seller_temp") and f.get("mail") is not None:
            seller_mails.add(f["mail"])
            seller_invoices.add(e.seq)
        elif k == "economy.invoice@1" and f.get("role") == "buyer":
            price = f.get("bid") if (f.get("bid") or 0) > 1 else f.get("buyout")
            if price:
                buyer_bids[scope].add(price)
        elif k == "economy.interaction@1":
            if f.get("state") == "open":
                opened[e.seq] = [e.time, None, f.get("kind"), e.seq, scope]
            elif f.get("state") == "close" and f.get("parent") in opened:
                entry = opened[f["parent"]]
                if entry[4] == scope:
                    entry[1] = e.time
    for o, c, kind, seq, scope in opened.values():
        windows[scope].append((o, c, kind, seq))
    for stamps in mail_acts.values():
        stamps.sort()

    def mailed(scope, t):
        """Up to 0.2.83 the mailbox stayed open until the next loading screen (R4-269): it explains money only
        when the player sent or took something just before."""
        stamps = mail_acts.get(scope, ())
        i = bisect_right(stamps, t + 1)
        return bool(i) and t - stamps[i - 1] <= 15
    for stamps in loot_signals.values():
        stamps.sort()
    for quest in turnins:
        key = (quest.actor, quest.session), quest.f["money"]
        # The turn-in and the dedicated cash receipt can be two observations of the same reward.
        if not any(kind == "quest-reward" and by_seq[ref].kind == "economy.receipt@1"
                   and by_seq[ref].f.get("quest") == quest.f.get("quest") and abs(at - quest.time) <= 3
                   for at, kind, ref in claims[key]):
            claims[key].append((quest.time, "quest-reward", quest.seq))

    # Receipts and windows are projection evidence, never additional wallet changes.
    rows = db.execute("SELECT rowid, seq, time, session, actor, delta FROM money WHERE cause IS NULL").fetchall()
    for rowid, seq, t, session, actor, delta in rows:
        if t is None:
            continue
        scope = actor, session
        cause = quality = evidence = None
        flow = flows.get(seq) or {}
        choices = flow.get("evidence", [])
        contexts = by_seq[seq].f.get("contexts") or ()
        around = [c for c in claims.get((scope, delta), ()) if abs(c[0] - t) <= 3]
        near = []
        for at, kind, ref in around:
            context = by_seq[ref].f.get("context")
            if not contexts or context is None or context in contexts:
                near.append((at, kind, ref))
        # an exact receipt knows better than a window that merely stood open
        near = near or around
        if choices:
            names = sorted({RECEIPT_CAUSE.get(c["kind"], c["kind"]) for c in choices})
            if names == ["mail-collection"] and any(ref in seller_invoices or ref in seller_mails
                    for c in choices for ref in c.get("support") or ()):
                names = ["auction-sale"]
            cause = "+".join(names)
            if len(choices) == 1 and choices[0]["wallet_candidates"] == 1 and flow.get("status") != "ambiguous":
                quality, evidence = "amount-match", choices[0]["source"]
            else:
                quality = "ambiguous-amount"
        elif flow.get("status") == "ambiguous":
            cause, quality = "ambiguous", "ambiguous-amount"
        elif near:
            names = sorted({c[1] for c in near})
            cause = "+".join(names)
            at, _, ref = near[0]
            candidates = wallet_times[actor, session, delta]
            if len(near) == 1 and bisect_right(candidates, at + 3) - bisect_left(candidates, at - 3) == 1:
                quality, evidence = "amount-match", ref
            else:
                quality = "ambiguous-amount"
        else:
            open_now = [w for w in windows.get(scope, ()) if w[0] - 1 <= t and (w[1] is None or t <= w[1] + 3)
                        and t - w[0] <= 3600 and (w[2] != "loot" or delta > 0) and (w[2] != "mail" or delta > 0 or mailed(scope, t))]
            # the window opened last; a mailbox nobody used comes behind every other one
            open_now.sort(key=lambda w: (w[2] != "mail" or mailed(scope, t), w[0]))
            buy = [p for p in purchased.get(scope, ()) if abs(p[0] - t) <= 3]
            if delta < 0 and buy:
                cause, evidence = "auction-purchase", buy[0][1]
                quality = "invoice-match" if -delta in buyer_bids.get(scope, ()) else "event-match"
            elif open_now:
                active = open_now[-1]
                cause, quality, evidence = f"{active[2]}-window", "window", active[3]
            elif delta > 0:
                nearby = loot_signals.get(scope, ())
                i = bisect_right(nearby, t + 1)
                if i and t - nearby[i - 1] <= 5:
                    cause, quality = "loot-money-model", "model"
        if cause:
            db.execute("UPDATE money SET cause = ?, quality = ?, evidence = ? WHERE rowid = ?",
                       (cause, quality, evidence, rowid))
    # Early economy-only sessions did not record the context required for a stronger label.
    full = recorded(ev)
    for rowid, actor, session in db.execute("SELECT rowid, actor, session FROM money WHERE cause IS NULL").fetchall():
        if (actor, session) not in full:
            db.execute("UPDATE money SET cause = 'before-full-recording', quality = 'no-context', "
                       "evidence = NULL WHERE rowid = ?", (rowid,))


def item_id(link):
    m = re.search(r"item:(\d+)", link or "")
    return int(m[1]) if m else None


def prices(ev, db, choice="auto"):
    """L4: every price observation with its source, the time the price was observed and its basis."""
    variants, names, rows = {}, {}, []
    for e in ev:
        f, k = e.f, e.kind
        if k == "item.variant@1":
            variants[e.seq] = f.get("itemID")
        if e.time is None:
            continue
        t = e.time * 1000
        if k == "item.detail@1":
            iid = variants.get(f.get("variant"))
            if iid and f.get("name"):
                names[f["name"]] = iid
            if iid and f.get("sell") is not None:
                rows.append((iid, "vendor", f["sell"], t, t, "vendor-sell-price", e.seq))
        elif k == "price.external@1" and f.get("price"):
            iid = f.get("itemID") or item_id(f.get("item"))
            age = f.get("age")
            observed = t - age * 86400000 if isinstance(age, (int, float)) else None
            basis = f"scan-age-{age}-days" if observed is not None else "scan-age-unknown"
            rows.append((iid, f.get("source"), f["price"], observed, t, basis, e.seq))
        elif k == "auction.seen@1":
            best = {}
            for iid, count, buyout in zip(f.get("items", []), f.get("counts", []), f.get("buyouts", [])):
                if iid and count and buyout:
                    unit = buyout // count if count > 1 and f.get("source") == "list" else buyout
                    best[iid] = min(best.get(iid, unit), unit)
            rows.extend((iid, "own-auction-view", unit, t, t, f"own-view-{f.get('source')}", e.seq) for iid, unit in best.items())
        elif k == "economy.auction@1" and f.get("state") == "post-request" and f.get("quantity"):
            unit = f.get("unitPrice") or (f["buyout"] // f["quantity"] if f.get("buyout") else None)
            if unit:
                rows.append((f.get("itemID") or item_id(f.get("link")), "own-listing", unit, t, t, "own-post", e.seq))
    for e in ev:
        f = e.f
        if e.kind == "economy.invoice@1" and e.time is not None and f.get("quantity"):
            price = f.get("buyout") if (f.get("buyout") or 0) > 1 else f.get("bid")
            iid = names.get(f.get("itemName"))
            if price and iid:
                source = "own-sale" if f.get("role") == "seller" else "own-purchase"
                rows.append((iid, source, price // f["quantity"], e.time * 1000, e.time * 1000, "invoice", e.seq))
    db.executemany("INSERT INTO item_prices VALUES(?,?,?,?,?,?,?)", [r for r in rows if r[0]])
    if choice == "auto":
        present = {r[0] for r in db.execute("SELECT DISTINCT source FROM item_prices")}
        choice = next((s for s in PRICE_SOURCES if s in present), "vendor")
    db.execute("INSERT OR REPLACE INTO settings VALUES('price_source', ?)", (choice,))


def item_changes(ev, db, economy):
    """L16: every measured bag change with its evidence; request-free losses get a labelled model cause."""
    from inventory_history import canonical
    from item_evidence import item_history
    ev = canonical(ev)
    history = item_history(ev, economy)
    variants = {e.seq: e.f.get("itemID") for e in ev if e.kind == "item.variant@1"}
    uses = defaultdict(list)
    turnins = defaultdict(list)
    for e in ev:
        if e.time is None:
            continue
        if e.kind == "item.action@1" and e.f.get("kind") == "use":
            uses[e.session, e.f.get("variant")].append(e.time)
        elif e.kind == "quest.state@1" and e.f.get("state") == "turned-in":
            turnins[e.session].append(e.time)
    out = []
    for r in history["residuals"]:
        kinds = [x["kind"] for x in r["evidence"] if x["kind"] != "loot-message-confirmation"]
        cause, quality = (kinds[0] if len(set(kinds)) == 1 else "+".join(sorted(set(kinds)))) if kinds else None, r["status"]
        if not cause and r["sign"] < 0 and r["time"] is not None:
            if any(abs(t - r["time"]) <= 10 for t in uses.get((r["session"], r["variant"]), ())):
                cause, quality = "used-model", "model"
            elif any(abs(t - r["time"]) <= 5 for t in turnins.get(r["session"], ())):
                cause, quality = "quest-turnin-model", "model"
        out.append((r["batch"], r["time"], r["session"], r["actor"], r["variant"], variants.get(r["variant"]), r["sign"],
                    r["quantity"], r["status"], cause or ("observation-gap" if r["status"] == "reconciled" else "unexplained"),
                    quality, json.dumps(r["evidence"])))
    db.executemany("INSERT INTO item_changes VALUES(?,?,?,?,?,?,?,?,?,?,?,?)", out)
    fifo = history["lots"]
    db.executemany("INSERT INTO stock_lots VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)", (
        (lot["id"], lot["owner"], lot["variant"], variants.get(lot["variant"]), lot["quantity"], lot["remaining"],
         lot["acquired"], lot["batch"], lot["source"], lot["unit_cost"], lot["origin"],
         lot["quality"]["acquired"], lot["quality"]["unit_cost"], lot["acquisition_evidence"])
        for lot in fifo["lots"]
    ))
    db.executemany("INSERT INTO stock_consumptions VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)", (
        (part["lot"], part["batch"], part["time"], part["actor"], part["owner"], part["variant"],
         variants.get(part["variant"]), part["quantity"], part["reason"], part["evidence_status"],
         part["unit_cost"], part["average_unit_cost"], part["method"], part["evidence"])
        for part in fifo["consumptions"]
    ))
    db.executemany("INSERT INTO rolling_stock_costs VALUES(?,?,?,?,?)", (
        (stock["owner"], stock["variant"], variants.get(stock["variant"]), stock["quantity"], stock["average_unit_cost"])
        for stock in fifo["average_stock"]
    ))

    receipts = {e.seq: e.f for e in ev if e.kind == "economy.receipt@1" and e.f.get("kind") == "vendor-buyback-added"}
    allocations = defaultdict(list)
    for flow in economy["wallet"]:
        if flow.get("status") != "reconciled-inference":
            continue
        for allocation in flow["allocations"]:
            if allocation["cause"] == "vendor-buyback-added":
                allocations[allocation["evidence"]].append((flow["seq"], allocation["amount"]))
    proceeds = []
    for receipt, matched in allocations.items():
        fields = receipts.get(receipt, {})
        quantity = fields.get("quantity")
        if len(matched) == 1 and quantity and matched[0][1] > 0 and matched[0][1] == fields.get("amount"):
            wallet, copper = matched[0]
            proceeds.append((receipt, wallet, quantity, copper))
    db.executemany("INSERT INTO vendor_proceeds VALUES(?,?,?,?)", proceeds)
    loot_lot_positions(ev, db, fifo["lots"])
    farm_sales(ev, db, economy, history, fifo, variants, proceeds)


def settled_auction_sales(ev, economy):
    """Deduplicate collected seller invoices and identify the commodity without a listing match."""
    from inventory_history import item_string

    by_seq = {e.seq: e for e in ev}
    names = defaultdict(set)
    registered = {e.f.get("string"): e.seq for e in ev if e.kind == "item.variant@1" and e.f.get("string")}
    variant_ids = set(registered.values())
    matches = defaultdict(list)
    success = defaultdict(list)
    requests = {}
    for e in ev:
        if e.kind == "economy.invoice@1" and e.f.get("role") == "seller":
            matches[e.f.get("mail")].append(e)
        if e.kind == "item.detail@1" and e.f.get("variant") in variant_ids and e.f.get("name"):
            names[e.f["name"]].add(e.f["variant"])
        if e.kind in ("item.variant@1", "economy.auction@1"):
            link = e.f.get("link") or ""
            variant = registered.get(item_string(link))
            _, _, tail = link.partition("|h[")
            label, end, _ = tail.partition("]|h")
            if label and end and variant:
                names[label].add(variant)
        if e.kind == "economy.mail@1":
            if e.f.get("state") in ("take-money-request", "take-all-request"):
                requests[e.seq] = e
            elif e.f.get("state") == "operation-success":
                success[e.f.get("basis")].append(e)

    wallet_matches = defaultdict(list)
    for flow in economy["wallet"]:
        wallet = by_seq.get(flow["seq"])
        if wallet is None or wallet.time is None:
            continue
        if flow.get("status") == "reconciled-inference":
            for allocation in flow["allocations"]:
                if allocation["cause"] == "mail-collection":
                    wallet_matches[allocation["evidence"]].append((wallet, allocation["amount"], "wallet-reconciled"))
        elif flow.get("status") == "candidate" and not flow.get("component_candidates"):
            evidence = flow.get("evidence", [])
            if len(evidence) == 1 and evidence[0]["kind"] == "mail-collection" and evidence[0]["wallet_candidates"] == 1:
                wallet_matches[evidence[0]["source"]].append((wallet, flow["net"], "wallet-amount-match"))

    collected = defaultdict(list)
    for request in requests.values():
        mail = request.f.get("basis")
        if mail not in matches:
            continue
        header = by_seq.get(mail)
        if (header is None or header.kind != "economy.mail@1" or header.f.get("state") != "visible"
                or not header.seq < request.seq or (header.actor, header.session) != (request.actor, request.session)
                or header.f.get("context") != request.f.get("context")):
            continue
        amount = header.f.get("amount")
        if type(amount) is not int or amount <= 0:
            continue
        linked_wallets = [(w, quality) for w, copper, quality in wallet_matches[request.seq]
                          if copper == amount and (w.actor, w.session) == (request.actor, request.session)]
        linked_notices = [e for e in success[request.seq]
                          if e.seq > request.seq and e.time is not None
                          and (e.actor, e.session) == (request.actor, request.session)
                          and e.f.get("context") == request.f.get("context")]
        if len(linked_wallets) == 1:
            w, quality = linked_wallets[0]
            collected[mail].append((request, w.seq, w.time, quality))
        elif not linked_wallets and len(linked_notices) == 1:
            collected[mail].append((request, None, linked_notices[0].time, "mail-operation-success"))

    for mail in sorted(collected):
        if len(collected[mail]) != 1:
            continue
        request, wallet, paid_at, quality = collected[mail][0]
        header = by_seq[mail]
        amount = header.f["amount"]
        invoices = [bill for bill in matches[mail] if header.seq < bill.seq < request.seq
                    and (bill.actor, bill.session) == (header.actor, header.session)]
        signatures = {(b.f.get("itemName"), b.f.get("quantity"), b.f.get("deposit"),
                       b.f.get("commission"), b.f.get("bid"), b.f.get("buyout")) for b in invoices}
        if len(signatures) != 1:
            continue
        name, quantity, deposit, _, _, _ = signatures.pop()
        choices = names.get(name, set())
        if type(quantity) is not int or quantity <= 0 or header.time is None:
            continue
        net = amount - deposit if type(deposit) is int and 0 <= deposit <= amount else None
        variant = next(iter(choices)) if len(choices) == 1 else None
        yield dict(invoice=invoices[0].seq, wallet=wallet, actor=header.actor, variant=variant, name=name,
                   time=header.time, paid_at=paid_at, quantity=quantity, amount=amount, net=net, quality=quality)


def farm_sales(ev, db, economy, history, fifo, variants, vendor_proceeds):
    """Project sale-order FIFO, leaving physical stock and vendor-only reports intact."""
    from stock_lots import build_lots

    settled = list(settled_auction_sales(ev, economy))
    db.executemany("INSERT INTO auction_sales VALUES(?,?,?,?,?,?,?,?,?,?,?,?)", (
        (a["invoice"], a["wallet"], a["actor"], a["variant"], variants.get(a["variant"]), a["name"],
         a["time"], a["paid_at"], a["quantity"], a["amount"], a["net"], a["quality"]) for a in settled
    ))
    auctions = [sale for sale in settled if sale["variant"] is not None]
    replay = build_lots(history, auction_sales=auctions) if auctions else fifo
    sales = {a["invoice"]: ("auction", a["quantity"], a["net"]) for a in auctions}
    sales.update({receipt: ("vendor", quantity, copper) for receipt, _, quantity, copper in vendor_proceeds})
    # Replay lot IDs can change. A stable acquisition key connects them to the official inventory projection.
    origins = {lot["acquisition_evidence"]: lot["id"] for lot in fifo["lots"]
               if lot["id"] == lot["origin"] and lot["acquisition_evidence"] is not None}
    lots = {lot["id"]: lot for lot in replay["lots"]}
    rows = []
    for part in replay["consumptions"]:
        receipt = part["evidence"]
        if receipt not in sales or part["reason"] not in ("auction-sale", "vendor-buyback-added"):
            continue
        channel, quantity, net = sales[receipt]
        lot = lots.get(part["lot"])
        original = lots[lot["origin"]] if lot else {}
        origin = origins.get(original.get("acquisition_evidence"))
        qty = part["quantity"]
        observed_age = None
        if channel == "auction" and origin is not None and lot["acquired"] is not None and part["time"] >= lot["acquired"]:
            observed_age = part["time"] - lot["acquired"]
        rows.append((channel, receipt, origin, qty, None if net is None else net * qty / quantity,
                     None if part["unit_cost"] is None else part["unit_cost"] * qty, observed_age,
                     part["assumed_auction_return"], lot["source"] if lot else None,
                     None if part["average_unit_cost"] is None else part["average_unit_cost"] * qty))
    db.executemany("INSERT INTO farm_sale_parts VALUES(?,?,?,?,?,?,?,?,?,?)", rows)


def loot_lot_positions(ev, db, lots):
    """Attach the position of the same loot opening to the original FIFO lot."""
    sources = {lot["acquisition_evidence"]: lot["id"] for lot in lots
               if lot["source"] in ("loot", "loot-message") and lot["acquisition_evidence"] is not None}
    positions = {}
    actions = {}
    for e in ev:
        context = e.f.get("context")
        if context is None:
            continue
        key = (e.actor, e.session, context)
        if e.seq in sources and e.kind == "item.action@1":
            actions[e.seq] = key
        if e.kind == "item.lootposition@1":
            if key in positions:
                positions[key] = None
                continue
            map_id, x, y = (e.f.get(field) for field in ("map", "mx", "my"))
            positions[key] = None
            if (isinstance(map_id, int) and map_id > 0 and isinstance(x, int) and isinstance(y, int)
                    and 0 <= x <= 1000000 and 0 <= y <= 1000000):
                positions[key] = e.seq, map_id, x / 1000000, y / 1000000
    rows = []
    for action, key in actions.items():
        position = positions.get(key)
        if position is not None and position[0] < action:
            rows.append((sources[action], *position))
    db.executemany("INSERT INTO stock_loot_locations VALUES(?,?,?,?,?)", rows)


def time_budget(ev, db, *, window=None, observed=None):
    """Partition observed session time, with missing movement samples marked unsampled."""
    loading, windows, zones = defaultdict(list), defaultdict(list), defaultdict(list)
    anchors = {e.seq: e.f.get("epoch") or e.time for e in ev if e.kind == "time.anchor@1"}
    start, opened, closed = {}, {}, {}
    for e in ev:
        t = ms_of(e, anchors)
        if t is None:
            continue
        if e.kind == "session.ended@1":
            closed[e.session] = t
        elif e.kind == "world.loading@1":
            if e.f.get("state") == "enabled":
                start[e.session] = t
            elif e.f.get("state") == "disabled" and e.session in start:
                loading[e.session].append((start.pop(e.session), t))
        elif e.kind == "economy.interaction@1":
            if e.f.get("state") == "open":
                opened[e.seq] = (e.session, t, e.f.get("kind"))
            elif e.f.get("state") == "close" and e.f.get("parent") in opened:
                s, t0, kind = opened.pop(e.f["parent"])
                windows[s].append((t0, t, kind))
        elif e.kind == "world.zone@1":
            zones[e.session].append((t, e.f.get("zone"), e.f.get("instanceType")))
    def inside(spans, t):
        return next((kind for a, b, kind in spans if a <= t < b), None)
    def segments():
        bounds = session_bounds(ev) if observed is None else observed
        for session, (start_sec, end_sec) in sorted(bounds.items()):
            lo, hi = start_sec * 1000, end_sec * 1000
            if session in closed:
                hi = closed[session]
            if window is not None:
                start_ms, end_ms = window
                lo = max(lo, start_ms)
                if end_ms is not None:
                    hi = min(hi, end_ms)
            if hi <= lo:
                continue
            samples = db.execute("""SELECT t_ms, speed, flags FROM positions
                                    WHERE session = ? AND t_ms >= ? AND t_ms < ? ORDER BY t_ms""",
                                 (session, lo, hi))
            first = next(samples, None)
            if first is None:
                yield session, lo, hi, "unsampled", None, None
                continue
            if first[0] > lo:
                yield session, lo, first[0], "unsampled", None, None
            load = [(a, b, "loading") for a, b in loading.get(session, ())]
            wins = sorted(windows.get(session, ()))
            zs = zones.get(session, [])
            zi, zone, itype = 0, None, None
            current = None
            for (t, speed, flags), nxt in pairwise(chain((first,), samples, (None,))):
                while zi < len(zs) and zs[zi][0] <= t:
                    zone, itype = zs[zi][1], zs[zi][2]
                    zi += 1
                end = min(nxt[0], t + SAMPLE_CAP_MS) if nxt else min(hi, t + 1000)
                if end <= t:
                    continue
                flags = flags or 0
                win = inside(wins, t)
                if inside(load, t):
                    activity = "loading"
                elif flags & FLAG["dead"]:
                    activity = "dead"
                elif flags & FLAG["taxi"]:
                    activity = "taxi"
                elif flags & FLAG["combat"]:
                    activity = "combat"
                elif win and win != "loot":
                    activity = "window-" + win
                elif win == "loot":
                    activity = "looting"
                elif flags & FLAG["afk"]:
                    activity = "afk"
                elif speed:
                    activity = "moving-mounted" if flags & FLAG["mounted"] else "swimming" if flags & FLAG["swimming"] else "moving"
                else:
                    activity = "standing"
                place = "instance" if itype in INSTANCE_TYPES else "rested-area" if flags & FLAG["resting"] else "world"
                label = [activity, place, zone]
                if current and current[3:] == label and current[2] == t:
                    current[2] = end
                else:
                    if current:
                        yield tuple(current)
                    current = [session, t, end, *label]
                if nxt and nxt[0] > end:
                    yield tuple(current)
                    current = [session, end, nxt[0], "unsampled", place, zone]
            if current:
                yield tuple(current)
                if hi > current[2]:
                    yield session, current[2], hi, "unsampled", current[4], current[5]

    db.executemany("INSERT INTO time_budget VALUES(?,?,?,?,?,?)", segments())


def npc_profile(ev, db, groups=()):
    """L7: what the client said about each NPC kind; groups come from an own list or name tokens later."""
    prof = {}
    for e in ev:
        if e.kind != "combat.unit@1" or not e.f.get("npc"):
            continue
        f = e.f
        p = prof.setdefault(f["npc"], dict(name=None, ctype=None, family=None, cls=None, lo=None, hi=None, model=None,
                                            n=0, first=e.time, last=e.time))
        p["n"] += 1
        p["last"] = e.time
        p["name"] = f.get("name") or p["name"]
        p["ctype"] = f.get("creatureType") or p["ctype"]
        p["family"] = f.get("family") or p["family"]
        p["cls"] = f.get("classification") or p["cls"]
        if isinstance(f.get("level"), int) and f["level"] > 0:
            p["lo"] = min(p["lo"] or f["level"], f["level"])
            p["hi"] = max(p["hi"] or f["level"], f["level"])
    for e in ev:
        if e.kind == "combat.model@1" and e.f.get("npc") in prof:
            prof[e.f["npc"]]["model"] = e.f.get("model")
        elif e.kind == "combat.model@1" and e.f.get("npc"):
            prof[e.f["npc"]] = dict(name=None, ctype=None, family=None, cls=None, lo=None, hi=None,
                                    model=e.f.get("model"), n=0, first=e.time, last=e.time)
    db.executemany("INSERT INTO npc_profile VALUES(?,?,?,?,?,?,?,?,?,?,?)",
                   [(npc, p["name"], p["ctype"], p["family"], p["cls"], p["lo"], p["hi"], p["model"], p["n"],
                     p["first"], p["last"]) for npc, p in prof.items()])
    db.execute("""INSERT OR IGNORE INTO npc_profile(npc, name, sightings)
        SELECT dst_npc, max(dst_name), 0 FROM combatlog WHERE dst_npc IS NOT NULL GROUP BY dst_npc""")
    db.executemany("INSERT INTO npc_groups VALUES(?,?,?)", [(int(g["npc"]), g["group"], g.get("source") or "own-list")
                                                            for g in groups])
    # Units sharing a model with a listed NPC belong to the same group (model evidence).
    db.execute("""INSERT INTO npc_groups SELECT DISTINCT p.npc, g.grp, 'same-model'
        FROM npc_groups g JOIN npc_profile a ON a.npc = g.npc JOIN npc_profile p ON p.model = a.model AND p.npc <> a.npc
        WHERE a.model IS NOT NULL AND g.source <> 'same-model'
          AND NOT EXISTS (SELECT 1 FROM npc_groups x WHERE x.npc = p.npc AND x.grp = g.grp)""")


def gear(ev, db):
    """L17: item level of every equipped item at each equipment snapshot."""
    variants, levels = {}, {}
    for e in ev:
        if e.kind == "item.variant@1":
            variants[e.seq] = e.f.get("itemID")
        elif e.kind == "item.detail@1" and e.f.get("level"):
            iid = variants.get(e.f.get("variant"))
            if iid:
                levels[iid] = e.f["level"]
    client = {}
    for e in ev:
        if e.kind == "character.itemlevels@1" and e.f.get("equipment"):
            client[e.f["equipment"]] = dict(zip(e.f.get("slots", []), e.f.get("levels", [])))
            db.execute("INSERT INTO gear_average VALUES(?,?,?)", (e.f["equipment"],
                       e.f["average"] / 100 if e.f.get("average") else None,
                       e.f["equipped"] / 100 if e.f.get("equipped") else None))
    rows = []
    for e in ev:
        if e.kind == "character.equipment@1":
            own = client.get(e.seq, {})
            for slot, link in zip(e.f.get("slots", []), e.f.get("links", [])):
                iid = item_id(link)
                rows.append((e.time, e.session, e.seq, slot, iid, link, own.get(slot) or levels.get(iid)))
    db.executemany("INSERT INTO gear VALUES(?,?,?,?,?,?,?)", rows)


def seen_and_pvp(ev, db):
    """L5 appearances of seen items, L6 battleground results with the own scoreboard row."""
    for e in ev:
        f = e.f
        if e.kind == "item.appearance@1":
            db.execute("INSERT INTO appearances_seen VALUES(?,?,?,?,?,?,?,?,?)",
                       (e.time, e.session, f.get("item"), f.get("context"), f.get("appearance"), f.get("source"),
                        None if f.get("collected") is None else int(f["collected"]),
                        None if f.get("sourceCollected") is None else int(f["sourceCollected"]), e.seq))
        elif e.kind == "pvp.match@1":
            own = f.get("own")
            def mine(key):
                values = f.get(key) or []
                return values[own - 1] if own and own <= len(values) else None
            damage = f.get("damage") or []
            faction = mine("factions")
            rank = 1 + sum(1 for d in damage if mine("damage") is not None and d > mine("damage")) if own else None
            db.execute("INSERT INTO pvp_matches VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                       (e.seq, e.time, e.session, f.get("instance"), f.get("map"), f.get("winner"), f.get("seconds"),
                        len(f.get("names") or []), faction,
                        None if faction is None or f.get("winner") is None else int(faction == f["winner"]),
                        mine("killingBlows"), mine("honorableKills"), mine("deaths"), mine("honor"), mine("damage"),
                        mine("healing"), rank))


def groups_file(path):
    """Optional CSV npc,group[,source]: the user's or the AI's own grouping, e.g. 285,Murloc."""
    if not path:
        return []
    with Path(path).open(encoding="utf-8", newline="") as f:
        return [r for r in csv.DictReader(f) if (r.get("npc") or "").strip().isdigit() and (r.get("group") or "").strip()]


def quest_kills(ev, db):
    """Match one monster objective increment to a unique, recent journal kill in the same scope."""
    window = 2
    recent = deque(maxlen=2)
    types = OrderedDict()
    progress = {}
    own_or_group = {seq for seq, in db.execute(
        "SELECT seq FROM kills WHERE seq IS NOT NULL AND credit IN ('own', 'group')")}
    rows = []
    scope = None
    for e in ev:
        event_scope = (e.session, e.actor)
        if scope != event_scope or e.kind in ("coverage.gap@1", "journal.recording@1"):
            scope = event_scope
            recent.clear()
            types.clear()
            progress.clear()
        if e.session is None or e.actor is None or e.time is None:
            continue
        f = e.f
        if e.kind == "combat.unit@1" and f.get("guid") and f.get("creatureType"):
            types[f["guid"]] = f["creatureType"]
            types.move_to_end(f["guid"])
            if len(types) > 2048:
                types.popitem(last=False)
        elif e.kind == "combat.kill@1" and e.seq in own_or_group:
            recent.append((e, types.get(f.get("guid"))))
        elif e.kind == "quest.state@1" and f.get("state") in ("accepted", "removed", "turned-in"):
            progress.pop(f.get("quest"), None)
        elif e.kind == "quest.objective@1" and f.get("kind") == "monster":
            quest, objective, have = f["quest"], f["index"], f.get("have")
            objectives = progress.setdefault(quest, {})
            before = objectives.get(objective)
            objectives[objective] = have
            if have is None or before is None or have - before != 1:
                continue
            candidates = [(kill, creature_type) for kill, creature_type in recent if 0 <= e.time - kill.time <= window]
            if len(candidates) == 1:
                kill, creature_type = candidates[0]
                rows.append((e.seq, kill.seq, quest, creature_type, "monster-objective-window"))
    db.executemany("INSERT INTO quest_kill_links VALUES(?,?,?,?,?)", rows)


def derive(ev, db, economy, price_source="auto", groups=(), *, time_window=None, observed=None):
    db.executescript(SCHEMA)
    anchors = {e.seq: e.f.get("epoch") or e.time for e in ev if e.kind == "time.anchor@1"}
    instance_runs(ev, db)
    encounters(ev, anchors, db)
    money_tiers(ev, db, economy)
    prices(ev, db, price_source)
    item_changes(ev, db, economy)
    time_budget(ev, db, window=time_window, observed=observed)
    npc_profile(ev, db, groups)
    quest_kills(ev, db)
    gear(ev, db)
    seen_and_pvp(ev, db)
