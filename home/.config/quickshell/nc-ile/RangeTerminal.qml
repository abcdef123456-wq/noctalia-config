// Terminal déroulant sorti (Super + touche sous Échap) : un clic sur le bureau vide, à côté, le range. Les autres façons
// d'aller ailleurs (clic sur une fenêtre, Alt + Tab, autre bureau) sont vues par Hyprland (nc/automatismes.lua).
// Une zone invisible sous les fenêtres, sur l'écran du terminal, seulement tant qu'il est sorti : rien le reste du temps.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: r
    property string sorti: ""                 // l'écran où le terminal est sorti, sinon ""
    property string ecran: ""                 // le même, une fois le terminal descendu : poser la zone pendant l'animation la saccade
    onSortiChanged: { ecran = ""; if (sorti !== "") pose.restart(); else pose.stop() }
    Timer { id: pose; interval: 600; onTriggered: r.ecran = r.sorti }
    Connections {
        target: Hyprland
        // « activespecial>>special:term,eDP-1 » quand il sort, « activespecial>>,eDP-1 » quand le bureau caché se range
        function onRawEvent(e) {
            if (e.name !== "activespecial") return
            var i = e.data.lastIndexOf(","), nom = e.data.slice(0, i), mon = e.data.slice(i + 1)
            if (nom === "special:term") r.sorti = mon
            else if (mon === r.sorti) r.sorti = ""
        }
    }
    Variants {
        model: r.ecran === "" ? [] : Quickshell.screens.filter(s => s.name === r.ecran)
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "nc-range-terminal"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            color: "transparent"
            CadenceFenetre { seule: true }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onPressed: {
                    r.sorti = ""
                    Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.workspace.toggle_special('term')"])
                }
            }
        }
    }
}
