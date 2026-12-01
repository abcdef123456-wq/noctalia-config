"""Le service Noctalia transmet à logind la session graphique sans empêcher son démarrage."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

RACINE = Path(__file__).resolve().parents[1]
LANCEUR = RACINE / "home/.local/bin/nc-noctalia-session"
UNITE = RACINE / "home/.config/systemd/user/noctalia.service"


class SessionNoctalia(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory(prefix="nc-noctalia-session-")
        self.addCleanup(d.cleanup)
        self.bin = Path(d.name)
        self.outil("noctalia", 'printf "%s\\n" "${XDG_SESSION_ID-absent}"')
        self.env = {**os.environ, "PATH": str(self.bin), "USER": "theo"}
        self.env.pop("XDG_SESSION_ID", None)

    def outil(self, nom, corps):
        fichier = self.bin / nom
        fichier.write_text("#!/bin/sh\n" + corps + "\n")
        fichier.chmod(0o755)

    def lancer(self):
        return subprocess.run([str(LANCEUR)], env=self.env, capture_output=True, text=True, timeout=5)

    def test_session_graphique_transmise(self):
        self.outil("loginctl", '[ "$*" = "show-user theo -p Display --value" ] || exit 3\nprintf "2\\n"')
        resultat = self.lancer()
        self.assertEqual((resultat.returncode, resultat.stdout), (0, "2\n"), resultat.stderr)
        self.assertIn("ExecStart=%h/.local/bin/nc-noctalia-session", UNITE.read_text())

    def test_loginctl_absent_ne_bloque_pas_noctalia(self):
        resultat = self.lancer()
        self.assertEqual((resultat.returncode, resultat.stdout), (0, "absent\n"), resultat.stderr)

    def test_loginctl_muet_ou_en_echec_ne_bloque_pas_noctalia(self):
        for corps in ("exit 1", "exit 0", 'printf "2\\n"; exit 1'):
            with self.subTest(corps=corps):
                self.outil("loginctl", corps)
                resultat = self.lancer()
                self.assertEqual((resultat.returncode, resultat.stdout), (0, "absent\n"), resultat.stderr)

    def test_session_existante_conservee(self):
        self.outil("loginctl", "exit 4")
        self.env["XDG_SESSION_ID"] = "7"
        resultat = self.lancer()
        self.assertEqual((resultat.returncode, resultat.stdout), (0, "7\n"), resultat.stderr)


if __name__ == "__main__":
    unittest.main()
