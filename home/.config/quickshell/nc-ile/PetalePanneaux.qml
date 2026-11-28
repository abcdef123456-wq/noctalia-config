pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property bool roseAube: Couleurs.themeActif === "rose-aube"
    readonly property bool actif: roseAube || Couleurs.themeActif === "sakura"
    readonly property color papier: roseAube ? "#fffaf3" : "#fff8f5"
    readonly property color rose: roseAube ? "#f6ece8" : "#fde4ec"
    readonly property color fondDoux: roseAube ? "#f2e9e1" : "#fcf0f2"
    readonly property color filet: roseAube ? "#dfdad9" : "#ebcad2"
    readonly property color encre: roseAube ? "#575279" : "#4a1f2c"
    readonly property color secondaire: roseAube ? "#6b6175" : "#74505a"
    readonly property color secondaireConnexion: roseAube ? "#4b4358" : "#5c3645"
    readonly property color accent: roseAube ? "#8c5d67" : "#a32f57"
    readonly property color terracotta: "#a1625f"
    readonly property color sarcelle: "#56949f"
    readonly property color boisRose: roseAube ? "#69577c" : "#744868"
    readonly property color sauge: roseAube ? "#e5eeed" : "#e8efe7"
    // La sarcelle de la planche convient aux graphismes, pas aux petits libellés.
    readonly property color vert: roseAube ? "#37646c" : "#4f6958"
    readonly property color ambre: roseAube ? "#795226" : "#794c24"
    readonly property color danger: roseAube ? "#8b3d4e" : "#973749"
    readonly property string titre: roseAube && Qt.fontFamilies().includes("Source Serif 4") ? "Source Serif 4" : "Noto Serif"
    readonly property string corps: "Noto Sans"
}
