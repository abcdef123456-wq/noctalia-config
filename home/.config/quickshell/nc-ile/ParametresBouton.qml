// Bouton / pastille réutilisable de la fenêtre des réglages (Parametres.qml) :
// s'adapte automatiquement au thème actif (rayon, bordures, accents, état danger).
import QtQuick

Rectangle {
    id: bouton
    property string texte: ""
    property bool actif: false
    property bool petit: false
    property bool clavier: false
    property bool danger: false
    property bool segment: false
    readonly property color dangerFond: PetalePanneaux.paletteEtendue ? PetalePanneaux.danger : Couleurs.rouge
    signal clic()

    width: etiquette.implicitWidth + (petit ? 20 : 28)
    height: petit ? 30 : 34
    radius: PetalePanneaux.angulaire ? 2 : PetalePanneaux.actif ? (petit ? 8 : 10) : Couleurs.rayon(petit ? 10 : 12, width, height)
    color: danger
        ? (zp.containsMouse ? Qt.lighter(dangerFond, 1.08) : dangerFond)
        : PetalePanneaux.actif
            ? (clavier || actif ? PetalePanneaux.accent
                : zp.containsMouse ? PetalePanneaux.rose : segment ? "transparent" : PetalePanneaux.fondDoux)
            : (clavier || actif ? Couleurs.accent : zp.containsMouse ? Couleurs.gris3 : Couleurs.gris2)
    border.width: clavier ? 2 : (actif || danger || PetalePanneaux.actif && segment ? 0 : 1)
    border.color: PetalePanneaux.actif ? (clavier ? PetalePanneaux.encre : PetalePanneaux.filet)
        : clavier ? Couleurs.texte : Couleurs.bordureSubtile
    Behavior on color { enabled: !Reglages.sobre; ColorAnimation { duration: 110 } }

    Texte {
        id: etiquette
        anchors.centerIn: parent
        text: bouton.texte
        font.family: PetalePanneaux.actif ? PetalePanneaux.corps : Couleurs.police
        font.capitalization: !PetalePanneaux.actif && Couleurs.majuscules ? Font.AllUppercase : Font.MixedCase
        font.pixelSize: bouton.petit ? 12 : 13
        font.weight: (bouton.actif || bouton.danger || bouton.clavier) ? Font.DemiBold : Font.Medium
        color: bouton.danger && PetalePanneaux.paletteEtendue ? PetalePanneaux.papier
            : PetalePanneaux.actif && !bouton.danger
            ? (bouton.actif || bouton.clavier ? PetalePanneaux.papier : PetalePanneaux.encre)
            : (bouton.danger || bouton.actif || bouton.clavier) ? Couleurs.surAccent : Couleurs.texte
    }
    MouseArea {
        id: zp
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: bouton.clic()
    }
    Accessible.role: Accessible.Button
    Accessible.name: bouton.texte
    Accessible.onPressAction: clic()
}
