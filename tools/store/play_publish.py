#!/usr/bin/env python3
"""Google Play production publish for pelvicfloortrainer (Muhammad: publish).

Modes:
  inspect  read-only state (throwaway edit, deleted)
  publish  ONE edit: listings + details + icon/feature/8 screenshots per
           language + AAB upload (if versionCode not already present) +
           production release (draft on first release, EN/AR/TR release notes),
           validate,
           commit with changesNotSentForReview=false explicitly (plain
           commit retry only if Play says the parameter must not be set
           on this auto-send app), then independent read-back in a fresh
           edit. Fails loudly if read-back is short.
  verify   independent read-back only; asserts production release,
           listings, image counts and products.

Usage: play_publish.py publish <aab-path> <version-code>
Auth: PLAY_SA_JSON env (workflow maps secrets.FIREBASE_SA_JSON).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import play_prepare as pp

BASE, UPLOAD, LOCALES = pp.BASE, pp.UPLOAD, pp.LOCALES
FAILURES = []


def fail(msg):
    print("FAIL", msg, flush=True)
    FAILURES.append(msg)


def read_back(s, tag, want_code=None):
    eid = pp.new_edit(s)
    try:
        counts, tracks = pp.read_state(s, eid, tag)
        lst = s.get(f"{BASE}/edits/{eid}/listings")
        listings = {x.get("language"): x
                    for x in lst.json().get("listings", [])} if lst.ok else {}
    finally:
        s.delete(f"{BASE}/edits/{eid}")
    for lang in LOCALES:
        want = pp.repo_listing(lang)
        got = listings.get(lang) or {}
        for field in ("title", "shortDescription", "fullDescription"):
            if (got.get(field) or "").strip() != want[field].strip():
                fail(f"{tag} listing {lang} {field} does not match repo")
        for kind, n in (("icon", 1), ("featureGraphic", 1),
                        ("phoneScreenshots", 8)):
            if counts.get((lang, kind)) != n:
                fail(f"{tag} images {lang} {kind} "
                     f"{counts.get((lang, kind))} != {n}")
    prod = [t for t in tracks if t.get("track") == "production"]
    releases = prod[0].get("releases", []) if prod else []
    print(tag, "PRODUCTION releases=",
          [(r.get("status"), r.get("versionCodes"),
            [(n.get("language"), len(n.get("text") or ""))
             for n in r.get("releaseNotes", [])]) for r in releases],
          flush=True)
    if want_code is not None:
        # First release on a draft app must be created as draft
        # (Play validate: "Only releases with status draft may be
        # created on draft app"); committing on this auto-send app
        # sends it for review. completed/inProgress also pass later.
        ok = any(r.get("status") in ("draft", "completed", "inProgress")
                 and str(want_code) in [str(v) for v in
                                        r.get("versionCodes", [])]
                 and {n.get("language") for n in r.get("releaseNotes", [])}
                 >= set(LOCALES)
                 for r in releases)
        if not ok:
            fail(f"{tag} production release code {want_code} "
                 "with EN/AR/TR notes not found")
    pp.read_subscriptions(s, tag)
    pp.FAILURES.clear()
    pp.read_products(s, tag, verify=True)
    FAILURES.extend(pp.FAILURES)
    pp.FAILURES.clear()
    return counts, tracks


def publish(s, aab_path, code):
    listings = {lang: pp.repo_listing(lang) for lang in LOCALES}
    images = {lang: pp.repo_images(lang) for lang in LOCALES}
    notes = pp.release_notes()
    if not os.path.isfile(aab_path):
        raise SystemExit(f"AAB not found: {aab_path}")
    eid = pp.new_edit(s)
    try:
        pp.read_state(s, eid, "BEFORE")
        for lang in LOCALES:
            r = s.put(f"{BASE}/edits/{eid}/listings/{lang}",
                      json=listings[lang])
            pp.show(f"LISTING PUT {lang}", r)
            if not r.ok:
                fail(f"listing PUT {lang} -> {r.status_code}")
        r = s.put(f"{BASE}/edits/{eid}/details", json={
            "defaultLanguage": "en-US",
            "contactEmail": "info@roidnet.com",
            "contactPhone": "+905510185488",
            "contactWebsite": "https://roidnet.com"})
        pp.show("DETAILS PUT", r)
        if not r.ok:
            fail(f"details PUT -> {r.status_code}")
        for lang in LOCALES:
            for kind in pp.IMAGE_TYPES:
                r = s.delete(f"{BASE}/edits/{eid}/listings/{lang}/{kind}")
                pp.show(f"IMAGES DELETE {lang} {kind}", r)
                if not r.ok:
                    fail(f"images delete {lang} {kind} -> {r.status_code}")
                    continue
                for path in images[lang][kind]:
                    with open(path, "rb") as fh:
                        data = fh.read()
                    r = s.post(f"{UPLOAD}/edits/{eid}/listings/{lang}/{kind}",
                               params={"uploadType": "media"}, data=data,
                               headers={"Content-Type": "image/png"})
                    pp.show(f"IMAGE UPLOAD {lang} {kind} "
                            f"{os.path.basename(path)} {len(data)}B", r)
                    if not r.ok:
                        fail(f"image upload {path} -> {r.status_code}")
        b = s.get(f"{BASE}/edits/{eid}/bundles")
        have = [x.get("versionCode") for x in b.json().get("bundles", [])] \
            if b.ok else []
        print("BUNDLES existing", have, flush=True)
        if code in have:
            print(f"bundle {code} already uploaded; not re-uploading",
                  flush=True)
        else:
            with open(aab_path, "rb") as fh:
                data = fh.read()
            r = s.post(f"{UPLOAD}/edits/{eid}/bundles",
                       params={"uploadType": "media"}, data=data,
                       headers={"Content-Type":
                                "application/octet-stream"})
            pp.show(f"BUNDLE UPLOAD {aab_path} {len(data)}B", r)
            if not r.ok:
                fail(f"bundle upload -> {r.status_code}")
            else:
                got = r.json().get("versionCode")
                print("BUNDLE uploaded versionCode=", got, flush=True)
                if got != code:
                    fail(f"uploaded bundle versionCode {got} != {code}")
        release = {"name": f"1.1.0 ({code})", "status": "draft",
                   "versionCodes": [str(code)], "releaseNotes": notes}
        r = s.put(f"{BASE}/edits/{eid}/tracks/production",
                  json={"track": "production", "releases": [release]})
        pp.show("TRACK production PUT", r)
        if not r.ok:
            fail(f"production track PUT -> {r.status_code}")
        if FAILURES:
            s.delete(f"{BASE}/edits/{eid}")
            print("RESULT publish aborted before commit; edit discarded:",
                  FAILURES)
            return 1
        v = s.post(f"{BASE}/edits/{eid}:validate")
        print("VALIDATE", v.status_code, v.text[:2000], flush=True)
        if not v.ok:
            s.delete(f"{BASE}/edits/{eid}")
            print("RESULT validate failed; edit discarded, nothing sent")
            return 1
        r = s.post(f"{BASE}/edits/{eid}:commit",
                   params={"changesNotSentForReview": "false"})
        pp.show("COMMIT publish (changesNotSentForReview=false)", r)
        if not r.ok and "changesNotSentForReview" in r.text:
            print("auto-send app: parameter refused, retrying plain "
                  "commit (which sends for review)", flush=True)
            r = s.post(f"{BASE}/edits/{eid}:commit")
            pp.show("COMMIT publish (plain, auto-send)", r)
        if not r.ok:
            s.delete(f"{BASE}/edits/{eid}")
            print("RESULT commit refused; edit discarded:", r.text[:1000])
            return 1
        print("COMMIT ok; changes sent for review", flush=True)
    except BaseException:
        s.delete(f"{BASE}/edits/{eid}")
        raise
    read_back(s, "AFTER", want_code=code)
    if FAILURES:
        print("RESULT committed but read-back short:", FAILURES)
        return 1
    print(f"RESULT Play production published: code {code} draft release, "
          "committed/sent for review, with "
          "EN/AR/TR notes, listings + icon/feature/8 screenshots per "
          "language, committed and sent for review, read-back verified.")
    return 0


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "inspect"
    s = pp.session()
    if mode == "inspect":
        read_back(s, "INSPECT")
        print("RESULT inspect done; nothing committed")
        return 0
    if mode == "verify":
        code = int(sys.argv[2]) if len(sys.argv) > 2 else 2
        read_back(s, "VERIFY", want_code=code)
        if FAILURES:
            print("RESULT verify FAILED:", FAILURES)
            return 1
        print("RESULT verify ok")
        return 0
    if mode == "publish":
        return publish(s, sys.argv[2], int(sys.argv[3]))
    raise SystemExit("usage: play_publish.py inspect|verify [code]|"
                     "publish <aab> <code>")


if __name__ == "__main__":
    sys.exit(main())
