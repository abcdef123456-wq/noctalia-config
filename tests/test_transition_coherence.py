"""Cohérence de nc-sauvegarde : vraies commandes, deux faux HOME et aucune session."""
import io
import itertools
import json
from pathlib import Path
import shutil
import tarfile
import time

from tests.test_cloud import PNG
from tests.test_themes import BIN
from tests.test_transition_par_theme import BaseTransition, CLE, MEMOIRE


class CoherenceCloud(BaseTransition):
    def setUp(self):
        super().setUp()
        shutil.copy(BIN / "nc-sauvegarde", self.home / ".local/bin/nc-sauvegarde")

    def source(self):
        source = BaseTransition()
        source.setUp()
        self.addCleanup(source.doCleanups)
        shutil.copy(BIN / "nc-sauvegarde", source.home / ".local/bin/nc-sauvegarde")
        return source

    def exporter(self, source):
        archive = self.r / "source.tar.gz"
        avant = source.conf.read_bytes() if source.conf.exists() else None
        r = source.nc("creer", "--pour-le-cloud", "--sortie", str(archive), script="nc-sauvegarde")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(source.conf.read_bytes() if source.conf.exists() else None, avant)
        return archive

    def contenu(self, archive):
        with tarfile.open(str(archive)) as t:
            membre = t.extractfile(".config/nc/reglages.conf")
            assert membre is not None
            return membre.read().decode()

    def fabriquer(self, contenu):
        archive = self.r / "recue.tar.gz"
        donnees = contenu.encode()
        with tarfile.open(str(archive), "w:gz", format=tarfile.USTAR_FORMAT) as t:
            m = tarfile.TarInfo(".config/nc/reglages.conf"); m.size = len(donnees)
            t.addfile(m, io.BytesIO(donnees))
        return archive

    def voir(self, archive):
        r = self.nc("voir", "--pour-le-cloud", str(archive), script="nc-sauvegarde")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        return r.stdout

    def restaurer(self, archive, cloud=True):
        args = ["restaurer"] + (["--pour-le-cloud"] if cloud else []) + [str(archive)]
        r = self.nc(*args, script="nc-sauvegarde")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        return r

    def catalogue(self, cle):
        return next(r for r in json.loads(self.commande("catalogue", "--fenetre")) if r["cle"] == cle)

    def sans_appliquer(self):
        script = self.home / ".local/bin/nc-reglages"
        script.rename(script.with_name("nc-reglages-vrai"))
        script.write_text('''#!/usr/bin/python3
import os, sys
from pathlib import Path
if sys.argv[1:] == ["appliquer"]:
    sys.exit(1)
vrai = str(Path(__file__).with_name("nc-reglages-vrai"))
os.execv(vrai, [vrai] + sys.argv[1:])
''')
        script.chmod(0o755)

    def test_libelle_theme_vide_repli_sur_nom(self):
        for libelle, langue in itertools.product(("", "   "), ("fr", "en")):
            with self.subTest(libelle=libelle, langue=langue):
                self.ecrire_theme("personnel", libelle={"fr": libelle, "en": libelle})
                self.env["NC_LANGUE"] = langue
                archive = self.fabriquer("STYLE=personnel\n")
                attendu = ("Transition de personnel : retour à la valeur du thème." if langue == "fr" else
                           "personnel transition: back to the theme's value.")
                self.assertIn(attendu, self.voir(archive))

    def test_libelle_theme_lent_ne_bloque_pas_apercu(self):
        script = self.home / ".local/bin/nc-reglages"
        script.rename(script.with_name("nc-reglages-vrai"))
        script.write_text('''#!/usr/bin/python3
import os, sys, time
from pathlib import Path
if sys.argv[1:] == ["themes", "--json"]:
    time.sleep(15)
vrai = str(Path(__file__).with_name("nc-reglages-vrai"))
os.execv(vrai, [vrai] + sys.argv[1:])
''')
        script.chmod(0o755)
        archive = self.fabriquer("STYLE=nord\n")
        debut = time.monotonic()
        apercu = self.voir(archive)
        self.assertLess(time.monotonic() - debut, 10, "l'aperçu attend le libellé trop longtemps")
        self.assertIn("Transition de nord : retour à la valeur du thème.", apercu)

    def verifier_retour_chariot(self, valeur):
        self.choix("pluie")
        archive = self.fabriquer("STYLE=nord\r" + CLE + "=" + valeur + "\n")
        apercu = self.voir(archive)
        r = self.restaurer(archive)
        self.assertNotIn("retour à la valeur du thème", apercu, self.memoire())
        self.assertEqual(CLE in apercu, valeur == "page")
        attendu = "page" if valeur == "page" else "pluie"
        self.assertEqual(self.memoire(), {"nord": attendu})
        self.verifier(attendu)
        if valeur == "future":
            self.assertRegex(r.stdout, "1 réglage\\(s\\).*non repris.*" + CLE)

    def test_retour_chariot_transition_refusee(self):
        self.verifier_retour_chariot("future")

    def test_retour_chariot_transition_valide(self):
        self.verifier_retour_chariot("page")

    def test_compteur_export_retour_chariot(self):
        source = self.source()
        for cle, valeur in ((CLE, "page"), ("DOCK", "non")):
            with self.subTest(cle=cle):
                source.conf.write_bytes(("STYLE=nord\r" + cle + "=" + valeur + "\n").encode())
                avant = source.conf.read_bytes()
                archive = self.r / "compteur.tar.gz"
                r = source.nc("creer", "--pour-le-cloud", "--sortie", str(archive), script="nc-sauvegarde")
                self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
                self.assertIn(cle + "=" + valeur + "\n", self.contenu(archive))
                self.assertEqual(source.conf.read_bytes(), avant)
                self.assertNotIn("ligne(s) de réglages écartée(s)", r.stdout)

    def test_ligne_vide_locale_ne_devient_pas_un_choix(self):
        self.conf.write_text("STYLE=nord\n" + CLE + "=\n")
        self.assertFalse(self.catalogue(CLE)["modifie"])
        self.commande("appliquer")
        self.assertNotIn(MEMOIRE, self.lignes())
        self.assertNotIn(CLE, self.lignes())
        self.verifier(self.origine("nord"))

    def test_archive_cloud_restauree_sans_option_cloud(self):
        archive = self.fabriquer("STYLE=nord\n" + CLE + "=\n")
        self.restaurer(archive, cloud=False)
        self.assertFalse(self.catalogue(CLE)["modifie"])
        self.assertNotIn(MEMOIRE, self.lignes())
        self.verifier(self.origine("nord"))

    def test_migration_cloud_ignore_ancienne_ligne_vide(self):
        self.conf.write_text("STYLE=nord\n" + CLE + "=\n")
        self.restaurer(self.fabriquer("STYLE=oled\n" + CLE + "=page\n"))
        self.assertEqual(self.memoire(), {"oled": "page"})

    def test_remise_du_dernier_choix_retire_la_cle_de_memoire(self):
        self.choix("page")
        self.commande("reset", CLE)
        self.assertNotIn(MEMOIRE, self.lignes())

    def test_autre_ecriture_ne_garde_pas_une_memoire_vide(self):
        self.conf.write_text("STYLE=nord\n" + CLE + "=page\n" + MEMOIRE + "={}\n")
        self.commande("set", "DOCK", "non")
        self.assertNotIn(MEMOIRE, self.lignes())
        self.assertNotIn(CLE, self.lignes())
        self.verifier(self.origine("nord"))

    def test_sans_choix_nord_aller_retour_identique(self):
        source = self.source()
        original = "STYLE=nord\nLANGUE=fr\nDOCK=non\nA_MOI=2\n"
        source.conf.write_text(original)
        self.conf.write_text(original)
        self.restaurer(self.exporter(source))
        self.assertEqual(self.conf.read_text(), original)

    def verifier_theme_defaut(self, destination):
        source = self.source()
        source.theme("noctalia")
        self.theme(destination)
        self.restaurer(self.exporter(source))
        self.assertNotIn("STYLE", self.lignes())
        self.assertFalse(self.catalogue("STYLE")["modifie"])
        self.assertEqual(self.commande("get", "STYLE"), "noctalia")
        self.assertEqual(self.lignes_style()["STYLE"], "noctalia")

    def test_theme_defaut_recu_depuis_nord(self):
        self.verifier_theme_defaut("nord")

    def test_theme_defaut_recu_depuis_noctalia(self):
        self.verifier_theme_defaut("noctalia")

    def test_sans_choix_noctalia_aller_retour_identique(self):
        source = self.source()
        original = b"LANGUE=fr\nDOCK=non\nA_MOI=2\n"
        source.conf.write_bytes(original)
        self.conf.write_bytes(original)
        self.restaurer(self.exporter(source))
        self.assertEqual(self.conf.read_bytes(), original)

    def verifier_projection_avant_application(self, valeur, choix):
        memoire = {"nord": "pluie"}
        if choix:
            memoire["oled"] = choix
        self.conf.write_text("STYLE=nord\n" + CLE + "=pluie\n" + MEMOIRE + "=" + json.dumps(memoire) + "\n")
        self.sans_appliquer()
        self.restaurer(self.fabriquer("STYLE=oled\n" + CLE + "=" + valeur + "\n"))
        self.assertEqual(self.lignes().get(CLE), choix)
        self.assertEqual(self.memoire(), memoire)
        attendu = choix or self.origine("oled")
        self.assertEqual(self.commande("get", CLE), attendu)
        self.assertEqual(self.catalogue(CLE)["valeur"], attendu)
        self.assertEqual(self.catalogue(CLE)["modifie"], bool(choix))

    def verifier_apercu(self, style, valeur):
        self.choix("pluie")
        avant = self.memoire()
        contenu = ("STYLE=" + style + "\n" if style is not None else "") + CLE + "=" + valeur + "\nDOCK=non\n"
        archive = self.fabriquer(contenu)
        apercu = self.voir(archive)
        self.assertIn("1 réglage(s)", apercu)
        self.assertNotIn(CLE, apercu)
        self.assertIn("DOCK", apercu)
        r = self.restaurer(archive)
        self.assertRegex(r.stdout, "non repris.*" + CLE)
        self.assertEqual(self.memoire(), avant)
        self.verifier("pluie")
        self.assertEqual(self.commande("get", "DOCK"), "non")

    def test_parent_des_reglages_non_dossier_est_omis(self):
        source = self.source()
        shutil.rmtree(source.conf.parent)
        source.conf.parent.write_text("pas un dossier\n")
        (source.home / ".face").write_bytes(PNG)
        archive = self.exporter(source)
        with tarfile.open(str(archive)) as t:
            self.assertNotIn(".config/nc/reglages.conf", t.getnames())
            self.assertIn(".face", t.getnames())
        self.assertIn("0 réglage(s)", self.voir(archive))
        self.choix("pluie")
        self.restaurer(archive)
        self.assertEqual(self.commande("get", "STYLE"), "nord")
        self.verifier("pluie")
        self.assertEqual(self.memoire(), {"nord": "pluie"})

    def test_export_choix_entoure_d_espaces_comme_la_lecture_locale(self):
        source = self.source()
        source.conf.write_text("STYLE=nord\n" + MEMOIRE + '={"nord":" page "}\n')
        self.assertEqual(source.commande("get", CLE), source.origine("nord"))   # ignoré ici : pas « page »
        archive = self.exporter(source)
        self.assertIn(CLE + "=\n", self.contenu(archive))
        self.choix("pluie")
        self.restaurer(archive)
        self.verifier("pluie")
        self.assertEqual(self.memoire(), {"nord": "pluie"})

    def verifier_annonce_remise(self, etat, destination, anglais=False):
        if destination.endswith("avec"):
            self.choix("pluie")
        if destination.startswith("autre"):
            self.theme("oled")
            self.choix("fondu")
        avant = self.memoire()
        if etat in ("valide", "absente"):
            source = self.source()
            if etat == "valide":
                source.choix("page")
            archive = self.exporter(source)
        else:
            style = "STYLE=fantome\n" if etat == "style_refuse" else "" if etat == "sans_style" else "STYLE=nord\n"
            transition = "future" if etat == "refusee" else "" if etat == "vide" else "page"
            archive = self.fabriquer(style + CLE + "=" + transition + "\n")
        self.env["NC_LANGUE"] = "en" if anglais else "fr"
        apercu = self.voir(archive)
        annonce = "Nord transition: back to the theme's value." if anglais else "Transition de Nord : retour à la valeur du thème."
        self.assertEqual(annonce in apercu, etat == "absente", apercu)
        self.assertEqual(CLE in apercu, etat == "valide", apercu)
        attendu = dict(avant)
        if etat == "valide":
            attendu["nord"] = "page"
        elif etat == "absente":
            attendu.pop("nord", None)
        self.restaurer(archive)
        self.assertEqual(self.memoire(), attendu)
        actif = ("nord" if etat not in ("style_refuse", "sans_style") else
                 "oled" if destination.startswith("autre") else "nord")
        self.assertEqual(self.commande("get", "STYLE"), actif)
        self.verifier(attendu.get(actif, self.origine(actif)))

    def test_annonce_remise_en_anglais(self):
        self.verifier_annonce_remise("absente", "meme_avec", anglais=True)

    def verifier_export_memoire_sans_choix(self, memoire):
        source = self.source()
        source.conf.write_text("STYLE=nord\n" + CLE + "=page\n" + MEMOIRE + "=" + memoire + "\n")
        self.assertEqual(source.commande("get", CLE), source.origine("nord"))
        archive = self.exporter(source)
        self.assertNotIn(CLE + "=", self.contenu(archive))
        self.assertNotIn(CLE, self.voir(archive))
        self.choix("pluie")
        self.restaurer(archive)
        self.verifier(self.origine("nord"))
        self.assertNotIn("nord", self.memoire())


def cas_export(memoire):
    def test(self):
        self.verifier_export_memoire_sans_choix(memoire)
    return test


def cas_projection(valeur, choix):
    def test(self):
        self.verifier_projection_avant_application(valeur, choix)
    return test


def cas_apercu(style, valeur):
    def test(self):
        self.verifier_apercu(style, valeur)
    return test


def cas_annonce(etat, destination):
    def test(self):
        self.verifier_annonce_remise(etat, destination)
    return test


for _etat, _destination in itertools.product(("valide", "absente", "refusee", "vide", "style_refuse", "sans_style"),
                                            ("meme_avec", "meme_sans", "autre_avec", "autre_sans")):
    setattr(CoherenceCloud, "test_annonce_" + _etat + "_" + _destination, cas_annonce(_etat, _destination))


for _nom, _style in (("absent", None), ("refuse", "fantome"), ("guillemets", '"nord"'), ("vide", "")):
    for _valeur in ("page", ""):
        setattr(CoherenceCloud, "test_apercu_" + _nom + "_" + (_valeur or "vide"), cas_apercu(_style, _valeur))


for _valeur, _choix in itertools.product(("", "future"), (None, "fondu")):
    setattr(CoherenceCloud, "test_projection_avant_application_" + (_valeur or "vide") + "_" + (_choix or "sans_choix"),
            cas_projection(_valeur, _choix))


for _nom, _memoire in (("autres", '{"oled":"fondu"}'), ("vide", '{}'), ("liste", '[]'), ("abimee", 'texte')):
    setattr(CoherenceCloud, "test_export_pas_de_choix_" + _nom, cas_export(_memoire))
