-- Écran de verrouillage du thème Apple : une grande heure de verre, claire en haut, qui laisse voir le fond d'écran vers le
-- bas. La plaque du mot de passe est celle de Noctalia (verrou-apple.json).
local M = { largeur = 900, hauteur = 520, photo = { x = 422, y = 10, taille = 56 } }

-- Le verre reste lisible (3:1 en bas des chiffres, avec de la marge) sur la couleur du fond d'écran derrière l'heure, notée par
-- nc-wallpaper-colors ; inconnue : du verre presque opaque
local function lineaire(v) return v <= .04045 and v / 12.92 or ((v + .055) / 1.055) ^ 2.4 end
local function rvb(c)
  local t = {}
  for i = 2, 6, 2 do table.insert(t, (tonumber(string.sub(c, i, i + 1), 16) or 0) / 255) end
  return t
end
local function clarte(t) return .2126 * lineaire(t[1]) + .7152 * lineaire(t[2]) + .0722 * lineaire(t[3]) + .05 end
local function meler(a, b, dose)
  local t = {}
  for i = 1, 3 do t[i] = a[i] * (1 - dose) + b[i] * dose end
  return t
end
local function verre(couleur, k)                                  -- couleur, opacité en haut, opacité en bas
  local lu, fond = pcall(function() return noctalia.readFile(noctalia.expandPath("~/.cache/nc/verrou-fond")) end)
  fond = lu and type(fond) == "string" and string.match(fond, "^#%x%x%x%x%x%x")
  if not fond then return couleur, .97, .93 end
  fond = rvb(fond)
  if k.mSurface then fond = meler(fond, rvb(k.mSurface), .3) end   -- le voile de Noctalia
  for _, c in ipairs({ couleur, "#ffffff", "#111111" }) do
    for dose = .5, 1, .05 do
      local a, b = clarte(meler(fond, rvb(c), dose)), clarte(fond)
      if math.max(a, b) / math.min(a, b) >= 3.8 then return c, math.max(.94, dose), dose end
    end
  end
  return "#ffffff", 1, 1
end

-- Ton message, coupé à ce qui tient sur une ligne. Il arrive déjà échappé : « &amp; » compte pour une lettre
local function uneLigne(s, place)
  local n, tient, i = 0, "", 1
  while i <= #s do
    local l = string.match(s, "^&[#%w]+;", i) or string.match(s, "^[^\128-\191][\128-\191]*", i) or string.sub(s, i, i)
    n = n + ((#l > 2 and string.sub(l, 1, 1) ~= "&") and 2 or string.match(l, "^[%u@%%]") and 1.4 or 1)
    if n <= place - 1 then tient = tient .. l end
    i = i + #l
  end
  return n <= place and s or tient .. "…"
end

function M.svg(c)
  local r = c.reglages
  local encre, haut, bas = verre(r.VERROU_COULEUR == "accent" and c.couleurs.mPrimary or "#ffffff", c.couleurs)
  local mienne = c.police and "'" .. c.police .. "', " or ""       -- entre guillemets : « 0xProto » serait refusé
  local corps = r.VERROU_HORLOGE == "petite" and 200 or 285
  if c.police then corps = .85 * corps end                         -- une autre police peut être plus large
  local pied = 136 + (c.police and .76 or 1.08) * corps            -- la ligne sur laquelle l'heure est posée
  local heure = string.format('<text x="450" y="%.1f" text-anchor="middle" font-size="%.1f" font-weight="%d" font-family="%sNC Apple Heure, Inter Display, Inter, sans-serif">%s:%s</text>',
    pied, corps, r.VERROU_HORLOGE == "fine" and 300 or 600, mienne, c.heure, c.minute)

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  p('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 900 520" text-anchor="middle" font-family="%sInter, sans-serif"><defs>', mienne)
  p('<g id="h">%s</g><clipPath id="dedans">%s</clipPath>', heure, heure)
  p('<mask id="dehors" maskUnits="userSpaceOnUse" x="0" y="0" width="900" height="520"><rect width="900" height="520" fill="#fff"/><use xlink:href="#h" fill="#000"/></mask>')
  p('<linearGradient id="v" gradientUnits="userSpaceOnUse" x1="0" y1="136" x2="0" y2="%.1f"><stop offset="0" stop-color="%s" stop-opacity="%.2f"/><stop offset="1" stop-color="%s" stop-opacity="%.2f"/></linearGradient>', pied, encre, haut, encre, bas)
  p('<filter id="f" filterUnits="userSpaceOnUse" x="0" y="0" width="900" height="520"><feGaussianBlur stdDeviation="7"/></filter></defs>')

  p('<text x="450" y="104" font-size="25" font-weight="600" letter-spacing="-.1" fill="%s">%s</text>', encre,
    c.tr(c.jour .. " " .. (c.t.day == 1 and "1er" or c.t.day) .. " " .. c.mois, c.jour .. ", " .. c.mois .. " " .. c.t.day))
  -- L'heure : une ombre douce autour, pas à travers, le verre, puis la lumière sur ses bords
  p('<g mask="url(#dehors)"><use xlink:href="#h" fill="#000" fill-opacity=".26" transform="translate(0 5)" filter="url(#f)"/></g><use xlink:href="#h" fill="url(#v)"/>')
  p('<g clip-path="url(#dedans)" fill="none" stroke="%s"><use xlink:href="#h" stroke-opacity=".5" stroke-width="7" filter="url(#f)"/><use xlink:href="#h" stroke-opacity=".8" stroke-width="2.6"/></g>', encre)
  if c.message ~= "" then p('<text x="450" y="%.1f" font-size="20" font-weight="600" fill="%s">%s</text>', pied + 50, encre, uneLigne(c.message, 72)) end
  table.insert(s, "</svg>")
  return table.concat(s)
end
return M
