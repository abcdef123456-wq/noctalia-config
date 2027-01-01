-- Automatismes : le bureau réagit tout seul.
--   Barre             : réaffichée quand une fenêtre sort du plein écran
--   Halo musical      : le halo de la fenêtre active pulse sur les basses de la musique (nc-pouls appelle nc.halo)
--   Mode jeu auto     : un jeu s'ouvre -> mode jeu ; le dernier jeu fermé -> tout revient
--   Marque-pages      : Super + Ctrl + 1…4 attache la fenêtre active à la touche, puis la ramène d'où que tu sois
--   Fenêtres flottantes : chaque appli flottante se rouvre à la taille et à la place où tu l'as laissée
-- L'état qui doit survivre aux rechargements de la config est gardé dans des fichiers (session ou ~/.local/state).

local RUN   = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/"
local STATE = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/noctalia-config/"

local function lire(chemin)
    local f = io.open(chemin)
    if not f then return nil end
    local t = f:read("a")
    f:close()
    return t
end

local function ecrire(chemin, texte)
    local f = io.open(chemin .. ".tmp", "w")
    if not f then return end
    f:write(texte)
    f:close()
    os.rename(chemin .. ".tmp", chemin)
end

-- ── Barre après le plein écran ──────────────────────────────────────────────
-- Une fenêtre sort du plein écran (Super + F, vidéo, jeu) : la barre de Noctalia est réaffichée. Avec certaines
-- versions de Noctalia et de Hyprland (Debian), elle restait cachée alors que l'île revenait.
-- Corrigé dans Hyprland 0.56 (#15370) : seulement avant, un processus de moins à chaque sortie de plein écran.
hl.on("window.fullscreen", function(w)
    if not nc.hypr_min(0, 56, 0) and w and (tonumber(w.fullscreen) or 0) == 0 then
        hl.exec_cmd("sleep 0.3; noctalia msg bar-show >/dev/null 2>&1")
    end
end)

-- Hyprland agrandit et décale la colonne quand une application demande le plein écran en scrolling. À la sortie,
-- sa largeur revient, mais le ruban reste décalé. Réaligner les deux demi-colonnes sans changer les largeurs
-- personnalisées, les piles dans une même colonne ou les bureaux défilants de plus de deux fenêtres.
local plein_defilant = {}
local function demi_colonne(w)
    local l = w.layout
    local c = l and l.column
    if c and c.width == 0.5 then return c.index end
end

hl.on("window.fullscreen", function(w)
    local a = w and w.address
    if not a then return end
    if (tonumber(w.fullscreen) or 0) ~= 0 then
        plein_defilant[a] = w.fullscreen_handler == "scrolling" or nil
        return
    end
    if not plein_defilant[a] then return end
    plein_defilant[a] = nil
    -- La largeur des colonnes est relue une fois la sortie terminée, sur le bureau encore au premier plan.
    hl.timer(function()
        local active = hl.get_active_window()
        if not (active and active.address == a and active.fullscreen == 0 and active.workspace) then return end
        local colonne = demi_colonne(active)
        if not colonne then return end
        local autre
        for _, v in ipairs(active.workspace:get_windows()) do
            if v.address ~= a and v.mapped and not v.hidden and not v.floating then
                if autre or v.fullscreen ~= 0 then return end
                autre = demi_colonne(v)
                if not autre or autre == colonne then return end
            end
        end
        if autre then hl.dispatch(hl.dsp.layout("fit all")) end
    end, { timeout = 1, type = "oneshot" })
end)
hl.on("window.close", function(w)
    if w and w.address then plein_defilant[w.address] = nil end
end)

-- ── Halo musical ────────────────────────────────────────────────────────────
-- n de 0 (silence) à 1 (basse forte) : le halo de la fenêtre active s'intensifie et s'élargit, sa bordure s'éclaircit.
-- Couleurs de départ lues au chargement (celles du fond d'écran, nc/couleurs.lua) ; n = 0 les remet telles quelles.
-- Sans effet en Économie et en mode jeu (ombres coupées).
local function argb(c)   -- « 0xAARRGGBB » -> a, r, g, b
    local a, r, g, b = tostring(c):match("0x(%x%x)(%x%x)(%x%x)(%x%x)")
    if not a then return nil end
    return tonumber(a, 16), tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
end
local function rgba(r, g, b, a)
    return string.format("rgba(%02x%02x%02x%02x)", math.floor(r + 0.5), math.floor(g + 0.5), math.floor(b + 0.5), math.floor(a + 0.5))
end
local base_portee = tonumber(hl.get_config("decoration.shadow.range")) or 22
local base_ombre  = hl.get_config("decoration.shadow.color")
local base_bord   = hl.get_config("general.col.active_border")

function nc.halo(n)
    if not nc.flou_actif then return end
    n = math.max(0, math.min(1, tonumber(n) or 0))
    local reglage = { decoration = { shadow = { range = math.floor(base_portee + n * 18 + 0.5) } } }
    -- Hyprland 0.56 : un dégradé ({ colors = … }) ; 0.55 : une couleur simple
    local a, r, g, b = argb(type(base_ombre) == "table" and base_ombre.colors and base_ombre.colors[1] or base_ombre)
    if a then reglage.decoration.shadow.color = rgba(r, g, b, a + (0xF0 - a) * n) end
    if base_bord and base_bord.colors then
        local couleurs = {}
        for _, c in ipairs(base_bord.colors) do
            local ca, cr, cg, cb = argb(c)
            if not ca then couleurs = nil break end
            local k = 0.55 * n   -- vers le blanc
            couleurs[#couleurs + 1] = rgba(cr + (255 - cr) * k, cg + (255 - cg) * k, cb + (255 - cb) * k, ca)
        end
        if couleurs then reglage.general = { col = { active_border = { colors = couleurs, angle = base_bord.angle or 45 } } } end
    end
    hl.config(reglage)
end

-- ── Mode jeu automatique ────────────────────────────────────────────────────
-- Jeux reconnus : Steam / Proton (steam_app_…), gamescope, jeux Windows (….exe), sauf Roblox et Roblox Studio, qui
-- restent ouverts pendant le travail et garderaient le mode jeu. Le profil d'énergie est l'affaire de nc.mode_jeu
-- (energie.lua). Un fichier note qu'un jeu est ouvert ; « jeu » dedans dit que le mode jeu a été mis par ici : lui seul est
-- coupé à la fin, et seulement s'il est toujours en place (un mode jeu mis ou changé à la main, Super + Alt + G, n'est
-- jamais défait par un automatisme).
local JEU_AUTO = RUN .. "nc-jeu-auto"
local MARQUE_JEU = RUN .. "nc-mode-jeu"

local function est_jeu(w)
    local c = w and w.class or ""
    if c:lower():find("roblox", 1, true) then return false end
    return c:match("^steam_app_") ~= nil or c == "gamescope" or c:lower():match("%.exe$") ~= nil
end

local function un_jeu_ouvert(sauf)
    for _, autre in ipairs(hl.get_windows() or {}) do
        if autre.address ~= sauf and est_jeu(autre) then return true end
    end
    return false
end

-- Dernier jeu fermé : mode jeu coupé seulement si on l'a mis et qu'il est toujours là (l'utilisateur l'a peut-être déjà
-- coupé)
local function revenir(note)
    os.remove(JEU_AUTO)
    if note:find("jeu", 1, true) and nc.jeu and lire(MARQUE_JEU) then nc.mode_jeu() end
end

hl.on("window.open", function(w)
    if not est_jeu(w) or lire(JEU_AUTO) then return end
    local par_ici = not nc.jeu and not lire(MARQUE_JEU)   -- pas de mode jeu en place : c'est nous qui le mettons
    ecrire(JEU_AUTO, par_ici and "jeu" or "")
    if par_ici then nc.mode_jeu() end
end)

-- Toute fenêtre qui se ferme, pas seulement un jeu : une note sans aucun jeu ouvert ne se refermerait jamais (fenêtre qui
-- n'est plus reconnue comme un jeu, jeu disparu sans window.close). Elle garderait le mode jeu, et empêcherait le prochain
-- jeu de se déclarer.
hl.on("window.close", function(w)
    local note = lire(JEU_AUTO)
    if not note or un_jeu_ouvert(w and w.address) then return end   -- un autre jeu tourne encore
    revenir(note)
end)

-- ── Marque-pages de fenêtres ────────────────────────────────────────────────
-- Super + Ctrl + N : 1er appui, la fenêtre active est attachée à N ; ensuite, N amène à elle (son bureau compris) ;
-- depuis la fenêtre marquée, N revient à la fenêtre d'avant. Super + Ctrl + Maj + N : attacher la fenêtre active à N.
local MARQUES = RUN .. "nc-marques"

local function marques()
    local m = {}
    for n, adr in (lire(MARQUES) or ""):gmatch("(%d+)=(%S+)") do m[tonumber(n)] = adr end
    return m
end

local function sauver(m)
    local t = {}
    for n, adr in pairs(m) do t[#t + 1] = n .. "=" .. adr end
    ecrire(MARQUES, table.concat(t, "\n"))
end

local function fenetre(adr)
    for _, w in ipairs(hl.get_windows()) do
        if w.address == adr then return w end
    end
end

local function notifier(titre, texte)
    hl.exec_cmd(string.format("notify-send -a %s -t 1800 %s %s", nc.guillemets(nc.t("Fenêtres", "Windows")),
        nc.guillemets(titre), nc.guillemets(texte)))
end

local function attacher(n)
    local w = hl.get_active_window()
    if not w then return end
    local m = marques()
    m[n] = w.address
    sauver(m)
    notifier(nc.t("Marque-page ", "Bookmark ") .. n, (w.class or "")
        .. nc.t(" — Super + Ctrl + " .. n .. " pour y revenir", " — Super + Ctrl + " .. n .. " to come back to it"))
end

local function rappeler(n)
    local m = marques()
    local cible = m[n] and fenetre(m[n])
    if not cible then return attacher(n) end
    local active = hl.get_active_window()
    if active and active.address == cible.address then
        hl.dispatch(hl.dsp.focus({ last = true }))
    else
        hl.dispatch(hl.dsp.focus({ window = "address:" .. cible.address }))
    end
end

nc.attacher, nc.rappeler = attacher, rappeler   -- aussi pour hyprctl eval / tes scripts

for n = 1, 4 do
    local code = 9 + n
    hl.bind("SUPER + CTRL + code:" .. code, function() rappeler(n) end,
        { description = "Fenêtres|" .. nc.t("Marque-pages : attacher, puis rappeler la fenêtre (1…4)",
            "Bookmarks: attach, then recall the window (1…4)") })
    hl.bind("SUPER + CTRL + SHIFT + code:" .. code, function() attacher(n) end,
        { description = "Fenêtres|" .. nc.t("Marque-pages : rattacher la fenêtre active (1…4)",
            "Bookmarks: reattach the active window (1…4)") })
end

-- Fenêtres de l'île qui prennent toute la place d'une fenêtre rangée seule (voir « Cockpit JARVIS » plus bas) :
-- ni mémorisées ici, ni centrées par la règle souris-libres
local PLEINE_PLACE = { ["JARVIS"] = true, ["Réglages du bureau"] = true, ["Desktop settings"] = true }

-- ── Mémoire des fenêtres flottantes ─────────────────────────────────────────
-- À la fermeture d'une fenêtre flottante, sa taille et sa place (en proportion de l'écran) sont notées par appli ;
-- à sa prochaine ouverture flottante, elle les retrouve. Exclues : terminal déroulant, sélecteur de l'espace de code, incrustation vidéo, jeux,
-- cockpit JARVIS (sa place est fixe, voir plus bas).
-- Fenêtre VPN de l'île (Vpn.qml, titre exact « VPN ») : placée plus bas, jamais mémorisée
local FENETRE_VPN = "VPN"
local FENETRE_GARMIN = "Garmin"   -- Garmin.qml, même traitement que le VPN
local FENETRE_CLOUD = "Cloud JARVIS"   -- CloudPanneau.qml, même traitement
local MEMOIRE = STATE .. "fenetres-flottantes"
os.execute("mkdir -p '" .. STATE .. "'")

local function cle(w)
    return (w.class or "") .. "|" .. (w.initial_title or "")
end

local function exclue(w)
    local c, t = w.class or "", w.initial_title or ""
    return c == "" or c == "dropterm" or c == "nc-code" or c == "fingerpop" or est_jeu(w) or w.pinned
        or c:lower():match("%.exe$") ~= nil          -- Roblox Studio aussi : ses boîtes Windows ne sont pas mémorisées
        or t:match("[Pp]icture") ~= nil or t:match("Incrustation") ~= nil
        or PLEINE_PLACE[t] or PLEINE_PLACE[w.title or ""]
        or (w.class == "org.quickshell" and (t == FENETRE_VPN or w.title == FENETRE_VPN or t == FENETRE_GARMIN or w.title == FENETRE_GARMIN
            or t == FENETRE_CLOUD or w.title == FENETRE_CLOUD))
end

-- Les 200 dernières seulement (un titre qui change à chaque fois en créerait sans fin) : le fichier est dans l'ordre
-- d'usage, la plus ancienne en haut
local MEMOIRE_MAX = 200

local function memoire()
    local m, ordre = {}, {}
    -- Les coordonnées peuvent être négatives ; le dernier égal sépare la clé brute des quatre nombres.
    for ligne in (lire(MEMOIRE) or ""):gmatch("[^\n]+") do
        local propre = ligne:gsub("\r$", "")
        local k, x, y, l, h = propre:match("^(.+)=(-?[%d.]+),(-?[%d.]+),([%d.]+),([%d.]+)$")
        local v = { tonumber(x), tonumber(y), tonumber(l), tonumber(h) }
        local valide = k ~= nil
        for i = 1, 4 do
            if not (v[i] and v[i] > -math.huge and v[i] < math.huge) then valide = false break end
        end
        if valide and v[3] > 0 and v[4] > 0 then
            if not m[k] then ordre[#ordre + 1] = k end
            m[k] = v
        end
    end
    return m, ordre
end

local function ecran(w)
    local mon = w.monitor or hl.get_active_monitor()
    if not mon then return nil end
    local l, h = mon.width, mon.height
    if not (l and h and l > 0 and h > 0) then return nil end
    local s = (mon.scale and mon.scale > 0) and mon.scale or 1
    -- Comme l'aimant : les dimensions sont données avant la rotation de l'écran.
    if (tonumber(mon.transform) or 0) % 2 == 1 then l, h = h, l end
    return mon.x or 0, mon.y or 0, l / s, h / s
end

local function xy(v)
    if type(v) ~= "table" then return nil end
    return v.x or v[1], v.y or v[2]
end

hl.on("window.close", function(w)
    if not w or not w.floating or exclue(w) then return end
    if (tonumber(w.fullscreen) or 0) ~= 0 then return end   -- maximisée ou en plein écran : pas sa vraie place
    local mx, my, lw, lh = ecran(w)
    local x, y = xy(w.at)
    local l, h = xy(w.size)
    if not (lw and x and l) then return end
    local m, ordre = memoire()
    local k = cle(w)
    if m[k] then   -- la plus récemment utilisée passe en bas
        for i, autre in ipairs(ordre) do
            if autre == k then table.remove(ordre, i) break end
        end
    end
    m[k] = { (x - mx) / lw, (y - my) / lh, l / lw, h / lh }
    ordre[#ordre + 1] = k
    while #ordre > MEMOIRE_MAX do m[table.remove(ordre, 1)] = nil end
    local t = {}
    for _, nom in ipairs(ordre) do
        local v = m[nom]
        t[#t + 1] = string.format("%s=%.4f,%.4f,%.4f,%.4f", nom, v[1], v[2], v[3], v[4])
    end
    ecrire(MEMOIRE, table.concat(t, "\n"))
end)

hl.on("window.open", function(w)
    if not w or not w.floating or exclue(w) then return end
    local v = memoire()[cle(w)]
    if not v then return end
    local mx, my, lw, lh = ecran(w)
    if not lw then return end
    local l, h = math.floor(v[3] * lw + 0.5), math.floor(v[4] * lh + 0.5)
    if l < 120 or h < 80 then return end
    hl.dispatch(hl.dsp.window.resize({ x = l, y = h, window = w }))
    hl.dispatch(hl.dsp.window.move({ x = math.floor(mx + v[1] * lw + 0.5), y = math.floor(my + v[2] * lh + 0.5), window = w }))
end)

-- ── Cockpit JARVIS et fenêtre des réglages ─────────────────────────────────
-- Des fenêtres classiques (règles jarvis-cockpit et nc-reglages-fenetre : flottantes, bordure et arrondi de Hyprland)
-- à la place et à la taille d'une fenêtre rangée seule : la zone utile de leur écran (sous la barre et les panneaux
-- réservés) moins la marge des fenêtres (FENETRES_MARGE). Placées ici, à l'ouverture : la zone réservée n'est connue
-- qu'à ce moment-là, et une fenêtre maximisée par Hyprland n'aurait pas les marges.
hl.on("window.open", function(w)
    if not w or not w.floating or not PLEINE_PLACE[w.title or w.initial_title or ""] then return end
    local m = w.monitor or hl.get_active_monitor()
    local mx, my, lw, lh = ecran(w)
    if not (m and lw) then return end
    local r = nc.reserve(m)          -- place de la barre (lue autrement sous Hyprland 0.55)
    local rg, rh, rd, rb = r.left or r[1] or 0, r.top or r[2] or 0, r.right or r[3] or 0, r.bottom or r[4] or 0
    local g = nc.reglage("FENETRES_MARGE", 10)
    local arrondi = function(v) return math.floor(v + 0.5) end     -- 2560 / 1,6 vaut 1599,999… en virgule flottante
    hl.dispatch(hl.dsp.window.resize({ x = arrondi(lw - rg - rd - 2 * g), y = arrondi(lh - rh - rb - 2 * g), window = w }))
    hl.dispatch(hl.dsp.window.move({ x = arrondi(mx + rg + g), y = arrondi(my + rh + g), window = w }))
end)

-- Fenêtre VPN de l'île (règle nc-vpn-fenetre : flottante) : centrée dans la zone utile de son écran (sous la barre), 900 de large
-- au plus et 90 % de la hauteur utile au plus (son contenu défile). Placée ici, à l'ouverture, et non par une règle size/move.
hl.on("window.open", function(w)
    local titre = w and (w.title or w.initial_title or "") or ""
    if not w or not w.floating or w.class ~= "org.quickshell" or not (titre == FENETRE_VPN or titre == FENETRE_GARMIN or titre == FENETRE_CLOUD) then return end
    local m = w.monitor or hl.get_active_monitor()
    local mx, my, lw, lh = ecran(w)
    if not (m and lw) then return end
    local r = nc.reserve(m)
    local rg, rh, rd, rb = r.left or r[1] or 0, r.top or r[2] or 0, r.right or r[3] or 0, r.bottom or r[4] or 0
    local arrondi = function(v) return math.floor(v + 0.5) end
    local zl, zh = lw - rg - rd, lh - rh - rb
    local l, h = arrondi(math.min(900, zl * 0.92)), arrondi(math.min(780, zh * 0.9))
    hl.dispatch(hl.dsp.window.resize({ x = l, y = h, window = w }))
    hl.dispatch(hl.dsp.window.move({ x = arrondi(mx + rg + (zl - l) / 2), y = arrondi(my + rh + (zh - h) / 2), window = w }))
end)

-- Couvercle du portable : en mode « l'écran s'éteint, le PC continue » (nc-reglages, COUVERCLE=ecran), nc-couvercle
-- éteint l'écran et verrouille en fermant, rallume en ouvrant (sinon il ne fait rien : le système met en veille)
pcall(hl.bind, "switch:on:Lid Switch",  hl.dsp.exec_cmd("~/.local/bin/nc-couvercle ferme"), { locked = true })
pcall(hl.bind, "switch:off:Lid Switch", hl.dsp.exec_cmd("~/.local/bin/nc-couvercle ouvre"), { locked = true })

-- Plantage de Quickshell (l'île) : il se relance tout seul, mais ouvrait en plus une fenêtre de rapport en anglais
-- (« Quickshell has crashed »). Elle est fermée et remplacée par une notification ; le détail reste dans
-- ~/.cache/quickshell/crashes et dans « nc-diag rapport ». Cas connu : une erreur de PipeWire (casque qui se
-- déconnecte, appli audio qui se ferme) fait réinitialiser sa connexion au son, et il plante pendant ce temps-là.
local rapports_vus = {}
local function rapport_quickshell(w)
    if not w or w.class ~= "org.quickshell" or rapports_vus[w.address] then return end
    -- La classe est aussi celle des fenêtres normales, dont le cockpit JARVIS.
    -- Le vrai rapport est un processus distinct, lancé avec ces marqueurs par Quickshell
    -- (src/crash/main.cpp, qsCheckCrash). Sans preuve, laisser la fenêtre ouverte.
    local pid = tonumber(w.pid)
    if not pid or pid < 1 or pid ~= math.floor(pid) then return end
    local environnement = lire(string.format("/proc/%d/environ", pid))
    if not environnement then return end
    environnement = "\0" .. environnement
    local plante = environnement:match("%z__QUICKSHELL_CRASH_DUMP_PID=(%d+)%z")
    local dump = environnement:match("%z__QUICKSHELL_CRASH_DUMP_FD=(%d+)%z")
    if not plante or tonumber(plante) < 1 or not dump then return end
    rapports_vus[w.address] = true
    -- Fermée un instant après son ouverture (tout de suite, la demande arrivait trop tôt et était ignorée)
    local q = nc.guillemets
    hl.exec_cmd("sleep 0.4; hyprctl dispatch \"hl.dsp.window.close({ window = 'address:" .. w.address .. "' })\"; notify-send -a "
        .. q(nc.t("Île dynamique", "Dynamic Island")) .. " -i dialog-warning " .. q(nc.t("L’île a redémarré", "The island restarted")) .. " "
        .. q(nc.t("Quickshell a planté (souvent un souci de son) et s’est relancé tout seul. Détails : nc-diag rapport",
            "Quickshell crashed (often an audio glitch) and restarted on its own. Details: nc-diag report")))
end
hl.on("window.open", rapport_quickshell)
hl.on("window.class", rapport_quickshell)

-- Terminaux des bureaux cachés (terminal déroulant, bloc-notes) : moitié moins transparents que les autres, car il n'y a pas
-- de flou derrière (nc/regles.lua). kitty reprend l'opacité de sa configuration chaque fois qu'il la relit : ceux qui le lui
-- demandent (nc-reglages, nc-theme-sync) rechargent ensuite Hyprland, qui repasse ici.
-- shortcut: l'opacité vaut pour tout le processus kitty ; à revoir si plusieurs fenêtres en partagent un (--single-instance)
local opacites = {}                                         -- processus kitty caché → l'opacité demandée
local function opacite_cachee(w, ws, attente)
    if not w or not w.pid or (w.class ~= "kitty" and w.class ~= "dropterm") then return end
    local o, nom = nc.reglage("TERMINAL_OPACITE", 88), ws and ws.name
    local voulue = o < 100 and (nom == "special:term" or nom == "special:magic") and string.format("%.3f", (o + 100) / 200) or nil
    if not voulue and not opacites[w.pid] then return end
    -- Au retour, « --toggle » sur la valeur en place : kitty revient à celle de sa configuration. Plusieurs essais : un kitty
    -- neuf montre sa fenêtre une centaine de ms avant de répondre
    hl.exec_cmd(string.format('%sfor i in $(seq 20); do kitty @ --to "unix:$XDG_RUNTIME_DIR/kitty-%d" '
        .. 'set-background-opacity --all %s >/dev/null 2>&1 && break; sleep 0.05; done',
        attente or "", w.pid, voulue or "--toggle " .. opacites[w.pid]))
    opacites[w.pid] = voulue
end
hl.on("window.open", function(w) opacite_cachee(w, w and w.workspace) end)
hl.on("window.move_to_workspace", function(w, ws) opacite_cachee(w, ws) end)
hl.on("config.reloaded", function()
    for _, w in ipairs(hl.get_windows() or {}) do opacite_cachee(w, w.workspace, "sleep 0.5; ") end     -- kitty relit en 20 à 100 ms
end)

-- Terminal déroulant (Super + touche sous Échap, bureau caché « special:term ») : rangé dès qu'on va ailleurs — une autre
-- fenêtre activée (clic, Alt + Tab, appli qui s'ouvre) ou un autre bureau ; il revient tel quel au prochain appel.
-- Ce qu'on y lance s'ouvre sur le bureau du dessous.
-- Un clic sur le bureau vide à côté : l'île le range aussi (nc-ile, RangeTerminal.qml).
local function ecran_du_terminal()
    for _, m in ipairs(hl.get_monitors()) do
        local s = m.active_special_workspace
        if s and s.name == "special:term" then return m end
    end
end
local function ranger_terminal(m, w)
    local actif = hl.get_active_monitor()
    -- toggle_special agit sur l'écran actif : passer un instant sur celui du terminal, puis revenir à la fenêtre choisie
    if actif and actif.name ~= m.name then hl.dispatch(hl.dsp.focus({ monitor = m.name })) end
    hl.dispatch(hl.dsp.workspace.toggle_special("term"))
    if w and actif and actif.name ~= m.name then hl.dispatch(hl.dsp.focus({ window = "address:" .. w.address })) end
end
hl.on("window.active", function(w)
    if not w or not w.workspace or w.workspace.name == "special:term" then return end
    local m = ecran_du_terminal()
    if m then ranger_terminal(m, w) end
end)
hl.on("workspace.active", function(ws)
    if not ws or not ws.name or ws.name:sub(1, 8) == "special:" then return end
    local m = ecran_du_terminal()
    if m and ws.monitor and ws.monitor.name == m.name then ranger_terminal(m) end
end)
-- Une appli lancée depuis le terminal déroulant (ou pendant qu'il est sorti) s'ouvre sur le bureau affiché dessous, pas
-- dans le bureau caché : elle y prend la main, et le terminal se range (window.active ci-dessus)
hl.on("window.open", function(w)
    if not w or not w.workspace or w.workspace.name ~= "special:term" then return end
    if (w.class or "") == "dropterm" or (w.initial_class or "") == "dropterm" then return end
    local m = w.monitor or hl.get_active_monitor()
    local ws = m and m.active_workspace
    if not ws then return end
    hl.dispatch(hl.dsp.window.move({ workspace = ws.id, follow = false, window = w }))
    hl.dispatch(hl.dsp.focus({ window = "address:" .. w.address }))
end)

-- Fenêtre réduite (nc-fenetre : bureau caché « special:reduites ») activée par le dock, Alt + Tab ou une notification :
-- elle revient sur le bureau affiché au lieu d'ouvrir le bureau caché par-dessus. Masquée par un plein écran qui masque
-- (voir plus bas), « aller » fait aussi quitter le maximisé à son propriétaire et rend toutes ses masquées
hl.on("window.active", function(w)
    if w and w.workspace and w.workspace.name == "special:reduites" then
        hl.exec_cmd("~/.local/bin/nc-fenetre aller " .. w.address)
    end
end)

-- ── Plein écran qui masque (nc-fenetre plein-masquer, réglage AIMANT_PLEIN_MASQUE) ────────────────────────────────────
-- Le propriétaire quitte le maximisé ou se ferme : ses fenêtres masquées reviennent. Aucun travail, aucun processus tant
-- que le fichier des propriétaires est absent ou vide ; ni boucle ni minuteur.
local PLEIN = RUN .. "nc-reduites-plein"
local function est_proprietaire(adresse)
    if type(adresse) ~= "string" or not adresse:match("^0x%x+$") then return false end
    local t = lire(PLEIN)
    if not t or t == "" then return false end
    return t:find("^" .. adresse .. " ") ~= nil or t:find("\n" .. adresse .. " ") ~= nil
end
local function plein_rendre(w)
    if w and est_proprietaire(w.address) then hl.exec_cmd("~/.local/bin/nc-fenetre plein-rendre " .. w.address) end
end
-- Plus du tout maximisée ni en plein écran (0 ; maximisée = 1, plein écran = 2). Seulement une sortie DURABLE, relue
-- après 150 ms : Super + V sur une fenêtre maximisée la fait sortir puis rentrer aussitôt (changeFloatingMode de
-- Hyprland), et les masquées revenaient sous une fenêtre toujours maximisée. Rien n'est armé pour une non-propriétaire
hl.on("window.fullscreen", function(w)
    if not (w and (tonumber(w.fullscreen) or 0) == 0 and est_proprietaire(w.address)) then return end
    local a = w.address
    hl.timer(function()
        for _, v in ipairs(hl.get_windows() or {}) do
            if v.address == a then
                if (tonumber(v.fullscreen) or 0) == 0 then plein_rendre(v) end
                return        -- encore maximisée : rien ; fermée entre-temps : window.close s'en est chargé
            end
        end
    end, { timeout = 150, type = "oneshot" })
end)
hl.on("window.close", plein_rendre)
