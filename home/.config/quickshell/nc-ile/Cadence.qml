pragma Singleton
// Cadence des animations de l'île. Sans réglage : une position par image de l'écran, quelle que soit sa fréquence.
// Plafond (nc-reglages → Animations → Fluidité des animations, ILE_ANIM_IMAGES=120|60|30) : une minuscule fenêtre
// (shell.qml) bat à la fréquence de l'écran et ouvre une image sur « diviseur » aux autres (CadenceFenetre.qml). Toujours
// une division entière de l'écran, donc des images régulières : 60 au plus = 55 à 165 Hz, 48 à 144 Hz, 60 à 240 Hz.
import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: c
    readonly property int plafond: ({ "120": 120, "60": 60, "30": 30 })[Reglages.val("ILE_ANIM_IMAGES", "ecran")] || 0
    function diviseurPour(hz, images) { return Math.max(1, Math.ceil(hz / images - 0.05)) }

    // Mouvements sans fin (Pas.qml, onde de la musique) : 60 images par seconde au plus, 30 en Économie
    readonly property real hz: Hyprland.focusedMonitor?.lastIpcObject?.refreshRate || 60
    readonly property int pas: Math.floor(1000 * diviseurPour(hz, Math.min(plafond || 60, Reglages.sobre ? 30 : 60)) / hz)

    property bool bat: false            // une animation court sous un plafond : chaque fenêtre attend son image
    property int rang: 0
    property real periode: 0            // ms entre deux images de l'écran, mesurées et lissées
    signal image()
    function battre() {
        const dt = chrono.restartNs() / 1e6
        if (dt < 50) periode = periode ? periode * 0.9 + dt * 0.1 : dt
        const n = periode ? diviseurPour(1000 / periode, plafond) : 1
        bat = n > 1
        if (++rang >= n) { rang = 0; image() }
        fin.restart()
    }
    ElapsedTimer { id: chrono }
    // Plus d'animation : la dernière position s'affiche, puis chaque fenêtre se redessine de nouveau quand elle change
    Timer { id: fin; interval: 60; onTriggered: { c.bat = false; c.rang = 0; c.image() } }
}
