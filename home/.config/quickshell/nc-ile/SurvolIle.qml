// Île survolée (Ile.qml, ILE_SURVOL) : la loupe au bout de la ligne et, pendant une musique, la progression du morceau
// en dessous. Le survol n'ouvre rien : seul un clic sur la loupe (ou Super + R) ouvre la recherche, depuis l'île.
// À l'entrée, l'opacité suit l'élargissement de l'île (ses ressorts) : la loupe naît dans la place gagnée, jamais sur la
// fin du contenu de la pilule (elle tombait sur « déc. » ou sur ⏸ le temps que l'île s'élargisse). En partant, fondu court.
import QtQuick

Item {
    id: s
    property bool montre: false
    property bool atlas: false
    property bool enBas: false
    readonly property bool appuiLoupe: clicLoupe.pressed
    signal chercher()
    property int ligne: 30
    property var mouv: ({ actif: false, dureeCourte: 0, courbe: Easing.OutCubic })
    property real largeurRepos: 0      // largeur de la pilule au repos (fen.largeurRepos, sans la place du survol)
    readonly property bool musique: Etat.aMusique && Etat.lecteur !== null && Etat.lecteur.length > 0
    // Ce que l'île prend en plus au survol (Ile.qml) : 20 px de chaque côté (le contenu reste centré, la loupe à
    // droite), la ligne de la progression en dessous
    readonly property real largeurEnPlus: 40
    // Ce que l'île peut vraiment gagner : une capsule de thème s'arrête au bord de l'écran, et son contenu se serre
    // (agrandie) pour laisser la place de la loupe. Écran étroit : l'île ne gagne rien, la loupe est là tout de suite
    property real largeurMax: Infinity
    readonly property real gain: atlas ? Math.max(0, Math.min(largeurEnPlus, largeurMax - largeurRepos)) : largeurEnPlus
    readonly property real hauteurEnPlus: musique ? 36 : 0
    // Sur la loupe ? (coordonnées de l'île, comme Compact.surVpn)
    function surLoupe(x, y) {
        if (!montre || opacity < 0.5) return false        // pas encore visible : le clic reste au contenu de la pilule
        var p = s.parent.mapToItem(loupe, x, y)
        return p.x >= -8 && p.x <= loupe.width + 8 && p.y >= -8 && p.y <= loupe.height + 8
    }
    function temps(t) {
        t = Math.max(0, Math.floor(t || 0))
        return Math.floor(t / 60) + ":" + String(t % 60).padStart(2, "0")
    }

    // Invisible jusqu'à la moitié du gain (20 px), entière à 90 % (36)
    opacity: !montre ? 0 : gain > 0 ? Math.max(0, Math.min(1, (width - largeurRepos - gain / 2) / (gain * 0.4))) : 1
    visible: opacity > 0.01
    Behavior on opacity {
        id: fondu
        enabled: s.mouv.actif
        NumberAnimation { duration: fondu.targetValue > 0 ? 0 : s.mouv.dureeCourte; easing.type: s.mouv.courbe }
    }

    Ico {
        id: loupe
        objectName: "nc-ile-loupe"
        x: s.width - width - 12
        width: PetalePanneaux.oled || PetalePanneaux.apple || PetalePanneaux.noctalia || PetalePanneaux.vapeur || PetalePanneaux.tokyo || PetalePanneaux.synthwave || PetalePanneaux.soleil ? taille : undefined
        y: (s.enBas ? s.height - s.ligne : 0) + (s.ligne - height) / 2
        nom: "search"; taille: 17; color: s.atlas ? PetalePanneaux.secondaire : Couleurs.texteDoux
        Accessible.role: Accessible.Button
        Accessible.name: Reglages.t("Rechercher", "Search")
        Rectangle {
            visible: PetalePanneaux.nord || PetalePanneaux.oled || PetalePanneaux.apple || PetalePanneaux.noctalia || PetalePanneaux.vapeur || PetalePanneaux.tokyo || PetalePanneaux.synthwave || PetalePanneaux.soleil
            anchors.centerIn: parent; width: 23; height: width
            radius: PetalePanneaux.apple || PetalePanneaux.noctalia ? width / 2 : 5; z: -1
            color: PetalePanneaux.papier; border.color: PetalePanneaux.filet
        }
        MouseArea {
            id: clicLoupe
            anchors.fill: parent
            enabled: s.atlas && s.montre && s.opacity >= 0.5     // comme surLoupe : pas de clic sur une loupe encore invisible
            onClicked: s.chercher()
        }
    }

    // Progression du morceau : rail, temps écoulé et durée ; la position est relue chaque seconde tant qu'on la montre
    Item {
        id: progression
        objectName: "nc-ile-progression"
        visible: s.musique
        x: 14; y: s.enBas ? s.height - s.ligne - height - 2 : s.ligne + 2
        width: s.width - 28; height: 28
        readonly property real f: s.musique ? Math.max(0, Math.min(1, Etat.lecteur.position / Etat.lecteur.length)) : 0
        Rectangle {
            visible: PetalePanneaux.nord || PetalePanneaux.oled || PetalePanneaux.apple || PetalePanneaux.noctalia || PetalePanneaux.vapeur || PetalePanneaux.tokyo || PetalePanneaux.synthwave || PetalePanneaux.soleil
            x: -6; y: -3; width: parent.width + 12; height: parent.height + 3
            radius: PetalePanneaux.apple || PetalePanneaux.noctalia ? 12 : 5; color: PetalePanneaux.papier; border.color: PetalePanneaux.filet
        }
        Rectangle {
            id: rail
            width: parent.width; height: 3; radius: Couleurs.rayon(1.5, width, height)
            color: s.atlas ? PetalePanneaux.filet : Couleurs.gris3
            Rectangle {
                width: rail.width * progression.f; height: parent.height; radius: parent.radius
                color: s.atlas ? PetalePanneaux.accent : Couleurs.jauge
            }
        }
        Texte {
            y: 8; text: s.temps(s.musique ? Etat.lecteur.position : 0)
            secondaire: true; color: s.atlas ? PetalePanneaux.secondaire : Couleurs.texteSec
            font.pixelSize: 10; font.features: { "tnum": 1 }
        }
        Texte {
            y: 8; anchors.right: parent.right; text: s.temps(s.musique ? Etat.lecteur.length : 0)
            secondaire: true; color: s.atlas ? PetalePanneaux.secondaire : Couleurs.texteSec
            font.pixelSize: 10; font.features: { "tnum": 1 }
        }
    }
    Timer {
        interval: 1000; repeat: true; triggeredOnStart: true
        running: s.montre && s.musique && Etat.joue
        onTriggered: if (Etat.lecteur) Etat.lecteur.positionChanged()
    }
}
