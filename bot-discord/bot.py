"""Bot Discord di Stellar: giochi gratis, sconti di Steam e sondaggi della comunità.

Lo avvia GitHub una volta al giorno (.github/workflows/bot-discord.yml).
Gli indirizzi dei canali stanno solo nei Secrets di GitHub:
DISCORD_GIOCHI e DISCORD_SONDAGGI. Se uno manca, quella parte resta spenta.

    python bot.py --prova    mostra i messaggi senza mandarli
"""
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from zoneinfo import ZoneInfo

QUI = Path(__file__).resolve().parent
STATO = Path(os.environ.get("STATO", QUI / "stato" / "stato.json"))
ROMA = ZoneInfo("Europe/Rome")
VIOLA = 0x8B5CF6

EPIC = ("https://store-site-backend-static.ak.epicgames.com/freeGamesPromotions"
        "?locale=it&country=IT&allowCountries=IT")
GAMERPOWER = "https://www.gamerpower.com/api/giveaways?platform=steam&type=game"
STEAM = "https://store.steampowered.com/api/featuredcategories?cc=it&l=italian"
WEBHOOK = re.compile(r"https://(ptb\.|canary\.)?discord(app)?\.com/api/(v\d+/)?webhooks/\d+/[\w-]+")

SCONTO_MINIMO = 50
MAX_SCONTI = 5
MAX_GRATIS = 10          # limite di Discord per un messaggio
GIORNI_RECUPERO = 3      # un sondaggio saltato si pubblica entro 3 giorni, poi si lascia perdere
GIORNI_MEMORIA = 180


# --- rete -------------------------------------------------------------------

def leggi_json(url):
    richiesta = urllib.request.Request(
        url, headers={"User-Agent": "Mozilla/5.0 (compatible; StellarBot/1.0)", "Accept": "application/json"})
    for tentativo in range(3):
        try:
            with urllib.request.urlopen(richiesta, timeout=30) as risposta:
                return json.load(risposta)
        except (OSError, ValueError):
            if tentativo == 2:
                raise
            time.sleep(5 * (tentativo + 1))


def manda(webhook, messaggio):
    """Manda a Discord. Riprova solo se Discord dice di aspettare, così non escono doppioni."""
    richiesta = urllib.request.Request(
        webhook + "?wait=true", data=json.dumps(messaggio).encode(),
        headers={"Content-Type": "application/json", "User-Agent": "DiscordBot (stellar, 1.0)"})
    for tentativo in range(3):
        try:
            with urllib.request.urlopen(richiesta, timeout=30):
                return
        except urllib.error.HTTPError as errore:
            if errore.code != 429 or tentativo == 2:
                raise
            time.sleep(min(float(errore.headers.get("Retry-After", 5)), 60))


# --- giochi gratis ----------------------------------------------------------

def quando(testo):
    return datetime.fromisoformat(testo.replace("Z", "+00:00"))


def giochi_epic(dati, adesso):
    """Solo i giochi a pagamento che adesso sono gratis, non quelli in arrivo."""
    giochi = []
    for gioco in dati["data"]["Catalog"]["searchStore"]["elements"]:
        for gruppo in (gioco.get("promotions") or {}).get("promotionalOffers") or []:
            for offerta in gruppo["promotionalOffers"]:
                inizio, fine = quando(offerta["startDate"]), quando(offerta["endDate"])
                if offerta["discountSetting"]["discountPercentage"] != 0 or not inizio <= adesso < fine:
                    continue
                immagini = {i.get("type"): i.get("url") for i in gioco.get("keyImages") or []}
                giochi.append({
                    "chiave": f"epic:{gioco['id']}:{inizio:%Y%m%d}",
                    "titolo": gioco["title"], "negozio": "Epic Games", "link": link_epic(gioco), "fine": fine,
                    "prezzo": gioco["price"]["totalPrice"]["fmtPrice"]["originalPrice"],
                    "immagine": immagini.get("OfferImageWide") or immagini.get("Thumbnail"),
                })
    return giochi


def link_epic(gioco):
    mappe = (gioco.get("offerMappings") or []) + ((gioco.get("catalogNs") or {}).get("mappings") or [])
    nomi = [m.get("pageSlug") for m in mappe] + [gioco.get("productSlug")]
    nome = next((n for n in nomi if n and n != "[]"), None)
    if not nome:
        return "https://store.epicgames.com/it/free-games"
    tipo = "bundles" if gioco.get("offerType") == "BUNDLE" else "p"
    return f"https://store.epicgames.com/it/{tipo}/{nome.removesuffix('/home')}"


def giochi_steam(dati, adesso):
    """Regali su Steam segnalati da GamerPower. Senza regali risponde con un oggetto, non con un elenco."""
    giochi = []
    for gioco in dati if isinstance(dati, list) else []:
        # Le chiavi distribuite da altri siti finiscono in fretta e chiedono iscrizioni.
        if gioco.get("status") != "Active" or "key" in gioco["title"].lower():
            print(f"GamerPower, scartato: {gioco['title']}")
            continue
        fine = None
        if gioco.get("end_date") not in (None, "", "N/A"):
            fine = datetime.fromisoformat(gioco["end_date"]).replace(tzinfo=timezone.utc)
            if fine <= adesso:
                continue
        prezzo = gioco.get("worth")
        giochi.append({
            "chiave": f"gamerpower:{gioco['id']}",
            "titolo": re.sub(r"\s*(\(Steam\)\s*)?Giveaway$", "", gioco["title"]),
            "negozio": "Steam", "link": gioco["gamerpower_url"], "fine": fine,
            "prezzo": None if prezzo == "N/A" else prezzo, "immagine": gioco.get("image"),
            "fonte": "Fonte: GamerPower.com",
        })
    return giochi


def messaggio_gratis(giochi):
    riquadri = []
    for g in giochi:
        righe = [f"**Gratis** su {g['negozio']}"]
        if g["prezzo"] and g["prezzo"] != "0":
            righe[0] += f" invece di {g['prezzo']}"
        if g["fine"]:
            istante = int(g["fine"].timestamp())
            righe.append(f"Prendilo entro <t:{istante}:f> (<t:{istante}:R>)")
        riquadro = {"title": g["titolo"][:256], "url": g["link"], "description": "\n".join(righe), "color": VIOLA}
        if g["immagine"]:
            riquadro["image"] = {"url": g["immagine"].replace(" ", "%20")}
        if g.get("fonte"):
            riquadro["footer"] = {"text": g["fonte"]}
        riquadri.append(riquadro)
    testo = "🎁 **C'è un gioco gratis!**" if len(giochi) == 1 else "🎁 **Ci sono giochi gratis!**"
    return {"username": "Stellar Giochi", "content": testo, "embeds": riquadri, "allowed_mentions": {"parse": []}}


# --- sconti della settimana -------------------------------------------------

def euro(centesimi):
    return f"{centesimi / 100:.2f} €".replace(".", ",")


def messaggio_sconti(dati):
    migliori, visti = [], set()
    for g in sorted(dati["specials"]["items"], key=lambda g: -g["discount_percent"]):
        if g["discount_percent"] < SCONTO_MINIMO or g["currency"] != "EUR" or g["id"] in visti:
            continue
        visti.add(g["id"])
        migliori.append(g)
    if not migliori:
        return None
    righe = [f"**-{g['discount_percent']}%** [{g['name']}](https://store.steampowered.com/app/{g['id']}/): "
             f"{euro(g['final_price'])} invece di {euro(g['original_price'])}" for g in migliori[:MAX_SCONTI]]
    return {"username": "Stellar Giochi", "allowed_mentions": {"parse": []}, "embeds": [{
        "title": "Sconti della settimana su Steam", "description": "\n".join(righe), "color": VIOLA,
        "footer": {"text": "I prezzi possono cambiare: controlla sempre su Steam."}}]}


# --- sondaggi ---------------------------------------------------------------

def controlla_sondaggi(sondaggi):
    """I limiti sono quelli di Discord."""
    date_viste = set()
    for s in sondaggi:
        date.fromisoformat(s["data"])
        assert s["data"] not in date_viste, f"due sondaggi con la data {s['data']}"
        date_viste.add(s["data"])
        assert 1 <= len(s["domanda"]) <= 300, f"domanda troppo lunga: {s['domanda']}"
        assert 2 <= len(s["risposte"]) <= 10, f"servono da 2 a 10 risposte: {s['domanda']}"
        assert all(1 <= len(r) <= 55 for r in s["risposte"]), f"risposta oltre 55 caratteri: {s['domanda']}"
        assert 1 <= s.get("giorni", 7) <= 32, f"durata da 1 a 32 giorni: {s['domanda']}"


def messaggio_sondaggio(s):
    return {"username": "Stellar Sondaggi", "allowed_mentions": {"parse": []}, "poll": {
        "question": {"text": s["domanda"]},
        "answers": [{"poll_media": {"text": r}} for r in s["risposte"]],
        "duration": s.get("giorni", 7) * 24, "allow_multiselect": s.get("piu_risposte", False)}}


def sondaggi_di_oggi(sondaggi, oggi):
    return [s for s in sondaggi
            if timedelta(0) <= oggi - date.fromisoformat(s["data"]) < timedelta(days=GIORNI_RECUPERO)]


# --- giro completo ----------------------------------------------------------

def leggi_stato():
    try:
        return json.loads(STATO.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return {}


def salva_stato(stato, oggi):
    limite = (oggi - timedelta(days=GIORNI_MEMORIA)).isoformat()
    STATO.parent.mkdir(parents=True, exist_ok=True)
    STATO.write_text(json.dumps({c: g for c, g in stato.items() if g >= limite}, indent=1), encoding="utf-8")


def giro(adesso, prova=False, leggi=leggi_json, spedisci=manda):
    """Restituisce il numero di problemi. Un problema in una parte non ferma le altre."""
    oggi = adesso.astimezone(ROMA).date()
    stato = leggi_stato()
    problemi = 0

    def problema(cosa, errore):
        nonlocal problemi
        problemi += 1
        # Solo il tipo e il codice: il testo completo potrebbe contenere l'indirizzo segreto.
        print(f"PROBLEMA {cosa}: {type(errore).__name__} {getattr(errore, 'code', '')}".rstrip())

    def pubblica(cosa, segreto, messaggio, chiavi):
        if prova:
            print(f"--- {cosa}\n{json.dumps(messaggio, ensure_ascii=False, indent=1)}")
            return
        webhook = os.environ.get(segreto, "").strip()
        if not webhook:
            print(f"{cosa}: manca {segreto}, non pubblicato")
            return
        if not WEBHOOK.fullmatch(webhook):
            problema(cosa, ValueError())
            print(f"{segreto} non è un indirizzo webhook di Discord")
            return
        try:
            spedisci(webhook, messaggio)
        except OSError as errore:
            problema(cosa, errore)
            return
        stato.update(dict.fromkeys(chiavi, oggi.isoformat()))
        salva_stato(stato, oggi)
        print(f"{cosa}: pubblicato")

    gratis = []
    for nome, url, estrai in (("Epic", EPIC, giochi_epic), ("GamerPower", GAMERPOWER, giochi_steam)):
        try:
            trovati = estrai(leggi(url), adesso)
            print(f"{nome}: {len(trovati)} giochi gratis")
            gratis += trovati
        except (OSError, ValueError, KeyError, TypeError) as errore:
            problema(nome, errore)
    nuovi = [g for g in gratis if g["chiave"] not in stato][:MAX_GRATIS]
    if nuovi:
        pubblica("Giochi gratis", "DISCORD_GIOCHI", messaggio_gratis(nuovi), [g["chiave"] for g in nuovi])

    # Dal venerdì alla domenica, una volta sola a settimana.
    settimana = "sconti:{0}-{1:02}".format(*oggi.isocalendar())
    if prova or (oggi.weekday() >= 4 and settimana not in stato):
        try:
            messaggio = messaggio_sconti(leggi(STEAM))
            if messaggio:
                pubblica("Sconti", "DISCORD_GIOCHI", messaggio, [settimana])
        except (OSError, ValueError, KeyError, TypeError) as errore:
            problema("Steam", errore)

    sondaggi = json.loads((QUI / "sondaggi.json").read_text(encoding="utf-8"))
    controlla_sondaggi(sondaggi)
    for s in sondaggi if prova else sondaggi_di_oggi(sondaggi, oggi):
        if f"sondaggio:{s['data']}" not in stato:
            pubblica("Sondaggio", "DISCORD_SONDAGGI", messaggio_sondaggio(s), [f"sondaggio:{s['data']}"])
    return problemi


if __name__ == "__main__":
    sys.exit(1 if giro(datetime.now(timezone.utc), prova="--prova" in sys.argv) else 0)
