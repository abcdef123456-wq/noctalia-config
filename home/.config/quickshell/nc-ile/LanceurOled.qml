// Lanceur du thème Noir pur, « la fente » : une plaque de vrai noir tombe de la pilule, sauf une fente à la hauteur du
// choix, où passe la lumière du bureau. Rien à montrer : la fente se referme en un filet.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import "ThemeAgents.js" as Teintes

LanceurRangs {
    id: p
    largeur: 600; tete: 66; ligne: 50; bas: 14
    hauteurRien: 82; texteReponse: aideLongue.implicitHeight + 46
    sansChoix: rien ? 74 : 65                    // le filet : au-dessus de « Rien pour… », ou sous la saisie

    // ── Ce que lit Recherche.qml, avec les tailles de LanceurRangs ──
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: police, weight: Font.Medium, pixelSize: 23 })
    readonly property color encreInvite: sec
    readonly property Component curseur: Item {
        width: 4; visible: p.lanceur.actif && p.lanceur.q !== ""
        Rectangle { x: 1; y: 2; width: 2; height: parent.height - 4; color: p.accent }
    }

    readonly property color noir: "#000000"      // toujours éteint, quel que soit le fond : seule la lumière change de couleur
    readonly property color encre: Teintes.lisible(PetalePanneaux.encre, noir, "#ffffff")
    readonly property color sec: Teintes.lisible(PetalePanneaux.secondaire, noir, encre)
    readonly property color accent: Teintes.lisible(PetalePanneaux.accent, noir, encre)
    readonly property color danger: Teintes.lisible(PetalePanneaux.danger, noir, encre)
    readonly property color lumiere: lanceur.confirmer >= 0 ? danger : accent.hslSaturation < .12 ? "#ffffff" : Qt.tint(accent, "#7affffff")
    readonly property string police: PetalePanneaux.corps
    readonly property int textes: 58
    FontMetrics { id: mesure; font.family: p.police; font.pixelSize: 13 }

    // Le gris selon la distance au choix : à .52, l'encre garde 5:1 sur le noir
    readonly property var clartes: [1, .66, .60, .55, .52]
    function clarte(loin) {
        const i = Math.min(3, Math.floor(loin))
        return clartes[i] + (clartes[i + 1] - clartes[i]) * Math.min(1, loin - i)
    }

    // La fente : un filet qui descend de la pilule, puis s'ouvre
    readonly property real trait: lanceur.hauteurPilule / echelle / 2 * (1 - ouvert) + choix * ouvert
    readonly property real fente: ligne * eclat * doux(bout(t, .35, 1))

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: p.police; font.pixelSize: 13
        color: p.encre; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }
    component Bouton: Rectangle {
        id: bouton
        property string texte
        property bool plein: false
        signal clic()
        width: motBouton.implicitWidth + 22; height: 28; radius: 5
        color: plein ? p.danger : p.noir
        border.width: plein ? 0 : 1; border.color: Qt.tint(p.noir, Qt.alpha(p.sec, .62))
        Mot { id: motBouton; anchors.centerIn: parent; text: bouton.texte; font.weight: Font.DemiBold; color: bouton.plein ? p.noir : p.encre }
        Rectangle { anchors.fill: parent; radius: 5; color: p.encre; opacity: zoneBouton.pressed ? .3 : zoneBouton.containsMouse ? .16 : 0 }
        MouseArea { id: zoneBouton; anchors.fill: parent; hoverEnabled: true; onClicked: bouton.clic() }
    }
    component Filet: Rectangle {
        width: p.largeur; height: 1.5
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.alpha(p.lumiere, .25) }
            GradientStop { position: .28; color: Qt.alpha(p.lumiere, .95) }
            GradientStop { position: .72; color: Qt.alpha(p.lumiere, .95) }
            GradientStop { position: 1; color: Qt.alpha(p.lumiere, .25) }
        }
    }

    Item {
        width: p.largeur
        scale: p.echelle; transformOrigin: Item.TopLeft

        // ── Les deux lames noires et la fente entre elles, de la taille de la pilule à la leur. Aucun texte dedans ──
        Item {
            id: plaque
            readonly property real haut: Math.max(0, p.trait - p.fente / 2)
            readonly property real basFente: Math.min(p.hauteur, p.trait + p.fente / 2)
            readonly property real coins: Math.max(0, Math.min(5, 5 - p.hauteur + basFente))
            width: p.largeur
            transform: Scale { origin.x: p.largeur / 2; xScale: p.enLargeur; yScale: p.enHauteur }
            Rectangle {
                width: p.largeur; height: plaque.haut; color: p.noir
                topLeftRadius: 5; topRightRadius: 5; bottomLeftRadius: plaque.coins; bottomRightRadius: plaque.coins
            }
            Rectangle {
                y: plaque.basFente; width: p.largeur; height: p.hauteur - y; color: p.noir
                bottomLeftRadius: 5; bottomRightRadius: 5
            }
            Rectangle {                          // le bureau, assombri là où passe le texte, à nu aux deux bouts
                y: plaque.haut; width: p.largeur; height: plaque.basFente - y
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: .035; color: "#a8000000" }
                    GradientStop { position: .965; color: "#a8000000" }
                    GradientStop { position: 1; color: "transparent" }
                }
            }
            Filet { y: plaque.haut - .75 }
            Filet { y: plaque.basFente - .75; visible: p.fente > 0 }
        }

        // ── Saisie et espaces, sur la même ligne ──
        Item {
            x: p.retrait; width: p.largeur; height: p.tete
            opacity: p.bout(p.t, .08, .35)
            Ico { x: 22; y: 22; width: 22; height: 22; nom: "search"; taille: 21; color: p.sec }
            Rectangle { x: p.textes - 4; y: 22; width: 2; height: 22; color: p.accent; visible: p.lanceur.actif && p.lanceur.q === "" }      // devant l'invite, pas dessus
            Item { id: saisie; x: p.textes; y: 14; width: noms.x - x - 14; height: 38 }
            Row {
                id: noms
                objectName: "nc-lanceur-onglets"
                anchors.right: parent.right; anchors.rightMargin: 13
                y: 17
                transform: Translate { x: -2 * p.retrait }
                Repeater {
                    model: p.lanceur.espaces
                    Mot {
                        id: onglet
                        required property string modelData
                        readonly property bool actif: modelData === p.lanceur.espace
                        objectName: "nc-lanceur-onglet-" + modelData
                        leftPadding: 11; rightPadding: 11; height: 34
                        text: p.nomEspace(modelData); font.weight: actif ? Font.DemiBold : Font.Normal
                        color: actif || zoneOnglet.containsMouse ? p.encre : p.sec
                        MouseArea { id: zoneOnglet; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                    }
                }
            }
        }

        // ── Rien trouvé : une phrase, et quoi faire ──
        Column {
            x: p.textes; y: 86; width: p.largeur - x - 24; spacing: 3
            visible: p.rien
            opacity: p.bout(p.hauteur, p.tete + 40, p.tete + 82)
            Mot { width: parent.width; text: p.phraseRien; font.pixelSize: 18; font.weight: Font.DemiBold }
            Mot { width: parent.width; text: p.conseilRien; color: p.sec }
        }

        // ── La réponse de l'aide, avant les résultats ──
        Item {
            objectName: "nc-spotlight-reponse"
            visible: p.lanceur.reponse !== ""
            opacity: p.bout(p.t, .3, .6)
            y: p.tete; width: p.largeur; height: p.hauteurReponse
            Ico { x: 22; y: 4; width: 22; nom: "menu_book"; taille: 20; color: p.sec }
            Mot { x: p.textes; y: 6; width: p.largeur - x - 24; text: p.lanceur.titreReponse; font.weight: Font.DemiBold; color: p.sec }
            Flickable {
                x: p.textes; y: 28; width: p.largeur - x - 24; height: p.hauteurReponse - 42
                contentHeight: aideLongue.implicitHeight; clip: true
                boundsBehavior: Flickable.StopAtBounds
                Mot { id: aideLongue; width: parent.width; text: p.lanceur.reponse; font.pixelSize: 14; wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeight: 1.15 }
            }
        }

        // ── Les résultats ──
        Item {
            y: p.tete + p.hauteurReponse; width: p.largeur; height: p.rangs * p.ligne
            clip: p.nombre > p.rangs
            MouseArea {                          // la molette, quand la liste déborde
                property real cumul: 0
                anchors.fill: parent; acceptedButtons: Qt.NoButton
                enabled: p.nombre > p.rangs
                onWheel: e => {
                    cumul += e.angleDelta.y
                    const crans = Math.trunc(cumul / 120)
                    cumul -= crans * 120
                    p.lanceur.sel = Math.max(0, Math.min(p.nombre - 1, p.lanceur.sel - crans))
                }
            }
            Item {
                x: p.retrait; y: -p.defile * p.ligne
                Repeater {
                    model: p.lanceur.resultats
                    Item {
                        id: rangee
                        required property var modelData
                        required property int index
                        readonly property bool choisi: index === p.lanceur.sel
                        readonly property bool confirme: index === p.lanceur.confirmer
                        readonly property string consigne: p.consigne(modelData)
                        readonly property real loin: Math.min(4, Math.abs(index - p.defile - p.rangChoix))
                        readonly property real grandeur: 1 - .22 * Math.min(1, loin)       // le nom grandit quand la fente arrive
                        readonly property color encre: choisi ? "#ffffff" : p.encre
                        y: index * p.ligne; width: p.largeur; height: p.ligne
                        visible: index > p.defile - 1 && index < p.defile + p.rangs
                        opacity: p.paru(index - p.premier)

                        LanceurZone { id: zone; x: 8; width: p.largeur - 16; height: p.ligne; lanceur: p.lanceur; rang: rangee.index }

                        Item {
                            width: p.largeur; height: p.ligne
                            opacity: p.clarte(rangee.loin)
                            Item {
                                x: 21; y: 13; width: 24; height: 24
                                scale: .5 + rangee.grandeur / 2
                                Image {
                                    id: icone
                                    anchors.fill: parent
                                    source: (rangee.modelData.icone || "").toLowerCase().endsWith(".jxl") ? "" : (rangee.modelData.icone || "")
                                    sourceSize: Qt.size(48, 48); visible: status === Image.Ready
                                }
                                Ico { anchors.fill: parent; visible: !icone.visible && !rangee.modelData.emoji; nom: rangee.modelData.glyphe || "search"; taille: 22; color: rangee.confirme ? p.danger : rangee.encre }
                                Mot { objectName: "nc-spotlight-emoji"; anchors.centerIn: parent; visible: !!rangee.modelData.emoji; text: rangee.modelData.emoji || ""; font.pixelSize: 20 }
                            }
                            Mot {
                                objectName: rangee.confirme ? "nc-spotlight-confirmation" : ""
                                x: p.textes; height: p.ligne
                                width: (rangee.confirme ? actions.x : aDroite.x) - 14 - x
                                scale: rangee.confirme ? 1 : rangee.grandeur; transformOrigin: Item.Left
                                text: rangee.confirme ? rangee.modelData.suppr.libelle : rangee.modelData.titre; color: rangee.encre
                                font.pixelSize: rangee.confirme ? 14 : 21; font.weight: rangee.choisi ? Font.DemiBold : Font.Normal
                                wrapMode: rangee.confirme ? Text.Wrap : Text.NoWrap; maximumLineCount: rangee.confirme ? 2 : 1
                            }
                            Column {             // la description ; sous elle, ce que font les touches sur la ligne choisie
                                id: aDroite
                                anchors.right: parent.right; anchors.rightMargin: 24 + (moins.visible ? 30 : 0)
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !rangee.confirme
                                width: Math.min(236, 2 + Math.max(mesure.advanceWidth(rangee.modelData.sous || ""), rangee.choisi ? mesure.advanceWidth(rangee.consigne) : 0)); spacing: 1
                                transform: Translate { x: -2 * p.retrait }
                                Mot { width: parent.width; horizontalAlignment: Text.AlignRight; visible: text !== ""; text: rangee.modelData.sous || ""; color: rangee.encre }
                                Mot { width: parent.width; horizontalAlignment: Text.AlignRight; visible: rangee.choisi && text !== ""; text: rangee.consigne; font.pixelSize: 12; color: p.encre }
                            }
                        }
                        Rectangle {              // la suppression à la souris, sur les résultats qui en ont une
                            id: moins
                            objectName: "nc-spotlight-moins"
                            visible: !!rangee.modelData.suppr && !rangee.confirme && (rangee.choisi || zone.containsMouse || zoneMoins.containsMouse)
                            anchors.right: parent.right; anchors.rightMargin: 20; y: 13
                            width: 24; height: 24; radius: 5
                            color: zoneMoins.containsMouse ? p.danger : p.noir
                            Ico { anchors.centerIn: parent; nom: "delete"; taille: 15; color: zoneMoins.containsMouse ? p.noir : p.encre }
                            MouseArea { id: zoneMoins; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(rangee.index) }
                        }
                        Row {
                            id: actions
                            visible: rangee.confirme
                            anchors.right: parent.right; anchors.rightMargin: 24; y: 11; spacing: 8
                            Bouton { texte: Reglages.t("Annuler", "Cancel"); onClic: p.lanceur.echap() }
                            Bouton { texte: Reglages.t("Supprimer", "Delete"); plein: true; onClic: p.lanceur.valider(rangee.index, false) }
                        }
                    }
                }
            }
        }
    }
}
