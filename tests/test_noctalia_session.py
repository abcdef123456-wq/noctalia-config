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
        self.env = {**os.environ, "PATH": str(self.bin), "USER": "compte-test"}
        self.env.pop("XDG_SESSION_ID", None)

    def outil(self, nom, corps):
        fichier = self.bin / nom
        fichier.write_text("#!/bin/sh\n" + corps + "\n")
        fichier.chmod(0o755)

    def lancer(self, *arguments):
        return subprocess.run([str(LANCEUR), *arguments], env=self.env, capture_output=True, text=True, timeout=5)

    def test_session_graphique_transmise(self):
        self.outil("loginctl", '[ "$*" = "show-user compte-test -p Display --value" ] || exit 3\nprintf "2\\n"')
        resultat = self.lancer()
        self.assertEqual((resultat.returncode, resultat.stdout), (0, "2\n"), resultat.stderr)
        self.assertIn("ExecStart=%h/.local/bin/nc-noctalia-session", UNITE.read_text())

    def test_session_vide_remplacee(self):
        self.env["XDG_SESSION_ID"] = ""
        self.outil("loginctl", 'printf "2\\n"')
        resultat = self.lancer()
        self.assertEqual((resultat.returncode, resultat.stdout, resultat.stderr), (0, "2\n", ""))

    def test_arguments_et_code_de_sortie_conserves(self):
        self.outil("noctalia", 'printf "<%s>\\n" "$@"; exit 23')
        resultat = self.lancer("--config", "un dossier/config.toml", "")
        self.assertEqual((resultat.returncode, resultat.stdout, resultat.stderr),
                         (23, "<--config>\n<un dossier/config.toml>\n<>\n", ""))

    def test_loginctl_absent_ne_bloque_pas_noctalia(self):
        resultat = self.lancer()
        self.assertEqual((resultat.returncode, resultat.stdout, resultat.stderr), (0, "absent\n", ""))

    def test_loginctl_bruyant_reste_silencieux(self):
        self.outil("loginctl", 'printf "logind indisponible\\n" >&2; exit 1')
        resultat = self.lancer()
        self.assertEqual((resultat.returncode, resultat.stdout, resultat.stderr), (0, "absent\n", ""))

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
