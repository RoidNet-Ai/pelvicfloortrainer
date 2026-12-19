import os,sys,json,time
names=["FIREBASE_SA_JSON","ASC_KEY_P8","IOS_KEY_A","IOS_KEY_B","KEYSTORE_BASE64","KEYSTORE_STORE_PASSWORD","KEYSTORE_KEY_ALIAS","KEYSTORE_KEY_PASSWORD","REVENUECAT_DEV_KEY","ASC_SUBSCRIPTION_KEY_P8","ASC_SUBSCRIPTION_KEY_ID","ASC_SUBSCRIPTION_ISSUER_ID","TELEGRAM_API_ID","TELEGRAM_API_HASH","TELEGRAM_SESSION","TELEGRAM_CHAT_ID","ADMOB_CLIENT_ID"]
for n in names: print("SECRET",n,"present" if os.environ.get(n) else "EMPTY")
# ASC read
if os.environ.get("ASC_KEY_P8"):
    import jwt,requests
    tok=jwt.encode({"iss":os.environ.get("ASC_ISSUER_ID","b2ce6a35-e81a-49bf-8d70-71266b8ae739"),"iat":int(time.time()),"exp":int(time.time())+600,"aud":"appstoreconnect-v1"},os.environ["ASC_KEY_P8"],algorithm="ES256",headers={"kid":os.environ.get("ASC_KEY_ID","XNCL6YSP92"),"typ":"JWT"})
    h={"Authorization":"Bearer "+tok}
    for path,params in [("/v1/apps",{"filter[bundleId]":"com.roidnet.pelvicfloortrainer"}),("/v1/bundleIds",{"filter[identifier]":"com.roidnet.pelvicfloortrainer"})]:
        r=requests.get("https://api.appstoreconnect.apple.com"+path,headers=h,params=params,timeout=60)
        print("ASC",path,r.status_code,json.dumps(r.json())[:800])
# Play read
if os.environ.get("FIREBASE_SA_JSON"):
    import requests
    from google.oauth2 import service_account
    from google.auth.transport.requests import Request
    info=json.loads(os.environ["FIREBASE_SA_JSON"])
    creds=service_account.Credentials.from_service_account_info(info,scopes=["https://www.googleapis.com/auth/androidpublisher"])
    creds.refresh(Request())
    h={"Authorization":"Bearer "+creds.token}
    pkg="com.roidnet.pelvicfloortrainer"
    for path in [f"/applications/{pkg}/subscriptions",f"/applications/{pkg}/oneTimeProducts",f"/applications/{pkg}/edits"]:
        m="POST" if path.endswith("/edits") else "GET"
        r=requests.request(m,"https://androidpublisher.googleapis.com/androidpublisher/v3"+path,headers=h,timeout=60)
        print("PLAY",m,path,r.status_code,r.text[:600])
        if m=="POST" and r.status_code<300:
            eid=r.json()["id"]
            r2=requests.get(f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{pkg}/edits/{eid}/tracks",headers=h,timeout=60)
            print("PLAY tracks",r2.status_code,r2.text[:600])
            requests.delete(f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{pkg}/edits/{eid}",headers=h,timeout=60)
            print("PLAY edit deleted")
# RevenueCat read
if os.environ.get("REVENUECAT_DEV_KEY"):
    import requests
    h={"Authorization":"Bearer "+os.environ["REVENUECAT_DEV_KEY"]}
    r=requests.get("https://api.revenuecat.com/v2/projects",headers=h,params={"limit":100},timeout=60)
    print("RC projects",r.status_code)
    if r.status_code<300:
        for p in r.json().get("items",[]):
            if "pelvic" in (p.get("name") or "").lower(): print("RC MATCH",p.get("id"),p.get("name"))
        print("RC total",len(r.json().get("items",[])))
    else: print(r.text[:400])
