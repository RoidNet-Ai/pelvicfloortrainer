"""Read-only AdMob lookup by display name: prints app + unit ids.
Used to pin the surplus nooraniqaida.learnquran records (that app has
no ads by owner rule, so its manual records are surplus) to this app
until the console rename, which has no API. Secrets from env only.
"""
import json, os, sys, urllib.parse, urllib.request

NAME = sys.argv[1] if len(sys.argv) > 1 else "nooraniqaida.learnquran"

def http(method, url, data=None, headers=None, form=False):
    body = None
    if data is not None:
        body = urllib.parse.urlencode(data).encode() if form else json.dumps(data).encode()
    req = urllib.request.Request(url, data=body, method=method, headers=headers or {})
    with urllib.request.urlopen(req, timeout=60) as resp:
        return json.loads(resp.read().decode() or "{}")

token = http("POST", "https://oauth2.googleapis.com/token", {
    "client_id": os.environ["ADMOB_CLIENT_ID"].strip(),
    "client_secret": os.environ["ADMOB_CLIENT_SECRET"].strip(),
    "refresh_token": os.environ["ADMOB_REFRESH_TOKEN"].strip(),
    "grant_type": "refresh_token"}, form=True)["access_token"]
auth = {"Authorization": "Bearer " + token}
acct = http("GET", "https://admob.googleapis.com/v1/accounts", headers=auth)["account"][0]["name"]
print("ACCOUNT", acct)

def list_all(resource, key):
    items, page = [], None
    while True:
        params = {"pageSize": "100"}
        if page: params["pageToken"] = page
        payload = http("GET", f"https://admob.googleapis.com/v1/{acct}/{resource}?"
                       + urllib.parse.urlencode(params), headers=auth)
        items.extend(payload.get(key, []))
        page = payload.get("nextPageToken")
        if not page: return items

apps = list_all("apps", "apps")
units = list_all("adUnits", "adUnits")
def display(a):
    return ((a.get("manualAppInfo") or {}).get("displayName")
            or (a.get("linkedAppInfo") or {}).get("displayName")
            or a.get("displayName") or "")
for a in apps:
    if display(a).strip().lower() == NAME.lower():
        print("APP", a.get("platform"), a.get("appId"), repr(display(a)),
              "approval", a.get("appApprovalState"))
        for u in sorted([u for u in units if u.get("appId") == a.get("appId")],
                        key=lambda x: x.get("adFormat", "")):
            print("UNIT", a.get("platform"), u.get("adFormat"),
                  u.get("adUnitId"), repr(u.get("displayName")))
