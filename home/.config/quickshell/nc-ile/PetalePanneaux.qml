pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property bool actif: Couleurs.themeActif === "sakura"
    readonly property color papier: "#fff8f5"
    readonly property color rose: "#fde4ec"
    readonly property color fondDoux: "#fcf0f2"
    readonly property color filet: "#ebcad2"
    readonly property color encre: "#4a1f2c"
    readonly property color secondaire: "#74505a"
    readonly property color secondaireConnexion: "#5c3645"
    readonly property color accent: "#a32f57"
    readonly property color boisRose: "#744868"
    readonly property color sauge: "#e8efe7"
    readonly property color vert: "#4f6958"
    readonly property color ambre: "#794c24"
    readonly property color danger: "#973749"
    readonly property string titre: "Noto Serif"
    readonly property string corps: "Noto Sans"
}
