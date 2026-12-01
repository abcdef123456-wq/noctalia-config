#include "GestureTransformer.hpp"
#include "Shaders.hpp"

#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/view/window/WindowPresentation.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/render/OpenGL.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/gl/GLFramebuffer.hpp>

#include <algorithm>
#include <array>
#include <cmath>

using namespace NcGestes;

// Délai maximal sans aucun rendu (fenêtre jamais affichée) avant d'abandonner le geste.
static constexpr auto ATTENTE_PREMIER_RENDU = std::chrono::milliseconds(800);
// Repli pour un tampon toujours vide : 1,5 s après le premier rendu, la surface entre telle quelle, vide comprise (une
// appli qui garde son premier tampon vide plus longtemps montre alors une surface vide).
static constexpr auto ATTENTE_CONTENU = std::chrono::milliseconds(1500);
static constexpr auto FONDU_CONTENU   = std::chrono::milliseconds(120);

CGestureTransformer::CGestureTransformer(PHLWINDOWREF window, int mode, const CBox& anchor, const Couleurs& couleurs, std::chrono::milliseconds duration) :
    m_window(window), m_mode(mode), m_anchor(anchor), m_couleurs(couleurs), m_duration(duration) {}

CGestureTransformer::~CGestureTransformer() {
    if ((!m_sonde && !m_sondeFence) || !Render::GL::g_pHyprOpenGL)
        return;
    Render::GL::g_pHyprOpenGL->makeEGLCurrent();
    if (m_sondeFence)
        glDeleteSync(m_sondeFence);
    if (m_sonde)
        glDeleteBuffers(1, &m_sonde);
}

bool CGestureTransformer::active() const {
    return m_active;
}

void CGestureTransformer::deactivate() {
    m_active = false;
}

// Tampon de travail en virgule flottante (render:use_fp16, sorties HDR ou 10 bits) : GLES n'y garantit la lecture
// qu'en GL_RGBA + GL_FLOAT. Les autres (8 ou 10 bits normalisés) se lisent toujours en GL_RGBA + GL_UNSIGNED_BYTE.
static bool formatFlottant(DRMFormat f) {
    return f == DRM_FORMAT_ABGR16161616F || f == DRM_FORMAT_ARGB16161616F || f == DRM_FORMAT_XBGR16161616F || f == DRM_FORMAT_XRGB16161616F;
}

// La fenêtre a-t-elle déjà du contenu ? Sonde sa texture (déjà rendue) en cinq points intérieurs, loin des coins
// arrondis, de la bordure et de l'ombre : un tampon vide (le premier de kitty…) y est transparent partout. Lecture
// asynchrone (tampon de pixels et barrière) relue à une image suivante : le GPU n'est jamais attendu. Une lecture
// ratée ne vaut jamais « contenu prêt » : elle est refaite à l'image suivante, le repli d'ATTENTE_CONTENU reste le filet.
void CGestureTransformer::sonder(const SP<Render::IFramebuffer>& fb, const CBox& texBox, const CBox& inner) {
    static constexpr int NPOINTS = 5;
    static constexpr int OCTETS  = 16; // par point : RGBA en GL_FLOAT (4 suffisent en GL_UNSIGNED_BYTE)
    if (m_sondeFence) {
        const auto ETAT = glClientWaitSync(m_sondeFence, 0, 0);
        if (ETAT == GL_TIMEOUT_EXPIRED)
            return; // pas encore lue par le GPU : on regarde à l'image suivante
        glDeleteSync(m_sondeFence);
        m_sondeFence = nullptr;
        bool plein   = false;
        glBindBuffer(GL_PIXEL_PACK_BUFFER, m_sonde);
        const auto PX = ETAT == GL_WAIT_FAILED ? nullptr : glMapBufferRange(GL_PIXEL_PACK_BUFFER, 0, NPOINTS * OCTETS, GL_MAP_READ_BIT);
        for (int i = 0; PX && i < NPOINTS; ++i)
            plein = plein || (m_sondeFlottante ? sc<const GLfloat*>(PX)[i * 4 + 3] > 4.F / 255.F : sc<const GLubyte*>(PX)[i * 4 + 3] > 4);
        if (PX)
            glUnmapBuffer(GL_PIXEL_PACK_BUFFER);
        glBindBuffer(GL_PIXEL_PACK_BUFFER, 0);
        if (plein) {
            m_pretDepuis = clock::now();
            return;
        }
        // Vide, ou lecture ratée : nouvelle sonde ci-dessous.
    }

    // Aucune sonde possible (tampon d'un autre moteur de rendu) : le contenu entre tout de suite, le geste ne retarde
    // jamais l'appli.
    const auto GLFB = dynamic_cast<Render::GL::CGLFramebuffer*>(fb.get());
    if (!GLFB) {
        m_pretDepuis = clock::now();
        return;
    }
    for (int i = 0; i < 8 && glGetError() != GL_NO_ERROR; ++i) {
    }
    if (!m_sonde) {
        glGenBuffers(1, &m_sonde);
        glBindBuffer(GL_PIXEL_PACK_BUFFER, m_sonde);
        glBufferData(GL_PIXEL_PACK_BUFFER, NPOINTS * OCTETS, nullptr, GL_STREAM_READ);
    } else
        glBindBuffer(GL_PIXEL_PACK_BUFFER, m_sonde);
    m_sondeFlottante = formatFlottant(fb->m_drmFormat);
    const GLenum TYPE = m_sondeFlottante ? GL_FLOAT : GL_UNSIGNED_BYTE;
    const int    PAS  = m_sondeFlottante ? 16 : 4;
    Render::GL::g_pHyprOpenGL->bindFramebuffer(GL_READ_FRAMEBUFFER, GLFB->getFBID());
    // Points symétriques : le sens des lignes du tampon (haut ou bas d'abord) n'y change rien.
    static constexpr std::array<std::array<double, 2>, NPOINTS> POINTS = {{{0.5, 0.5}, {0.25, 0.25}, {0.75, 0.25}, {0.25, 0.75}, {0.75, 0.75}}};
    for (int i = 0; i < NPOINTS; ++i)
        glReadPixels(sc<GLint>(inner.x - texBox.x + inner.w * POINTS[i][0]), sc<GLint>(inner.y - texBox.y + inner.h * POINTS[i][1]), 1, 1, GL_RGBA, TYPE,
                     rc<void*>(sc<uintptr_t>(i * PAS)));
    glBindBuffer(GL_PIXEL_PACK_BUFFER, 0);
    if (glGetError() != GL_NO_ERROR)
        return; // lecture refusée : refaite à l'image suivante
    m_sondeFence = glFenceSync(GL_SYNC_GPU_COMMANDS_COMPLETE, 0);
    // Sans envoi explicite, la barrière peut rester dans un lot non soumis : mesuré avec le flou, elle n'était signalée
    // qu'après un temps égal à celui déjà écoulé (36, 83, 179, 372 ms…), au lieu de l'image suivante.
    glFlush();
}

bool CGestureTransformer::tick() {
    if (!m_active)
        return false;
    m_sondeeCetteImage = false;

    const auto NOW = clock::now();
    if (!m_start)
        return NOW - m_created < ATTENTE_PREMIER_RENDU;

    m_t = std::clamp(std::chrono::duration<float>(NOW - *m_start).count() / std::chrono::duration<float>(m_duration).count(), 0.F, 1.F);
    if (!m_pretDepuis && NOW - *m_start >= ATTENTE_CONTENU)
        m_pretDepuis = NOW;
    // Fondu court, jamais avant le premier rendu ; borné par la durée du geste pour ne pas le prolonger.
    const auto FONDU = std::min(FONDU_CONTENU, std::chrono::duration_cast<std::chrono::milliseconds>(m_duration * 0.2));
    m_pret           = m_pretDepuis ? std::clamp(std::chrono::duration<float>(NOW - std::max(*m_pretDepuis, *m_start)).count() /
                                                     std::max(std::chrono::duration<float>(FONDU).count(), 1e-3F),
                                                 0.F, 1.F) :
                                      0.F;
    // Le geste ne finit que sur le vrai contenu : jusque-là, la carte reste à la place de la fenêtre.
    return m_t < 1.F || m_pret < 1.F;
}

CBox CGestureTransformer::transformedExtents(const CBox& currentBox) const {
    const auto PWINDOW = m_window.lock();
    if (!m_active || !PWINDOW)
        return currentBox;
    // Gestes près du cadre : un peu de marge pour les repères de coupe qui dépassent, les battants qui viennent vers
    // nous, les glissières et les butées du rail. Seule la goutte va jusqu'à la pilule.
    if (m_mode != GESTE_GOUTTE) {
        CBox b = currentBox.copy().expand(std::max(currentBox.h * 0.05, 16.0));
        // Éventail : une lame extérieure, refermée au milieu, monte jusqu'à hypot(w/2, h) au-dessus du bord bas.
        if (m_mode == GESTE_EVENTAIL) {
            const double haut = std::max(0.0, std::hypot(currentBox.w * 0.5, currentBox.h) - currentBox.h);
            b.y -= haut;
            b.h += haut;
        }
        // Marée : la crête d'écume part jusqu'à 8,5 % de la hauteur sous le bord bas (niveau 1,06 + vague 0,025).
        if (m_mode == GESTE_MAREE)
            b.h += currentBox.h * 0.04 + 4.0;
        // Feuille : décalage, rotation et agrandissement tant qu'elle est soulevée, plus son ombre (48 px au plus).
        if (m_mode == GESTE_FEUILLE)
            b = currentBox.copy().expand(currentBox.w * 0.12 + currentBox.h * 0.08 + 48.0);
        // Rail : la course part de 45 % de la largeur à gauche.
        if (m_mode == GESTE_RAIL) {
            b.x -= currentBox.w * 0.45;
            b.w += currentBox.w * 0.45;
        }
        return b;
    }

    // currentBox est local au moniteur au rendu et global pour le damage : on ramène l'ancre
    // dans le même repère en passant par la boîte complète globale de la fenêtre.
    CBox a = m_anchor;
    a.translate(currentBox.pos() - PWINDOW->getFullWindowBoundingBox().pos());

    // Englobe la fenêtre, la pilule, et la goutte (centrée sous la pilule, jamais plus large que la fenêtre) ; marges
    // pour le léger dépassement du ressort à l'ouverture (2,5 %), l'étirement de la chute et l'ombre douce.
    const double CX = a.middle().x;
    const double MX = currentBox.w * 0.05, MY = currentBox.h * 0.08;
    const double X1 = std::min({currentBox.x - MX, a.x, CX - currentBox.w * 0.5});
    const double X2 = std::max({currentBox.x + currentBox.w + MX, a.x + a.w, CX + currentBox.w * 0.5});
    const double Y1 = std::min(currentBox.y, a.y) - MY;
    const double Y2 = std::max(currentBox.y + currentBox.h, a.y + a.h) + MY;
    return CBox{X1, Y1, X2 - X1, Y2 - Y1}.expand(28.0);
}

Render::SWindowTransformBuffer CGestureTransformer::transform(Render::CRenderContext& ctx, const Render::SWindowTransformBuffer& in,
                                                             const Render::SWindowTransformContext& context) {
    using namespace Render;

    const auto PWINDOW = m_window.lock();
    if (!m_active || !PWINDOW || context.standalone || context.renderingSnapshot || !context.monitor || !in.framebuffer || !in.framebuffer->getTexture())
        return in;

    // Repli : autre moteur de rendu que GL, ou programme indisponible -> fenêtre intacte.
    if (!g_pHyprRenderer || g_pHyprRenderer->type() != IHyprRenderer::RT_GL || !GL::g_pHyprOpenGL)
        return in;

    const auto SHADER = gesteShader();
    if (!SHADER)
        return in;

    if (!m_start)
        m_start = clock::now();

    const double SCALE  = context.monitor->m_scale;
    const auto   CANVAS = pixelBoxForLogical(context.outputBox.copy().expand(1.0 / SCALE), SCALE);
    if (CANVAS.empty())
        return in;

    const auto OUT = g_pHyprRenderer->getWorkBuffer(ctx, CANVAS.size());
    if (!OUT || !OUT->getTexture())
        return {.framebuffer = in.framebuffer, .box = in.box, .success = false};

    // Repère local au moniteur pour la surface et l'ancre, comme context.currentBox.
    const Vector2D OFFSET = context.currentBox.pos() - PWINDOW->getFullWindowBoundingBox().pos();
    const CBox     FULL   = context.currentBox.copy().scale(SCALE);
    const CBox     INNER  = PWINDOW->getWindowMainSurfaceBox().translate(OFFSET).scale(SCALE);
    const CBox     ANCHOR = m_anchor.copy().translate(OFFSET).scale(SCALE);
    const auto     INTEX  = in.framebuffer->getTexture();
    const auto     GLB    = GL::g_pHyprOpenGL.get();

    GL::CFramebufferBindingGuard bindings{g_pHyprRenderer->glBackend()};
    auto                         state = ctx.saveDrawState();
    // Le premier tampon (celui de l'ouverture) est souvent vide : chaque geste montre alors une carte d'émail du thème,
    // et la garde à la place de la fenêtre une fois son mouvement fini, jusqu'au vrai contenu. Seule la première passe
    // de l'image sonde (le contenu) ; celle du masque du flou suit le geste sans rien lire (voir m_sondeeCetteImage).
    if (!m_pretDepuis && !m_sondeeCetteImage) {
        m_sondeeCetteImage = true;
        sonder(in.framebuffer, in.box, INNER);
    }
    g_pHyprRenderer->bindFB(ctx, OUT); // fixe aussi le viewport à la taille du tampon

    GLB->disableScissor();
    glClearColor(0.F, 0.F, 0.F, 0.F);
    glClear(GL_COLOR_BUFFER_BIT);

    const bool BLEND = GLB->blendEnabled();
    GLB->blend(false); // on écrit des couleurs prémultipliées sur un fond vide

    GLB->useShader(SHADER->shader);
    glUniform1i(SHADER->tex, 0);
    glUniform2f(SHADER->canvas, CANVAS.x, CANVAS.y);
    glUniform2f(SHADER->texOrigin, in.box.x, in.box.y);
    glUniform2f(SHADER->texSize, INTEX->m_size.x, INTEX->m_size.y);
    glUniform4f(SHADER->full, FULL.x, FULL.y, FULL.w, FULL.h);
    glUniform4f(SHADER->inner, INNER.x, INNER.y, INNER.w, INNER.h);
    glUniform4f(SHADER->anchor, ANCHOR.x, ANCHOR.y, ANCHOR.w, ANCHOR.h);
    glUniform1f(SHADER->t, m_t);
    glUniform1f(SHADER->pret, m_pret);
    // Sans couleurs envoyées par l'île : l'émail vert sombre de la maquette (email-goutte.html), filet gris-vert
    static constexpr std::array<float, 6> EMAIL = {0.176F, 0.231F, 0.200F, 0.396F, 0.475F, 0.424F};
    const auto&                           C     = m_couleurs ? *m_couleurs : EMAIL;
    glUniform3f(SHADER->surface, C[0], C[1], C[2]);
    glUniform3f(SHADER->bord, C[3], C[4], C[5]);
    glUniform1f(SHADER->scale, SCALE);
    glUniform1f(SHADER->radius, PWINDOW->presentation().rounding() * SCALE);
    glUniform1i(SHADER->mode, m_mode);

    GLB->setActiveTexture(GL_TEXTURE0);
    INTEX->bind();
    INTEX->setTexParameter(GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    INTEX->setTexParameter(GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    INTEX->setTexParameter(GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    INTEX->setTexParameter(GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);

    glBindVertexArray(SHADER->shader->getUniformLocation(SHADER_SHADER_VAO));
    glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);
    glBindVertexArray(0);
    INTEX->unbind();

    GLB->blend(BLEND);

    return {.framebuffer = OUT, .box = CANVAS, .success = true};
}
