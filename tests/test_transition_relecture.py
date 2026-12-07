"""Régressions de revue : commandes réelles, faux HOME, aucune session ni réseau."""
import io
import importlib.machinery
import importlib.util
import itertools
import json
import os
import shutil
import subprocess
import tarfile
import warnings
from unittest.mock import patch

from tests.test_themes import BIN, REPO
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
        r = self.restaurer(contenu)
        if transition == "avec":
            attendu[style] = "page"
        elif transition == "sans":
            attendu.pop(style, None)              # sans ligne : l'archive dit « origine de ce thème »
        else:
            self.assertRegex(r.stdout, r"non repris.*BUREAUX_TRANSITION")
        self.assertEqual(self.memoire(), attendu, r.stdout + r.stderr)
        self.verifier(attendu.get(style, self.origine(style)))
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

    def verifier_style_refuse(self, style):
        attendu = self.etat_local("active")
        r = self.restaurer("STYLE=" + style + "\n" + CLE + "=page\n")
        self.assertEqual(self.memoire(), attendu, r.stdout + r.stderr)
        self.verifier("pluie")
        self.assertEqual(self.commande("get", "STYLE"), "nord")
        self.assertRegex(r.stdout, r"non repris.*BUREAUX_TRANSITION")
        self.assertRegex(r.stdout, r"non repris.*STYLE")

    def test_cloud_style_refuse_absent(self):
        self.verifier_style_refuse("theme-plus-recent")

    def test_cloud_style_refuse_guillemets(self):
        self.verifier_style_refuse('"nord"')

    def test_cloud_style_local_vide(self):
        self.conf.write_text("STYLE=\n" + CLE + "=pluie\n")
        self.restaurer("STYLE=nord\n" + CLE + "=page\n")
        self.assertEqual(self.memoire(), {"noctalia": "pluie", "nord": "page"})
        self.verifier("page")

    def test_cloud_sans_style_avec_transition(self):
        attendu = self.etat_local("active")
        r = self.restaurer(CLE + "=page\n")
        self.verifier("pluie")
        self.assertEqual(self.memoire(), attendu)
        self.assertRegex(r.stdout, r"non repris.*BUREAUX_TRANSITION")

    def test_cloud_sans_style_ni_transition_ne_change_pas_la_memoire(self):
        self.etat_local("active")
        self.restaurer("DOCK=non\n")
        self.verifier("pluie")
        self.assertEqual(self.memoire(), {"nord": "pluie", "apple": "page"})

    def test_cloud_choix_egal_au_defaut_est_memorise(self):
        self.choix("pluie")
        origine = self.origine("nord")
        self.restaurer("STYLE=nord\n" + CLE + "=" + origine + "\n")
        self.verifier(origine)
        self.assertEqual(self.memoire(), {"nord": origine})
        ligne = next(r for r in json.loads(self.commande("catalogue", "--fenetre")) if r["cle"] == CLE)
        self.assertTrue(ligne["modifie"])

    def test_cloud_inconnue_theme_cible_deja_memorise(self):
        self.theme("oled")
        self.choix("fondu")
        self.theme("nord")
        self.choix("pluie")
        attendu = self.memoire()
        self.restaurer("STYLE=oled\n" + CLE + "=retiree\n")
        self.verifier("fondu")
        self.assertEqual(self.memoire(), attendu)

    def test_cloud_ancienne_sans_style_meme_sur_noctalia(self):
        self.theme("noctalia")
        self.choix("pluie")
        self.restaurer(CLE + "=page\n")
        self.verifier("pluie")
        self.assertEqual(self.memoire(), {"noctalia": "pluie"})

    def test_cloud_style_noctalia_explicite_change_theme(self):
        self.etat_local("active")
        self.restaurer("STYLE=noctalia\n" + CLE + "=page\n")
        self.assertEqual(self.commande("get", "STYLE"), "noctalia")
        self.assertEqual(self.commande("get", CLE), "page")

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

    def verifier_ecriture_refusee(self, *args):
        avant, memoire = self.preparer()
        theme = self.themes / "nord.json"
        original = theme.read_bytes()
        theme.write_text("{invalide")
        try:
            r = self.nc(*args)
            self.assertNotEqual(r.returncode, 0, r.stdout + r.stderr)
            self.assertNotIn("Traceback", r.stderr)
            self.assertEqual(self.conf.read_bytes(), avant)
        finally:
            theme.write_bytes(original)
        self.commande("appliquer")
        self.verifier("page")
        self.assertEqual(self.memoire(), memoire)

    def test_set_theme_actif_illisible(self):
        self.verifier_ecriture_refusee("set", CLE, "pluie")

    def test_set_auto_theme_actif_illisible(self):
        self.verifier_ecriture_refusee("set", CLE, "auto")

    def test_reset_theme_actif_illisible(self):
        self.verifier_ecriture_refusee("reset", CLE)

    def verifier_autre_commande_theme_illisible(self, *args):
        self.preparer()
        self.theme("oled")
        attendu = self.memoire()
        p = self.themes / "oled.json"
        original = p.read_bytes()
        p.write_text("{invalide")
        try:
            r = self.nc(*args)
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
            self.assertEqual(self.memoire(), attendu)
        finally:
            p.write_bytes(original)
        return {"commande": list(args), "code": r.returncode, "stdout": r.stdout.strip(), "stderr": r.stderr.strip()}

    def test_autre_cle_reste_modifiable_avec_theme_illisible(self):
        self.verifier_autre_commande_theme_illisible("set", "DOCK", "non")
        self.assertEqual(self.commande("get", "DOCK"), "non")

    def test_style_permet_de_sortir_du_theme_illisible(self):
        self.verifier_autre_commande_theme_illisible("set", "STYLE", "nord")
        self.assertEqual(self.commande("get", "STYLE"), "nord")

    def test_remise_autre_cle_reste_possible_avec_theme_illisible(self):
        self.verifier_autre_commande_theme_illisible("reset", "DOCK")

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
    def test_style_vide_set_et_remise(self):
        self.conf.write_text('STYLE=\n' + MEMOIRE + '={"oled":"fondu"}\n')
        self.choix("page")
        self.assertEqual(self.memoire(), {"noctalia": "page", "oled": "fondu"})
        self.assertEqual(self.commande("get", CLE), "page")
        ligne = next(r for r in json.loads(self.commande("catalogue", "--json")) if r["cle"] == CLE)
        self.assertTrue(ligne["modifie"])
        self.commande("reset", CLE)
        self.assertEqual(self.memoire(), {"oled": "fondu"})
        self.assertEqual(self.commande("get", CLE), "auto")

    def test_style_vide_migration_et_reapplication(self):
        self.conf.write_text("STYLE=\n" + CLE + "=page\n")
        self.commande("appliquer")
        self.assertEqual(self.memoire(), {"noctalia": "page"})
        self.assertEqual(self.lignes_style()["STYLE"], "noctalia")
        self.assertEqual(self.commande("get", CLE), "page")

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


class TerminalTransition:
    """Même approche que les tests Ecran voisins : curses remplacé, boucle et écritures réelles."""
    def __init__(self, touches=("r", "q")):
        self.textes = []
        self.touches = iter(touches)

    def keypad(self, valeur):
        pass

    def box(self):
        pass

    def getch(self):
        return next(self.touches)

    def getmaxyx(self):
        return 60, 600

    def timeout(self, valeur):
        pass

    def erase(self):
        self.textes = []

    def refresh(self):
        pass

    def addstr(self, y, x, texte, *args):
        self.textes.append((y, texte))

    def get_wch(self):
        return next(self.touches)


class EcranTransition(BaseTransition):
    def verifier_ecran(self, style, aide):
        self.choix("page")
        fichier = self.home / ".config/nc/style.conf"
        if style == "absent":
            fichier.unlink()
        else:
            fichier.write_text("STYLE=nord\n" + CLE + "=fondu\n")
        with patch.dict(os.environ, self.env, clear=True):
            chargeur = importlib.machinery.SourceFileLoader("reglages_ecran_transition", str(self.home / ".local/bin/nc-reglages"))
            spec = importlib.util.spec_from_loader(chargeur.name, chargeur)
            assert spec is not None
            m = importlib.util.module_from_spec(spec)
            with warnings.catch_warnings():
                warnings.simplefilter("ignore", ResourceWarning)  # lecture matérielle préexistante à l'import
                chargeur.exec_module(m)
            # Pas de wrapper curses : on pilote la vraie boucle et le vrai dessin avec un terminal de test.
            e = m.Ecran.__new__(m.Ecran)
            e.e, e.vals, e.pos = TerminalTransition(), m.lire(), {}
            e.sec = m.SECTIONS.index("Animations")
            e.focus, e.haut, e.attente, e.derniere = "items", 0, set(), 0.0
            e.msg, e.msg_err, e.msg_fin, e.lignes_r = "", False, 0.0, None
            e.ACC = e.MOD = e.OK = e.ERR = 0
            e.pos[e.sec] = next(i for i, r in enumerate(e.items()) if isinstance(r, m.R) and r.cle == CLE)
            if aide:
                e.dessiner()
                pied = " ".join(t for y, t in e.e.textes if y in (56, 57))
                self.assertIn(m.PAR_CLE[CLE].montrer(self.origine("nord")) + " (r ", pied)
            else:
                e.boucle()
                self.assertNotIn("nord", self.memoire())
                self.assertFalse(m.reglage_modifie(m.lire(), CLE))
        if not aide:
            self.assertEqual(self.commande("get", CLE), self.origine("nord"))


def cas_ecran(style, aide):
    def test(self):
        self.verifier_ecran(style, aide)
    return test


for _style, _aide in itertools.product(("absent", "retard"), (False, True)):
    setattr(EcranTransition, "test_%s_%s" % (_style, "aide" if _aide else "remise"), cas_ecran(_style, _aide))


class EcranThemeChange(BaseTransition):
    def verifier_action(self, action):
        self.choix("pluie")
        self.theme("oled")
        self.choix("fondu")
        self.theme("nord")
        with patch.dict(os.environ, self.env, clear=True):
            chargeur = importlib.machinery.SourceFileLoader("reglages_ecran_perime", str(self.home / ".local/bin/nc-reglages"))
            spec = importlib.util.spec_from_loader(chargeur.name, chargeur)
            assert spec is not None
            m = importlib.util.module_from_spec(spec)
            with warnings.catch_warnings():
                warnings.simplefilter("ignore", ResourceWarning)
                chargeur.exec_module(m)
            e = m.Ecran.__new__(m.Ecran)
            e.e, e.vals, e.pos = TerminalTransition(), m.lire(), {}
            e.sec = m.SECTIONS.index("Animations")
            e.focus, e.haut, e.attente, e.derniere = "items", 0, set(), 0.0
            e.msg, e.msg_err, e.msg_fin, e.lignes_r = "", False, 0.0, None
            e.ACC = e.MOD = e.OK = e.ERR = 0
            e.pos[e.sec] = next(i for i, r in enumerate(e.items()) if isinstance(r, m.R) and r.cle == CLE)
            # Un second vrai processus termine le changement AVANT l'action sur l'écran encore ouvert.
            if action != "origine_mise_a_jour":
                self.theme("oled")
            avant = self.conf.read_bytes()
            choix = self.origine("nord") if action in ("origine", "origine_mise_a_jour") else "page"
            indice = next(i for i, c in enumerate(m.PAR_CLE[CLE].choix()) if c[0] == choix)
            modal = TerminalTransition([ord("j")] * indice + [13])
            if action == "origine_mise_a_jour":
                def toucher():
                    c = next(modal.touches)
                    if c == 13:
                        fichier = self.themes / "nord.json"
                        theme = json.loads(fichier.read_text())
                        theme["reglages"][CLE] = "page"
                        fichier.write_text(json.dumps(theme))
                    return c
                modal.getch = toucher
            e.e = TerminalTransition(("r" if action == "remise" else "+" if action == "fleche" else "\n", "q"))
            with patch.object(m.curses, "newwin", return_value=modal):
                e.boucle()
            if action == "origine_mise_a_jour":
                self.assertEqual(self.memoire(), {"oled": "fondu"})
                self.verifier("page")
                return
            self.assertEqual(self.conf.read_bytes(), avant, self.memoire())
            self.assertEqual(e.vals.get("STYLE"), "oled", "l'écran est rafraîchi")
            self.assertIn("Le thème a changé", e.msg)
        self.assertEqual(self.memoire(), {"nord": "pluie", "oled": "fondu"})

    def test_remise_sur_theme_change(self):
        self.verifier_action("remise")

    def test_liste_sur_theme_change(self):
        self.verifier_action("liste")

    def test_origine_sur_theme_change(self):
        self.verifier_action("origine")

    def test_origine_changee_pendant_choix(self):
        self.verifier_action("origine_mise_a_jour")

    def test_fleche_sur_theme_change(self):
        self.verifier_action("fleche")


class ExportTransition(BaseTransition):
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
        avant = source.conf.read_bytes() if source.conf.exists() else None
        archive = self.r / "source.tar.gz"
        r = source.nc("creer", "--pour-le-cloud", "--sortie", str(archive), script="nc-sauvegarde")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(source.conf.read_bytes() if source.conf.exists() else None, avant,
                         "l'export ne doit pas écrire les choix locaux")
        with tarfile.open(str(archive)) as t:
            membre = t.extractfile(".config/nc/reglages.conf")
            assert membre is not None
            lignes = dict(l.split("=", 1) for l in membre.read().decode().splitlines() if "=" in l)
        self.assertNotIn(MEMOIRE, lignes)
        return archive, lignes

    def importer(self, archive):
        r = self.nc("restaurer", "--pour-le-cloud", str(archive), script="nc-sauvegarde")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_theme_par_defaut_aller_retour(self):
        source = self.source()
        source.theme("noctalia")
        source.choix("page")
        self.assertNotIn("STYLE", source.lignes())
        self.choix("pluie")
        archive, lignes = self.exporter(source)
        self.assertEqual(lignes.get("STYLE"), "noctalia")
        self.assertEqual(lignes.get(CLE), "page")
        self.importer(archive)
        self.assertEqual(self.commande("get", "STYLE"), "noctalia")
        self.verifier("page")
        self.assertEqual(self.memoire(), {"nord": "pluie", "noctalia": "page"})

    def test_choix_egal_au_defaut_aller_retour(self):
        source = self.source()
        source.choix("page")                      # une préférence d'un autre thème ne doit pas partir
        source.theme("oled")
        source.choix("fondu")
        p = source.themes / "oled.json"
        theme = json.loads(p.read_text()); theme["reglages"][CLE] = "fondu"
        p.write_text(json.dumps(theme))
        source.commande("appliquer")
        self.assertNotIn(CLE, source.lignes())
        self.choix("pluie")
        archive, lignes = self.exporter(source)
        self.assertEqual(lignes.get("STYLE"), "oled")
        self.assertEqual(lignes.get(CLE), "fondu")
        self.importer(archive)
        self.verifier("fondu")                     # le défaut du thème diffère sur le PC de destination
        attendu = {"nord": "pluie", "oled": "fondu"}
        self.assertEqual(self.memoire(), attendu)
        p = self.themes / "oled.json"
        for origine in ("fondu", "paravent"):
            theme = json.loads(p.read_text()); theme["reglages"][CLE] = origine
            p.write_text(json.dumps(theme))
            self.commande("appliquer")
            self.verifier("fondu")
            self.assertEqual(self.memoire(), attendu)

    def test_export_sans_fichier_de_reglages(self):
        source = self.source()
        source.conf.unlink()
        archive, lignes = self.exporter(source)
        self.assertEqual(lignes.get("STYLE"), "noctalia")
        self.assertNotIn(CLE, lignes)
        self.assertFalse(source.conf.exists())

    def verifier_export_inconnu(self, contenu, theme, ecartes=1, theme_invalide=False, autres=None):
        source = self.source()
        source.conf.write_text(contenu)
        if theme_invalide:
            (source.themes / "nord.json").write_text("{invalide")
        avant = source.conf.read_bytes()
        archive = self.r / "inconnue.tar.gz"
        r = source.nc("creer", "--pour-le-cloud", "--sortie", str(archive), script="nc-sauvegarde")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(source.conf.read_bytes(), avant)
        with tarfile.open(str(archive)) as t:
            membre = t.extractfile(".config/nc/reglages.conf")
            assert membre is not None
            brut = membre.read().decode()
        lignes = dict(l.split("=", 1) for l in brut.splitlines() if "=" in l)
        attendu = dict(autres or {}) if theme is None else {"STYLE": theme, CLE: ""}
        self.assertEqual(lignes, attendu)
        self.assertNotIn("future", brut)
        self.assertNotIn(MEMOIRE, brut)
        self.assertIn(str(ecartes) + " ligne(s) de réglages écartée(s)", r.stdout)
        memoire = {"noctalia": "page", "nord": "pluie", "oled": "fondu"}
        self.conf.write_text("STYLE=oled\n" + CLE + "=fondu\n" + MEMOIRE + "=" + json.dumps(memoire) + "\n")
        self.commande("appliquer")
        retour = self.nc("restaurer", "--pour-le-cloud", str(archive), script="nc-sauvegarde")
        self.assertEqual(retour.returncode, 0, retour.stdout + retour.stderr)
        style = theme or "oled"
        self.assertEqual(self.commande("get", "STYLE"), style)
        self.verifier(memoire[style])
        self.assertEqual(self.memoire(), memoire)
        if theme is None:
            for cle, valeur in (autres or {}).items():
                self.assertEqual(self.commande("get", cle), valeur)
            self.assertNotIn("non repris", retour.stdout)
        else:
            self.assertRegex(retour.stdout, r"1 réglage\(s\).*non repris.*BUREAUX_TRANSITION")
        return {"export_code": r.returncode, "export_sortie": r.stdout.strip(), "archive": lignes,
                "import_code": retour.returncode, "import_sortie": retour.stdout.strip(),
                "theme_destination": self.commande("get", "STYLE"), "transition_destination": self.commande("get", CLE),
                "memoire_destination": self.memoire(), "source_intacte": source.conf.read_bytes() == avant}

    def test_export_theme_inconnu_ne_perd_pas_la_sauvegarde(self):
        self.verifier_export_inconnu("STYLE=fantome\nHALO=non\n", None, ecartes=2)

    def test_export_theme_inconnu_garde_les_autres_reglages_valides(self):
        self.verifier_export_inconnu("STYLE=fantome\nDOCK=non\n", None, autres={"DOCK": "non"})

    def test_export_choix_inconnu_noctalia_ne_perd_pas_la_sauvegarde(self):
        self.verifier_export_inconnu(MEMOIRE + '={"noctalia":"future"}\n', "noctalia")

    def test_export_choix_inconnu_ne_perd_pas_la_sauvegarde(self):
        self.verifier_export_inconnu('STYLE=nord\n' + MEMOIRE + '={"nord":"future","oled":"page"}\n', "nord")

    def test_export_theme_invalide_ecarte_aussi_sa_transition(self):
        self.verifier_export_inconnu("STYLE=nord\n" + CLE + "=page\nHALO=non\n", None,
                                     ecartes=3, theme_invalide=True)

    def test_export_transition_effective_inconnue_comptee_comme_ecartee(self):
        self.verifier_export_inconnu("STYLE=nord\n" + CLE + "=future\n", "nord")

    def test_export_choix_non_chaine_ne_perd_pas_la_sauvegarde(self):
        for valeur in (None, True, 12, ["future"], {"future": "interdit"}):
            with self.subTest(valeur=valeur):
                self.verifier_export_inconnu("STYLE=nord\n" + MEMOIRE + "=" + json.dumps({"nord": valeur}) + "\n", "nord")

    def test_filtre_import_ignore_transition_vide(self):
        script = str(self.home / ".local/bin/nc-reglages")
        for theme in ("noctalia", "nord"):
            with self.subTest(theme=theme):
                entree = "STYLE=" + theme + "\n" + CLE + "=\nDOCK=non\n"
                r = subprocess.run([script, "pour-le-cloud"], input=entree, env=self.env,
                                   text=True, capture_output=True, timeout=30)
                self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
                self.assertEqual(r.stdout, "STYLE=" + theme + "\nDOCK=non\n")

    def test_export_commande_et_filtre_import_separes(self):
        donnees = 'STYLE=oled\n' + MEMOIRE + '={"oled":"fondu","nord":"page"}\n'
        self.commande("set", "STYLE", "nord")       # le stdin, pas le thème de ce processus, fait foi
        script = str(self.home / ".local/bin/nc-reglages")
        r = subprocess.run([script, "pour-le-cloud", "--export"], input=donnees, env=self.env,
                           text=True, capture_output=True, timeout=30)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("STYLE=oled\n", r.stdout)
        self.assertIn(CLE + "=fondu\n", r.stdout)
        self.assertNotIn(MEMOIRE, r.stdout)
        r = subprocess.run([script, "pour-le-cloud"], input="DOCK=non\n", env=self.env,
                           text=True, capture_output=True, timeout=30)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(r.stdout, "DOCK=non\n", "le filtre d'import ne doit rien ajouter du PC local")
