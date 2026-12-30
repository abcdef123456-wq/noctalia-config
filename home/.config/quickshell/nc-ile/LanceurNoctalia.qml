// Lanceur du thème Noctalia, « la lune qui choisit » : le petit disque de la pilule est la seule lumière. Il quitte la
// pilule, qui s'ouvre en panneau, et se pose devant le résultat choisi ; les autres baissent un peu avec la distance.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import QtQuick.Shapes
import "ThemeAgents.js" as Teintes

LanceurRangs {
    id: p
    largeur: 500; tete: 69; ligne: 44; bas: 10; autourX: 40; autourY: 26
    hauteurRien: 68; texteReponse: aideLongue.implicitHeight + 38
    sansChoix: rien ? 86 : 34                    // devant « Rien pour… », ou devant la saisie

    // ── Ce que lit Recherche.qml, avec les tailles de LanceurRangs ──
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: police, weight: Font.Medium, pixelSize: 20 })
    readonly property color encreInvite: sec
    readonly property Component curseur: Item {
        width: 4; visible: p.lanceur.actif && p.lanceur.q !== ""
        Rectangle { x: 1; y: 2; width: 2; height: parent.height - 4; radius: 1; color: p.accent }
    }

    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property color danger: PetalePanneaux.danger
    readonly property bool jour: papier.hslLightness > .5
    readonly property string police: PetalePanneaux.corps

    // La lumière baisse avec la distance au choix (0, 1, 2, 3, 4 rangs), jamais sous 4,5:1
    function doser(couleur, doses) {
        const sur = Teintes.melanger(accent, .06, papier)
        return doses.map(d => { while (d < 1 && Teintes.contraste(Teintes.melanger(couleur, d, sur), sur) < 4.6) d += .02; return Math.min(1, d) })
    }
    readonly property var clartesNom: doser(encre, [1, .91, .82, .74, .70])
    readonly property var clartesSous: doser(sec, [1, .94, .87, .80, .74])
    function clarte(doses, loin) {
        const i = Math.min(3, Math.floor(loin))
        return doses[i] + (doses[i + 1] - doses[i]) * Math.min(1, loin - i)
    }

    readonly property int textes: 78
    FontMetrics { id: mesure; font.family: p.police; font.pixelSize: 15; font.weight: Font.DemiBold }
    // Les descriptions s'alignent juste après le plus long des noms
    readonly property int colonne: Math.min(286, lanceur.resultats.reduce((l, c) => Math.max(l, textes + 22 + mesure.advanceWidth(c.titre)), 186))
    readonly property real leve: bout(t, .3, .9)         // la lumière
    readonly property real trajet: doux(bout(t, .1, 1))  // le disque, de la pilule à sa place

    // La lueur garde son tracé pendant que le panneau change de hauteur : le plus grand des deux
    property int hauteurVue: tete
    onHauteurChanged: if (hauteur === hauteurPanneau) hauteurVue = hauteurPanneau
    readonly property int hauteurLueur: Math.max(hauteurVue, hauteurPanneau)
    component Lueur: Shape {
        id: forme
        property real centre
        property string trace
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: 22; centerY: forme.centre; centerRadius: 190; focalX: centerX; focalY: centerY
                GradientStop { position: 0; color: Qt.alpha(p.accent, .30) }
                GradientStop { position: .22; color: Qt.alpha(p.accent, .17) }
                GradientStop { position: .45; color: Qt.alpha(p.accent, .08) }
                GradientStop { position: .7; color: Qt.alpha(p.accent, .025) }
                GradientStop { position: 1; color: Qt.alpha(p.accent, 0) }
            }
            PathSvg { path: forme.trace }
        }
    }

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
        width: motBouton.implicitWidth + 24; height: 28; radius: 14
        color: plein ? p.danger : "transparent"
        border.width: plein ? 0 : 1; border.color: Qt.tint(p.papier, Qt.alpha(p.sec, .45))
        Mot { id: motBouton; anchors.centerIn: parent; text: bouton.texte; font.weight: Font.DemiBold; color: bouton.plein ? p.papier : p.encre }
        Rectangle { anchors.fill: parent; radius: 14; color: p.encre; opacity: zoneBouton.pressed ? .18 : zoneBouton.containsMouse ? .09 : 0 }
        MouseArea { id: zoneBouton; anchors.fill: parent; hoverEnabled: true; onClicked: bouton.clic() }
    }

    Item {
        x: 20 * p.echelle; width: p.largeur
        scale: p.echelle; transformOrigin: Item.TopLeft

        // ── Le panneau : la pilule qui s'ouvre (elle reste dessous le temps qu'il paraisse). Il ne contient aucun texte ──
        Rectangle {
            x: (p.largeur - width) / 2; width: p.lanceur.largeurPilule / p.echelle; height: p.lanceur.hauteurPilule / p.echelle; radius: height / 2
            color: p.papier; border.width: 1; border.color: fond.border.color
            visible: p.t < .12
        }
        Item {
            width: p.largeur
            opacity: p.bout(p.t, 0, .12)
            transform: Scale {
                origin.x: p.largeur / 2
                xScale: p.enLargeur
                yScale: p.enHauteur
            }
            OmbreSakura {
                x: 6; y: 10; width: p.largeur - 12; height: p.hauteurPanneau - 6
                flou: 15; force: .42; rayon: 22
                opacity: p.bout(p.t, .3, 1)
                transform: Scale { yScale: p.hauteur / p.hauteurPanneau }
            }
            Rectangle {
                id: fond
                width: p.largeur; height: p.hauteur; radius: 22
                color: p.papier
                border.width: 1; border.color: Qt.tint(PetalePanneaux.filet, Qt.alpha(p.accent, .20))
            }
            Repeater {                           // la lueur du disque, une par rang : seule leur opacité change
                model: p.rangs
                Item {
                    id: lueur
                    required property int index
                    readonly property real milieu: p.tete + p.hauteurReponse + (index + .5) * p.ligne
                    opacity: p.leve * p.eclat * Math.max(0, 1 - Math.abs(index - p.rangChoix))
                    visible: opacity > 0
                    Lueur { centre: lueur.milieu; trace: `M0 22A22 22 0 0 1 22 0H212V${lueur.milieu}H0Z` }
                    Lueur {                      // sous le disque, elle se tasse et s'étire avec le bas du panneau
                        centre: lueur.milieu; trace: `M0 ${lueur.milieu}H212V${p.hauteurLueur}H22A22 22 0 0 1 0 ${p.hauteurLueur - 22}Z`
                        transform: Scale { origin.y: lueur.milieu; yScale: p.bout(p.hauteur, lueur.milieu, p.hauteurLueur) }
                    }
                }
            }
        }
        Rectangle {                              // le rai de lumière sur la ligne choisie
            x: 8; y: p.choix - p.ligne / 2; width: p.largeur - 16; height: p.ligne; radius: 12
            opacity: p.leve * p.eclat; visible: opacity > 0
            transform: Scale { origin.x: p.largeur / 2 - 8; xScale: p.enLargeur }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(p.lanceur.confirmer >= 0 ? p.danger : p.accent, .26) }
                GradientStop { position: 1; color: Qt.alpha(p.lanceur.confirmer >= 0 ? p.danger : p.accent, .05) }
            }
        }

        // ── Saisie et espaces, sur la même ligne ──
        Item {
            x: p.retrait; width: p.largeur; height: p.tete
            opacity: p.bout(p.t, .08, .35)
            Ico { x: 44; y: 24; width: 20; height: 20; nom: "search"; taille: 20; color: p.sec }
            Rectangle { x: p.textes - 4; y: 24; width: 2; height: 20; radius: 1; color: p.accent; visible: p.lanceur.actif && p.lanceur.q === "" }      // devant l'invite, pas dessus
            Item { id: saisie; x: p.textes; y: 16; width: noms.x - x - 14; height: 36 }
            Row {
                id: noms
                objectName: "nc-lanceur-onglets"
                anchors.right: parent.right; anchors.rightMargin: 15
                y: 18
                transform: Translate { x: -2 * p.retrait }
                Repeater {
                    model: p.lanceur.espaces
                    Mot {
                        id: onglet
                        required property string modelData
                        readonly property bool actif: modelData === p.lanceur.espace
                        objectName: "nc-lanceur-onglet-" + modelData
                        leftPadding: 9; rightPadding: 9; height: 34
                        text: p.nomEspace(modelData); font.weight: actif ? Font.DemiBold : Font.Normal
                        color: actif || zoneOnglet.containsMouse ? p.encre : p.sec
                        MouseArea { id: zoneOnglet; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                    }
                }
            }
        }

        // ── Rien trouvé : une phrase, et quoi faire ──
        Column {
            x: p.textes; y: 75; width: p.largeur - x - 24; spacing: 3
            visible: p.rien
            opacity: p.bout(p.hauteur, p.tete + 30, p.tete + 68)
            Mot { width: parent.width; text: p.phraseRien; font.pixelSize: 15; font.weight: Font.DemiBold }
            Mot { width: parent.width; color: p.sec; text: p.conseilRien }
        }

        // ── La réponse de l'aide, avant les résultats ──
        Item {
            objectName: "nc-spotlight-reponse"
            visible: p.lanceur.reponse !== ""
            y: p.tete; width: p.largeur; height: p.hauteurReponse
            Ico { x: 43; y: 0; width: 22; nom: "menu_book"; taille: 20; color: p.sec }
            Mot { x: p.textes; y: 1; width: p.largeur - x - 24; text: p.lanceur.titreReponse; font.weight: Font.DemiBold; color: p.sec }
            Flickable {
                x: p.textes; y: 22; width: p.largeur - x - 24; height: p.hauteurReponse - 32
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
                        readonly property int rang: index - p.premier
                        readonly property real loin: Math.min(4, Math.abs(index - p.defile - p.rangChoix))
                        y: index * p.ligne; width: p.largeur; height: p.ligne
                        visible: index > p.defile - 1 && index < p.defile + p.rangs
                        opacity: p.paru(rang)

                        LanceurZone { id: zone; x: 8; width: p.largeur - 16; height: p.ligne; lanceur: p.lanceur; rang: rangee.index }

                        Item {
                            x: 43; y: 11; width: 22; height: 22
                            opacity: p.clarte(p.clartesSous, rangee.loin)
                            Image {
                                id: icone
                                anchors.fill: parent
                                source: (rangee.modelData.icone || "").toLowerCase().endsWith(".jxl") ? "" : (rangee.modelData.icone || "")
                                sourceSize: Qt.size(44, 44); visible: status === Image.Ready
                            }
                            Ico { anchors.fill: parent; visible: !icone.visible && !rangee.modelData.emoji; nom: rangee.modelData.glyphe || "search"; taille: 21; plein: false
                                  color: rangee.confirme ? p.danger : rangee.choisi ? Qt.tint(p.accent, Qt.alpha(p.encre, .3)) : p.sec }
                            Mot { objectName: "nc-spotlight-emoji"; anchors.centerIn: parent; visible: !!rangee.modelData.emoji; text: rangee.modelData.emoji || ""; font.pixelSize: 19 }
                        }
                        Mot {
                            objectName: rangee.confirme ? "nc-spotlight-confirmation" : ""
                            x: p.textes; height: p.ligne
                            width: (rangee.confirme ? actions.x - 12 : sous.text ? p.colonne - 14 : aDroite.x - 12) - x
                            opacity: p.clarte(p.clartesNom, rangee.loin)
                            text: rangee.confirme ? rangee.modelData.suppr.libelle : rangee.modelData.titre
                            font.pixelSize: rangee.confirme ? 14 : 15; font.weight: rangee.choisi ? Font.DemiBold : Font.Medium
                            wrapMode: rangee.confirme ? Text.Wrap : Text.NoWrap; maximumLineCount: rangee.confirme ? 2 : 1
                        }
                        Mot {
                            id: sous
                            x: p.colonne; height: p.ligne; width: Math.max(0, (rangee.choisi || moins.visible ? aDroite.x - 12 : p.largeur - 24) - x)
                            visible: !rangee.confirme && width > 40
                            opacity: p.clarte(p.clartesSous, rangee.loin)
                            text: rangee.modelData.sous || ""
                            color: rangee.choisi ? Qt.tint(p.sec, Qt.alpha(p.encre, .35)) : p.sec
                        }
                        Item {                   // ce que fait Entrée, à droite de la ligne choisie
                            id: aDroite
                            anchors.right: parent.right; anchors.rightMargin: 24 + (moins.visible ? 30 : 0)
                            width: rangee.consigne ? Math.min(190, aide.implicitWidth) : 17; height: p.ligne
                            opacity: rangee.confirme ? 0 : Math.max(0, 1 - 2 * rangee.loin); visible: opacity > 0
                            transform: Translate { x: -2 * p.retrait }
                            Mot { id: aide; width: parent.width; height: p.ligne; text: rangee.consigne; font.pixelSize: 12; color: sous.color }
                            Ico { visible: !rangee.consigne; anchors.fill: parent; nom: "keyboard_return"; taille: 17; color: sous.color }
                        }
                        Rectangle {              // la suppression à la souris, sur les résultats qui en ont une
                            id: moins
                            objectName: "nc-spotlight-moins"
                            visible: !!rangee.modelData.suppr && !rangee.confirme && (rangee.choisi || zone.containsMouse || zoneMoins.containsMouse)
                            anchors.right: parent.right; anchors.rightMargin: 18; y: 10
                            width: 24; height: 24; radius: 12
                            color: zoneMoins.containsMouse ? p.danger : Qt.alpha(p.encre, .10)
                            Ico { anchors.centerIn: parent; nom: "delete"; taille: 15; color: zoneMoins.containsMouse ? p.papier : p.encre }
                            MouseArea { id: zoneMoins; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(rangee.index) }
                        }
                        Row {
                            id: actions
                            visible: rangee.confirme
                            anchors.right: parent.right; anchors.rightMargin: 18; y: 8; spacing: 8
                            Bouton { texte: Reglages.t("Annuler", "Cancel"); onClic: p.lanceur.echap() }
                            Bouton { texte: Reglages.t("Supprimer", "Delete"); plein: true; onClic: p.lanceur.valider(rangee.index, false) }
                        }
                    }
                }
            }
        }

        // ── Le disque de la pilule ; éteint, comme à la nouvelle lune, quand il n'y a rien ──
        Item {
            readonly property real departX: (p.largeur - p.lanceur.largeurPilule / p.echelle) / 2 + 19.5
            x: departX + (27 - departX) * p.doux(p.bout(p.t, 0, .6))
            y: p.lanceur.hauteurPilule / p.echelle / 2 * (1 - p.trajet) + p.choix * p.trajet
            Rectangle { x: -11; y: -11; width: 22; height: 22; radius: 11; color: p.accent; opacity: p.rien ? 0 : .28 * p.leve }
            Rectangle { x: -5; y: -5; width: 10; height: 10; radius: 5; visible: !p.rien; color: p.jour ? p.accent : Qt.tint(p.accent, Qt.alpha(p.encre, .72)) }
            Rectangle { x: -6; y: -6; width: 12; height: 12; radius: 6; visible: p.rien; color: "transparent"; border.width: 1.5; border.color: p.sec }
        }
    }
}
