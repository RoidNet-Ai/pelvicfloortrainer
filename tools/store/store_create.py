"""Create store records for pelvicfloortrainer where an API allows it.

Apple: register the bundle id, then try to create the App Store app
record. Play: the Developer API cannot create an app; this prints the
404 evidence. RevenueCat: create the project and both store apps if
missing, print ids and the public SDK keys (public by design, they
ship in the app). Secrets from env only, never printed.
"""
import json, os, sys, time
import jwt, requests

BUNDLE = "com.roidnet.pelvicfloortrainer"
NAME = "Pelvic Floor Trainer: Kegel"

def asc_token():
    return jwt.encode(
        {"iss": os.environ["ASC_ISSUER_ID"], "iat": int(time.time()),
         "exp": int(time.time()) + 600, "aud": "appstoreconnect-v1"},
        os.environ["ASC_KEY_P8"], algorithm="ES256",
        headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})

def asc(method, path, body=None, **params):
    r = requests.request(method, "https://api.appstoreconnect.apple.com" + path,
                         headers={"Authorization": "Bearer " + asc_token(),
                                  "Content-Type": "application/json"},
                         json=body, params=params or None, timeout=60)
    try:
        data = r.json()
    except Exception:
        data = {"raw": r.text[:500]}
    print("ASC", method, path, r.status_code, json.dumps(data)[:700], flush=True)
    return r.status_code, data

def apple():
    _, apps = asc("GET", "/v1/apps", **{"filter[bundleId]": BUNDLE})
    if apps.get("data"):
        print("APPLE_APP_EXISTS", apps["data"][0]["id"]); return
    _, bundles = asc("GET", "/v1/bundleIds", **{"filter[identifier]": BUNDLE})
    if bundles.get("data"):
        bundle_id = bundles["data"][0]["id"]
        print("BUNDLE_EXISTS", bundle_id)
    else:
        st, created = asc("POST", "/v1/bundleIds", {"data": {
            "type": "bundleIds",
            "attributes": {"name": "Pelvic Floor Trainer",
                           "identifier": BUNDLE, "platform": "IOS"}}})
        if st >= 300:
            print("BUNDLE_CREATE_FAILED"); return
        bundle_id = created["data"]["id"]
        print("BUNDLE_CREATED", bundle_id)
    # App creation: not part of the public ASC API historically; try
    # the documented shape and record the exact answer either way.
    st, created = asc("POST", "/v1/apps", {"data": {
        "type": "apps",
        "attributes": {"name": NAME, "primaryLocale": "en-US",
                       "sku": "pelvicfloortrainer"},
        "relationships": {"bundleId": {"data": {
            "type": "bundleIds", "id": bundle_id}}}}})
    if st < 300:
        print("APPLE_APP_CREATED", created["data"]["id"])
    else:
        print("APPLE_APP_CREATE_NOT_API", st)

def play():
    from google.oauth2 import service_account
    from google.auth.transport.requests import Request
    info = json.loads(os.environ["FIREBASE_SA_JSON"])
    creds = service_account.Credentials.from_service_account_info(
        info, scopes=["https://www.googleapis.com/auth/androidpublisher"])
    creds.refresh(Request())
    h = {"Authorization": "Bearer " + creds.token}
    r = requests.post(
        "https://androidpublisher.googleapis.com/androidpublisher/v3"
        f"/applications/{BUNDLE}/edits", headers=h, timeout=60)
    print("PLAY edits insert", r.status_code, r.text[:400], flush=True)
    if r.status_code < 300:
        eid = r.json()["id"]
        requests.delete(
            "https://androidpublisher.googleapis.com/androidpublisher/v3"
            f"/applications/{BUNDLE}/edits/{eid}", headers=h, timeout=60)
        print("PLAY_APP_EXISTS edit deleted")
    else:
        print("PLAY_APP_MISSING_NO_CREATE_API")

def rc(method, path, body=None):
    r = requests.request(method, "https://api.revenuecat.com/v2" + path,
                         headers={"Authorization": "Bearer " + os.environ["REVENUECAT_DEV_KEY"],
                                  "Content-Type": "application/json"},
                         json=body, timeout=60)
    try:
        data = r.json()
    except Exception:
        data = {"raw": r.text[:500]}
    print("RC", method, path, r.status_code, json.dumps(data)[:700], flush=True)
    return r.status_code, data

def revenuecat():
    _, projects = rc("GET", "/projects?limit=100")
    match = [p for p in projects.get("items", [])
             if (p.get("name") or "").lower() == "pelvicfloortrainer"]
    if match:
        project = match[0]["id"]; print("RC_PROJECT_EXISTS", project)
    else:
        st, created = rc("POST", "/projects", {"name": "pelvicfloortrainer"})
        if st >= 300:
            print("RC_PROJECT_CREATE_FAILED"); return
        project = created["id"]; print("RC_PROJECT_CREATED", project)
    _, apps = rc("GET", f"/projects/{project}/apps?limit=100")
    existing = {a.get("type"): a for a in apps.get("items", [])}
    for typ, body in [
        ("app_store", {"name": "pelvicfloortrainer", "type": "app_store",
                       "app_store": {"bundle_id": BUNDLE}}),
        ("play_store", {"name": "pelvicfloortrainer", "type": "play_store",
                        "play_store": {"package_name": BUNDLE}}),
    ]:
        if typ in existing:
            app = existing[typ]; print("RC_APP_EXISTS", typ, app["id"],
                                        "api_key", app.get("api_key"))
        else:
            st, created = rc("POST", f"/projects/{project}/apps", body)
            if st < 300:
                print("RC_APP_CREATED", typ, created["id"],
                      "api_key", created.get("api_key"))
    _, apps = rc("GET", f"/projects/{project}/apps?limit=100")
    for a in apps.get("items", []):
        print("RC_FINAL_APP", a.get("type"), a["id"], "api_key", a.get("api_key"))
    for a in apps.get("items", []):
        for suffix in ("public_api_keys", "api_keys"):
            rc("GET", f"/projects/{project}/apps/{a['id']}/{suffix}")
    print("RC_PROJECT_ID", project)

if __name__ == "__main__":
    target = sys.argv[1] if len(sys.argv) > 1 else "all"
    if target in ("all", "apple"): apple()
    if target in ("all", "play"): play()
    if target in ("all", "revenuecat"): revenuecat()
