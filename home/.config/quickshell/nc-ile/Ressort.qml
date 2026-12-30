// Ressort à la cadence de l'écran, à la place de « Behavior { SpringAnimation } » : celui de Qt n'avance que par pas de
// 16 ms (« capped at 62fps » dans son code), donc 62 positions par seconde même à 165 ou 240 Hz. Mêmes pas ici, donc la
// même allure, avec en plus la position entre deux pas.
//   Ressort { id: r; cible: appui ? 0.94 : 1; raideur: 6; amorti: 0.4 }   puis   scale: r.valeur
import QtQuick

FrameAnimation {
    id: r
    property real cible: 0
    property bool anime: true          // faux : la valeur prend sa cible d'un coup (comme Behavior.enabled)
    property real raideur: 3.4         // « spring » et « damping » de Qt
    property real amorti: 0.4
    property real epsilon: 0.01
    property real valeur: 0
    property real vitesse: 0           // par seconde
    property real reste: 0             // ms avant le prochain pas
    property bool pret: false
    function poser() { vitesse = 0; reste = 0; valeur = cible; stop() }
    onCibleChanged: if (pret && anime) start(); else poser()
    Component.onCompleted: pret = true
    onTriggered: avancer(frameTime * 1000)
    function avancer(ms) {
        if (ms > 500) { poser(); return }        // plus rien n'était dessiné (écran éteint) : arrivé, au lieu de garder l'horloge
        let dt = Math.min(50, ms), x = valeur, v = vitesse        // après un gel, il reprend sans sauter
        while (dt > 0) {
            if (reste <= 0) {
                if (Math.abs(v) < epsilon && Math.abs(cible - x) < epsilon) { poser(); return }
                v += raideur * (cible - x) - amorti * v
                reste = 16
            }
            const d = Math.min(dt, reste)
            x += v * d / 1000; reste -= d; dt -= d
        }
        vitesse = v; valeur = x
    }
}
