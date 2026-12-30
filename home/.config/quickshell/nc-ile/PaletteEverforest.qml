// Couleurs du bois pour la barre du thème Forêt, tirées de la palette en cours (les mêmes mélanges que le lanceur). Chaînes « #rrggbb ».
import QtQuick
import "ImageSvg.js" as Svg

QtObject {
    readonly property string papier: String(PetalePanneaux.papier)
    readonly property string encre: String(PetalePanneaux.encre)
    readonly property bool nuit: PetalePanneaux.papier.hslLightness < .5
    readonly property string clair: nuit ? encre : papier
    readonly property string fonce: nuit ? papier : encre
    readonly property string ambre: nuit ? String(PetalePanneaux.ambre) : String(Qt.hsla(PetalePanneaux.ambre.hslHue, .8, .58, 1))
    readonly property string bois: Svg.mel(clair, .56, ambre)                     // le bois nu
    readonly property string brun: Svg.mel(Svg.mel(bois, .55, PetalePanneaux.couleursFond ? ambre : PetalePanneaux.boisRose), .42, "#000000")
    // L'écorce : sombre la nuit ; en mode clair, celle du bouleau, pour que l'encre de la barre s'y lise
    readonly property string ecorce: nuit ? Svg.mel(brun, .6, fonce) : Svg.mel(bois, .22, clair)
    readonly property string creux: nuit ? Svg.mel(fonce, .42, "#000000") : Svg.mel(brun, .7, clair)
    // Une bûche de cette couleur : éclairée par le dessus, dans l'ombre dessous
    function buche(corps, sillon) {
        return { ecorce: corps, dessus: Svg.mel(corps, .84, nuit ? bois : "#ffffff"), dessous: Svg.mel(corps, .66, nuit ? "#000000" : brun), sillon: sillon,
                 coupe: Svg.mel(bois, .84, brun), cerne: Svg.mel(bois, .42, brun) }
    }
    readonly property string mousse: nuit ? String(PetalePanneaux.accent) : Svg.mel(PetalePanneaux.accent, .7, clair)
    readonly property string mousse1: Svg.mel(mousse, .42, fonce)
    readonly property string mousse2: Svg.mel(mousse, .68, fonce)
    // Ce qui s'écrit sur l'écorce, en plus de l'encre : 4,5:1 au moins
    readonly property string sec: Svg.lisible(PetalePanneaux.secondaire, ecorce, encre, 4.5)
    readonly property string alerte: Svg.lisible(PetalePanneaux.danger, ecorce, encre, 4.5)
    readonly property string danger: String(PetalePanneaux.danger)
    readonly property string police: PetalePanneaux.titre
}
