"""Mises à jour de la session sur de vrais objets Git, avec un HOME jetable."""

import os
import shutil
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
MODULE = '.config/hypr/nc/test.lua'       # chargé avec les autres : un conflit y arrête la mise à jour
A_FUSIONNER = STATE + '/a-fusionner/'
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

    def inventaire(self):
        """Tous les fichiers du HOME, contenu et droits, sans les sauvegardes ni leurs objets."""
        return {str(p.relative_to(self.home)): (p.read_bytes(), p.stat().st_mode & 0o777)
                for p in self.home.rglob('*') if p.is_file()
                and not str(p.relative_to(self.home)).startswith((STATE + '/backup-', STATE + '/objets-rendu/'))}

    def installer_avec(self, **fichiers):
        """Une installation de plus d'un fichier : {chemin: (contenu, droits)}."""
        for rel, (contenu, mode) in fichiers.items():
            self.ecrire(self.depot / 'home', rel, contenu).chmod(mode)
        self.base = self.commit(self.depot, 'fichiers de départ')
        self.env.update(NC_MAJ_HEAD=self.base, NC_MAJ_BASE=self.base, NC_MAJ_AMONT=self.base)
        self.installer_base()

    def mettre_a_jour(self, n):
        """Publie le candidat, compare l'aperçu à la copie, applique ; renvoie (aperçu, bilan de la copie)."""
        sha = self.publier(f'version {n}')
        self.bk = self.bk.with_name(f'backup-20260101-00000{n}-1')
        avant = self.inventaire()
        plan = self.plan().stdout.splitlines()
        self.assertEqual(self.inventaire(), avant, "l'aperçu a écrit quelque chose")
        self.lancer('begin', self.c, self.bk)
        bilan = self.lancer('apply', self.c, self.bk, *self.rendu[:4], plan[0], *self.rendu[4:]).stdout.splitlines()[1:]
        self.lancer('finish', self.c, self.bk)
        self.git('merge', '--ff-only', sha)
        self.env.update(NC_MAJ_HEAD=sha, NC_MAJ_BASE=sha)
        self.assertEqual([x for x in bilan if x not in plan], [], "le bilan dit autre chose que l'aperçu")
        return plan, bilan

    def test_conflit_dun_fichier_charge_avec_dautres_arrete_tout_et_se_debloque(self):
        self.installer_avec(**{MODULE: (BASE, 0o644)})
        local = BASE.replace('perso=non', 'perso=local')
        self.ecrire(self.home, MODULE, local)
        sources = self.candidat()
        amont = BASE.replace('perso=non', 'perso=amont')
        self.ecrire(sources, MODULE, amont)
        self.ecrire(sources, '.local/bin/nouveau', 'nouveau\n')
        self.publier()
        avant = self.inventaire()
        r = self.plan(succes=False)
        self.assertEqual(r.returncode, 2, r.stderr)
        self.assertIn(f'Conflict: incompatible changes : ~/{MODULE}', r.stdout)
        self.assertEqual(self.inventaire(), avant)
        self.assertFalse(self.bk.exists())
        # La commande affichée, lancée telle quelle, suffit ; elle ne perd pas la version de la personne.
        conseil = next(x for x in r.stdout.splitlines() if 'To unblock' in x)
        commande = conseil.split('To unblock: ', 1)[1].split(' && nc-update', 1)[0]
        subprocess.run(['sh', '-c', commande], env=self.env, check=True)
        self.assertEqual(self.lu(MODULE + '.ma-version'), local)
        avant = self.inventaire()
        self.ecrire(sources, 'autre', 'x\n')
        _, bilan = self.mettre_a_jour(2)
        self.assertIn(f'Replace, your version is already copied : ~/{MODULE}', bilan)
        self.assertEqual(self.lu(MODULE), amont)
        self.assertEqual(self.lu(MODULE + '.ma-version'), local)
        self.assertTrue((self.home / '.local/bin/nouveau').exists())
        self.lancer('rollback', self.depot)
        self.assertEqual(self.inventaire(), avant)
        # Une ancienne copie, différente, ne vaut pas accord et n'est pas proposée comme cible : elle serait écrasée.
        self.git('reset', '-q', '--hard', self.base)
        self.env.update(NC_MAJ_HEAD=self.base, NC_MAJ_BASE=self.base)
        self.ecrire(self.home, MODULE, local + 'encore\n')
        r = self.plan(succes=False)
        self.assertEqual(r.returncode, 2, r.stderr)
        self.assertIn(f'~/{MODULE}.ma-version.2 && nc-update', r.stdout)

    def test_fichier_supprime_par_la_personne_ne_bloque_pas(self):
        outil = '.local/bin/cmatrix'
        self.installer_avec(**{outil: ('v1\n', 0o755)})
        (self.home / outil).unlink()
        avant = self.inventaire()
        sources = self.candidat()
        self.ecrire(sources, outil, 'v2\n')
        self.ecrire(sources, FICHIER, BASE + 'changement\n')
        _, bilan = self.mettre_a_jour(2)
        self.assertEqual(bilan, [f'Deleted by you, left deleted : ~/{outil}'])
        self.assertFalse((self.home / outil).exists())
        self.assertFalse((self.home / A_FUSIONNER).exists())
        self.assertEqual(self.lu(FICHIER), BASE + 'changement\n')
        # Rien de neuf pour ce fichier : il n'est plus répété dans le bilan.
        self.ecrire(sources, FICHIER, BASE + 'encore\n')
        _, bilan = self.mettre_a_jour(3)
        self.assertEqual(bilan, [])
        self.assertFalse((self.home / outil).exists())
        self.lancer('rollback', self.depot)
        self.lancer('rollback', self.depot)
        self.assertEqual(self.inventaire(), avant)

    def test_fichier_retire_en_amont_mais_modifie_reste(self):
        outil = '.local/bin/ancien'
        self.installer_avec(**{outil: ('v1\n', 0o755)})
        self.ecrire(self.home, outil, 'à moi\n')
        avant = self.inventaire()
        sources = self.candidat()
        (sources / outil).unlink()
        _, bilan = self.mettre_a_jour(2)
        self.assertEqual(bilan, [f'No longer provided, your version is kept : ~/{outil}'])
        self.assertEqual(self.lu(outil), 'à moi\n')
        self.ecrire(sources, FICHIER, BASE + 'changement\n')
        _, bilan = self.mettre_a_jour(3)
        self.assertEqual(bilan, [])
        self.assertEqual(self.lu(outil), 'à moi\n')
        self.lancer('rollback', self.depot)
        self.lancer('rollback', self.depot)
        self.assertEqual(self.inventaire(), avant)

    def test_conflit_dun_fichier_seul_garde_ta_version_et_range_la_nouvelle(self):
        outil = '.local/bin/outil'
        self.installer_avec(**{outil: ('un\nv1\ntrois\n', 0o755)})
        self.ecrire(self.home, outil, 'un\nà moi\ntrois\n').chmod(0o700)
        avant = self.inventaire()
        sources = self.candidat()
        self.ecrire(sources, outil, 'un\nv2\ntrois\n').chmod(0o755)
        self.ecrire(sources, FICHIER, BASE + 'changement\n')
        copie = self.home / A_FUSIONNER / outil
        _, bilan = self.mettre_a_jour(2)
        self.assertEqual(bilan[0], f'Keep your version, cannot be merged : ~/{outil}')
        self.assertIn(f'New version: ~/{A_FUSIONNER}{outil};', bilan[1])
        self.assertEqual((self.lu(outil), (self.home / outil).stat().st_mode & 0o777), ('un\nà moi\ntrois\n', 0o700))
        self.assertEqual((copie.read_text(), copie.stat().st_mode & 0o777), ('un\nv2\ntrois\n', 0o755))
        self.assertEqual(self.lu(FICHIER), BASE + 'changement\n')
        self.assertEqual([p.name for p in (self.home / '.local/bin').iterdir()], ['outil'])
        apres_2 = self.inventaire()

        # Relancer sans changement de ce fichier : rappelé, pas recopié.
        self.ecrire(sources, 'autre', 'x\n')
        _, bilan = self.mettre_a_jour(3)
        self.assertEqual(bilan[0], f'Your version is still to be merged : ~/{outil}')
        self.assertEqual([str(p.relative_to(self.home)) for p in (self.home / A_FUSIONNER).rglob('*') if p.is_file()],
                         [A_FUSIONNER + outil])
        self.lancer('rollback', self.depot)
        self.assertEqual(self.inventaire(), apres_2)
        self.git('reset', '-q', '--hard', 'HEAD~1')
        self.git('reset', '-q', '--hard', 'main', cwd=self.c)
        self.env.update(NC_MAJ_HEAD=self.git('rev-parse', 'HEAD'), NC_MAJ_BASE=self.git('rev-parse', 'HEAD'))

        # La nouvelle version change loin de ta ligne : sans v2 dans ton fichier, aucune fusion à moitié en silence.
        self.ecrire(sources, outil, 'un\nv2\ntrois\nquatre\n').chmod(0o755)
        _, bilan = self.mettre_a_jour(4)
        self.assertEqual(bilan[0], f'Keep your version, cannot be merged : ~/{outil}')
        self.assertEqual(self.lu(outil), 'un\nà moi\ntrois\n')
        self.assertEqual(copie.read_text(), 'un\nv2\ntrois\nquatre\n')
        # Une copie retirée après la mise à jour, comme conseillé, ne bloque pas le retour.
        copie.unlink()
        self.lancer('rollback', self.depot)
        self.lancer('rollback', self.depot)
        self.assertEqual(self.inventaire(), avant)

    def test_copie_a_fusionner_modifiee_jamais_ecrasee_puis_fusion_normale(self):
        outil = '.local/bin/outil'
        self.installer_avec(**{outil: ('un\nv1\ntrois\n\n\nfin\n', 0o755)})
        self.ecrire(self.home, outil, 'un\nà moi\ntrois\n\n\nfin\n')
        sources = self.candidat()
        self.ecrire(sources, outil, 'un\nv2\ntrois\n\n\nfin\n')
        self.mettre_a_jour(2)
        copie = self.home / A_FUSIONNER / outil
        copie.write_text('mon essai de fusion\n')
        self.ecrire(sources, outil, 'un\nv3\ntrois\n\n\nfin\n')
        _, bilan = self.mettre_a_jour(3)
        self.assertEqual(copie.read_text(), 'mon essai de fusion\n')
        self.assertEqual(copie.with_name('outil.2').read_text(), 'un\nv3\ntrois\n\n\nfin\n')
        self.assertIn(f'~/{A_FUSIONNER}{outil}.2;', bilan[1])
        # Ton fichier est à jour et les copies sont retirées : la fusion repart de la dernière version.
        shutil.rmtree(self.home / A_FUSIONNER)
        self.ecrire(sources, outil, 'un\nv3\ntrois\n\n\nfin 4\n')
        plan, bilan = self.mettre_a_jour(4)
        self.assertIn(f'Merge your customizations : ~/{outil}', plan)
        self.assertEqual(bilan, [])
        self.assertEqual(self.lu(outil), 'un\nà moi\ntrois\n\n\nfin 4\n')

    def test_nouvelle_version_reprise_a_la_main_retire_la_copie(self):
        outil = '.local/bin/outil'
        self.installer_avec(**{outil: ('v1\n', 0o755)})
        self.ecrire(self.home, outil, 'à moi\n')
        sources = self.candidat()
        self.ecrire(sources, outil, 'v2\n').chmod(0o755)
        self.mettre_a_jour(2)
        copie = self.home / A_FUSIONNER / outil
        shutil.copy(copie, self.home / outil)
        avant = self.inventaire()
        self.ecrire(sources, 'autre', 'x\n')
        plan, bilan = self.mettre_a_jour(3)
        self.assertIn(f'Remove : ~/{A_FUSIONNER}{outil}', plan)
        self.assertEqual(bilan, [])
        self.assertFalse(copie.exists())
        self.lancer('rollback', self.depot)
        self.assertEqual(self.inventaire(), avant)

    def test_fichier_a_toi_au_chemin_dune_nouveaute(self):
        """Base inconnue : ton fichier existait déjà là où l'amont en ajoute un."""
        self.installer_base()
        self.ecrire(self.home, 'neuf.conf', 'à moi\n')
        self.ecrire(self.home, MODULE, 'à moi\n')
        sources = self.candidat()
        self.ecrire(sources, 'neuf.conf', 'amont\n')
        _, bilan = self.mettre_a_jour(2)
        self.assertEqual(bilan[0], 'Keep your version, cannot be merged : ~/neuf.conf')
        self.assertEqual(self.lu('neuf.conf'), 'à moi\n')
        self.assertEqual(self.lu(A_FUSIONNER + 'neuf.conf'), 'amont\n')
        self.ecrire(sources, MODULE, 'amont\n')
        self.publier('module')
        r = self.plan(succes=False)
        self.assertEqual(r.returncode, 2, r.stderr)
        self.assertIn(f'Conflict: unknown installed base : ~/{MODULE}', r.stdout)
        self.assertEqual(self.lu(MODULE), 'à moi\n')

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
        r = self.plan(NC_MAJ_BASE=nouveau)
        self.assertIn(f'Keep your version, cannot be merged : ~/{FICHIER}', r.stdout)
        self.assertNotIn('~/identique', r.stdout)

    def test_legacy_modele_supprime_reste_supprime(self):
        """Sans base rendue, la version installée prouve quand même que le fichier avait été posé."""
        modele, nouveau = '.config/kitty/modele.conf', '.config/kitty/nouveau.conf'
        self.ecrire(self.depot / 'home', modele, 'output=@MONITOR@\n')
        self.base = self.commit(self.depot, 'base historique')
        self.env.update(NC_MAJ_HEAD=self.base, NC_MAJ_BASE=self.base, NC_MAJ_AMONT=self.base)
        self.ecrire(self.home, FICHIER, BASE)
        self.ecrire(self.home, VERSION, self.base + '\n')
        self.ecrire(self.home, DEPOT, str(self.depot) + '\n')
        sources = self.candidat()
        self.ecrire(sources, modele, 'output=@MONITOR@\nv2\n')
        self.ecrire(sources, nouveau, 'nouveau\n')
        _, bilan = self.mettre_a_jour(2)
        self.assertIn(f'Deleted by you, left deleted : ~/{modele}', bilan)
        self.assertFalse((self.home / modele).exists())
        self.assertTrue((self.home / nouveau).exists())

    def test_edition_enregistree_pendant_la_copie_jamais_ecrasee(self):
        avant, edition = '.config/alacritty/avant.conf', 'enregistré pendant la mise à jour\n'
        self.installer_avec(**{avant: ('v1\n', 0o644)})
        sources = self.candidat()
        self.ecrire(sources, avant, 'v2\n')
        self.ecrire(sources, FICHIER, BASE.replace('amont=1', 'amont=2'))
        self.publier()
        jeton = self.plan().stdout.splitlines()[0]
        self.lancer('begin', self.c, self.bk)
        # Le disque est lent : la personne enregistre pendant que la nouvelle version s'écrit à côté.
        piege = self.ecrire(self.rep, 'piege.py', f"""
import os, runpy, sys
fsync = os.fsync
def lent(fd):
    fsync(fd)
    if os.path.dirname(os.readlink(f'/proc/self/fd/{{fd}}')) == {str((self.home / FICHIER).parent)!r}:
        open({str(self.home / FICHIER)!r}, 'w').write({edition!r})
os.fsync = lent
sys.argv = sys.argv[1:]
runpy.run_path(sys.argv[0], run_name='__main__')
""")
        r = subprocess.run([sys.executable, '-I', str(piege), str(OUTIL), 'apply', str(self.c), str(self.home), str(self.bk),
                            *self.rendu[:4], jeton, *self.rendu[4:]], env=self.env, capture_output=True, text=True, timeout=5)
        self.assertEqual(self.lu(FICHIER), edition)
        self.assertEqual(r.returncode, 1, r.stdout)
        self.assertIn(f'File changed during copying: ~/{FICHIER}', r.stderr)
        # L'abandon remet le reste et ne bute pas sur ce fichier, jamais remplacé.
        self.assertEqual(self.lu(avant), 'v2\n')
        self.lancer('abort', self.depot, self.bk.name)
        self.assertEqual((self.lu(avant), self.lu(FICHIER)), ('v1\n', edition))
        self.assertFalse((self.home / PENDING).exists())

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
