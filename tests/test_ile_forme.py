"""ILE_FORME : la forme de l'île suit le thème (pilule, encoche, rectangle, cadre, point).

- Hors écran avec le vrai qs (outils/rendu-ile.py, « -p ») : la pilule rend les états dans leurs tailles respectives ;
  l'encoche touche le bord haut, le rectangle a un coin rempli, le cadre a un voile lisible et un bord d'accent,
  le point fermé est plein au centre et transparent à 20 px.
- nc-reglages : les 5 valeurs acceptées, les autres refusées, clé acceptée dans un thème, pas dans DISTANT_PERMIS."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
from concurrent.futures import ThreadPoolExecutor
import importlib.machinery
import importlib.util
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from tests.test_rendu_ile import charger_outil, est_unie, lire_png

DEPOT = Path(__file__).resolve().parents[1]
FORMES = ("pilule", "encoche", "rectangle", "cadre", "point")


def charger_reglages():
    l = importlib.machinery.SourceFileLoader("nc_reglages_forme", str(DEPOT / "home/.local/bin/nc-reglages"))
    m = importlib.util.module_from_spec(importlib.util.spec_from_loader("nc_reglages_forme", l))
    l.exec_module(m)
    return m


def pixel(png, x, y):
    w, _, lignes = png
    return tuple(lignes[y][x * 4:x * 4 + 4])


class Reglage(unittest.TestCase):
    def test_valeurs_acceptees_et_refusees(self):
        reg = charger_reglages()
        r = reg.PAR_CLE["ILE_FORME"]
        self.assertEqual(r.defaut, "pilule")
        for v in FORMES:
            self.assertEqual(r.valider(v), v)
        for v in ("", "rond", "Encoche", "carre"):
            with self.assertRaises(ValueError):
                r.valider(v)
        self.assertNotIn("ILE_FORME", reg.DISTANT_PERMIS)

    def test_theme_accepte_la_cle(self):
        reg = charger_reglages()
        d = {"nom": "essai", "libelle": {"fr": "Essai", "en": "Test"}, "palette": {"source": "fond", "nom": ""},
             "reglages": {"ILE_FORME": "encoche"}}
        self.assertEqual(reg._verifier_theme("essai", d)["reglages"]["ILE_FORME"], "encoche")
        d["reglages"]["ILE_FORME"] = "triangle"
        with self.assertRaises(ValueError):
            reg._verifier_theme("essai", d)


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class Rendu(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.t = Path(tempfile.mkdtemp(prefix="nct-"))
        cls.addClassCleanup(shutil.rmtree, str(cls.t), True)
        cls.outil = charger_outil()
        # Les transitions sont couvertes par test_ile_une_ligne ; ici seules les tailles stabilisées comptent.
        cls.outil.ATTENTE = 450
        cls.outil.LIMITE = 8
        cls.png = {}
        cls.cadres = {}

        def capturer_forme(forme):
            d = cls.t / forme
            d.mkdir()
            return cls.rendre(d, "fermee", forme)

        with ThreadPoolExecutor(max_workers=3) as captures:
            for forme, (png, cadre) in zip(FORMES, captures.map(capturer_forme, FORMES)):
                cls.png[forme] = png
                cls.cadres[forme] = cadre

    @classmethod
    def rendre(cls, dossier, etat, forme="pilule"):
        conf = dossier / "reglages.conf"
        # Un nom de thème inconnu : l'île sans capsule dessinée, celle que ILE_FORME change (les thèmes fournis ont la leur)
        conf.write_text("STYLE=sans-theme\nILE_FORME=%s\nEFFETS=aucun\n" % forme)
        png, journal = cls.outil.rendre(etat, str(dossier), str(conf), None)
        if png is None:
            raise AssertionError(journal)
        cadre = next(l.partition("CADRE ")[2] for l in journal.splitlines() if "CADRE " in l)
        return lire_png(png), json.loads(cadre)

    def test_encoche_collee_au_bord_haut(self):
        # Le cadrage garde MARGE pixels au-dessus de l'île, même lorsque celle-ci touche le bord de la fenêtre.
        for f, y_attendu in (("pilule", 9), ("encoche", 0)):
            png = self.png[f]
            x, y, ew, eh, pw, ph = self.cadres[f]
            self.assertEqual(y, y_attendu, f)
            haut = pixel(png, png[0] // 2, self.outil.MARGE - y_attendu)
            self.assertEqual(haut[3] > 200, y_attendu == 0, "%s %s" % (f, haut))
            if y_attendu == 0:
                self.assertLess(max(haut[:3]), 60)   # la couleur de l'île (noir verre)

    def test_rectangle_coin_rempli(self):
        # le coin de la pilule est arrondi (transparent), celui du rectangle presque carré (rempli)
        def coin(f):
            w, h, lignes = self.png[f]
            ys = [y for y in range(h) if lignes[y][3::4].count(255) > 0]
            xs = [x for x in range(w) if any(l[x * 4 + 3] > 200 for l in lignes)]
            return pixel(self.png[f], xs[0] + 2, ys[0] + 2)[3]
        self.assertGreater(coin("rectangle"), 200)
        self.assertLess(coin("pilule"), 100)

    def test_cadre_voile_lisible_et_bord_accent(self):
        w, h, lignes = self.png["cadre"]
        ys = [y for y in range(h) if any(lignes[y][i] > 0 for i in range(3, w * 4, 4))]
        y0, y1 = ys[0], ys[-1]
        xs = [x for x in range(w) if any(l[x * 4 + 3] > 0 for l in lignes)]
        # un point sans texte (près du bord gauche, à mi-hauteur) : un voile du fond, ni plein ni presque transparent
        centre = pixel(self.png["cadre"], xs[0] + 6, (y0 + y1) // 2)
        self.assertTrue(150 <= centre[3] <= 220, centre)
        # le texte (blanc, palette par défaut) sur ce voile posé sur le PIRE fond d'écran (blanc) : 4,5 au moins
        a = centre[3] / 255
        dessous = [c * a + 255 * (1 - a) for c in centre[:3]]

        def lum(rgb):
            v = [x / 255 for x in rgb]
            v = [x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4 for x in v]
            return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]
        self.assertGreaterEqual((lum((255, 255, 255)) + 0.05) / (lum(dessous) + 0.05), 4.5)
        bord = pixel(self.png["cadre"], w // 2, y0)
        self.assertGreater(bord[3], 150)        # un trait net
        # le bord est coloré (accent), alors que le verre de l'île est noir sans teinte
        self.assertGreater(max(bord[:3]) - min(bord[:3]), 40)

    def test_point_ferme_plein_d_accent(self):
        w, h, lignes = self.png["point"]
        cx, cy = w // 2, h // 2
        centre = pixel(self.png["point"], cx, cy)
        self.assertGreater(centre[3], 240)
        self.assertGreater(max(centre[:3]) - min(centre[:3]), 40)   # accent coloré, pas le noir du verre
        for dx, dy in ((20, 0), (-20, 0), (0, 20), (0, -20)):
            self.assertLess(pixel(self.png["point"], cx + dx, cy + dy)[3], 40, (dx, dy))   # le fond, pas de pilule
        # la pilule d'origine, elle, couvre ce même point à 20 px
        wp, hp, _ = self.png["pilule"]
        self.assertGreater(pixel(self.png["pilule"], wp // 2 + 20, hp // 2)[3], 150)

    def test_pilule_rend_les_etats_a_la_bonne_taille(self):
        d = self.t / "etats"
        d.mkdir()
        tailles = {"fermee": self.png["pilule"][:2]}
        etats = ("musique", "survol", "volume", "notifications", "lecteur", "page", "recherche")

        def capturer_etat(etat):
            dossier = d / etat
            dossier.mkdir()
            conf = dossier / "reglages.conf"
            conf.write_text("ILE_FORME=pilule\nEFFETS=aucun\n")
            # Pour vérifier les dimensions, une seule prise suffit, même si Qt produit du RGB.
            return self.outil.essai(etat, str(dossier), str(conf), None, None, 1, forcer_alpha=True)

        with ThreadPoolExecutor(max_workers=3) as captures:
            for etat, (chemin, journal) in zip(etats, captures.map(capturer_etat, etats)):
                with self.subTest(etat=etat):
                    self.assertIsNotNone(chemin, journal)
                    w, h, lignes = png = lire_png(chemin)
                    self.assertFalse(est_unie(w, lignes), etat + " : image unie")
                    self.assertEqual(pixel(png, 0, 0)[3], 0, etat + " : coin transparent attendu")
                    tailles[etat] = (w, h)
        if len(tailles) == 8:
            wm, hm = tailles["musique"]
            self.assertGreater(tailles["survol"][0], wm)
            self.assertGreater(tailles["survol"][1], hm)
            self.assertEqual(tailles["volume"][1], hm)
            self.assertGreater(tailles["lecteur"][1], hm)
            self.assertGreater(tailles["notifications"][1], tailles["survol"][1])
            self.assertGreater(tailles["page"][1], tailles["notifications"][1])
            self.assertGreater(tailles["recherche"][1], tailles["fermee"][1])

if __name__ == "__main__":
    unittest.main()
