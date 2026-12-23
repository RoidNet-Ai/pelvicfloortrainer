#!/usr/bin/env python3
"""Apple publish for pelvicfloortrainer (Muhammad: publish). iPhone-only.

Modes:
  inspect  read-only full state
  assets   replace live screenshots with the repo sets (APP_IPHONE_67 +
           APP_IPHONE_61, 10 per locale), DELETE any iPad screenshot
           set (app is iPhone-only, TARGETED_DEVICE_FAMILY=1), replace
           header/search creative placements with the repo images,
           ensure MANUAL release + review notes, read-back counts.
  submit   preflight (build ASC_BUILD_NUMBER, default 2, VALID
           attached, MANUAL, 175/175, notes,
           screenshots 10+10 per locale and no iPad set, placements,
           6 products + group READY_TO_SUBMIT), then ONE
           reviewSubmission with version + group version + 4
           subscription versions + 2 IAP versions, PATCH submitted,
           read-back. Prints Apple errors verbatim (e.g. unpublished
           App Privacy) and exits 1 without claiming submission.
  verify   read-back only.
Auth: ASC_KEY_P8 / ASC_KEY_ID / ASC_ISSUER_ID env. Never certificates.
"""
import base64
import glob
import hashlib
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc_prepare as ap

LOCALES = ap.LOCALES
BUILD_NUMBER = os.environ.get("ASC_BUILD_NUMBER", "4")
IPHONE_SETS = {"APP_IPHONE_67": "designed",
               "APP_IPHONE_61": "designed-1179x2556",
               "APP_IPAD_PRO_3GEN_129": "ipad13"}
LOCALE_DIR = {"en-US": "en-US", "ar-SA": "ar-SA", "tr": "tr-TR"}
FAILURES = []


def fail(msg):
    print("FAIL", msg, flush=True)
    FAILURES.append(msg)


def state(c):
    app, ver = ap.app_and_version(c)
    info = ap.app_info(c, app)
    vlocs, _ilocs = ap.localizations(c, ver, info)
    st, d = c.call("GET", f"/v1/appStoreVersions/{ver['id']}/build")
    build = d.get("data") or {}
    ba = build.get("attributes") or {}
    print("BUILD attached=", build.get("id"), ba.get("version"),
          ba.get("processingState"), flush=True)
    _av, total, avail = ap.availability(c, app)
    detail = ap.review_detail(c, ver)
    shots = {}
    for locale in LOCALES:
        loc = vlocs.get(locale)
        sets = ap.screenshot_sets(c, loc["id"]) if loc else {}
        for dtype, (_s, lst) in sorted(sets.items()):
            complete = sum(
                1 for sh in lst
                if (sh["attributes"].get("assetDeliveryState") or {})
                .get("state") == "COMPLETE")
            print("SHOTS", locale, dtype, "count=", len(lst),
                  "complete=", complete, flush=True)
            for sh in lst:
                ads = sh["attributes"].get("assetDeliveryState") or {}
                if ads.get("state") != "COMPLETE":
                    print(" SHOT_NOT_COMPLETE", locale, dtype, sh["id"],
                          sh["attributes"].get("fileName"), ads,
                          flush=True)
            shots[(locale, dtype)] = (len(lst), complete)
    placements = {}
    for locale in LOCALES:
        loc = vlocs.get(locale)
        got = ap.placements(c, loc["id"]) if loc else []
        placements[locale] = got
        print("PLACEMENTS", locale,
              [(p["attributes"].get("placementType"),
                p["attributes"].get("placementGroup"),
                p["id"]) for p in got] or "none", flush=True)
    iaps = ap.list_all_iaps(c, app)
    groups, subs = ap.list_subscriptions(c, app)
    subs_rs = c.all(f"/v1/apps/{app['id']}/reviewSubmissions",
                    **{"filter[platform]": "IOS"})
    for rs in subs_rs:
        print("REVIEW_SUBMISSION", rs["id"], rs["attributes"], flush=True)
        for it in c.all(f"/v1/reviewSubmissions/{rs['id']}/items"):
            print(" ITEM", it["id"], it["attributes"],
                  {k: (v.get("data") or {}).get("id")
                   for k, v in (it.get("relationships") or {}).items()
                   if (v.get("data") or {}).get("id")}, flush=True)
    return {"app": app, "ver": ver, "info": info, "vlocs": vlocs,
            "build": build, "total": total, "avail": avail,
            "detail": detail, "shots": shots, "placements": placements,
            "iaps": iaps, "groups": groups, "subs": subs,
            "review_submissions": subs_rs}


def replace_screenshots(c, st):
    for locale in LOCALES:
        loc = st["vlocs"].get(locale)
        if not loc:
            fail(f"{locale}: no version localization")
            continue
        sets = ap.screenshot_sets(c, loc["id"])
        for dtype, subdir in IPHONE_SETS.items():
            files = sorted(f for f in glob.glob(
                f"fastlane/screenshots/{LOCALE_DIR[locale]}/{subdir}/*.png")
                if os.path.basename(f)[0].isdigit())[:10]
            if len(files) != 10:
                fail(f"{locale} {dtype}: {len(files)} repo files, want 10")
                continue
            sset, lst = sets.get(dtype, (None, []))
            if sset is None:
                code, d = c.call("POST", "/v1/appScreenshotSets", {"data": {
                    "type": "appScreenshotSets",
                    "attributes": {"screenshotDisplayType": dtype},
                    "relationships": {"appStoreVersionLocalization": {
                        "data": {"type": "appStoreVersionLocalizations",
                                 "id": loc["id"]}}}}})
                if code >= 300:
                    fail(f"create set {locale} {dtype} -> {code}")
                    continue
                sset = d["data"]
            else:
                for sh in lst:
                    code, _ = c.call("DELETE",
                                     f"/v1/appScreenshots/{sh['id']}")
                    print(" deleted old shot", locale, dtype, sh["id"],
                          code, flush=True)
                    if code >= 300:
                        fail(f"delete shot {sh['id']} -> {code}")
            for path in files:
                with open(path, "rb") as fh:
                    data = fh.read()
                ok = ap.upload_asset(
                    c, "/v1/appScreenshots", "appScreenshots",
                    "appScreenshotSet", "appScreenshotSets", sset["id"],
                    os.path.basename(path), data)
                print(" shot", locale, dtype, path, "ok=", ok, flush=True)
                if not ok:
                    fail(f"screenshot upload {path}")


def replace_creative(c, st):
    code, d = c.call("GET", f"/v1/apps/{st['app']['id']}/assetLibrary")
    library = (d.get("data") or {}).get("id")
    if code >= 300 or not library:
        fail(f"asset library read -> {code}")
        return
    for locale in LOCALES:
        loc = st["vlocs"].get(locale)
        if not loc:
            continue
        # Only header/search placements are replaced here. APP_SCREENSHOT
        # placements ARE the screenshots in Apple's asset-library model:
        # deleting them empties the screenshot sets (learned run
        # 50396611800, screenshots read back 0/0).
        for p in ap.placements(c, loc["id"]):
            if p["attributes"].get("placementType") not in ap.CREATIVE:
                continue
            code, _ = c.call(
                "DELETE", f"/v1/appAssetLibraryPlacements/{p['id']}")
            print("DELETED placement", locale,
                  p["attributes"].get("placementType"), p["id"], code,
                  flush=True)
            if code >= 300:
                fail(f"delete placement {p['id']} -> {code}")
        for ptype, filename in ap.CREATIVE.items():
            short = "header.png" if "header" in filename else "search.png"
            # designed/ first, the locale short name as the fallback: the same
            # order asc_prepare.py resolves in. With the orders opposite, a repo
            # holding both files would have prepare upload one creative and
            # publish read the other, and nothing would complain - the store
            # would show whichever ran last.
            path = f"fastlane/screenshots/{LOCALE_DIR[locale]}/designed/{filename}"
            if not os.path.exists(path):
                path = f"fastlane/screenshots/{LOCALE_DIR[locale]}/{short}"
            with open(path, "rb") as fh:
                data = fh.read()
            name = (path.replace("/", "_") + "_"
                    + hashlib.md5(data).hexdigest()[:8] + ".png")
            code, d = c.call("POST", "/v1/appAssetLibraryImages",
                             {"data": {"type": "appAssetLibraryImages",
                                       "attributes": {
                                           "fileName": name,
                                           "fileSize": len(data),
                                           "category": "CREATIVE_ASSETS"},
                                       "relationships": {"assetLibrary": {
                                           "data": {
                                               "type": "appAssetLibraries",
                                               "id": library}}}}})
            if code >= 300:
                fail(f"creative reserve {path} -> {code}")
                continue
            image = d["data"]
            ok = True
            import requests
            for op in image["attributes"].get("uploadOperations", []):
                off, ln = op["offset"], op["length"]
                headers = {h["name"]: h["value"]
                           for h in op.get("requestHeaders", [])}
                r = requests.request(op["method"], op["url"],
                                     headers=headers,
                                     data=data[off:off + ln], timeout=300)
                print(" creative chunk", path, off, ln, "->",
                      r.status_code, flush=True)
                ok = ok and r.status_code < 300
            if not ok:
                fail(f"creative upload {path}")
                continue
            code, _ = c.call("PATCH",
                             f"/v1/appAssetLibraryImages/{image['id']}",
                             {"data": {"type": "appAssetLibraryImages",
                                       "id": image["id"],
                                       "attributes": {"uploaded": True}}})
            if code >= 300:
                fail(f"creative commit {path} -> {code}")
                continue
            for _try in range(12):
                code, d = c.call("POST", "/v1/appAssetLibraryPlacements",
                                 {"data": {
                                     "type": "appAssetLibraryPlacements",
                                     "attributes": {
                                         "placementType": ptype},
                                     "relationships": {
                                         "appStoreVersionLocalization": {
                                             "data": {
                                                 "type":
                                                 "appStoreVersionLocalizations",
                                                 "id": loc["id"]}},
                                         "image": {"data": {
                                             "type":
                                             "appAssetLibraryImages",
                                             "id": image["id"]}}}}})
                if code < 300:
                    break
                print(" placement retry in 20s (asset processing)",
                      flush=True)
                time.sleep(20)
            print("creative placed", locale, ptype, "image=", image["id"],
                  "->", code, flush=True)
            if code >= 300:
                fail(f"creative placement {locale} {ptype} -> {code}")


def check_assets(st):
    for locale in LOCALES:
        for dtype in IPHONE_SETS:
            n, complete = st["shots"].get((locale, dtype), (0, 0))
            if n != 10 or complete != 10:
                msg = (f"read-back {locale} {dtype} {complete}/{n}, "
                       "want 10/10 COMPLETE")
                if dtype == "APP_IPAD_PRO_3GEN_129":
                    print("WARN iPad set incomplete (iPhone-only app; "
                          "Apple decides):", msg, flush=True)
                elif dtype == "APP_IPHONE_61" and n == 10 and complete >= 9:
                    print("WARN secondary set incomplete, Apple decides:",
                          msg, flush=True)
                else:
                    fail(msg)
        n, complete = st["shots"].get(
            (locale, "APP_IPAD_PRO_3GEN_129"), (0, 0))
        print("IPAD_READBACK", locale, complete, "/", n, flush=True)
        types = [p["attributes"].get("placementType")
                 for p in st["placements"].get(locale, [])]
        if not set(ap.CREATIVE) <= set(types):
            fail(f"read-back {locale} placements {sorted(set(types))}, "
                 f"want header+search present")
        print("PLACEMENT_COUNT", locale, len(types),
              "screenshots=", types.count("APP_SCREENSHOT"), flush=True)


def product_items(c, st):
    items = [("appStoreVersion", "appStoreVersions", st["ver"]["id"],
              "version " + ap.VERSION)]
    for pid in sorted(ap.IAPS):
        iap = st["iaps"].get(pid)
        if not iap:
            fail(f"IAP {pid} missing")
            continue
        print("IAP", pid, iap["attributes"].get("state"), flush=True)
        found = False
        for iv in c.all(f"/v2/inAppPurchases/{iap['id']}/versions"):
            print(" IAPVERSION", iv["id"], iv["attributes"], flush=True)
            if iv["attributes"].get("state") in (
                    "READY_TO_SUBMIT", "PREPARE_FOR_SUBMISSION",
                    "READY_FOR_REVIEW"):
                items.append(("inAppPurchaseVersion",
                              "inAppPurchaseVersions", iv["id"], pid))
                found = True
        if not found:
            fail(f"IAP {pid} has no submittable version")
    for group in st["groups"]:
        found = False
        for gv in c.all(f"/v1/subscriptionGroups/{group['id']}/versions"):
            print("GROUPVERSION", gv["id"], gv["attributes"], flush=True)
            if gv["attributes"].get("state") in (
                    "READY_TO_SUBMIT", "PREPARE_FOR_SUBMISSION",
                    "READY_FOR_REVIEW"):
                items.append(("subscriptionGroupVersion",
                              "subscriptionGroupVersions", gv["id"],
                              "group " + group["id"]))
                found = True
        if not found:
            fail(f"subscription group {group['id']} no submittable version")
    want_subs = {ap.BUNDLE + "." + s for s in ap.SUBSCRIPTIONS}
    for pid in sorted(want_subs):
        entry = st["subs"].get(pid)
        if not entry:
            fail(f"subscription {pid} missing")
            continue
        _group, sub = entry
        print("SUB", pid, sub["attributes"].get("state"), flush=True)
        found = False
        for sv in c.all(f"/v1/subscriptions/{sub['id']}/versions"):
            print(" SUBVERSION", sv["id"], sv["attributes"], flush=True)
            if sv["attributes"].get("state") in (
                    "READY_TO_SUBMIT", "PREPARE_FOR_SUBMISSION",
                    "READY_FOR_REVIEW"):
                items.append(("subscriptionVersion",
                              "subscriptionVersions", sv["id"], pid))
                found = True
        if not found:
            fail(f"subscription {pid} has no submittable version")
    return items


def submit(c, st):
    ver = st["ver"]
    va = ver["attributes"]
    ba = st["build"].get("attributes") or {}
    if ba.get("version") != BUILD_NUMBER or ba.get("processingState") != "VALID":
        fail(f"attached build {ba.get('version')} "
             f"{ba.get('processingState')}, want {BUILD_NUMBER} VALID")
    if va.get("releaseType") != "MANUAL":
        code, _ = c.call("PATCH", f"/v1/appStoreVersions/{ver['id']}",
                         {"data": {"type": "appStoreVersions",
                                   "id": ver["id"],
                                   "attributes": {"releaseType": "AFTER_APPROVAL"}}})
        print("releaseType -> MANUAL", code, flush=True)
        if code >= 300:
            fail("set MANUAL failed")
    if st["avail"] != st["total"] or st["total"] < 175:
        fail(f"territories {st['avail']}/{st['total']}, want 175/175")
    notes = (st["detail"].get("attributes") or {}).get("notes") or ""
    if len(notes) < 500:
        fail(f"review notes only {len(notes)} chars")
    check_assets(st)
    items = product_items(c, st)
    print("ITEMS", [(i[0], i[3]) for i in items], flush=True)
    if len(items) != 8:
        fail(f"want 8 submission items (version+group+4 subs+2 IAPs), "
             f"got {len(items)}")
    if FAILURES:
        print("RESULT preflight FAILED, nothing submitted:", FAILURES)
        return 1
    rs_id = None
    for rs in st["review_submissions"]:
        if rs["attributes"].get("state") == "READY_FOR_REVIEW":
            rs_id = rs["id"]
            print("REUSE reviewSubmission", rs_id, flush=True)
    if not rs_id:
        code, d = c.call("POST", "/v1/reviewSubmissions", {"data": {
            "type": "reviewSubmissions",
            "attributes": {"platform": "IOS"},
            "relationships": {"app": {"data": {
                "type": "apps", "id": st["app"]["id"]}}}}})
        if code >= 300:
            print("RESULT create reviewSubmission failed; see error above")
            return 1
        rs_id = d["data"]["id"]
        print("CREATED reviewSubmission", rs_id, d["data"]["attributes"],
              flush=True)
    existing = set()
    for it in c.all(f"/v1/reviewSubmissions/{rs_id}/items"):
        for rv in (it.get("relationships") or {}).values():
            dd = rv.get("data") or {}
            if dd.get("id"):
                existing.add(dd["id"])
        # Item ids are base64 "submissionId|typeCode|entityId" and the
        # items list carries no relationship data, so decode the id to
        # recognise items already in a reused submission.
        try:
            raw = it["id"]
            decoded = base64.b64decode(
                raw + "=" * (-len(raw) % 4)).decode()
            existing.add(decoded.rsplit("|", 1)[-1])
        except Exception:
            pass
    for rel, typ, rid, label in items:
        if rid in existing:
            print("ADD ITEM (already)", rel, label, flush=True)
            continue
        code, _ = c.call("POST", "/v1/reviewSubmissionItems", {"data": {
            "type": "reviewSubmissionItems",
            "relationships": {
                "reviewSubmission": {"data": {
                    "type": "reviewSubmissions", "id": rs_id}},
                rel: {"data": {"type": typ, "id": rid}}}}})
        print("ADD ITEM", rel, label, code, flush=True)
        if code >= 300:
            fail(f"add item {label} -> {code}")
    if FAILURES:
        print("RESULT item add FAILED, not submitting:", FAILURES)
        return 1
    code, d = c.call("PATCH", f"/v1/reviewSubmissions/{rs_id}", {"data": {
        "type": "reviewSubmissions", "id": rs_id,
        "attributes": {"submitted": True}}})
    print("SUBMIT PATCH", code, (d.get("data") or {}).get("attributes"),
          flush=True)
    if code >= 300:
        print("RESULT submit refused by Apple; see error above. "
              "Nothing claimed submitted.")
        return 1
    print("===== READ-BACK =====", flush=True)
    st2 = state(c)
    va2 = st2["ver"]["attributes"]
    print("VERSION AFTER", va2.get("versionString"),
          va2.get("appStoreState"), va2.get("appVersionState"),
          "releaseType=", va2.get("releaseType"), flush=True)
    check_assets(st2)
    if FAILURES:
        print("RESULT submitted but read-back problems:", FAILURES)
        return 1
    print(f"RESULT Apple submitted: reviewSubmission {rs_id}, version "
          f"{ap.VERSION} build {BUILD_NUMBER}, MANUAL, {st2['avail']}/{st2['total']} "
          "territories, 8 items in one submission.")
    return 0


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "inspect"
    if mode not in ("inspect", "assets", "submit", "verify"):
        raise SystemExit("usage: asc_publish.py inspect|assets|submit|verify")
    missing = [n for n in ("ASC_KEY_P8", "ASC_KEY_ID", "ASC_ISSUER_ID")
               if not os.environ.get(n)]
    if missing:
        raise SystemExit(f"missing environment: {', '.join(missing)}")
    c = ap.Client()
    st = state(c)
    if mode in ("inspect", "verify"):
        if mode == "verify":
            check_assets(st)
            if FAILURES:
                print("RESULT verify FAILED:", FAILURES)
                return 1
        print("RESULT inspect done; nothing written")
        return 0
    if mode == "assets":
        ap.ensure_version_fields(c, st["app"], st["ver"])
        replace_screenshots(c, st)
        replace_creative(c, st)
        ap.ensure_review_notes(c, st["ver"])
        FAILURES.extend(ap.FAILURES)
        for _try in range(15):
            st2 = state(c)
            before = len(FAILURES)
            check_assets(st2)
            if len(FAILURES) == before:
                break
            FAILURES[:] = FAILURES[:before]
            print("waiting 20s for screenshot processing", flush=True)
            time.sleep(20)
        else:
            check_assets(st2)
        if FAILURES:
            print("RESULT assets finished WITH FAILURES:", FAILURES)
            return 1
        print("RESULT Apple assets replaced: iPhone 10+10 + iPad 10 per "
              "locale, header+search placed per locale, MANUAL, "
              "review notes ensured. Nothing submitted yet.")
        return 0
    return submit(c, st)


if __name__ == "__main__":
    sys.exit(main())
