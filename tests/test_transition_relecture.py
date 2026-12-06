"""Régressions de revue : commandes réelles, faux HOME, aucune session ni réseau."""
import io
import itertools
import json
import os
import shutil
import subprocess
import tarfile

from tests.test_themes import BIN
from tests.test_transition_par_theme import BaseTransition, CLE, MEMOIRE


class ImportsTransition(BaseTransition):
    def setUp(self):
        super().setUp()
        shutil.copy(BIN / "nc-sauvegarde", self.home / ".local/bin/nc-sauvegarde")

    def restaurer(self, contenu, cloud=True, avec_code=False):
        archive = self.r / "archive.tar.gz"
        brut = contenu.encode("utf-8")
        with tarfile.open(str(archive), "w:gz", format=tarfile.USTAR_FORMAT) as t:
            membre = tarfile.TarInfo(".config/nc/reglages.conf")
            membre.size = len(brut)
            t.addfile(membre, io.BytesIO(brut))
        # Même argv que nc-cloud::sauvegarde ; aucun vrai service cloud.
        args = ["/usr/bin/python3", "-I", str(self.home / ".local/bin/nc-sauvegarde"), "restaurer"]
        if cloud:
            args.append("--pour-le-cloud")
        if avec_code:
            args.append("--avec-code")
        r = subprocess.run(args + [str(archive)], env=self.env, cwd=str(self.home),
                           capture_output=True, text=True, timeout=60)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        return r

    def etat_local(self, etat):
        memoires = {"absente": None, "vide": {}, "active": {"nord": "pluie", "apple": "page"},
                    "autres": {"apple": "page"}}
        memoire = memoires[etat]
        lignes = ["STYLE=nord"]
        if memoire is None or "nord" in memoire:
            lignes.append(CLE + "=pluie")
        if memoire is not None:
            lignes.append(MEMOIRE + "=" + json.dumps(memoire))
        self.conf.write_text("\n".join(lignes) + "\n")
        return dict(memoire) if memoire is not None else {"nord": "pluie"}

    def verifier_cloud(self, etat, transition, style, archive_memoire):
        attendu = self.etat_local(etat)
        contenu = "STYLE=" + style + "\n"
        if transition != "sans":
            contenu += CLE + "=" + ("page" if transition == "avec" else "retiree") + "\n"
        if archive_memoire:
            contenu += MEMOIRE + '={"nord":"paravent","oled":"paravent","apple":"fondu"}\n'
        self.restaurer(contenu)
        if transition == "avec":
            attendu[style] = "page"
        else:
            attendu.pop(style, None)              # sans ligne : l'archive dit « origine de ce thème »
        self.assertEqual(self.memoire(), attendu)
        self.verifier("page" if transition == "avec" else self.origine(style))
        self.commande("appliquer")
        self.assertEqual(self.memoire(), attendu)

    def verifier_locale(self, transition, style, archive_memoire, avec_code=False):
        self.etat_local("active")
        contenu = "STYLE=" + style + "\n"
        if transition != "sans":
            contenu += CLE + "=" + ("page" if transition == "avec" else "retiree") + "\n"
        memoire = {"apple": "fondu"}
        if transition != "sans":
            memoire[style] = "page" if transition == "avec" else "retiree"
        if archive_memoire:
            contenu += MEMOIRE + "=" + json.dumps(memoire) + "\n"
        self.restaurer(contenu, cloud=False, avec_code=avec_code)
        self.verifier("page" if transition == "avec" else self.origine(style))
        # Une restauration locale remplace les réglages non locaux, contrairement à la fusion cloud.
        attendu = memoire if archive_memoire else (
            {style: "page" if transition == "avec" else "retiree"} if transition != "sans" else {})
        self.assertEqual(self.memoire(), attendu)

    def test_cloud_sans_style_avec_transition(self):
        self.etat_local("active")
        self.restaurer(CLE + "=page\n")
        self.verifier("page")
        self.assertEqual(self.memoire(), {"nord": "page", "apple": "page"})

    def test_cloud_sans_style_ni_transition_ne_change_pas_la_memoire(self):
        self.etat_local("active")
        self.restaurer("DOCK=non\n")
        self.verifier("pluie")
        self.assertEqual(self.memoire(), {"nord": "pluie", "apple": "page"})

    def test_cloud_creation_reelle_puis_restauration_sans_transition(self):
        self.commande("reset", CLE)
        archive = self.r / "cloud.tar.gz"
        r = self.nc("creer", "--pour-le-cloud", "--sortie", str(archive), script="nc-sauvegarde")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.choix("pluie")
        r = self.nc("restaurer", "--pour-le-cloud", str(archive), script="nc-sauvegarde")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.verifier(self.origine("nord"))
        self.assertNotIn("nord", self.memoire())


def cas_cloud(etat, transition, style, archive_memoire):
    def test(self):
        self.verifier_cloud(etat, transition, style, archive_memoire)
    return test


for _etat, _transition, _style, _memoire in itertools.product(
        ("absente", "vide", "active", "autres"), ("avec", "sans", "inconnue"), ("nord", "oled"), (False, True)):
    setattr(ImportsTransition, "test_cloud_%s_%s_%s_%s" %
            (_etat, _transition, _style, "nouvelle" if _memoire else "ancienne"),
            cas_cloud(_etat, _transition, _style, _memoire))


def cas_local(transition, style, archive_memoire, avec_code=False):
    def test(self):
        self.verifier_locale(transition, style, archive_memoire, avec_code)
    return test


for _transition, _style, _memoire in itertools.product(("avec", "sans", "inconnue"), ("nord", "oled"), (False, True)):
    setattr(ImportsTransition, "test_locale_%s_%s_%s" %
            (_transition, _style, "nouvelle" if _memoire else "ancienne"), cas_local(_transition, _style, _memoire))
for _memoire in (False, True):
    setattr(ImportsTransition, "test_locale_avec_code_%s" % ("nouvelle" if _memoire else "ancienne"),
            cas_local("avec", "oled", _memoire, avec_code=True))


class ConservationTransition(BaseTransition):
    def preparer(self):
        self.choix("page")
        self.theme("oled")
        self.choix("fondu")
        self.theme("nord")
        return self.conf.read_bytes(), self.memoire()

    def verifier_indisponible(self, etat):
        avant, memoire = self.preparer()
        copie = self.r / "themes-avant"
        shutil.copytree(self.themes, copie)
        actif = etat.startswith("actif") or etat.startswith("dossier")
        try:
            if etat.endswith("invalide"):
                (self.themes / ("nord.json" if actif else "oled.json")).write_text("{invalide")
            elif etat.endswith("absent"):
                (self.themes / ("nord.json" if actif else "oled.json")).unlink()
            elif etat == "dossier_vide":
                shutil.rmtree(self.themes)
                self.themes.mkdir()
            elif etat == "dossier_illisible":
                if os.geteuid() == 0:
                    self.skipTest("root peut lire un dossier sans permission")
                self.themes.chmod(0)
            elif etat == "dossier_non_dossier":
                shutil.rmtree(self.themes)
                self.themes.write_text("pas un dossier lisible")
            r = self.nc("appliquer")
            self.assertEqual(r.returncode, 1 if actif else 0, r.stdout + r.stderr)
            self.assertNotIn("Traceback", r.stderr)
            self.assertEqual(self.memoire(), memoire, "réapplication : aucune entrée ne doit disparaître")
            if actif:
                self.assertEqual(self.conf.read_bytes(), avant, "un thème actif refusé n'autorise aucune écriture")
        finally:
            if self.themes.is_dir():
                self.themes.chmod(0o700)
                shutil.rmtree(self.themes)
            else:
                self.themes.unlink()
            shutil.copytree(copie, self.themes)
        self.commande("appliquer")
        self.verifier("page")
        self.theme("oled")
        self.verifier("fondu")

    def test_valeur_inconnue_retrouvee_apres_mise_a_jour(self):
        self.conf.write_text('STYLE=nord\n' + MEMOIRE + '={"nord":"futur","oled":"fondu"}\n')
        self.commande("appliquer")
        self.verifier(self.origine("nord"))
        self.assertEqual(self.memoire(), {"nord": "futur", "oled": "fondu"})
        # Émuler une nouvelle version, dans le seul script du faux HOME.
        script = self.home / ".local/bin/nc-reglages"
        texte = script.read_text()
        self.assertIn('("page", L(', texte)
        script.write_text(texte.replace('("page", L(', '("futur", L('))
        self.commande("appliquer")
        self.verifier("futur")
        self.assertEqual(self.memoire(), {"nord": "futur", "oled": "fondu"})


def cas_indisponible(etat):
    def test(self):
        self.verifier_indisponible(etat)
    return test


for _etat in ("actif_invalide", "inactif_invalide", "actif_absent", "inactif_absent", "dossier_vide", "dossier_illisible", "dossier_non_dossier"):
    setattr(ConservationTransition, "test_" + _etat, cas_indisponible(_etat))


ETATS_MODIFIE = ("memoire_sans_ligne", "memoire_avec_ligne", "sans_memoire", "egale_origine", "inconnue", "autres_seulement")


def preparer_modifie(base, etat):
    origine = base.origine("nord")
    memoire = {"oled": "fondu"}
    lignes = ["STYLE=nord"]
    if etat in ("memoire_sans_ligne", "memoire_avec_ligne"):
        memoire["nord"] = "page"
    elif etat == "egale_origine":
        memoire["nord"] = origine
    elif etat == "inconnue":
        memoire["nord"] = "retiree"
    if etat == "memoire_avec_ligne":
        lignes.append(CLE + "=page")
    if etat != "sans_memoire":
        lignes.append(MEMOIRE + "=" + json.dumps(memoire))
    base.conf.write_text("\n".join(lignes) + "\n")
    modifie = etat not in ("sans_memoire", "autres_seulement")
    valeur = "page" if etat.startswith("memoire_") else origine
    return modifie, valeur, origine


class IndicateurTransition(BaseTransition):
    def verifier_indicateur(self, etat):
        modifie, valeur, origine = preparer_modifie(self, etat)
        catalogue = json.loads(self.commande("catalogue", "--json"))
        ligne = next(r for r in catalogue if r["cle"] == CLE)
        self.assertEqual(ligne["valeur"], valeur)
        self.assertEqual(ligne["modifie"], modifie, "le choix mémorisé doit rester effaçable")
        liste = next(l for l in self.commande("liste").splitlines() if l.endswith(CLE))
        self.assertEqual("●" in liste, modifie)
        self.commande("reset", CLE)
        self.verifier(origine)
        self.assertEqual(self.memoire(), {} if etat == "sans_memoire" else {"oled": "fondu"})
        ligne = next(r for r in json.loads(self.commande("catalogue", "--json")) if r["cle"] == CLE)
        self.assertFalse(ligne["modifie"])


def cas_indicateur(etat):
    def test(self):
        self.verifier_indicateur(etat)
    return test


for _etat in ETATS_MODIFIE:
    setattr(IndicateurTransition, "test_" + _etat, cas_indicateur(_etat))
