#!/usr/bin/env python3
"""Google Play store preparation for pelvicfloortrainer (com.roidnet.pelvicfloortrainer).

Modes (explicit, never chained):
  inspect  Read-only: details, listings, image counts per language/type,
           tracks, bundles, subscriptions + one-time products, edit
           validate. Creates a throwaway edit and deletes it; commits
           nothing and writes no product.
  apply-products
           Monetization products ONLY, outside any edit: create/update
           + activate the four Pro subscriptions (weekly/monthly/
           yearly/yearly_discount) and verify the two lifetime
           one-time products. This path never creates an edit, never
           touches listings/images/tracks and never commits, so it
           cannot send anything for review on this auto-send app.
  apply    Listings/images ONLY (no products). Upload the store listing from fastlane/metadata/android
           (title/short/full + release notes) and the images (icon,
           featureGraphic, 8 phoneScreenshots per language), then commit
           the edit with changesNotSentForReview=true EXPLICITLY.
           Preparation only: this never sends changes for review and
           never creates or touches a production release. If Play rejects
           the parameter because this app is set to auto-send, apply
           ABORTS and discards the edit instead of committing without it
           (unlike a release upload, preparation must not send review).
           Release notes are written onto the existing internal-track
           draft release only (same versionCodes/status/name, notes
           replaced); if there is no internal release, notes are skipped
           with a loud warning, not invented onto production.
           Read-back after commit prints listing + image counts and the
           track state, and fails loudly if counts are short.

Idempotent: listings are PUT with the repo text; each image type is
deleted-then-uploaded inside the same edit, so a re-run converges to
exactly the repo set (1 icon, 1 featureGraphic, 8 phoneScreenshots).

Auth: PLAY_SA_JSON env (the workflow maps secrets.FIREBASE_SA_JSON, the
shared roidnet-ci service account, onto it). Contents never printed.
"""
import csv
import glob
import hashlib
import json
import os
import sys

from google.auth.transport.requests import AuthorizedSession
from google.oauth2 import service_account

PKG = os.environ.get("PACKAGE_NAME", "com.roidnet.pelvicfloortrainer")
BASE = ("https://androidpublisher.googleapis.com/androidpublisher/v3"
        "/applications/" + PKG)
UPLOAD = ("https://androidpublisher.googleapis.com/upload/androidpublisher"
          "/v3/applications/" + PKG)
META = "fastlane/metadata/android"
# Play language -> repo folder (identical names in this repo).
LOCALES = ("en-US", "ar", "tr-TR")
IMAGE_TYPES = ("icon", "featureGraphic", "phoneScreenshots")
PRODUCTS = {"pro_lifetime": 59.99, "pro_lifetime_discount": 39.99}
# Unified product model (Muhammad, 2026-12-18). Play productIds are the
# bare suffixes, exactly like the existing lifetime products. Base plan
# ids are the fleet names; RevenueCat references them as
# "<productId>:<basePlanId>" for Play subscriptions.
SUBSCRIPTIONS = {
    "pro_weekly": {"period": "P1W", "usd": 2.99, "base_plan": "weekly",
                   "en": ("Pro Weekly", "Weeks 3-12 and report open, ads removed. "
                          "Renews every week."),
                   "ar": ("Pro أسبوعي", "الأسابيع 3-12 والتقرير مفتوحة وبدون إعلانات. "
                          "يتجدد كل أسبوع.")},
    "pro_monthly": {"period": "P1M", "usd": 6.99, "base_plan": "monthly",
                    "en": ("Pro Monthly", "Weeks 3-12 and report open, ads removed. "
                           "Renews every month."),
                    "ar": ("Pro شهري", "الأسابيع 3-12 والتقرير مفتوحة وبدون إعلانات. "
                           "يتجدد كل شهر.")},
    "pro_yearly": {"period": "P1Y", "usd": 29.99, "base_plan": "yearly",
                   "en": ("Pro Yearly", "Weeks 3-12 and report open, ads removed. "
                          "Renews every year."),
                   "ar": ("Pro سنوي", "الأسابيع 3-12 والتقرير مفتوحة وبدون إعلانات. "
                          "يتجدد كل سنة.")},
    "pro_yearly_discount": {
        "period": "P1Y", "usd": 19.99, "base_plan": "yearly-discount",
        "en": ("Pro Yearly Discount", "Same Pro for a year at a lower "
               "price. Renews every year."),
        "ar": ("خصم Pro سنوي", "Pro نفسه لسنة بسعر أقل. يتجدد كل سنة.")},
}
FAILURES = []


def fail(msg):
    print("FAIL", msg, flush=True)
    FAILURES.append(msg)


def session():
    raw = os.environ.get("PLAY_SA_JSON", "").strip()
    if not raw:
        raise SystemExit("PLAY_SA_JSON env is empty; the workflow must map "
                         "secrets.FIREBASE_SA_JSON (roidnet-ci SA) onto it")
    creds = service_account.Credentials.from_service_account_info(
        json.loads(raw),
        scopes=["https://www.googleapis.com/auth/androidpublisher"])
    return AuthorizedSession(creds)


def show(label, resp, limit=1500):
    print(label, resp.status_code, "" if resp.ok else resp.text[:limit],
          flush=True)
    return resp


def new_edit(s):
    r = show("EDIT create", s.post(BASE + "/edits", json={}))
    if not r.ok:
        raise SystemExit("could not create a Play edit; see error above")
    return r.json()["id"]


def read_text(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read().strip()


def repo_listing(lang):
    folder = os.path.join(META, lang)
    listing = {
        "language": lang,
        "title": read_text(os.path.join(folder, "title.txt")),
        "shortDescription": read_text(
            os.path.join(folder, "short_description.txt")),
        "fullDescription": read_text(
            os.path.join(folder, "full_description.txt")),
    }
    limits = {"title": 30, "shortDescription": 80, "fullDescription": 4000}
    for field, cap in limits.items():
        if not 0 < len(listing[field]) <= cap:
            raise SystemExit(
                f"{lang} {field} is {len(listing[field])} chars; Play "
                f"allows 1-{cap}. Fix the repo file, do not truncate here.")
    return listing


def repo_images(lang):
    folder = os.path.join(META, lang, "images")
    images = {
        "icon": [os.path.join(folder, "icon.png")],
        "featureGraphic": [os.path.join(folder, "featureGraphic.png")],
        "phoneScreenshots": sorted(
            glob.glob(os.path.join(folder, "phoneScreenshots", "*.png"))
            or glob.glob(os.path.join(folder, "phoneScreenshots",
                                      "designed", "*.png"))),
    }
    for kind, files in images.items():
        for path in files:
            if not os.path.isfile(path):
                raise SystemExit(f"missing repo image {path}")
    if len(images["phoneScreenshots"]) != 8:
        raise SystemExit(
            f"{lang} phoneScreenshots: {len(images['phoneScreenshots'])} "
            "files in repo, want exactly 8")
    return images


def release_notes():
    notes = []
    for lang in LOCALES:
        path = os.path.join(META, lang, "changelogs", "default.txt")
        if not os.path.isfile(path):
            path = os.path.join(META, lang, "changelogs", "2.txt")
        text = read_text(path)
        if not 0 < len(text) <= 500:
            raise SystemExit(
                f"release notes {lang} are {len(text)} chars; Play allows "
                "1-500. Shorten the changelog file.")
        notes.append({"language": lang, "text": text})
        print("NOTE", lang, len(text), "chars from", path, flush=True)
    return notes


def image_counts(s, eid, tag):
    counts = {}
    for lang in LOCALES:
        for kind in IMAGE_TYPES:
            r = s.get(f"{BASE}/edits/{eid}/listings/{lang}/{kind}")
            n = len(r.json().get("images", [])) if r.ok else -1
            counts[(lang, kind)] = n
            print(tag, "IMAGES", lang, kind, n, flush=True)
    return counts


def read_state(s, eid, tag):
    d = s.get(f"{BASE}/edits/{eid}/details")
    print(tag, "DETAILS", d.status_code,
          json.dumps(d.json())[:800] if d.ok else d.text[:500], flush=True)
    lst = s.get(f"{BASE}/edits/{eid}/listings")
    print(tag, "LISTINGS", lst.status_code, flush=True)
    if lst.ok:
        for item in lst.json().get("listings", []):
            print(tag, "LISTING", item.get("language"),
                  "title=", repr(item.get("title")),
                  "short_len=", len(item.get("shortDescription") or ""),
                  "full_len=", len(item.get("fullDescription") or ""),
                  "full_sha=", hashlib.sha256(
                      (item.get("fullDescription") or "")
                      .encode("utf-8")).hexdigest()[:12], flush=True)
    counts = image_counts(s, eid, tag)
    tr = s.get(f"{BASE}/edits/{eid}/tracks")
    print(tag, "TRACKS", tr.status_code, flush=True)
    tracks = tr.json().get("tracks", []) if tr.ok else []
    for track in tracks:
        print(tag, "TRACK", track.get("track"),
              [(x.get("status"), x.get("versionCodes"), x.get("name"),
                [(n.get("language"), len(n.get("text") or ""))
                 for n in x.get("releaseNotes", [])])
               for x in track.get("releases", [])], flush=True)
    b = s.get(f"{BASE}/edits/{eid}/bundles")
    print(tag, "BUNDLES", b.status_code,
          [x.get("versionCode") for x in b.json().get("bundles", [])]
          if b.ok else b.text[:300], flush=True)
    return counts, tracks


def money(currency, value):
    units = int(value)
    nanos = int(round((value - units) * 1_000_000_000))
    if nanos >= 1_000_000_000:
        units, nanos = units + 1, nanos - 1_000_000_000
    out = {"currencyCode": currency, "units": str(units)}
    if nanos:
        out["nanos"] = nanos
    return out


def money_value(price):
    if not price:
        return None
    return int(price.get("units", "0")) + price.get("nanos", 0) / 1e9


ZERO_DECIMAL = ("JPY", "KRW", "VND", "IDR", "CLP", "COP", "HUF", "TWD",
                "XOF", "XAF", "ISK", "UGX", "PYG", "KHR", "LAK", "MMK")


def scaled(price, factor):
    """Scale a regional price by the USD ratio, snapped like the fleet
    pricing script (zero-decimal currencies rounded, .99 endings)."""
    if factor == 1.0:
        return price
    value = money_value(price) * factor
    if price["currencyCode"] in ZERO_DECIMAL:
        value = (round(value / 100) * 100 if value >= 10000 else
                 round(value / 10) * 10 if value >= 1000 else round(value))
    elif value >= 10:
        value = round(value) - 0.01
    else:
        value = round(value, 2)
    return money(price["currencyCode"], max(value, 0.01))


def read_products(s, tag, verify=False):
    """Lifetime one-time products: print state + US price; with verify,
    a missing/inactive/wrong-price product is a failure (they already
    exist ACTIVE; preparation verifies, it does not recreate them)."""
    for name, usd in PRODUCTS.items():
        r = s.get(f"{BASE}/oneTimeProducts/{name}")
        if not r.ok:
            print(tag, "PRODUCT", name, r.status_code, r.text[:300],
                  flush=True)
            if verify:
                fail(f"one-time product {name} read -> {r.status_code}")
            continue
        options = r.json().get("purchaseOptions", [])
        if verify and not options:
            fail(f"one-time product {name} has no purchase options")
        for po in options:
            regs = po.get("regionalPricingAndAvailabilityConfigs", [])
            us = [c for c in regs if c.get("regionCode") == "US"]
            price = (us[0].get("price") if us else None) or {}
            print(tag, "PRODUCT", name, po.get("purchaseOptionId"),
                  po.get("state"), "regions=", len(regs),
                  "US=", money_value(price), price.get("currencyCode"),
                  "want_usd=", usd, flush=True)
            if verify:
                if "ACTIVE" not in str(po.get("state")):
                    fail(f"one-time product {name} purchase option "
                         f"{po.get('purchaseOptionId')} state "
                         f"{po.get('state')}, want ACTIVE")
                if money_value(price) is None or \
                        abs(money_value(price) - usd) > 0.005:
                    fail(f"one-time product {name} US price "
                         f"{money_value(price)}, want {usd}")


TR_TITLES = {"Pro Weekly": "Pro Haftalık", "Pro Monthly": "Pro Aylık",
             "Pro Yearly": "Pro Yıllık",
             "Pro Yearly Discount": "Pro Yıllık İndirim"}

def sub_listings(spec):
    en_title, en_desc = spec["en"]
    return [{"languageCode": lang, "title": title,
             "description": desc, "benefits": []}
            for lang, title, desc in (
                ("en-US", en_title, en_desc),
                ("ar", spec["ar"][0], spec["ar"][1]),
                ("tr-TR", TR_TITLES.get(en_title, en_title),
                 "3-12. haftalar ve rapor açık, reklamsız."))]


def print_subscription(tag, sub):
    for bp in sub.get("basePlans", []):
        regs = {c["regionCode"]: c.get("price")
                for c in bp.get("regionalConfigs", [])}
        other = bp.get("otherRegionsConfig") or {}
        print(tag, "SUBSCRIPTION", sub.get("productId"),
              "basePlan=", bp.get("basePlanId"), "state=", bp.get("state"),
              "period=", (bp.get("autoRenewingBasePlanType") or {})
              .get("billingPeriodDuration"),
              "regions=", len(regs), "US=", money_value(regs.get("US")),
              "otherUSD=", money_value(other.get("usdPrice")),
              "listings=", [(x.get("languageCode"), x.get("title"))
                            for x in sub.get("listings", [])], flush=True)


def read_subscriptions(s, tag):
    """Live state of the four target subscriptions (missing = printed,
    not an error: inspect must show what apply-products would create)."""
    found = {}
    for pid, spec in SUBSCRIPTIONS.items():
        r = s.get(f"{BASE}/subscriptions/{pid}")
        if r.status_code == 404:
            print(tag, "SUBSCRIPTION", pid, "MISSING want period=",
                  spec["period"], "usd=", spec["usd"], "basePlan=",
                  spec["base_plan"], flush=True)
            continue
        if not r.ok:
            print(tag, "SUBSCRIPTION", pid, r.status_code, r.text[:300],
                  flush=True)
            continue
        found[pid] = r.json()
        print_subscription(tag, r.json())
    return found


def regions_version(s, existing):
    """regionsVersion for create/patch: reuse the live one from an
    existing subscription or lifetime product; never invent silently."""
    for sub in existing.values():
        version = (sub.get("regionsVersion") or {}).get("version")
        if version:
            print("REGIONS_VERSION from live subscription", version,
                  flush=True)
            return version
    r = s.get(f"{BASE}/oneTimeProducts/pro_lifetime")
    if r.ok:
        version = (r.json().get("regionsVersion") or {}).get("version")
        if version:
            print("REGIONS_VERSION from live pro_lifetime", version,
                  flush=True)
            return version
    # No live product yet: ask Play's own price conversion which
    # regions version its prices belong to. The old 2022/01 fallback
    # rejected converted prices (AR expected USD, conversion gave ARS).
    r = s.post(f"{BASE}/pricing:convertRegionPrices",
               json={"price": money("USD", 2.99)})
    if r.ok:
        version = (r.json().get("regionVersion") or {}).get("version")
        if version:
            print("REGIONS_VERSION from convertRegionPrices", version,
                  flush=True)
            return version
    print("WARN no live regionsVersion found; falling back to 2022/01",
          flush=True)
    return "2022/01"


def converted_prices(s, usd):
    """Regional prices for a USD base price via Play's own conversion,
    so every region is priced (not US-only)."""
    r = s.post(f"{BASE}/pricing:convertRegionPrices",
               json={"price": money("USD", usd)})
    show(f"CONVERT_PRICES usd={usd}", r)
    if not r.ok:
        return None, None
    data = r.json()
    regional = [{"regionCode": code, "newSubscriberAvailability": True,
                 "price": cfg["price"]}
                for code, cfg in sorted(
                    (data.get("convertedRegionPrices") or {}).items())]
    # The US region must be the exact USD price, whatever conversion says.
    for cfg in regional:
        if cfg["regionCode"] == "US":
            cfg["price"] = money("USD", usd)
    if not any(c["regionCode"] == "US" for c in regional):
        regional.append({"regionCode": "US",
                         "newSubscriberAvailability": True,
                         "price": money("USD", usd)})
    other = dict(data.get("convertedOtherRegionsPrice") or {})
    other["usdPrice"] = money("USD", usd)
    other["newSubscriberAvailability"] = True
    print("CONVERTED regions=", len(regional), "otherUSD=",
          money_value(other.get("usdPrice")), "otherEUR=",
          money_value(other.get("eurPrice")), flush=True)
    return regional, other


def desired_base_plan(s, spec):
    regional, other = converted_prices(s, spec["usd"])
    if regional is None:
        return None
    return {"basePlanId": spec["base_plan"],
            "autoRenewingBasePlanType": {
                "billingPeriodDuration": spec["period"],
                "resubscribeState": "RESUBSCRIBE_STATE_ACTIVE"},
            "regionalConfigs": regional,
            "otherRegionsConfig": other}


def reprice_base_plan(bp, spec):
    """Bring an existing base plan's prices to the target USD: US and
    other-regions USD exact, other regions scaled by the USD ratio.
    Returns True if anything changed."""
    regs = {c["regionCode"]: c for c in bp.get("regionalConfigs", [])}
    old_us = money_value((regs.get("US") or {}).get("price"))
    factor = spec["usd"] / old_us if old_us else 1.0
    changed = old_us is None or abs(old_us - spec["usd"]) > 0.005
    for code, cfg in regs.items():
        if code == "US":
            cfg["price"] = money("USD", spec["usd"])
        elif factor != 1.0:
            cfg["price"] = scaled(cfg["price"], factor)
        cfg["newSubscriberAvailability"] = True
    if "US" not in regs:
        bp.setdefault("regionalConfigs", []).append(
            {"regionCode": "US", "newSubscriberAvailability": True,
             "price": money("USD", spec["usd"])})
        changed = True
    other = bp.setdefault("otherRegionsConfig", {})
    if money_value(other.get("usdPrice")) != spec["usd"]:
        changed = True
    other["usdPrice"] = money("USD", spec["usd"])
    if other.get("eurPrice") and factor != 1.0:
        other["eurPrice"] = scaled(other["eurPrice"], factor)
    other["newSubscriberAvailability"] = True
    return changed


def ensure_subscription(s, pid, spec, existing, version):
    sub = existing.get(pid)
    if sub is None:
        bp = desired_base_plan(s, spec)
        if bp is None:
            fail(f"subscription {pid}: convertRegionPrices failed; "
                 "not creating a US-only subscription")
            return
        body = {"packageName": PKG, "productId": pid,
                "listings": sub_listings(spec), "basePlans": [bp]}
        r = s.post(f"{BASE}/subscriptions",
                   params={"productId": pid,
                           "regionsVersion.version": version}, json=body)
        show(f"SUBSCRIPTION CREATE {pid}", r)
        if not r.ok:
            fail(f"create subscription {pid} -> {r.status_code} "
                 "(if Play rejects the productId itself, stop: renaming "
                 "needs a code/RevenueCat alias decision, not a silent "
                 "rename here)")
            return
        sub = r.json()
    else:
        print("SUBSCRIPTION exists, updating in place:", pid, flush=True)
        changed = False
        want_listings = sub_listings(spec)
        have = {x.get("languageCode"): x for x in sub.get("listings", [])}
        for listing in want_listings:
            cur = have.get(listing["languageCode"])
            if not cur or cur.get("title") != listing["title"] or \
                    (cur.get("description") or "") != listing["description"]:
                changed = True
        if changed:
            # Keep any other live languages; replace EN/AR/TR with repo text.
            sub["listings"] = [x for x in sub.get("listings", [])
                               if x.get("languageCode")
                               not in ("en-US", "ar", "tr-TR")] + want_listings
        bps = sub.setdefault("basePlans", [])
        bp = next((b for b in bps
                   if b.get("basePlanId") == spec["base_plan"]), None)
        if bp is None:
            bp = desired_base_plan(s, spec)
            if bp is None:
                fail(f"subscription {pid}: convertRegionPrices failed; "
                     "base plan not added")
                return
            bps.append(bp)
            changed = True
        else:
            period = (bp.get("autoRenewingBasePlanType") or {}).get(
                "billingPeriodDuration")
            if period != spec["period"]:
                fail(f"subscription {pid} base plan {spec['base_plan']} "
                     f"period {period}, want {spec['period']}; a billing "
                     "period cannot be edited in place, decide manually")
                return
            changed = reprice_base_plan(bp, spec) or changed
        if changed:
            for b in bps:
                b.pop("state", None)
            r = s.patch(f"{BASE}/subscriptions/{pid}",
                        params={"updateMask": "listings,basePlans",
                                "regionsVersion.version": version},
                        json=sub)
            show(f"SUBSCRIPTION PATCH {pid}", r)
            if not r.ok:
                fail(f"patch subscription {pid} -> {r.status_code}")
                return
            sub = r.json()
        else:
            print("SUBSCRIPTION already matches:", pid, flush=True)
    # Activate the base plan (create leaves it DRAFT).
    bp = next((b for b in sub.get("basePlans", [])
               if b.get("basePlanId") == spec["base_plan"]), None)
    if bp is None:
        fail(f"subscription {pid}: base plan {spec['base_plan']} missing "
             "after create/patch")
        return
    if "ACTIVE" not in str(bp.get("state")):
        r = s.post(f"{BASE}/subscriptions/{pid}"
                   f"/basePlans/{spec['base_plan']}:activate", json={})
        show(f"BASE_PLAN ACTIVATE {pid}/{spec['base_plan']}", r)
        if not r.ok:
            fail(f"activate base plan {pid}/{spec['base_plan']} "
                 f"-> {r.status_code}")


OTP_TITLES = {
    "pro_lifetime": {"en-US": ("Pro Lifetime", "Weeks 3-12 and report open, no ads, forever."),
                     "ar": ("Pro مدى الحياة", "الأسابيع 3-12 والتقرير مفتوحة وبدون إعلانات مدى الحياة."),
                     "tr-TR": ("Pro Ömür Boyu", "3-12. haftalar ve rapor açık, reklamsız, ömür boyu.")},
    "pro_lifetime_discount": {"en-US": ("Pro Lifetime Discount", "Same Pro unlock at a lower price, forever."),
                              "ar": ("خصم Pro مدى الحياة", "فتح Pro نفسه بسعر أقل مدى الحياة."),
                              "tr-TR": ("Pro Ömür Boyu İndirim", "Aynı Pro, daha düşük fiyat, ömür boyu.")},
}

def ensure_lifetime(s, pid, usd, version):
    r = s.get(f"{BASE}/oneTimeProducts/{pid}")
    if r.ok:
        print("OTP exists", pid, flush=True)
        return
    regional, other = converted_prices(s, usd)
    if regional is None:
        fail(f"one-time product {pid}: convertRegionPrices failed")
        return
    configs = [{"regionCode": c["regionCode"],
                "availability": "AVAILABLE",
                "price": c["price"]} for c in regional]
    body = {"packageName": PKG, "productId": pid,
            "listings": [{"languageCode": lc, "title": ti,
                          "description": de}
                         for lc, (ti, de) in OTP_TITLES[pid].items()],
            "purchaseOptions": [{
                "purchaseOptionId": "buy",
                "buyOption": {"legacyCompatible": True},
                "regionalPricingAndAvailabilityConfigs": configs,
                "newRegionsConfig": {
                    "usdPrice": money("USD", usd),
                    "eurPrice": other.get("eurPrice") or money("EUR", usd),
                    "availability": "AVAILABLE"}}]}
    r = s.post(f"{BASE}/oneTimeProducts:batchUpdate", json={"requests": [
        {"oneTimeProduct": body, "updateMask": "listings,purchaseOptions",
         "regionsVersion": {"version": version}, "allowMissing": True,
         "latencyTolerance": "PRODUCT_UPDATE_LATENCY_TOLERANCE_LATENCY_TOLERANT"}]})
    show(f"OTP CREATE {pid}", r)
    if not r.ok:
        fail(f"create one-time product {pid} -> {r.status_code}")
        return
    r = s.post(f"{BASE}/oneTimeProducts/{pid}/purchaseOptions:batchUpdateStates",
               json={"requests": [{"activatePurchaseOptionRequest": {
                   "packageName": PKG, "productId": pid,
                   "purchaseOptionId": "buy"}}]})
    show(f"OTP ACTIVATE {pid}", r)
    if not r.ok:
        fail(f"activate one-time product {pid} -> {r.status_code}")

def ensure_yearly_trial(s, version):
    """7-day free trial offer on pro_yearly/yearly (owner 2026-12-19)."""
    pid, bp_id, offer_id = "pro_yearly", "yearly", "free-trial-7d"
    r = s.get(f"{BASE}/subscriptions/{pid}/basePlans/{bp_id}/offers/{offer_id}")
    if r.ok:
        state = r.json().get("state")
        print("TRIAL OFFER exists", state, flush=True)
        if "ACTIVE" not in str(state):
            r = s.post(f"{BASE}/subscriptions/{pid}/basePlans/{bp_id}"
                       f"/offers/{offer_id}:activate", json={})
            show("TRIAL OFFER ACTIVATE", r)
            if not r.ok:
                fail(f"activate trial offer -> {r.status_code}")
        return
    sub = s.get(f"{BASE}/subscriptions/{pid}").json()
    bp = next((b for b in sub.get("basePlans", [])
               if b.get("basePlanId") == bp_id), None)
    if bp is None:
        fail("trial offer: yearly base plan missing")
        return
    regional = [{"regionCode": c["regionCode"],
                 "newSubscriberAvailability": True}
                for c in bp.get("regionalConfigs", [])]
    body = {"packageName": PKG, "productId": pid, "basePlanId": bp_id,
            "offerId": offer_id,
            "phases": [{"recurrenceCount": 1, "duration": "P1W",
                        "regionalConfigs": [
                            {"regionCode": c["regionCode"], "free": {}}
                            for c in bp.get("regionalConfigs", [])],
                        "otherRegionsConfig": {"free": {}}}],
            "regionalConfigs": regional,
            "otherRegionsConfig": {"otherRegionsNewSubscriberAvailability": True}}
    r = s.post(f"{BASE}/subscriptions/{pid}/basePlans/{bp_id}/offers",
               params={"offerId": offer_id,
                       "regionsVersion.version": version}, json=body)
    show("TRIAL OFFER CREATE", r)
    if not r.ok:
        fail(f"create trial offer -> {r.status_code}")
        return
    r = s.post(f"{BASE}/subscriptions/{pid}/basePlans/{bp_id}"
               f"/offers/{offer_id}:activate", json={})
    show("TRIAL OFFER ACTIVATE", r)
    if not r.ok:
        fail(f"activate trial offer -> {r.status_code}")
    r = s.get(f"{BASE}/subscriptions/{pid}/basePlans/{bp_id}/offers/{offer_id}")
    print("TRIAL OFFER read-back", r.status_code,
          r.json().get("state") if r.ok else r.text[:300], flush=True)

def apply_products(s):
    """Products only. Monetization endpoints live outside edits, so
    nothing here can commit listings/images or send review."""
    print("PRODUCTS-ONLY path: no edit is created, listings/images/"
          "tracks are untouched, nothing is sent for review", flush=True)
    existing = read_subscriptions(s, "BEFORE")
    read_products(s, "BEFORE")
    version = regions_version(s, existing)
    for pid, spec in SUBSCRIPTIONS.items():
        ensure_subscription(s, pid, spec, existing, version)
    for pid, usd in PRODUCTS.items():
        ensure_lifetime(s, pid, usd, version)
    ensure_yearly_trial(s, version)
    # Read-back + verify every target.
    after = read_subscriptions(s, "AFTER")
    for pid, spec in SUBSCRIPTIONS.items():
        sub = after.get(pid)
        if sub is None:
            fail(f"read-back: subscription {pid} still missing")
            continue
        bp = next((b for b in sub.get("basePlans", [])
                   if b.get("basePlanId") == spec["base_plan"]), None)
        if bp is None:
            fail(f"read-back: {pid} base plan {spec['base_plan']} missing")
            continue
        regs = {c["regionCode"]: c.get("price")
                for c in bp.get("regionalConfigs", [])}
        if "ACTIVE" not in str(bp.get("state")):
            fail(f"read-back: {pid}/{spec['base_plan']} state "
                 f"{bp.get('state')}, want ACTIVE")
        if money_value(regs.get("US")) is None or \
                abs(money_value(regs["US"]) - spec["usd"]) > 0.005:
            fail(f"read-back: {pid} US price "
                 f"{money_value(regs.get('US'))}, want {spec['usd']}")
        langs = {x.get("languageCode") for x in sub.get("listings", [])}
        if not {"en-US", "ar", "tr-TR"} <= langs:
            fail(f"read-back: {pid} listings {sorted(langs)}, "
                 "want en-US + ar + tr-TR")
    read_products(s, "AFTER", verify=True)
    if FAILURES:
        print("RESULT apply-products finished WITH FAILURES "
              "(re-run is safe):", FAILURES)
        return 1
    print("RESULT Play products ready: 4 subscriptions ACTIVE "
          "(weekly 2.99 / monthly 6.99 / yearly 29.99 trial 7d / "
          "yearly_discount 19.99 USD) + lifetime one-time products "
          "verified. No edit committed, nothing sent for review.")
    return 0


def inspect(s):
    eid = new_edit(s)
    try:
        read_state(s, eid, "INSPECT")
        v = s.post(f"{BASE}/edits/{eid}:validate")
        print("VALIDATE", v.status_code, v.text[:2000], flush=True)
    finally:
        s.delete(f"{BASE}/edits/{eid}")
    read_subscriptions(s, "INSPECT")
    read_products(s, "INSPECT")
    print("RESULT inspect done; nothing committed, nothing sent for review")
    return 0


def apply(s, listings_only=False):
    listings = {lang: repo_listing(lang) for lang in LOCALES}
    images = {} if listings_only else {
        lang: repo_images(lang) for lang in LOCALES}
    notes = release_notes()
    eid = new_edit(s)
    try:
        read_state(s, eid, "BEFORE")
        # Listings (PUT replaces the language listing wholesale).
        for lang in LOCALES:
            r = s.put(f"{BASE}/edits/{eid}/listings/{lang}",
                      json=listings[lang])
            show(f"LISTING PUT {lang}", r)
            if not r.ok:
                fail(f"listing PUT {lang} -> {r.status_code}")
        # Details (contact/default language), API-fillable fields.
        r = s.put(f"{BASE}/edits/{eid}/details", json={
            "defaultLanguage": "en-US",
            "contactEmail": "info@roidnet.com",
            "contactPhone": "+905510185488",
            "contactWebsite": "https://roidnet.com"})
        show("DETAILS PUT", r)
        if not r.ok:
            fail(f"details PUT -> {r.status_code}")
        # Images: delete the type, then upload the repo set, same edit.
        # listings_only never touches images (separate owner).
        for lang in ([] if listings_only else LOCALES):
            for kind in IMAGE_TYPES:
                r = s.delete(f"{BASE}/edits/{eid}/listings/{lang}/{kind}")
                show(f"IMAGES DELETE {lang} {kind}", r)
                if not r.ok:
                    fail(f"images delete {lang} {kind} -> {r.status_code}")
                    continue
                for path in images[lang][kind]:
                    with open(path, "rb") as fh:
                        data = fh.read()
                    r = s.post(
                        f"{UPLOAD}/edits/{eid}/listings/{lang}/{kind}",
                        params={"uploadType": "media"}, data=data,
                        headers={"Content-Type": "image/png"})
                    show(f"IMAGE UPLOAD {lang} {kind} "
                         f"{os.path.basename(path)} {len(data)}B", r)
                    if not r.ok:
                        fail(f"image upload {path} -> {r.status_code}")
        # Release notes onto the EXISTING internal draft only. Production
        # is never created or touched by preparation.
        tr = s.get(f"{BASE}/edits/{eid}/tracks/internal")
        internal = tr.json() if tr.ok else {}
        releases = internal.get("releases") or []
        if releases:
            for rel in releases:
                rel["releaseNotes"] = notes
            r = s.put(f"{BASE}/edits/{eid}/tracks/internal",
                      json={"track": "internal", "releases": releases})
            show("TRACK internal PUT (release notes only, same releases)", r)
            if not r.ok:
                fail(f"internal track notes PUT -> {r.status_code}")
        else:
            print("WARN no internal-track release exists; release notes "
                  "NOT written anywhere (preparation invents no release). "
                  "Notes stay ready in fastlane changelogs.", flush=True)
        if FAILURES:
            s.delete(f"{BASE}/edits/{eid}")
            print("RESULT apply aborted before commit; edit discarded. "
                  "Failures:", FAILURES)
            return 1
        v = s.post(f"{BASE}/edits/{eid}:validate")
        print("VALIDATE", v.status_code, v.text[:2000], flush=True)
        # Preparation commit: explicitly NOT sent for review. No fallback:
        # if Play refuses the parameter (auto-send app), discard the edit
        # rather than send anything for review by accident.
        r = s.post(f"{BASE}/edits/{eid}:commit",
                   params={"changesNotSentForReview": "true"})
        show("COMMIT prepare (changesNotSentForReview=true)", r)
        if not r.ok:
            s.delete(f"{BASE}/edits/{eid}")
            print("RESULT commit refused; edit discarded, nothing sent. "
                  "If the error says the parameter must not be set, this "
                  "app is on Play auto-send and preparation via API would "
                  "send review: stop and decide with Muhammad.")
            return 1
    except BaseException:
        s.delete(f"{BASE}/edits/{eid}")
        raise
    # Read-back in a fresh edit.
    eid = new_edit(s)
    try:
        counts, _ = read_state(s, eid, "AFTER")
    finally:
        s.delete(f"{BASE}/edits/{eid}")
    read_subscriptions(s, "AFTER")
    read_products(s, "AFTER")
    if listings_only:
        if FAILURES:
            print("RESULT apply-listings committed but read-back "
                  "short:", FAILURES)
            return 1
        print("RESULT Play listings prepared: title/short/full + "
              "details + internal release notes committed with "
              "changesNotSentForReview=true. Images untouched, "
              "nothing sent for review.")
        return 0
    want = {(lang, kind): n for lang in LOCALES
            for kind, n in (("icon", 1), ("featureGraphic", 1),
                            ("phoneScreenshots", 8))}
    for key, n in want.items():
        if counts.get(key) != n:
            fail(f"read-back {key} count {counts.get(key)} != {n}")
    if FAILURES:
        print("RESULT apply committed but read-back short:", FAILURES)
        return 1
    print("RESULT Play prepared: listings + icon/feature/8 screenshots per "
          "language committed with changesNotSentForReview=true. Nothing "
          "sent for review, no production release touched.")
    return 0


def apply_data_safety(s):
    """POST docs/store/data-safety.csv via the official write-only
    dataSafety endpoint. Structural check first: every selected data
    type needs an explicit ephemeral answer (blank_ephemeral=0).
    POST 204 is the evidence; there is no read-back."""
    path = "docs/store/data-safety.csv"
    with open(path, newline="", encoding="utf-8") as fh:
        text = fh.read()
    rows = list(csv.DictReader(text.splitlines()))
    selected = [r["Response ID (machine readable)"] for r in rows
                if "DATA_TYPES" in r["Question ID (machine readable)"]
                and r["Response value"].strip().lower() == "true"]
    blank = []
    for kind in selected:
        eph = [r for r in rows if r["Question ID (machine readable)"] ==
               f"PSL_DATA_USAGE_RESPONSES:{kind}:PSL_DATA_USAGE_EPHEMERAL"]
        if not eph or eph[0]["Response value"].strip().lower() not in (
                "true", "false"):
            blank.append(kind)
    print("DATA_SAFETY selected=", selected, "blank_ephemeral=",
          len(blank), flush=True)
    if blank:
        fail(f"data safety blank ephemeral for {blank}")
        return 1
    r = s.post(f"https://androidpublisher.googleapis.com"
               f"/androidpublisher/v3/applications/{PKG}/dataSafety",
               json={"safetyLabels": text})
    show("DATA_SAFETY POST", r)
    if r.status_code != 204:
        fail(f"data safety POST -> {r.status_code}")
        return 1
    print("RESULT Data Safety posted (204, write-only, no read-back).",
          flush=True)
    return 0


def apply_bundle_internal(s):
    """Upload the release AAB onto the INTERNAL track as a draft only.

    Needed so Play registers the BILLING permission and allows creating
    the lifetime one-time products. Commits with
    changesNotSentForReview=true explicitly; if Play refuses because
    this app auto-sends, abort and discard instead of sending review.
    """
    aab = os.environ.get("AAB_PATH", "app-release.aab")
    data = open(aab, "rb").read()
    print("AAB", aab, len(data), "bytes")
    eid = new_edit(s)
    r = s.post(f"{UPLOAD}/edits/{eid}/bundles",
               params={"uploadType": "media"}, data=data,
               headers={"Content-Type": "application/octet-stream"})
    print("BUNDLE UPLOAD", r.status_code, r.text[:300])
    if not r.ok:
        s.delete(f"{BASE}/edits/{eid}")
        return 1
    vc = str(r.json().get("versionCode"))
    print("BUNDLE versionCode", vc)
    rel = {"name": "1.1.1", "versionCodes": [vc], "status": "draft",
           "releaseNotes": release_notes()}
    r = s.put(f"{BASE}/edits/{eid}/tracks/internal",
              json={"track": "internal", "releases": [rel]})
    print("TRACK internal draft PUT", r.status_code, r.text[:300])
    if not r.ok:
        s.delete(f"{BASE}/edits/{eid}")
        return 1
    r = s.post(f"{BASE}/edits/{eid}:commit",
               params={"changesNotSentForReview": "true"})
    print("COMMIT changesNotSentForReview=true", r.status_code,
          r.text[:400])
    if not r.ok:
        print("ABORT: Play refused not-sent commit; discarding edit, "
              "nothing sent for review")
        s.delete(f"{BASE}/edits/{eid}")
        return 1
    eid2 = new_edit(s)
    read_state(s, eid2, "AFTER")
    s.delete(f"{BASE}/edits/{eid2}")
    print("RESULT apply-bundle-internal ok, internal draft", vc)
    return 0


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "inspect"
    if mode not in ("inspect", "apply", "apply-products",
                    "apply-listings", "apply-data-safety",
                    "apply-bundle-internal"):
        raise SystemExit("usage: play_prepare.py "
                         "inspect|apply|apply-products|apply-listings|"
                         "apply-data-safety|apply-bundle-internal")
    s = session()
    if mode == "inspect":
        return inspect(s)
    if mode == "apply-products":
        return apply_products(s)
    if mode == "apply-data-safety":
        return apply_data_safety(s)
    if mode == "apply-bundle-internal":
        return apply_bundle_internal(s)
    return apply(s, listings_only=(mode == "apply-listings"))


if __name__ == "__main__":
    sys.exit(main())
