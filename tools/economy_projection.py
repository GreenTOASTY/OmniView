"""Private, reproducible Phase-3 projections. Only wallet observations change cash."""
from collections import Counter, defaultdict
from dataclasses import dataclass
from hashlib import sha256
from itertools import combinations
import re
from characters import Characters
from journal_archive import REMOVED, kept_contract, packed, require
from repeats import full


@dataclass(slots=True)
class Event:
    seq: int
    kind: str
    time: int | None
    session: int
    actor: int
    f: dict


def events(catalog, rows, *, kinds=None):
    fields = {k: [spec.split(":")[0] for spec in v["fields"]] for k, v in catalog.items()}
    people = Characters()      # R4-192: a character with several numbers is one
    for seq, (kind, at, session, actor, *values) in enumerate(full(rows), 1):
        if kind in ("identity.actor@1", "identity.observed@1"):
            people.add(seq if kind == "identity.actor@1" else actor, dict(zip(fields[kind], values)))
        if kind == REMOVED or kinds is not None and kind not in kinds:
            continue
        yield Event(seq, kind, None if at is False else at, session, people.of(actor),
                    {k: v for k, v in zip(fields[kind], values) if v is not None})


def checkpoint(catalog, rows, prior):
    limit = prior.get("sequence", 0)
    require(len(rows) >= limit, "The journal is shorter than its confirmed position")
    old_types = prior.get("types", {})
    require(kept_contract(old_types, catalog), "Recorded field layout changed")
    digest = sha256()
    for seq, row in enumerate(rows, 1):
        digest.update(packed(row))
        digest.update(b"\n")
        if seq == limit:
            require(digest.hexdigest() == prior["digest"], "Recorded history changed")
    return {"sequence": len(rows), "digest": digest.hexdigest(), "types": catalog}


def check_links(records):
    """Check semantic links of persisted observations in addition to the generic archive schema."""
    issues=[]
    known={row.seq:row for row in records}
    for row in records:
        if not row.kind.startswith("economy."): continue
        def target(ref):
            return known.get(ref) if type(ref) is int and 0<ref<row.seq else None
        session=target(row.session)
        if not session or session.kind!="session.started@1" or session.actor!=row.actor:
            issues.append([row.seq,"session-actor"])
        fields=row.f
        expected={"context":"interaction","counterparty":"identity.actor","offer":"trade","mail":"mail"}
        for field in ("context","counterparty","offer","mail","parent","basis","previous"):
            if field not in fields: continue
            parent=target(fields[field])
            if field=="counterparty":
                valid=parent and parent.kind=="identity.actor@1"
            else:
                valid=parent and parent.actor==row.actor and parent.session==row.session
                if valid and field in expected:
                    valid=parent.kind=="economy."+expected[field]+"@1"
            if not valid: issues.append([row.seq,"invalid-"+field])
        for ref in fields.get("contexts",[]):
            ctx=target(ref)
            if not ctx or ctx.kind!="economy.interaction@1" or ctx.session!=row.session or ctx.actor!=row.actor:
                issues.append([row.seq,"invalid-interaction"])
    return issues


WALLET_TYPES = {"economy.baseline@1", "economy.delta@1", "economy.gap@1"}


def valid_delta(previous, fields):
    return (previous == (fields["previous"], fields["before"])
            and fields["after"] - fields["before"] == fields["delta"]
            and fields["delta"] != 0 and min(fields["before"], fields["after"]) >= 0)


def opening_wallets(catalog, rows, selected):
    """Confirm the opening balance of sessions that continue across an export boundary."""
    first = {}
    for entry in selected:
        if entry.kind in WALLET_TYPES:
            first.setdefault((entry.actor, entry.session), entry)
    pending = {key: entry.seq for key, entry in first.items() if entry.kind == "economy.delta@1"}
    if not pending:
        return {}
    opening, known = {}, {}
    for entry in events(catalog, rows, kinds=WALLET_TYPES):
        key = entry.actor, entry.session
        target = pending.get(key)
        if target is None:
            continue
        prior = known.get(key)
        if entry.seq == target:
            pending.pop(key)
            if prior and valid_delta(prior[:2], entry.f):
                opening[key] = prior
            if not pending:
                break
        elif entry.kind == "economy.baseline@1":
            known[key] = entry.seq, entry.f["amount"], entry.seq
        elif entry.kind == "economy.delta@1" and prior and valid_delta(prior[:2], entry.f):
            known[key] = entry.seq, entry.f["after"], prior[2]
        else:
            known.pop(key, None)
    return opening


def project(records, *, opening=None):
    records = list(records)
    by_seq = {r.seq: r for r in records}
    items = defaultdict(list)
    invoices = defaultdict(list)
    mail_success=defaultdict(list)
    stock = defaultdict(list)
    evidence = defaultdict(list)
    wallets, deltas, known_balance = {}, [], {}
    flows, gaps, issues, proposals, transfers, auctions = [], [], [], [], [], defaultdict(list)
    terminal, repeated, costs, diag = {}, [], [], Counter()
    coverage, timing, wallet_keys = Counter(), {}, defaultdict(list)
    cash = 0
    active_section, section = {}, {}
    for key, (seq, amount, baseline) in (opening or {}).items():
        wallets[key] = (seq, amount)
        active_section[key] = baseline

    def linked(seq, kind, state=None):
        row = by_seq.get(seq)
        if row and row.kind == "economy." + kind + "@1" and (state is None or row.f.get("state") == state):
            return row

    def claim(row, amount, kind, context=None, extra=None):
        if amount and row.time is not None:
            proposals.append((row, amount, kind, context, extra or []))

    for r in records:
        f, k = r.f, r.kind
        coverage[k] += 1
        key = (r.actor, r.session)
        if k == 'economy.baseline@1': active_section[key] = r.seq
        if k == 'economy.gap@1': active_section.pop(key,None)
        section[r.seq] = active_section.get(key)
        if k.startswith("economy.") and (not r.actor or not r.session):
            issues.append([r.seq, "missing-context"])
        if k == "economy.baseline@1":
            prior = known_balance.get(r.actor)
            if prior is not None and prior != f["amount"]:
                gaps.append([r.seq, f["amount"] - prior])
            wallets[key] = (r.seq, f["amount"])
            known_balance[r.actor] = f["amount"]
        elif k == "economy.delta@1":
            if not valid_delta(wallets.get(key), f):
                issues.append([r.seq, "wallet-chain"])
                wallets.pop(key, None)
                continue
            wallets[key] = r.seq, f["after"]
            known_balance[r.actor] = f["after"]
            cash += f["delta"]
            deltas.append(r)
            if r.time is not None:
                wallet_keys[section[r.seq], f["delta"], r.time].append(r)
        elif k == "economy.gap@1":
            wallets.pop(key, None)
        elif k == "economy.stock@1":
            if f["after"] - f["before"] != f["delta"]:
                issues.append([r.seq, "stock-equation"])
            elif r.time is not None:
                stock[section[r.seq], f["context"], f["item"], f["delta"], r.time].append(r.seq)
        elif k == "economy.item@1":
            items[f["parent"]].append(f)
        elif k == "economy.mail@1" and f["state"]=="operation-success" and f.get("basis"):
            mail_success[f["basis"]].append(r.seq)
        elif k == "economy.invoice@1":
            invoices[f["mail"]].append(r)
            costs.append({"evidence":r.seq,"role":f["role"],"deposit":f.get("deposit"),
                          "commission":f.get("commission"),"wallet_effect":0})
        elif k == "economy.auction@1" and f.get("auctionID",0)>0:
            a = (r.actor, f["auctionID"])
            auctions[a].append(r.seq)
            if f["state"] in ("created","cancelled","expired","purchased"):
                signature = (*a,f["state"])
                if signature in terminal:
                    repeated.append([terminal[signature],r.seq])
                else:
                    terminal[signature]=r.seq
        elif k == "economy.diagnostic@1":
            diag[f["source"] + "/" + f["reason"]] += f.get("count",1)
        elif k == "economy.performance@1":
            t=timing.setdefault(f["signal"],{"calls":0,"totalUs":0,"maxUs":0})
            t["calls"]+=f["calls"]
            t["totalUs"]+=f["totalUs"]
            t["maxUs"]=max(t["maxUs"],f["maxUs"])

    def manifest(seq):
        if by_seq[seq].f.get('itemsComplete') is not True: return None
        parts = items[seq]
        if any("link" not in p or "quantity" not in p for p in parts):
            return None
        quantities=Counter()
        for p in parts: quantities[p["link"]]+=p["quantity"]
        return tuple(sorted(quantities.items()))

    sends, received = [], defaultdict(list)
    for r in records:
        f, k = r.f, r.kind
        ctx=f.get("context")
        if k == "economy.receipt@1":
            kind, amount = f["kind"], f.get("amount")
            if amount is None: continue
            if kind in ("vendor-buyback-added","vendor-buyback-request","vendor-purchase-request","merchant-use-refund-quote"):
                qty=f.get("quantity")
                if kind=="vendor-purchase-request":
                    if f.get("stack")!=1 or f.get("extended") is not False: continue
                    if qty is None: continue
                    amount=amount*qty
                if f.get("item") and qty and r.time is not None:
                    sign=-1 if kind in ("vendor-buyback-added","merchant-use-refund-quote") else 1
                    supporting=[seq for t in range(r.time-3,r.time+4)
                                for seq in stock.get((section[r.seq],ctx,f["item"],sign*qty,t),())]
                    claim(r, -sign*amount, kind,ctx,supporting)
            elif kind in ("quest-reward","loot-money-message","loot-money-share"): claim(r,amount,kind)
            elif kind in ("trainer-request","taxi-request") or (kind=="repair-request" and f.get("guild") is not True):
                claim(r,-amount,kind,ctx)
        elif k=="economy.auction@1":
            if f["state"]=="post-request" and f.get("depositQuote"):
                claim(r,-f["depositQuote"],"deposit-quote",ctx)
            if f["state"]=="bid-request" and f.get("bid"):
                claim(r,-f["bid"],"bid-request",ctx)
        elif k=="economy.trade@1" and f["state"]=="completed":
            offer=linked(f.get("offer"),"trade","offer")
            if offer and offer.f.get("context")==ctx and "incoming" in offer.f and "outgoing" in offer.f:
                claim(r,offer.f["incoming"]-offer.f["outgoing"],"trade",ctx,[offer.seq])
        elif k=="economy.mail@1":
            if f["state"]=="sent":
                req=linked(f.get("basis"),"mail","send-request")
                draft=req and linked(req.f.get("basis"),"mail","draft")
                if not draft or draft.f.get("context")!=ctx or req.f.get("context")!=ctx: continue
                if any((e.actor,e.session)!=(r.actor,r.session) for e in (req,draft)): continue
                d=draft.f
                # Forever's GetSendMailPrice includes attached gold in the quoted wallet debit.
                total, attached = d.get("postage"), d.get("amount")
                fee = None
                if total is not None and attached is not None and total >= attached:
                    fee = total - attached
                    claim(r,-total,"mail-sent",ctx,[req.seq,draft.seq])
                peer=req.f.get("counterparty")
                if peer:
                    attachments=manifest(draft.seq)
                    sends.append((r,peer,d.get("amount"),d.get("cod"),attachments,fee))
            elif f["state"]=="visible" and f.get("counterparty"):
                received[f["counterparty"],r.actor,f.get("amount"),f.get("cod"),manifest(r.seq)].append(r)
            elif f["state"] in ("take-money-request","take-all-request","take-item-request"):
                mail=linked(f.get("basis"),"mail","visible")
                if not mail or mail.f["context"]!=ctx: continue
                m=mail.f
                if f["state"]!="take-item-request" and m.get("amount"):
                    claim(r,m["amount"],"mail-collection",ctx,[mail.seq]+[inv.seq for inv in invoices[mail.seq]]+mail_success[r.seq])
                if f["state"]!="take-money-request" and m.get("cod"):
                    claim(r,-m["cod"],"cash-on-delivery",ctx,[mail.seq]+mail_success[r.seq])

    for r,peer,amount,cod,parts,postage in sends:
        matches=[]
        if amount is not None and cod is not None and parts is not None and (amount or parts):
            matches=[m.seq for m in received[r.actor,peer,amount,cod,parts] if m.seq>r.seq]
        transfers.append({"sent":r.seq,"from":r.actor,"to":peer,"gold_in_transit_at_send":amount,
                          "postage_quote":postage,"items":parts,"inbox_candidates":matches,"internal_profit":0})
    nearby, wallet_times = defaultdict(list), defaultdict(list)
    for w in deltas:
        if w.time is not None: wallet_times[section[w.seq],w.time].append(w.seq)
    for row,amount,kind,ctx,extra in proposals:
        if section[row.seq] is None: continue
        if (kind in ("trade","quest-reward","mail-sent","loot-money-message","loot-money-share")
                or (kind=="repair-request" and row.f.get("guild") is False)
                or (kind.startswith("vendor-") and len(extra)==1)):
            nearby[section[row.seq],row.time].append((row.seq,amount,kind,ctx,tuple(extra)))
        matches=[w for t in range(row.time-3,row.time+4) for w in wallet_keys.get((section[row.seq],amount,t),())
                 if ctx is None or ctx in w.f.get("contexts",[])]
        for w in matches:
            evidence[w.seq].append({"source":row.seq,"kind":kind,"support":extra,"wallet_candidates":len(matches)})
    for r in deltas:
        choices=evidence[r.seq]
        status="unknown" if not choices else ("candidate" if len(choices)==1 and choices[0]["wallet_candidates"]==1 else "ambiguous")
        allocation, alternatives = [], []
        if status=="candidate":
            choice=choices[0]
            supported=(choice["kind"] in ("quest-reward","trade","mail-sent","loot-money-message","loot-money-share") or
                       choice["kind"].startswith("vendor-") and len(choice["support"])==1 or
                       choice["kind"] in ("mail-collection","cash-on-delivery") and len(mail_success[choice["source"]])==1)
            if supported:
                status="reconciled-inference"
                allocation=[{"cause":choice["kind"],"amount":r.f["delta"],"evidence":choice["source"]}]
        if r.time is not None:
            times=range(r.time-3,r.time+4)
            components=[c for t in times for c in nearby.get((section[r.seq],t),())
                        if c[3] is None or c[3] in r.f.get("contexts",())]
            # Require a unique wallet window for every included receipt, in both directions.
            if 1<len(components)<=8:
                isolated=all(sum(len(wallet_times.get((section[r.seq],t),()))
                                 for t in range(by_seq[c[0]].time-3,by_seq[c[0]].time+4))==1 for c in components)
                fits=[parts for size in range(2,len(components)+1) for parts in combinations(components,size)
                      if sum(c[1] for c in parts)==r.f["delta"] and
                      sum(len(c[4]) for c in parts)==len({ref for c in parts for ref in c[4]})] if isolated else []
                alternatives=[[c[0] for c in parts] for parts in fits]
                if len(fits)==1 and not choices:
                    status="reconciled-inference"
                    allocation=[{"cause":c[2],"amount":c[1],"evidence":c[0]} for c in fits[0]]
                elif fits:
                    status,allocation="ambiguous",[]
            elif len(components)>8 and allocation:
                status,allocation="ambiguous",[]
        flows.append({"seq":r.seq,"net":r.f["delta"],"status":status,"allocations":allocation,
                      "unallocated":r.f["delta"]-sum(a["amount"] for a in allocation),"evidence":choices,
                      "component_candidates":alternatives})
    indexed = defaultdict(dict)
    for (actor, auction_id), observations in auctions.items():
        for seq in observations:
            f=by_seq[seq].f
            label=re.search(r"\|h\[([^\]]+)\]\|h",f.get("link",""))
            if label and "quantity" in f: indexed[actor,label[1],f["quantity"]].setdefault(auction_id,seq)
    for component in costs:
        bill=by_seq[component["evidence"]]
        header=linked(bill.f.get("mail"),"mail","visible")
        if not header or bill.f.get("role")!="seller": continue
        c, h=bill.f,header.f
        released=[price for price in {c.get("bid"),c.get("buyout")} if price is not None and price>0
                  and all(isinstance(n,int) for n in (c.get("deposit"),c.get("commission"),h.get("amount")))
                  and price+c["deposit"]-c["commission"]==h["amount"]]
        if len(released)==1:
            component.update(gross_reconciled=released[0], deposit_return_in_receivable=c["deposit"],receivable=h["amount"])
        candidates=[]
        for auction_id, first_match in indexed.get((bill.actor,c.get("itemName"),c.get("quantity")),{}).items():
            if first_match>=bill.seq: continue
            history=[by_seq[n] for n in auctions[bill.actor,auction_id] if n<bill.seq]
            if history and not any(e.f["state"] in ("expired","cancelled") for e in history):
                candidates.append({"id":auction_id,"first_observed":history[0].seq,"invoice_observed":bill.seq})
        component["auction_candidates"]=sorted(candidates,key=lambda x:x["id"])
    return {"rules":4,"cashflow_copper":cash,"wallet":flows,"unobserved_changes":gaps,
            "integrity_errors":issues,"diagnostics":dict(diag),"observations":dict(coverage),"performance":timing,
            "internal_transfers":transfers,"invoice_components":costs,"repeated_auction_signals":repeated,
            "auction_lifecycles":[{"actor":a,"auctionID":i,"events":v} for (a,i),v in auctions.items()]}
