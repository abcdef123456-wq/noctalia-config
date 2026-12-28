#!/usr/bin/env python3
"""Rendu et fusion des fichiers de session ; journal indépendant du dépôt Git."""

import errno
import hashlib
import json
import os
import re
import shlex
import stat
import subprocess
import sys
import tempfile
from pathlib import Path


STATE = '.local/state/noctalia-config'
ETAT = STATE + '/rendu-installe.json'
PENDING = '.config/nc/installation-en-cours'
DEPOT = '.config/nc/depot'
VERSION = '.config/nc/version-installee'
AMONT = '.config/nc/version-amont'
ID = re.compile(r'backup-[0-9]{8}-[0-9]{6}-[0-9]+\Z')
SHA = re.compile(r'(?:[a-f0-9]{40}|[a-f0-9]{64})\Z')
MARQUEUR = re.compile(rb'@(?:HOME|MONITOR|KB_LAYOUT|KB_VARIANT|KB_OPTIONS|BROWSER|LCX|LCY[1-5]|DISTRO_LOGO|POLKIT|QT_STYLE|ICON_THEME|ILE_CENTRE|NOTIF_NOCTALIA|NOTIF_WIDGET|PLUGIN_ILE)@')
MARQUEUR_LEGACY = re.compile(rb'@[A-Z][A-Z0-9_]*@')
PERSONNELS = {'.face', '.config/hypr/nc/couleurs.lua', '.config/hypr/nc/profil.lua', '.config/kdeglobals',
              '.config/noctalia/colors.json', '.config/kitty/themes/noctalia-dynamic.conf'}
EXCLUS = {'.config/nc/assistant.conf', '.config/nc/reglages.conf', '.config/nc/fonds-masques.conf',
           '.config/uwsm/env.d/perso', '.config/hypr/perso.lua', '.config/gamemode.ini',
           '.config/MangoHud/MangoHud.conf', DEPOT, VERSION, AMONT, PENDING, ETAT}
PLUGIN = '.local/share/nc/plugins/nc-gestes/'
RACINES = ('home', 'plugins/nc-gestes/Makefile', 'plugins/nc-gestes/src')
# Une nouvelle version impossible à fusionner attend ici, sous son chemin et avec ses droits : posée à côté du fichier,
# elle serait une commande de plus dans ~/.local/bin ou une entrée du menu Scripts de Nautilus.
A_FUSIONNER = STATE + '/a-fusionner/'
# Chargés ensemble par l'île, la barre ou le compilateur : un seul fichier resté dans une autre version suffit à tout couper.
ENSEMBLES = ('.config/quickshell/', '.local/share/noctalia/plugins/', PLUGIN)


class Erreur(Exception):
    pass


def t(fr, en):
    return en if os.environ.get('NC_LANGUE') == 'en' else fr


def git_propre(depot):
    etat = git(depot, 'status', '--porcelain', '-uno')
    return etat.returncode == 0 and not etat.stdout


def git(depot, *args):
    return subprocess.run(['git', '-C', os.fspath(depot), *args], stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, env=dict(os.environ, GIT_OPTIONAL_LOCKS='0'))


def revision(depot, ref):
    r = git(depot, 'rev-parse', '--verify', ref + '^{commit}')
    return r.stdout.decode().strip() if r.returncode == 0 else None


def garde(repo):
    depot = Path(os.environ['NC_MAJ_DEPOT'])
    branche = git(depot, 'symbolic-ref', '--quiet', '--short', 'HEAD')
    canonique = git(depot, 'rev-parse', '--show-toplevel')
    head = revision(repo, 'HEAD')
    amont = os.environ.get('NC_MAJ_AMONT', '')
    if (canonique.returncode or os.fsdecode(canonique.stdout.rstrip(b'\n')) != str(depot)
            or depot.resolve() != depot or branche.returncode
            or os.fsdecode(branche.stdout.rstrip(b'\n')) != os.environ.get('NC_MAJ_BRANCHE')
            or revision(depot, 'HEAD') != os.environ.get('NC_MAJ_HEAD')
            or not head or head != os.environ.get('NC_MAJ_CANDIDAT', head) or not SHA.fullmatch(amont)
            or git(repo, 'merge-base', '--is-ancestor', amont, head).returncode
            or not all(git_propre(d) for d in {depot, repo})):
        raise Erreur(t('Le dépôt, la branche ou les fichiers suivis ont changé : relance nc-maj.',
                       'The repository, branch or tracked files changed: run nc-update again.'))
    return depot, head, amont


def chemin(base, rel):
    p = Path(rel)
    if p.is_absolute() or '..' in p.parts or not p.parts:
        raise Erreur(t(f'Chemin invalide : {rel}', f'Invalid path: {rel}'))
    # Ne jamais écrire à travers un lien, ni transformer un fichier parent en dossier.
    for part in p.parts[:-1]:
        base = base / part
        try:
            mode = base.lstat().st_mode
            if stat.S_ISLNK(mode):
                return None
            if not stat.S_ISDIR(mode):
                raise NotADirectoryError(str(base))
        except FileNotFoundError:
            pass
    return base / p.name


def type_fichier(p):
    try:
        return p.lstat().st_mode
    except FileNotFoundError:
        return None


def fichier(base, rel):
    p = chemin(base, rel)
    mode = type_fichier(p) if p else None
    if not p or (mode is not None and not stat.S_ISREG(mode)):
        raise Erreur(t(f'Fichier non ordinaire : ~/{rel}', f'Not a regular file: ~/{rel}'))
    return None if mode is None else (p.read_bytes(), stat.S_IMODE(mode))


def texte(base, rel):
    f = fichier(base, rel)
    return os.fsdecode(f[0]).rstrip('\n') if f is not None else ''


def atomique(p, data, mode=0o600, controle=lambda: None):
    p.parent.mkdir(parents=True, exist_ok=True)
    fd, provisoire = tempfile.mkstemp(prefix='.nc-', dir=p.parent)
    try:
        with os.fdopen(fd, 'wb') as f:
            f.write(data)
            os.fchmod(f.fileno(), mode)
            f.flush()
            os.fsync(f.fileno())
        controle()  # au dernier moment : un disque lent laisse le temps d'enregistrer une édition
        os.replace(provisoire, p)
    finally:
        if os.path.exists(provisoire):
            os.unlink(provisoire)


def enc_json(obj):
    return (json.dumps(obj, sort_keys=True, ensure_ascii=True) + '\n').encode()


def lire_json(base, rel, default):
    f = fichier(base, rel)
    return json.loads(f[0]) if f else default


def empreinte(data):
    return hashlib.sha256(data).hexdigest()


class Session:
    def __init__(self, repo, home):
        self.repo = repo.resolve()
        self.home = home.resolve()
        self.etat = lire_json(self.home, ETAT, {})

    def objet(self, f):
        if f is None:
            return None
        data, mode = f
        ident = empreinte(data)
        rel = STATE + '/objets-rendu/' + ident
        cible = chemin(self.home, rel)
        if cible is None or cible.is_symlink():
            raise Erreur(t(f'Répertoire de sauvegarde non ordinaire : ~/{rel}', f'Unsafe backup location: ~/{rel}'))
        if not cible.is_file():
            atomique(cible, data)
        return [ident, mode]

    def charger(self, ident):
        if ident is None:
            return None
        if not re.fullmatch(r'[0-9a-f]{64}', ident[0]):
            raise Erreur(t('Empreinte invalide dans le journal.', 'Invalid fingerprint in the journal.'))
        f = fichier(self.home, STATE + '/objets-rendu/' + ident[0])
        if f is None:
            raise Erreur(t(f'Objet de sauvegarde manquant : {ident[0]}', f'Missing backup object: {ident[0]}'))
        data, _ = f
        if empreinte(data) != ident[0]:
            raise Erreur(t(f'Objet de sauvegarde corrompu : {ident[0]}', f'Corrupt backup object: {ident[0]}'))
        return data, ident[1]

    def ecrire(self, rel, contenu, controle=lambda: None):
        p = chemin(self.home, rel)
        if p is None:
            raise Erreur(t(f'Chemin devenu inaccessible : ~/{rel}', f'Path is now inaccessible: ~/{rel}'))
        if contenu is None:
            controle()
            p.unlink(missing_ok=True)
        else:
            atomique(p, *contenu, controle)

    def pending(self):
        marque = texte(self.home, PENDING)
        return marque if ID.fullmatch(marque) else None

    def sans_pending(self):
        en_cours = self.pending()
        if en_cours:
            raise Erreur(t(f'Installation interrompue ({en_cours}) : lance nc-maj revenir avant de réessayer.',
                           f'Interrupted installation ({en_cours}): run nc-update revenir before trying again.'))

    def sauvegarde(self, ident):
        if not ident or not ID.fullmatch(ident):
            raise Erreur(t('Aucune sauvegarde de mise à jour à restaurer.', 'No update backup to restore.'))
        bk = chemin(self.home, STATE + '/' + ident)
        if bk is None or bk.is_symlink():
            raise Erreur(t(f'Chemin de sauvegarde non ordinaire : {ident}', f'Unsafe backup path: {ident}'))
        return bk

    def journal(self, ident):
        bk = self.sauvegarde(ident)
        j = lire_json(bk, '.maj/journal.json', None)
        if not j or j['depot'] != str(self.repo):
            raise Erreur(t(f'Journal de ce dépôt introuvable : {bk}', f'Journal for this repository not found: {bk}'))
        return bk, j

    def begin(self, bk):
        self.sans_pending()
        depot, head, amont = garde(self.repo)
        if self.sauvegarde(bk.name) != bk.resolve():
            raise Erreur(t('Chemin de sauvegarde inattendu.', 'Unexpected backup path.'))
        # Vérifier aussi les cibles des métadonnées avant toute copie de session.
        nature = {rel: self.objet(fichier(self.home, rel)) for rel in (DEPOT, VERSION, AMONT, ETAT, PENDING)}
        # Une ancienne installation n'a pas toujours noté son amont. Pour un retour
        # explicite, retenir le repère prouvé par nc-maj, sans l'inventer à la restauration.
        amont_avant = os.environ.get('NC_MAJ_BASE_AMONT', '')
        base = texte(self.home, VERSION)
        if (nature[AMONT] is None and SHA.fullmatch(amont_avant) and SHA.fullmatch(base)
                and base == os.environ.get('NC_MAJ_BASE')
                and revision(depot, amont_avant) == amont_avant
                and git(depot, 'merge-base', '--is-ancestor', amont_avant, base).returncode == 0):
            repere = self.objet((amont_avant.encode() + b'\n', 0o600))
        else:
            repere = None
        bk.mkdir(mode=0o700, parents=True)
        ecrire_journal(bk, dict(depot=str(depot), head=head, amont=amont, avant=nature, amont_avant=repere, fichiers={}))
        self.ecrire(PENDING, (os.fsencode(bk.name) + b'\n', 0o600))

    def en_cours(self, bk):
        if self.pending() != bk.name:
            raise Erreur(t('Le marqueur de mise à jour a changé.', 'The update marker changed.'))
        # En installation, le script vient du candidat et non du dépôt canonique.
        journal = lire_json(self.sauvegarde(bk.name), '.maj/journal.json', None)
        if not journal:
            raise Erreur(t(f'Journal de mise à jour introuvable : {bk}', f'Update journal not found: {bk}'))
        return journal

    def finish(self, bk):
        j = self.en_cours(bk)
        depot, head, amont = garde(self.repo)
        if (j['head'], j['amont'], j['depot']) != (head, amont, str(depot)):
            raise Erreur(t('Le candidat a changé pendant la copie.', 'The candidate changed during copying.'))
        cibles = {DEPOT: (os.fsencode(depot) + b'\n', 0o600), VERSION: (head.encode() + b'\n', 0o600),
                  AMONT: (amont.encode() + b'\n', 0o600),
                  ETAT: (enc_json(dict(rendu=j['rendu'], dernier=bk.name, depot=str(depot), head=head)), 0o600)}
        for rel in cibles:
            if signature(fichier(self.home, rel)) != j['avant'][rel]:
                raise Erreur(t(f'Métadonnée modifiée pendant l’installation : ~/{rel}', f'Metadata changed during installation: ~/{rel}'))
        j['fichiers'].update({rel: [j['avant'][rel], self.objet(val)] for rel, val in cibles.items()})
        ecrire_journal(bk, j)
        for rel, val in cibles.items():
            self.ecrire(rel, val)
        self.ecrire(PENDING, None)

    def charger_avant(self, bk, j, rel, avant):
        if avant is None or rel in j['avant']:
            return self.charger(avant)
        sauvegarde = fichier(bk, rel)
        if signature(sauvegarde) != avant:
            raise Erreur(t(f'Sauvegarde manquante ou corrompue : {bk / rel}', f'Missing or corrupt backup: {bk / rel}'))
        return sauvegarde

    def rollback(self, dry, attendu=None, abandon=False):
        pending = self.pending()
        if abandon and pending != attendu:
            return  # l'installation n'a pas écrit son marqueur, ou a déjà réussi
        ident = pending or self.etat.get('dernier')
        if attendu is not None and ident != attendu:
            raise Erreur(t('La sauvegarde à restaurer a changé depuis la confirmation.',
                           'The backup to restore changed since confirmation.'))
        bk, j = self.journal(ident)
        retours, conflits = {}, []
        for rel, (avant, apres) in j['fichiers'].items():
            origine = avant
            if rel == AMONT and not abandon and avant is None and j.get('amont_avant'):
                avant = j['amont_avant']
            try:
                actuel = signature(fichier(self.home, rel))
            except (Erreur, NotADirectoryError):
                conflits.append(rel)
                continue
            if actuel == avant:
                continue
            if actuel not in (apres, origine):
                # Une copie à fusionner déjà reprise ou retirée reste comme elle est, sans bloquer le retour.
                if not rel.startswith(A_FUSIONNER):
                    conflits.append(rel)
            else:
                # Vérifier toutes les sauvegardes avant d'écrire le moindre fichier.
                self.charger_avant(bk, j, rel, avant)
                retours[rel] = (avant, actuel)
        if dry and not conflits:
            print(ident)
        if dry or conflits:
            print(t(f'Sauvegarde : {bk}', f'Backup: {bk}'))
            for rel in sorted(retours):
                print(t(f'Restaurer : ~/{rel}', f'Restore: ~/{rel}'))
        if conflits:
            for rel in sorted(conflits):
                print(t(f'Modifié depuis, laissé intact : ~/{rel}', f'Changed since then, left untouched: ~/{rel}'))
            raise Erreur(t('Retour annulé : les éditions ultérieures ne seront pas écrasées.',
                           'Rollback cancelled: later edits will not be overwritten.'))
        if dry:
            return
        self.ecrire(PENDING, (os.fsencode(ident) + b'\n', 0o600))
        # Garder le marqueur jusqu'à la fin ; les métadonnées sont restaurées en dernier.
        for rel in sorted(retours, key=lambda r: r in (ETAT, DEPOT, VERSION, AMONT)):
            avant, apres = retours[rel]
            if signature(fichier(self.home, rel)) != apres:
                raise Erreur(t(f'Fichier modifié pendant la restauration : ~/{rel}', f'File changed during rollback: ~/{rel}'))
            self.ecrire(rel, self.charger_avant(bk, j, rel, avant))
        self.ecrire(PENDING, self.charger(j['avant'][PENDING]))
        if abandon and not j['fichiers']:
            (bk / '.maj/journal.json').unlink()
            for dossier in (bk / '.maj', bk):
                try:
                    dossier.rmdir()
                except OSError as e:
                    if e.errno != errno.ENOTEMPTY:
                        raise
                    break


def signature(f):
    return None if f is None else [empreinte(f[0]), f[1]]


def ecrire_journal(bk, j):
    atomique(bk / '.maj/journal.json', enc_json(j))


def fichiers_git(arbre):
    for row in arbre.split(b'\0'):
        if row:
            spec, chemin = row.split(b'\t', 1)
            mode, kind, oid = spec.decode().split()
            if kind == 'blob' and mode in ('100644', '100755'):
                yield os.fsdecode(chemin), int(mode, 8) & 0o777, oid


def sources(repo, suivi):
    if suivi:
        r = git(repo, 'ls-tree', '-r', '-z', 'HEAD', '--', *RACINES)
        if r.returncode:
            raise Erreur(t('Lecture des fichiers Git impossible.', 'Could not read the Git files.'))
        # Le mode du checkout peut différer de celui du commit (core.fileMode=false).
        for chemin, mode, _ in fichiers_git(r.stdout):
            p = repo / chemin
            typ = type_fichier(p)
            if typ is not None and stat.S_ISREG(typ):
                yield rel_home(chemin), p, mode
        return
    for racine in RACINES:
        p = repo / racine
        chemins = (p,) if p.is_file() else p.rglob('*')
        for src in chemins:
            mode = type_fichier(src)
            if mode is not None and stat.S_ISREG(mode):
                yield rel_home(src.relative_to(repo).as_posix()), src, 0o755 if mode & stat.S_IXUSR else 0o644


def rel_home(rel):
    return rel[5:] if rel.startswith('home/') else PLUGIN + rel[len('plugins/nc-gestes/'):]


def ensemble(rel):
    # Hyprland : sans raccourcis.lua ou ecrans.lua, la session n'est plus utilisable.
    return rel.startswith(ENSEMBLES) or (rel.startswith('.config/hypr/') and rel.endswith('.lua'))


def personnel(rel):
    return rel in PERSONNELS or rel.startswith('Pictures/Wallpapers/')


class Rendu:
    def __init__(self, famille, mode, term, nvim, valeurs):
        self.famille, self.mode, self.term, self.nvim = famille, mode, term, nvim
        self.valeurs = {os.fsencode(k): os.fsencode(v) for k, v in (x.split('=', 1) for x in valeurs)}

    def eligibilite(self, rel):
        if rel in EXCLUS:
            return False
        if rel in {'.zshrc', '.p10k.zsh'}:
            return self.famille == 'nixos' and self.mode != 'files' and self.term == 'o'
        if rel.startswith('.config/nvim/'):
            return self.famille == 'nixos' and self.mode != 'files' and self.nvim == 'o'
        return True

    def unite_nix(self, rel):
        return self.famille == 'nixos' and rel.startswith('.config/systemd/user/')

    def rendre(self, rel, brut):
        if b'\0' not in brut:
            brut = MARQUEUR.sub(lambda m: self.valeurs.get(m[0][1:-1], m[0]), brut)
        if self.unite_nix(rel):
            brut = brut.replace(b'/usr/bin/', b'/run/current-system/sw/bin/')
        return brut


class Legacy:
    """Ne jamais déduire le rendu de l'ancien installateur à partir du matériel actuel."""

    def __init__(self, session, depot, rendu):
        self.repo = depot
        self.rendu = rendu
        self.blobs = {}
        inscrit = texte(session.home, VERSION)
        demande = os.environ.get('NC_MAJ_BASE') or inscrit
        chemin_depot = Path(texte(session.home, DEPOT))
        if not SHA.fullmatch(inscrit) or demande != inscrit or not chemin_depot.is_absolute() or chemin_depot.resolve() != depot:
            return
        if revision(depot, inscrit) != inscrit:
            return
        r = git(depot, 'ls-tree', '-r', '-z', inscrit, '--', *RACINES)
        if r.returncode:
            return
        for chemin, mode, oid in fichiers_git(r.stdout):
            rel = rel_home(chemin)
            if rendu.eligibilite(rel) and not personnel(rel):
                self.blobs[rel] = (oid, mode)

    def base(self, rel):
        oid, mode = self.blobs[rel]
        r = git(self.repo, 'cat-file', 'blob', oid)
        if (r.returncode or MARQUEUR_LEGACY.search(r.stdout)
                or (self.rendu.unite_nix(rel) and b'/usr/bin/' in r.stdout)):
            return None
        return r.stdout, mode


def fusion(base, local, candidat):
    if any(b'\0' in b for b in (base, local, candidat)):
        return None
    try:
        for b in (base, local, candidat):
            b.decode('utf-8')
    except UnicodeDecodeError:
        return None
    with tempfile.TemporaryDirectory(prefix='nc-fusion-', dir='/tmp') as tmp:
        fichiers = [Path(tmp) / s for s in ('local', 'base', 'candidat')]
        for p, contenu in zip(fichiers, (local, base, candidat)):
            p.write_bytes(contenu)
        r = git(tmp, 'merge-file', '--stdout', *(str(p) for p in fichiers))
        return r.stdout if r.returncode == 0 else None


def choix(base, local, candidat, legacy=False):
    # L'écriture du groupe héritée ne suffit pas à distinguer le fichier du rendu.
    comparable = ((local[0], local[1] & ~stat.S_IWGRP)
                  if legacy and local is not None and local[1] in (0o664, 0o775) else local)
    if comparable == candidat:
        return 'same', local
    if base is not None and comparable == base:
        return ('remove' if candidat is None else 'update'), candidat
    if base is not None and candidat == base:
        return 'keep', local
    if candidat is None:
        return 'orphan', local
    if base is None:
        return ('new', candidat) if local is None else ('unknown', local)
    if local is None:
        return 'deleted', None
    a, la = comparable
    b, lb = base
    c, lc = candidat
    if la != lc and la != lb and lc != lb:
        return 'conflict', local
    mode = lc if la == lb else local[1]
    contenu = c if a == b else a if c == b or a == c else fusion(b, a, c)
    return ('conflict', local) if contenu is None else ('merge', (contenu, mode))


LIBELLES = {
    'new': ('Ajouter', 'Add'), 'update': ('Mettre à jour', 'Update'), 'remove': ('Retirer', 'Remove'),
    'merge': ('Fusionner les personnalisations', 'Merge your customizations'),
    'keep': ('Garder la personnalisation', 'Keep your customization'),
    'skip': ('Ignorer (lien ou chemin géré ailleurs)', 'Skip (symlink or managed elsewhere)'),
    'path': ('Conflit : le type de chemin a changé', 'Conflict: path type changed'),
    'unknown': ('Conflit : base installée inconnue', 'Conflict: unknown installed base'),
    'conflict': ('Conflit : modifications incompatibles', 'Conflict: incompatible changes'),
    'deleted': ('Supprimé par toi, laissé supprimé', 'Deleted by you, left deleted'),
    'orphan': ("N'est plus fourni, ta version est gardée", 'No longer provided, your version is kept'),
    'aside': ('Garder ta version, impossible à fusionner', 'Keep your version, cannot be merged'),
    'wait': ('Ta version est toujours à fusionner', 'Your version is still to be merged'),
    'replace': ('Remplacer, ta version est déjà copiée', 'Replace, your version is already copied'),
}
A_LIRE = ('deleted', 'orphan', 'aside', 'wait', 'replace')  # redits à la fin de la mise à jour
FUSIONNER = ('Nouvelle version : {nom} ; reprends ce que tu veux dans ton fichier, puis supprime cette copie.',
             'New version: {nom}; take what you want into your file, then delete this copy.')
DEBLOQUER = ('Pour débloquer : cp -- {rel} {nom} && nc-maj (la nouvelle version prend la place de ton fichier, à toi de '
             'reporter tes changements depuis cette copie).',
             'To unblock: cp -- {rel} {nom} && nc-update (the new version replaces your file; bring your changes back '
             'from this copy).')
AIDES = {'aside': FUSIONNER, 'wait': FUSIONNER, 'conflict': DEBLOQUER, 'unknown': DEBLOQUER,
         'replace': ('Ta version : {nom}', 'Your version: {nom}')}


class Plan:
    def __init__(self, session, rendu, depot=None):
        self.renderer = rendu
        self.session = session
        self.changements = {}
        self.rendu = dict(session.etat.get('rendu', {}))
        self.candidats = {}
        self.lignes = []
        self.same = 0
        self.conflit = False
        source = {rel: (p, mode) for rel, p, mode in sources(session.repo, depot is not None) if rendu.eligibilite(rel)}
        self.masques = None
        legacy = Legacy(session, depot, rendu) if depot is not None and not session.etat else None
        precedent = self.rendu.keys() if legacy is None else legacy.blobs.keys()
        chemins = source.keys() | (precedent if depot is not None else set())
        for rel in sorted(chemins):
            if not rendu.eligibilite(rel):
                continue
            src = source.get(rel)
            perso = personnel(rel)
            try:
                dst = chemin(session.home, rel)
            except NotADirectoryError:
                self.note(rel, 'path')
                continue
            typ = type_fichier(dst) if dst else None
            if perso and (typ is not None or not src or self.masque(rel)):
                self.same += 1
                continue
            # En installation directe, seul le remplacement explicite du terminal Nix peut remplacer un lien.
            lien_nix = (depot is None and dst and typ is not None and stat.S_ISLNK(typ)
                        and rel in ('.zshrc', '.p10k.zsh'))
            if not dst or (typ is not None and not stat.S_ISREG(typ) and not lien_nix):
                self.note(rel, 'skip' if not dst or stat.S_ISLNK(typ) else 'path')
                continue
            if perso and depot is not None:
                self.note(rel, 'new')
                self.changements[rel] = (None, src, True)  # pas de lecture d'une image pour l'aperçu
                continue
            nom = None
            local = (dst.read_bytes(), stat.S_IMODE(typ)) if typ is not None and not lien_nix else None
            candidat = (rendu.rendre(rel, src[0].read_bytes()), src[1]) if src else None
            if depot is None:
                if lien_nix:
                    etat, valeur = 'link', candidat
                elif local is not None and candidat is not None and local[0] == candidat[0]:
                    # Installation historique : conserver les permissions sauf l'écriture par le propriétaire.
                    valeur = (local[0], local[1] | stat.S_IWUSR)
                    etat = 'same' if local == valeur else 'update'
                else:
                    etat, valeur = ('new' if local is None else 'update'), candidat
            elif local == candidat:
                etat, valeur, nom = self.sans_fusion(rel, 'same', local, None, local, candidat)
            else:
                ancien = self.rendu.get(rel)
                entree = legacy.blobs.get(rel) if legacy is not None else None
                base = session.charger(ancien) if ancien else legacy.base(rel) if entree else None
                etat, valeur = choix(base, local, candidat, legacy is not None)
                if entree and etat == 'new':  # base inconnue, mais la version installée l'avait posé
                    etat, valeur = 'deleted', None
                # Normaliser une fois les modes hérités d'un fichier déjà géré,
                # sans changer les permissions d'un fichier personnel identique.
                if entree and valeur is not None and etat not in ('unknown', 'conflict'):
                    mode = entree[1]
                    if valeur[1] == (mode | stat.S_IWGRP):
                        valeur = (valeur[0], mode)
                        if etat == 'same':
                            etat = 'update'
                etat, valeur, nom = self.sans_fusion(rel, etat, valeur, base, local, candidat)
            self.note(rel, etat, nom)
            if etat in ('unknown', 'conflict'):
                continue
            if not perso:
                self.candidats[rel] = candidat
            if valeur != local or etat == 'link':
                self.changements[rel] = (local, valeur, etat == 'link')

    def nom_libre(self, nom, *contenus):
        """Premier nom absent, ou qui a déjà un de ces contenus : jamais un autre fichier de la personne."""
        n, essai = 1, nom
        while True:
            f = fichier(self.session.home, essai)
            if f is None or f[0] in contenus:
                return essai, f
            n += 1
            essai = f'{nom}.{n}'

    def sans_fusion(self, rel, etat, valeur, base, local, candidat):
        """Un fichier impossible à fusionner reste intact ; la mise à jour continue si les autres s'en passent."""
        impossible = etat in ('unknown', 'conflict')
        if ensemble(rel):
            if not impossible:
                return etat, valeur, None
            nom, copie = self.nom_libre(rel + '.ma-version', local[0])
            return ('replace', candidat, nom) if copie else (etat, valeur, nom)
        pose = A_FUSIONNER + rel
        attend = fichier(self.session.home, pose)
        connus = [f[0] for f in (base, candidat) if f]
        # Tant que la copie est là, ta version n'a pas repris celle de la base : une fusion en perdrait une partie.
        if impossible or (attend and etat == 'merge'):
            nom, ancienne = self.nom_libre(pose, *connus)
            if ancienne != candidat:
                self.changements[nom] = (ancienne, candidat, False)
            return 'aside', local, nom
        if attend and etat == 'keep':
            nom, copie = self.nom_libre(pose, *connus)
            return 'wait', local, nom if copie else pose
        if attend and attend[0] in connus:
            self.note(pose, 'remove')
            self.changements[pose] = (attend, None, False)
        return etat, valeur, None

    def masque(self, rel):
        prefixe = 'Pictures/Wallpapers/'
        if not rel.startswith(prefixe):
            return False
        if self.masques is None:
            p = self.session.home / '.config/nc/fonds-masques.conf'
            self.masques = set(p.read_bytes().splitlines()) if p.is_file() else set()
        return os.fsencode(rel[len(prefixe):]) in self.masques

    def note(self, rel, etat, nom=None):
        if etat in ('unknown', 'conflict', 'path'):
            self.conflit = True
        if etat == 'same':
            self.same += 1
        elif etat != 'link':
            self.lignes.append((rel, etat, nom))

    def jeton(self):
        # Inclure le rendu, même s'il n'est pas posé parce que la fusion garde le fichier local.
        changements = {k: (signature(a), None if paresseux else signature(b))
                       for k, (a, b, paresseux) in self.changements.items()}
        return empreinte(enc_json([self.lignes, changements, {k: signature(v) for k, v in self.candidats.items()}]))

    def imprimer(self):
        print(self.jeton())
        self.expliquer(LIBELLES)
        print(t(f'{self.same} fichier(s) inchangé(s).', f'{self.same} unchanged file(s).'))

    def expliquer(self, etats):
        for rel, etat, nom in self.lignes:
            if etat not in etats:
                continue
            print(f'{t(*LIBELLES[etat])} : ~/{rel!s}'.replace('\n', r'\n').replace('\r', r'\r'))
            if nom:
                print('  ' + t(*AIDES[etat]).format(rel='~/' + shlex.quote(rel), nom='~/' + shlex.quote(nom)))

    def appliquer(self, bk, update):
        s = self.session
        changements = {}
        nouveaux = []
        journal = s.en_cours(bk) if update else None
        for rel, (avant, apres, special) in self.changements.items():
            if special and update:
                src, mode = apres
                apres = (self.renderer.rendre(rel, src.read_bytes()), mode)
            dst = chemin(s.home, rel)
            if not dst:
                raise Erreur(t(f'Chemin devenu inaccessible : ~/{rel}', f'Path is now inaccessible: ~/{rel}'))
            if not update and special:
                # opt-in historique NixOS ; le lien lui-même est dans la sauvegarde, pas sa cible
                cible = bk / rel
                cible.parent.mkdir(parents=True, exist_ok=True)
                cible.symlink_to(os.readlink(dst))
            else:
                if fichier(s.home, rel) != avant:
                    raise Erreur(t(f'Fichier modifié pendant la préparation : ~/{rel}', f'File changed during preparation: ~/{rel}'))
                if avant is None:
                    nouveaux.append(rel)
                else:
                    atomique(bk / rel, *avant)
            if update:
                journal['fichiers'][rel] = [signature(avant), signature(apres)]
            changements[rel] = apres
        for rel, contenu in self.candidats.items():
            if contenu is None:
                self.rendu.pop(rel, None)
            else:
                self.rendu[rel] = s.objet(contenu)
        nouvel_etat = None
        if not update:
            head = revision(s.repo, 'HEAD') if (s.repo / '.git').exists() else None
            valeur = (enc_json(dict(rendu=self.rendu, depot=str(s.repo), head=head)), 0o600)
            avant = fichier(s.home, ETAT)
            if avant != valeur:
                nouvel_etat = valeur
                if avant is None:
                    nouveaux.append(ETAT)
                else:
                    atomique(bk / ETAT, *avant)
        if nouveaux:
            with (bk / '.created').open('a', encoding='utf-8', errors='surrogateescape') as f:
                f.writelines(rel + '\n' for rel in nouveaux)
        if update:
            journal['rendu'] = self.rendu
            ecrire_journal(bk, journal)
        for rel, contenu in changements.items():
            def intact():
                if update and signature(fichier(s.home, rel)) != journal['fichiers'][rel][0]:
                    del journal['fichiers'][rel]  # jamais remplacé : l'abandon n'a pas à le remettre
                    ecrire_journal(bk, journal)
                    raise Erreur(t(f'Fichier modifié pendant la copie : ~/{rel}', f'File changed during copying: ~/{rel}'))
            s.ecrire(rel, contenu, intact)
        if nouvel_etat is not None:
            s.ecrire(ETAT, nouvel_etat)
        print(len(changements), self.same, int(any(rel.startswith('.config/hypr/') for rel in changements)))
        self.expliquer(A_LIRE)


def main(args):
    action, repo, home, *opts = args
    s = Session(Path(repo), Path(home))
    if action == 'pending':
        s.sans_pending()
    elif action == 'begin':
        s.begin(Path(opts[0]))
    elif action == 'finish':
        s.finish(Path(opts[0]))
    elif action in ('rollback-plan', 'rollback', 'abort'):
        s.rollback(action == 'rollback-plan', opts[0] if opts else None, action == 'abort')
    else:
        bk, famille, mode, term, nvim, *valeurs = opts
        attendu = None
        if action == 'apply':
            attendu = valeurs.pop(0)
        update = action != 'copy'
        depot = None
        if update:
            depot, _, _ = garde(s.repo)
            if action == 'plan':
                s.sans_pending()
            else:
                s.en_cours(Path(bk))
        plan = Plan(s, Rendu(famille, mode, term, nvim, valeurs), depot)
        if action in ('plan', 'replan') or plan.conflit:
            plan.imprimer()
        if plan.conflit:
            return 2
        if action in ('copy', 'apply'):
            if update and plan.jeton() != attendu:
                raise Erreur(t('Le plan a changé depuis sa confirmation : relance nc-maj.',
                               'The plan changed since confirmation: run nc-update again.'))
            plan.appliquer(Path(bk), update)
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except (Erreur, OSError, ValueError, KeyError) as e:
        print(str(e), file=sys.stderr)
        sys.exit(1)
