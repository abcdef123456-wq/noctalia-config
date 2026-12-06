"""Mises à jour de la session sur de vrais objets Git, avec un HOME jetable."""

import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


OUTIL = Path(__file__).resolve().parents[1] / 'installeur/nc-maj-fichiers.py'
STATE = '.local/state/noctalia-config'
ETAT = STATE + '/rendu-installe.json'
VERSION = '.config/nc/version-installee'
AMONT = '.config/nc/version-amont'
DEPOT = '.config/nc/depot'
PENDING = '.config/nc/installation-en-cours'
FICHIER = '.config/hypr/test.conf'
BASE = 'perso=non\n\nintermediaire=stable\n\namont=1\n'


class MajFichiers(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix='nc-maj-fichiers-')
        self.addCleanup(tmp.cleanup)
        self.rep = Path(tmp.name).resolve()
        self.home = self.rep / 'user'
        self.home.mkdir()
        self.depot = self.rep / 'clone principal'
        self.depot.mkdir()
        self.env = {k: v for k, v in os.environ.items() if not k.startswith(('GIT_', 'NC_MAJ_'))}
        self.env.update(HOME=str(self.home), GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM='1',
                        GIT_AUTHOR_NAME='Test', GIT_AUTHOR_EMAIL='test@example.invalid',
                        GIT_COMMITTER_NAME='Test', GIT_COMMITTER_EMAIL='test@example.invalid', NC_LANGUE='en')
        self.git('init', '-q', '-b', 'main')
        self.ecrire(self.depot / 'home', FICHIER, BASE)
        self.base = self.commit(self.depot, 'base')
        self.env.update(NC_MAJ_DEPOT=str(self.depot), NC_MAJ_HEAD=self.base, NC_MAJ_BRANCHE='main',
                        NC_MAJ_BASE=self.base, NC_MAJ_AMONT=self.base)
        self.bk = self.home / STATE / 'backup-20260101-000000-1'
        self.rendu = ('other', 'files', 'n', 'n', 'MONITOR=eDP-1')

    def git(self, *args, cwd=None):
        return subprocess.run(['git', *args], cwd=cwd or self.depot, env=self.env,
                              text=True, capture_output=True, check=True, timeout=5).stdout.strip()

    def commit(self, depot, texte):
        self.git('add', '-A', cwd=depot)
        self.git('commit', '-qm', texte, cwd=depot)
        return self.git('rev-parse', 'HEAD', cwd=depot)

    @staticmethod
    def ecrire(rep, rel, valeur):
        p = rep / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(valeur, encoding='utf-8')
        return p

    def lu(self, rel):
        return (self.home / rel).read_text(encoding='utf-8')

    def candidat(self):
        self.c = self.rep / 'candidat'
        self.git('worktree', 'add', '-q', '--detach', str(self.c), 'main')
        return self.c / 'home'

    def publier(self, x='candidat'):
        sha = self.commit(self.c, x)
        self.env['NC_MAJ_AMONT'] = sha
        return sha

    def lancer(self, action, repo, *params, succes=True, umask=-1, **vars):
        r = subprocess.run([sys.executable, '-I', str(OUTIL), action, str(repo), str(self.home), *map(str, params)],
                           env=dict(self.env, **vars), capture_output=True, text=True, timeout=5, umask=umask)
        if succes:
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        return r

    def installer_base(self):
        sauvegarde = self.home / STATE / 'backup-20251231-000000-1'
        sauvegarde.mkdir(parents=True)
        self.lancer('copy', self.depot, sauvegarde, *self.rendu)
        self.ecrire(self.home, VERSION, self.base + '\n')
        self.ecrire(self.home, DEPOT, str(self.depot) + '\n')

    def plan(self, **kw):
        return self.lancer('plan', self.c, self.bk, *self.rendu, **kw)

    def appliquer(self, jeton, finir=True):
        self.lancer('begin', self.c, self.bk)
        self.lancer('apply', self.c, self.bk, *self.rendu[:4], jeton, *self.rendu[4:])
        if finir:
            self.lancer('finish', self.c, self.bk)

    def test_deux_fusions_gardent_une_edition_locale_et_la_base_reste_pristine(self):
        self.installer_base()
        local = BASE.replace('perso=non', 'perso=oui')
        self.ecrire(self.home, FICHIER, local)
        sources = self.candidat()
        version2 = BASE.replace('amont=1', 'amont=2')
        self.ecrire(sources, FICHIER, version2)
        deux = self.publier()
        plan = self.plan().stdout.splitlines()
        self.assertIn(f'Merge your customizations : ~/{FICHIER}', plan)
        self.assertEqual(self.lu(FICHIER), local)
        self.assertFalse(self.bk.exists())
        self.assertFalse((self.home / PENDING).exists())
        self.appliquer(plan[0])
        self.assertEqual(self.lu(FICHIER), local.replace('amont=1', 'amont=2'))
        self.assertEqual(self.lu(DEPOT), str(self.depot) + '\n')
        self.assertEqual(self.lu(AMONT), deux + '\n')
        self.assertEqual(self.lu(VERSION), deux + '\n')
        self.git('merge', '--ff-only', deux)
        self.env.update(NC_MAJ_HEAD=deux, NC_MAJ_BASE=deux)
        self.bk = self.bk.with_name('backup-20260101-000002-1')
        self.ecrire(sources, FICHIER, version2.replace('amont=2', 'amont=3'))
        trois = self.publier('troisième version')
        plan = self.plan().stdout.splitlines()
        self.assertIn(f'Merge your customizations : ~/{FICHIER}', plan)
        self.appliquer(plan[0])
        self.assertEqual(self.lu(FICHIER), local.replace('amont=1', 'amont=3'))
        self.assertEqual(self.lu(VERSION), trois + '\n')

    def test_conflit_ne_touche_ni_les_fichiers_ni_le_journal(self):
        self.installer_base()
        local = BASE.replace('perso=non', 'perso=local')
        self.ecrire(self.home, FICHIER, local)
        sources = self.candidat()
        self.ecrire(sources, FICHIER, BASE.replace('perso=non', 'perso=amont'))
        self.ecrire(sources, '.local/bin/nouveau', 'nouveau\n')
        self.publier()
        r = self.plan(succes=False)
        self.assertEqual(r.returncode, 2, r.stderr)
        self.assertIn(f'Conflict: incompatible changes : ~/{FICHIER}', r.stdout)
        self.assertEqual(self.lu(FICHIER), local)
        self.assertFalse((self.home / '.local/bin/nouveau').exists())
        self.assertFalse(self.bk.exists())
        self.assertFalse((self.home / PENDING).exists())

    def test_rendu_courant_ne_passe_pas_pour_une_edition_locale(self):
        self.ecrire(self.depot / 'home', FICHIER, 'output=@MONITOR@\n')
        self.base = self.commit(self.depot, 'modèle écran')
        self.env.update(NC_MAJ_HEAD=self.base, NC_MAJ_BASE=self.base, NC_MAJ_AMONT=self.base)
        self.installer_base()
        self.candidat()
        self.rendu = (*self.rendu[:4], 'MONITOR=HDMI-A-1')
        plan = self.plan().stdout.splitlines()
        self.assertIn(f'Update : ~/{FICHIER}', plan)
        self.assertEqual(self.lu(FICHIER), 'output=eDP-1\n')
        self.appliquer(plan[0])
        self.assertEqual(self.lu(FICHIER), 'output=HDMI-A-1\n')

    def test_legacy_git_exact_sans_rendu_et_base_inconnue_distincte(self):
        self.ecrire(self.home, FICHIER, BASE.replace('perso=non', 'perso=local'))
        self.ecrire(self.home, VERSION, self.base + '\n')
        self.ecrire(self.home, DEPOT, str(self.depot) + '\n')
        sources = self.candidat()
        self.ecrire(sources, FICHIER, BASE.replace('amont=1', 'amont=2'))
        self.ecrire(sources, 'identique', 'candidat\n')
        self.ecrire(self.home, 'identique', 'candidat\n').chmod(0o664)
        nouveau = self.publier()
        plan = self.plan().stdout
        self.assertIn(f'Merge your customizations : ~/{FICHIER}', plan)
        self.assertNotIn('~/identique', plan)
        r = self.plan(succes=False, NC_MAJ_BASE=nouveau)
        self.assertEqual(r.returncode, 2, r.stderr)
        self.assertIn(f'Conflict: unknown installed base : ~/{FICHIER}', r.stdout)
        self.assertNotIn('~/identique', r.stdout)

    def test_modes_candidat_stables_entre_apercu_et_copie(self):
        self.installer_base()
        sources = self.candidat()
        script = '.local/bin/test-maj'
        config = self.ecrire(sources, FICHIER, BASE + 'changement\n')
        executable = self.ecrire(sources, script, '#!/bin/sh\n')
        config.chmod(0o664)
        executable.chmod(0o775)
        self.publier()
        jeton = self.plan(umask=0o002).stdout.splitlines()[0]
        config.chmod(0o600)
        executable.chmod(0o700)
        self.lancer('begin', self.c, self.bk, umask=0o077)
        self.lancer('apply', self.c, self.bk, *self.rendu[:4], jeton, *self.rendu[4:], umask=0o077)
        self.lancer('finish', self.c, self.bk, umask=0o077)
        self.assertEqual((self.home / FICHIER).stat().st_mode & 0o777, 0o644)
        self.assertEqual((self.home / script).stat().st_mode & 0o777, 0o755)

    def test_legacy_ignore_ecriture_groupe_mais_restaure_les_modes_exacts(self):
        script = '.local/bin/obsolete'
        modele = '.config/hypr/ecran.conf'
        prive = '.config/hypr/prive.conf'
        obsolete = '.config/hypr/obsolete.conf'
        self.ecrire(self.depot / 'home', script, '#!/bin/sh\n').chmod(0o755)
        self.ecrire(self.depot / 'home', modele, 'output=@MONITOR@\n')
        self.ecrire(self.depot / 'home', prive, BASE)
        self.ecrire(self.depot / 'home', obsolete, BASE)
        self.base = self.commit(self.depot, 'base historique')
        self.env.update(NC_MAJ_HEAD=self.base, NC_MAJ_BASE=self.base, NC_MAJ_AMONT=self.base)
        self.ecrire(self.home, VERSION, self.base + '\n')
        self.ecrire(self.home, DEPOT, str(self.depot) + '\n')
        historiques = {script: ('#!/bin/sh\n', 0o775), FICHIER: (BASE, 0o664),
                       modele: ('output=eDP-1\n', 0o664), prive: (BASE, 0o660), obsolete: (BASE, 0o664)}
        for rel, (contenu, mode) in historiques.items():
            self.ecrire(self.home, rel, contenu).chmod(mode)
        sources = self.candidat()
        (sources / script).unlink()
        (sources / obsolete).unlink()
        for rel in (FICHIER, prive):
            self.ecrire(sources, rel, BASE + 'changement\n')
        self.publier()
        plan = self.plan().stdout.splitlines()
        self.assertIn(f'Remove : ~/{script}', plan)
        self.assertIn(f'Remove : ~/{obsolete}', plan)
        self.assertIn(f'Update : ~/{FICHIER}', plan)
        self.assertIn(f'Update : ~/{modele}', plan)
        self.appliquer(plan[0])
        self.assertFalse((self.home / script).exists())
        self.assertFalse((self.home / obsolete).exists())
        self.assertEqual(self.lu(prive), BASE + 'changement\n')
        self.assertEqual((self.home / prive).stat().st_mode & 0o777, 0o660)
        self.assertEqual((self.home / modele).stat().st_mode & 0o777, 0o644)
        self.lancer('rollback', self.depot)
        for rel, (contenu, mode) in historiques.items():
            self.assertEqual(self.lu(rel), contenu)
            self.assertEqual((self.home / rel).stat().st_mode & 0o777, mode)

    def test_suppression_a_la_deuxieme_maj_apres_un_umask_historique(self):
        cible = self.ecrire(self.home, FICHIER, BASE)
        cible.chmod(0o664)
        self.ecrire(self.home, VERSION, self.base + '\n')
        self.ecrire(self.home, DEPOT, str(self.depot) + '\n')
        sources = self.candidat()
        self.ecrire(self.c, 'README.md', 'première mise à jour\n')
        deux = self.publier()
        self.appliquer(self.plan().stdout.splitlines()[0])
        self.assertEqual(cible.read_text(), BASE)
        self.assertEqual(cible.stat().st_mode & 0o777, 0o644)

        self.git('merge', '--ff-only', deux)
        self.env.update(NC_MAJ_HEAD=deux, NC_MAJ_BASE=deux)
        self.bk = self.bk.with_name('backup-20260101-000002-1')
        (sources / FICHIER).unlink()
        self.publier('suppression en amont')
        plan = self.plan().stdout.splitlines()
        self.assertIn(f'Remove : ~/{FICHIER}', plan)
        self.appliquer(plan[0])
        self.assertFalse(cible.exists())

        self.lancer('rollback', self.depot)
        self.assertEqual(cible.stat().st_mode & 0o777, 0o644)
        self.lancer('rollback', self.depot)
        self.assertEqual(cible.read_text(), BASE)
        self.assertEqual(cible.stat().st_mode & 0o777, 0o664)

    def test_copie_directe_journalise_uniquement_les_changements_detat(self):
        self.bk.mkdir(parents=True)
        self.lancer('copy', self.depot, self.bk, *self.rendu)
        self.assertIn(ETAT, (self.bk / '.created').read_text().splitlines())
        ancien = (self.home / ETAT).read_bytes() + b'\n'
        (self.home / ETAT).write_bytes(ancien)
        (self.home / ETAT).chmod(0o640)
        seconde = self.bk.with_name('backup-20260101-000001-1')
        seconde.mkdir()
        self.lancer('copy', self.depot, seconde, *self.rendu)
        self.assertNotEqual((self.home / ETAT).read_bytes(), ancien)
        self.assertEqual((seconde / ETAT).read_bytes(), ancien)
        self.assertEqual((seconde / ETAT).stat().st_mode & 0o777, 0o640)
        troisieme = self.bk.with_name('backup-20260101-000002-1')
        troisieme.mkdir()
        self.lancer('copy', self.depot, troisieme, *self.rendu)
        self.assertFalse((troisieme / ETAT).exists())
        self.assertFalse((troisieme / '.created').exists())

    def test_retour_exact_refuse_une_edition_puis_retablit_fichiers_et_versions(self):
        self.installer_base()
        sources = self.candidat()
        self.ecrire(sources, FICHIER, BASE + 'changement\n')
        self.ecrire(sources, 'nouveau', 'un fichier créé\n')
        sha = self.publier()
        self.appliquer(self.plan().stdout.splitlines()[0])
        self.git('merge', '--ff-only', sha)
        self.ecrire(self.home, 'nouveau', 'édité depuis\n')
        (self.bk.with_name('backup-20260101-123456-100')).mkdir()
        r = self.lancer('rollback', self.depot, succes=False)
        self.assertNotEqual(r.returncode, 0)
        self.assertIn('Changed since then, left untouched: ~/nouveau', r.stdout)
        self.assertEqual(self.lu(FICHIER), BASE + 'changement\n')
        self.assertEqual(self.lu('nouveau'), 'édité depuis\n')
        self.ecrire(self.home, 'nouveau', 'un fichier créé\n')
        self.lancer('rollback', self.depot)
        self.assertEqual(self.lu(FICHIER), BASE)
        self.assertFalse((self.home / 'nouveau').exists())
        self.assertFalse((self.home / AMONT).exists())
        self.assertFalse((self.home / PENDING).exists())
        self.assertEqual(self.lu(VERSION), self.base + '\n')
        self.assertEqual(self.git('rev-parse', 'HEAD'), sha)

    def test_retour_reprend_une_copie_interrompue_et_les_liens_restent_intacts(self):
        self.installer_base()
        sources = self.candidat()
        self.ecrire(sources, FICHIER, BASE + 'changement\n')
        self.ecrire(sources, 'lien/externe', 'ne pas copier\n')
        cible = self.rep / 'externe'
        cible.mkdir()
        (self.home / 'lien').symlink_to(cible, target_is_directory=True)
        self.publier()
        plan = self.plan().stdout.splitlines()
        self.assertIn('Skip (symlink or managed elsewhere) : ~/lien/externe', plan)
        self.appliquer(plan[0], finir=False)
        self.assertIn('Interrupted installation', self.plan(succes=False).stderr)
        self.assertEqual(self.lu(VERSION), self.base + '\n')
        self.assertEqual(self.lu(FICHIER), BASE + 'changement\n')
        self.assertEqual(list(cible.iterdir()), [])
        self.lancer('rollback', self.depot)
        self.assertFalse((self.home / PENDING).exists())
        self.assertEqual(self.lu(FICHIER), BASE)
        self.assertTrue((self.home / 'lien').is_symlink())

    def test_branche_ou_fichier_suivi_change_apres_le_plan(self):
        self.installer_base()
        sources = self.candidat()
        self.ecrire(sources, FICHIER, BASE + 'changement\n')
        self.publier()
        self.plan()
        self.ecrire(self.depot / 'home', FICHIER, BASE + 'édition Git locale\n')
        r = self.lancer('begin', self.c, self.bk, succes=False)
        self.assertNotEqual(r.returncode, 0)
        self.assertIn('tracked files changed', r.stderr)
        self.assertFalse(self.bk.exists())
        self.assertFalse((self.home / PENDING).exists())
        self.assertEqual(self.lu(FICHIER), BASE)

    def test_application_refuse_un_rendu_change_apres_confirmation(self):
        self.installer_base()
        sources = self.candidat()
        self.ecrire(sources, FICHIER, 'output=@MONITOR@\n')
        self.publier()
        confirme = self.plan().stdout.splitlines()[0]
        self.lancer('begin', self.c, self.bk)
        r = self.lancer('apply', self.c, self.bk, *self.rendu[:4], confirme, 'MONITOR=HDMI-A-1', succes=False)
        self.assertNotEqual(r.returncode, 0)
        self.assertIn('plan changed since confirmation', r.stderr)
        self.assertEqual(self.lu(FICHIER), BASE)
        self.lancer('abort', self.depot, self.bk.name)
        self.assertFalse((self.home / PENDING).exists())
        self.assertFalse(self.bk.exists())

    def test_abandon_sans_copie_conserve_une_sauvegarde_auxiliaire(self):
        self.candidat()
        self.lancer('begin', self.c, self.bk)
        auxiliaire = self.ecrire(self.bk, '.config/gtk-3.0/bookmarks', 'file:///tmp\n')
        self.lancer('abort', self.depot, self.bk.name)
        self.assertFalse((self.home / PENDING).exists())
        self.assertFalse((self.bk / '.maj').exists())
        self.assertEqual(auxiliaire.read_text(), 'file:///tmp\n')

    def test_retour_reconstruit_le_repere_amont_dune_installation_legacy(self):
        amont_legacy = self.base
        self.ecrire(self.depot, 'choix-local', 'hors du bureau\n')
        self.base = self.commit(self.depot, 'commit local avant la mise à jour')
        self.env.update(NC_MAJ_HEAD=self.base, NC_MAJ_BASE=self.base, NC_MAJ_BASE_AMONT=amont_legacy)
        self.installer_base()
        sources = self.candidat()
        self.ecrire(sources, FICHIER, BASE + 'changement\n')
        sha = self.publier()
        self.appliquer(self.plan().stdout.splitlines()[0])
        self.git('merge', '--ff-only', sha)
        retenue = self.lancer('rollback-plan', self.depot).stdout.splitlines()[0]
        self.lancer('rollback', self.depot, retenue)
        self.assertEqual(self.lu(AMONT), amont_legacy + '\n')
        self.assertEqual(self.lu(VERSION), self.base + '\n')
        self.assertEqual(self.git('rev-parse', 'HEAD'), sha)


if __name__ == '__main__':
    unittest.main()
