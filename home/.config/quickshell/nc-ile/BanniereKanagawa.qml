// Notification du thème Kanagawa : le ciel s'ouvre sous la pilule, des bancs de nuages glissent devant le Fuji et portent
// les mots ; chaque bouton est un nuage. Dessin seulement : contenu, clics et durée viennent de Banniere.qml (banniere).
import QtQuick
import Quickshell
import "EstampeKanagawa.js" as Estampe

Item {
    id: p
    objectName: "nc-kanagawa-banniere"
    required property var banniere

    // ── Ce que lit Ile.qml : un ciel de 380 de large, l'ombre et le nuage du titre qui en dépassent ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: hauteurCiel + 8
    readonly property int hauteurCiel: 68 + (banniere.boutons.length > 0 ? boutons.height + 6 : 0)

    readonly property string police: Qt.fontFamilies().includes("NC Mincho") ? "NC Mincho" : PetalePanneaux.titre
    readonly property string gras: Qt.fontFamilies().includes("NC Mincho Gras") ? "NC Mincho Gras" : police
    readonly property var bois: Estampe.encres({ papier: PetalePanneaux.papier, encre: PetalePanneaux.encre, eau: PetalePanneaux.sarcelle, rouge: PetalePanneaux.danger,
                                                 bois: PetalePanneaux.ambre, accent: PetalePanneaux.accent, filet: PetalePanneaux.filet })
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property bool photo: banniere.icone !== "" && banniere.icone === banniere.vue?.image && image.status !== Image.Error      // une vraie image : elle a son cadre
    readonly property bool deux: texte.lineCount > 1      // texte sur deux lignes : l'appli passe à droite du titre, sans l'heure
    readonly property int creux: banniere.texte === "" ? 10 : 0     // sans texte, les deux nuages au milieu du ciel
    readonly property int libre: photo ? vignette.x - 6 : 380       // où s'arrêtent les nuages

    // ── Mouvement (ms) : le ciel de 0 à 260, les nuages de 60 à 340 ; ils repartent de 0 à 150, le ciel se replie de 60 à 200 ──
    function part(t, debut, fin) { return Math.max(0, Math.min(1, (t - debut) / (fin - debut))) }
    readonly property real arrivee: banniere.entree * 430
    readonly property real depart: banniere.sortie * 360
    readonly property real ciel: (1 - Math.pow(1 - part(arrivee, 0, 260), 3)) * (1 - Math.pow(part(depart, 60, 200), 2))
    readonly property real vent: Math.pow(1 - part(arrivee, 60, 340), 3) + Math.pow(part(depart, 0, 150), 2)      // 0 : les nuages sont en place

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: p.police; font.weight: Font.DemiBold; font.pixelSize: 12
        color: p.bois.nuit; elide: Text.ElideRight
    }
    // Une planche gravée une seule fois, à la finesse de l'écran : seules sa place et son opacité bougent
    component Planche: Image { sourceSize: Qt.size(Math.round(width * p.finesse), Math.round(height * p.finesse)) }
    component Nuage: Item {
        property int cote: -1                // d'où il vient : -1 la gauche, 1 la droite
        property int forme: 1
        property string teinte: p.bois.ecume
        opacity: 1 - Math.min(1, p.vent)
        transform: Translate { x: 110 * p.vent * cote }
        Planche { anchors.fill: parent; source: Estampe.image(parent.width, parent.height, Estampe.trace(Estampe.nuage(parent.width, parent.height, parent.forme), parent.teinte)) }
    }

    // ── Le ciel et son ombre, puis le Fuji ──
    Planche {
        width: 400; height: p.hauteurCiel + 20
        opacity: Math.min(1, p.ciel * 4)
        source: Estampe.image(400, height, Estampe.ombre(16, 6, 380, p.hauteurCiel - 4, 10) + Estampe.degrade("c", [[0, p.bois.ciel[0]], [1, p.bois.fond]], 0, p.hauteurCiel)
            + `<path transform="translate(12 3)" d="${Estampe.cadre(380, p.hauteurCiel, 10, .8)}" fill="url(#c)" stroke="${p.bois.filet}"/>`)
        transform: Scale { origin.x: 202; xScale: .2 + .8 * p.ciel; yScale: .3 + .7 * p.ciel }
    }
    Item {
        x: 202 - width / 2; y: 3
        width: 380 * (.2 + .8 * p.ciel); height: p.hauteurCiel * (.3 + .7 * p.ciel)
        opacity: Math.min(1, p.ciel * 4)
        clip: true
        Planche {
            x: 12 - parent.x; width: 380; height: p.hauteurCiel
            source: Estampe.image(380, height, `<mask id="b" maskUnits="userSpaceOnUse" x="0" y="0" width="380" height="${height}"><rect x="1" y="1" width="378" height="${height - 2}" rx="9.5" fill="#fff"/></mask><g mask="url(#b)">`
                + Estampe.fuji(p.bois, "f", 303, 12, .228) + "</g>")
        }
    }

    Item {
        x: 12; y: 3; width: 380; height: p.hauteurCiel
        visible: p.vent < 1

        Rectangle {                          // l'image, encadrée comme une petite estampe
            id: vignette
            readonly property real proportion: image.implicitHeight > 0 ? Math.max(1, Math.min(1.4, image.implicitWidth / image.implicitHeight)) : 1
            visible: p.photo
            x: 370 - width; y: 8; width: Math.round(52 * proportion); height: 52
            color: p.bois.ecume
            opacity: 1 - Math.min(1, p.vent)
            transform: Translate { x: 110 * p.vent }
            Image {
                id: image
                anchors.fill: parent; anchors.margins: 2
                source: p.banniere.icone; sourceSize.height: 104; fillMode: Image.PreserveAspectCrop; clip: true
            }
        }

        Nuage {                              // qui, quand
            id: qui
            forme: 1
            x: p.deux ? Math.min(p.libre, 376) - width : 16; y: p.deux ? 7 : 3 + p.creux
            width: Math.ceil((logo.width + appli.width + (p.deux ? 26 : quand.implicitWidth + 40)) / 5) * 5; height: 20
            Item {
                id: logo
                x: 13; y: 4; width: icone.status === Image.Ready ? 18 : 0; height: 14
                Image { id: icone; width: 14; height: 14; source: p.photo ? "" : p.banniere.icone; sourceSize: Qt.size(28, 28) }
            }
            Mot { id: appli; x: 13 + logo.width; y: 2; width: Math.min(implicitWidth, p.deux ? 80 : 130); text: p.banniere.appli }
            Mot { id: quand; x: appli.x + appli.width + 8; y: 2; text: p.banniere.quand; opacity: .8; visible: !p.deux }
        }
        Nuage {                              // le titre : le grand banc, il déborde du ciel
            id: banc
            readonly property int place: (p.deux ? Math.min(p.libre, 376) - qui.width : p.libre) + 6
            forme: 2; cote: 1
            x: -12; y: p.deux ? 3 : 22 + p.creux
            width: Math.min(Math.floor(place / 5) * 5, Math.max(240, Math.ceil((titre.implicitWidth + 66) / 5) * 5)); height: 25
            Mot { id: titre; x: 40; y: 3; width: banc.width - 58; text: p.banniere.titre; font.family: p.gras; font.weight: Font.ExtraBold; font.pixelSize: 14 }
        }
        Nuage {                              // le texte
            forme: 5
            visible: p.banniere.texte !== ""
            x: 8; y: p.deux ? 29 : 46
            width: Math.min(Math.floor((p.libre - 14) / 5) * 5, Math.max(180, Math.ceil((mesure.width + 42) / 5) * 5)); height: p.deux ? 37 : 20
            Mot {
                id: texte
                x: 20; y: p.deux ? 3 : 2; width: parent.width - 36
                text: p.banniere.texte; wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 15
            }
        }
        TextMetrics { id: mesure; font: texte.font; text: p.banniere.texte }

        // ── Les boutons de la notification : un nuage chacun ──
        Flow {
            id: boutons
            // les six boutons d'une capture : les nuages se serrent plutôt que de passer à la ligne
            readonly property bool serres: rangee(false) > 368 && rangee(true) <= 368
            function rangee(serres) { return p.banniere.boutons.reduce((s, b) => s + 3 + largeur(b.text, serres), -3) }
            function largeur(t, serres) { return Math.min(368, Math.max(serres ? 30 : 40, Math.ceil((serres ? lettres.advanceWidth(t) + 12 : lettres.advanceWidth(t) * 13 / 12 + 17) / 5) * 5)) }
            x: 8; y: 68; width: 368; spacing: 3
            FontMetrics { id: lettres; font.family: p.police; font.weight: Font.DemiBold; font.pixelSize: 12 }
            Repeater {
                model: p.banniere.boutons
                Nuage {
                    id: bouton
                    required property var modelData
                    required property int index
                    forme: [6, 9, 3, 7, 4][index % 5]; cote: index < p.banniere.boutons.length / 2 ? -1 : 1
                    teinte: index % 2 ? p.bois.clair : p.bois.accent
                    width: boutons.largeur(modelData.text, boutons.serres); height: 28
                    Planche {                // sous la souris : l'écume
                        anchors.fill: parent; visible: zone.containsMouse
                        source: Estampe.image(width, height, Estampe.trace(Estampe.nuage(width, height, bouton.forme), p.bois.ecume))
                    }
                    Mot {
                        id: nom
                        x: 5; y: 1; width: parent.width - 10; height: parent.height; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        text: bouton.modelData.text; font.pixelSize: boutons.serres ? 12 : 13
                        color: Estampe.encreSur(zone.containsMouse ? p.bois.ecume : bouton.teinte, p.bois.nuit, p.bois.ecume)
                    }
                    MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: p.banniere.agir(bouton.modelData) }
                }
            }
        }
    }
}
