-- Écran de verrouillage du thème Vaporwave : le viseur d'un caméscope. L'heure en gros chiffres bordés de noir, quatre
-- crochets, la date en incrustation. Seulement de vraies informations : la musique et la batterie sont celles du verrou, posées
-- avec le mot de passe par verrou-vaporwave.json. L'image commence à 89, 89 de la maquette (le coin des crochets).
local M = { largeur = 1422, hauteur = 822, photo = { x = 1303, y = 47, taille = 72 } }

local MOIS = { "JAN", "FÉV", "MARS", "AVR", "MAI", "JUIN", "JUIL", "AOÛT", "SEPT", "OCT", "NOV", "DÉC" }

-- Ton message, en sous-titre : deux lignes au plus. Il arrive déjà échappé : « &amp; » compte pour une lettre
local LIGNE = 60
local function mesurer(s)                              -- largeur en lettres (chinois, emoji : 2,5) ; et ce qui tient, avec « … »
  local n, tient, i = 0, "", 1
  while i <= #s do
    local l = string.match(s, "^&[#%w]+;", i) or string.match(s, "^[^\128-\191][\128-\191]*", i) or string.sub(s, i, i)
    n = n + ((#l > 2 and string.sub(l, 1, 1) ~= "&") and 2.5 or 1)
    if n <= LIGNE - 1 then tient = tient .. l end
    i = i + #l
  end
  return n, n <= LIGNE and s or tient .. "…"
end
local function enLignes(message)
  local l, n = {}, mesurer(message)
  local limite = n > LIGNE and math.min(LIGNE, n / 2 + 6) or LIGNE      -- deux lignes à peu près égales
  for mot in string.gmatch(message, "%S+") do
    local essai = l[#l] and l[#l] .. " " .. mot
    if essai and (#l == 2 or mesurer(essai) <= limite) then l[#l] = essai else table.insert(l, mot) end
  end
  return l
end

local function part(c, i) return tonumber(string.sub(c, 2 * i, 2 * i + 1), 16) end
local function melange(a, dose, b)
  local c = "#"
  for i = 1, 3 do c = c .. string.format("%02x", math.floor(part(a, i) * dose + part(b, i) * (1 - dose) + .5)) end
  return c
end

function M.svg(c)
  local k, r = c.couleurs, c.reglages
  local papier, encre = k.mSurface or "#1a1033", k.mOnSurface or "#f3e8ff"
  -- Le trait clair, bordé de sombre, se lit sur n'importe quel fond ; la palette d'un fond clair a son papier clair
  local jour = part(papier, 2) > part(encre, 2)
  local blanc, noir = melange(jour and papier or encre, .3, "#ffffff"), melange(jour and encre or papier, .35, "#000000")
  local mienne = c.police and "'" .. c.police .. "', " or ""       -- entre guillemets : « 0xProto » serait refusé

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="89 89 1422 822" font-family="%sNC VT323, monospace">', mienne)
  p('<linearGradient id="f"><stop stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>', k.mPrimary or "#ff71ce", k.mSecondary or "#01cdfe")
  for _, trait in ipairs({ { noir, 13 }, { blanc, 6 } }) do
    p('<path d="M96 170V96H170M1430 96H1504V170M96 830V904H170M1430 904H1504V830" fill="none" stroke="%s" stroke-width="%d" stroke-linecap="square"/>', trait[1], trait[2])
  end

  local function texte(x, y, taille, bord, plus, contenu)
    p('<text x="%s" y="%s" font-size="%s" fill="%s" stroke="%s" stroke-width="%s" stroke-linejoin="round" paint-order="stroke" %s>%s</text>',
      x, y, taille, blanc, noir, bord, plus, contenu)
  end
  local corps = r.VERROU_HORLOGE == "petite" and 150 or 222
  texte(800, 420 + corps * .36, corps, corps / 10, string.format('text-anchor="middle" font-weight="%d" letter-spacing="%.1f" font-family="%sNC Viseur, sans-serif"',
    r.VERROU_HORLOGE == "fine" and 300 or 700, c.police and 0 or -.072 * corps, mienne), c.heure .. ":" .. c.minute)
  local jourCourt = string.upper(string.sub(c.jour, 1, 3))
  texte(136, 858, 62, 11, 'xml:space="preserve"',
    c.tr(jourCourt .. " " .. c.t.day .. " " .. MOIS[c.t.month] .. " ", jourCourt .. " " .. string.upper(string.sub(c.mois, 1, 3)) .. " " .. c.t.day .. " ") .. c.t.year)
  local message = enLignes(c.message)
  for i, l in ipairs(message) do
    local _, tient = mesurer(l)
    texte(800, 772 + 42 * (i - (#message + 1) / 2), c.police and 30 or 40, 9, 'text-anchor="middle"', tient)
  end

  -- La fenêtre du mot de passe : celle de la pilule. Noctalia pose à droite de « CODE » le champ et son cadre, de 70 pixels de
  -- haut sur tous les écrans : la fenêtre en fait 88 pour l'entourer encore sur un écran de 1280 × 800
  p('<path d="M560 604H1020V614H1040V682H1020V692H580V682H560Z" fill="%s" stroke="%s"/>', papier, k.mOutline or "#5a3a9a")
  p('<rect x="576" y="604" width="444" height="3" fill="url(#f)"/>')
  p('<text x="617" y="659" text-anchor="middle" font-size="%d" fill="%s">CODE</text></svg>', c.police and 28 or 40, encre)
  return table.concat(s)
end
return M
