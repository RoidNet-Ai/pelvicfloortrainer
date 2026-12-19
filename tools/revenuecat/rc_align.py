"""Inspect or align RevenueCat for pelvicfloortrainer (proj006ad327).

Modes: inspect | apply | apply-products (same as apply; this script
only ever touches products/entitlement/offerings + store credentials).
Apply:
  * pushes store credentials from CI secrets and prints only the
    *_configured flags before/after (values never printed):
      - iOS app: ASC_KEY_P8 + ASC_KEY_ID + ASC_ISSUER_ID (App Store
        Connect API key), ASC_SUBSCRIPTION_KEY_P8 + _KEY_ID + _ISSUER_ID
        (subscription key), vendor number 91129713;
      - Play app: service-account JSON. The workflow maps
        secrets.FIREBASE_SA_JSON (the shared roidnet-ci service account,
        the same secret play_prepare uses) onto
        GOOGLE_PLAY_SERVICE_ACCOUNT_JSON.
  * unified product model (Muhammad, 2026-12-18), six products on both
    platforms: pro_weekly/pro_monthly/pro_yearly/pro_yearly_discount
    subscriptions + pro_lifetime/pro_lifetime_discount non-consumable.
    Play store_identifier is the bare Play productId, plus
    ":<basePlanId>" for subscriptions (RevenueCat resolves a Play
    subscription by productId:basePlanId; base plans weekly/monthly/
    yearly/yearly-discount, matching play_prepare.py). Apple
    store_identifier is com.roidnet.pelvicfloortrainer.<suffix> with
    plain discount ids on both stores (new app). If asc_prepare
    had to fall back to pro_yearly_offer for the yearly discount, pass
    ASC_YEARLY_DISCOUNT_SUFFIX=pro_yearly_offer (workflow input) so
    this script uses the id that actually exists.
  * attaches all twelve products to entitlement pro;
  * offerings: default ($rc_weekly/$rc_monthly/$rc_annual/$rc_lifetime)
    and discount (yearly_discount/lifetime_discount packages), each
    package carrying both platform products. The old welcome offering
    is emptied (all products detached from its packages) and any
    product pointing at a non-existent store id (e.g. an Apple
    pro_lifetime_discount) is detached from the entitlement and every
    package, then archived (POST .../products/{id}/actions/archive;
    reversible via unarchive). No project/app/offering deletion.
  * final read-back prints every product/offering/package and verifies
    the twelve products, entitlement and both offerings.
Never submits anything to a store. Idempotent: existing objects are
reused, attaches are additive.
"""
import json
import os
import sys
import urllib.error
import urllib.request

API = "https://api.revenuecat.com/v2"
PROJECT = os.environ.get("RC_PROJECT_ID", "proj006ad327")
BUNDLE = os.environ.get("BUNDLE_ID", "com.roidnet.pelvicfloortrainer")
PACKAGE = os.environ.get("PACKAGE_NAME", "com.roidnet.pelvicfloortrainer")
MODE = sys.argv[1] if len(sys.argv) > 1 else "inspect"
SUFFIXES = ["pro_weekly", "pro_monthly", "pro_yearly",
            "pro_yearly_discount", "pro_lifetime",
            "pro_lifetime_discount"]
TYPES = {suf: ("non_consumable" if "lifetime" in suf else "subscription")
         for suf in SUFFIXES}
BASE_PLANS = {"pro_weekly": "weekly", "pro_monthly": "monthly",
              "pro_yearly": "yearly",
              "pro_yearly_discount": "yearly-discount"}
# Apple suffix per product where it differs from the Play suffix.
APPLE_SUFFIX = {}  # new app: plain discount ids on both stores
_yearly_discount_apple = os.environ.get(
    "ASC_YEARLY_DISCOUNT_SUFFIX", "pro_yearly_discount").strip()
if _yearly_discount_apple not in ("pro_yearly_discount",
                                  "pro_yearly_offer"):
    raise SystemExit("ASC_YEARLY_DISCOUNT_SUFFIX must be "
                     "pro_yearly_discount or pro_yearly_offer, got "
                     + repr(_yearly_discount_apple))
if _yearly_discount_apple != "pro_yearly_discount":
    APPLE_SUFFIX["pro_yearly_discount"] = _yearly_discount_apple
# offering lookup -> {product suffix: package lookup}
OFFERINGS = {
    "default": {"pro_weekly": "$rc_weekly",
                "pro_monthly": "$rc_monthly",
                "pro_yearly": "$rc_annual",
                "pro_lifetime": "$rc_lifetime"},
    "discount": {"pro_yearly_discount": "yearly_discount",
                 "pro_lifetime_discount": "lifetime_discount"},
}
# Offerings from the old lifetime-only model: emptied, never deleted.
LEGACY_OFFERINGS = ("welcome",)
FAILURES = []


def call(method, path, body=None):
    url = path if path.startswith("http") else API + path
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(
        url, data=data, method=method,
        headers={"Authorization": "Bearer " + os.environ["REVENUECAT_DEV_KEY"],
                 "Content-Type": "application/json",
                 "Accept": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            raw = resp.read().decode("utf-8", "replace")
            return resp.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", "replace")
        try:
            parsed = json.loads(raw)
        except Exception:
            parsed = {"raw": raw[:500]}
        return e.code, parsed


def list_all(path):
    items, url = [], path + ("&" if "?" in path else "?") + "limit=100"
    while url:
        status, data = call("GET", url)
        if status >= 300:
            print("GET", url, "->", status, json.dumps(data)[:500])
            FAILURES.append(f"GET {path} {status}")
            break
        items += data.get("items", [])
        nxt = data.get("next_page")
        url = ("https://api.revenuecat.com" + nxt) if nxt else None
    return items


def flag_summary(app):
    out = {}
    for section in ("app_store", "play_store"):
        sub = app.get(section) or {}
        for k, v in sub.items():
            if k.endswith("_configured"):
                out[f"{section}.{k}"] = v
            if "vendor" in k:
                out[f"{section}.{k}_present"] = bool(v)
    return out


def suffix_of(store_id):
    # Fallback aliases first (cleanup only), then longest suffix first so
    # pro_yearly_discount never matches as pro_yearly.
    if "pro_lifetime_offer" in store_id:
        return "pro_lifetime_discount"
    if "pro_yearly_offer" in store_id:
        return "pro_yearly_discount"
    for suf in sorted(SUFFIXES, key=len, reverse=True):
        if store_id == suf or store_id.endswith("." + suf) \
                or store_id.startswith(suf + ":") \
                or ("." + suf + ":") in store_id:
            return suf
    return None


def store_id_for(app_type, suffix):
    if app_type == "app_store":
        return BUNDLE + "." + APPLE_SUFFIX.get(suffix, suffix)
    if suffix in BASE_PLANS:
        return suffix + ":" + BASE_PLANS[suffix]
    return suffix


def state():
    apps = list_all(f"/projects/{PROJECT}/apps")
    products = list_all(f"/projects/{PROJECT}/products")
    entitlements = list_all(f"/projects/{PROJECT}/entitlements")
    offerings = list_all(f"/projects/{PROJECT}/offerings")
    app_type = {a["id"]: a.get("type") for a in apps}
    prod_by_id = {p["id"]: p for p in products}
    print("APPS")
    for a in apps:
        ident = ((a.get("app_store") or {}).get("bundle_id")
                 or (a.get("play_store") or {}).get("package_name") or "")
        print(" ", a["id"], a.get("type"), a.get("name"), ident,
              json.dumps(flag_summary(a)))
    print("PRODUCTS", len(products))
    for p in sorted(products,
                    key=lambda x: (str(app_type.get(x.get("app_id"))),
                                   x.get("store_identifier", ""))):
        print(" ", app_type.get(p.get("app_id")), p.get("store_identifier"),
              p.get("type"), p.get("state"), p["id"])
    print("ENTITLEMENTS")
    entitlement_products = {}
    for e in entitlements:
        attached = list_all(
            f"/projects/{PROJECT}/entitlements/{e['id']}/products")
        ids = [x.get("id") or x.get("product_id") for x in attached]
        entitlement_products[e.get("lookup_key")] = ids
        print(" ", e.get("lookup_key"), e["id"], "products:",
              sorted(f"{app_type.get(prod_by_id[i].get('app_id'))}:"
                     f"{prod_by_id[i].get('store_identifier')}"
                     for i in ids if i in prod_by_id))
    print("OFFERINGS")
    offering_packages = {}
    package_products = {}
    for o in offerings:
        pkgs = list_all(f"/projects/{PROJECT}/offerings/{o['id']}/packages")
        offering_packages[o.get("lookup_key")] = (o, pkgs)
        print(" ", o.get("lookup_key"), o["id"],
              "current=", o.get("is_current"))
        for pkg in pkgs:
            attached = list_all(f"/projects/{PROJECT}/packages/{pkg['id']}"
                                "/products")
            desc = []
            for x in attached:
                pid = (x.get("product_id") or x.get("id")
                       or (x.get("product") or {}).get("id"))
                p = prod_by_id.get(pid, {})
                desc.append(f"{app_type.get(p.get('app_id'))}:"
                            f"{p.get('store_identifier')}"
                            f"[{x.get('eligibility_criteria')}]")
            print("    pkg", pkg.get("lookup_key"), pkg["id"], sorted(desc))
            package_products.setdefault(o.get("lookup_key"), {})[
                pkg.get("lookup_key")] = [
                    (x.get("product_id") or x.get("id")
                     or (x.get("product") or {}).get("id"))
                    for x in attached]
    return (apps, products, entitlements, offerings, offering_packages,
            entitlement_products, package_products)


def normalize_pem(value):
    v = (value or "").strip().strip('"').strip("'") \
        .replace("\\n", "\n").strip()
    if "BEGIN" not in v:
        body = "".join(v.split())
        lines = [body[i:i + 64] for i in range(0, len(body), 64)]
        v = ("-----BEGIN PRIVATE KEY-----\n" + "\n".join(lines)
             + "\n-----END PRIVATE KEY-----")
    return v + "\n"


def write(label, method, path, body):
    status, data = call(method, path, body)
    print(label, "->", status)
    if status >= 300:
        print("  ERROR", json.dumps(data)[:600])
        FAILURES.append(f"{label} {status}")
    return status, data


def apply(apps, products, entitlements, offering_packages):
    ios = next((a for a in apps if a.get("type") == "app_store"
                and (a.get("app_store") or {}).get("bundle_id") == BUNDLE),
               None)
    play = next((a for a in apps if a.get("type") == "play_store"
                 and (a.get("play_store") or {}).get("package_name")
                 == PACKAGE), None)
    print("ios_app", ios and ios["id"], "play_app", play and play["id"])
    if not ios:
        FAILURES.append("ios app missing in RC project")
        return
    if not play:
        FAILURES.append("play app missing in RC project")
    present = {k: bool(os.environ.get(k)) for k in (
        "ASC_KEY_P8", "ASC_KEY_ID", "ASC_ISSUER_ID",
        "ASC_SUBSCRIPTION_KEY_P8", "ASC_SUBSCRIPTION_KEY_ID",
        "ASC_SUBSCRIPTION_ISSUER_ID", "GOOGLE_PLAY_SERVICE_ACCOUNT_JSON",
        "ASC_VENDOR_NUMBER", "REVENUECAT_DEV_KEY")}
    print("secret presence (names only):", json.dumps(present))
    print("flags before ios:", json.dumps(flag_summary(ios)))
    if play:
        print("flags before play:", json.dumps(flag_summary(play)))

    app_store = {"bundle_id": BUNDLE}
    if present["ASC_KEY_P8"]:
        app_store["app_store_connect_api_key"] = normalize_pem(
            os.environ["ASC_KEY_P8"])
        app_store["app_store_connect_api_key_id"] = os.environ["ASC_KEY_ID"]
        app_store["app_store_connect_api_key_issuer"] = \
            os.environ["ASC_ISSUER_ID"]
    else:
        FAILURES.append("ASC_KEY_P8 missing; iOS credentials not pushed")
    if present["ASC_SUBSCRIPTION_KEY_P8"]:
        app_store["subscription_private_key"] = normalize_pem(
            os.environ["ASC_SUBSCRIPTION_KEY_P8"])
        app_store["subscription_key_id"] = \
            os.environ["ASC_SUBSCRIPTION_KEY_ID"]
        app_store["subscription_key_issuer"] = \
            os.environ["ASC_SUBSCRIPTION_ISSUER_ID"]
    else:
        FAILURES.append("ASC_SUBSCRIPTION_KEY_P8 missing (org secret, "
                        "selected-repositories scope: is this repo "
                        "selected?)")
    app_store["app_store_connect_vendor_number"] = \
        os.environ.get("ASC_VENDOR_NUMBER") or "91129713"
    write("update iOS app credentials", "POST",
          f"/projects/{PROJECT}/apps/{ios['id']}", {"app_store": app_store})

    if play:
        pflags = flag_summary(play)
        if any(v for k, v in pflags.items() if "service_account" in k):
            print("Play service account already configured; not rewriting")
        elif present["GOOGLE_PLAY_SERVICE_ACCOUNT_JSON"]:
            write("update Play app service account", "POST",
                  f"/projects/{PROJECT}/apps/{play['id']}",
                  {"play_store": {
                      "package_name": PACKAGE,
                      "play_service_account_credentials_json":
                          os.environ["GOOGLE_PLAY_SERVICE_ACCOUNT_JSON"]}})
        else:
            print("Play SA missing and no JSON secret present")
            FAILURES.append("play service account secret missing")

    # Products on both platforms, exact store identifiers only. A
    # near-miss product (e.g. Apple pro_lifetime_discount, which does
    # not exist on ASC) is reported, left unattached here, and detached
    # below; the exact product is created so purchases resolve.
    wanted = {}  # (app_id, suffix) -> rc product id
    for suf in SUFFIXES:
        for app in (ios, play):
            if not app:
                continue
            store_id = store_id_for(app.get("type"), suf)
            existing = next(
                (prod for prod in products
                 if prod.get("app_id") == app["id"]
                 and prod.get("store_identifier") == store_id), None)
            near = [prod.get("store_identifier") for prod in products
                    if prod.get("app_id") == app["id"]
                    and suffix_of(prod.get("store_identifier", "")) == suf
                    and prod.get("store_identifier") != store_id]
            if near:
                print("NEAR_MISS_ID", app.get("type"), suf, near,
                      "wanted", store_id, flush=True)
            if existing:
                wanted[(app["id"], suf)] = existing["id"]
                print("product exists", app.get("type"),
                      existing.get("store_identifier"), existing["id"],
                      existing.get("type"), existing.get("state"),
                      flush=True)
                if existing.get("type") != TYPES[suf]:
                    print("WARN product type", existing.get("type"),
                          "want", TYPES[suf], "for", store_id,
                          "(not changed automatically)", flush=True)
            else:
                status, data = write(
                    f"create product {app.get('type')} {store_id}", "POST",
                    f"/projects/{PROJECT}/products",
                    {"store_identifier": store_id, "app_id": app["id"],
                     "type": TYPES[suf], "display_name": suf})
                if status < 300 and data.get("id"):
                    wanted[(app["id"], suf)] = data["id"]

    pro = next((e for e in entitlements if e.get("lookup_key") == "pro"),
               None)
    if not pro:
        status, data = write("create entitlement pro", "POST",
                             f"/projects/{PROJECT}/entitlements",
                             {"lookup_key": "pro", "display_name": "Pro"})
        pro = data if status < 300 else None
    if pro and wanted:
        write("attach products to entitlement pro", "POST",
              f"/projects/{PROJECT}/entitlements/{pro['id']}"
              "/actions/attach_products",
              {"product_ids": sorted(set(wanted.values()))})

    # Offerings default + discount, each package carrying both
    # platform products for its suffix.
    for offering_key, package_map in OFFERINGS.items():
        entry = offering_packages.get(offering_key)
        if not entry:
            status, data = write(
                f"create offering {offering_key}", "POST",
                f"/projects/{PROJECT}/offerings",
                {"lookup_key": offering_key,
                 "display_name": offering_key.capitalize()})
            entry = (data, []) if status < 300 else None
        if not entry:
            continue
        offering, pkgs = entry
        if offering_key == "default" and not offering.get("is_current"):
            status, data = call(
                "POST", f"/projects/{PROJECT}/offerings/{offering['id']}",
                {"is_current": True})
            print("set offering default current ->", status, flush=True)
            if status >= 300:
                print("WARN could not set default current via API:",
                      json.dumps(data)[:300],
                      "set it in the RC dashboard", flush=True)
        by_lookup = {pkg.get("lookup_key"): pkg for pkg in pkgs}
        for suf, package_key in package_map.items():
            pkg = by_lookup.get(package_key)
            if not pkg:
                status, data = write(
                    f"create package {offering_key}/{package_key}",
                    "POST",
                    f"/projects/{PROJECT}/offerings/{offering['id']}"
                    "/packages",
                    {"lookup_key": package_key, "display_name": suf})
                pkg = data if status < 300 else None
            if not pkg:
                continue
            ids = [wanted[(a["id"], suf)] for a in (ios, play)
                   if a and (a["id"], suf) in wanted]
            if ids:
                write(f"attach {suf} to {offering_key}/{package_key}",
                      "POST",
                      f"/projects/{PROJECT}/packages/{pkg['id']}"
                      "/actions/attach_products",
                      {"products": [{"product_id": i,
                                     "eligibility_criteria": "all"}
                                    for i in ids]})

    # Cleanup: wrong-id products (any
    # known suffix that is not one of the twelve exact products, e.g.
    # an Apple pro_lifetime_discount) leave the entitlement and every
    # package; legacy offerings (welcome) are emptied completely.
    wanted_ids = set(wanted.values())
    wrong = [prod for prod in products
             if prod["id"] not in wanted_ids
             and suffix_of(prod.get("store_identifier", ""))]
    if wrong:
        print("WRONG_ID_PRODUCTS",
              [(prod.get("store_identifier"), prod["id"])
               for prod in wrong], flush=True)
    if pro and wrong:
        write("detach wrong-id products from entitlement pro", "POST",
              f"/projects/{PROJECT}/entitlements/{pro['id']}"
              "/actions/detach_products",
              {"product_ids": [prod["id"] for prod in wrong]})
    wrong_ids = {prod["id"] for prod in wrong}
    for offering_key, (_offering, pkgs) in offering_packages.items():
        for pkg in pkgs:
            attached = list_all(
                f"/projects/{PROJECT}/packages/{pkg['id']}/products")
            attached_ids = [(x.get("product_id") or x.get("id")
                             or (x.get("product") or {}).get("id"))
                            for x in attached]
            detach = [i for i in attached_ids
                      if i in wrong_ids
                      or offering_key in LEGACY_OFFERINGS]
            if detach:
                write(f"detach {len(detach)} product(s) from "
                      f"{offering_key}/{pkg.get('lookup_key')}"
                      + (" (legacy offering emptied)"
                         if offering_key in LEGACY_OFFERINGS else ""),
                      "POST",
                      f"/projects/{PROJECT}/packages/{pkg['id']}"
                      "/actions/detach_products",
                      {"product_ids": detach})
    # Archive wrong-id products after detaching, so the reference to a
    # non-existent store product is gone from the active catalogue.
    for prod in wrong:
        if prod.get("state") == "archived":
            print("WRONG_ID already archived", prod["id"], flush=True)
            continue
        write(f"archive wrong-id product {prod['id']}", "POST",
              f"/projects/{PROJECT}/products/{prod['id']}"
              "/actions/archive", {})
    for legacy in LEGACY_OFFERINGS:
        if legacy in offering_packages:
            print("WARN legacy offering", legacy, "emptied but not "
                  "deleted (detach-only cleanup); archive/delete it in "
                  "the RC dashboard if Muhammad wants it gone",
                  flush=True)


def verify(apps, products, entitlement_products, package_products):
    """Final read-back check: twelve exact products, all on entitlement
    pro, default+discount packages carrying both platform products,
    legacy offerings empty."""
    ios = next((a for a in apps if a.get("type") == "app_store"
                and (a.get("app_store") or {}).get("bundle_id") == BUNDLE),
               None)
    play = next((a for a in apps if a.get("type") == "play_store"
                 and (a.get("play_store") or {}).get("package_name")
                 == PACKAGE), None)
    by_key = {}
    for suf in SUFFIXES:
        for app in (ios, play):
            if not app:
                FAILURES.append(f"verify: {suf} app missing")
                continue
            store_id = store_id_for(app.get("type"), suf)
            prod = next((x for x in products
                         if x.get("app_id") == app["id"]
                         and x.get("store_identifier") == store_id), None)
            print("VERIFY product", app.get("type"), store_id,
                  prod["id"] if prod else "MISSING",
                  prod.get("type") if prod else "",
                  prod.get("state") if prod else "", flush=True)
            if prod:
                by_key[(app["id"], suf)] = prod["id"]
            else:
                FAILURES.append(f"verify: product {store_id} missing")
    attached = set(entitlement_products.get("pro") or [])
    for key, pid in sorted(by_key.items()):
        if pid not in attached:
            FAILURES.append(f"verify: {key[1]} product {pid} not on "
                            "entitlement pro")
    print("VERIFY entitlement pro products=", len(attached), flush=True)
    for offering_key, package_map in OFFERINGS.items():
        for suf, package_key in package_map.items():
            ids = set((package_products.get(offering_key) or {})
                      .get(package_key) or [])
            want = {by_key[(a["id"], suf)] for a in (ios, play)
                    if a and (a["id"], suf) in by_key}
            print("VERIFY offering", offering_key, "package",
                  package_key, "products=", len(ids), "want=",
                  len(want), flush=True)
            if not want <= ids:
                FAILURES.append(
                    f"verify: {offering_key}/{package_key} missing "
                    f"products {sorted(want - ids)}")
    for legacy in LEGACY_OFFERINGS:
        leftovers = {k: v for k, v in
                     (package_products.get(legacy) or {}).items() if v}
        if leftovers:
            FAILURES.append(f"verify: legacy offering {legacy} still "
                            f"carries products {leftovers}")

def main():
    if MODE not in ("inspect", "apply", "apply-products"):
        raise SystemExit("usage: rc_align.py "
                         "inspect|apply|apply-products")
    if not os.environ.get("REVENUECAT_DEV_KEY"):
        print("REVENUECAT_DEV_KEY secret is empty/missing (org secret not "
              "reaching this repo?)")
        return 1
    print(f"mode={MODE} project={PROJECT}")
    st, data = call("GET", "/projects?limit=100")
    print("KEY_PROJECTS", st,
          [(p.get("id"), p.get("name")) for p in data.get("items", [])]
          if st < 300 else json.dumps(data)[:500])
    print("== BEFORE ==")
    (apps, products, entitlements, offerings, offering_packages,
     _entitlement_products, _package_products) = state()
    if MODE in ("apply", "apply-products"):
        print("== APPLY ==")
        apply(apps, products, entitlements, offering_packages)
        print("== AFTER ==")
        (apps, products, entitlements, offerings, offering_packages,
         entitlement_products, package_products) = state()
        print("== VERIFY ==")
        verify(apps, products, entitlement_products, package_products)
    if FAILURES:
        print("FAILURES:", FAILURES)
        return 1
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
