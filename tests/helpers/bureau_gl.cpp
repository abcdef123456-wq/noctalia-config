// Sonde EGL/GLES hors écran : aucune connexion Wayland/X11 ni appel à Hyprland.
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES3/gl3.h>
#include <fstream>
#include <iostream>
#include <iterator>
#include <stdexcept>
#include <string>
#include <vector>

std::string lire(const char* chemin) {
    std::ifstream f(chemin, std::ios::binary);
    if (!f) throw std::runtime_error("lecture impossible");
    return {std::istreambuf_iterator<char>(f), std::istreambuf_iterator<char>()};
}
GLuint shader(GLenum type, const char* chemin) {
    auto src = lire(chemin);
    const char* p = src.c_str();
    GLuint s = glCreateShader(type);
    glShaderSource(s, 1, &p, nullptr);
    glCompileShader(s);
    GLint ok;
    glGetShaderiv(s, GL_COMPILE_STATUS, &ok);
    if (!ok) {
        char log[8192]; glGetShaderInfoLog(s, sizeof(log), nullptr, log);
        throw std::runtime_error(log);
    }
    return s;
}
int main(int argc, char** argv) {
    // vert frag W H echelle c sens mode haut.rgba bas.rgba sortie.rgba
    if (argc != 12) return 2;
    try {
        const int w = std::stoi(argv[3]), h = std::stoi(argv[4]);
        EGLDisplay d = eglGetPlatformDisplay(EGL_PLATFORM_SURFACELESS_MESA, EGL_DEFAULT_DISPLAY, nullptr);
        if (d == EGL_NO_DISPLAY || !eglInitialize(d, nullptr, nullptr)) return 77;
        eglBindAPI(EGL_OPENGL_ES_API);
        const EGLint attr[] = {EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_ES3_BIT,
                              EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_ALPHA_SIZE, 8, EGL_NONE};
        EGLConfig config; EGLint n;
        if (!eglChooseConfig(d, attr, &config, 1, &n) || n != 1) return 77;
        const EGLint ca[] = {EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE};
        EGLContext ctx = eglCreateContext(d, config, EGL_NO_CONTEXT, ca);
        const EGLint pa[] = {EGL_WIDTH, w, EGL_HEIGHT, h, EGL_NONE};
        EGLSurface surface = eglCreatePbufferSurface(d, config, pa);
        if (ctx == EGL_NO_CONTEXT || surface == EGL_NO_SURFACE || !eglMakeCurrent(d, surface, surface, ctx)) return 77;
        GLuint prog = glCreateProgram();
        glAttachShader(prog, shader(GL_VERTEX_SHADER, argv[1]));
        glAttachShader(prog, shader(GL_FRAGMENT_SHADER, argv[2]));
        glLinkProgram(prog);
        GLint ok; glGetProgramiv(prog, GL_LINK_STATUS, &ok);
        if (!ok) {
            char log[8192]; glGetProgramInfoLog(prog, sizeof(log), nullptr, log);
            throw std::runtime_error(log);
        }
        glUseProgram(prog);
        GLuint textures[2]; glGenTextures(2, textures);
        for (int i = 0; i < 2; ++i) {
            auto pixels = lire(argv[9 + i]);
            if (pixels.size() != static_cast<size_t>(w * h * 4)) throw std::runtime_error("taille texture");
            glActiveTexture(GL_TEXTURE0 + i);
            glBindTexture(GL_TEXTURE_2D, textures[i]);
            glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, w, h, 0, GL_RGBA, GL_UNSIGNED_BYTE, pixels.data());
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
        }
        glUniform1i(glGetUniformLocation(prog, "u_haut"), 0);
        glUniform1i(glGetUniformLocation(prog, "u_bas"), 1);
        glUniform2f(glGetUniformLocation(prog, "u_taille"), w, h);
        glUniform1f(glGetUniformLocation(prog, "u_echelle"), std::stof(argv[5]));
        glUniform1f(glGetUniformLocation(prog, "u_c"), std::stof(argv[6]));
        glUniform1f(glGetUniformLocation(prog, "u_sens"), std::stof(argv[7]));
        glUniform1i(glGetUniformLocation(prog, "u_mode"), std::stoi(argv[8]));
        // Palette volontairement voyante et sans bleu : une couleur écrite en dur dans une transition se verrait.
        glUniform3f(glGetUniformLocation(prog, "u_papier"), 1, 0, 0);
        glUniform3f(glGetUniformLocation(prog, "u_encre"), 0, 1, 0);
        const GLfloat pos[] = {0, 0, 1, 0, 0, 1, 1, 1};
        GLuint vao, vbo; glGenVertexArrays(1, &vao); glBindVertexArray(vao);
        glGenBuffers(1, &vbo); glBindBuffer(GL_ARRAY_BUFFER, vbo);
        glBufferData(GL_ARRAY_BUFFER, sizeof(pos), pos, GL_STATIC_DRAW);
        GLint loc = glGetAttribLocation(prog, "pos");
        glEnableVertexAttribArray(loc); glVertexAttribPointer(loc, 2, GL_FLOAT, GL_FALSE, 0, nullptr);
        glViewport(0, 0, w, h);
        glDisable(GL_DITHER);
        glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);
        std::vector<unsigned char> pixels(w * h * 4);
        glReadPixels(0, 0, w, h, GL_RGBA, GL_UNSIGNED_BYTE, pixels.data());
        if (glGetError() != GL_NO_ERROR) throw std::runtime_error("erreur GLES");
        std::ofstream out(argv[11], std::ios::binary);
        out.write(reinterpret_cast<const char*>(pixels.data()), pixels.size());
        if (!out) throw std::runtime_error("écriture impossible");
        std::cerr << glGetString(GL_RENDERER) << '\n';
        eglMakeCurrent(d, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
        eglDestroySurface(d, surface); eglDestroyContext(d, ctx); eglTerminate(d);
    } catch (const std::exception& e) {
        std::cerr << e.what() << '\n';
        return 1;
    }
}
