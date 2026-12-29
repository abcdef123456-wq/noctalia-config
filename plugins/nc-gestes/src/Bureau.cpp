#include "Bureau.hpp"
#include "Shaders.hpp"

#include <hyprland/src/SharedDefs.hpp>
#include <hyprland/src/animation/AnimationManager.hpp>
#include <hyprland/src/managers/input/UnifiedWorkspaceSwipeGesture.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/render/OpenGL.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/pass/PassElement.hpp>
#include <hyprland/src/state/MonitorState.hpp>
#include <hyprland/src/state/WorkspaceState.hpp>
#include <hyprland/src/workspace/HLWorkspace.hpp>

#include <algorithm>
#include <cmath>
#include <map>
#include <optional>
#include <vector>

using namespace NcGestes;

namespace {
    using clock = std::chrono::steady_clock;

    // Premier u_mode qui suit le doigt au pavé tactile ; page, pluie et paravent le laissent à Hyprland, comme avant.
    constexpr int SUIT_LE_DOIGT = 14;

    // Sans aucune image rendue (écran éteint, plein écran envoyé directement à l'écran) : on rend la main à Hyprland.
    constexpr auto ATTENTE_CAPTURE = std::chrono::milliseconds(250);

    struct STransition {
        PHLMONITORREF                    ecran;
        PHLWORKSPACEREF                  ancien, nouveau;
        int                              mode;
        bool                             arriere;    // vers un bureau de plus petit numéro
        bool                             forceAvant; // m_forceRendering de l'ancien bureau, rendu à la fin
        std::chrono::milliseconds        duree;
        Couleurs                         couleurs;
        SP<Render::IFramebuffer>         fige, vif;  // l'ancien bureau, figé ; le nouveau, recopié à chaque image
        bool                             capture  = false;
        bool                             basculee = false; // le nouveau bureau est rendu, l'ancien ne l'est plus
        clock::time_point                creee    = clock::now();
        std::optional<clock::time_point> debut;
        // Glissé au pavé tactile : « place » suit le doigt (0..1), puis va de « depart » à « but » une fois lâché.
        bool                             doigt = false, lache = false;
        float                            place = 0.F, depart = 0.F, but = 1.F;

        float progression() const {
            if (!debut)
                return 0.F;
            return std::clamp(std::chrono::duration<float>(clock::now() - *debut).count() / std::chrono::duration<float>(duree).count(), 0.F, 1.F);
        }
    };

    struct SBureauCourant {
        PHLWORKSPACEREF          ws;
        std::optional<uint32_t> numero;
    };

    // Pendant le glissé, Hyprland décale lui-même les deux bureaux : ses valeurs, remplacées le temps d'ajouter les
    // fenêtres à l'image, puis remises telles quelles. Écrites sans passer par l'animation : rien d'autre ne les voit.
    struct SPose {
        PHLWORKSPACEREF ws;
        Vector2D        decalage;
        float           opacite;
    };
    std::vector<SPose> g_poses;

    void poser(const PHLWORKSPACE& ws, float opacite) {
        if (!ws)
            return;
        g_poses.push_back({ws, ws->m_renderOffset->value(), ws->m_alpha->value()});
        ws->m_renderOffset->value() = Vector2D{};
        ws->m_alpha->value()        = opacite;
    }

    void deposer() {
        for (const auto& p : g_poses) {
            if (const auto WS = p.ws.lock()) {
                WS->m_renderOffset->value() = p.decalage;
                WS->m_alpha->value()        = p.opacite;
            }
        }
        g_poses.clear();
    }

    std::map<std::string, SBureauCourant> g_courant; // bureau actif de chaque écran, par nom d'écran
    std::vector<SP<STransition>>          g_transitions;

    bool glisse() {
        return g_pUnifiedWorkspaceSwipe && g_pUnifiedWorkspaceSwipe->isGestureInProgress();
    }

    // Un glissé parti avant la bascule a mémorisé l'ancien bureau tel que le plugin le garde (opaque, rendu forcé) :
    // Hyprland le lui remettrait à la fin, et ce bureau resterait affiché avec le nouveau. Annulé, et la transition
    // continue. Un glissé qui a bougé force le rendu du bureau d'où il part, ici le nouveau.
    bool annulerGlisse(const STransition& t) {
        const auto N = t.nouveau.lock();
        if (t.basculee || t.mode < SUIT_LE_DOIGT || !N || !N->m_forceRendering || !glisse())
            return false;
        g_pUnifiedWorkspaceSwipe->cancel();
        return true;
    }

    // Sous le doigt, une image manque encore. Pas sans fin : session verrouillée, Hyprland ne dessine plus les bureaux.
    bool attendImage(const STransition& t) {
        return !t.vif && clock::now() - t.creee <= ATTENTE_CAPTURE;
    }

    // Rend les bureaux à Hyprland. L'ancien bureau ne retrouve son opacité que s'il est encore sur l'écran de la
    // transition : parti sur un autre écran entre-temps, il y garde celle qu'Hyprland lui a donnée.
    void basculer(STransition& t) {
        if (t.basculee)
            return;
        annulerGlisse(t);
        t.basculee     = true;
        const auto MON = t.ecran.lock();
        if (const auto A = t.ancien.lock()) {
            A->m_forceRendering = t.forceAvant;
            if (MON && A->m_monitor == MON && !A->visible())
                A->m_alpha->setValueAndWarp(0.F);
        }
        if (const auto N = t.nouveau.lock()) {
            const auto ICI = N->m_monitor.lock();
            // Permuté sur un autre écran avant la bascule (swapActiveWorkspaces ne relance pas son animation) : actif
            // là-bas mais encore caché par le plugin. Une animation native qui a pris la main reste intacte.
            const bool PERMUTE = ICI && ICI != MON && ICI->m_activeWorkspace == N && !N->m_alpha->isBeingAnimated() && N->m_alpha->goal() == 0.F;
            if ((MON && ICI == MON) || PERMUTE)
                N->m_alpha->setValueAndWarp(1.F);
        }
    }

    void finir(STransition& t) {
        basculer(t);
        if (const auto MON = t.ecran.lock())
            g_pHyprRenderer->damageMonitor(MON);
        // Les images sont des objets GL : libérées contexte EGL courant (hors rendu, il ne l'est pas forcément).
        if (Render::GL::g_pHyprOpenGL)
            Render::GL::g_pHyprOpenGL->makeEGLCurrent();
        t.fige.reset();
        t.vif.reset();
    }

    // La transition tient-elle encore : écran allumé et hors veille, nouveau bureau actif dessus, ancien bureau (s'il
    // existe encore) resté sur cet écran ?
    bool valide(const STransition& t, const PHLMONITOR& mon) {
        const auto N = t.nouveau.lock();
        const auto A = t.ancien.lock();
        // setDPMS(false) ne touche que m_dpmsStatus, pas m_enabled
        return mon && mon->m_enabled && mon->m_dpmsStatus && N && N->m_monitor == mon && mon->m_activeWorkspace == N && (!A || A->m_monitor == mon);
    }

    // Écran allumé et droit, moteur GL, programme compilé (ici plutôt qu'au premier rendu : s'il échoue, la transition
    // native reste intacte). Rend le contexte EGL courant.
    bool dessinable(const PHLMONITOR& mon) {
        if (!mon->m_dpmsStatus || mon->m_transform != WL_OUTPUT_TRANSFORM_NORMAL || !g_pHyprRenderer || g_pHyprRenderer->type() != Render::IHyprRenderer::RT_GL ||
            !Render::GL::g_pHyprOpenGL)
            return false;
        Render::GL::g_pHyprOpenGL->makeEGLCurrent();
        return bureauShader();
    }

    // Copie l'image en cours du tampon cible dans « dans » (créé ou recréé à la bonne taille).
    bool copier(Render::CRenderContext& ctx, const SP<Render::IFramebuffer>& cible, SP<Render::IFramebuffer>& dans) {
        const int W = sc<int>(cible->m_size.x), H = sc<int>(cible->m_size.y);
        if (!dans || dans->m_size != cible->m_size) {
            dans = g_pHyprRenderer->createFB("nc-gestes bureau");
            if (!dans->alloc(W, H)) {
                dans.reset();
                return false;
            }
        }
        // Liaisons par le cache d'Hyprland : le garde de dessiner() ne restaure que ce qu'il sait changé.
        GLint src = 0;
        g_pHyprRenderer->bindFB(ctx, cible);
        glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &src);
        g_pHyprRenderer->bindFB(ctx, dans); // GL_DRAW_FRAMEBUFFER
        Render::GL::g_pHyprOpenGL->bindFramebuffer(GL_READ_FRAMEBUFFER, src);
        glBlitFramebuffer(0, 0, W, H, 0, 0, W, H, GL_COLOR_BUFFER_BIT, GL_NEAREST);
        return true;
    }

    void dessiner(Render::CRenderContext& ctx, STransition& t) {
        using namespace Render;
        const auto MON   = t.ecran.lock();
        const auto CIBLE = ctx.m_data.currentFB;
        if (!MON || !CIBLE || CIBLE->m_size.x <= 0 || CIBLE->m_size.y <= 0 || !GL::g_pHyprOpenGL)
            return;
        const auto SHADER = bureauShader();
        if (!SHADER)
            return;

        GL::CFramebufferBindingGuard bindings{g_pHyprRenderer->glBackend()};
        auto                         state = ctx.saveDrawState();
        const auto                   GLB   = GL::g_pHyprOpenGL.get();
        GLB->disableScissor();

        // Première image : l'ancien bureau seul, tel quel à l'écran ; on le garde.
        if (!t.capture) {
            t.capture = copier(ctx, CIBLE, t.fige);
            return;
        }
        // Tant qu'Hyprland n'a pas encore basculé, l'image est encore l'ancien bureau : rien à recouvrir.
        // Glissé abandonné : l'ancien bureau est déjà rendu dessous, le voisin garde sa dernière image.
        if (!t.basculee || (t.but > 0.F && !copier(ctx, CIBLE, t.vif)))
            return;

        const float P    = t.progression();
        const float DOUX = P * P * (3.F - 2.F * P);
        // Noren, rail et roulement partent tout de suite et se posent en douceur ; lâchés par le doigt, ils finissent
        // de même, depuis l'endroit où il les a laissés.
        const float E = t.doigt ? t.place : t.lache ? std::lerp(t.depart, t.but, 1.F - (1.F - P) * (1.F - P)) : t.mode >= SUIT_LE_DOIGT ? P * (1.F - P + DOUX) : DOUX;
        // Page et noren en arrière : la feuille (le rideau) du nouveau bureau revient sur l'ancien.
        const bool  RETOUR = (t.mode == 1 || t.mode == 14) && t.arriere;
        const auto& HAUT   = RETOUR ? t.vif : t.fige;
        const auto& BAS    = RETOUR ? t.fige : t.vif;
        const float C      = t.mode == 2 ? P : (RETOUR ? 1.F - E : E);

        g_pHyprRenderer->bindFB(ctx, CIBLE); // et le viewport à sa taille
        const bool BLEND = GLB->blendEnabled();
        GLB->blend(false);
        GLB->useShader(SHADER->shader);
        glUniform1i(SHADER->haut, 0);
        glUniform1i(SHADER->bas, 1);
        glUniform2f(SHADER->taille, CIBLE->m_size.x, CIBLE->m_size.y);
        glUniform1f(SHADER->c, C);
        glUniform1f(SHADER->echelle, MON->m_scale);
        glUniform1f(SHADER->sens, t.arriere ? 1.F : -1.F);
        glUniform1i(SHADER->mode, t.mode);
        // Sans couleurs envoyées par l'île : papier crème et encre vert phosphore
        static constexpr std::array<float, 6> DEFAUT = {0.980F, 0.965F, 0.925F, 0.30F, 0.85F, 0.45F};
        const auto&                           COUL   = t.couleurs ? *t.couleurs : DEFAUT;
        glUniform3f(SHADER->papier, COUL[0], COUL[1], COUL[2]);
        glUniform3f(SHADER->encre, COUL[3], COUL[4], COUL[5]);

        const auto TH = HAUT->getTexture(), TB = BAS->getTexture();
        for (const auto& [UNITE, TEX] : {std::pair{GL_TEXTURE0, TH}, std::pair{GL_TEXTURE1, TB}}) {
            GLB->setActiveTexture(UNITE);
            TEX->bind();
            TEX->setTexParameter(GL_TEXTURE_MIN_FILTER, GL_LINEAR);
            TEX->setTexParameter(GL_TEXTURE_MAG_FILTER, GL_LINEAR);
            TEX->setTexParameter(GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
            TEX->setTexParameter(GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
        }

        glBindVertexArray(SHADER->shader->getUniformLocation(SHADER_SHADER_VAO));
        glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);
        glBindVertexArray(0);

        TB->unbind();
        GLB->setActiveTexture(GL_TEXTURE0);
        TH->unbind();
        GLB->blend(BLEND);
    }

    class CBureauElement : public IPassElement {
      public:
        explicit CBureauElement(SP<STransition> t) : m_t(std::move(t)) {}

        std::vector<UP<IPassElement>> draw(Render::CRenderContext& ctx) override {
            dessiner(ctx, *m_t);
            return {};
        }
        bool needsLiveBlur(Render::CRenderContext&) override {
            return false;
        }
        bool needsPrecomputeBlur(Render::CRenderContext&) override {
            return false;
        }
        const char* passName() override {
            return "NcGestesBureau";
        }
        ePassElementType type() override {
            return EK_CUSTOM;
        }
        bool undiscardable(Render::CRenderContext&) override {
            return true;
        }
        // Toute l'image est redessinée : la copie doit être complète et la transition couvre tout l'écran.
        bool requiresFullDamage(Render::CRenderContext&) override {
            return true;
        }
        bool disableSimplification(Render::CRenderContext&) override {
            return true;
        }

      private:
        SP<STransition> m_t;
    };
}

void NcGestes::bureauChange(PHLWORKSPACE ws, int mode, std::chrono::milliseconds duree, const Couleurs& couleurs) {
    if (!ws || ws->type() == Workspace::eWorkspaceType::SPECIAL)
        return;
    const auto MON = ws->m_monitor.lock();
    if (!MON)
        return;

    const auto IT      = g_courant.find(MON->m_name);
    const bool CONNU   = IT != g_courant.end();
    const auto AVANT   = CONNU ? IT->second : SBureauCourant{};
    g_courant[MON->m_name] = {ws, ws->numberedID()};

    // Une transition encore en cours sur cet écran s'arrête net : la nouvelle part de ce qui est à l'écran. Sauf si
    // c'est le doigt qui vient d'amener ce bureau : bureauDoigt la termine.
    std::erase_if(g_transitions, [&](const SP<STransition>& t) {
        if (t->ecran.lock() != MON || (t->doigt && glisse()))
            return false;
        finir(*t);
        return true;
    });

    const auto ANCIEN = AVANT.ws.lock();
    // Écran qui n'avait pas encore de bureau, même bureau, écran en veille ou tourné, ou fin d'un glissé à plusieurs
    // doigts (le doigt a déjà amené le bureau) : transition native.
    if (mode <= 0 || !CONNU || ANCIEN == ws || MON->m_activeWorkspace != ws || (ANCIEN && ANCIEN->m_monitor != MON) || glisse() || !dessinable(MON))
        return;

    const auto T  = makeShared<STransition>();
    T->ecran      = MON;
    T->ancien     = ANCIEN;
    T->nouveau    = ws;
    T->mode       = mode;
    T->arriere    = AVANT.numero && ws->numberedID() && *ws->numberedID() < *AVANT.numero;
    T->forceAvant = ANCIEN && ANCIEN->m_forceRendering;
    T->duree      = duree;
    T->couleurs   = couleurs;

    // Animation native du changement remplacée : l'ancien bureau reste rendu tel quel une image, le nouveau caché.
    if (ANCIEN) {
        ANCIEN->m_forceRendering = true;
        ANCIEN->m_renderOffset->setValueAndWarp(Vector2D{});
        ANCIEN->m_alpha->setValueAndWarp(1.F);
    }
    ws->m_renderOffset->setValueAndWarp(Vector2D{});
    ws->m_alpha->setValueAndWarp(0.F);

    g_transitions.emplace_back(T);
    g_pHyprRenderer->damageMonitor(MON);
    MON->scheduleFrame(Aquamarine::IOutput::AQ_SCHEDULE_ANIMATION);
}

void NcGestes::bureauDoigt(PHLMONITOR mon, int mode, std::chrono::milliseconds duree, const Couleurs& couleurs) {
    if (!mon || !mon->m_activeWorkspace || (g_transitions.empty() && (mode < SUIT_LE_DOIGT || !glisse())))
        return;
    const auto ACTIF = mon->m_activeWorkspace;
    // Le décalage du bureau quitté dit où en est le doigt : vers la gauche ou le haut, on avance.
    const auto      POS   = ACTIF->m_renderOffset->value();
    const float     PLACE = glisse() ? std::clamp(std::max(std::abs(POS.x) / mon->m_size.x, std::abs(POS.y) / mon->m_size.y), 0.0, 1.0) : 0.0;
    const auto      IT    = std::ranges::find_if(g_transitions, [&](const SP<STransition>& t) { return t->ecran.lock() == mon; });
    SP<STransition> t     = IT != g_transitions.end() ? *IT : nullptr;

    if (t && !t->doigt && (annulerGlisse(*t) || PLACE <= 0.F || mode < SUIT_LE_DOIGT))
        return;
    // Un nouveau glissé reprend la main sur une transition qui finissait, ou sur celle du glissé qu'il enchaîne sans
    // lever le doigt (workspace_swipe_forever) : le décalage lu est déjà le sien.
    if (t && (!t->doigt || (PLACE > 0.F && t->ancien != ACTIF))) {
        finir(*t);
        std::erase(g_transitions, t);
        t.reset();
    }
    if (!t) {
        if (PLACE <= 0.F || mode < SUIT_LE_DOIGT || ACTIF->m_renderOffset->isBeingAnimated() || ACTIF->m_alpha->isBeingAnimated() || !dessinable(mon))
            return;
        t           = makeShared<STransition>();
        t->ecran    = mon;
        t->ancien   = ACTIF;
        t->mode     = mode;
        t->duree    = duree;
        t->couleurs = couleurs;
        t->doigt = t->basculee = true; // l'ancien bureau reste l'actif : rien à rendre à Hyprland à la fin
        g_transitions.emplace_back(t);
        Animation::mgr()->requestTick();
    }

    if (glisse() && t->ancien == ACTIF) {
        t->place   = PLACE;
        t->arriere = POS.x + POS.y > 0.0;
        t->nouveau.reset(); // aucun voisin : un bureau vide, créé si le doigt va au bout
        for (const auto& ref : State::Workspace::state()->workspaces()) {
            const auto WS = ref.lock();
            if (WS && WS != ACTIF && WS->m_monitor == mon && WS->type() != Workspace::eWorkspaceType::SPECIAL && WS->m_forceRendering)
                t->nouveau = WS;
        }
        if (PLACE > 0.F)
            return;
    }

    // Revenu au départ, ou lâché avant deux images : Hyprland termine seul.
    if (t->place <= 0.F || !t->capture || !t->vif) {
        finir(*t);
        std::erase(g_transitions, t);
        return;
    }
    // Lâché : au bout si Hyprland a changé de bureau, sinon retour, depuis la place du doigt. Son animation est
    // remplacée ; le bureau actif est rendu à sa place, l'autre ne l'est plus.
    const bool ABANDON = t->ancien == ACTIF;
    const auto CACHE   = ABANDON ? t->nouveau.lock() : t->ancien.lock();
    t->doigt           = false;
    t->lache           = true;
    t->depart          = t->place;
    t->but             = ABANDON ? 0.F : 1.F;
    t->duree           = std::chrono::milliseconds(sc<int>(t->duree.count() * std::max(0.4F, std::abs(t->but - t->depart))));
    t->nouveau         = ACTIF;
    t->ancien          = CACHE;
    t->debut           = clock::now();
    ACTIF->m_renderOffset->setValueAndWarp(Vector2D{});
    ACTIF->m_alpha->setValueAndWarp(1.F);
    if (CACHE && CACHE->m_monitor == mon) {
        CACHE->m_renderOffset->setValueAndWarp(Vector2D{});
        CACHE->m_alpha->setValueAndWarp(0.F);
    }
    g_pHyprRenderer->damageMonitor(mon);
    Animation::mgr()->requestTick();
}

void NcGestes::bureauRendu(const Event::SRenderStageEvent& ev) {
    if (!ev.context || !ev.monitor || g_transitions.empty())
        return;
    auto& ctx = ev.context->get();
    // Captures d'un bureau ou d'une fenêtre (partage d'écran, instantanés) : jamais de transition dedans.
    if (ctx.m_renderingSnapshot || ctx.m_renderingCapture)
        return;
    // Sous le doigt : un seul des deux bureaux par image, à sa place (l'ancien pour la copie, puis le voisin).
    if (ev.stage == RENDER_PRE_WINDOWS && g_poses.empty()) {
        for (const auto& t : g_transitions) {
            if (t->ecran.lock() == ev.monitor && t->doigt) {
                poser(t->ancien.lock(), t->capture ? 0.F : 1.F);
                poser(t->nouveau.lock(), t->capture ? 1.F : 0.F);
            }
        }
    }
    if (ev.stage != RENDER_POST_WINDOWS)
        return;
    deposer();
    for (const auto& t : g_transitions) {
        if (t->ecran.lock() == ev.monitor)
            Render::IHyprRenderer::addPassElement(ctx, makeUnique<CBureauElement>(t));
    }
}

bool NcGestes::bureauTick() {
    std::erase_if(g_transitions, [](const SP<STransition>& t) {
        const auto MON = t->ecran.lock();
        // Sous le doigt, c'est Hyprland qui demande les images, et bureauDoigt qui termine. Seule la deuxième est demandée
        // ici : la première garde l'ancien bureau, elle resterait à l'écran si le doigt s'arrêtait là.
        if (t->doigt && MON && MON->m_enabled && MON->m_dpmsStatus) {
            if (attendImage(*t)) {
                g_pHyprRenderer->damageMonitor(MON);
                MON->scheduleFrame(Aquamarine::IOutput::AQ_SCHEDULE_ANIMATION);
            }
            return false;
        }
        // Écran disparu ou éteint, bureau parti sur un autre écran : la transition s'arrête net.
        if (!valide(*t, MON)) {
            finir(*t);
            return true;
        }
        if (!t->capture) {
            if (clock::now() - t->creee > ATTENTE_CAPTURE) {
                finir(*t);
                return true;
            }
        } else if (!t->debut) {
            // L'ancien bureau est gardé : le nouveau est rendu, en direct, sous la transition.
            basculer(*t);
            t->debut = clock::now();
        } else if (t->progression() >= 1.F) {
            finir(*t);
            return true;
        }
        g_pHyprRenderer->damageMonitor(MON);
        MON->scheduleFrame(Aquamarine::IOutput::AQ_SCHEDULE_ANIMATION);
        return false;
    });
    return std::ranges::any_of(g_transitions, [](const SP<STransition>& t) { return !t->doigt || attendImage(*t); });
}

void NcGestes::bureauTerminer() {
    for (const auto& t : g_transitions)
        finir(*t);
    g_transitions.clear();
}

void NcGestes::bureauDeplace(PHLWORKSPACE ws) {
    std::erase_if(g_transitions, [&](const SP<STransition>& t) {
        if (t->ancien.lock() != ws && t->nouveau.lock() != ws)
            return false;
        finir(*t);
        return true;
    });
}

void NcGestes::bureauArreterTout() {
    bureauTerminer();
    g_courant.clear();
}

size_t NcGestes::bureauActifs() {
    return g_transitions.size();
}
