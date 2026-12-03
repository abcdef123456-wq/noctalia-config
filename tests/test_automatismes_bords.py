"""Cas limites d'automatismes.lua : faux hl, aucun accès à la session graphique."""
import tempfile
import unittest
from pathlib import Path

from tests import test_automatismes as support


@unittest.skipUnless(support.shutil.which("lua"), "Lua requis")
class BordsAutomatismes(unittest.TestCase):
    lancer = support.Automatismes.lancer

    def test_cockpit_sur_ecran_tourne(self):
        """Le cockpit doit remplir la zone utile en portrait, pas celle d'avant la rotation."""
        for rotation in range(8):
            with self.subTest(rotation=rotation), tempfile.TemporaryDirectory() as d:
                sortie = self.lancer('''
local m = { x = 200, y = 100, width = 2500, height = 1250, scale = 1.25, transform = %d }
nc.reserve = function() return { left = 5, top = 40, right = 15, bottom = 10 } end
hl.dsp = { window = {
    resize = function(p) return { "taille", p.x, p.y } end,
    move = function(p) return { "position", p.x, p.y } end,
} }
hl.dispatch = function(p) print(table.concat(p, "\\t")) end
emettre("window.open", { class = "org.quickshell", title = "JARVIS", initial_title = "JARVIS",
    floating = true, address = "0x1", monitor = m })
''' % rotation, d)
                largeur, hauteur = (1000, 2000) if rotation % 2 else (2000, 1000)
                self.assertEqual(sortie.splitlines(), [
                    f"taille\t{largeur - 40}\t{hauteur - 70}", "position\t215\t150",
                ])

    def test_memoire_en_proportions_de_l_ecran_tourne(self):
        """La mémoire doit rester proportionnelle à la surface visible de l'écran."""
        with tempfile.TemporaryDirectory() as d:
            self.lancer('''
emettre("window.close", { class = "app", initial_title = "portrait", floating = true, address = "0x1",
    at = { x = 100, y = 200 }, size = { x = 400, y = 600 },
    monitor = { x = 0, y = 0, width = 2000, height = 1000, scale = 1, transform = 1 } })
''', d)
            note = (Path(d) / "etat/noctalia-config/fenetres-flottantes").read_text()
            self.assertEqual(note, "app|portrait=0.1000,0.1000,0.4000,0.3000")

    def test_memoire_illisible_ignoree_sans_perdre_les_autres_fenetres(self):
        """Une coordonnée abîmée ne doit bloquer ni la réouverture ni la sauvegarde suivante."""
        for indice in range(4):
            for mauvais in (".", "0..1"):
                with self.subTest(indice=indice, mauvais=mauvais), tempfile.TemporaryDirectory() as d:
                    dossier = Path(d) / "etat/noctalia-config"
                    dossier.mkdir(parents=True)
                    valeurs = ["0.1", "0.1", "0.4", "0.3"]
                    valeurs[indice] = mauvais
                    note = dossier / "fenetres-flottantes"
                    note.write_text("app|abime=" + ",".join(valeurs) + "\ntemoin|t=0.1,0.1,0.4,0.3\n")
                    sortie = self.lancer('''
local appels = 0
hl.dispatch = function() appels = appels + 1 end
emettre("window.open", { class = "app", initial_title = "abime", floating = true, address = "0x1" })
print("abime", appels)
emettre("window.open", { class = "temoin", initial_title = "t", floating = true, address = "0x2" })
print("temoin", appels)
emettre("window.close", { class = "nouvelle", initial_title = "t", floating = true, address = "0x3",
    at = { x = 100, y = 100 }, size = { x = 400, y = 300 } })
''', d)
                    self.assertEqual(sortie.splitlines(), ["abime\t0", "temoin\t2"])
                    self.assertEqual(note.read_text().splitlines(), [
                        "temoin|t=0.1000,0.1000,0.4000,0.3000",
                        "nouvelle|t=0.0500,0.1000,0.2000,0.3000",
                    ])

    def test_memoire_rejette_les_suffixes_et_les_valeurs_non_finies(self):
        cas = [
            ("suffixe", "0.1,0.1,0.4,0.3junk"),
            ("exposant", "0.1,0.1,0.4,1e5"),
            ("largeur_nulle", "0.1,0.1,0,0.3"),
            ("hauteur_nulle", "0.1,0.1,0.4,0"),
            ("largeur_negative", "0.1,0.1,-0.4,0.3"),
            ("hauteur_negative", "0.1,0.1,0.4,-0.3"),
        ]
        for indice in range(4):
            valeurs = ["0.1", "0.1", "0.4", "0.3"]
            valeurs[indice] = "9" * 400
            cas.append((f"infini_{indice}", ",".join(valeurs)))
        for nom, valeurs in cas:
            with self.subTest(nom=nom), tempfile.TemporaryDirectory() as d:
                dossier = Path(d) / "etat/noctalia-config"
                dossier.mkdir(parents=True)
                note = dossier / "fenetres-flottantes"
                note.write_text("app|abime=" + valeurs + "\ntemoin|t=0.1,0.1,0.4,0.3\n")
                sortie = self.lancer('''
local appels = 0
hl.dispatch = function() appels = appels + 1 end
emettre("window.open", { class = "app", initial_title = "abime", floating = true, address = "0x1" })
print("abime", appels)
emettre("window.open", { class = "temoin", initial_title = "t", floating = true, address = "0x2" })
print("temoin", appels)
emettre("window.close", { class = "nouvelle", initial_title = "t", floating = true, address = "0x3",
    at = { x = 100, y = 100 }, size = { x = 400, y = 300 } })
''', d)
                self.assertEqual(sortie.splitlines(), ["abime\t0", "temoin\t2"])
                self.assertEqual(note.read_text().splitlines(), [
                    "temoin|t=0.1000,0.1000,0.4000,0.3000",
                    "nouvelle|t=0.0500,0.1000,0.2000,0.3000",
                ])

    def test_memoire_ne_decoupe_pas_une_ligne_sur_un_point_virgule(self):
        """Le titre peut contenir des nombres, des signes égal et un point-virgule."""
        with tempfile.TemporaryDirectory() as d:
            dossier = Path(d) / "etat/noctalia-config"
            dossier.mkdir(parents=True)
            note = dossier / "fenetres-flottantes"
            note.write_text("app|x=0.1,0.1,0.4,0.3;app|y=0.2,0.2,0.5,0.5\n")
            sortie = self.lancer('''
local appels = 0
hl.dispatch = function() appels = appels + 1 end
for _, identite in ipairs({ { "app", "x" }, { ";app", "y" }, { "app", "y" },
    { "app", "x=0.1,0.1,0.4,0.3;app|y" } }) do
    emettre("window.open", { class = identite[1], initial_title = identite[2], floating = true, address = "0x1" })
    print(appels)
end
''', d)
            self.assertEqual(sortie.splitlines(), ["0", "0", "0", "2"])

    def test_memoire_relit_son_format_avec_egal_et_crlf(self):
        """Le dernier égal sépare la clé brute des quatre nombres écrits par window.close."""
        for titre in ("simple=fin", "titre=0.1,0.1,0.4,0.3=fin"):
            with self.subTest(titre=titre), tempfile.TemporaryDirectory() as d:
                self.lancer('''
emettre("window.close", { class = "app", initial_title = %s, floating = true, address = "0x1",
    at = { x = -100, y = -50 }, size = { x = 400, y = 300 } })
''' % support.json.dumps(titre), d)
                note = Path(d) / "etat/noctalia-config/fenetres-flottantes"
                texte = note.read_text()
                self.assertEqual(texte, f"app|{titre}=-0.0500,-0.0500,0.2000,0.3000")
                for fin in ("", "\r\n"):
                    with self.subTest(fin=repr(fin)):
                        note.write_bytes((texte + fin).encode())
                        sortie = self.lancer('''
hl.dsp = { window = {
    resize = function(p) return { "taille", p.x, p.y } end,
    move = function(p) return { "position", p.x, p.y } end,
} }
hl.dispatch = function(p) print(table.concat(p, "\\t")) end
emettre("window.open", { class = "app", initial_title = %s, floating = true, address = "0x1" })
''' % support.json.dumps(titre), d)
                        self.assertEqual(sortie.splitlines(), ["taille\t400\t300", "position\t-100\t-50"])

    def test_ecran_incomplet_ne_place_ni_ne_memorise_les_fenetres(self):
        cas = [
            "nil",
            "{ width = nil, height = 1000, scale = 1, transform = 1 }",
            "{ width = 2000, height = nil, scale = 1, transform = 1 }",
            "{ width = 0, height = 1000, scale = 1, transform = 1 }",
            "{ width = 2000, height = 0, scale = 1, transform = 1 }",
            "{ width = -1, height = 1000, scale = 1, transform = 1 }",
            "{ width = 2000, height = -1, scale = 1, transform = 1 }",
        ]
        for moniteur in cas:
            for source in ("fenetre", "actif"):
                with self.subTest(moniteur=moniteur, source=source), tempfile.TemporaryDirectory() as d:
                    dossier = Path(d) / "etat/noctalia-config"
                    dossier.mkdir(parents=True)
                    note = dossier / "fenetres-flottantes"
                    texte = "app|t=0.1,0.1,0.4,0.3"
                    note.write_text(texte)
                    sortie = self.lancer('''
local m = %s
hl.get_active_monitor = function() return %s end
local appels = 0
hl.dispatch = function() appels = appels + 1 end
nc.reserve = function() return {} end
local w = { class = "app", initial_title = "t", floating = true, address = "0x1", monitor = %s,
    at = { x = 100, y = 100 }, size = { x = 400, y = 300 } }
emettre("window.open", w)
for _, titre in ipairs({ "JARVIS", "VPN", "Garmin", "Cloud JARVIS" }) do
    emettre("window.open", { class = "org.quickshell", title = titre, initial_title = titre,
        floating = true, address = "0x2", monitor = w.monitor })
end
emettre("window.close", w)
print(appels)
''' % (moniteur, "nil" if source == "fenetre" else "m", "m" if source == "fenetre" else "nil"), d)
                    self.assertEqual(sortie, "0")
                    self.assertEqual(note.read_text(), texte)

    def test_echelle_absente_ou_non_positive_vaut_un(self):
        for echelle in ("nil", "0", "-1"):
            for source in ("fenetre", "actif"):
                with self.subTest(echelle=echelle, source=source), tempfile.TemporaryDirectory() as d:
                    dossier = Path(d) / "etat/noctalia-config"
                    dossier.mkdir(parents=True)
                    note = dossier / "fenetres-flottantes"
                    note.write_text("app|t=0.1,0.1,0.4,0.3")
                    sortie = self.lancer('''
local m = { x = 200, y = 100, width = 2000, height = 1000, scale = %s }
hl.get_active_monitor = function() return %s end
nc.reserve = function() return {} end
hl.dsp = { window = {
    resize = function(p) return { "taille", p.x, p.y } end,
    move = function(p) return { "position", p.x, p.y } end,
} }
hl.dispatch = function(p) print(table.concat(p, "\\t")) end
local w = { class = "app", initial_title = "t", floating = true, address = "0x1", monitor = %s,
    at = { x = 300, y = 200 }, size = { x = 400, y = 300 } }
emettre("window.open", w)
for _, titre in ipairs({ "JARVIS", "VPN", "Garmin", "Cloud JARVIS" }) do
    emettre("window.open", { class = "org.quickshell", title = titre, initial_title = titre,
        floating = true, address = "0x2", monitor = w.monitor })
end
emettre("window.close", w)
''' % (echelle, "nil" if source == "fenetre" else "m", "m" if source == "fenetre" else "nil"), d)
                    self.assertEqual(sortie.splitlines(), [
                        "taille\t800\t300", "position\t400\t200",
                        "taille\t1980\t980", "position\t210\t110",
                        *[ligne for _ in range(3) for ligne in ("taille\t900\t780", "position\t750\t210")],
                    ])
                    self.assertEqual(note.read_text(), "app|t=0.0500,0.1000,0.2000,0.3000")

    def test_aller_retour_fermeture_ouverture_en_portrait(self):
        for echelle in ("1.25", "nil"):
            with self.subTest(echelle=echelle), tempfile.TemporaryDirectory() as d:
                moniteur = "{ x = -1000, y = 200, width = 2500, height = 1250, scale = %s, transform = 1 }" % echelle
                self.lancer('''
emettre("window.close", { class = "app", initial_title = "portrait", floating = true, address = "0x1",
    at = { x = -900, y = 400 }, size = { x = 400, y = 600 }, monitor = %s })
''' % moniteur, d)
                sortie = self.lancer('''
hl.dsp = { window = {
    resize = function(p) return { "taille", p.x, p.y } end,
    move = function(p) return { "position", p.x, p.y } end,
} }
hl.dispatch = function(p) print(table.concat(p, "\\t")) end
emettre("window.open", { class = "app", initial_title = "portrait", floating = true, address = "0x2", monitor = %s })
''' % moniteur, d)
                self.assertEqual(sortie.splitlines(), ["taille\t400\t600", "position\t-900\t400"])

    def test_fenetres_centrees_sur_ecran_tourne(self):
        for echelle in ("1.25", "nil"):
            for titre in ("VPN", "Garmin", "Cloud JARVIS"):
                with self.subTest(echelle=echelle, titre=titre), tempfile.TemporaryDirectory() as d:
                    sortie = self.lancer('''
local m = { x = 200, y = 100, width = 2500, height = 1250, scale = %s, transform = 1 }
nc.reserve = function() return { left = 5, top = 40, right = 15, bottom = 10 } end
hl.dsp = { window = {
    resize = function(p) return { "taille", p.x, p.y } end,
    move = function(p) return { "position", p.x, p.y } end,
} }
hl.dispatch = function(p) print(table.concat(p, "\\t")) end
emettre("window.open", { class = "org.quickshell", title = %s, initial_title = %s,
    floating = true, address = "0x1", monitor = m })
''' % (echelle, support.json.dumps(titre), support.json.dumps(titre)), d)
                    largeur, hauteur = (1000, 2000) if echelle == "1.25" else (1250, 2500)
                    utile_l, utile_h = largeur - 20, hauteur - 50
                    l, h = int(min(900, utile_l * 0.92) + 0.5), int(min(780, utile_h * 0.9) + 0.5)
                    x, y = int(205 + (utile_l - l) / 2 + 0.5), int(140 + (utile_h - h) / 2 + 0.5)
                    self.assertEqual(sortie.splitlines(), [f"taille\t{l}\t{h}", f"position\t{x}\t{y}"])


if __name__ == "__main__":
    unittest.main()
