"""Panneau VPN de l'île (Vpn.qml, VpnEtat.qml, VpnLigne.qml) : lu depuis des sources (aucun sondage, aucun component inline,
LazyLoader, IPC, raccourci, réglages) et hors écran avec le vrai qs lancé par « qs -p » (jamais l'île réelle), HOME et XDG_*
isolés, un faux nc-vpn, un faux nmcli (« monitor » envoie une ligne puis se tait), un faux zenity et un faux notify-send :
tunnels affichés (plusieurs montés), clics (connecter, déconnecter, tout déconnecter), noms masqués pendant un partage d'écran,
IP publique jamais demandée par défaut ni en partage, mises à jour sur événements seulement, NetworkManager absent, écran éteint."""
import json
import re
from pathlib import Path
import shutil
import tempfile
import threading
import time
import textwrap
import unittest

from tests import _ile_hors_ecran as H

REPO = Path(__file__).resolve().parents[1]
QML = REPO / "home/.config/quickshell/nc-ile"
U1 = "11111111-1111-4111-8111-111111111111"
U2 = "22222222-2222-4222-8222-222222222222"
U3 = "33333333-3333-4333-8333-333333333333"

FAUX_PARTAGE = "pragma Singleton\nimport QtQuick\nQtObject { property bool silence: false }\n"
FAUX_NC_VPN = r'''#!/usr/bin/env python3
import json, os, sys, time
H = os.environ["HOME"]
a = sys.argv[1:]
open(H + "/appels", "a").write(json.dumps(a) + "\n")
if a[:1] == ["etat-json"]:
    n = sum(1 for l in open(H + "/appels") if json.loads(l) == ["etat-json"]) - 1
    f = H + "/etat-%d.json" % n
    print(open(f if os.path.exists(f) else H + "/etat.json").read())
elif a[:2] == ["indicateur", "--json"]:
    n = sum(1 for l in open(H + "/appels") if json.loads(l) == ["indicateur", "--json"]) - 1
    f = H + "/etat-%d.json" % n
    e = json.loads(open(f if os.path.exists(f) else H + "/etat.json").read())
    if os.path.exists(H + "/delai-%d" % n): time.sleep(float(open(H + "/delai-%d" % n).read()))     # lecture lente : la réponse est déjà décidée, donc périmée
    act = e.get("actives", [])
    if not e.get("disponible"):
        print(json.dumps(dict(disponible=False, actif=False, fournisseur="", pays="", nom="", nombre=0)))
    elif not act:
        print(json.dumps(dict(disponible=True, actif=False, fournisseur="", pays="", nom="", nombre=0, mullvad=e.get("mullvad", False))))
    else:
        print(json.dumps(dict(disponible=True, actif=True, fournisseur=act[0].get("fournisseur", ""), pays=act[0].get("pays", ""),
                              nom=act[0]["nom"], nombre=len(act), mullvad=e.get("mullvad", False))))
elif a[:2] == ["killswitch", "etat-json"]:
    f = H + "/ks.json"
    print(open(f).read() if os.path.exists(f) else json.dumps(dict(installe=True, voulu=True, actif=False, refus="", limites=["Limite un", "Limite deux"])))
elif a[:2] == ["killswitch", "activer"] or a[:2] == ["killswitch", "desactiver"]:
    open(H + "/ks.json", "w").write(json.dumps(dict(installe=True, voulu=True, actif=a[1] == "activer", refus="", limites=["Limite un", "Limite deux"])))
elif a[:1] == ["fournisseur"]:
    if json.loads(open(H + "/etat.json").read()).get("lent"):
        import time; time.sleep(2)            # une action qui dure : pour vérifier ce que relire() fait pendant ce temps
elif a[:1] == ["fournisseurs-json"]:
    e = json.loads(open(H + "/etat.json").read())
    if "fournisseurs" in e: print(json.dumps(dict(contrat=1, fournisseurs=e["fournisseurs"])))
elif a[:2] == ["mullvad", "pays-json"]:
    e = json.loads(open(H + "/etat.json").read())
    print(json.dumps(dict(pays=e.get("mullvad_pays", []))))
elif a[:2] == ["mullvad", "etat-json"]:
    e = json.loads(open(H + "/etat.json").read()).get("mullvad_etat", dict(installe=False))
    if e.get("dynamique"):                  # l'état suit les actions déjà notées : pays choisi, connecter, deconnecter
        pays, con = "", False
        for l in open(H + "/appels"):
            x = json.loads(l)
            if x[:2] == ["mullvad", "pays"]: pays = x[2].upper()
            elif x[:2] == ["mullvad", "connecter"]: con = True
            elif x[:2] == ["mullvad", "deconnecter"]: con = False
        e = dict(e, connecte=con, pays=pays if con else "", hote=(pays.lower() + "-got-wg-004") if con else "")
    print(json.dumps(e))
elif a[:1] == ["ip-publique"]:
    print('{"ip": "203.0.113.7"}')
'''
FAUX_INSTALLEUR = r'''#!/usr/bin/env python3
import json, os, sys
H = os.environ["HOME"]
open(H + "/appels", "a").write(json.dumps(["nc-assistant-install"] + sys.argv[1:]) + "\n")
open(H + "/ks.json", "w").write(json.dumps(dict(installe=True, voulu=True, actif=False, refus="", limites=["Limite un"])))
'''
FAUX_NMCLI = r'''#!/usr/bin/env python3
import os, sys, time
H = os.environ["HOME"]
open(H + "/appels-nmcli", "a").write(" ".join(sys.argv[1:]) + "\n")
if sys.argv[1:] == ["monitor"]:
    time.sleep(1.0)
    print("tun0: connected", flush=True)
    time.sleep(20)
'''
FAUX_MULLVAD = r'''#!/usr/bin/env python3
import os, sys, time
H = os.environ["HOME"]
open(H + "/appels-mullvad", "a").write(" ".join(sys.argv[1:]) + "\n")
if sys.argv[1:] == ["status", "listen"]:
    time.sleep(20)
'''
NMCLI_MUET = r'''#!/usr/bin/env python3
import os, sys, time
H = os.environ["HOME"]
open(H + "/appels-nmcli", "a").write(" ".join(sys.argv[1:]) + "\n")
if sys.argv[1:] == ["monitor"]:
    time.sleep(20)
'''
NOMS_VPN = ("VpnEtat", "VpnLigne", "VpnProtections", "VpnEntete", "VpnCarte", "VpnStat", "VpnBarre", "VpnPastille", "VpnFiltres",
            "VpnListe", "VpnRangee", "VpnCarteFournisseur", "VpnInstaller", "VpnPied", "VpnDebit", "VpnCompteur")
LIGNE_J = lambda uuid, nom, typ, active, iface: dict(uuid=uuid, nom=nom, type=typ, active=active, interface=iface if active else "")


def etat_deux_tunnels():
    c = [LIGNE_J(U1, "Labo", "vpn", False, ""), LIGNE_J(U2, "Maison", "wireguard", True, "wg-maison"), LIGNE_J(U3, "Bureau", "vpn", True, "tun1")]
    return dict(disponible=True, connexions=c, actives=[x for x in c if x["active"]])


def panneau_hors_fenetre():
    """Vpn.qml comme dans test_code_qml : une fenêtre ordinaire à la place de la FloatingWindow de Quickshell (qui n'existe pas
    hors de Quickshell) ; ce qui est propre à Quickshell (taille voulue, taille minimale, signal closed) est retiré, et vérifié à part."""
    source = (QML / "Vpn.qml").read_text()
    assert "FloatingWindow {" in source
    source = source.replace("FloatingWindow {", "Window {")
    for l in ("    implicitWidth: vpn.largeurCarte\n",
              "    implicitHeight: Math.min(Math.round(vpn.hauteurEcran * 0.9), contenu.implicitHeight + 48)\n",
              "    minimumSize: Qt.size(420, 260)\n", "    onClosed: vpn.fermer()\n"):
        assert l in source, l
        source = source.replace(l, "")
    source = source.replace("vpn.screen ? vpn.screen.width : 1600", "1600").replace("vpn.screen ? vpn.screen.height : 1000", "1000")
    assert '    color: "transparent"\n' in source
    return source.replace('    color: "transparent"\n', '    color: "transparent"; width: 900; height: 800; visible: true\n')


class Sources(unittest.TestCase):
    def setUp(self):
        self.etat = (QML / "VpnEtat.qml").read_text()
        self.vpn = (QML / "Vpn.qml").read_text()
        self.shell = (QML / "shell.qml").read_text()

    def test_aucun_sondage_ni_component_inline(self):
        fichiers = sorted(f.stem for f in QML.glob("Vpn*.qml"))
        for attendu in ("Vpn", "VpnEtat", "VpnLigne", "VpnProtections", "VpnEntete", "VpnCarte", "VpnStat", "VpnBarre", "VpnPastille",
                        "VpnFiltres", "VpnListe", "VpnRangee", "VpnCarteFournisseur", "VpnInstaller", "VpnPied", "VpnDebit", "VpnCompteur"):
            self.assertIn(attendu, fichiers)          # chaque composant dans son propre fichier
        for nom in fichiers:
            src = (QML / (nom + ".qml")).read_text()
            self.assertNotRegex(src, r"(?m)^\s*component ", nom)
            rep = [l for l in src.splitlines() if re.search(r"repeat:\s*true", l)]
            if nom == "VpnEtat":      # un seul Timer répétitif : l'état du kill switch, toutes les 10 s, panneau ouvert et écran allumé seulement
                self.assertEqual(len(rep), 1, rep)
                self.assertIn("interval: 10000", rep[0])
                self.assertIn("v.panneauOuvert", rep[0])
                self.assertIn("Etat.ecranVu", rep[0])
                self.assertIn("!v.masque", rep[0])
            elif nom == "VpnDebit":   # les débits : une fois par seconde, seulement si « actif » (fenêtre ouverte et écran allumé)
                self.assertEqual(len(rep), 1, rep)
                self.assertIn("interval: 1000", rep[0])
                self.assertIn("running: d.actif", rep[0])
            else:
                self.assertNotRegex(src, r"repeat:\s*true", nom + " : jamais de relevé toutes les N secondes")
        debit = (QML / "VpnDebit.qml").read_text()
        self.assertIn("model: d.actif ? d.interfaces : []", debit)       # pas de compteur fenêtre fermée ou écran éteint
        self.assertIn("actif: VpnEtat.panneauOuvert && Etat.ecranVu", self.vpn)
        self.assertIn('"/class/net/"', (QML / "VpnCompteur.qml").read_text())
        self.assertIn('NC_SYSFS', (QML / "VpnCompteur.qml").read_text())
        self.assertIn('command: ["nmcli", "monitor"]', self.etat)
        self.assertIn("running: v.veille", self.etat)
        self.assertIn("Etat.ecranVu", self.etat)

    def test_panneau_charge_a_la_demande_et_ipc(self):
        self.assertIn("function vpn(): void", self.shell)
        self.assertRegex(self.shell, r"LazyLoader \{\s*id: chargeurVpn\s*active: racine\.vpnOuvert")
        self.assertIn("Keys.onEscapePressed", self.vpn)

    def test_noms_en_texte_brut_et_masques_en_partage(self):
        self.assertIn("Partage.silence", self.etat)
        self.assertNotIn("RichText", self.vpn + (QML / "VpnLigne.qml").read_text())
        self.assertNotIn("textFormat", self.vpn)          # Texte.qml est en Text.PlainText
        self.assertNotRegex(self.vpn, r'(?m)^\s*Text \{')

    def test_ip_publique_https_et_hors_partage(self):
        self.assertIn('Reglages.val("VPN_IP_PUBLIQUE", "non") === "oui"', self.etat)
        self.assertIn('indexOf("https://") === 0', self.etat)
        self.assertIn("!masque", self.etat)

    def test_raccourci_reglages_et_documentation(self):
        lua = (REPO / "home/.config/hypr/nc/raccourcis.lua").read_text()
        self.assertIn('SUPER .. " + ALT + code:55"', lua)
        self.assertIn("ile vpn", lua)
        self.assertIn("Super` + `Alt` + `V", (REPO / "RACCOURCIS.md").read_text())
        self.assertIn("Super + Alt + V", (REPO / "README.md").read_text())
        compact = (QML / "Compact.qml").read_text()
        self.assertIn("visible: VpnEtat.indicateur", compact)
        self.assertIn("VpnEtat.libelle", compact)
        self.assertIn("VpnEtat.demanderPanneau()", (QML / "Ile.qml").read_text())       # un clic sur l'indicateur ouvre le panneau complet
        self.assertIn("onOuvrirPanneau", self.shell)
        self.assertEqual(lua.count('SUPER .. " + ALT + code:55"'), 1)

    def test_fenetre_sans_contour_ni_arrondi_qml(self):
        # Vraie fenêtre : Hyprland dessine l'unique bordure et les coins ; un contour ou un arrondi QML ferait des coins doubles
        # (les cartes intérieures, plus bas, gardent leurs arrondis)
        fond = self.vpn[self.vpn.index("FloatingWindow {"):self.vpn.index("// Le focus clavier de départ")]
        self.assertNotRegex(fond, r"\bradius\s*:", "aucun arrondi sur le fond de la fenêtre")
        self.assertNotRegex(fond, r"\bborder\.", "aucun contour sur le fond de la fenêtre")
        self.assertNotRegex(self.vpn, r"anchors\.margins:\s*-", "rien ne déborde du fond")
        self.assertEqual(fond.count("Rectangle {"), 1, "un seul fond")
        self.assertNotIn("Couleurs.aContour", self.vpn)
        self.assertRegex(fond, r'id: fondVerre\s*objectName: "nc-vpn-fond"\s*anchors\.fill: parent')

    def test_aucune_ligne_de_shell_construite_avec_un_nom(self):
        # deux seulement : l'enveloppe de zenity (texte fixe, fichier choisi jamais dedans) et l'écriture du fichier d'état de la barre
        # (texte fixe aussi : le JSON arrive en $1, jamais collé dans la ligne)
        self.assertEqual(self.etat.count('["sh", "-c"'), 2)
        self.assertIn('"sh", barreEnCours]', self.etat)
        self.assertNotIn("execDetached([\"sh\"", self.etat)


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class HorsEcran(unittest.TestCase):
    def lancer(self, corps, etats=None, reglages=None, delai=30, ks=None, sysfs=None, croissance=False, nmcli=FAUX_NMCLI, delais=None):
        """etats : {0: état de départ, 1: état à la 2e lecture…} ; renvoie (journal de qs, appels de nc-vpn, appels de nmcli)."""
        with tempfile.TemporaryDirectory(prefix="nc-vpnqml-") as d:
            root = H.preparer(d, ("Couleurs", "Texte", "Ico", "BoutonReglages", "PetalePanneaux") + NOMS_VPN,
                              extra={"Vpn.qml": panneau_hors_fenetre(), "Partage.qml": FAUX_PARTAGE},
                              singletons=("VpnEtat", "Partage", "PetalePanneaux"))
            home = root / "home"
            (home / ".local/bin").mkdir(parents=True)
            for nom, texte, ou in (("nc-vpn", FAUX_NC_VPN, home / ".local/bin"), ("nc-assistant-install", FAUX_INSTALLEUR, home / ".local/bin"), ("nmcli", nmcli, root / "bin"),
                                   ("mullvad", FAUX_MULLVAD, root / "bin")):
                (ou / nom).write_text(texte)
                (ou / nom).chmod(0o755)
            H.faux(root, "notify-send")
            H.faux(root, "xdg-open", 'printf \'["xdg-open", "%s"]\\n\' "$1" >> "' + str(home) + '/appels"')      # jamais le vrai navigateur
            # Écriture du fichier d'état de la barre : chaque contenu posé (mv) est gardé dans « contenus-barre », puis le vrai mv
            H.faux(root, "mv", 'cat "$2" >> "%s/contenus-barre"; exec /usr/bin/mv "$@"' % root)
            H.faux(root, "zenity", "echo /ailleurs/labo.ovpn")
            etats = etats or {0: etat_deux_tunnels()}
            for k, v in (delais or {}).items():                 # {numéro de la lecture légère : secondes de retard}
                (home / ("delai-%d" % k)).write_text(str(v))
            if ks:
                (home / "ks.json").write_text(json.dumps(ks))
            (home / "etat.json").write_text(json.dumps(etats[0]))
            for k, v in etats.items():
                (home / ("etat-%d.json" % k)).write_text(json.dumps(v))
            entete = H.ENTETE + "import QtTest\n"
            reg = ("Reglages.valeurs = " + json.dumps(reglages) + "\n") if reglages else ""
            (root / "shell.qml").write_text(entete + "ShellRoot {\n id: racine\n property var fen: null\n property bool fermee: false\n property bool ksOuvert: false\n property int etape: 0\n"
                                            " property int ticks: 0\n" + H.OUTILS + OUTILS_VPN
                                            + " TestCase { id: t; name: \"Vpn\"; when: false }\n"
                                            + " Component.onCompleted: { " + reg + "}\n"
                                            + textwrap.dedent(corps) + "\n Timer { interval: 20000; running: true; onTriggered: { console.error(\"ECHEC délai\"); Qt.exit(3) } }\n}\n")
            plus = {}
            arret = threading.Event()
            if sysfs is not None:                # faux /sys/class/net : {interface: (rx, tx)} ; croissance : les compteurs montent sans cesse
                for iface, (rx, tx) in sysfs.items():
                    st = root / "sys/class/net" / iface / "statistics"
                    st.mkdir(parents=True)
                    (st / "rx_bytes").write_text(str(rx) + "\n")
                    (st / "tx_bytes").write_text(str(tx) + "\n")
                plus["NC_SYSFS"] = str(root / "sys")
                if croissance:
                    def monter():
                        n = 0
                        while not arret.wait(0.1):
                            n += 1
                            for iface, (rx, tx) in sysfs.items():
                                st = root / "sys/class/net" / iface / "statistics"
                                (st / "rx_bytes").write_text(str(rx + n * 100000) + "\n")
                                (st / "tx_bytes").write_text(str(tx + n * 20000) + "\n")
                    threading.Thread(target=monter, daemon=True).start()
            try:
                code, sortie = H.lancer(root, delai=delai, **plus)
            finally:
                arret.set()
            run = root / "run"
            self.fichiers_run = {f.name: (f.stat().st_mode & 0o777, f.read_text()) for f in run.iterdir() if f.is_file()}
            self.contenus_barre = [json.loads(x) for x in (root / "contenus-barre").read_text().splitlines()] if (root / "contenus-barre").exists() else []
            for e in H.ERREURS:
                self.assertNotIn(e, sortie, sortie)
            self.assertIn("FINI", sortie, sortie)
            lire = lambda n: [x for x in (home / n).read_text().splitlines()] if (home / n).exists() else []
            self.appels_mullvad = lire("appels-mullvad")
            return sortie, [json.loads(x) for x in lire("appels")], lire("appels-nmcli")

    def test_tunnels_affiches_clics_masquage_et_echap(self):
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var c = Qt.createComponent("Vpn.qml"); verifier(c.status === Component.Ready, c.errorString())
                                   fen = c.createObject(racine); fen.fermer.connect(function () { fermee = true }); etape++; return }
                if (etape === 1) {
                    if (!VpnEtat.tunnelsLus) return       // pas « lu » : la lecture de l'indicateur peut finir avant celle des tunnels
                    var corps = fen.contentItem
                    verifier(tous(corps, "nc-vpn-actif").length === 2, "deux tunnels montés : " + tous(corps, "nc-vpn-actif").length)
                    verifier(tous(corps, "nc-vpn-autre").length === 3, "les trois profils dans la liste : " + tous(corps, "nc-vpn-autre").length)
                    var tx = textes(corps)
                    verifier(tx.indexOf("Réseau privé") >= 0 && tx.indexOf("VPN · connexions et protection") >= 0, "titre et sous-titre : " + tx)
                    verifier(tx.indexOf("Connecté · 2 tunnels") >= 0, "titre de la carte : " + tx)
                    verifier(tx.indexOf("Maison") >= 0 && tx.indexOf("Bureau") >= 0 && tx.indexOf("Labo") >= 0, "noms : " + tx)
                    verifier(tx.indexOf("Fermer") >= 0 && trouver(corps, "nc-vpn-reglages").visible, "Fermer et le réglage")
                    verifier(trouver(corps, "nc-vpn-tout").visible, "Tout déconnecter")
                    verifier(trouver(corps, "nc-vpn-ip") === null || !trouver(corps, "nc-vpn-ip").visible, "pas de ligne d'IP par défaut")
                    verifier(tous(corps, "nc-vpn-bouton").filter(b => b.visible).length === 2, "un Déconnecter par tunnel")
                    Partage.silence = true; etape++; ticks = 0; return }
                if (etape === 2) {
                    if (ticks < 2) return
                    var tx2 = textes(fen.contentItem).join("|")
                    verifier(tx2.indexOf("Maison") < 0 && tx2.indexOf("Bureau") < 0 && tx2.indexOf("Labo") < 0, "noms masqués en partage : " + tx2)
                    verifier(tx2.indexOf("wg-maison") < 0 && tx2.indexOf("tun1") < 0, "interfaces masquées : " + tx2)
                    verifier(tx2.indexOf("Tunnel 1") >= 0 && tx2.indexOf("Tunnel 3") >= 0, "noms génériques : " + tx2)
                    Partage.silence = false; etape++; ticks = 0; return }
                if (etape === 3) {                                             // Déconnecter le premier tunnel monté
                    if (ticks < 2) return
                    t.mouseClick(tous(fen.contentItem, "nc-vpn-bouton").filter(b => b.visible)[0]); etape++; ticks = 0; return }
                if (etape === 4) { if (ticks < 8) return
                    t.mouseClick(tous(fen.contentItem, "nc-vpn-autre")[0]); etape++; ticks = 0; return }       // Connecter Labo
                if (etape === 5) { if (ticks < 8) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-tout")); etape++; ticks = 0; return }
                if (etape === 6) { if (ticks < 8) return
                    t.keyClick(Qt.Key_Escape); verifier(fermee, "Échap ferme"); etape++; ticks = 0; return }
                if (etape === 7) { if (ticks < 2) return
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''')
        self.assertIn(["deconnecter", U2], appels, "bouton Déconnecter du premier tunnel")
        self.assertIn(["connecter", U1], appels, "clic sur une autre connexion")
        self.assertIn(["tout-deconnecter"], appels)
        self.assertFalse([a for a in appels if a[:1] == ["ip-publique"]], "IP publique jamais demandée par défaut")

    def test_clic_indicateur_et_raccourci_ouvrent_la_meme_fenetre(self):
        vpn = (QML / "Vpn.qml").read_text()
        shell = (QML / "shell.qml").read_text()
        self.assertEqual(len(re.findall(r"(?m)^\s*Vpn \{", shell)), 1, "une seule fenêtre VPN dans shell.qml")
        self.assertRegex(shell, r"function vpn\(\): void \{[^}]*racine\.vpnOuvert = !racine\.vpnOuvert")            # Super + Alt + V
        self.assertIn("function onOuvrirPanneau() { if (!racine.vpnOuvert)", shell)                         # clic sur l'indicateur
        self.assertIn("racine.vpnOuvert = true", shell)
        self.assertIn("VpnEtat.demanderPanneau()", (QML / "Ile.qml").read_text())
        self.assertRegex(vpn, r"(?m)^FloatingWindow \{")
        self.assertNotIn("PanelWindow", vpn)
        compact = (QML / "Compact.qml").read_text()
        self.assertIn('nom: "shield_lock"', compact)         # notre glyphe, pas celui des clients
        self.assertIn('objectName: "nc-vpn-pill-glyphe"', compact)

    def test_ip_publique_demandee_a_l_ouverture_seulement_si_voulue_et_jamais_en_partage(self):
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var c = Qt.createComponent("Vpn.qml"); fen = c.createObject(racine); etape++; return }
                if (etape === 1) { if (VpnEtat.ip === "") return
                    verifier(VpnEtat.ip === "203.0.113.7", "IP lue : " + VpnEtat.ip)
                    verifier(textes(fen.contentItem).indexOf("203.0.113.7") >= 0, "IP affichée : " + textes(fen.contentItem))
                    verifier(textes(fen.contentItem).join("|").indexOf("IP via exemple.invalid") >= 0, "pied : IP via le service : " + textes(fen.contentItem))
                    Partage.silence = true; etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 3) return
                    verifier(VpnEtat.ip === "", "IP effacée en partage")
                    verifier(!trouver(fen.contentItem, "nc-vpn-ip").visible, "IP masquée en partage")
                    verifier(textes(fen.contentItem).join("|").indexOf("IP via") < 0, "pied sans le service en partage")
                    etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 8) return; console.log("FINI"); Qt.exit(0) }
            } }
        ''', reglages={"VPN_IP_PUBLIQUE": "oui", "VPN_IP_SERVICE": "https://exemple.invalid/ip"})
        self.assertEqual([a for a in appels if a[:1] == ["ip-publique"]], [["ip-publique"]], "une seule demande, à l'ouverture")

    def test_ip_publique_refusee_sans_https_ou_sans_adresse_et_en_partage_des_l_ouverture(self):
        for reglages, partage in (({"VPN_IP_PUBLIQUE": "oui", "VPN_IP_SERVICE": "http://exemple.invalid/ip"}, False),
                                  ({"VPN_IP_PUBLIQUE": "oui", "VPN_IP_SERVICE": ""}, False),
                                  ({"VPN_IP_PUBLIQUE": "non", "VPN_IP_SERVICE": "https://exemple.invalid/ip"}, False),
                                  ({"VPN_IP_PUBLIQUE": "oui", "VPN_IP_SERVICE": "https://exemple.invalid/ip"}, True)):
            with self.subTest(reglages=reglages, partage=partage):
                _, appels, _ = self.lancer('''
                    Timer { interval: 100; running: true; repeat: true; onTriggered: {
                        ticks++
                        if (etape === 0) { Partage.silence = %s; var c = Qt.createComponent("Vpn.qml"); fen = c.createObject(racine); etape++; return }
                        if (etape === 1) { if (ticks < 12) return; verifier(VpnEtat.lu && VpnEtat.ip === "", "pas d'IP"); console.log("FINI"); Qt.exit(0) }
                    } }
                ''' % ("true" if partage else "false"), reglages=reglages)
                self.assertFalse([a for a in appels if a[:1] == ["ip-publique"]], appels)

    def test_mises_a_jour_sur_evenements_seulement(self):
        un = etat_deux_tunnels()
        zero = dict(disponible=True, connexions=un["connexions"][:1] + [dict(un["connexions"][1], active=False, interface="")], actives=[])
        _, appels, nmcli = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var d = VpnEtat.disponible; etape++; ticks = 0; return }
                if (etape === 1) {
                    if (ticks === 8) verifier(VpnEtat.lu && VpnEtat.indNombre === 0 && !VpnEtat.indicateur, "départ : aucun tunnel, pas de bouclier")
                    if (ticks < 38) return
                    verifier(VpnEtat.indNombre === 2 && VpnEtat.indicateur, "l'événement de nmcli a relancé la lecture : " + VpnEtat.indNombre)
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: zero, 1: zero, 2: un})
        self.assertEqual(nmcli, ["monitor"], "nmcli monitor lancé une seule fois")
        self.assertEqual([a for a in appels if a == ["indicateur", "--json"]], [["indicateur", "--json"]] * 3,
                         "un relevé au départ, un après le départ du moniteur, un seul après l'événement, aucun entre les deux")

    def test_libelle_fournisseur_pays_drapeau_plusieurs_tunnels_et_partage(self):
        c = [LIGNE_J(U2, "ProtonVPN FR#12", "vpn", True, "proton0"), LIGNE_J(U3, "Bureau", "vpn", True, "tun1"),
             LIGNE_J(U1, "Labo", "vpn", False, "")]
        c[0].update(fournisseur="Proton VPN", pays="FR")
        etat = dict(disponible=True, connexions=c, actives=c[:2])
        _, appels, nmcli = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var d = VpnEtat.disponible; etape++; ticks = 0; return }
                if (etape === 1) { if (ticks < 8) return
                    verifier(VpnEtat.indicateur, "indicateur")
                    var attendu = "Proton VPN · " + String.fromCodePoint(0x1F1EB, 0x1F1F7) + " FR +1"
                    verifier(VpnEtat.libelle === attendu, "libellé : " + VpnEtat.libelle)
                    Partage.silence = true; etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 2) return
                    verifier(VpnEtat.libelle === "VPN", "partage : VPN seul : " + VpnEtat.libelle)
                    Partage.silence = false; VpnEtat.indPays = "fr"
                    etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 2) return
                    verifier(VpnEtat.drapeau === "", "un code pays mal formé n'a pas de drapeau")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat})
        self.assertEqual(appels[0], ["indicateur", "--json"])
        self.assertFalse([a for a in appels if a[0] == "etat-json"], "panneau fermé : lecture légère seulement")

    def test_client_non_connecte_ne_donne_rien(self):
        c = [LIGNE_J(U1, "ProtonVPN FR#12", "vpn", False, ""), LIGNE_J(U2, "mullvad-de1", "wireguard", False, "")]
        c[0].update(fournisseur="Proton VPN", pays="FR")
        self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var d = VpnEtat.disponible; etape++; ticks = 0; return }
                if (etape === 1) { if (ticks < 8) return
                    verifier(VpnEtat.lu && !VpnEtat.indicateur && VpnEtat.indFournisseur === "", "rien d'affiché")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: dict(disponible=True, connexions=c, actives=[])})

    def test_vpn_indicateur_non_pas_d_indicateur_ni_de_moniteur(self):
        _, appels, nmcli = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var d = VpnEtat.disponible; etape++; ticks = 0; return }
                if (etape === 1) { if (ticks < 8) return
                    verifier(!VpnEtat.indicateur && !VpnEtat.veille, "VPN_INDICATEUR=non")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', reglages={"VPN_INDICATEUR": "non"})
        self.assertEqual(nmcli, [], "pas de moniteur")
        self.assertEqual(appels, [], "pas de lecture")

    def test_panneau_complet_protections_et_resume_masque_en_partage(self):
        c = [LIGNE_J(U2, "ProtonVPN FR#12", "vpn", True, "proton0"), LIGNE_J(U3, "Labo", "wireguard", True, "wg-labo")]
        c[0].update(fournisseur="Proton VPN", pays="FR")
        self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 6) return
                    var corps = fen.contentItem
                    var tx = textes(corps)
                    var fl = String.fromCodePoint(0x1F1EB, 0x1F1F7)
                    verifier(trouver(corps, "nc-vpn-ks-pastille").visible, "pastille Kill switch")
                    verifier(!trouver(corps, "nc-vpn-protections").visible, "détail replié au départ")
                    verifier(trouver(corps, "nc-vpn-importer").visible && trouver(corps, "nc-vpn-actifs").visible, "fenêtre complète")
                    verifier(tx.indexOf("Connecté · " + fl + " FR · 2 tunnels") >= 0, "titre de la carte : " + tx)
                    verifier(tx.join("|").indexOf("Proton VPN · " + fl + " FR") >= 0, "ligne du tunnel : " + tx)
                    verifier(tx.indexOf("Importer un profil") >= 0 && tx.indexOf("Rechercher un pays, un serveur ou un profil…") >= 0, "boutons : " + tx)
                    verifier(tx.join("|").indexOf("Profils NetworkManager et clients installés · Débits mesurés sur le tunnel") >= 0, "pied : " + tx)
                    verifier(!tx.some(x => x.indexOf("IP via") >= 0), "pas d'IP, donc pas d'« IP via »")
                    Partage.silence = true; etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 2) return
                    var t2 = textes(fen.contentItem).join("|")
                    verifier(t2.indexOf("Proton VPN") < 0 && t2.indexOf("FR") < 0 && t2.indexOf("proton0") < 0, "fournisseur, pays et interface masqués : " + t2)
                    verifier(t2.indexOf("Connecté · 2 tunnels") >= 0, "titre sans pays en partage : " + t2)
                    verifier(!trouver(fen.contentItem, "nc-vpn-ks-pastille").visible, "pas de kill switch en partage")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: dict(disponible=True, connexions=c, actives=c)})

    def test_carte_deux_tunnels_filtres_recherche_et_pastille_du_filtre(self):
        c = [LIGNE_J(U2, "ProtonVPN FR#12", "vpn", True, "proton0"), LIGNE_J(U3, "Labo", "wireguard", False, ""),
             LIGNE_J(U1, "Cyberghost DE", "vpn", False, "")]
        c[0].update(fournisseur="Proton VPN", pays="FR")
        c[2].update(fournisseur="CyberGhost", pays="DE")
        etat = dict(disponible=True, connexions=c, actives=c[:1], mullvad=False)
        self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 6) return
                    var corps = fen.contentItem
                    verifier(trouver(corps, "nc-vpn-filtre-tous") && trouver(corps, "nc-vpn-filtre-proton") && trouver(corps, "nc-vpn-filtre-nord")
                             && trouver(corps, "nc-vpn-filtre-mullvad") && trouver(corps, "nc-vpn-filtre-perso"), "pastilles")
                    verifier(trouver(corps, "nc-vpn-filtre-cyberghost"), "CyberGhost détecté : sa pastille")
                    verifier(tous(corps, "nc-vpn-autre").length === 3, "Tous : trois profils")
                    t.mouseClick(trouver(corps, "nc-vpn-filtre-perso")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 2) return
                    var autres = tous(fen.contentItem, "nc-vpn-autre")
                    verifier(autres.length === 1 && textes(autres[0]).indexOf("Labo") >= 0, "Profils perso : Labo seulement : " + autres.length)
                    verifier(textes(autres[0]).join("|").indexOf("Profil · WireGuard") >= 0, "profil · protocole : " + textes(autres[0]))
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-cyberghost")); etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 2) return
                    var cg = tous(fen.contentItem, "nc-vpn-autre")
                    verifier(cg.length === 1 && textes(cg[0]).join("|").indexOf("Cyberghost DE") >= 0, "CyberGhost : son profil")
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-tous")); etape++; ticks = 0; return }
                if (etape === 4) { if (ticks < 2) return
                    var champ = trouver(fen.contentItem, "nc-vpn-recherche")
                    champ.forceActiveFocus(); champ.text = "lab"; etape++; ticks = 0; return }
                if (etape === 5) { if (ticks < 2) return
                    var r = tous(fen.contentItem, "nc-vpn-autre")
                    verifier(r.length === 1 && textes(r[0]).indexOf("Labo") >= 0, "recherche « lab » : Labo seul : " + r.length)
                    trouver(fen.contentItem, "nc-vpn-recherche").text = "zzzz"; etape++; ticks = 0; return }
                if (etape === 6) { if (ticks < 2) return
                    verifier(tous(fen.contentItem, "nc-vpn-autre").length === 0 && trouver(fen.contentItem, "nc-vpn-vide").visible, "aucun résultat")
                    trouver(fen.contentItem, "nc-vpn-recherche").text = "fr"; etape++; ticks = 0; return }
                if (etape === 7) { if (ticks < 2) return
                    var fr = tous(fen.contentItem, "nc-vpn-autre")
                    verifier(fr.length === 1 && textes(fr[0]).join("|").indexOf("ProtonVPN FR#12") >= 0, "recherche par code pays : " + fr.length)
                    verifier(textes(fr[0]).indexOf("Connecté") >= 0, "la ligne du tunnel monté est marquée Connecté")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat})

    def test_panneau_opaque_et_contraste_des_etats(self):
        for theme in ("sakura", "retro", "pluie-verte", "penombre", "papier", "ocean", "matrice", "everforest", "cyberjaune", "clair-neutre", "brutaliste"):
            with self.subTest(theme=theme):
                self.verifier_panneau_contraste(theme)

    def verifier_panneau_contraste(self, theme):
        etat = etat_deux_tunnels()
        etat["fournisseurs"] = [
            dict(id="nord", nom="NordVPN", etat="absent", message="", pays_actif="", connecte=False, peut_login=False,
                 installation=dict(mode="guide", lien="https://support.nordvpn.com/hc/en-us/articles/1-x", etapes=["Première étape."]))
        ]
        self.lancer('''
            function element(nom) { return trouver(fen.contentItem, "nc-vpn-" + nom) }
            function luminance(c) {
                function canal(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
                return 0.2126 * canal(c.r) + 0.7152 * canal(c.g) + 0.0722 * canal(c.b)
            }
            function verifierContraste(texte, fond, nom) {
                var clair = luminance(fond), sombre = luminance(texte)
                var rapport = (Math.max(clair, sombre) + 0.05) / (Math.min(clair, sombre) + 0.05)
                verifier(texte.a === 1 && fond.a === 1 && rapport >= 4.5, nom + " : contraste " + rapport)
            }
            function lireSur(item, fond) {
                if (!item.visible) return
                if (item.border !== undefined) fond = item.color
                if (item.text && item.color !== undefined) verifierContraste(item.color, fond, item.text)
                for (var i = 0; i < item.children.length; i++) lireSur(item.children[i], fond)
            }
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) {
                    var k = Qt.createComponent("Vpn.qml")
                    if (!verifier(k.status === Component.Ready, k.errorString())) return
                    fen = k.createObject(racine); etape++; return
                }
                if (ticks < 3 || !VpnEtat.lu || !VpnEtat.ksLu) return
                var fond = element("fond"), champ = element("recherche"), carte = element("carte")
                if (etape <= 6) lireSur(element("contenu"), fond.color)
                if (etape === 1) {
                    verifier(Qt.colorEqual(fond.color, PetalePanneaux.papier), "fond opaque du thème")
                    if (Couleurs.themeActif === "penombre")
                        verifier(Qt.colorEqual(fond.color, "#2a1917") && Qt.colorEqual(carte.color, "#37211e")
                                 && !PetalePanneaux.angulaire, "surfaces sépia, hors des thèmes angulaires")
                    verifier(element("titre").font.family === PetalePanneaux.titre && element("pied").font.family === PetalePanneaux.corps,
                             "typographie du thème")
                    verifier(Qt.colorEqual(carte.color, PetalePanneaux.sauge) && element("rangee-actif") !== null,
                             "connexions actives sur une surface dédiée")
                    champ.forceActiveFocus()
                    verifier(Qt.colorEqual(champ.parent.border.color, PetalePanneaux.accent), "focus de recherche visible")
                    verifierContraste(champ.selectedTextColor, champ.selectionColor, "sélection dans la recherche")
                    champ.text = "introuvable"
                } else if (etape === 2) {
                    verifier(element("vide").visible, "état vide de la recherche")
                    champ.text = ""
                    t.mouseClick(element("filtre-nord"))
                } else if (etape === 3) {
                    verifier(element("carte-fournisseur").visible && element("filtre-nord").choisi && !element("filtre-tous").choisi,
                             "la pastille choisie affiche la carte du fournisseur")
                    verifier(Qt.colorEqual(element("filtre-nord").border.color, PetalePanneaux.accent), "sélection du filtre lisible")
                    t.mouseClick(element("installer-voir"))
                } else if (etape === 4) {
                    verifier(element("installer-etapes").visible, "guide développé")
                    t.mouseClick(element("filtre-tous"))
                    t.mouseClick(element("ks-pastille"))
                } else if (etape === 5) {
                    verifier(element("protections").visible, "protections dépliées")
                    t.mouseClick(element("ks-bascule"))
                } else if (etape === 6) {
                    verifier(element("ks-confirmation").visible
                             && Qt.colorEqual(element("ks-confirmer").border.color, PetalePanneaux.danger),
                             "confirmation visible et destructive")
                    Reglages.valeurs = ({ STYLE: "theme-personnel", FENETRES_FLOU: "non" })
                } else {
                    verifier(Math.abs(fond.color.a - 0.92) < 0.01 && Math.abs(carte.color.a - 0.85) < 0.01
                             && Qt.colorEqual(element("titre").color, Couleurs.texte)
                             && element("titre").font.family === Couleurs.police, "hors thème : verre et palette d'origine")
                    console.log("FINI"); Qt.exit(0); return
                }
                etape++; ticks = 0
            } }
        ''', reglages={"STYLE": theme}, etats={0: etat}, nmcli=NMCLI_MUET)

    def test_fournisseurs_pas_prets_cartes_d_etat_sans_faux_bouton(self):
        etat = dict(disponible=True, connexions=[], actives=[], mullvad=False)
        self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 6) return
                    var corps = fen.contentItem
                    var f = VpnEtat.fournisseurs
                    verifier(f.length === 3 && f[0].etat === "absent" && f[0].bientot && f[1].bientot && f[2].id === "mullvad" && f[2].etat === "absent", "modèle : " + JSON.stringify(f))
                    t.mouseClick(trouver(corps, "nc-vpn-filtre-proton")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 2) return
                    var corps2 = fen.contentItem
                    var carte = trouver(corps2, "nc-vpn-carte-fournisseur")
                    verifier(carte.visible, "carte d'état Proton")
                    var tx = textes(carte).join("|")
                    verifier(tx.indexOf("Proton VPN · bientôt") >= 0 && tx.indexOf("arrive bientôt") >= 0, "bientôt : " + tx)
                    verifier(tous(corps2, "nc-vpn-rangee-bouton").length === 0 && tous(corps2, "nc-vpn-pays").length === 0, "aucun bouton Connecter")
                    t.mouseClick(trouver(corps2, "nc-vpn-filtre-nord")); etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 2) return
                    verifier(textes(trouver(fen.contentItem, "nc-vpn-carte-fournisseur")).join("|").indexOf("NordVPN · bientôt") >= 0, "Nord bientôt")
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-mullvad")); etape++; ticks = 0; return }
                if (etape === 4) { if (ticks < 2) return
                    var tm = textes(trouver(fen.contentItem, "nc-vpn-carte-fournisseur")).join("|")
                    verifier(tm.indexOf("Mullvad · client absent") >= 0 && tm.indexOf("n'est pas installée") >= 0, "Mullvad absent : " + tm)
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat})

    def test_mullvad_sans_compte_carte_d_etat_et_ecoute_unique(self):
        pays = [dict(cc="FR", nom="France"), dict(cc="SE", nom="Sweden")]
        sans = dict(disponible=True, connexions=[], actives=[], mullvad=True, mullvad_pays=pays,
                    mullvad_etat=dict(installe=True, connecte=False, pays="", hote="", compte=False))
        self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 8) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-mullvad")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 2) return
                    var tm = textes(trouver(fen.contentItem, "nc-vpn-carte-fournisseur")).join("|")
                    verifier(tm.indexOf("Mullvad · installé, sans compte") >= 0 && tm.indexOf("ne lit jamais ton numéro de compte") >= 0, "sans compte : " + tm)
                    verifier(tous(fen.contentItem, "nc-vpn-pays").length === 0 && tous(fen.contentItem, "nc-vpn-rangee-bouton").length === 0, "pas de pays ni de bouton sans compte")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: sans})
        self.assertEqual(self.appels_mullvad.count("status listen"), 1, "écoute lancée une fois, panneau ouvert : " + str(self.appels_mullvad))

    def test_mullvad_pret_pays_connecter_changer_deconnecter_et_masquage(self):
        pays = [dict(cc="FR", nom="France"), dict(cc="SE", nom="Sweden")]
        pret = dict(disponible=True, connexions=[], actives=[], mullvad=True, mullvad_pays=pays,
                    mullvad_etat=dict(installe=True, connecte=False, pays="", hote="", compte=True, dynamique=True))
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 8) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-mullvad")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 3) return
                    var p = tous(fen.contentItem, "nc-vpn-pays")
                    verifier(p.length === 2, "prêt : deux pays : " + p.length)
                    verifier(textes(p[0]).join("|").indexOf("France") >= 0 && textes(p[1]).join("|").indexOf("Sweden") >= 0, "pays : " + textes(p[0]))
                    verifier(textes(p[1]).join("|").indexOf("Mullvad · WireGuard") >= 0, "fournisseur · protocole")
                    verifier(textes(p[1]).indexOf("Connecter") >= 0, "Connecter")
                    verifier(textes(fen.contentItem).indexOf("Déconnecté") >= 0, "carte déconnectée")
                    t.mouseClick(p[1]); etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 14) return
                    var p2 = tous(fen.contentItem, "nc-vpn-pays")
                    verifier(textes(p2[1]).indexOf("Connecté") >= 0 && textes(p2[0]).indexOf("Changer") >= 0, "pays actif Connecté, l'autre Changer : " + textes(p2[0]) + textes(p2[1]))
                    var tx = textes(fen.contentItem)
                    verifier(tx.indexOf("Connecté · " + String.fromCodePoint(0x1F1F8, 0x1F1EA) + " SE") >= 0, "carte : " + tx)
                    verifier(tx.join("|").indexOf("Mullvad · " + String.fromCodePoint(0x1F1F8, 0x1F1EA) + " SE") >= 0 && tx.join("|").indexOf("se-got-wg-004") >= 0, "tunnel Mullvad : " + tx)
                    t.mouseClick(p2[0]); etape++; ticks = 0; return }
                if (etape === 4) { if (ticks < 14) return
                    verifier(textes(fen.contentItem).indexOf("Connecté · " + String.fromCodePoint(0x1F1EB, 0x1F1F7) + " FR") >= 0, "changé pour la France : " + textes(fen.contentItem))
                    Partage.silence = true; etape++; ticks = 0; return }
                if (etape === 5) { if (ticks < 2) return
                    var t2 = textes(fen.contentItem).join("|")
                    verifier(t2.indexOf("fr-got-wg-004") < 0 && !t2.includes(String.fromCodePoint(0x1F1EB, 0x1F1F7) + " FR"), "relais et pays du tunnel masqués en partage : " + t2)
                    verifier(t2.indexOf("Tunnel 1") >= 0 && t2.indexOf("Changer") < 0, "tunnel anonyme, aucun pays marqué actif : " + t2)
                    Partage.silence = false; etape++; ticks = 0; return }
                if (etape === 6) { if (ticks < 3) return
                    t.mouseClick(tous(fen.contentItem, "nc-vpn-bouton").filter(b => b.visible)[0]); etape++; ticks = 0; return }       // Déconnecter Mullvad
                if (etape === 7) { if (ticks < 12) return
                    verifier(textes(fen.contentItem).indexOf("Déconnecté") >= 0, "déconnecté")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: pret})
        self.assertEqual([a for a in appels if a[0] == "mullvad" and a[1] in ("pays", "connecter", "deconnecter")],
                         [["mullvad", "pays", "se"], ["mullvad", "connecter"], ["mullvad", "pays", "fr"], ["mullvad", "connecter"], ["mullvad", "deconnecter"]],
                         "choisir le pays puis connecter ; Changer idem ; Déconnecter")
        self.assertEqual(appels.count(["mullvad", "pays-json"]), 1, "liste des pays lue une fois")

    def test_nord_proton_branches_sur_fournisseurs_json_login_connecter_et_tout_couper(self):
        fl = [dict(id="nord", nom="NordVPN", etat="pret", message="", pays=[dict(code="fr", nom="France"), dict(code="de", nom="Germany")],
                   pays_actif="fr", connecte=True, peut_login=False),
              dict(id="proton", nom="Proton VPN", etat="sans_compte", message="Pas de compte Proton connecté.", pays=[], pays_actif="",
                   connecte=False, peut_login=True)]
        etat = dict(disponible=True, connexions=[], actives=[], fournisseurs=fl)
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 8) return
                    var tx = textes(fen.contentItem)
                    verifier(tx.indexOf("Connecté · " + String.fromCodePoint(0x1F1EB, 0x1F1F7) + " FR") >= 0, "tunnel Nord : " + tx)
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-proton")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 2) return
                    var tp = textes(trouver(fen.contentItem, "nc-vpn-carte-fournisseur")).join("|")
                    verifier(tp.indexOf("Pas de compte Proton connecté.") >= 0 && tp.indexOf("bientôt") < 0, "message de nc-vpn : " + tp)
                    fen.fermer.connect(function () { fermee = true })
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-fournisseur-login")); etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 6) return
                    verifier(fermee, "le clic sur « Se connecter au compte » ferme la fenêtre (elle garde sinon tout le clavier)")
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-nord")); etape++; ticks = 0; return }
                if (etape === 4) { if (ticks < 2) return
                    var p = tous(fen.contentItem, "nc-vpn-pays")
                    verifier(p.length === 2 && textes(p[0]).indexOf("Connecté") >= 0 && textes(p[1]).indexOf("Changer") >= 0, "pays Nord : " + p.length)
                    t.mouseClick(p[1]); etape++; ticks = 0; return }
                if (etape === 5) { if (ticks < 6) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-tout")); etape++; ticks = 0; return }
                if (etape === 6) { if (ticks < 8) return; console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat})
        act = [a for a in appels if a[:1] == ["fournisseur"] or a[:1] == ["tout-deconnecter"]]
        self.assertEqual(act, [["fournisseur", "proton", "login"], ["fournisseur", "nord", "connecter", "DE"],
                               ["fournisseur", "nord", "deconnecter"]])

    def test_nord_abonnement_inactif_puis_inconnu_ni_pays_ni_bouton_de_compte(self):
        # (le cas « inconnu » : même carte, probleme changé sur place) ; peut_login vrai exprès : même s'il arrivait, aucun bouton « Se connecter au compte » pour un abonnement inactif
        def nord(probleme):
            return dict(disponible=True, connexions=[], actives=[], fournisseurs=[
                dict(id="nord", nom="NordVPN", etat="sans_compte", message="(message de nc-vpn)", pays_actif="", connecte=False,
                     peut_login=True, probleme=probleme)])
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 8) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-nord")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 2) return
                    var carte = trouver(fen.contentItem, "nc-vpn-carte-fournisseur")
                    var tx = textes(carte).join("|")
                    verifier(tx.indexOf("NordVPN · abonnement inactif") >= 0 && tx.indexOf("abonnement VPN est inactif ou expiré") >= 0, "inactif : " + tx)
                    verifier(tx.indexOf("sans compte") < 0, "jamais « sans compte » pour un abonnement : " + tx)
                    verifier(!trouver(carte, "nc-vpn-fournisseur-login").visible, "pas de bouton de connexion au compte")
                    verifier(tous(fen.contentItem, "nc-vpn-pays").length === 0 && tous(fen.contentItem, "nc-vpn-rangee-bouton").length === 0, "ni pays ni Connecter")
                    verifier(trouver(fen.contentItem, "nc-vpn-un-indicateur").visible, "« Un seul indicateur » proposé (réglages par défaut)")
                    var m = {}; for (var c in carte.modele) m[c] = carte.modele[c]
                    m.probleme = "abonnement_inconnu"; carte.modele = m; etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 2) return
                    var tu = textes(trouver(fen.contentItem, "nc-vpn-carte-fournisseur")).join("|")
                    verifier(tu.indexOf("NordVPN · abonnement à vérifier") >= 0 && tu.indexOf("n'a pas pu être confirmé") >= 0, "inconnu : " + tu)
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: nord("abonnement_inactif")})
        self.assertEqual([a for a in appels if a[:1] == ["fournisseur"]], [], "aucune action lancée")

    def test_proton_pilote_appli_bouton_ouvrir_et_absent(self):
        fl = [dict(id="proton", nom="Proton VPN", etat="pilote_appli", message="Proton VPN se pilote dans son application.", pays_actif="",
                   connecte=False, peut_login=True),
              dict(id="nord", nom="NordVPN", etat="absent", message="", pays_actif="", connecte=False, peut_login=False)]
        etat = dict(disponible=True, connexions=[], actives=[], fournisseurs=fl)
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 8) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-proton")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 2) return
                    var tp = textes(trouver(fen.contentItem, "nc-vpn-carte-fournisseur")).join("|")
                    verifier(tp.indexOf("se pilote dans son application") >= 0 && tp.indexOf("sans compte") < 0, "carte pilote_appli : " + tp)
                    var lg = trouver(fen.contentItem, "nc-vpn-fournisseur-login")
                    verifier(lg === null || !lg.visible, "pas de faux bouton de compte")
                    var b = trouver(fen.contentItem, "nc-vpn-fournisseur-ouvrir")
                    verifier(b !== null && b.visible && textes(b).join("").indexOf("Ouvrir Proton VPN") >= 0, "bouton Ouvrir Proton VPN")
                    fen.fermer.connect(function () { fermee = true })
                    t.mouseClick(b); etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 6) return
                    verifier(fermee, "« Ouvrir Proton VPN » ferme aussi la fenêtre")
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-nord")); etape++; ticks = 0; return }
                if (etape === 4) { if (ticks < 2) return
                    var tn = textes(trouver(fen.contentItem, "nc-vpn-carte-fournisseur")).join("|")
                    verifier(tn.indexOf("client absent") >= 0, "Nord absent : " + tn)
                    var o = trouver(fen.contentItem, "nc-vpn-fournisseur-ouvrir")
                    verifier(o === null || !o.visible, "pas de bouton Ouvrir pour un client absent")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat})
        act = [a for a in appels if a[:1] == ["fournisseur"]]
        self.assertEqual(act, [["fournisseur", "proton", "login"]])

    def test_installer_un_client_absent_bouton_etapes_et_lien(self):
        # Client absent + plan « auto » : « Installer » et la phrase (terminal, sudo) ; le clic ferme la fenêtre et lance installer-client.
        # Client absent + plan « guide » : « Voir comment installer » déplie les étapes, « Ouvrir la page officielle » lance xdg-open.
        # Absent sans plan : aucun de ces boutons.
        fl = [dict(id="proton", nom="Proton VPN", etat="absent", message="", pays_actif="", connecte=False, peut_login=False,
                   installation=dict(mode="auto", lien="https://protonvpn.com/support/linux-vpn-arch", etapes=[])),
              dict(id="nord", nom="NordVPN", etat="absent", message="", pays_actif="", connecte=False, peut_login=False,
                   installation=dict(mode="guide", lien="https://support.nordvpn.com/hc/en-us/articles/1-x", etapes=["Premiere etape.", "Deuxieme etape."]))]
        etat = dict(disponible=True, connexions=[], actives=[], fournisseurs=fl)
        _, appels, _ = self.lancer('''
            function vu(n) { var o = trouver(fen.contentItem, n); return o !== null && o.visible }
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 8) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-proton")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 2) return
                    verifier(vu("nc-vpn-installer-bouton") && !vu("nc-vpn-installer-voir"), "Proton : Installer, pas Voir comment")
                    var ph = textes(trouver(fen.contentItem, "nc-vpn-installer-phrase")).join("")
                    verifier(ph.indexOf("sudo") >= 0 && ph.indexOf("terminal") >= 0, "la phrase : " + ph)
                    fen.fermer.connect(function () { fermee = true })
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-installer-bouton")); etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 6) return
                    verifier(fermee, "« Installer » ferme la fenêtre (le terminal prend le clavier)")
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-nord")); etape++; ticks = 0; return }
                if (etape === 4) { if (ticks < 2) return
                    verifier(!vu("nc-vpn-installer-bouton") && vu("nc-vpn-installer-voir"), "Nord : Voir comment installer, pas Installer")
                    verifier(!vu("nc-vpn-installer-etapes") && !vu("nc-vpn-installer-page"), "étapes repliées au départ")
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-installer-voir")); etape++; ticks = 0; return }
                if (etape === 5) { if (ticks < 2) return
                    verifier(vu("nc-vpn-installer-etapes") && vu("nc-vpn-installer-page"), "étapes dépliées")
                    var tx = textes(trouver(fen.contentItem, "nc-vpn-installer-etapes")).join("|")
                    verifier(tx.indexOf("1. Premiere etape.") >= 0 && tx.indexOf("2. Deuxieme etape.") >= 0, "étapes : " + tx)
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-installer-page")); etape++; ticks = 0; return }
                if (etape === 6) { if (ticks < 6) return; console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat})
        self.assertEqual([a for a in appels if a[:1] == ["installer-client"]], [["installer-client", "proton"]])
        self.assertEqual([a for a in appels if a[:1] == ["xdg-open"]], [["xdg-open", "https://support.nordvpn.com/hc/en-us/articles/1-x"]])

    def test_pas_de_bouton_d_installation_si_pas_absent_sans_plan_ou_lien_refuse(self):
        fl = [dict(id="proton", nom="Proton VPN", etat="sans_compte", message="Pas de compte.", pays_actif="", connecte=False, peut_login=True,
                   installation=dict(mode="auto", lien="https://protonvpn.com/x", etapes=[])),                 # pas absent : ignoré
              dict(id="nord", nom="NordVPN", etat="absent", message="", pays_actif="", connecte=False, peut_login=False,
                   installation=dict(mode="auto", lien="https://evil.example/x", etapes=[]))]                  # lien hors liste blanche : ignoré
        etat = dict(disponible=True, connexions=[], actives=[], fournisseurs=fl)
        _, appels, _ = self.lancer('''
            function vu(n) { var o = trouver(fen.contentItem, n); return o !== null && o.visible }
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 8) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-proton")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 2) return
                    verifier(!vu("nc-vpn-installer-bouton") && !vu("nc-vpn-installer-voir"), "Proton installé : aucun bouton d'installation")
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-nord")); etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 2) return
                    verifier(!vu("nc-vpn-installer-bouton") && !vu("nc-vpn-installer-voir"), "lien non officiel : aucun bouton")
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-mullvad")); etape++; ticks = 0; return }
                if (etape === 4) { if (ticks < 2) return
                    verifier(!vu("nc-vpn-installer-bouton") && !vu("nc-vpn-installer-voir"), "Mullvad absent sans plan : aucun bouton")
                    verifier(textes(trouver(fen.contentItem, "nc-vpn-carte-fournisseur")).join("|").indexOf("client absent") >= 0, "le message reste")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat})
        self.assertEqual([a for a in appels if a[:1] in (["installer-client"], ["xdg-open"])], [])

    def test_proton_cli_pret_liste_changer_et_tout_deconnecter_sans_doublon(self):
        # Proton prêt (CLI officielle) comme Mullvad : Connecté / Changer par pays ; son tunnel NetworkManager n'est pas doublé ;
        # « Tout déconnecter » ajoute `protonvpn disconnect` (fournisseur proton deconnecter)
        fl = [dict(id="proton", nom="Proton VPN", etat="pret", message="Compte Proton VPN connecté.",
                   pays=[dict(code="fr", nom="France"), dict(code="de", nom="Allemagne")], pays_actif="fr", connecte=True, peut_login=False,
                   probleme="", pilotage="direct")]
        c = [LIGNE_J(U2, "ProtonVPN FR#12", "vpn", True, "proton0")]
        c[0].update(fournisseur="Proton VPN", pays="FR")
        etat = dict(disponible=True, connexions=c, actives=c, fournisseurs=fl)
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 8) return
                    verifier(VpnEtat.tunnels.length === 1, "un seul tunnel Proton (pas de doublon) : " + VpnEtat.tunnels.length)
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-proton")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 2) return
                    var p = tous(fen.contentItem, "nc-vpn-pays")
                    verifier(p.length === 2 && textes(p[0]).indexOf("Connecté") >= 0 && textes(p[1]).indexOf("Changer") >= 0, "pays Proton : " + p.length)
                    t.mouseClick(p[1]); etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 6) return
                    var ligne = trouver(fen.contentItem, "nc-vpn-actif")
                    verifier(ligne !== null, "la ligne du tunnel ProtonVPN")
                    t.mouseClick(trouver(ligne, "nc-vpn-bouton")); etape++; ticks = 0; return }
                if (etape === 4) { if (ticks < 6) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-tout")); etape++; ticks = 0; return }
                if (etape === 5) { if (ticks < 12) return; console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat})
        act = [a for a in appels if a[:1] in (["fournisseur"], ["tout-deconnecter"], ["deconnecter"])]
        self.assertEqual(act, [["fournisseur", "proton", "connecter", "DE"], ["fournisseur", "proton", "deconnecter"],
                               ["fournisseur", "proton", "deconnecter"], ["tout-deconnecter"]],
                         "Déconnecter (ligne ProtonVPN) puis Tout déconnecter : la CLI Proton d'abord, nmcli ensuite, jamais nmcli seul")

    def test_proton_verification_explicite_une_fois_et_relire_pendant_une_action_ne_lance_rien(self):
        fl = [dict(id="proton", nom="Proton VPN", etat="pret", message="", pays=[dict(code="fr", nom="France")], pays_actif="", connecte=False,
                   peut_login=False, probleme="", pilotage="direct"),
              dict(id="nord", nom="NordVPN", etat="absent", message="", pays_actif="", connecte=False, peut_login=False)]
        etat = dict(disponible=True, connexions=[], actives=[], fournisseurs=fl, lent=True)
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 8) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-proton")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 4) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-nord")); etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 2) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-proton")); etape++; ticks = 0; return }
                if (etape === 4) { if (ticks < 4 || VpnEtat.externeEnLecture()) return
                    VpnEtat.lancer(["fournisseur", "proton", "deconnecter"], "ext:proton")
                    VpnEtat.relire()
                    etape++; ticks = 0; return }
                if (etape === 5) { if (ticks < 8) return; console.log("FINI"); Qt.exit(0) }      // fini AVANT la fin de l'action (2 s)
            } }
        ''', etats={0: etat})
        self.assertEqual(appels.count(["fournisseurs-json", "--verifier-proton"]), 1, "une seule vérification par ouverture")
        self.assertGreaterEqual(appels.count(["fournisseurs-json"]), 1)
        i = appels.index(["fournisseur", "proton", "deconnecter"])
        self.assertNotIn(["fournisseurs-json"], appels[i + 1:], "relire() pendant une action ne lance pas de lecture externe")
        self.assertEqual([a for a in appels if a[:1] == ["fournisseurs-json"] and a not in (["fournisseurs-json"], ["fournisseurs-json", "--verifier-proton"])], [])

    def test_proton_liste_des_pays_en_delai_message_et_reessayer(self):
        fl = [dict(id="proton", nom="Proton VPN", etat="pret", message="", pays=[], pays_actif="", connecte=False, peut_login=False, probleme="",
                   pilotage="direct", pays_probleme="delai")]
        etat = dict(disponible=True, connexions=[], actives=[], fournisseurs=fl)
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 8) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-proton")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 5) return
                    var tx = textes(trouver(fen.contentItem, "nc-vpn-liste-zone")).join("|")
                    verifier(tx.indexOf("Liste des pays indisponible (délai dépassé)") >= 0, "message : " + tx)
                    var b = trouver(fen.contentItem, "nc-vpn-reessayer")
                    verifier(b !== null && b.visible && textes(b).join("").indexOf("Réessayer") >= 0, "bouton Réessayer")
                    t.mouseClick(b); etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 6) return; console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat})
        self.assertEqual(appels.count(["fournisseurs-json", "--verifier-proton"]), 2, "ouverture de l'onglet puis Réessayer")

    def test_proton_application_ouverte_message_de_nc_vpn_et_tout_deconnecter_sans_ouvrir_l_appli(self):
        fl = [dict(id="proton", nom="Proton VPN", etat="pilote_appli", pays_actif="fr", connecte=True, peut_login=True,
                   message="Ferme l'application Proton VPN pour piloter depuis l'île : la CLI et l'application ne tournent pas ensemble.",
                   probleme="appli_ouverte", pilotage="appli")]
        c = [LIGNE_J(U2, "ProtonVPN FR#12", "vpn", True, "proton0")]
        c[0].update(fournisseur="Proton VPN", pays="FR")
        etat = dict(disponible=True, connexions=c, actives=c, fournisseurs=fl)
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 8) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-filtre-proton")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 2) return
                    var tp = textes(trouver(fen.contentItem, "nc-vpn-carte-fournisseur")).join("|")
                    verifier(tp.indexOf("Proton VPN · application ouverte") >= 0 && tp.indexOf("Ferme l'application Proton VPN pour piloter") >= 0, "carte : " + tp)
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-tout")); etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 8) return; console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat})
        self.assertEqual([a for a in appels if a[:1] == ["fournisseur"]], [], "l'application n'est pas ouverte par Tout déconnecter")
        self.assertIn(["tout-deconnecter"], appels)

    def test_carte_principale_tout_deconnecter_dans_le_titre_et_lignes_pleine_largeur(self):
        self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 8) return
                    var tout = trouver(fen.contentItem, "nc-vpn-tout"), titre = trouver(fen.contentItem, "nc-vpn-titre-etat")
                    var actifs = trouver(fen.contentItem, "nc-vpn-actifs"), ligne = tous(fen.contentItem, "nc-vpn-actif")[0]
                    var p = tout.mapToItem(actifs, 0, 0), q = titre.mapToItem(actifs, 0, 0)
                    verifier(p.y < 0 && Math.abs((p.y + tout.height / 2) - (q.y + titre.height / 2)) < 12, "Tout déconnecter dans la ligne du titre : " + p.y + " / " + q.y)
                    verifier(p.x > q.x + titre.width, "Tout déconnecter à droite du titre")
                    verifier(Math.abs(ligne.width - actifs.width) < 1 && Math.abs(p.x + tout.width - actifs.width) < 2, "lignes de tunnel sur toute la largeur : " + ligne.width + " / " + actifs.width)
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat_deux_tunnels()})

    def test_deux_tunnels_nm_et_mullvad_tout_deconnecter_arguments_exacts(self):
        c = [LIGNE_J(U2, "Labo", "wireguard", True, "wg-labo")]
        etat = dict(disponible=True, connexions=c, actives=c, mullvad=True, mullvad_pays=[],
                    mullvad_etat=dict(installe=True, connecte=True, pays="SE", hote="se-got-wg-004", compte=True))
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 8) return
                    verifier(tous(fen.contentItem, "nc-vpn-actif").length === 2, "un profil de labo ET Mullvad en même temps")
                    verifier(textes(fen.contentItem).indexOf("Connecté · " + String.fromCodePoint(0x1F1F8, 0x1F1EA) + " SE · 2 tunnels") >= 0, "titre : " + textes(fen.contentItem))
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-tout")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 15) return
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat})
        self.assertEqual([a for a in appels if a[0] in ("tout-deconnecter", "deconnecter") or a[:2] == ["mullvad", "deconnecter"]],
                         [["tout-deconnecter"], ["mullvad", "deconnecter"]])

    def test_debits_indisponibles_sans_sys_puis_calcules_sur_une_seconde(self):
        c = [LIGNE_J(U2, "Labo", "wireguard", True, "wg-labo")]
        etat = dict(disponible=True, connexions=c, actives=c)
        self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (ticks < 45) return
                    var tx = textes(fen.contentItem)
                    verifier(tx.indexOf("Durée de connexion") >= 0 && tx.indexOf("Débit ↓") >= 0 && tx.indexOf("Débit ↑") >= 0, "mesures : " + tx)
                    verifier(tx.filter(x => x === "indisponible").length >= 3, "durée et deux débits indisponibles sans /sys ni horodatage : " + tx)
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat}, sysfs={})
        self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (ticks < 50) return
                    var tx = textes(fen.contentItem)
                    var d = tous(fen.contentItem, "nc-vpn-debit-bas")[0]
                    verifier(tx.some(x => /^[0-9]+([,.][0-9])? (Ko|Mo)\\/s$/.test(x)), "débits chiffrés (~1 Mo/s ↓, ~200 Ko/s ↑) : " + tx)
                    verifier(tx.some(x => /^2 min [0-9]{2} s$|^3 min [0-9]{2} s$/.test(x)), "durée de connexion (~2 min 10 s) : " + tx)
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: dict(etat, connexions=[dict(c[0], depuis=int(time.time()) - 125)], actives=[dict(c[0], depuis=int(time.time()) - 125)])}, sysfs={"wg-labo": (1000, 500)}, croissance=True)

    def test_debits_seulement_fenetre_ouverte_et_ecran_allume(self):
        c = [LIGNE_J(U2, "Labo", "wireguard", True, "wg-labo")]
        etat = dict(disponible=True, connexions=c, actives=c)
        self.lancer('''
            property int memo: 0
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (ticks < 15) return
                    var deb = trouver(fen.contentItem, "nc-vpn-debit")
                    verifier(deb.actif && deb.tics >= 1, "fenêtre ouverte et écran allumé : relevés en cours : " + deb.tics)
                    Etat.ecranVu = false; etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 3) return
                    var d2 = trouver(fen.contentItem, "nc-vpn-debit")
                    verifier(!d2.actif && d2.bas === -1 && d2.haut === -1, "écran éteint : arrêtés et remis à zéro")
                    memo = d2.tics; etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 25) return
                    verifier(trouver(fen.contentItem, "nc-vpn-debit").tics === memo, "écran éteint : aucun relevé en 2,5 s")
                    Etat.ecranVu = true; etape++; ticks = 0; return }
                if (etape === 4) { if (ticks < 15) return
                    verifier(trouver(fen.contentItem, "nc-vpn-debit").tics > memo, "écran rallumé : reprise")
                    fen.destroy(); etape++; ticks = 0; return }
                if (etape === 5) { if (ticks < 3) return
                    verifier(!VpnEtat.panneauOuvert, "fenêtre fermée : plus de panneau ouvert")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat}, sysfs={"wg-labo": (1000, 500)})

    def test_kill_switch_limites_confirmation_activation_coupure_et_partage(self):
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 6) return
                    if (!ksOuvert) { ksOuvert = true; t.mouseClick(trouver(fen.contentItem, "nc-vpn-ks-pastille")); ticks = 4; return }
                    var corps = fen.contentItem
                    verifier(trouver(corps, "nc-vpn-protections").visible, "section Protections")
                    var tx = textes(corps).join("|")
                    verifier(tx.indexOf("Bloquer tout hors du VPN") >= 0, "interrupteur : " + tx)
                    verifier(tx.indexOf("Limite un") >= 0 && tx.indexOf("Limite deux") >= 0, "limites montrées avant d'activer : " + tx)
                    verifier(!trouver(corps, "nc-vpn-ks-confirmation").visible, "pas de confirmation au départ")
                    t.mouseClick(trouver(corps, "nc-vpn-ks-bascule")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 2) return
                    var corps2 = fen.contentItem
                    verifier(trouver(corps2, "nc-vpn-ks-confirmation").visible, "confirmation demandée")
                    t.mouseClick(trouver(corps2, "nc-vpn-ks-annuler")); etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 2) return
                    var corps3 = fen.contentItem
                    verifier(!trouver(corps3, "nc-vpn-ks-confirmation").visible, "annulé : rien de caché")
                    t.mouseClick(trouver(corps3, "nc-vpn-ks-bascule")); etape++; ticks = 0; return }
                if (etape === 4) { if (ticks < 2) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-ks-confirmer")); etape++; ticks = 0; return }
                if (etape === 5) { if (ticks < 10) return
                    verifier(VpnEtat.ksActif === true, "actif relu après l'action")
                    verifier(textes(fen.contentItem).join("|").indexOf("Actif") >= 0, "état actif affiché")
                    verifier(textes(fen.contentItem).indexOf("Kill switch · actif") >= 0, "pastille active : " + textes(fen.contentItem))
                    Partage.silence = true; etape++; ticks = 0; return }
                if (etape === 6) { if (ticks < 2) return
                    verifier(!trouver(fen.contentItem, "nc-vpn-protections").visible, "rien pendant un partage d'écran")
                    VpnEtat.killswitchActiver(); VpnEtat.killswitchDesactiver()           // ignorés en partage
                    Partage.silence = false; etape++; ticks = 0; return }
                if (etape === 7) { if (ticks < 6) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-ks-bascule")); etape++; ticks = 0; return }       // coupure en un clic
                if (etape === 8) { if (ticks < 10) return
                    verifier(VpnEtat.ksActif === false, "coupé")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''')
        ks = [a for a in appels if a[:1] == ["killswitch"]]
        self.assertEqual([a[1] for a in ks if a[1] != "etat-json"], ["activer", "desactiver"])      # une activation après confirmation, une coupure
        self.assertNotIn(["killswitch", "activer"], appels[:appels.index(["killswitch", "activer"])])

    def test_kill_switch_refuse_ou_coupe_dans_les_reglages(self):
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 6) return
                    if (!ksOuvert) { ksOuvert = true; t.mouseClick(trouver(fen.contentItem, "nc-vpn-ks-pastille")); ticks = 4; return }
                    var corps = fen.contentItem
                    var tx = textes(corps).join("|")
                    verifier(tx.indexOf("Refusé : Aucun tunnel monté") >= 0, "refus et raison : " + tx)
                    t.mouseClick(trouver(corps, "nc-vpn-ks-bascule")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 3) return
                    verifier(!trouver(fen.contentItem, "nc-vpn-ks-confirmation").visible, "refusé : pas de confirmation")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', ks=dict(installe=True, voulu=True, actif=False, refus="Aucun tunnel monté", limites=["L"]))
        self.assertFalse([a for a in appels if a[:2] in (["killswitch", "activer"], ["killswitch", "desactiver"])])

    def test_kill_switch_pas_installe_pas_de_couper_et_bouton_installer(self):
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 6) return
                    if (!ksOuvert) { ksOuvert = true; t.mouseClick(trouver(fen.contentItem, "nc-vpn-ks-pastille")); ticks = 4; return }
                    var corps = fen.contentItem
                    var tx = textes(corps).join("|")
                    verifier(tx.indexOf("Pas installé : l'assistant se pose avec ton accord") >= 0, "pas installé affiché : " + tx)
                    verifier(tx.indexOf("Kill switch · pas installé") >= 0, "pastille : " + tx)
                    verifier(tx.indexOf("Inconnu") < 0 && tx.indexOf("Couper") < 0, "ni inconnu ni Couper : " + tx)
                    verifier(!trouver(corps, "nc-vpn-ks-bascule").visible, "pas de bouton Couper ni Activer")
                    var b = trouver(corps, "nc-vpn-ks-installer")
                    verifier(b.visible && tx.indexOf("Installer l'assistant") >= 0, "bouton Installer l'assistant : " + tx)
                    t.mouseClick(b); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 10) return
                    var corps2 = fen.contentItem
                    verifier(VpnEtat.ksInstalle === true, "état relu après la fenêtre")
                    verifier(!trouver(corps2, "nc-vpn-ks-installer").visible, "plus de bouton Installer")
                    verifier(trouver(corps2, "nc-vpn-ks-bascule").visible, "l'interrupteur revient")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', ks=dict(installe=False, voulu=True, actif=None, refus="Pas installé", limites=["L"]))
        self.assertEqual([a for a in appels if a[:1] == ["nc-assistant-install"]], [["nc-assistant-install", "killswitch"]])
        i = appels.index(["nc-assistant-install", "killswitch"])
        self.assertIn(["killswitch", "etat-json"], appels[i + 1:], "relecture après la fin de la fenêtre")
        self.assertFalse([a for a in appels if a[:2] in (["killswitch", "activer"], ["killswitch", "desactiver"])])

    def test_kill_switch_etat_inconnu_propose_de_couper(self):
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var k = Qt.createComponent("Vpn.qml"); fen = k.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu || ticks < 6) return
                    if (!ksOuvert) { ksOuvert = true; t.mouseClick(trouver(fen.contentItem, "nc-vpn-ks-pastille")); ticks = 4; return }
                    var corps = fen.contentItem
                    var tx = textes(corps).join("|")
                    verifier(VpnEtat.ksActif === null, "état inconnu")
                    verifier(tx.indexOf("Kill switch · inconnu") >= 0, "pastille : " + tx)
                    verifier(tx.indexOf("Inconnu") >= 0, "affiché inconnu : " + tx)
                    verifier(tx.indexOf("Couper le kill switch") >= 0, "Couper proposé : " + tx)
                    t.mouseClick(trouver(corps, "nc-vpn-ks-bascule")); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 6) return
                    verifier(!trouver(fen.contentItem, "nc-vpn-ks-confirmation").visible, "couper : pas de confirmation")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', ks=dict(installe=True, voulu=True, actif=None, refus="", limites=["L"]))
        self.assertIn(["killswitch", "desactiver"], appels)
        self.assertNotIn(["killswitch", "activer"], appels)

    def test_kill_switch_sources(self):
        src = (QML / "VpnProtections.qml").read_text()
        self.assertIn("!VpnEtat.masque", src)
        self.assertNotRegex(src, r"(?m)^\s*component ")
        self.assertIn("killswitchDesactiver()", src)
        etat = (QML / "VpnEtat.qml").read_text()
        self.assertIn('"nc-vpn", "killswitch", "etat-json"]', etat)
        self.assertIn("panneauOuvert && disponible && !masque", etat)
        self.assertIn("v.ksActif = null", etat)                       # JSON illisible : état inconnu

    def test_mullvad_sans_panneau_ni_tunnel_aucune_ecoute(self):
        etat = dict(disponible=True, connexions=[], actives=[], mullvad=True)
        self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var d = VpnEtat.disponible; etape++; ticks = 0; return }
                if (etape === 1) { if (ticks < 10) return
                    verifier(VpnEtat.mullvadInstalle, "installé")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat})
        self.assertEqual(self.appels_mullvad, [], "ni panneau ouvert ni tunnel : pas de mullvad status listen")

    def demandes_pendant_une_lecture(self, n):
        """La 1re lecture dure 2,5 s et ne dit rien (NetworkManager indisponible) ; n demandes arrivent pendant ce temps, puis l'état change.
        Sans relecture de rattrapage, l'île ne verrait jamais le nouvel état. Une lecture de rattrapage, puis celle du départ du moniteur."""
        un = etat_deux_tunnels()
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var d = VpnEtat.disponible; etape++; ticks = 0; return }
                if (etape === 1) {
                    if (ticks === 3) verifier(VpnEtat.lecturesEnCours > 0 && !VpnEtat.lu, "la première lecture est en cours")
                    if (ticks >= 3 && ticks < 3 + @N@) VpnEtat.relire()
                    if (ticks > 3 + @N@ && VpnEtat.indNombre === 2) { etape++; ticks = 0 }
                    return }
                if (etape === 2) { if (ticks < 20) return
                    verifier(VpnEtat.indNombre === 2 && VpnEtat.indicateur, "le nouvel état est resté")
                    console.log("FINI"); Qt.exit(0) }
            } }
        '''.replace("@N@", str(n)), etats={0: {"disponible": False}, 1: un, 2: un}, delais={0: 2.5}, nmcli=NMCLI_MUET)
        self.assertEqual([a for a in appels if a == ["indicateur", "--json"]], [["indicateur", "--json"]] * 3,
                         "départ, une seule relecture de rattrapage, départ du moniteur, puis plus rien pendant 2 s")

    def test_demande_pendant_une_lecture_retardee_n_est_pas_perdue(self):
        self.demandes_pendant_une_lecture(1)

    def test_plusieurs_demandes_pendant_une_lecture_une_seule_relecture(self):
        self.demandes_pendant_une_lecture(3)

    def test_moniteur_muet_un_releve_part_quand_meme_apres_son_depart(self):
        _, appels, nmcli = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var d = VpnEtat.disponible; etape++; ticks = 0; return }
                if (etape === 1) { if (!VpnEtat.veille) return; etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 25) return
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', nmcli=NMCLI_MUET)
        self.assertEqual(nmcli, ["monitor"])
        self.assertEqual([a for a in appels if a == ["indicateur", "--json"]], [["indicateur", "--json"]] * 2,
                         "le relevé du départ, un seul relevé après le départ du moniteur (sans événement), aucun ensuite")

    def test_networkmanager_absent_rien_ne_tourne(self):
        _, appels, nmcli = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var d = VpnEtat.disponible; etape++; ticks = 0; return }
                if (etape === 1) { if (ticks < 8) return
                    verifier(VpnEtat.lu && !VpnEtat.disponible && !VpnEtat.indicateur && !VpnEtat.veille, "indisponible")
                    var c = Qt.createComponent("Vpn.qml"); fen = c.createObject(racine); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 8) return
                    verifier(trouver(fen.contentItem, "nc-vpn-indisponible").visible, "message d'indisponibilité")
                    verifier(!trouver(fen.contentItem, "nc-vpn-tout").visible && !trouver(fen.contentItem, "nc-vpn-importer").visible, "rien à piloter")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: {"disponible": False}})
        self.assertEqual(nmcli, [], "nmcli monitor n'est jamais lancé sans NetworkManager")
        self.assertFalse([a for a in appels if a[0] not in ("etat-json", "indicateur", "fournisseurs-json")])

    def test_ecran_eteint_rien_ne_tourne_puis_reprise_au_reveil(self):
        _, appels, nmcli = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { Etat.ecranVu = false; var d = VpnEtat.disponible; etape++; ticks = 0; return }
                if (etape === 1) { if (ticks < 10) return
                    verifier(!VpnEtat.lu && !VpnEtat.veille, "écran éteint : aucune lecture")
                    Etat.ecranVu = true; etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 8) return
                    verifier(VpnEtat.lu && VpnEtat.veille, "écran rallumé : lecture et veille")
                    Etat.ecranVu = false; etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 3) return
                    verifier(!VpnEtat.veille, "écran éteint : la veille s'arrête")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''')
        self.assertEqual(appels, [["indicateur", "--json"]] * 2, "un relevé léger au réveil, un après le départ du moniteur, sans panneau")

    def test_fermeture_native_desactive_le_lazyloader_et_l_ile_reste_vivante(self):
        """Super + Q ferme la vraie fenêtre : Vpn émet fermer (onClosed / fenêtre plus visible), shell.qml remet vpnOuvert à faux, le
        LazyLoader se désactive et le processus continue (il arrive au bout du test)."""
        self.lancer('''
            property bool ouvert: false
            LazyLoader { id: chargeur; active: racine.ouvert; Vpn { onFermer: racine.ouvert = false } }
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { racine.ouvert = true; etape++; ticks = 0; return }
                if (etape === 1) { if (!chargeur.item) return
                    verifier(chargeur.item.title === "VPN", "titre VPN : " + chargeur.item.title)
                    verifier(VpnEtat.panneauOuvert, "panneau ouvert côté état")
                    chargeur.item.visible = false; etape++; ticks = 0; return }       // la fermeture native
                if (etape === 2) { if (ticks < 3) return
                    verifier(!racine.ouvert && !chargeur.active, "LazyLoader inactif après la fermeture native")
                    verifier(chargeur.item === null, "fenêtre détruite")
                    verifier(!VpnEtat.panneauOuvert, "panneau fermé côté état")
                    racine.ouvert = true; etape++; ticks = 0; return }                  // elle se rouvre sans problème
                if (etape === 3) { if (!chargeur.item) return
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''')

    def test_contenu_defile_quand_la_fenetre_est_basse(self):
        self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var c = Qt.createComponent("Vpn.qml"); fen = c.createObject(racine); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu) return
                    fen.height = 220; etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 3) return
                    var d = trouver(fen.contentItem, "nc-vpn-defile")
                    verifier(d !== null && d.clip, "zone qui défile")
                    verifier(d.contentHeight > d.height + 100, "le contenu dépasse la zone : " + d.contentHeight + " / " + d.height)
                    d.contentY = 150
                    verifier(d.contentY > 100, "on peut faire défiler : " + d.contentY)
                    verifier(trouver(d.contentItem, "nc-vpn-contenu") !== null, "tout le contenu est dans la zone qui défile")
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''')

    def test_fichier_d_etat_de_la_barre_sur_changement_seulement_0600_atomique_et_masque_en_partage(self):
        c = [LIGNE_J(U2, "ProtonVPN FR#12", "vpn", True, "proton0")]
        c[0].update(fournisseur="Proton VPN", pays="FR")
        etat = dict(disponible=True, connexions=c, actives=c)
        self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { if (!VpnEtat.lu) return; etape++; ticks = 0; return }
                if (etape === 1) { if (ticks < 6) return
                    Partage.silence = true; etape++; ticks = 0; return }                  // partage d'écran : ni fournisseur ni pays
                if (etape === 2) { if (ticks < 6) return
                    Partage.silence = false; etape++; ticks = 0; return }
                if (etape === 3) { if (ticks < 6) return
                    VpnEtat.relire(); etape++; ticks = 0; return }                         // même état relu : aucune écriture
                if (etape === 4) { if (ticks < 12) return
                    VpnEtat.indActif = false; VpnEtat.indFournisseur = ""; VpnEtat.indPays = ""; VpnEtat.indNom = ""; VpnEtat.indNombre = 0
                    etape++; ticks = 0; return }
                if (etape === 5) { if (ticks < 8) return
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat}, reglages={"VPN_PILULE_BARRE": "oui"})
        plein = dict(connecte=True, masque_partage=False, fournisseur="Proton VPN", pays="FR")
        self.assertEqual(self.contenus_barre, [plein, dict(plein, masque_partage=True, fournisseur="", pays=""), plein,
                                                dict(connecte=False, masque_partage=False, fournisseur="", pays="")],
                         "une écriture par changement, aucune quand rien ne change, rien de sensible en partage")
        mode, texte = self.fichiers_run["nc-vpn-barre.json"]
        self.assertEqual(mode, 0o600)
        self.assertEqual(json.loads(texte), self.contenus_barre[-1])
        self.assertNotIn("nc-vpn-barre.json.tmp", self.fichiers_run, "écriture atomique : le fichier temporaire est renommé")
        self.assertEqual(set(json.loads(texte)), {"connecte", "fournisseur", "pays", "masque_partage"})

    def test_fichier_d_etat_de_la_barre_retire_quand_le_reglage_est_coupe_et_absent_par_defaut(self):
        c = [LIGNE_J(U2, "ProtonVPN FR#12", "vpn", True, "proton0")]
        c[0].update(fournisseur="Proton VPN", pays="FR")
        etat = dict(disponible=True, connexions=c, actives=c)
        self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { if (!VpnEtat.lu) return; etape++; ticks = 0; return }
                if (etape === 1) { if (ticks < 6) return
                    Reglages.valeurs = ({ VPN_PILULE_BARRE: "non" }); etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 8) return
                    console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat}, reglages={"VPN_PILULE_BARRE": "oui"})
        self.assertEqual(len(self.contenus_barre), 1)
        self.assertNotIn("nc-vpn-barre.json", self.fichiers_run, "réglage coupé : le fichier est retiré")
        # Par défaut (réglage absent) : aucun fichier, aucune écriture
        self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { if (!VpnEtat.lu) return; etape++; ticks = 0; return }
                if (etape === 1) { if (ticks < 8) return; console.log("FINI"); Qt.exit(0) }
            } }
        ''', etats={0: etat})
        self.assertEqual(self.contenus_barre, [])
        self.assertNotIn("nc-vpn-barre.json", self.fichiers_run)

    def test_importer_ferme_le_panneau_et_lance_le_selecteur_puis_nc_vpn(self):
        _, appels, _ = self.lancer('''
            Timer { interval: 100; running: true; repeat: true; onTriggered: {
                ticks++
                if (etape === 0) { var c = Qt.createComponent("Vpn.qml"); fen = c.createObject(racine); fen.fermer.connect(function () { fermee = true }); etape++; return }
                if (etape === 1) { if (!VpnEtat.lu) return
                    t.mouseClick(trouver(fen.contentItem, "nc-vpn-importer")); verifier(fermee, "le panneau se ferme pour laisser la place à zenity")
                    etape++; ticks = 0; return }
                if (etape === 2) { if (ticks < 12) return; console.log("FINI"); Qt.exit(0) }
            } }
        ''')
        self.assertIn(["importer", "/ailleurs/labo.ovpn"], appels, "le fichier choisi est passé à nc-vpn en argument")


OUTILS_VPN = """
 function textes(item, l) { l = l || []; if (item.text !== undefined && item.visible && item.text !== "") l.push(String(item.text))
   for (var i = 0; i < item.children.length; i++) textes(item.children[i], l); return l }
"""

if __name__ == "__main__":
    unittest.main()
