// Demande de Claude Code (nc-claude) : l'île s'étire en bannière, comme coucou. Autoriser une commande (une fois,
// toujours, ou refuser), ou choisir la réponse à une question ; « Terminal » : y répondre dans le terminal de Claude
// (il passe au premier plan). Aussi en haut de la page Claude de l'île.
// Autoriser n'est possible qu'une fois la FIN du texte affichée : plus long que la carte, il défile (« La suite ») ; trop
// long pour l'île (nc-claude : coupe), la carte le dit et renvoie au terminal.
import QtQuick

Item {
    id: d
    property var vue: null                                // la demande reste dessinée pendant que l'île se referme
    property var demandeForcee: null
    readonly property var dem: demandeForcee !== null ? demandeForcee : Agents.demande
    onDemChanged: if (dem) vue = dem
    Component.onCompleted: vue = dem
    readonly property bool question: vue !== null && vue.genre === "question"
    readonly property color teinte: (Agents.ias[vue && vue.agent ? vue.agent : "claude"] || Agents.ias.claude).couleur
    implicitHeight: question ? 78 + 40 * Math.ceil((vue.options || []).length / 2)
        : 146 + Math.ceil((lignes - 1) * ligne + titre.implicitHeight * (1 - 1 / Math.max(1, titre.lineCount)))
    readonly property bool coupee: vue !== null && vue.coupe === true
    readonly property real ligne: det.implicitHeight / Math.max(1, det.lineCount)
    readonly property int lignes: Math.max(1, Math.min(det.lineCount, 10))      // au-delà, le texte défile
    readonly property bool finVisible: zone.width > 0 && zone.contentY + zone.height >= zone.contentHeight - 1
    // Fin affichée depuis un instant : un double clic sur « La suite », ou la demande suivante arrivée sous le pointeur,
    // n'autorise rien
    property bool lu: false
    onFinVisibleChanged: if (!finVisible) lu = false
    readonly property string ident: vue ? String(vue.id) : ""
    onIdentChanged: { lu = false; zone.positionner(0) }
    Timer { interval: 600; running: d.finVisible && !d.lu; onTriggered: d.lu = true }

    component Bouton: Rectangle {
        property string texte: ""
        property color teinte: Agents.couleur
        property bool principal: false
        signal clic()
        width: Math.max(86, lb.implicitWidth + 28); height: 32; radius: Couleurs.rayon(16, width, height)
        color: principal ? (zb.containsMouse ? Qt.lighter(teinte, 1.12) : teinte)
                         : (zb.containsMouse ? Couleurs.gris4 : Couleurs.gris2)
        opacity: enabled ? 1 : 0.45
        scale: ressort.valeur
        Ressort { id: ressort; cible: zb.pressed ? 0.94 : 1; raideur: 6; amorti: 0.4 }
        Texte { id: lb; anchors.centerIn: parent; text: parent.texte; font.pixelSize: 13; font.weight: Font.DemiBold
                color: parent.principal ? "#ffffff" : Couleurs.texte; width: Math.min(implicitWidth, 180) }
        MouseArea { id: zb; anchors.fill: parent; hoverEnabled: true; onClicked: parent.clic() }
    }
    function choisir(c) { if (vue) Agents.repondre(vue.id, c) }
    function auTerminal() { if (vue) { Agents.repondre(vue.id, "terminal"); Agents.allerTerminal(vue.terminal) } }

    // En-tête : étincelle, « Claude Code · projet », bouton Terminal
    Row {
        id: tete
        x: 18; y: 14; spacing: 8
        Etincelle { anchors.verticalCenter: parent.verticalCenter; taille: 16; agent: d.vue && d.vue.agent ? d.vue.agent : "claude" }
        Texte { anchors.verticalCenter: parent.verticalCenter; secondaire: true; font.pixelSize: 12
                text: (Agents.ias[d.vue && d.vue.agent ? d.vue.agent : "claude"] || Agents.ias.claude).titre + " · " + (d.vue ? d.vue.projet : "")
                width: Math.min(implicitWidth, d.width - 170) }
    }
    Rectangle {
        anchors.right: parent.right; anchors.rightMargin: 16; y: 10
        width: rt.implicitWidth + 30; height: 24; radius: Couleurs.rayon(12, width, height)
        color: zt.containsMouse ? Couleurs.gris4 : Couleurs.gris2
        Row {
            id: rt; anchors.centerIn: parent; spacing: 4
            Ico { anchors.verticalCenter: parent.verticalCenter; nom: "terminal"; taille: 14 }
            Texte { anchors.verticalCenter: parent.verticalCenter; text: "Terminal"; font.pixelSize: 12 }
        }
        MouseArea { id: zt; anchors.fill: parent; hoverEnabled: true; onClicked: d.auTerminal() }
    }

    Column {
        x: 18; y: 40; width: d.width - 36; spacing: 8
        Texte { id: titre; width: parent.width; font.pixelSize: 14; font.weight: Font.DemiBold
                text: d.vue ? d.vue.titre + (d.coupee ? Reglages.t(" · texte trop long, coupé ici", " · text too long, cut here") : "") : ""
                wrapMode: Text.Wrap; maximumLineCount: 2 }
        // Commande ou fichier concerné, en police de terminal : en entier, sur la hauteur que donne l'île
        Rectangle {
            visible: !d.question && d.vue !== null && (d.vue.detail || "") !== ""
            width: parent.width; height: zone.height + 12; radius: Couleurs.rayon(9, width, height); color: Couleurs.gris2
            Defilement {
                id: zone
                objectName: "nc-demande-zone"
                x: 10; y: 6; width: parent.width - 20
                height: Math.max(d.ligne, d.lignes * d.ligne - Math.max(0, d.implicitHeight - d.height))
                contentHeight: det.implicitHeight
                interactive: contentHeight > height
                Text {
                    id: det
                    objectName: "nc-demande-detail"
                    width: zone.width
                    text: d.vue ? (d.vue.detail || "") : ""
                    textFormat: Text.PlainText
                    font.family: "monospace"; font.pixelSize: 12; color: Couleurs.texteDoux
                    wrapMode: Text.Wrap
                }
            }
            Rectangle {                                    // où l'on en est, dès que le texte dépasse
                visible: zone.interactive
                x: parent.width - 6; width: 3; radius: Couleurs.rayon(1.5, width, height); color: Couleurs.texteSec
                y: 6 + zone.visibleArea.yPosition * zone.height; height: Math.max(8, zone.visibleArea.heightRatio * zone.height)
            }
        }
        // Permission : Refuser · Toujours · Autoriser (ou lire la suite, ou le terminal si le texte est coupé)
        Row {
            visible: !d.question
            anchors.right: parent.right; spacing: 8
            Bouton { objectName: "nc-demande-refuser"; texte: Reglages.t("Refuser", "Deny"); onClic: d.choisir("non") }
            Bouton { objectName: "nc-demande-toujours"; texte: Reglages.t("Toujours", "Always"); enabled: d.lu
                     visible: d.vue !== null && d.vue.toujours === true && !d.coupee; onClic: d.choisir("toujours") }
            Bouton {
                objectName: "nc-demande-principal"
                principal: true; teinte: d.teinte
                enabled: d.coupee || !d.finVisible || d.lu
                texte: d.coupee ? Reglages.t("Répondre au terminal", "Answer in terminal")
                    : d.finVisible ? Reglages.t("Autoriser", "Allow") : Reglages.t("La suite", "Read on")
                onClic: d.coupee ? d.auTerminal() : d.lu ? d.choisir("oui")
                    : zone.positionner(zone.contentY + Math.max(1, Math.floor(zone.height / d.ligne)) * d.ligne)      // par lignes entières
            }
        }
        // Question : un bouton par réponse
        Flow {
            visible: d.question
            width: parent.width; spacing: 8
            Repeater {
                model: d.question ? d.vue.options : []
                Bouton { required property string modelData; texte: modelData; width: (d.width - 36 - 8) / 2; onClic: d.choisir("choix:" + modelData) }
            }
        }
    }
}
