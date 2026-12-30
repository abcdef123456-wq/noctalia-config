// nc-gestes : gestes d'ouverture de fenêtres de noctalia-config (la goutte de Rose Aube et 15 autres gestes de thème)
// et transitions de bureau de thème (la page de Papier, la pluie de Matrice, le noren de Sakura,
// le rail de Cyberjaune, le roulement de Vaporwave).

#include "Bureau.hpp"
#include "GestureTransformer.hpp"
#include "Shaders.hpp"

#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/animation/AnimationManager.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/view/window/WindowEffectsController.hpp>
#include <hyprland/src/desktop/view/window/WindowPresentation.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/ipc/s1/S1.hpp>
#include <hyprland/src/managers/fullscreen/FullscreenController.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/state/MonitorState.hpp>
#include <hyprland/src/render/OpenGL.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/transformer/TransformerList.hpp>

#include <algorithm>
#include <charconv>
#include <format>
#include <map>
#include <ranges>
#include <sstream>
#include <vector>

using namespace NcGestes;

namespace {
    constexpr int TAILLE_MIN = 80;

    struct SGeste {
        std::string_view nom;
        int              mode;    // u_mode du shader (Shaders.cpp)
        int              dureeMs; // durée de base, divisée par la vitesse
    };
    // Noms identiques aux valeurs de FENETRES_GESTE (nc/apparence.lua), qui garde pour chacun un repli natif.
    constexpr SGeste GESTES[] = {
        {"goutte", GESTE_GOUTTE, 680}, {"paravent", 2, 360}, {"coupe", 3, 320},    {"horizon", 4, 340},  {"maree", 5, 380},
        {"eventail", 6, 360},          {"rideau", 7, 320},   {"cathodique", 8, 300}, {"fuite", 9, 360},  {"vantaux", 10, 320},
        {"balayage", 11, 280},         {"averse", 12, 300},  {"paliers", 13, 290},  {"contour", 14, 300},  {"feuille", 15, 420},
        {"rail", 16, 380},
    };

    const SGeste* gesteNomme(std::string_view nom) {
        const auto IT = std::ranges::find(GESTES, nom, &SGeste::nom);
        return IT != std::end(GESTES) ? &*IT : nullptr;
    }

    // Noms identiques aux valeurs de BUREAUX_TRANSITION (nc/apparence.lua), qui garde pour chacune un repli natif.
    constexpr SGeste BUREAUX[] = {{"page", 1, 760}, {"pluie", 2, 560}, {"paravent", 3, 520}, {"noren", 14, 380}, {"rail", 15, 590}, {"vhs", 16, 380}};

    const SGeste* bureauNomme(std::string_view nom) {
        const auto IT = std::ranges::find(BUREAUX, nom, &SGeste::nom);
        return IT != std::end(BUREAUX) ? &*IT : nullptr;
    }

    struct SConfig {
        bool        enabled = true;
        std::string mode    = "goutte"; // un nom de GESTES, ou « natif »
        std::string bureau  = "natif";  // un nom de BUREAUX, ou « natif »
        float       speed   = 1.F;      // > 1 accélère
    };

    HANDLE                                                      g_handle = nullptr;
    SConfig                                                     g_config;
    std::map<std::string, CBox>                                 g_anchors; // par écran, logique, local à l'écran
    Couleurs                                                    g_couleurs; // Émail de l'île (surface, accent), pour la goutte
    std::vector<PHLWINDOWREF>                                   g_animated;
    std::vector<CHyprSignalListener>                            g_listeners;
    SP<IPC::Socket1::SCommand>                                  g_command;

    CBox anchorFor(const PHLMONITOR& mon) {
        const auto IT    = g_anchors.find(mon->m_name);
        // Ancre par défaut tant que l'île n'a rien envoyé : pilule centrée en haut.
        const CBox LOCAL = IT != g_anchors.end() ? IT->second : CBox{mon->m_size.x * 0.5 - 92.0, 10.0, 184.0, 34.0};
        return LOCAL.copy().translate(mon->m_position);
    }

    bool rendererGL() {
        return g_pHyprRenderer && g_pHyprRenderer->type() == Render::IHyprRenderer::RT_GL;
    }

    void onOpen(PHLWINDOW w) {
        const auto GESTE = gesteNomme(g_config.mode);
        if (!w || !GESTE || !g_config.enabled || !rendererGL() || !Render::GL::g_pHyprOpenGL)
            return;

        const auto MON  = w->m_monitor.lock();
        const auto SIZE = w->size(Desktop::View::IGeometric::GEOMETRIC_GOAL);
        if (!MON || w->isHidden() || w->onSpecialWorkspace() || Fullscreen::controller()->isFullscreen(w) || w->backend().traits().overrideRedirect ||
            SIZE.x < TAILLE_MIN || SIZE.y < TAILLE_MIN)
            return;

        // Compilé ici plutôt qu'au premier rendu : si le programme échoue, l'animation native reste intacte.
        Render::GL::g_pHyprOpenGL->makeEGLCurrent();
        if (!gesteShader())
            return;

        // La fenêtre est posée à sa géométrie finale tout de suite ; seul le rendu est animé.
        w->finishAnimation();
        w->presentation().alpha(Desktop::View::WINDOW_ALPHA_FADE)->warp();

        const auto DUREE = std::chrono::milliseconds(sc<int>(GESTE->dureeMs / std::max(g_config.speed, 0.1F)));
        w->effects().transformers()->emplace<CGestureTransformer>(w->m_self, GESTE->mode, anchorFor(MON), g_couleurs, DUREE);
        g_animated.emplace_back(w->m_self);
        g_pHyprRenderer->damageWindow(w);
    }

    void onTick() {
        const bool BUREAUX_ACTIFS = bureauTick();
        if (g_animated.empty()) {
            if (BUREAUX_ACTIFS && Animation::mgr())
                Animation::mgr()->requestTick();
            return;
        }

        std::erase_if(g_animated, [](const PHLWINDOWREF& ref) {
            const auto W = ref.lock();
            if (!W)
                return true;

            const auto T = W->effects().transformers()->get<CGestureTransformer>();
            if (!T)
                return true;

            // Les extents restent fixes pendant tout le geste : un damage par image suffit.
            g_pHyprRenderer->damageWindow(W);
            const bool CONTINUE = T->tick();
            if (!CONTINUE) {
                T->deactivate();
                W->effects().transformers()->removeInactive();
            }

            if (const auto MON = W->m_monitor.lock())
                MON->scheduleFrame(Aquamarine::IOutput::AQ_SCHEDULE_ANIMATION);
            return !CONTINUE;
        });

        if ((!g_animated.empty() || BUREAUX_ACTIFS) && Animation::mgr())
            Animation::mgr()->requestTick();
    }

    // u_mode (0 : native) et durée de la transition de bureau réglée
    std::pair<int, std::chrono::milliseconds> transitionBureau() {
        const auto B = bureauNomme(g_config.bureau);
        if (!B || !g_config.enabled)
            return {0, {}};
        return {B->mode, std::chrono::milliseconds(sc<int>(B->dureeMs / std::max(g_config.speed, 0.1F)))};
    }

    void onRendu(const Event::SRenderStageEvent& ev) {
        if (ev.stage == RENDER_PRE) {
            const auto [MODE, DUREE] = transitionBureau();
            bureauDoigt(ev.monitor, MODE, DUREE, g_couleurs);
        }
        bureauRendu(ev);
    }

    void onBureau(PHLWORKSPACE ws) {
        const auto [MODE, DUREE] = transitionBureau();
        bureauChange(ws, MODE, DUREE, g_couleurs);
        if (MODE > 0 && Animation::mgr())
            Animation::mgr()->requestTick();
    }

    // Retire les gestes de toutes les fenêtres : aucune vtable du plugin ne doit survivre au dlclose.
    void detachAll() {
        for (auto const& w : Desktop::windowState()->windows()) {
            if (!w)
                continue;
            const auto T = w->effects().transformers()->get<CGestureTransformer>();
            if (!T)
                continue;
            g_pHyprRenderer->damageWindow(w);
            T->deactivate();
            w->effects().transformers()->removeInactive();
        }
        g_animated.clear();
    }

    bool parseFloat(const std::string& s, double& out) {
        const auto [ptr, ec] = std::from_chars(s.data(), s.data() + s.size(), out);
        return ec == std::errc{} && ptr == s.data() + s.size();
    }

    // « #rrggbb » -> RVB 0..1
    bool parseCouleur(const std::string& s, float* out) {
        if (s.size() != 7 || s[0] != '#')
            return false;
        for (int i = 0; i < 3; ++i) {
            unsigned v         = 0;
            const auto [p, ec] = std::from_chars(s.data() + 1 + 2 * i, s.data() + 3 + 2 * i, v, 16);
            if (ec != std::errc{} || p != s.data() + 3 + 2 * i)
                return false;
            out[i] = sc<float>(v) / 255.F;
        }
        return true;
    }

    std::string jsonEscape(const std::string& s) {
        std::string out;
        for (const char c : s) {
            if (c == '"' || c == '\\')
                out += '\\';
            if (sc<unsigned char>(c) >= 0x20)
                out += c;
        }
        return out;
    }

    std::string statusJson() {
        std::string anchors;
        for (auto const& [name, box] : g_anchors)
            anchors += std::format("{}\"{}\": [{}, {}, {}, {}]", anchors.empty() ? "" : ", ", jsonEscape(name), box.x, box.y, box.w, box.h);

        std::string couleurs = "null";
        if (g_couleurs)
            couleurs = std::format("[{}, {}, {}, {}, {}, {}]", (*g_couleurs)[0], (*g_couleurs)[1], (*g_couleurs)[2], (*g_couleurs)[3], (*g_couleurs)[4],
                                   (*g_couleurs)[5]);

        return std::format(
            R"({{"version": "{}", "renderer": "{}", "shader": "{}", "shader_bureau": "{}", "enabled": {}, "mode": "{}", "bureau": "{}", "speed": {}, "active": {}, "bureaux_actifs": {}, "anchors": {{{}}}, "couleurs": {}}})",
            HYPRLAND_API_VERSION, rendererGL() ? "gl" : "autre", gesteShaderFailed() ? "erreur" : "ok", bureauShaderFailed() ? "erreur" : "ok", g_config.enabled,
            g_config.mode, g_config.bureau, g_config.speed, g_animated.size(), bureauActifs(), anchors, couleurs);
    }

    IPC::Socket1::SResponse onIpc(const IPC::Socket1::SRequest& req) {
        std::istringstream       in(req.command);
        std::vector<std::string> args;
        for (std::string word; in >> word;)
            args.emplace_back(word);

        if (args.empty() || args[0] != "nc-gestes")
            return "nc-gestes : commande inconnue";

        const std::string SUB = args.size() > 1 ? args[1] : "status";

        if (SUB == "status")
            return statusJson();

        if (SUB == "anchor") {
            // anchor <écran> <x> <y> <l> <h> [<surface> <accent>] : pilule au repos, logique, locale à l'écran, et ses
            // couleurs (#rrggbb) dont la goutte est faite.
            double v[4];
            std::array<float, 6> c{};
            if ((args.size() != 7 && args.size() != 9) ||
                !std::ranges::all_of(std::views::iota(0, 4), [&](int i) { return parseFloat(args[3 + i], v[i]); }) || v[2] <= 0 || v[3] <= 0 ||
                (args.size() == 9 && !(parseCouleur(args[7], c.data()) && parseCouleur(args[8], c.data() + 3))))
                return "nc-gestes : usage anchor <écran> <x> <y> <largeur> <hauteur> [<#surface> <#accent>]";
            g_anchors[args[2]] = CBox{v[0], v[1], v[2], v[3]};
            if (args.size() == 9)
                g_couleurs = c;
            return "ok";
        }

        if (SUB == "set") {
            // set enabled <0|1> | mode <geste|natif> | bureau <transition|natif> | speed <0.1..10>, paires cumulables.
            if (args.size() < 4 || args.size() % 2 != 0)
                return "nc-gestes : usage set enabled <0|1> | mode <geste|natif> | bureau <transition|natif> | speed <nombre>";
            SConfig next = g_config;
            for (size_t i = 2; i + 1 < args.size(); i += 2) {
                const auto& KEY = args[i];
                const auto& VAL = args[i + 1];
                double      num = 0;
                if (KEY == "enabled" && (VAL == "0" || VAL == "1"))
                    next.enabled = VAL == "1";
                else if (KEY == "mode" && (VAL == "natif" || gesteNomme(VAL)))
                    next.mode = VAL;
                else if (KEY == "bureau" && (VAL == "natif" || bureauNomme(VAL)))
                    next.bureau = VAL;
                else if (KEY == "speed" && parseFloat(VAL, num) && num >= 0.1 && num <= 10.0)
                    next.speed = sc<float>(num);
                else
                    return std::format("nc-gestes : valeur refusée {} {}", KEY, VAL);
            }
            g_config = next;
            // Coupe-circuit (animations coupées, Économie, mode jeu…) ou passage en natif : la transition en cours cesse.
            if (!g_config.enabled || !bureauNomme(g_config.bureau))
                bureauTerminer();
            return "ok";
        }

        return "nc-gestes : sous-commandes status, anchor, set";
    }
}

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    g_handle = handle;

    // Un .so compilé pour un autre Hyprland est refusé avant d'enregistrer quoi que ce soit.
    const std::string HASH        = __hyprland_api_get_hash();
    const std::string CLIENT_HASH = __hyprland_api_get_client_hash();
    if (HASH != CLIENT_HASH) {
        HyprlandAPI::addNotification(handle, "[nc-gestes] Version d'Hyprland différente de celle de compilation : plugin non chargé.", CHyprColor{1.0, 0.2, 0.2, 1.0},
                                     5000);
        throw std::runtime_error("[nc-gestes] version mismatch");
    }

    g_listeners.emplace_back(Event::bus()->m_events.window.openLate.listen([](PHLWINDOW w) { onOpen(w); }));
    g_listeners.emplace_back(Event::bus()->m_events.tick.listen([] { onTick(); }));
    g_listeners.emplace_back(Event::bus()->m_events.workspace.active.listen([](PHLWORKSPACE ws) { onBureau(ws); }));
    g_listeners.emplace_back(Event::bus()->m_events.workspace.moveToMonitor.listen([](PHLWORKSPACE ws, PHLMONITOR) { bureauDeplace(ws); }));
    g_listeners.emplace_back(Event::bus()->m_events.render.stage.listen([](const Event::SRenderStageEvent& ev) { onRendu(ev); }));
    // Bureau actif de chaque écran au chargement : la première transition sait d'où elle part.
    for (auto const& mon : State::monitorState()->monitors())
        bureauChange(mon->m_activeWorkspace, 0, {}, g_couleurs);
    g_command = HyprlandAPI::registerHyprCtlCommand(handle, IPC::Socket1::SCommand{.name = "nc-gestes", .match = IPC::Socket1::COMMAND_MATCH_PREFIX, .handler = onIpc});

    return {"nc-gestes", "Gestes d'ouverture de fenêtres et transitions de bureau de noctalia-config", "noctalia-config", "0.3"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_listeners.clear();
    if (g_command)
        HyprlandAPI::unregisterHyprCtlCommand(g_handle, g_command);
    g_command.reset();

    detachAll();
    bureauArreterTout();

    if (Render::GL::g_pHyprOpenGL) {
        Render::GL::g_pHyprOpenGL->makeEGLCurrent();
        destroyShaders();
    }
}
