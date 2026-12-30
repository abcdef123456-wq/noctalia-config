--!nonstrict
-- nc/verrou : heure de l'écran de verrouillage, comme sur iPhone : petit cadenas (ou ta photo), date au-dessus, très
-- grande heure, et un message à toi en dessous si tu en as mis un.
-- Réglages (nc-reglages → Verrouillage) : VERROU_HORLOGE (grande, fine, petite), VERROU_PHOTO (oui/non),
-- VERROU_MESSAGE (texte ; « aucun » : rien), VERROU_POLICE (familles installées séparées par des virgules ; vide : police de
-- Noctalia), VERROU_COULEUR (blanc, accent ; encre foncée si le fond derrière est trop clair). Relus chaque minute. La batterie et la musique suivent le même réglage.
-- Taille : box_width / box_height du widget dans config.toml (640 × 280).

-- Langue (nc-reglages → Apparence → Langue : auto, fr, en ; auto = celle du système) : tr("texte français", "English text")
local function env(nom)
  local v = noctalia.getenv and noctalia.getenv(nom)
  return (v and v ~= "") and v or nil
end
local function langue()
  local l = env("NC_LANGUE")
  if l ~= "fr" and l ~= "en" then
    local conf = noctalia.readFile(noctalia.expandPath("~/.config/nc/reglages.conf")) or ""
    for k, v in string.gmatch(conf, "([%u%d_]+)=([^\n]*)") do
      if k == "LANGUE" then l = string.match(v, '^%s*"?(%a*)') end
    end
  end
  if l ~= "fr" and l ~= "en" then
    local loc = env("LC_ALL") or env("LC_MESSAGES") or env("LANG")
      or string.match(noctalia.readFile("/etc/locale.conf") or "", 'LANG="?([%w_.@-]+)') or ""
    l = string.sub(loc, 1, 2) == "fr" and "fr" or "en"
  end
  return l
end
local EN = langue() == "en"
local function tr(fr, en) return EN and en or fr end

local L, H = 640, 280
local JOURS = { "dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi" }
local MOIS = { "janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre",
  "novembre", "décembre" }
local DAYS = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
  "November", "December" }
local PHOTO = noctalia.expandPath("~/.face")
local derniere = ""

-- Réglages : ceux du style (style.conf), puis les tiens (reglages.conf)
local function reglages()
  local r = {}
  for _, nom in ipairs({ "~/.config/nc/style.conf", "~/.config/nc/reglages.conf" }) do
    local t = noctalia.readFile(noctalia.expandPath(nom)) or ""
    for k, v in string.gmatch(t, "([%u%d_]+)=([^\n]*)") do
      r[k] = string.gsub(string.gsub(v, "^%s+", ""), "%s+$", "")
    end
  end
  return r
end

-- DEBUT choix : fonctions pures (sous-ensemble commun à Lua et Luau), testées avec lua dans tests/test_verrou_police_couleur.py
-- Première famille de la liste « A, B » présente dans installees (table nom -> true) ; nil : pas de fontFamily
local function choisirPolice(valeur, installees)
  if type(valeur) ~= "string" or type(installees) ~= "table" then return nil end
  for brut in string.gmatch(valeur .. ",", "([^,]*),") do
    local nom = string.gsub(string.gsub(brut, "^%s+", ""), "%s+$", "")
    if nom ~= "" and installees[nom] then return nom end
  end
  return nil
end
-- Familles de la sortie de « fc-list : family » (une ligne par police, alias séparés par des virgules)
local function famillesInstallees(sortie)
  local t = {}
  for ligne in string.gmatch(tostring(sortie or ""), "[^\n]+") do
    for nom in string.gmatch(ligne .. ",", "([^,]*),") do t[nom] = true end
  end
  return t
end
-- FIN choix

-- DEBUT couleur : identique dans heure, batterie et musique (tests/test_verrou_police_couleur.py le vérifie) ; Lua et Luau
-- Blanc, ou mPrimary de colors.json si VERROU_COULEUR=accent ; fichier absent, de plus de 64 Ko ou mal formé : blanc
local BLANC = "#ffffff"
local function choisirCouleur(reglage, json)
  if reglage ~= "accent" or type(json) ~= "string" or #json > 65536 then return BLANC end
  local c = string.match(json, '"mPrimary"%s*:%s*"(#%x%x%x%x%x%x)"')
  return c or BLANC
end
-- VERROU_COULEUR dans style.conf puis reglages.conf ; la couleur n'est lue que pour « accent »
local function couleurVerrou(reglage)
  if reglage == nil then
    for _, nom in ipairs({ "~/.config/nc/style.conf", "~/.config/nc/reglages.conf" }) do
      local t = noctalia.readFile(noctalia.expandPath(nom)) or ""
      for k, v in string.gmatch(t, "([%u%d_]+)=([^\n]*)") do
        if k == "VERROU_COULEUR" then reglage = string.gsub(string.gsub(v, "^%s+", ""), "%s+$", "") end
      end
    end
  end
  if reglage ~= "accent" then return BLANC end
  return choisirCouleur(reglage, noctalia.readFile(noctalia.expandPath("~/.config/noctalia/colors.json")))
end
-- FIN couleur

-- DEBUT encre : fonctions pures (Lua et Luau), testées avec lua dans tests/test_lisibilite.py
local function clarte(a, b, part)                                -- luminance de a, voilée par une part de b
  local somme = 0
  for i, poids in ipairs({ 0.2126, 0.7152, 0.0722 }) do
    local va, vb = tonumber(string.sub(a, 2 * i, 2 * i + 1), 16), tonumber(string.sub(b, 2 * i, 2 * i + 1), 16)
    local v = (va * (1 - part) + vb * part) / 255
    somme = somme + poids * (v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4)
  end
  return somme
end
local function contraste(x, y) return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05) end

-- La couleur demandée si elle se lit (3:1, grand texte) sur `fond`, sinon blanc, sinon une encre foncée. `fond` : couleur du
-- fond d'écran derrière l'heure (nc-wallpaper-colors), sous le voile du verrou de Noctalia (30 % de mSurface) ; inconnue :
-- la couleur demandée
local ENCRE = "#111111"
local function lisibleSur(couleur, fond, json)
  fond = string.match(type(fond) == "string" and fond or "", "^#%x%x%x%x%x%x")
  if not fond then return couleur end
  local surface = string.match(type(json) == "string" and json or "", '"mSurface"%s*:%s*"(#%x%x%x%x%x%x)"') or fond
  local derriere = clarte(fond, surface, 0.3)
  for _, c in ipairs({ couleur, BLANC }) do
    if contraste(clarte(c, c, 0), derriere) >= 3 then return c end
  end
  return ENCRE
end
-- FIN encre

local polices = nil        -- liste fc-list, lue une seule fois au démarrage (nil tant qu'elle n'est pas arrivée)
if noctalia.runAsync then
  noctalia.runAsync({ "fc-list", ":", "family" }, function(r)
    -- réponse inattendue : polices reste nil (police de Noctalia), et rien n'est redessiné
    if type(r) ~= "table" or type(r.stdout) ~= "string" then return end
    polices = famillesInstallees(r.stdout)
    derniere = ""                           -- redessin à la prochaine seconde
  end, 5000)
end

-- DEBUT theme : verrou dessiné par un thème (Lua et Luau), testé avec lua dans tests/test_presentations_themes.py
-- verrou-<thème>.luau, à côté de ce fichier, rend { largeur, hauteur, svg = function(c) ... end [, photo = { x, y, taille }] } :
-- une image SVG entière, heure comprise. Sa place à l'écran : verrou-<thème>.json, posée par nc-verrou-place dans
-- zx-verrou.toml. Fichier absent, ou places de ce thème pas (encore) posées : dessin commun
local function verrouDuTheme()
  local style = string.match("\n" .. (noctalia.readFile(noctalia.expandPath("~/.config/nc/style.conf")) or ""), "\nSTYLE=([%w-]+)")
  local config = env("NOCTALIA_CONFIG_HOME") or env("XDG_CONFIG_HOME") or noctalia.expandPath("~/.config")
  local places = noctalia.readFile(config .. "/noctalia/zx-verrou.toml") or ""
  if not style or not string.find(places, "\n# Places du thème " .. style .. "\n", 1, true) then return nil end
  local ok, m = pcall(function() return require("./verrou-" .. style .. ".luau") end)
  return ok and m or nil
end
local function xml(s)                                            -- texte à toi, sûr dans le SVG
  return (string.gsub(string.gsub(s, "%c", " "), "[&<>\"']", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&#39;" }))
end
local DOSSIER, ecrits = nil, {}                                  -- images SVG : en mémoire (dossier de session), jamais gardées
local function image(svg, m, opacite)
  if not DOSSIER then
    DOSSIER = (noctalia.getenv("XDG_RUNTIME_DIR") or noctalia.expandPath("~/.cache/nc")) .. "/nc-verrou"
    noctalia.mkdirAll(DOSSIER)
    for _, nom in ipairs(noctalia.listDir(DOSSIER) or {}) do noctalia.removeFile(DOSSIER .. "/" .. nom) end
  end
  local somme = 5381
  for i = 1, #svg do somme = (somme * 33 + string.byte(svg, i)) % 4294967296 end
  local chemin = string.format("%s/%08x.svg", DOSSIER, somme)
  if not ecrits[chemin] then assert(noctalia.writeFile(chemin, svg)) end    -- refusé : dessin commun
  ecrits[chemin] = true                                          -- tout de suite : effacée même si la suite du dessin échoue
  return ui.image({ key = chemin, path = chemin, width = m.largeur, height = m.hauteur, fit = "contain", opacity = opacite }), chemin
end

-- L'accent d'un fond d'écran clair peut être trop pâle pour écrire sur le papier : mêlé d'encre jusqu'à 4,5:1
local function accentTexte(k)
  local accent, encre, papier = k.mPrimary, k.mOnSurface, k.mSurface
  if not (accent and encre and papier) then return accent end
  for dose = 0, 1, 0.1 do
    if contraste(clarte(accent, encre, dose), clarte(papier, papier, 0)) >= 4.5 then
      local c = "#"
      for i = 2, 6, 2 do
        c = c .. string.format("%02x", math.floor(tonumber(string.sub(accent, i, i + 1), 16) * (1 - dose) + tonumber(string.sub(encre, i, i + 1), 16) * dose + 0.5))
      end
      return c
    end
  end
  return encre
end

-- c : ce que reçoit le thème. La minute suivante est chargée d'avance, invisible : une image qui change de fichier disparaît
-- le temps de son chargement, l'heure clignoterait chaque minute
local function dessinDuTheme(m, c)
  local enfants, gardes = {}, {}
  c.accentTexte = accentTexte(c.couleurs)
  for i, quand in ipairs({ c.maintenant, c.maintenant + 60 }) do
    local t = os.date("*t", quand)
    c.t, c.heure, c.minute = t, string.format("%02d", t.hour), string.format("%02d", t.min)
    c.jour, c.mois = tr(JOURS[t.wday], DAYS[t.wday]), tr(MOIS[t.month], MONTHS[t.month])
    -- Semaine ISO : celle du jeudi, pris à midi (Luau n'a pas le « %V » de os.date)
    local jeudi = os.date("*t", quand + (4 - (t.wday + 5) % 7 - 1) * 86400 + (12 - t.hour) * 3600)
    c.semaine = math.floor((jeudi.yday - 1) / 7) + 1
    local noeud, chemin = image(m.svg(c), m, i == 1 and 1 or 0)
    table.insert(enfants, noeud)
    gardes[chemin] = true
  end
  for chemin in pairs(ecrits) do
    if not gardes[chemin] then noctalia.removeFile(chemin) end
  end
  ecrits = gardes
  if c.photo and m.photo then
    table.insert(enfants, ui.image({ path = c.photo, width = m.photo.taille, height = m.photo.taille, fit = "cover",
      radius = m.photo.taille / 2, translateX = m.photo.x, translateY = m.photo.y - 2 * m.hauteur }))
  end
  return ui.column({ width = m.largeur, height = m.hauteur, align = "start", justify = "start", gap = 0 }, enfants)
end
-- FIN theme

function rendre()
  EN = langue() == "en"                     -- relue chaque minute, comme les réglages
  local t = os.date("*t")
  local heure = string.format("%02d:%02d", t.hour, t.min)
  derniere = heure
  local r = reglages()
  local horloge = r.VERROU_HORLOGE or "grande"
  local message = r.VERROU_MESSAGE or ""
  if message == "aucun" then message = "" end
  local photo = r.VERROU_PHOTO == "oui" and noctalia.readFile(PHOTO) ~= nil
  local taille, graisse = 150, "bold"
  if horloge == "fine" then graisse = "regular" elseif horloge == "petite" then taille, graisse = 96, "semibold" end
  if message ~= "" and taille > 130 then taille = 130 end        -- place pour le message
  local fond = noctalia.readFile(noctalia.expandPath("~/.cache/nc/verrou-fond"))
  local palette = noctalia.readFile(noctalia.expandPath("~/.config/noctalia/colors.json"))
  local couleur = lisibleSur(couleurVerrou(r.VERROU_COULEUR or ""), fond, palette)
  local clair = lisibleSur(BLANC, fond, palette)                 -- cadenas et message : blancs, ou à l'encre eux aussi
  local police = polices and choisirPolice(r.VERROU_POLICE, polices)
  local theme = verrouDuTheme()
  if theme then
    local couleurs = {}
    for nom, c in string.gmatch(palette or "", '"(m%a+)"%s*:%s*"(#%x%x%x%x%x%x)"') do couleurs[nom] = c end
    local ok, noeud = pcall(dessinDuTheme, theme, { maintenant = os.time(), tr = tr, couleurs = couleurs, reglages = r,
      message = xml(message), photo = photo and PHOTO, police = police and xml(police) })
    if ok then desktopWidget.render(noeud) return end
  end
  local haut = photo and ui.image({ path = PHOTO, width = 56, height = 56, fit = "cover", radius = 28 })
    or ui.glyph({ name = "lock", size = 22, color = clair, opacity = 0.85 })
  local enfants = {
    haut,
    ui.label({ text = tr(JOURS[t.wday] .. " " .. t.day .. " " .. MOIS[t.month], DAYS[t.wday] .. ", " .. MONTHS[t.month] .. " " .. t.day), fontSize = 24, fontWeight = "semibold",
      color = couleur, opacity = 0.9, fontFamily = police }),
    ui.label({ text = heure, fontSize = taille, fontWeight = graisse, color = couleur, fontFamily = police }),
  }
  if message ~= "" then
    table.insert(enfants, ui.label({ text = message, fontSize = 17, fontWeight = "semibold", color = clair, opacity = 0.8 }))
  end
  desktopWidget.render(ui.column({ width = L, height = H, align = "center", justify = "center", gap = 2 }, enfants))
end

-- Énergie : écran éteint (fichier nc-ecran-eteint de nc-ecran), rien n'est relu ni redessiné ; l'heure juste dès le rallumage
local ETEINT = (noctalia.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/nc-ecran-eteint"

function update()
  -- Chaque minute (et dès qu'un réglage change, à la minute suivante)
  if noctalia.fileExists(ETEINT) then return end
  if os.date("%H:%M") ~= derniere then rendre() end
end

noctalia.setUpdateInterval(1000)
rendre()
