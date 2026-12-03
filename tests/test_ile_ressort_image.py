"""Ressort de la taille de l'île (RessortImage.qml) : il avance à chaque image de l'écran, sur la courbe de SpringAnimation.
SpringAnimation (qquickspringanimation.cpp, Qt 6.8 à 6.12) n'avance que par pas entiers de 16 ms (« capped at 62fps ») :
à 165 Hz la même taille restait 2 ou 3 images de suite et l'île saccadait. Hors écran, le rendu tourne à 60 images/s :
la saccade elle-même ne s'y voit pas. Le composant est donc piloté ici avec des pas d'image choisis (4, 6, 16 ms et un
rythme irrégulier de 165 Hz) et comparé au vrai SpringAnimation de Qt lancé dans le même qs :
- à chaque image du mouvement la valeur change, et elle suit la même trajectoire quel que soit le rythme ;
- il repasse exactement par chaque valeur de SpringAnimation, s'arrête au même pas, et garde sa vitesse à l'inversion ;
- au repos (ou inactif : valeur posée d'un coup), plus aucune image n'est demandée.
Les essais tournent dans une copie (tests/_ile_hors_ecran.py), jamais sur l'île réelle."""
from pathlib import Path
import json
import re
import shutil
import tempfile
import textwrap
import unittest

from tests import _ile_hors_ecran as H

QML = Path(__file__).resolve().parents[1] / "home/.config/quickshell/nc-ile"
# Profils de Mouvement.qml : [raideur, amorti] (largeur et hauteur), et ILE_ANIM_VITESSE=150 (raideur × 1,5)
PROFILS = [[3.4, 0.34], [3.4, 0.36], [2.2, 0.7], [5.5, 0.28], [5.5, 0.3], [8, 1], [5.1, 0.34], [3.3, 0.7], [8.25, 0.28], [12, 1]]

SHELL = """
ShellRoot {
    id: racine
    property var profils: %(profils)s
    property var sortie: ({})
    RessortImage { id: res; epsilon: 0.2 }
    // Référence : le vrai Behavior + SpringAnimation de Qt, mêmes réglages
    Item {
        id: ref
        property real cible: 200
        property real k: 3.4
        property real d: 0.34
        property bool note: false
        property var ecrits: []
        width: cible
        Behavior on width { enabled: ref.note; SpringAnimation { id: sa; spring: ref.k; damping: ref.d; epsilon: 0.2 } }
        onWidthChanged: if (note) ecrits.push(width)
    }
%(outils)s
    // Le composant piloté à la main : « pas » est une liste de durées d'image (ms), répétée ; inversion : [n, cible]
    // pour viser « cible » au n-ième pas de 16 ms (au bord du pas, comme SpringAnimation qui repart du pas affiché).
    // Temps noté : celui du modèle, sans le décalage de départ (res.retard, 8 ms), passé d'un bloc au premier appel
    function piloter(k, d, depart, cible, pas, inversion) {
        res.raideur = k; res.amorti = d
        res.actif = false; res.cible = depart; res.appliquer(); res.actif = true
        res.cible = cible; res.appliquer()
        res.avancer(res.retard)
        var t = 0, i = 0, l = [], fait = false
        while (res.enMouvement && i < 100000) {
            if (inversion && !fait && t >= inversion[0] * 16 - 1e-9) { res.cible = inversion[1]; res.appliquer(); fait = true }
            var dt = (inversion && !fait) ? Math.min(pas[i %% pas.length], inversion[0] * 16 - t) : pas[i %% pas.length]
            res.avancer(dt); t += dt; i++
            l.push([t, res.valeur, res.enMouvement])
        }
        return l
    }
    // Après la création de tout (RessortImage n'accepte un mouvement qu'une fois terminé, comme un Behavior)
    Timer { interval: 1; running: true; onTriggered: racine.commencer() }
    function commencer() {
        var s = {}
        // 1. Rythmes : 16, 4, 6 ms et un 165 Hz irrégulier (6,06 ms en moyenne, de 4 à 8,5)
        var irr = [6.1, 5.2, 7.4, 6.0, 4.1, 8.5, 6.06, 5.9, 6.3, 5.5]
        s.rythmes = profils.map(p => [16, 4, 6, 0].map(r => piloter(p[0], p[1], 200, 432, r ? [r] : irr, null)))
        // 2. Arrêt : actif faux, la cible est posée d'un coup ; au repos, plus d'image
        // Départ : immobile pendant le décalage de 8 ms, comme SpringAnimation avant son premier pas
        res.raideur = 3.4; res.amorti = 0.34
        res.actif = false; res.cible = 200; res.appliquer(); res.actif = true; res.cible = 432; res.appliquer()
        var d0 = [res.valeur]; res.avancer(6); d0.push(res.valeur); res.avancer(6); d0.push(res.valeur)
        s.depart = d0
        res.actif = false; res.cible = 300; res.appliquer()
        s.inactif = [res.valeur, res.enMouvement]
        // en plein mouvement, « actif » passe à faux puis la cible change : posée d'un coup
        res.actif = true; res.cible = 100; res.appliquer(); res.avancer(20)
        res.actif = false; res.cible = 50; res.appliquer()
        s.inactifEnMouvement = [res.valeur, res.enMouvement]
        res.actif = true
        sortie = s
        etape.start()
    }
    // 3. Le vrai SpringAnimation, profil après profil, puis une inversion ; enfin le composant laissé à ses images
    property int numero: 0
    Timer {
        id: etape; interval: 1
        onTriggered: {
            if (numero < profils.length) {
                ref.note = false; ref.cible = 200; ref.k = profils[numero][0]; ref.d = profils[numero][1]
                ref.ecrits = []; ref.note = true; ref.cible = 432
                attente.start()
            } else if (numero === profils.length) {
                ref.note = false; ref.cible = 200; ref.k = 3.4; ref.d = 0.34; ref.ecrits = []; ref.note = true; ref.cible = 432
                inverser.start()
            } else {
                libre()
            }
        }
    }
    Timer { id: inverser; interval: 100; onTriggered: { sortie.valeurInversion = ref.width; ref.cible = 200; attente.start() } }
    Timer {
        id: attente; interval: 20; repeat: true
        onTriggered: if (!sa.running) {
            stop()
            if (numero < profils.length) { sortie["qt" + numero] = ref.ecrits }
            else {
                sortie.qtInversion = ref.ecrits
                // Le composant inversé au même pas que SpringAnimation (celui de la valeur affichée à l'inversion)
                var l16 = piloter(3.4, 0.34, 200, 432, [16], null), n = 0
                for (var i = 0; i < l16.length; i++) if (Math.abs(l16[i][1] - sortie.valeurInversion) < 1e-6) n = i + 1
                var irr = [6.1, 5.2, 7.4, 6.0, 4.1, 8.5, 6.06, 5.9, 6.3, 5.5]
                sortie.pasInversion = n
                sortie.inversionRythmes = n ? [16, 6, 0].map(r => piloter(3.4, 0.34, 200, 432, r ? [r] : irr, [n, 200])) : []
            }
            numero++
            etape.start()
        }
    }
    // Images réelles (FrameAnimation) : la valeur change à chaque image, puis plus aucune image au repos
    property int imagesRepos: 0
    property var imagesMouvement: []
    Connections { target: res.horloge; function onTriggered() { if (racine.suivi) racine.imagesMouvement.push(res.valeur) } }
    property bool suivi: false
    function libre() {
        res.raideur = 3.4; res.amorti = 0.34; res.actif = false; res.cible = 200; res.appliquer()
        suivi = true
        // la cible change AVANT « actif » dans le même tour (ouverture de l'île : la capsule cède la place au ressort) :
        // le mouvement a lieu quand même, décidé en fin de tour par la vraie boucle d'événements
        res.cible = 432; res.actif = true
        sortie.ordre = [res.valeur, res.enMouvement]
        fin.start()
    }
    Timer {
        id: fin; interval: 50; repeat: true
        property int repos: 0
        onTriggered: {
            if (res.enMouvement) return
            if (repos === 0) { racine.suivi = false; res.horloge.triggered.connect(function() { racine.imagesRepos++ }) }
            if (++repos < 10) return
            stop()
            sortie.libre = { images: racine.imagesMouvement, repos: racine.imagesRepos, valeur: res.valeur, horloge: res.horloge.running }
            console.log("RESSORT " + JSON.stringify(sortie))
            Qt.exit(0)
        }
    }
    Timer { interval: 25000; running: true; onTriggered: { console.error("ECHEC délai"); Qt.exit(3) } }
}
"""


def modele(depart, cible, k, d):
    """Les pas de qquickspringanimation.cpp (mode Spring) : positions après chaque pas de 16 ms. Le dernier pas passe vitesse
    et écart sous epsilon (0,2) : à sa fin, SpringAnimation pose la valeur sur la cible et s'arrête."""
    x, v, xs = depart, 0.0, [depart]
    while len(xs) < 2000:
        v = v + k * (cible - x) - min(d, 1) * v
        x = x + v * 16 / 1000
        xs.append(x)
        if abs(v) < 0.2 and abs(cible - x) < 0.2:
            break
    return xs


def au_temps(xs, t):
    """Position attendue à t ms : en ligne droite d'un pas à l'autre (la vitesse est constante pendant un pas)."""
    i = int(t // 16 + 1e-9)
    if i + 1 >= len(xs):
        return xs[-1]
    return xs[i] + (xs[i + 1] - xs[i]) * (t - 16 * i) / 16


class Sources(unittest.TestCase):
    def test_ile_branchee_sur_le_ressort_image(self):
        ile = (QML / "Ile.qml").read_text()
        for axe, voulu, amorti in (("Largeur", "largeurVoulue", "amortiL"), ("Hauteur", "hauteurVoulue", "amortiH")):
            self.assertIn("RessortImage { id: ressort%s; cible: ile.%s; actif: ile.animer && !ile.dimensionAnimee; raideur: "
                          "fen.mouv.raideur; amorti: fen.mouv.%s; epsilon: fen.mouv.epsilonPx }" % (axe, voulu, amorti), ile)
        self.assertIn("width: ressortLargeur.valeur", ile)
        self.assertIn("height: ressortHauteur.valeur", ile)
        self.assertNotRegex(ile, r"Behavior on (width|height) \{ enabled: ile\.animer")

    def test_composant_sans_minuteur(self):
        r = (QML / "RessortImage.qml").read_text()
        self.assertIn("FrameAnimation {", r)
        for interdit in ("Timer", "SpringAnimation {", "Animation.Infinite", "running: true"):
            self.assertNotIn(interdit, r)


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class HorsEcran(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with tempfile.TemporaryDirectory(prefix="nct-ressort-") as d:
            root = H.preparer(d, ("RessortImage",))
            (root / "shell.qml").write_text(H.ENTETE + SHELL % {"profils": json.dumps(PROFILS), "outils": H.OUTILS})
            cls.code, cls.journal = H.lancer(root, delai=40)
        m = re.search(r"RESSORT (\{.*\})", cls.journal)
        cls.r = json.loads(m.group(1)) if m else None

    def setUp(self):
        self.assertIsNotNone(self.r, self.journal[-3000:])
        for e in H.ERREURS:
            self.assertNotIn(e, self.journal, self.journal[-3000:])

    def test_change_a_chaque_image_meme_trajectoire_a_tout_rythme(self):
        for (k, d), runs in zip(PROFILS, self.r["rythmes"]):
            xs = modele(200, 432, k, d)
            for nom, l in zip(("16 ms", "4 ms", "6 ms", "165 Hz irrégulier"), runs):
                with self.subTest(profil=(k, d), rythme=nom):
                    self.assertGreater(len(l), 3)
                    # chaque image du mouvement montre une valeur nouvelle (pas de palier de 16 ms)
                    valeurs = [v for t, v, en in l if en]
                    self.assertEqual([i for i in range(1, len(valeurs)) if valeurs[i] == valeurs[i - 1]], [], "palier")
                    for t, v, en in l:
                        if en:
                            self.assertAlmostEqual(v, au_temps(xs, t), delta=1e-6, msg="t=%s" % t)
                    # arrêt au même pas que le modèle, posé exactement sur la cible, à l'instant du pas : sans le décalage
                    # de départ (8 ms), comme SpringAnimation qui pose la cible dès son dernier pas
                    self.assertEqual(l[-1][1], 432)
                    arret = next(t for t, v, en in l if not en)
                    self.assertGreaterEqual(arret, (len(xs) - 1) * 16 - 8 - 1e-6)
                    self.assertLess(arret, (len(xs) - 1) * 16 - 8 + 16)

    def test_meme_trajectoire_que_spring_animation(self):
        for n, (k, d) in enumerate(PROFILS):
            with self.subTest(profil=(k, d)):
                qt = self.r["qt%d" % n]
                xs = modele(200, 432, k, d)
                self.assertGreater(len(qt), 5)
                # chaque valeur écrite par SpringAnimation est un pas du composant, dans l'ordre (Qt peut en sauter un
                # quand deux pas tombent dans la même image), puis la cible posée au dernier pas
                j = 0
                for v in qt[:-1]:
                    while j < len(xs) and abs(xs[j] - v) > 1e-6:
                        j += 1
                    self.assertLess(j, len(xs), "valeur de SpringAnimation hors de la trajectoire : %s" % v)
                self.assertEqual(qt[-1], 432)
                self.assertEqual(j, len(xs) - 2, "arrêt à un autre pas")
                # et le composant à 16 ms donne exactement ces pas, puis la cible au même pas
                l16 = self.r["rythmes"][n][0]
                self.assertEqual(len(l16), len(xs) - 1)
                for (t, v, en), x in zip(l16[:-1], xs[1:-1]):
                    self.assertAlmostEqual(v, x, delta=1e-6)
                self.assertEqual(l16[-1][1:], [432, False])

    def test_inversion_a_mi_course(self):
        # SpringAnimation : retour à 200 en plein mouvement, depuis la valeur affichée et avec sa vitesse
        qt, v0, n = self.r["qtInversion"], self.r["valeurInversion"], self.r["pasInversion"]
        # à 100 ms, SpringAnimation est en pleine montée (quelques pas), loin de la fin
        self.assertGreaterEqual(n, 3, "inversion introuvable dans la trajectoire : %s" % v0)
        self.assertLess(v0, 420)
        l16, l6, lirr = self.r["inversionRythmes"]
        apres = [v for t, v, en in l16 if t > n * 16 + 1e-9]
        i = qt.index(v0) + 1 if v0 in qt else 0
        j = 0
        for v in qt[i:]:
            while j < len(apres) and abs(apres[j] - v) > 1e-6:
                j += 1
            self.assertLess(j, len(apres), "après l'inversion, valeur de SpringAnimation hors de la trajectoire : %s" % v)
        self.assertEqual(l16[-1][1], 200)
        # même trajectoire à 6 ms et au rythme irrégulier, sans saut : l'île monte encore un peu, puis redescend
        for l in (l6, lirr):
            for t, v, en in l:
                if en and t % 16 < 1e-9:
                    ref = next(x for tt, x, e in l16 if abs(tt - t) < 1e-9)
                    self.assertAlmostEqual(v, ref, delta=1e-6)
            av = [v for t, v, en in l if t <= n * 16 + 1e-9]
            ap = [v for t, v, en in l if t > n * 16 + 1e-9]
            self.assertGreater(ap[0], av[-1], "l'inversion casse l'élan")
            pas_max = max(abs(av[i] - av[i - 1]) for i in range(1, len(av)))
            self.assertLessEqual(abs(ap[0] - av[-1]), pas_max, "saut à l'inversion")

    def test_depart_decale_de_8_ms(self):
        d0 = self.r["depart"]
        self.assertEqual(d0[:2], [200, 200], "bouge avant 8 ms")
        self.assertAlmostEqual(d0[2], au_temps(modele(200, 432, 3.4, 0.34), 4), delta=1e-6)

    def test_inactif_pose_d_un_coup(self):
        self.assertEqual(self.r["inactif"], [300, False])
        self.assertEqual(self.r["inactifEnMouvement"], [50, False])
        # cible changée avant « actif » : rien n'est posé tout de suite, le mouvement part en fin de tour
        self.assertEqual(self.r["ordre"], [200, False])

    def test_images_reelles_puis_repos_complet(self):
        libre = self.r["libre"]
        imgs = libre["images"]
        self.assertGreater(len(imgs), 10)
        # pendant le mouvement, une valeur nouvelle à chaque image dessinée
        self.assertEqual([i for i in range(1, len(imgs) - 1) if imgs[i] == imgs[i - 1]], [])
        self.assertEqual(libre["valeur"], 432)
        self.assertFalse(libre["horloge"], "la FrameAnimation tourne encore au repos")
        self.assertEqual(libre["repos"], 0, "des images au repos")


if __name__ == "__main__":
    unittest.main()
