#pragma once

#include <hyprland/src/render/Shader.hpp>

namespace NcGestes {
    // Programme des gestes (un seul, choisi par u_mode) et emplacements de ses uniformes.
    struct SGesteShader {
        SP<CShader> shader;
        GLint tex = -1, canvas = -1, texOrigin = -1, texSize = -1, full = -1, inner = -1, anchor = -1, t = -1, scale = -1, radius = -1, mode = -1,
              pret = -1, surface = -1, bord = -1;
    };

    // Compile au premier appel (contexte EGL courant requis). nullptr si la compilation a échoué.
    SGesteShader* gesteShader();
    bool          gesteShaderFailed();

    // Programme des transitions de bureau (u_mode : 1 page, 2 pluie, 3 paravent, 14 noren, 15 rail, 16 roulement).
    struct SBureauShader {
        SP<CShader> shader;
        GLint haut = -1, bas = -1, taille = -1, c = -1, echelle = -1, sens = -1, mode = -1, papier = -1, encre = -1;
    };
    SBureauShader* bureauShader();
    bool           bureauShaderFailed();

    // Libère les programmes ; l'appelant rend le contexte EGL courant.
    void destroyShaders();
}
