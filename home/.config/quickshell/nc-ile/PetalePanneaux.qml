pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property bool roseAube: Couleurs.themeActif === "rose-aube"
    readonly property bool retro: Couleurs.themeActif === "retro"
    readonly property bool paletteEtendue: roseAube || retro
    readonly property bool actif: paletteEtendue || Couleurs.themeActif === "sakura"
    readonly property color papier: retro ? "#0a0f0a" : roseAube ? "#fffaf3" : "#fff8f5"
    readonly property color rose: retro ? "#192f20" : roseAube ? "#f6ece8" : "#fde4ec"
    readonly property color fondDoux: retro ? "#112016" : roseAube ? "#f2e9e1" : "#fcf0f2"
    readonly property color filet: retro ? "#1f5f2f" : roseAube ? "#dfdad9" : "#ebcad2"
    readonly property color encre: retro ? "#b8ffc8" : roseAube ? "#575279" : "#4a1f2c"
    // Le vert secondaire de la planche est éclairci pour les petits libellés sur les cartes.
    readonly property color secondaire: retro ? "#85b994" : roseAube ? "#6b6175" : "#74505a"
    readonly property color secondaireConnexion: retro ? "#a0d7ae" : roseAube ? "#4b4358" : "#5c3645"
    readonly property color accent: retro ? "#33ff66" : roseAube ? "#8c5d67" : "#a32f57"
    readonly property color terracotta: retro ? ambre : "#a1625f"
    readonly property color sarcelle: retro ? "#7bcab4" : "#56949f"
    readonly property color boisRose: retro ? "#82c6a7" : roseAube ? "#69577c" : "#744868"
    readonly property color sauge: retro ? "#162a1e" : roseAube ? "#e5eeed" : "#e8efe7"
    // La sarcelle de la planche convient aux graphismes, pas aux petits libellés.
    readonly property color vert: retro ? accent : roseAube ? "#37646c" : "#4f6958"
    readonly property color ambre: retro ? "#ffb000" : roseAube ? "#795226" : "#794c24"
    readonly property color danger: retro ? "#ff9090" : roseAube ? "#8b3d4e" : "#973749"
    readonly property string titre: retro ? corps : roseAube && Qt.fontFamilies().includes("Source Serif 4") ? "Source Serif 4" : "Noto Serif"
    readonly property string corps: retro ? (Qt.fontFamilies().includes("JetBrains Mono") ? "JetBrains Mono" : "DejaVu Sans Mono") : "Noto Sans"
}
