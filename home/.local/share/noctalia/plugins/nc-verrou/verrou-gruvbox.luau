-- Écran de verrouillage du thème Gruvbox : une pochette de disque des années 70. L’heure est écrite en trois filets qui
-- tournent ensemble, le disque dépasse, et le mot de passe se tape en bas de la pochette (le champ est celui de Noctalia,
-- posé par verrou-gruvbox.json). Le dessin est compté dans le cadre de 1600 × 1000 du verrou.
local X0, Y0, L, H = 270, 116, 1056, 744
local X, Y, COTE = 315, 160, 640                       -- la pochette
local CX, CY = X + COTE + 28, Y + COTE / 2             -- le milieu du disque
-- La photo est l’image de l’étiquette, dans l’encoche de la pochette
local M = { largeur = L, hauteur = H, photo = { x = CX - 34 - X0, y = CY - 34 - Y0, taille = 68 } }

local function canal(c, i) return tonumber(string.sub(c, i, i + 1), 16) end
local function mel(a, b, part)                         -- part de a dans b
  local s = "#"
  for i = 2, 6, 2 do s = s .. string.format("%02x", math.floor(canal(a, i) * part + canal(b, i) * (1 - part) + .5)) end
  return s
end
local function lumiere(c)
  local s = 0
  for i, poids in ipairs({ .2126, .7152, .0722 }) do
    local v = canal(c, 2 * i) / 255
    s = s + poids * (v <= .04045 and v / 12.92 or ((v + .055) / 1.055) ^ 2.4)
  end
  return s
end
local function contraste(a, b)
  local x, y = lumiere(a), lumiere(b)
  return (math.max(x, y) + .05) / (math.min(x, y) + .05)
end

-- L’âme de chaque chiffre, 66 × 180 ; les filets la suivent
local AME = {
  ["0"] = "M0 33A33 33 0 0 1 66 33V147A33 33 0 0 1 0 147Z", ["1"] = "M-14 0H20A20 20 0 0 1 40 20V201",
  ["2"] = "M0 33A33 33 0 0 1 66 33V57A33 33 0 0 1 33 90A33 33 0 0 0 0 123V180H66",
  ["3"] = "M0 33A33 33 0 0 1 66 33V57A33 33 0 0 1 33 90H18M18 90H33A33 33 0 0 1 66 123V147A33 33 0 0 1 0 147",
  ["4"] = "M0 -21V88A28 28 0 0 0 28 116H66M66 -21V201", ["5"] = "M66 0H0V78H33A33 33 0 0 1 66 111V147A33 33 0 0 1 0 147",
  ["6"] = "M66 33A33 33 0 0 0 0 33V147A33 33 0 0 0 66 147V111A33 33 0 0 0 0 111",
  ["7"] = "M0 0H46A20 20 0 0 1 66 20V46C66 96 30 112 30 201",
  ["8"] = "M0 33A33 33 0 0 1 66 33V57A33 33 0 0 1 0 57ZM0 123A33 33 0 0 1 66 123V147A33 33 0 0 1 0 147Z",
  ["9"] = "M0 147A33 33 0 0 0 66 147V33A33 33 0 0 0 0 33V69A33 33 0 0 0 66 69",
}

-- Ton message, sur deux lignes au plus. Il arrive déjà échappé : « &amp; » compte pour une lettre
local LIGNES = 2
local function mesurer(s, max)                         -- largeur en lettres moyennes ; et ce qui tient sur une ligne, avec « … »
  local n, tient, i = 0, "", 1
  while i <= #s do
    local l = string.match(s, "^&[#%w]+;", i) or string.match(s, "^[^\128-\191][\128-\191]*", i) or string.sub(s, i, i)
    n = n + ((#l > 2 and string.sub(l, 1, 1) ~= "&") and 2 or string.match(l, "^[%u@%%]") and 1.3 or 1)
    if n <= max - 1 then tient = tient .. l end
    i = i + #l
  end
  return n, n <= max and s or tient .. "…"
end
local function enLignes(message, max)
  local l = {}
  for mot in string.gmatch(message, "%S+") do
    local essai = l[#l] and l[#l] .. " " .. mot
    if essai and (#l == LIGNES or mesurer(essai, max) <= max) then l[#l] = essai else table.insert(l, mot) end
  end
  for i, x in ipairs(l) do
    local _, tient = mesurer(x, max)
    l[i] = tient
  end
  return l
end

function M.svg(c)
  local k, r = c.couleurs, c.reglages
  local papier, encre = k.mSurface or "#282828", k.mOnSurface or "#fbf1c7"
  local fonce = lumiere(papier) < lumiere(encre) and papier or encre
  local function lisible(ton)                          -- chaque filet se voit sur la pochette
    for _ = 1, 12 do if contraste(ton, papier) < 3 then ton = mel(ton, encre, .86) end end
    return ton
  end
  local ambre, accent = lisible(k.mSecondary or "#fabd2f"), lisible(k.mPrimary or "#b8bb26")
  local orange = lisible(mel(mel(k.mError or "#fb4934", encre, .66), ambre, .76))
  local noir = mel(fonce, "#000000", .4)
  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  p([[<svg xmlns="http://www.w3.org/2000/svg" viewBox="%d %d %d %d" font-family="%sNC Barlow, sans-serif" font-weight="700">]],
    X0, Y0, L, H, c.police and "\x27" .. c.police .. "\x27, " or "")                               -- entre guillemets : « 0xProto » serait refusé
  p([[<defs><filter id="o" filterUnits="userSpaceOnUse" x="%d" y="%d" width="%d" height="%d"><feGaussianBlur stdDeviation="13"/></filter>
<linearGradient id="po"><stop stop-color="%s"/><stop offset=".012" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>]],
    X0, Y0, L, H, mel(papier, "#ffffff", .9), papier, mel(papier, "#000000", .94))
  local pochette = string.format("M%d %dH%dV%dA36 36 0 0 0 %d %dV%dH%dZ", X, Y, X + COTE, CY - 36, X + COTE, CY + 36, Y + COTE, X)
  p([[<clipPath id="d"><circle cx="%d" cy="%d" r="299"/></clipPath></defs>]], CX, CY)

  -- Le disque : ses sillons, trois silences entre les morceaux, deux éclats de lumière
  p([[<circle cx="%d" cy="%d" r="298" fill="#000" opacity=".55" filter="url(#o)"/><circle cx="%d" cy="%d" r="300" fill="%s"/><g fill="none" stroke="%s" stroke-width="1.1">]],
    CX, CY + 14, CX, CY, noir, mel(noir, "#ffffff", .86))
  for i = 0, 43 do
    local rayon = 112 + i * 4.2
    if math.abs(rayon - 154) >= 4 and math.abs(rayon - 205) >= 4 and math.abs(rayon - 247) >= 4 then p([[<circle cx="%d" cy="%d" r="%.1f"/>]], CX, CY, rayon) end
  end
  p([[</g><circle cx="%d" cy="%d" r="298" fill="none" stroke="%s" stroke-width="2"/>]], CX, CY, mel(noir, "#ffffff", .74))
  for _, a in ipairs({ -.62, -.5, .42, .54 }) do
    p([[<path d="M%d %dL%.1f %.1fA298 298 0 0 1 %.1f %.1fZ" fill="#fff" opacity=".085"/>]], CX, CY,
      CX + 298 * math.cos(a), CY + 298 * math.sin(a), CX + 298 * math.cos(a + .36), CY + 298 * math.sin(a + .36))
  end
  p([[<g transform="translate(%d %d)"><circle r="100" fill="%s"/><circle r="90" fill="none" stroke="%s" stroke-width="8"/><circle r="78" fill="none" stroke="%s" stroke-width="3"/><circle r="9" fill="%s"/></g>]],
    CX, CY, ambre, orange, papier, noir)

  -- La pochette, son dos plié et ses trois bandes ; son ombre ne tombe que sur le disque, puis sur le fond
  p([[<path d="%s" transform="translate(0 14)" fill="#000" opacity=".5" filter="url(#o)"/><g clip-path="url(#d)"><path d="%s" transform="translate(5 3)" fill="#000" opacity=".5" filter="url(#o)"/></g>]], pochette, pochette)
  p([[<path d="%s" fill="url(#po)" stroke="%s" stroke-width="1.5"/><path d="M%d %dV%d" stroke="#000" stroke-opacity=".28" stroke-width="2"/>]],
    pochette, k.mOutline or mel(papier, encre, .8), X + 9, Y + 1, Y + COTE - 1)
  for i, ton in ipairs({ orange, ambre, accent }) do p([[<rect x="%d" y="%d" width="%.1f" height="14" fill="%s"/>]], X + 9, Y + 368 + 20 * i, COTE - 9.7, ton) end

  p([[<text x="%d" y="%d" font-size="40" fill="%s">%s %s %s</text>]], X + 42, Y + 72, encre, c.jour, c.t.day == 1 and c.tr("1er", "1") or c.t.day, c.mois)
  for i, l in ipairs(enLignes(c.message, c.police and 47 or 70)) do                               -- une autre police peut être plus large
    p([[<text x="%d" y="%d" font-size="%d" font-weight="600" fill="%s">%s</text>]], X + 42, Y + 446 + 22 * i, c.police and 19 or 20, encre, l)
  end

  -- L’heure : l’âme de chaque chiffre, repassée de plus en plus fin
  local fin = r.VERROU_HORLOGE == "fine" and .8 or 1
  local filets = { { 42, orange }, { 33, papier }, { 28, ambre }, { 19, papier }, { 14, accent }, { 4.5, papier } }
  local echelle = r.VERROU_HORLOGE == "petite" and .7 or .94
  p([[<g transform="translate(%d %.1f) scale(%.2f)" fill="none" stroke-linejoin="round">]], X + 42, Y + 231 - 90 * echelle, echelle)
  if c.police then                                     -- ta police, entourée des mêmes filets
    for i, f in ipairs({ { 30, orange }, { 21, papier }, { 16, ambre }, { 7, papier }, { 0, accent } }) do
      p([[<text x="12" y="158" font-size="176" fill="%s" stroke="%s" stroke-width="%d">%s:%s</text>]], f[2], f[2], f[1], c.heure, c.minute)
    end
  else
    for _, f in ipairs(filets) do
      local x = 21
      p([[<g stroke="%s" stroke-width="%.1f">]], f[2], f[1] * fin)
      for signe in string.gmatch(c.heure .. ":" .. c.minute, "[%d:]") do
        if signe == ":" then
          p([[<g fill="%s" stroke="none"><circle cx="%d" cy="54" r="%.2f"/><circle cx="%d" cy="130" r="%.2f"/></g>]], f[2], x, f[1] * fin / 2, x, f[1] * fin / 2)
        else
          p([[<path transform="translate(%d)" d="%s"/>]], x, AME[signe])
        end
        x = x + (signe == ":" and 62 or 128)
      end
      p("</g>")
    end
  end
  p("</g></svg>")
  return table.concat(s)
end
return M
