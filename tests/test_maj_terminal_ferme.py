"""Fermer le terminal d'où « nc-maj » a ouvert la fenêtre de mise à jour, pendant qu'elle attend une réponse.

Vrai nc-maj lancé dans un pseudo-terminal dont il est le chef de session (comme une commande tapée dans un
terminal), vraie Session de nc-installeur (le faux python3 ne remplace que GTK), vrai install.sh dans un dépôt de test.
Fermer le maître du pty = fermer le terminal : la fenêtre reçoit SIGHUP. Elle reste ouverte, comme lancée depuis la
notification : la question reste posée, la réponse est prise, la mise à jour va au bout, sans orphelin ni verrou gardé.
"""
import fcntl
import json
import os
import pathlib
import pty
import shutil
import signal
import subprocess
import sys
import termios
import time
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import test_maj_gui as G  # noqa: E402
import test_maj_fenetre_choix as F  # noqa: E402  (module : sa classe de tests n'est pas recollectée ici)

REPO = pathlib.Path(__file__).resolve().parents[1]

# La fenêtre sans écran : la vraie Session, des traces ; « oui » à « On y va ? » seulement quand le test le dit,
# « non » à toute autre question (rien d'autre n'est installé ni téléchargé).
FENETRE = '''import json, os, runpy, sys, time
installeur = runpy.run_path(sys.argv[1])
mode, langue, reste = installeur["analyser_args"](sys.argv[3:])
traces = open(os.environ["TRACES"], "a", buffering=1)
def noter(**k):
    traces.write(json.dumps(k) + "\\n")
def evenement(e):
    noter(**e)
    if e["type"] == "question":
        while e["question"] == "On y va ?" and not os.path.exists(os.environ["TRACES"] + ".repondre"):
            time.sleep(0.05)
        s.repondre(e["id"], e["question"] == "On y va ?")
s = installeur["Session"](installeur["options_install"](mode, langue, reste), evenement, lambda l: None,
                          lambda c, i: noter(type="fin-fenetre", code=c), maj=True)
s.demarrer()
noter(type="session", pid=s.proc.pid, dossier=s._dossier)
s.termine.wait(60)
'''


class TerminalFerme(unittest.TestCase):
    setUp = G.NcMaj.setUp
    git = G.NcMaj.git
    journal = G.NcMaj.journal
    git_ami = F.NcMajFenetre.git_ami
    publier_amont = F.NcMajFenetre.publier_amont
    utiliser_installateur_reel = F.NcMajFenetre.utiliser_installateur_reel
    d: pathlib.Path
    ami: pathlib.Path
    faux: pathlib.Path
    j: pathlib.Path
    env: dict[str, str]

    def traces(self):
        t = self.d / "fenetre.jsonl"
        return [json.loads(l) for l in t.read_text().splitlines()] if t.exists() else []

    def attendre(self, condition, limite, message):
        fin = time.monotonic() + limite
        while not condition():
            self.assertLess(time.monotonic(), fin, message())
            time.sleep(0.05)

    def nettoyer_orphelins(self):
        """Seulement les processus de ce banc (leur environnement porte son journal)."""
        for p in pathlib.Path("/proc").glob("[0-9]*"):
            try:
                if ("J=%s\0" % self.j).encode() in (p / "environ").read_bytes():
                    os.kill(int(p.name), signal.SIGKILL)
            except (OSError, ValueError):
                pass
        for e in self.traces():
            if e["type"] == "session":
                shutil.rmtree(e["dossier"], ignore_errors=True)   # FIFO d'une fenêtre tuée (avant correction)

    def test_fermer_le_terminal_pendant_une_question_garde_la_fenetre(self):
        fichier = self.utiliser_installateur_reel()
        (self.d / "fenetre.py").write_text(FENETRE)
        python = self.faux / "python3"
        python.write_text(python.read_text() + 'exec "$PYTHON_REEL" "$FENETRE_TEST" "$INSTALLEUR_REEL" "$@"\n')
        env = dict(self.env, WAYLAND_DISPLAY="w", PYTHON_REEL=sys.executable, FENETRE_TEST=str(self.d / "fenetre.py"),
                   INSTALLEUR_REEL=str(REPO / "installeur/nc-installeur"), NC_MAJ_SCRIPT=str(G.NC_MAJ),
                   TRACES=str(self.d / "fenetre.jsonl"), NC_UI_ATTENTE="60")
        maitre, esclave = pty.openpty()

        def terminal_de_controle():
            os.setsid()
            fcntl.ioctl(esclave, termios.TIOCSCTTY, 0)

        self.addCleanup(self.nettoyer_orphelins)
        p = subprocess.Popen(["bash", str(G.NC_MAJ), "--graphique", "--files-only"], env=env, stdin=esclave,
                             stdout=esclave, stderr=esclave, close_fds=True, preexec_fn=terminal_de_controle)
        os.close(esclave)
        self.attendre(lambda: any(e["type"] == "question" for e in self.traces()), 30, lambda: str(self.traces()))
        self.assertEqual([e["question"] for e in self.traces() if e["type"] == "question"], ["On y va ?"])
        os.close(maitre)                                   # le terminal est fermé pendant la question
        time.sleep(0.5)
        (self.d / "fenetre.jsonl.repondre").touch()        # la personne répond dans la fenêtre
        self.attendre(lambda: p.poll() is not None, 30, lambda: str(self.traces()))
        self.assertEqual(p.returncode, 0, self.traces())
        self.assertIn({"type": "fin-fenetre", "code": 0}, self.traces())
        self.assertEqual(fichier.read_text(), "version=amont\n")
        with (self.ami / ".git/nc-maj.lock").open("r") as verrou:
            fcntl.flock(verrou, fcntl.LOCK_EX | fcntl.LOCK_NB)
        session = next(e for e in self.traces() if e["type"] == "session")
        self.assertFalse(os.path.exists(session["dossier"]), "FIFO laissées")
        self.assertFalse(os.path.exists("/proc/%d" % session["pid"]), "nc-maj --terminal orphelin")


if __name__ == "__main__":
    unittest.main()
