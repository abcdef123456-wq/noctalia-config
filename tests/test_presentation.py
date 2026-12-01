"""Mode Présentation : café confirmé par Noctalia, synchronisation de l'île et restauration réessayable.
Faux qs, noctalia et notify-send ; aucune commande de la session réelle."""
import itertools
import os
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile
import time
import unittest

RACINE = Path(__file__).resolve().parents[1]
SCRIPT = RACINE / "home/.local/bin/nc-presentation"

# Faux qs : exécute les vrais corps JavaScript du café ; execDetached reste détaché.
FAUX_QS = '''#!/bin/sh
echo "$*" >> "$D/journal"
[ -n "$QS_MUET" ] && exit 1
[ -f "$D/refus" ] && grep -qFf "$D/refus" <<EOF && exit 1
$*
EOF
if [ "$SUSPENDRE" = "$6${7:+ $7}" ]; then
  echo oui > "$D/activation-suspendue"
  read -r _ < "$D/reprise-activation"
fi
case "$*" in
  *cafeEtat*) cat "$D/cafe" ;;
  *concentrationEtat*) cat "$D/dnd" ;;
  *"cafeRegler "*) node "$D/cafe.cjs" "$7" ;;
  *"concentrationRegler true"*) echo oui > "$D/dnd" ;;
  *"concentrationRegler false"*) echo non > "$D/dnd" ;;
esac
'''

FAUX_NOCTALIA = '''#!/bin/sh
echo "$*" >> "$D/journal-noctalia"
[ -f "$D/refus-noctalia" ] && grep -qxF "$2" "$D/refus-noctalia" && exit 1
if [ "$CAFE_DETACHE" = oui ] && [ "$2" = caffeine-enable ] && [ -p "$D/reprise-cafe" ]; then
  read -r _ < "$D/reprise-cafe"
fi
case "$*" in
  "msg caffeine-enable") echo oui > "$D/cafe-reel" ;;
  "msg caffeine-disable") echo non > "$D/cafe-reel" ;;
  *) exit 2 ;;
esac
[ "$CAFE_DETACHE" = oui ] && [ "$2" = caffeine-enable ] && echo oui > "$D/cafe-detache-termine"
exit 0
'''

# Seules les signatures typées QML sont converties ; les corps exécutés viennent du dépôt.
CAFE_JAVASCRIPT = r'''
const fs = require("node:fs"), vm = require("node:vm"), { spawn } = require("node:child_process");
const dossier = process.env.D, qml = process.env.QML;
function extraire(fichier, nom) {
    const source = fs.readFileSync(qml + "/" + fichier, "utf8");
    const motif = new RegExp("function " + nom + "\\(([^)]*)\\)(?:\\s*:\\s*\\w+)?\\s*\\{([^\\n]*)\\}");
    const resultat = source.match(motif);
    if (!resultat) throw new Error("Fonction QML introuvable : " + nom);
    return "function " + nom + "(" + resultat[1].replace(/:\s*\w+/g, "") + ") {" + resultat[2] + "}";
}
const etat = vm.createContext({
    cafe: fs.readFileSync(dossier + "/cafe", "utf8").trim() === "oui",
    Quickshell: { execDetached(commande) {
        const enfant = spawn(commande[0], commande.slice(1), {
            detached: true, stdio: "ignore", env: { ...process.env, CAFE_DETACHE: "oui" }
        });
        fs.appendFileSync(dossier + "/detaches", enfant.pid + "\n");
        enfant.unref();
    } }
});
vm.runInContext(extraire("Etat.qml", "basculerCafe") + "\n" + extraire("Etat.qml", "cafeRegler"), etat);
const ipc = vm.createContext({ Etat: etat });
vm.runInContext(extraire("shell.qml", "cafeRegler"), ipc);
ipc.cafeRegler(process.argv[2] === "true");
fs.writeFileSync(dossier + "/cafe", etat.cafe ? "oui\n" : "non\n");
'''

FAUX_FLOCK = '''#!/bin/sh
[ "$TEMOIN_VERROU" = oui ] && echo oui > "$D/attente-verrou"
exec "$VRAI_FLOCK" "$@"
'''


@unittest.skipUnless(all(shutil.which(nom) for nom in ("bash", "timeout", "node", "flock")),
                     "bash, timeout, node et flock requis")
class Presentation(unittest.TestCase):
    def setUp(self):
        self._t = tempfile.TemporaryDirectory(prefix="ncp-", dir=os.environ.get("TMPDIR"))
        self.addCleanup(self._t.cleanup)
        self.d = Path(self._t.name)
        (self.d / "bin").mkdir()
        (self.d / "home/.local/bin").mkdir(parents=True)
        (self.d / "run").mkdir()
        (self.d / "cafe.cjs").write_text(CAFE_JAVASCRIPT)
        for nom, corps in (("qs", FAUX_QS), ("noctalia", FAUX_NOCTALIA), ("flock", FAUX_FLOCK),
                           ("notify-send", '#!/bin/sh\necho "$*" >> "$D/notifs"\n')):
            p = self.d / "bin" / nom
            p.write_text(corps)
            p.chmod(0o755)
        self.fichier = self.d / "run/nc-presentation"

    def etats(self, cafe, dnd):
        (self.d / "cafe").write_text(cafe + "\n")
        (self.d / "cafe-reel").write_text(cafe + "\n")
        (self.d / "dnd").write_text(dnd + "\n")

    def lire(self):
        return (self.d / "cafe-reel").read_text().strip(), (self.d / "dnd").read_text().strip()

    def environnement(self, muet=False, sans_session=False, **plus):
        env = {"PATH": f"{self.d}/bin:/usr/bin:/bin", "HOME": str(self.d / "home"), "XDG_CONFIG_HOME": str(self.d / "cfg"),
               "XDG_STATE_HOME": str(self.d / "state"), "XDG_RUNTIME_DIR": str(self.d / "run"), "D": str(self.d),
               "NC_LANGUE": "fr", "QML": str(RACINE / "home/.config/quickshell/nc-ile"),
               "VRAI_FLOCK": shutil.which("flock"), **plus}
        if muet:
            env["QS_MUET"] = "1"
        if sans_session:
            del env["XDG_RUNTIME_DIR"]
        return env

    def lance(self, *args, muet=False, sans_session=False):
        return subprocess.run(["bash", str(SCRIPT), *args], env=self.environnement(muet, sans_session),
                              capture_output=True, text=True, timeout=20)

    def demarrer(self, commande, **plus):
        processus = subprocess.Popen(["bash", str(SCRIPT), commande], env=self.environnement(**plus),
                                     stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, start_new_session=True)

        def nettoyer():
            if processus.poll() is None:
                os.killpg(processus.pid, signal.SIGKILL)
            processus.communicate(timeout=3)

        self.addCleanup(nettoyer)
        return processus

    def attendre(self, condition):
        limite = time.monotonic() + 3
        while not condition():
            self.assertLess(time.monotonic(), limite, "Rendez-vous entre processus non atteint")
            time.sleep(0.01)

    def reprendre(self, nom):
        descripteur = os.open(self.d / nom, os.O_RDWR | os.O_NONBLOCK)
        self.addCleanup(os.close, descripteur)
        os.write(descripteur, b"reprendre\n")

    def test_cafe_detache_ne_rallume_pas_apres_couper(self):
        self.etats("non", "non")
        os.mkfifo(self.d / "reprise-cafe")
        try:
            self.assertEqual(self.lance("activer").returncode, 0)
            self.assertEqual(self.lance("couper").returncode, 0)
        finally:
            if (self.d / "detaches").exists():
                self.reprendre("reprise-cafe")
                self.attendre(lambda: (self.d / "cafe-detache-termine").exists())
        self.assertEqual(self.lire(), ("non", "non"))
        self.assertEqual((self.d / "cafe").read_text().strip(), "non")
        self.assertFalse(self.fichier.exists())
        self.assertIn("Tout est comme avant", (self.d / "notifs").read_text())

    def test_transitions_concurrentes_et_decision_de_bascule_serialisees(self):
        for premiere, seconde, suspension in (
            ("activer", "couper", "concentrationRegler true"),
            ("activer", "basculer", "concentrationRegler true"),
            ("basculer", "basculer", "cafeEtat"),
        ):
            with self.subTest(premiere=premiere, seconde=seconde, suspension=suspension):
                self.etats("non", "non")
                self.fichier.unlink(missing_ok=True)
                for nom in ("activation-suspendue", "attente-verrou", "reprise-activation"):
                    (self.d / nom).unlink(missing_ok=True)
                os.mkfifo(self.d / "reprise-activation")
                activation = self.demarrer(premiere, SUSPENDRE=suspension)
                self.attendre(lambda: (self.d / "activation-suspendue").exists())
                arret = self.demarrer(seconde, TEMOIN_VERROU="oui")
                # Avec verrou : la seconde invocation le demande ; sans lui : elle finit pendant la pause.
                self.attendre(lambda: (self.d / "attente-verrou").exists() or arret.poll() is not None)
                self.reprendre("reprise-activation")
                for processus in (activation, arret):
                    _, erreur = processus.communicate(timeout=5)
                    self.assertEqual(processus.returncode, 0, erreur)
                self.assertEqual(self.lire(), ("non", "non"))
                self.assertEqual((self.d / "cafe").read_text().strip(), "non")
                self.assertFalse(self.fichier.exists())
                self.assertEqual(self.lance("etat").stdout.strip(), "non")

    def test_activer_puis_couper_restaure_les_quatre_combinaisons(self):
        for cafe, dnd in itertools.product(("oui", "non"), repeat=2):
            with self.subTest(cafe=cafe, dnd=dnd):
                self.etats(cafe, dnd)
                self.assertEqual(self.lance("activer").returncode, 0)
                self.assertEqual(self.lire(), ("oui", "oui"))
                self.assertEqual(self.lance("etat").stdout.strip(), "oui")
                self.assertEqual(self.lance("couper").returncode, 0)
                self.assertEqual(self.lire(), (cafe, dnd))
                self.assertFalse(self.fichier.exists())
                self.assertEqual(self.lance("etat").stdout.strip(), "non")

    def test_double_activation_garde_l_etat_d_avant(self):
        self.etats("non", "oui")
        self.lance("activer")
        self.lance("activer")
        self.lance("couper")
        self.assertEqual(self.lire(), ("non", "oui"))

    def test_sans_dossier_de_session_refuse(self):
        """Sans XDG_RUNTIME_DIR : refus, l'île n'est pas appelée et rien n'est écrit dans /tmp."""
        self.etats("non", "non")
        r = self.lance("activer", sans_session=True)
        self.assertEqual(r.returncode, 1)
        self.assertIn("XDG_RUNTIME_DIR", r.stderr)
        self.assertFalse((self.d / "journal").exists())
        self.assertEqual(self.lire(), ("non", "non"))

    def test_couper_sans_activation_ne_fait_rien(self):
        self.etats("oui", "non")
        self.assertEqual(self.lance("couper").returncode, 0)
        self.assertEqual(self.lire(), ("oui", "non"))
        self.assertFalse((self.d / "journal").exists())

    def test_ile_muette_refuse_sans_rien_ecrire(self):
        self.etats("non", "non")
        r = self.lance("activer", muet=True)
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("île", r.stderr)
        self.assertFalse(self.fichier.exists())

    def test_mode_jeu_actif_refuse(self):
        self.etats("non", "non")
        (self.d / "run/nc-mode-jeu").write_text("")
        r = self.lance("activer")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("mode jeu", r.stderr)
        self.assertFalse(self.fichier.exists())
        self.assertEqual(self.lire(), ("non", "non"))

    def test_basculer(self):
        self.etats("non", "non")
        self.lance("basculer")
        self.assertEqual(self.lire(), ("oui", "oui"))
        self.lance("basculer")
        self.assertEqual(self.lire(), ("non", "non"))

    def test_notification_dite(self):
        self.etats("non", "non")
        self.lance("activer")
        self.lance("couper")
        notifs = (self.d / "notifs").read_text()
        self.assertIn("activé", notifs)
        self.assertIn("Tout est comme avant", notifs)
        self.assertNotIn("-u", notifs)

    def test_echecs_ipc_conservent_l_etat_necessaire(self):
        self.etats("non", "non")
        refus = self.d / "refus"
        for commande in ("cafeRegler true", "concentrationRegler true"):
            with self.subTest(commande=commande):
                refus.write_text(commande)
                r = self.lance("activer")
                self.assertEqual(r.returncode, 1)
                self.assertIn("échouée", r.stderr)
                self.assertEqual(self.lire(), ("non", "non"))
                self.assertFalse(self.fichier.exists())
                self.assertNotIn("Mode Présentation activé", (self.d / "notifs").read_text())
                (self.d / "notifs").unlink()
        refus.unlink()
        self.assertEqual(self.lance("activer").returncode, 0)
        refus.write_text("cafeRegler false")
        r = self.lance("couper")
        self.assertEqual(r.returncode, 1)
        self.assertTrue(self.fichier.exists())
        self.assertEqual(self.lance("etat").stdout.strip(), "non")
        self.assertNotIn("Mode Présentation désactivé", (self.d / "notifs").read_text())
        refus.unlink()
        self.assertEqual(self.lance("couper").returncode, 0)
        self.assertEqual(self.lire(), ("non", "non"))
        self.assertFalse(self.fichier.exists())

    def activation_et_retour_arriere_refuses(self):
        self.etats("non", "non")
        (self.d / "refus").write_text("concentrationRegler true\ncafeRegler false\n")
        (self.d / "refus-noctalia").write_text("caffeine-disable\n")
        self.assertEqual(self.lance("activer").returncode, 1)
        self.assertEqual(self.lire(), ("oui", "non"))
        self.assertTrue(self.fichier.exists())

    def test_double_echec_ne_declare_pas_le_mode_actif(self):
        self.activation_et_retour_arriere_refuses()
        self.assertEqual(self.lance("etat").stdout.strip(), "non")

    def test_nouvelle_activation_apres_double_echec_refait_ipc(self):
        self.activation_et_retour_arriere_refuses()
        (self.d / "refus").unlink()
        (self.d / "refus-noctalia").unlink()
        (self.d / "journal").write_text("")
        self.assertEqual(self.lance("activer").returncode, 0)
        self.assertIn("concentrationRegler true", (self.d / "journal").read_text())
        self.assertEqual(self.lire(), ("oui", "oui"))
        self.assertEqual(self.lance("etat").stdout.strip(), "oui")
        self.assertEqual(self.lance("couper").returncode, 0)
        self.assertEqual(self.lire(), ("non", "non"))
        self.assertFalse(self.fichier.exists())

    def test_noctalia_refuse_la_desactivation_malgre_ipc_reussi(self):
        self.etats("non", "non")
        self.assertEqual(self.lance("activer").returncode, 0)
        (self.d / "notifs").write_text("")
        refus = self.d / "refus-noctalia"
        refus.write_text("caffeine-disable\n")
        self.assertEqual(self.lance("couper").returncode, 1)
        self.assertEqual(self.lire(), ("oui", "non"))
        self.assertTrue(self.fichier.exists())
        self.assertNotIn("Tout est comme avant", (self.d / "notifs").read_text())
        refus.unlink()
        self.assertEqual(self.lance("couper").returncode, 0)
        self.assertEqual(self.lire(), ("non", "non"))
        self.assertFalse(self.fichier.exists())

    def test_noctalia_refuse_l_activation_malgre_ipc_reussi(self):
        self.etats("non", "non")
        (self.d / "refus-noctalia").write_text("caffeine-enable\n")
        self.assertEqual(self.lance("activer").returncode, 1)
        self.assertEqual(self.lire(), ("non", "non"))
        self.assertFalse(self.fichier.exists())
        self.assertNotIn("Mode Présentation activé", (self.d / "notifs").read_text())

    def test_erreur_restauration_critique_si_concentration_reste_active(self):
        self.etats("non", "non")
        self.assertEqual(self.lance("activer").returncode, 0)
        (self.d / "notifs").write_text("")
        refus = self.d / "refus"
        refus.write_text("concentrationRegler false\n")
        self.assertEqual(self.lance("couper").returncode, 1)
        self.assertEqual(self.lire(), ("non", "oui"))
        self.assertIn("-u critical Restauration échouée", (self.d / "notifs").read_text())
        refus.unlink()
        self.assertEqual(self.lance("basculer").returncode, 0)
        self.assertEqual(self.lire(), ("non", "non"))
        self.assertFalse(self.fichier.exists())

    def test_erreur_retour_arriere_critique(self):
        self.activation_et_retour_arriere_refuses()
        self.assertIn("-u critical Restauration échouée", (self.d / "notifs").read_text())

    def test_ipc_de_l_ile_a_les_fonctions(self):
        src = (RACINE / "home/.config/quickshell/nc-ile/shell.qml").read_text()
        self.assertIn("function cafeEtat(): string", src)
        self.assertIn("function cafeRegler(actif: bool): void", src)
        etat = (RACINE / "home/.config/quickshell/nc-ile/Etat.qml").read_text()
        self.assertIn("function cafeRegler(actif)", etat)


if __name__ == "__main__":
    unittest.main()
