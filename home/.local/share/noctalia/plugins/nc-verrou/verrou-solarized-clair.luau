-- Écran de verrouillage du thème Solarized clair : la page de la pilule en grand, prise dans son viseur. L'heure, la date et
-- la place du mot de passe ont exactement la même largeur (le champ lui-même est celui de Noctalia, posé dessus par
-- verrou-solarized-clair.json).
local M = { largeur = 720, hauteur = 546, photo = { x = 328, y = 18, taille = 64 } }
local X, L = 520, 560                                  -- le bloc justifié

-- JetBrains Mono : une lettre avance de 600 millièmes. Vide à gauche et à droite de la première et de la dernière lettre,
-- en millièmes : l'encre va ainsi d'un bord à l'autre du bloc
local GRAS = { ["0"] = { 68, 68 }, ["1"] = { 83, 48 }, ["2"] = { 63, 62 }, ["3"] = { 59, 72 }, ["4"] = { 59, 92 },
  ["5"] = { 62, 70 }, ["6"] = { 53, 53 }, ["7"] = { 67, 40 }, ["8"] = { 53, 53 }, ["9"] = { 53, 53 } }
local FIN = { ["0"] = { 84, 84 }, ["1"] = { 93, 63 }, ["2"] = { 78, 75 }, ["3"] = { 74, 94 }, ["4"] = { 74, 115 },
  ["5"] = { 79, 89 }, ["6"] = { 68, 68 }, ["7"] = { 84, 57 }, ["8"] = { 70, 70 }, ["9"] = { 68, 68 } }
local DATE = { l = { 29, 48 }, m = { 57, 57 }, j = { 83, 144 }, v = { 50, 49 }, s = { 80, 80 }, d = { 83, 88 }, M = { 68, 67 },
  T = { 53, 53 }, W = { 19, 18 }, F = { 91, 73 }, S = { 68, 68 }, r = { 108, 65 }, i = { 83, 44 }, n = { 88, 86 },
  t = { 44, 77 }, e = { 80, 80 }, y = { 50, 49 }, h = { 88, 86 } }

local function lettres(s) return #string.gsub(s, "[\128-\191]", "") end

-- Taille, départ et espace entre les lettres pour que `s` remplisse le bloc ; au plus `haut` de corps, le reste en espace
local function justifie(s, vides, haut)
  local n, g, d = lettres(s), vides[string.sub(s, 1, 1)] or { 60, 60 }, vides[string.sub(s, -1)] or { 60, 60 }
  local chasse = (600 * n - g[1] - d[2]) / 1000
  local corps = math.min(haut, L / chasse)
  return corps, X - corps * g[1] / 1000, (L - corps * chasse) / (n - 1)
end

local function rvb(c) return { tonumber(string.sub(c, 2, 3), 16), tonumber(string.sub(c, 4, 5), 16), tonumber(string.sub(c, 6, 7), 16) } end
local function hexa(r, v, b) return string.format("#%02x%02x%02x", math.floor(r + .5), math.floor(v + .5), math.floor(b + .5)) end
local function meler(a, b, dose)
  a, b = rvb(a), rvb(b)
  return hexa(a[1] + (b[1] - a[1]) * dose, a[2] + (b[2] - a[2]) * dose, a[3] + (b[3] - a[3]) * dose)
end
local function clarte(c)
  c = rvb(c)
  for i, v in ipairs(c) do c[i] = v > 10 and ((v / 255 + .055) / 1.055) ^ 2.4 or v / 3295 end
  return .2126 * c[1] + .7152 * c[2] + .0722 * c[3] + .05
end
-- L'encre de Solarized est pâle : la même teinte, plus foncée et plus vive (comme LanceurSolarizedClair.qml)
local function foncer(c)
  c = rvb(c)
  local haut, bas = math.max(c[1], c[2], c[3]), math.min(c[1], c[2], c[3])
  local l = (haut + bas) / 2
  if l > 127 then return hexa(c[1], c[2], c[3]) end
  local f = haut > l and math.min(1.44, .45 * l / (haut - l)) or 0
  return hexa(.45 * l + f * (c[1] - l), .45 * l + f * (c[2] - l), .45 * l + f * (c[3] - l))
end

-- Ton message, sur deux lignes au plus. Il arrive déjà échappé : « &amp; » compte pour une lettre, un émoji pour deux
local LIGNE = 60
local function mesurer(s)                              -- largeur en lettres ; et ce qui tient sur une ligne, avec « … »
  local n, tient, i = 0, "", 1
  while i <= #s do
    local l = string.match(s, "^&[#%w]+;", i) or string.match(s, "^[^\128-\191][\128-\191]*", i) or string.sub(s, i, i)
    n = n + (string.byte(l) > 226 and 2 or 1)
    if n < LIGNE then tient = tient .. l end
    i = i + #l
  end
  return n, n <= LIGNE and s or tient .. "…"
end
local function enLignes(message)
  local l = {}
  for mot in string.gmatch(message, "%S+") do
    local essai = l[#l] and l[#l] .. " " .. mot
    if essai and (#l == 2 or mesurer(essai) <= LIGNE) then l[#l] = essai else table.insert(l, mot) end
  end
  for i, x in ipairs(l) do
    local _, tient = mesurer(x)
    l[i] = tient
  end
  return l
end

function M.svg(c)
  local k, r = c.couleurs, c.reglages
  local papier, doux, filet = k.mSurface or "#fdf6e3", k.mSurfaceVariant or "#eee8d5", k.mOutline or "#93a1a1"
  local vif, fort = k.mPrimary or "#268bd2", foncer(k.mOnSurface or "#586e75")
  -- Le bleu vif suffit pour de si grands chiffres (3:1) ; l'accent pâle d'un autre fond d'écran est foncé
  local a, b = clarte(vif), clarte(papier)
  if math.max(a, b) / math.min(a, b) < 3 then vif = c.accentTexte or fort end
  local petite = r.VERROU_HORLOGE == "petite"
  local haut = petite and 286 or 230                   -- petite horloge : la page rétrécit par le haut, le champ ne bouge pas
  local bas = 706
  M.photo.y = haut - 180 - 32

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  local function page(x, y, l, h, rayon, fond, trait) p('<rect x="%.1f" y="%.1f" width="%d" height="%d" rx="%d" fill="%s" stroke="%s"/>', x + .5, y + .5, l - 1, h - 1, rayon, fond, trait) end
  local function coins(x, y, x2, y2, b, e)
    local q = e / 2
    p('<path d="M%s %sV%sH%sM%s %sH%sV%sM%s %sV%sH%sM%s %sH%sV%s" fill="none" stroke="%s" stroke-width="%s"/>', x + q, y + b, y + q, x + b,
      x2 - b, y + q, x2 - q, y + b, x2 - q, y2 - b, y2 - q, x2 - b, x + b, y2 - q, x + q, y2 - b, vif, e)
  end
  local function texte(x, y, corps, graisse, couleur, plus, contenu)
    p('<text x="%.2f" y="%.1f" font-size="%.2f" font-weight="%d" fill="%s" %s>%s</text>', x, y, corps, graisse, couleur, plus, contenu)
  end

  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="440 180 720 546" font-family="%sJetBrains Mono, JetBrainsMono Nerd Font, DejaVu Sans Mono, monospace">',
    c.police and "'" .. c.police .. "', " or "")       -- entre guillemets : « 0xProto » serait refusé
  p('<rect x="452" y="%d" width="696" height="%d" rx="4" fill="%s" opacity=".75"/>', haut + 4, bas - haut, meler(filet, fort, .25))
  page(452, haut, 696, bas - haut, 4, papier, filet)
  page(458, haut + 6, 684, bas - haut - 12, 2, "none", meler(filet, papier, .55))
  coins(456, haut + 4, 1144, bas - 4, 30, 3)
  if c.photo then
    p('<circle cx="800" cy="%d" r="38" fill="%s" stroke="%s"/>', haut, papier, filet)
    coins(756, haut - 44, 844, haut + 44, 14, 3)
  end

  -- L'heure et la date
  local heure, jour = c.heure .. ":" .. c.minute, c.t.day
  local date = c.tr(c.jour .. " " .. (jour == 1 and "1er" or jour) .. " " .. c.mois, c.jour .. ", " .. jour .. " " .. c.mois)
  local graisse = r.VERROU_HORLOGE == "fine" and 300 or 700
  if c.police then                                     -- chasse inconnue : tout est centré, avec de la marge
    texte(800, 436, petite and 110 or 160, graisse, vif, 'text-anchor="middle"', heure)
    texte(800, 502, 40, 500, fort, 'text-anchor="middle"', date)
  else
    local corps, x = justifie(heure, graisse == 300 and FIN or GRAS, petite and 120 or 999)
    texte(x, 436, corps, graisse, vif, "", heure)
    local espace
    corps, x, espace = justifie(date, DATE, c.tr(66, 58))          -- « Friday, 1 May » : la virgule descend vers l'échec
    texte(x, 470 + corps * .73, corps, 500, fort, string.format('letter-spacing="%.2f"', espace), date)
  end

  -- La place du mot de passe : elle grandit avec l'écran, le champ de Noctalia garde 38 px et 16 px de marge. Son « Échec de
  -- l'authentification » s'écrit toujours 61 px plus haut : sous la date sur un écran de 1280 × 720, au-dessus du cadre sur un écran 4K
  page(X, 596, L, 48, 4, doux, filet)
  local message = enLignes(c.message)
  for i, l in ipairs(message) do
    texte(800, 687 - 10 * #message + 20 * (i - 1), 15, 500, fort, 'text-anchor="middle"', l)
  end
  table.insert(s, "</svg>")
  return table.concat(s)
end
return M
