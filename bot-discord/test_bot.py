import json
import os
import tempfile
import unittest
import urllib.error
from datetime import date, datetime, timezone
from pathlib import Path
from unittest import mock

import bot

VENERDI = datetime(2027, 1, 1, 17, tzinfo=timezone.utc)
SABATO = datetime(2027, 1, 2, 17, tzinfo=timezone.utc)
MERCOLEDI = datetime(2027, 1, 6, 17, tzinfo=timezone.utc)
HOOK = "https://discord.com/api/webhooks/123/segreto_abc-1"


def epic(titolo="Gioco", percento=0, inizio="2026-12-31T16:00:00.000Z", fine="2027-01-07T16:00:00.000Z", **altro):
    return {"id": titolo, "title": titolo, "offerMappings": [{"pageSlug": "gioco-1"}],
            "price": {"totalPrice": {"fmtPrice": {"originalPrice": "19,99 €"}}},
            "promotions": {"promotionalOffers": [{"promotionalOffers": [{
                "startDate": inizio, "endDate": fine, "discountSetting": {"discountPercentage": percento}}]}]}, **altro}


def catalogo(*giochi):
    return {"data": {"Catalog": {"searchStore": {"elements": list(giochi)}}}}


def power(id=1, title="Bello (Steam) Giveaway", **altro):
    return {"id": id, "title": title, "status": "Active", "end_date": "N/A", "worth": "$9.99",
            "gamerpower_url": "https://www.gamerpower.com/bello", "image": None, **altro}


def steam(*sconti):
    return {"specials": {"items": [{"id": i, "name": f"G{i}", "discount_percent": s, "currency": "EUR",
                                    "original_price": 2000, "final_price": 2000 - 20 * s}
                                   for i, s in enumerate(sconti)]}}


class Estrazione(unittest.TestCase):
    def test_epic_solo_gratis_e_attivi(self):
        dati = catalogo(epic("Si"), epic("Sconto", 50), epic("Scaduto", fine="2026-12-31T17:00:00.000Z"),
                        epic("Futuro", inizio="2027-01-07T16:00:00.000Z", fine="2027-01-14T16:00:00.000Z"),
                        epic("Nessuna", promotions=None))
        self.assertEqual([g["titolo"] for g in bot.giochi_epic(dati, VENERDI)], ["Si"])

    def test_link_epic(self):
        self.assertEqual(bot.link_epic(epic()), "https://store.epicgames.com/it/p/gioco-1")
        self.assertEqual(bot.link_epic({"offerMappings": [], "productSlug": "x/home"}), "https://store.epicgames.com/it/p/x")
        self.assertEqual(bot.link_epic({"offerMappings": None, "productSlug": "[]"}), "https://store.epicgames.com/it/free-games")

    def test_steam(self):
        dati = [power(), power(2, "Altro Steam Key Giveaway"), power(3, end_date="2026-12-01 23:59:00")]
        trovati = bot.giochi_steam(dati, VENERDI)
        self.assertEqual([g["titolo"] for g in trovati], ["Bello"])
        self.assertEqual(bot.giochi_steam({"status": 0}, VENERDI), [])

    def test_sconti(self):
        testo = bot.messaggio_sconti(steam(10, 50, 90, 60, 70, 80, 75))["embeds"][0]["description"]
        self.assertEqual(len(testo.splitlines()), bot.MAX_SCONTI)
        self.assertTrue(testo.startswith("**-90%** [G2]"))
        self.assertIn("2,00 € invece di 20,00 €", testo)
        self.assertIsNone(bot.messaggio_sconti(steam(10)))

    def test_sondaggi_veri_rispettano_i_limiti(self):
        bot.controlla_sondaggi(json.loads((bot.QUI / "sondaggi.json").read_text(encoding="utf-8")))
        with self.assertRaises(AssertionError):
            bot.controlla_sondaggi([{"data": "2027-01-01", "domanda": "?", "risposte": ["a", "b" * 56]}])

    def test_recupero_sondaggio(self):
        s = [{"data": "2027-01-02"}]
        attesi = {1: 0, 2: 1, 4: 1, 5: 0}
        for giorno, quanti in attesi.items():
            self.assertEqual(len(bot.sondaggi_di_oggi(s, date(2027, 1, giorno))), quanti)


class Giro(unittest.TestCase):
    def setUp(self):
        cartella = tempfile.TemporaryDirectory()
        self.addCleanup(cartella.cleanup)
        for modifica in (mock.patch.object(bot, "STATO", Path(cartella.name) / "s" / "stato.json"),
                         mock.patch.dict(os.environ, {"DISCORD_GIOCHI": HOOK, "DISCORD_SONDAGGI": HOOK}),
                         mock.patch("builtins.print")):
            self.stampa = modifica.start()
            self.addCleanup(modifica.stop)
        self.fonti = {bot.EPIC: catalogo(epic()), bot.GAMERPOWER: [power()], bot.STEAM: steam(80)}
        self.mandati = []

    def leggi(self, url):
        if isinstance(self.fonti[url], Exception):
            raise self.fonti[url]
        return self.fonti[url]

    def giro(self, quando, **altro):
        self.mandati.clear()
        opzioni = {"leggi": self.leggi, "spedisci": lambda url, m: self.mandati.append(m), **altro}
        return bot.giro(quando, **opzioni)

    def test_niente_doppioni(self):
        self.assertEqual(self.giro(SABATO), 0)
        self.assertEqual(len(self.mandati), 3)  # gratis, sconti, sondaggio
        self.assertEqual(self.giro(SABATO), 0)
        self.assertEqual(self.mandati, [])

    def test_sconti_solo_a_fine_settimana(self):
        self.giro(MERCOLEDI)
        self.assertEqual(len(self.mandati), 1)

    def test_una_fonte_rotta_non_ferma_le_altre(self):
        self.fonti[bot.EPIC] = {"strano": 1}
        self.fonti[bot.STEAM] = urllib.error.URLError("giù")
        self.assertEqual(self.giro(SABATO), 2)
        self.assertEqual(len(self.mandati), 2)

    def test_errore_di_discord_si_riprova_e_non_mostra_il_segreto(self):
        def rotto(url, messaggio):
            raise urllib.error.HTTPError(url, 404, "Not Found", {}, None)
        self.assertEqual(self.giro(SABATO, spedisci=rotto), 3)
        self.assertNotIn("segreto", str(self.stampa.call_args_list))
        self.giro(SABATO)
        self.assertEqual(len(self.mandati), 3)

    def test_senza_indirizzo_resta_spento(self):
        with mock.patch.dict(os.environ, {"DISCORD_GIOCHI": "", "DISCORD_SONDAGGI": ""}):
            self.assertEqual(self.giro(SABATO), 0)
        self.assertEqual(self.mandati, [])

    def test_indirizzo_sbagliato(self):
        with mock.patch.dict(os.environ, {"DISCORD_GIOCHI": "https://esempio.it/x"}):
            self.assertEqual(self.giro(MERCOLEDI), 1)
        self.assertEqual(self.mandati, [])

    def test_prova_non_manda(self):
        self.assertEqual(self.giro(MERCOLEDI, prova=True), 0)
        self.assertEqual(self.mandati, [])
        self.assertFalse(bot.STATO.exists())


if __name__ == "__main__":
    unittest.main()
