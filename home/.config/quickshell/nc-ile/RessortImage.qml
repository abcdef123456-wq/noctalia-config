// Ressort qui avance à chaque image de l'écran : même modèle que « Behavior { SpringAnimation } », sans ses paliers.
// SpringAnimation (qquickspringanimation.cpp, Qt 6.8 à 6.12) n'avance que par pas entiers de 16 ms : à 165 Hz, la même
// valeur reste affichée 2 ou 3 images de suite, au hasard du rythme, et l'île saccade. Ici, les mêmes pas de 16 ms :
//   vitesse += (raideur × écart − amorti × vitesse) / masse ; position += vitesse × 16 / 1000 ;
//   arrêt (valeur posée sur la cible) quand vitesse et écart passent tous deux sous epsilon.
// Pendant un pas, la vitesse est constante : entre deux pas, la position avance donc en ligne droite, au temps réel de
// chaque image (FrameAnimation, Qt 6.4 et plus). Elle repasse exactement par les valeurs de SpringAnimation à chaque pas
// (8 ms plus tard au départ, le retard moyen de SpringAnimation), quel que soit le rythme de l'écran. Comme le Behavior :
// - nouvelle cible en plein mouvement : départ de la position affichée, avec la vitesse en cours (inversion sans saut) ;
// - cible changée quand « actif » est faux : valeur posée d'un coup, mouvement arrêté (décidé en fin de tour, voir plus bas) ;
// - au repos, la FrameAnimation est arrêtée : plus aucune image n'est demandée.
import QtQuick

QtObject {
    id: r

    property real cible: 0
    property bool actif: true
    property real raideur: 0
    property real amorti: 0
    property real epsilon: 0.01
    property real masse: 1
    // Position affichée (à lire, ne pas écrire)
    property real valeur: 0
    readonly property bool enMouvement: horloge.running

    // Le pas en cours va de « depart » (vitesse « vitesseAvant ») à « arrivee » (vitesse « vitessePas »)
    property real depart: 0
    property real arrivee: 0
    property real vitesseAvant: 0
    property real vitessePas: 0
    property real dansLePas: 0
    property bool dernierPas: false
    property bool pret: false
    // Intervalle entre deux images (ms), appris pendant les mouvements
    property real intervalle: 0
    property bool premiereImage: false
    // SpringAnimation garde chaque pas affiché 16 ms : il montre la courbe avec 0 à 16 ms de retard, 8 en moyenne, à tout
    // rythme d'écran. Départ décalé d'autant, pour garder ses temps (90 % de la course) au lieu d'arriver jusqu'à 16 ms
    // plus tôt. Sauf à l'arrêt : SpringAnimation pose la cible à l'instant même du dernier pas, ici aussi (écart < epsilon)
    readonly property real retard: 8
    property real decalage: 0

    readonly property FrameAnimation horloge: FrameAnimation {
        // Temps réel écoulé depuis l'image précédente ; borné après un long arrêt (fenêtre cachée, mise en veille).
        // Première image d'un mouvement : un intervalle d'image, comme le pilote d'animation de Qt (une image vsync), et
        // non le temps depuis le départ : ni retard d'une image sur l'ancien ressort, ni bond après un réveil lent
        onTriggered: {
            let ms = frameTime * 1000
            if (r.premiereImage) {
                r.premiereImage = false
                if (r.intervalle > 0)
                    ms = r.intervalle
            } else if (ms >= 2 && ms <= 50) {
                r.intervalle = r.intervalle > 0 ? r.intervalle * 0.8 + ms * 0.2 : ms
            }
            r.avancer(Math.min(ms, 100))
        }
    }

    function poser() {
        horloge.stop()
        vitesseAvant = 0
        vitessePas = 0
        dansLePas = 0
        valeur = cible
    }

    // Calcule le pas suivant depuis « depart » (le pas de qquickspringanimation.cpp, mode Spring, sans vitesse maximale)
    function calculerPas() {
        const k = Math.min(amorti, 1)                 // SpringAnimation borne damping à 1
        const m = masse > 0 ? masse : 1
        vitessePas = vitesseAvant + (raideur * (cible - depart) - k * vitesseAvant) / m
        arrivee = depart + vitessePas * 16 / 1000
        dernierPas = Math.abs(vitessePas) < epsilon && Math.abs(cible - arrivee) < epsilon
    }

    function lancer() {
        if (!horloge.running) {
            if (valeur === cible)
                return
            vitesseAvant = 0
            premiereImage = true
            decalage = retard
            dansLePas = -retard
        } else {
            // Vitesse au point affiché : celle du début du pas, tendant vers celle du pas ; sans décalage, pas d'arrêt
            vitesseAvant += (vitessePas - vitesseAvant) * Math.max(0, dansLePas) / 16
            dansLePas = 0
            decalage = 0
        }
        depart = valeur
        if (raideur <= 0) {
            poser()
            return
        }
        calculerPas()
        horloge.start()
    }

    // Avance de « ms » millisecondes (appelée à chaque image ; les tests l'appellent avec des pas choisis)
    function avancer(ms) {
        if (!horloge.running || !(ms > 0))
            return
        let t = dansLePas + ms
        while (t + (dernierPas ? decalage : 0) >= 16) {
            if (dernierPas) {
                poser()
                return
            }
            t -= 16
            depart = arrivee
            vitesseAvant = vitessePas
            calculerPas()
        }
        dansLePas = t
        valeur = depart + (arrivee - depart) * Math.max(0, t) / 16
    }

    // La cible et « actif » changent souvent dans le même tour de liaisons (ouverture : la capsule cède la place au ressort,
    // dimensionAnimee repasse à faux). Décidé à la fin du tour, avec leur état final : l'ordre d'évaluation des liaisons
    // n'y change rien (posée d'un coup à l'ouverture quand la cible arrivait avant « actif »)
    property bool aDecider: false
    function appliquer() {
        if (!aDecider)
            return
        aDecider = false
        if (actif)
            lancer()
        else
            poser()
    }
    onCibleChanged: {
        if (!pret) {
            poser()
        } else if (!aDecider) {
            aDecider = true
            Qt.callLater(function() { r.appliquer() })
        }
    }
    Component.onCompleted: {
        valeur = cible
        pret = true
    }
}
