-- Écran de verrouillage du thème Noir pur : l'écran est éteint, et l'heure y est découpée. Dans les chiffres, ton fond d'écran.
-- L'image déborde du cadre de 1600 × 1000 de verrou-oled.json : elle éteint aussi les écrans larges (21:9) ou carrés (5:4).
local M = { largeur = 2400, hauteur = 1300, photo = { x = 1397, y = 842, taille = 56 } }
local GAUCHE, HAUT = -400, -150

-- Chiffres d'Inter Display Bold (licence OFL) : bord gauche, bord droit et tracé relatif, pour 1000 points de corps
local CHIFFRES = {
  ["0"] = { 27, 618, "m322 12q-96 0-162-46 -65-45-99-129 -34-85-34-200 0-117 34-201 34-84 99-130 66-45 162-45 96 0 162 45 66 46 100 130 34 84 34 201 0 116-34 200 -34 84-100 129 -66 46-162 46zm0-138q66 0 98-64 32-63 32-173 0-111-32-175 -32-64-98-64 -66 0-98 64 -32 64-32 175 0 110 32 173 32 64 98 64z" },
  ["1"] = { 88, 579, "m88 0v-138h175v-432h-1l-166 104v-149l179-113h157v590h147v138z" },
  ["2"] = { 50, 595, "m55 0v-126l270-224q27-23 51-44 23-22 38-48 15-26 15-59 0-45-29-73 -28-28-75-28 -52 0-83 35 -31 34-31 96h-161q0-82 34-142 33-60 95-93 62-33 146-33 77 0 138 28 60 27 95 79 34 51 34 122 0 52-20 95 -20 42-56 80 -36 39-86 80l-136 116v1h301v138z" },
  ["3"] = { 30, 603, "m315 12q-97 0-160-36 -63-36-94-94 -31-58-31-127h166q0 58 31 91 32 32 87 32 51 0 83-26 32-26 32-69 0-41-35-66 -35-26-92-26h-68v-123h68q54 0 85-22 31-23 31-63 0-41-28-67 -29-25-75-25 -47 0-77 28 -30 28-30 74h-164q0-66 33-119 33-52 94-83 60-30 144-30 78 0 138 26 59 25 93 71 35 46 35 105 0 64-41 105 -40 41-102 52v1q80 9 122 59 43 50 43 115 0 62-36 111 -37 50-102 78 -65 28-150 28z" },
  ["4"] = { 16, 629, "m16-149v-134l309-445h215v447h89v132h-89v149h-164v-149zm360-132v-285h-1l-196 284v1z" },
  ["5"] = { 42, 602, "m321 11q-81 0-142-29 -61-29-97-83 -36-54-40-127h163q1 46 35 76 33 31 82 31 51 0 82-34 32-34 32-88 0-54-31-89 -31-34-81-34 -43 0-73 18 -30 18-41 50h-158l21-430h485v140h-330l-12 146h1q51-52 139-52 65 0 121 33 56 32 90 88 35 56 35 125 0 76-35 134 -35 59-98 92 -63 33-148 33z" },
  ["6"] = { 32, 612, "m332 12q-142 0-221-96 -79-95-79-266 0-119 36-206 35-88 103-135 68-48 165-48 77 0 134 28 58 29 92 78 35 49 42 110h-163q-7-39-36-62 -29-23-73-23 -71 0-105 56 -34 56-34 150h1q55-83 169-83 72 0 129 32 56 32 88 87 32 55 32 125 0 75-36 132 -36 57-98 89 -63 32-146 32zm-1-135q50 0 83-33 32-34 32-85 0-50-32-83 -33-33-82-33 -49 0-82 33 -33 34-33 84 0 50 33 84 32 33 81 33z" },
  ["7"] = { 61, 583, "m111 0l296-582v-2h-346v-144h523v141l-296 587z" },
  ["8"] = { 34, 611, "m322 12q-86 0-151-26 -65-26-101-73 -36-47-36-109 0-74 50-122 49-48 132-59 -73-12-116-54 -42-43-42-110 0-59 33-103 33-45 93-70 60-25 138-25 80 0 139 24 60 25 93 70 33 44 33 104 0 67-43 109 -42 43-115 55 83 11 132 59 50 48 50 122 0 62-36 109 -36 47-101 73 -65 26-152 26zm0-122q49 0 81-28 31-28 31-71 0-44-31-72 -32-29-81-29 -49 0-80 29 -32 28-32 72 0 43 32 71 31 28 80 28zm0-326q44 0 71-24 27-24 27-65 0-40-27-64 -27-24-71-24 -44 0-70 24 -27 24-27 64 0 41 27 65 26 24 70 24z" },
  ["9"] = { 32, 612, "m308 12q-77 0-134-29 -58-28-93-77 -35-50-41-111h163q7 39 35 62 29 23 74 23 71 0 105-56 34-55 34-149h-1q-27 41-70 61 -43 20-98 20 -72 0-129-31 -56-32-89-87 -32-55-32-125 0-75 36-132 36-57 99-89 63-31 145-31 142 0 221 95 79 95 79 267 0 118-35 206 -36 87-104 135 -68 48-165 48zm4-383q49 0 82-33 33-34 33-84 0-50-33-83 -32-33-80-33 -50 0-83 33 -33 33-33 84 0 50 33 83 32 33 81 33z" },
  [":"] = { 43, 227, "m135 9q-38 0-65-27 -27-26-27-65 0-38 27-65 27-27 65-27 38 0 65 27 27 27 27 65 0 39-27 65 -27 27-65 27zm0-324q-38 0-65-27 -27-27-27-66 0-38 27-65 27-27 65-27 38 0 65 27 27 27 27 65 0 39-27 66 -27 27-65 27z" },
}

local function meler(a, part, b)                       -- une part de a, le reste de b
  local c = "#"
  for i = 2, 6, 2 do
    c = c .. string.format("%02x", math.floor(tonumber(string.sub(a, i, i + 1), 16) * part + tonumber(string.sub(b, i, i + 1), 16) * (1 - part) + .5))
  end
  return c
end
local function gris(c)
  local r, v, b = tonumber(string.sub(c, 2, 3), 16), tonumber(string.sub(c, 4, 5), 16), tonumber(string.sub(c, 6, 7), 16)
  return math.max(r, v, b) - math.min(r, v, b) < 24
end

-- Ton message, sur deux lignes au plus. Il arrive déjà échappé : « &amp; » compte pour une lettre
local LIGNE, LIGNES = 64, 2
local function mesurer(s)                              -- largeur en lettres moyennes ; et ce qui tient sur une ligne, avec « … »
  local n, tient, i = 0, "", 1
  while i <= #s do
    local l = string.match(s, "^&[#%w]+;", i) or string.match(s, "^[^\128-\191][\128-\191]*", i) or string.sub(s, i, i)
    n = n + ((#l > 2 and string.sub(l, 1, 1) ~= "&") and 2 or string.match(l, "^[%u@%%]") and 1.4 or 1)
    if n <= LIGNE - 1 then tient = tient .. l end
    i = i + #l
  end
  return n, n <= LIGNE and s or tient .. "…"
end
local function enLignes(message)
  local l = {}
  for mot in string.gmatch(message, "%S+") do
    local essai = l[#l] and l[#l] .. " " .. mot
    if essai and (#l == LIGNES or mesurer(essai) <= LIGNE) then l[#l] = essai else table.insert(l, mot) end
  end
  for i, x in ipairs(l) do
    local _, tient = mesurer(x)
    l[i] = tient
  end
  return l
end

function M.svg(c)
  local k, r = c.couleurs, c.reglages
  -- Le noir reste éteint avec tous les fonds : seule la lumière change de couleur. Le texte est clair même en mode clair
  local clair = tonumber(string.sub(k.mSurface or "#000000", 4, 5), 16) > 127
  local encre, sec = not clair and k.mOnSurface or "#f4f4f4", not clair and k.mOnSurfaceVariant or "#adadad"
  local accent = k.mPrimary or "#e2e2e2"
  local lumiere = gris(accent) and "#ffffff" or r.VERROU_COULEUR == "accent" and not clair and accent or meler(accent, .52, "#ffffff")
  local petite = r.VERROU_HORLOGE == "petite"

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  local function texte(x, y, taille, couleur, plus, contenu)
    p('<text x="%s" y="%s" font-size="%d" fill="%s" %s>%s</text>', x, y, taille, couleur, plus, contenu)
  end
  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="%d %d %d %d" font-family="%sInter, sans-serif">', GAUCHE, HAUT, M.largeur, M.hauteur,
    c.police and "'" .. c.police .. "', " or "")
  for id, doses in pairs({ j = { .22, .13, .05 }, a = { 1, .62, .42 } }) do     -- le jour dans les chiffres, et leur arête
    p('<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="0" y1="-733" x2="0" y2="9"><stop offset="0" stop-color="%s" stop-opacity="%s"/><stop offset=".5" stop-color="%s" stop-opacity="%s"/><stop offset="1" stop-color="%s" stop-opacity="%s"/></linearGradient>',
      id, lumiere, doses[1], lumiere, doses[2], lumiere, doses[3])
  end

  -- L'heure, de bord à bord : les blancs s'ajustent, la date et le mot de passe s'alignent toujours sur elle.
  -- Repère : celui des chiffres (1000 points de corps, posés sur 0). Le noir passe par-dessus et ne laisse que l'intérieur
  local e, signes = petite and .3 or .45, { string.sub(c.heure, 1, 1), string.sub(c.heure, 2, 2), ":", string.sub(c.minute, 1, 1), string.sub(c.minute, 2, 2) }
  local fond = string.format("M%d %dh%dv%dh%dz", -3000, -3000, 9000, 6000, -9000)
  p('<g transform="translate(215 596) scale(%s)">', e)
  if c.police then                                     -- ta police : chaque signe au milieu de sa case
    local lettres = ""
    for i, z in ipairs(signes) do lettres = lettres .. string.format('<text x="%d" y="0">%s</text>', ({ 310, 930, 1300, 1670, 2290 })[i], z) end
    lettres = string.format('text-anchor="middle" font-size="960" font-weight="%d">%s</g>', r.VERROU_HORLOGE == "fine" and 300 or 700, lettres)
    p('<g fill="url(#j)" stroke="url(#a)" stroke-width="%.1f" %s', 4.4 / e, lettres)
    p('<mask id="m" maskUnits="userSpaceOnUse" x="-3000" y="-3000" width="9000" height="6000"><path d="%s" fill="#fff"/><g fill="#000" %s</mask><path d="%s" mask="url(#m)"/>', fond, lettres, fond)
  else
    local blanc, x, trace = 1170 / .45, 0, ""
    for _, z in ipairs(signes) do blanc = blanc - (CHIFFRES[z][2] - CHIFFRES[z][1]) end
    for _, z in ipairs(signes) do
      trace = trace .. string.format("M%.1f 0%s", x - CHIFFRES[z][1], CHIFFRES[z][3])
      x = x + CHIFFRES[z][2] - CHIFFRES[z][1] + blanc / 4
    end
    -- « fine » : rien que l'arête, la fenêtre reste éteinte
    p('<path d="%s" fill="%s" stroke="url(#a)" stroke-width="%.1f"/>', trace, r.VERROU_HORLOGE == "fine" and "#000" or "url(#j)", 4.4 / e)
    p('<path d="%s%s" fill-rule="evenodd"/>', fond, trace)
  end
  p('</g>')

  texte(215, 728, 24, encre, 'font-weight="500"', c.tr(c.jour .. " " .. (c.t.day == 1 and "1er" or c.t.day) .. " " .. c.mois, c.jour .. ", " .. c.mois .. " " .. c.t.day))
  for i, l in ipairs(enLignes(c.message)) do texte(215, 738 + 25 * i, 17, sec, "", l) end
  p('</svg>')
  return table.concat(s)
end
return M
