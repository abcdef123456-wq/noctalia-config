// Bannière d'une notification : l'île s'étire en bandeau sous la barre (comme sur iPhone).
// Icône ou image de l'appli, nom de l'appli et « maintenant », titre, deux lignes de texte.
// Clic : action de l'appli (ouvrir le message…) ; clic droit : fermer ; souris dessus : la bannière reste.
import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets

Item {
    id: b
    objectName: "nc-ile-banniere"
    readonly property bool petale: PetalePanneaux.actif
    readonly property string policeCorps: PetalePanneaux.angulaire || PetalePanneaux.penombre || PetalePanneaux.themePapier || PetalePanneaux.ocean || PetalePanneaux.foret || PetalePanneaux.neutre || PetalePanneaux.kanagawa ? PetalePanneaux.corps : Couleurs.police
    readonly property bool actionSurvol: PetalePanneaux.themePapier || PetalePanneaux.ocean || PetalePanneaux.matrice || PetalePanneaux.foret || PetalePanneaux.cyberJaune || PetalePanneaux.neutre || PetalePanneaux.brut || PetalePanneaux.kanagawa
    // La dernière notification reste dessinée pendant que la bannière se referme
    property var vue: null
    readonly property var notif: Notifs.banniere
    onNotifChanged: if (notif) vue = notif
    Component.onCompleted: vue = notif                  // chargée à la demande : la notification est déjà là
    // Ce que montre la bannière, pour le dessin commun et celui du thème
    readonly property string appli: vue ? Notifs.nomAppli(vue) : ""
    readonly property string quand: vue ? Notifs.quand(vue, Etat.minute.getTime()) : ""
    readonly property string titre: vue ? vue.summary : ""
    readonly property string texte: Notifs.corps(vue)
    readonly property string icone: Notifs.icone(vue)
    readonly property var boutons: Notifs.boutons(vue)
    function agir(bouton) { Notifs.agir(vue, bouton) }
    // Présentation propre au thème (PetalePanneaux.presentations), suspendue sous la pilule : elle dessine tout à la place du
    // dessin commun ; les clics, le survol et la notification restent ici
    property bool propre: false
    readonly property Item presentation: chargeurPresentation.item
    property real entree: 1              // arrivée, 0 à 1 à vitesse constante
    property real sortie: 0              // départ, 0 à 1
    property real largeurPilule: 0

    Rectangle {
        objectName: PetalePanneaux.brut ? "nc-brut-banniere-trait" : PetalePanneaux.neutre ? "nc-neutre-banniere-trait" : ""
        anchors.top: parent.top; anchors.topMargin: 1
        anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 24
        visible: !b.propre && PetalePanneaux.paletteEtendue && !PetalePanneaux.penombre && !PetalePanneaux.themePapier && !PetalePanneaux.ocean && !PetalePanneaux.matrice && !PetalePanneaux.foret && !PetalePanneaux.cyberJaune
        height: PetalePanneaux.brut ? 3 : PetalePanneaux.angulaire || PetalePanneaux.neutre || PetalePanneaux.kanagawa ? 1 : 2
        radius: PetalePanneaux.brut ? 0 : Math.floor(height / 2)
        color: PetalePanneaux.neutre || PetalePanneaux.kanagawa ? PetalePanneaux.filet : PetalePanneaux.terracotta
    }

    Loader {
        anchors.fill: parent
        active: PetalePanneaux.themePapier && !b.propre
        sourceComponent: Item {
            objectName: "nc-papier-banniere-feuillet"
            Shape {
                anchors.top: parent.top; anchors.topMargin: 7
                anchors.right: parent.right; anchors.rightMargin: 13
                width: 12; height: 12
                ShapePath {
                    fillColor: PetalePanneaux.fondDoux
                    strokeColor: PetalePanneaux.filet; strokeWidth: 1
                    startX: 0.5; startY: 0.5
                    PathLine { x: 11.5; y: 11.5 }
                    PathLine { x: 0.5; y: 11.5 }
                    PathLine { x: 0.5; y: 0.5 }
                }
            }
            Rectangle {
                anchors.top: parent.top; anchors.topMargin: 8
                anchors.left: parent.left; anchors.leftMargin: 24
                anchors.right: parent.right; anchors.rightMargin: 25
                height: 1; color: PetalePanneaux.filet
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left; anchors.leftMargin: 7
                width: 2; height: 14; color: PetalePanneaux.accent
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: PetalePanneaux.ocean
        sourceComponent: Item {
            objectName: "nc-ocean-banniere-maree"
            Shape {
                anchors.top: parent.top; anchors.topMargin: 2
                anchors.left: parent.left; anchors.leftMargin: 22
                anchors.right: parent.right; anchors.rightMargin: 22
                height: 6
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: PetalePanneaux.sarcelle; strokeWidth: 1.5
                    capStyle: ShapePath.RoundCap
                    PathSvg {
                        path: {
                            const w = Math.max(40, parent.width)
                            return `M0,3 Q${w*.14},0 ${w*.28},3 T${w*.56},3 T${w},3`
                        }
                    }
                }
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left; anchors.leftMargin: 7
                width: 2; height: 22; radius: 1
                color: PetalePanneaux.sarcelle
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: PetalePanneaux.matrice
        sourceComponent: Item {
            objectName: "nc-matrice-banniere-trame"
            Row {
                anchors.top: parent.top; anchors.topMargin: 3
                anchors.right: parent.right; anchors.rightMargin: 14
                spacing: 4
                Repeater {
                    model: 6
                    Rectangle {
                        required property int index
                        width: 3; height: 3; radius: 1.5
                        color: index === 0 ? PetalePanneaux.danger : index % 2 === 1 ? PetalePanneaux.accent : PetalePanneaux.filet
                    }
                }
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left; anchors.leftMargin: 6
                width: 2; height: 16; color: PetalePanneaux.accent
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: PetalePanneaux.foret
        sourceComponent: Shape {
            objectName: "nc-foret-banniere-branche"
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "transparent"
                strokeColor: PetalePanneaux.accent; strokeWidth: 1
                capStyle: ShapePath.RoundCap
                PathSvg { path: "M15,8 Q44,4 70,8 M25,6 l5,-3 M34,5.5 l6,-2 M48,5.5 l5,-2 M55,6 l5,2" }
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: PetalePanneaux.cyberJaune && !b.propre
        sourceComponent: Shape {
            objectName: "nc-cyberjaune-banniere-trait"
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: PetalePanneaux.accent; strokeWidth: -1
                PathSvg { path: "M14,4 H64 l-4,4 H10 Z M70,4 h7 l-4,4 h-7 Z M83,4 h7 l-4,4 h-7 Z" }
            }
        }
    }

    Row {
        anchors.top: parent.top; anchors.topMargin: 2
        anchors.right: parent.right; anchors.rightMargin: 24
        spacing: 3
        Repeater {
            model: PetalePanneaux.pluieVerte ? [3, 6, 4, 2] : []
            Rectangle {
                required property int modelData
                width: 1; height: modelData; color: PetalePanneaux.sarcelle
            }
        }
    }

    Rectangle {
        id: image
        visible: !b.propre
        anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter
        width: 42; height: 42; radius: PetalePanneaux.angulaire ? 2 : b.petale ? 12 : Couleurs.rayon(11, width, height)
        color: b.petale ? PetalePanneaux.rose : img.status === Image.Ready ? "transparent" : Couleurs.gris2
        ClippingRectangle {
            anchors.fill: parent
            anchors.margins: b.petale ? 6 : 0
            radius: PetalePanneaux.angulaire ? 0 : b.petale ? 6 : image.radius
            color: "transparent"
            Image {
                id: img
                anchors.fill: parent
                source: b.propre ? "" : b.icone
                sourceSize: Qt.size(84, 84)
                fillMode: Image.PreserveAspectCrop
            }
        }
        Ico {
            anchors.centerIn: parent; nom: "notifications"; taille: 22; visible: img.status !== Image.Ready
            color: b.petale ? PetalePanneaux.accent : Couleurs.texte
        }
        Rectangle {
            objectName: "nc-penombre-banniere-bougie"
            visible: PetalePanneaux.penombre
            anchors.right: parent.right; anchors.bottom: parent.bottom
            width: 16; height: 16; radius: 8
            color: PetalePanneaux.papier
            border.width: 1; border.color: PetalePanneaux.filet
            Ico { anchors.centerIn: parent; nom: "local_fire_department"; taille: 11; color: PetalePanneaux.ambre }
        }
    }

    Column {
        visible: !b.propre
        z: 2      // au-dessus de la zone de clic de la bannière (les textes laissent passer le clic, pas les boutons)
        anchors.left: image.right; anchors.leftMargin: 12
        anchors.right: parent.right; anchors.rightMargin: 18
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Item {
            width: parent.width; height: 16
            Texte {
                text: b.appli; font.pixelSize: 12; width: parent.width - 90
                font.family: b.policeCorps
                color: b.petale ? PetalePanneaux.accent : Couleurs.texteSec
            }
            Texte {
                anchors.right: parent.right
                text: b.quand
                color: b.petale ? PetalePanneaux.secondaire : Couleurs.texteSec
                font.pixelSize: 12
                font.family: b.policeCorps
            }
        }
        Texte {
            width: parent.width; text: b.titre; font.pixelSize: 14; font.weight: Font.DemiBold
            font.family: b.petale ? PetalePanneaux.titre : Couleurs.police
            color: b.petale ? PetalePanneaux.encre : Couleurs.texte
        }
        Texte {
            width: parent.width
            text: b.texte
            textFormat: Text.PlainText
            visible: text !== ""
            font.pixelSize: 13; color: b.petale ? PetalePanneaux.secondaire : Couleurs.texteDoux
            font.family: b.policeCorps
            wrapMode: Text.Wrap; maximumLineCount: 2
        }
        // Boutons d'action (Supprimer, Ouvrir le dossier…)
        Row {
            visible: b.boutons.length > 0
            topPadding: 8; spacing: 8
            Repeater {
                model: b.boutons
                Rectangle {
                    required property var modelData
                    width: lb.implicitWidth + 24; height: 28
                    radius: PetalePanneaux.angulaire ? 2 : b.petale ? 14 : Couleurs.rayon(14, width, height)
                    color: PetalePanneaux.themePapier ? (zb.pressed ? PetalePanneaux.boisRose : survolAction.hovered ? PetalePanneaux.rose : PetalePanneaux.fondDoux)
                         : b.actionSurvol ? (zb.pressed ? PetalePanneaux.accent : survolAction.hovered ? PetalePanneaux.rose : PetalePanneaux.fondDoux)
                         : b.petale ? (zb.pressed ? PetalePanneaux.filet : PetalePanneaux.rose)
                         : (zb.pressed ? Couleurs.gris4 : Couleurs.gris2)
                    Texte {
                        id: lb; anchors.centerIn: parent; text: parent.modelData.text; font.pixelSize: 13; font.weight: Font.DemiBold
                        font.family: b.policeCorps
                        color: b.actionSurvol && zb.pressed ? PetalePanneaux.papier
                              : PetalePanneaux.penombre && zb.pressed ? PetalePanneaux.encre
                              : b.petale ? PetalePanneaux.accent : Couleurs.texte
                    }
                    HoverHandler { id: survolAction; enabled: b.actionSurvol }
                    MouseArea { id: zb; anchors.fill: parent; onClicked: b.agir(parent.modelData) }
                }
            }
        }
    }

    // La souris retient la notification, sur un bouton aussi : il prend le survol à la zone de clic, pas à toute la bannière.
    // Bannière partie (Loader désactivé) : plus rien de suivi, alors que Qt livre le survol même à un élément désactivé
    HoverHandler { id: souris }
    readonly property bool survolee: enabled && souris.hovered
    onSurvoleeChanged: Notifs.survol = survolee
    MouseArea {
        anchors.fill: parent
        hoverEnabled: b.enabled
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => e.button === Qt.RightButton ? Notifs.fermer(b.vue) : Notifs.ouvrir(b.vue)
    }
    Loader {
        id: chargeurPresentation
        z: 2                             // ses boutons, comme ceux du dessin commun, au-dessus de la zone de clic
        anchors.fill: parent
        Component.onCompleted: if (b.propre) setSource(PetalePanneaux.bannierePropre, { banniere: b })
        onStatusChanged: if (status === Loader.Error) Qt.callLater(() => PetalePanneaux.enPanne = Couleurs.themeActif)    // pas en plein chargement
    }
}
