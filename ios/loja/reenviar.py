"""Confere a versão 1.0 no App Store Connect, coloca a build pedida e reenvia para a revisão (API)."""
import json, os, sys, time, urllib.request
import jwt

KID, ISS, APP = os.environ["KID"], os.environ["ISS"], "6848718372"
KEY = open(os.path.expanduser("~/private_keys/AuthKey.p8")).read()
BUILD = os.environ.get("BUILD", "")
ENVIAR = os.environ.get("ENVIAR") == "true"

def token():
    a = int(time.time())
    return jwt.encode({"iss": ISS, "iat": a, "exp": a + 1100, "aud": "appstoreconnect-v1"}, KEY,
                      algorithm="ES256", headers={"kid": KID, "typ": "JWT"})

def api(m, c, corpo=None):
    req = urllib.request.Request("https://api.appstoreconnect.apple.com" + c, method=m,
        data=json.dumps(corpo).encode() if corpo else None,
        headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            t = r.read(); return json.loads(t) if t else {}
    except urllib.error.HTTPError as e:
        print("ERRO", m, c, e.code, e.read().decode()[:3000].replace(chr(10)," ")); raise

v = api("GET", f"/v1/apps/{APP}/appStoreVersions?filter[platform]=IOS&limit=5")["data"]
v = [x for x in v if x["attributes"]["versionString"] == "1.0"][0]
vid = v["id"]; print("versão 1.0:", v["attributes"]["appStoreState"], v["attributes"].get("releaseType"))
b = api("GET", f"/v1/appStoreVersions/{vid}/build").get("data")
print("build atual:", b and b["attributes"]["version"])

# metadados: procura outras plataformas
locs = api("GET", f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations")["data"]
for l in locs:
    a = l["attributes"]
    for campo in ("description", "promotionalText", "keywords", "whatsNew"):
        t = (a.get(campo) or "")
        achou = [p for p in ("Android", "Google Play", "Play Store", "Windows", "Samsung") if p.lower() in t.lower()]
        print(f"{a['locale']} {campo}: {len(t)} caracteres; outras plataformas: {achou or 'nenhuma'}")
    sets = api("GET", f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets")["data"]
    for s in sets:
        n = len(api("GET", f"/v1/appScreenshotSets/{s['id']}/appScreenshots")["data"])
        print("  prints", s["attributes"]["screenshotDisplayType"], n)
rd = api("GET", f"/v1/appStoreVersions/{vid}/appStoreReviewDetail").get("data")
if rd: print("notas do revisor:", len(rd["attributes"].get("notes") or ""), "caracteres; menciona Android:", "android" in (rd["attributes"].get("notes") or "").lower())

# metadados da loja (ios/loja/metadados.json) e informações para a revisão
META = os.environ.get("META") == "true"
if META:
    m = json.load(open(os.path.join(os.path.dirname(__file__), "metadados.json")))
    for l in locs:
        api("PATCH", f"/v1/appStoreVersionLocalizations/{l['id']}", {"data": {"type": "appStoreVersionLocalizations", "id": l["id"],
            "attributes": {"description": m["descricao"], "keywords": m["palavras"], "promotionalText": m["promo"], "supportUrl": m["suporte"], "marketingUrl": m["marketing"]}}})
        print("textos da versão atualizados:", l["attributes"]["locale"])
    infos = api("GET", f"/v1/apps/{APP}/appInfos")["data"]
    for inf in infos:
        if inf["attributes"].get("appStoreState") in ("READY_FOR_SALE",): continue
        for il in api("GET", f"/v1/appInfos/{inf['id']}/appInfoLocalizations")["data"]:
            api("PATCH", f"/v1/appInfoLocalizations/{il['id']}", {"data": {"type": "appInfoLocalizations", "id": il["id"],
                "attributes": {"name": m["nome"], "subtitle": m["subtitulo"]}}})
            print("nome e subtítulo atualizados:", il["attributes"]["locale"], "->", m["nome"])
    attrs = {"notes": m["notas"], "demoAccountName": m["demo_usuario"], "demoAccountRequired": True}
    if os.environ.get("DEMO_SENHA"): attrs["demoAccountPassword"] = os.environ["DEMO_SENHA"]
    if rd:
        api("PATCH", f"/v1/appStoreReviewDetails/{rd['id']}", {"data": {"type": "appStoreReviewDetails", "id": rd["id"], "attributes": attrs}})
        print("informações da revisão atualizadas (notas", len(m["notas"]), "caracteres, conta", m["demo_usuario"] + ")")

if BUILD:
    bs = api("GET", f"/v1/builds?filter[app]={APP}&filter[version]={BUILD}")["data"]
    if not bs: sys.exit(f"build {BUILD} não encontrada")
    print("build", BUILD, bs[0]["attributes"]["processingState"])
    if b is None or b["attributes"]["version"] != BUILD:
        api("PATCH", f"/v1/appStoreVersions/{vid}/relationships/build", {"data": {"type": "builds", "id": bs[0]["id"]}})
        print("build trocada para", BUILD)

subs = api("GET", f"/v1/reviewSubmissions?filter[app]={APP}&filter[platform]=IOS&limit=10")["data"]
# CANCELAR=true: tira o envio da fila (para poder editar o que fica travado durante a revisão)
if os.environ.get("CANCELAR") == "true":
    for s in subs:
        if s["attributes"]["state"] in ("WAITING_FOR_REVIEW", "READY_FOR_REVIEW", "UNRESOLVED_ISSUES", "IN_REVIEW"):
            api("PATCH", f"/v1/reviewSubmissions/{s['id']}", {"data": {"type": "reviewSubmissions", "id": s["id"], "attributes": {"canceled": True}}})
            print("envio cancelado:", s["id"], s["attributes"]["state"])
    sys.exit(0)
for s in subs:
    print("envio", s["id"], s["attributes"]["state"])
if ENVIAR:
    abertos = [s for s in subs if s["attributes"]["state"] in ("UNRESOLVED_ISSUES", "READY_FOR_REVIEW")]
    if not abertos:
        # envio novo: a versão + a assinatura + o grupo de assinaturas
        novo = api("POST", "/v1/reviewSubmissions", {"data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
            "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}})["data"]
        print("envio novo:", novo["id"])
        api("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems",
            "relationships": {"reviewSubmission": {"data": {"type": "reviewSubmissions", "id": novo["id"]}},
                              "appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
        print("item: versão 1.0")
        for tipo, rel, idx in (("subscriptionSubmissions", "subscription", "6848718827"), ("subscriptionGroupSubmissions", "subscriptionGroup", "22719180")):
            try:
                api("POST", f"/v1/{tipo}", {"data": {"type": tipo, "relationships": {rel: {"data": {"type": rel + "s", "id": idx}}}}})
                print("item:", rel)
            except Exception: print("aviso: não consegui incluir", rel, "(pode já estar incluído)")
        abertos = [novo]
    s = abertos[0]
    itens = api("GET", f"/v1/reviewSubmissions/{s['id']}/items?limit=20")["data"]
    for it in itens:
        print("item", it["id"], it["attributes"].get("state"))
        if it["attributes"].get("state") == "REJECTED":
            api("PATCH", f"/v1/reviewSubmissionItems/{it['id']}", {"data": {"type": "reviewSubmissionItems", "id": it["id"], "attributes": {"resolved": True}}})
            print("  marcado como resolvido")
    r = api("PATCH", f"/v1/reviewSubmissions/{s['id']}", {"data": {"type": "reviewSubmissions", "id": s["id"], "attributes": {"submitted": True}}})
    print("reenviado:", r["data"]["attributes"]["state"])
