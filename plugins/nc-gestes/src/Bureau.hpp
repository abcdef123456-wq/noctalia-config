#pragma once

#include "GestureTransformer.hpp"

#include <hyprland/src/desktop/DesktopTypes.hpp>
#include <hyprland/src/event/EventBus.hpp>

#include <chrono>

namespace NcGestes {
    // Transitions de bureau du plugin (u_mode de FRAG_BUREAU) : 1 page, 2 pluie, 3 paravent, 14 noren, 15 rail,
    // 16 roulement (« vhs ») ; 0 : transition native.
    //
    // Au changement de bureau, l'ancien bureau est encore rendu une image (le nouveau caché) : un élément de la passe de
    // rendu, juste après les fenêtres, en copie l'image (fond d'écran, calques du bas, fenêtres). Les images suivantes
    // montrent le nouveau bureau en direct, et l'élément le recouvre de la transition entre les deux images. Les
    // calques du haut (barre, île) restent au-dessus, en direct. Aucun crochet en mémoire.

    // workspace.active : retient le bureau de chaque écran et lance la transition si mode > 0.
    void   bureauChange(PHLWORKSPACE ws, int mode, std::chrono::milliseconds duree, const Couleurs& couleurs);
    // render.stage, avant chaque image : noren, rail et roulement suivent le doigt au pavé tactile. Pendant le glissé,
    // Hyprland tient les deux bureaux ; on n'en montre qu'un par image et la transition se dessine entre les deux.
    // Lâché, elle va au bout ou revient, depuis l'endroit où le doigt l'a laissée.
    void   bureauDoigt(PHLMONITOR mon, int mode, std::chrono::milliseconds duree, const Couleurs& couleurs);
    // render.stage : ajoute l'élément de la transition de l'écran rendu, après ses fenêtres.
    void   bureauRendu(const Event::SRenderStageEvent& ev);
    // tick : avance les transitions, rend les bureaux à Hyprland à la fin. true s'il en reste.
    bool   bureauTick();
    // Réglage coupé ou passé en natif : termine tout de suite les transitions en cours (le suivi des bureaux reste).
    void   bureauTerminer();
    // workspace.moveToMonitor : une transition dont un bureau change d'écran s'arrête net.
    void   bureauDeplace(PHLWORKSPACE ws);
    // Déchargement : termine tout tout de suite et libère les images (rend le contexte EGL courant).
    void   bureauArreterTout();
    size_t bureauActifs();
}
