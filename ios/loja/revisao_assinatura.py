"""Envia o print de revisão e a nota de revisão da assinatura (App Store Connect API)."""
import hashlib, json, os, sys, time, urllib.request
import jwt  # PyJWT

KID, ISS, SUB_ID = os.environ["KID"], os.environ["ISS"], os.environ.get("SUB_ID", "6848718827")
KEY = open(os.path.expanduser("~/private_keys/AuthKey.p8")).read()
ARQ = sys.argv[1]

def token():
    agora = int(time.time())
    return jwt.encode({"iss": ISS, "iat": agora, "exp": agora + 1100, "aud": "appstoreconnect-v1"}, KEY,
                      algorithm="ES256", headers={"kid": KID, "typ": "JWT"})

def api(metodo, caminho, corpo=None):
    req = urllib.request.Request("https://api.appstoreconnect.apple.com" + caminho, method=metodo,
                                 data=json.dumps(corpo).encode() if corpo else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            t = r.read(); return json.loads(t) if t else {}
    except urllib.error.HTTPError as e:
        print(metodo, caminho, e.code, e.read().decode()[:800]); raise

# Nota de revisão da assinatura
api("PATCH", f"/v1/subscriptions/{SUB_ID}", {"data": {"type": "subscriptions", "id": SUB_ID, "attributes": {
    "reviewNote": "Monthly subscription that unlocks the couple's protection: adult-content DNS filter on all devices of the household and alerts to the spouse. 1-week free trial for new subscribers. Paywall shown after sign-up (screenshot attached). Demo account in the app review notes."}}})
print("nota de revisão: ok")

# Remove print antigo, se houver
atual = api("GET", f"/v1/subscriptions/{SUB_ID}/appStoreReviewScreenshot")
if atual.get("data"):
    api("DELETE", f"/v1/subscriptionAppStoreReviewScreenshots/{atual['data']['id']}")
    print("print antigo removido")

dados = open(ARQ, "rb").read()
r = api("POST", "/v1/subscriptionAppStoreReviewScreenshots", {"data": {"type": "subscriptionAppStoreReviewScreenshots",
    "attributes": {"fileName": os.path.basename(ARQ), "fileSize": len(dados)},
    "relationships": {"subscription": {"data": {"type": "subscriptions", "id": SUB_ID}}}}})
sid = r["data"]["id"]
for op in r["data"]["attributes"]["uploadOperations"]:
    parte = dados[op["offset"]:op["offset"] + op["length"]]
    h = {x["name"]: x["value"] for x in op["requestHeaders"]}
    urllib.request.urlopen(urllib.request.Request(op["url"], data=parte, method=op["method"], headers=h)).read()
api("PATCH", f"/v1/subscriptionAppStoreReviewScreenshots/{sid}", {"data": {"type": "subscriptionAppStoreReviewScreenshots",
    "id": sid, "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(dados).hexdigest()}}})
print("print de revisão da assinatura: enviado")
