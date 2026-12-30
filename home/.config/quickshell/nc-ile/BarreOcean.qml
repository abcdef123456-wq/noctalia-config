// Barre du thème Océan, une pastille : un bateau à flot. À gauche il avance vers la droite, à droite vers la gauche ; au milieu, une
// barque. Trois morceaux (deux bouts gravés une fois, un milieu qui s'étire) : la coque suit son contenu sans être redessinée.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg
import "DessinOcean.js" as Mer

Item {
    id: coque
    required property var pastille
    readonly property string police: "NC Jost"
    readonly property int tailleTexte: 14
    readonly property bool proueGauche: pastille.cote !== "start"          // une proue penche, une poupe est presque droite
    readonly property bool proueDroite: pastille.cote !== "end"
    readonly property real margeDebut: proueGauche ? 12 : 2
    readonly property real margeFin: proueDroite ? 12 : 2

    readonly property string papier: Svg.mel(pastille.fondCapsule, 1, pastille.fondCapsule)            // sans transparence : une coque est pleine
    readonly property string lisse: Svg.mel(PetalePanneaux.ambre, .76, PetalePanneaux.danger)       // la bande de laiton, en haut
    readonly property string oeuvre: Svg.contraste(papier, PetalePanneaux.accent) < 1.5 ? Svg.mel(PetalePanneaux.papier, .3, papier) : Svg.mel(PetalePanneaux.accent, .34, papier)      // la peinture sous la flottaison
    readonly property color filet: pastille.teinte("outline", Couleurs.gris4)
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property int bout: 40

    function cale(v) { return Math.round((pastille.y + v) * finesse) / finesse - pastille.y }      // une ligne nette tombe juste sur les pixels

    component Morceau: Image {
        property var formes: []              // [tracé, fond] ou [tracé, "", trait, épaisseur]
        property int large: coque.bout
        y: coque.cale(-3); width: large; height: 40
        sourceSize: Qt.size(Math.round(large * coque.finesse), Math.round(40 * coque.finesse))
        source: Svg.image(large, 40, formes.map(([d, fond, trait, gros]) => `<path d="${d}" fill="${fond || "none"}" stroke="${trait || "none"}" stroke-width="${gros || 0}" stroke-linecap="round"/>`).join(""))
    }
    component Bout: Morceau {                // une proue ou une poupe, tournée vers la droite
        property bool proue: false
        formes: proue
            ? [["M0 5H4Q24 5 38 1.500Q33 22 18 38H0Z", coque.papier], ["M0 30H26.500Q23 34 18 38H0Z", coque.oeuvre], ["M38 1.500Q33 22 18 38", "", coque.filet, 1.2], ["M-3 5H4Q24 5 38 1.500", "", coque.lisse, 2.4]]
            : [["M0 5H35Q36 20 34 32Q33 38 27 38H0Z", coque.papier], ["M0 30H34.300L34 32Q33 38 27 38H0Z", coque.oeuvre], ["M35.500 5Q36.500 20 34 32Q33 38 27 38", "", coque.filet, 1.2], ["M-3 5H37", "", coque.lisse, 2.4]]
    }

    Morceau {                                // le milieu : les mêmes bandes, étirées
        x: coque.bout; large: 10; width: Math.max(0, coque.width - 2 * coque.bout)
        formes: [["M0 5H10V38H0Z", coque.papier], ["M0 30H10V38H0Z", coque.oeuvre], ["M-3 5H13", "", coque.lisse, 2.4]]
    }
    Bout { proue: coque.proueDroite; x: coque.width - coque.bout }
    Bout { proue: coque.proueGauche; x: 0; mirror: true }

    Image {                                  // la houle devant, un nombre entier de vagues, fondue aux deux bouts
        readonly property int large: Math.ceil((coque.width + 8) / 44) * 44
        anchors.horizontalCenter: parent.horizontalCenter
        y: coque.cale(26); width: large; height: 10
        sourceSize: Qt.size(Math.round(large * coque.finesse), Math.round(10 * coque.finesse))
        source: Svg.image(large, 10, Svg.degrade("h", [[0, PetalePanneaux.sarcelle, 0], [14 / large, PetalePanneaux.sarcelle], [1 - 14 / large, PetalePanneaux.sarcelle], [1, PetalePanneaux.sarcelle, 0]], 0, 0, large, 0)
            + `<path d="${Mer.vague(0, large, 5, 1.6, 22)}" fill="none" stroke="url(#h)" stroke-width="1.8"/>`)
    }
}
