"""Agenda du Centre de contrôle avec Google Agenda (par un faux nc-jarvis), hors écran : rien sans le réglage, agenda du
jour, prochain événement, cache de 5 minutes et « Actualiser », erreur, bouton « + »."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
from datetime import date, timedelta
import json
from pathlib import Path
import shutil
import tempfile
import unittest

from tests import _ile_hors_ecran as he

FAUX_JARVIS = """import json, os, sys
from pathlib import Path
racine = Path(os.environ["HOME"]).parent
r = json.loads(sys.stdin.readline())
with (racine / "appels").open("a") as f:
    f.write(json.dumps(r) + "\\n")
scenario = json.loads((racine / "scenario.json").read_text())
if scenario["erreur"]:
    print(json.dumps(dict(ok=False, error=scenario["erreur"])))
    sys.exit(1)
m = r["params"]["from"][:7]
print(json.dumps(dict(ok=True, data=dict(events=[e for e in scenario["events"] if e["debut"][:7] == m], calendars=[], timezone="Europe/Paris"))))
"""
# Le mois prochain : le résultat ne dépend pas du jour où le test tourne
SUIVANT = (date.today().replace(day=1) + timedelta(days=32)).replace(day=1)
MOIS = SUIVANT.strftime("%Y-%m")
EVENEMENTS = [
    dict(id="a", titre="Dentiste", lieu="Rue A", calendrier="Perso", couleur="#1a73e8", debut=MOIS + "-21T14:00:00+02:00", fin=MOIS + "-21T15:00:00+02:00", journee=False),
    dict(id="b", titre="Vacances", lieu="", calendrier="Perso", couleur="#1a73e8", debut=MOIS + "-24", fin=MOIS + "-26", journee=True),
    dict(id="c", titre="Réunion", lieu="", calendrier="Travail", couleur="#0b8043", debut=MOIS + "-21T09:30:00+02:00", fin=MOIS + "-21T10:00:00+02:00", journee=False),
]


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class Calendrier(unittest.TestCase):
    def executer(self, scenario, google="oui", erreur=""):
        """Rend ([demandes à JARVIS], journal des faux programmes)."""
        with tempfile.TemporaryDirectory(prefix="nc-calendrier-") as d:
            root = Path(d)
            (root / "faux_jarvis.py").write_text(FAUX_JARVIS)
            (root / "scenario.json").write_text(json.dumps(dict(events=EVENEMENTS, erreur=erreur)))
            code, sortie = he.tiroir(root, "calendrier", scenario, "ILE_METEO=non\nGOOGLE_INTEGRATION=%s\n" % google,
                                     {"nc-jarvis": '[ "$1" = requete ] && exec python3 "%s/faux_jarvis.py"\nexit 0' % root})
            self.assertEqual(code, 0, sortie)
            for e in ("ReferenceError", "TypeError", "Cannot assign", "Binding loop", "is not a type"):
                self.assertNotIn(e, sortie)
            appels = root / "appels"
            return [json.loads(l) for l in appels.read_text().splitlines()] if appels.exists() else [], he.journal(root)

    def test_rien_sans_le_reglage(self):
        appels, _ = self.executer("""
            if (++test.attente < 5) return
            for (const n of ["nc-cal-plus", "nc-cal-actualiser", "nc-cal-prochain"]) verifier(!trouver(vue, n).visible, n + " visible sans le réglage")
            Qt.quit()""", google="non")
        self.assertEqual(appels, [], "aucun appel à JARVIS sans le réglage")

    def test_agenda_prochain_cache_et_plus(self):
        appels, journal = self.executer("""
            if (GoogleAgenda.enCours !== "") return
            const p = trouver(vue, "nc-cal-prochain")
            if (test.etape === 0) {
                if (!vue.agenda) return
                verifier(!p.visible && vue.evenementsJour.length === 0, "événement inventé ce mois-ci")
                vue.changerMois(1); test.etape++
            } else if (test.etape === 1) {
                if (!vue.agenda) return
                vue.jourChoisi = 21
                verifier(vue.evenementsJour.map(e => e.titre).join(",") === "Réunion,Dentiste", "agenda du 21 : " + vue.evenementsJour.map(e => e.titre).join(","))
                verifier(p.visible && p.text.indexOf("Prochain : 09:30 – 10:00 · Réunion (") === 0, "prochain : " + p.text)
                verifier([24, 25, 26].map(j => vue.evenements(j).length).join() === "1,1,0", "journée entière du 24 au 25 (fin exclue)")
                vue.jourChoisi = 24
                verifier(textes(vue).indexOf("Toute la journée · Perso") >= 0, textes(vue))
                vue.chargerAgenda(false); verifier(GoogleAgenda.enCours === "", "rechargé malgré le cache de 5 minutes")
                trouver(vue, "nc-cal-actualiser").clicked(); verifier(GoogleAgenda.enCours === "%(mois)s", "Actualiser ne recharge pas")
                test.etape++
            } else if (test.etape === 2) {
                vue.jourChoisi = 21; trouver(vue, "nc-cal-plus").clicked()
                verifier(AssistantEtat.brouillon.indexOf("%(mois)s-21") > 0 && !Etat.controleOuvert, "bouton + : " + AssistantEtat.brouillon)
                test.etape++
            } else if (test.etape++ > 6) Qt.quit()""" % dict(mois=MOIS))
        self.assertEqual([a["params"]["from"][:7] for a in appels], [date.today().strftime("%Y-%m"), MOIS, MOIS], "ce mois, le suivant, puis Actualiser")
        self.assertTrue(all(a["op"] == "google.calendar" and a["confirmed"] is False for a in appels))
        self.assertIn("nc-jarvis chat\n", journal)

    def test_erreur_puis_actualiser(self):
        appels, _ = self.executer("""
            if (GoogleAgenda.enCours !== "" || GoogleAgenda.erreur(vue.cleMois) === "") return
            verifier(textes(vue).indexOf("Google n'est pas connecté") >= 0 && !vue.agenda, "erreur non affichée : " + textes(vue))
            if (test.etape++ === 0) trouver(vue, "nc-cal-actualiser").clicked()
            else Qt.quit()""", erreur="Google n'est pas connecté")
        self.assertEqual(len(appels), 2)


if __name__ == "__main__":
    unittest.main()
