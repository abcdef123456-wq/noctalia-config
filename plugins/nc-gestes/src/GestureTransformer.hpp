#pragma once

#include <hyprland/src/render/transformer/Transformer.hpp>

#include <GLES3/gl32.h>

#include <array>
#include <chrono>
#include <optional>

namespace NcGestes {
    // Numéro de la goutte dans le shader (u_mode) : seul geste qui dessine jusqu'à la pilule, loin du cadre de la fenêtre.
    inline constexpr int GESTE_GOUTTE   = 1;
    // Marée : son écume part sous le bord bas.
    inline constexpr int GESTE_MAREE    = 5;
    // Éventail : ses lames pivotent autour du milieu du bord bas et montent au-dessus du cadre.
    inline constexpr int GESTE_EVENTAIL = 6;
    // Feuille : soulevée, décalée et tournée, avec son ombre de papier. Rail : part de la gauche, à 45 % de sa largeur.
    inline constexpr int GESTE_FEUILLE = 15;
    inline constexpr int GESTE_RAIL    = 16;

    // Couleurs de l'île (Émail) : surface de la pilule puis accent, en RVB 0..1. Absentes : teinte par défaut du shader.
    using Couleurs = std::optional<std::array<float, 6>>;

    // Geste d'ouverture d'une fenêtre, rendu sur sa vraie texture (u_mode du shader : 1 goutte, 2..16 les autres).
    // Purement visuel : la fenêtre est déjà posée, focalisable et à sa géométrie finale.
    class CGestureTransformer : public Render::IWindowTransformer {
      public:
        // anchor : pilule de l'île, en coordonnées logiques globales (seule la goutte s'en sert, avec couleurs).
        CGestureTransformer(PHLWINDOWREF window, int mode, const CBox& anchor, const Couleurs& couleurs, std::chrono::milliseconds duration);
        virtual ~CGestureTransformer();

        virtual Render::SWindowTransformBuffer transform(Render::CRenderContext& ctx, const Render::SWindowTransformBuffer& in,
                                                         const Render::SWindowTransformContext& context) override;
        virtual bool                           active() const override;
        virtual CBox                           transformedExtents(const CBox& currentBox) const override;

        // Avance l'horloge ; false quand le geste est terminé (mouvement fini et vrai contenu entré).
        bool tick();
        void deactivate();

      private:
        using clock = std::chrono::steady_clock;

        // Sonde le contenu de la fenêtre dans fb (voir GestureTransformer.cpp) ; pose m_pretDepuis dès qu'il est là.
        void sonder(const SP<Render::IFramebuffer>& fb, const CBox& texBox, const CBox& inner);

        PHLWINDOWREF                     m_window;
        int                              m_mode;
        CBox                             m_anchor;
        Couleurs                         m_couleurs;
        std::chrono::milliseconds        m_duration;
        clock::time_point                m_created = clock::now();
        std::optional<clock::time_point> m_start; // premier rendu réel : rien n'est consommé avant le premier pixel
        // Contenu prêt : première image où la texture de la fenêtre n'est plus vide (le geste montre l'émail
        // jusque-là), au plus tard ATTENTE_CONTENU après le premier rendu.
        std::optional<clock::time_point> m_pretDepuis;
        GLuint                           m_sonde      = 0;       // tampon de lecture des cinq points sondés
        GLsync                           m_sondeFence = nullptr; // sonde en vol : lue à une image suivante
        bool                             m_sondeFlottante = false; // sonde en vol lue en GL_FLOAT (tampon FP16)
        // Une sonde au plus par image, à la première passe après tick() : celle du contenu. Avec le flou, Hyprland
        // rappelle transform() dans la même image pour le masque du flou (opaque), qui ne doit jamais être sondé.
        bool                             m_sondeeCetteImage = false;
        float                            m_t      = 0.F;
        float                            m_pret   = 0.F; // fondu du vrai contenu, 0..1
        bool                             m_active = true;
    };
}
