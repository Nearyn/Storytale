-- Maitre de vol : touches 1 a 0 pour les 10 vols les plus proches (idee de Meta1337, CurseForge,
-- 04/12), le numero affiche a cote de chaque destination sur la carte. Carte de Blizzard
-- (TaxiButton1..N) ; avec "OpenMap Flightmap" (STBU), sur ses destinations a lui, s'il est la
-- (compatibilite facultative, comme GW2 UI ou DialogueUI : rien n'en depend).
local DWE = DWE
if not DWE then return end

DWE.FLIGHT_KEYS_MAX = 10
-- Tri de la liste des vols : nil = distance (par defaut), "cost" = prix, "name" = nom.
local SORTS = { "dist", "cost", "name" }
function DWE.FlightSortMode()
    local m = DialogueWheelE_FlightSort
    return (m == "cost" or m == "name") and m or "dist"
end
function DWE.FlightSortNext()
    local cur = DWE.FlightSortMode()
    for i, m in ipairs(SORTS) do
        if m == cur then
            local nx = SORTS[i % #SORTS + 1]
            DialogueWheelE_FlightSort = (nx ~= "dist") and nx or nil
            break
        end
    end
    pcall(DWE.FlightKeysBuild)
    pcall(DWE.FlightKeysBadges)
    pcall(DWE.FlightListRefresh)
end
local keyOf = {}   -- [numero de la destination] = 1..10
local slotOf = {}  -- [1..10] = numero de la destination

-- Destinations accessibles, les plus proches d'abord ; la recherche (champ au-dessus de la liste)
-- n'en garde que celles dont le nom contient le texte tape, renumerotees de 1 a 0.
local all = {}
DWE.flightFilter = ""
local function Plain(t)
    t = tostring(t or ""):lower()
    if strtrim then t = strtrim(t) end
    return t
end
-- Toutes les destinations, 10 a la fois : la liste defile (molette, croix de la manette au bord) et
-- les touches 1 a 0 suivent ce qui est affiche, comme les numeros de la roue (Nearyn 17/12 : des
-- vols de la Horde "manquaient", seuls les 10 plus proches etaient montres).
DWE.flightOffset = 0
DWE.flightTotal = 0
function DWE.FlightKeysApplyFilter()
    wipe(keyOf); wipe(slotOf)
    local f = Plain(DWE.flightFilter)
    local vis = {}
    for _, e in ipairs(all) do
        if f == "" or Plain(e.name):find(f, 1, true) then vis[#vis + 1] = e end
    end
    local max = DWE.FLIGHT_KEYS_MAX
    DWE.flightTotal = #vis
    DWE.flightOffset = math.max(0, math.min(DWE.flightOffset or 0, #vis - max))
    for k = 1, max do
        local e = vis[DWE.flightOffset + k]
        if not e then break end
        keyOf[e.slot] = k
        slotOf[k] = e.slot
    end
    return slotOf
end
-- Defile de d lignes (positif : vers le bas). Vrai si la liste a bouge.
function DWE.FlightListScroll(d)
    local before = DWE.flightOffset or 0
    DWE.flightOffset = before + d
    DWE.FlightKeysApplyFilter()
    if DWE.flightOffset == before then return false end
    pcall(DWE.FlightKeysBadges)
    pcall(DWE.FlightListRefresh)
    if DWE.FlightLockRows then pcall(DWE.FlightLockRows, #slotOf) end
    -- La ligne sous la souris ou le curseur de la manette montre maintenant une autre destination :
    -- son trajet est redessine (il restait celui d'avant le defilement, Nearyn 17/12).
    local cur
    local sn = rawget(_G, "SmartNavigation")
    if sn and type(sn.GetCurrentButton) == "function" then
        local okC, b = pcall(sn.GetCurrentButton, sn)
        if okC then cur = b end
    end
    local lf = rawget(_G, "DWE_FlightList")
    for _, row in ipairs(lf and lf.rows or {}) do
        local over = row.IsMouseOver and row:IsShown() and row:IsMouseOver()
        if row:IsShown() and (row == cur or over or row.hover) then
            local leave, enter = row:GetScript("OnLeave"), row:GetScript("OnEnter")
            if leave then pcall(leave, row) end
            if enter then pcall(enter, row) end
        end
    end
    return true
end
function DWE.FlightListMore()
    local off = DWE.flightOffset or 0
    return off > 0, off + DWE.FLIGHT_KEYS_MAX < (DWE.flightTotal or 0)
end
function DWE.FlightKeysBuild()
    wipe(all)
    local n = (NumTaxiNodes and NumTaxiNodes()) or 0
    for i = 1, n do
        local okT, t = pcall(TaxiNodeGetType, i)
        if okT and t == "REACHABLE" then
            local okC, c = pcall(TaxiNodeCost, i)
            local okN, name = pcall(TaxiNodeName, i)
            local yd, _, sec, measured
            if DWE.FlightRouteYd then yd, _, sec, measured = DWE.FlightRouteYd(i) end
            all[#all + 1] = { slot = i, cost = okC and tonumber(c) or 0, name = okN and tostring(name) or "", yd = yd,
                sec = sec, measured = measured }
        end
    end
    -- Les plus proches d'abord (longueur du trajet ; Nearyn 06/12), sinon les moins chers.
    -- Bouton de tri de la liste (Meta1337, 07/12) : par prix (trajets "discount", ex. Hurlevent ->
    -- Forgefer) ou par nom. Les touches 1 a 0 suivent l'ordre de la liste.
    local mode = DWE.FlightSortMode()
    local function ByDist(a, b)
        if a.yd and b.yd and a.yd ~= b.yd then return a.yd < b.yd end
        if (a.yd ~= nil) ~= (b.yd ~= nil) then return a.yd ~= nil end
    end
    table.sort(all, function(a, b)
        if mode == "cost" then
            if a.cost ~= b.cost then return a.cost < b.cost end
            local d = ByDist(a, b)
            if d ~= nil then return d end
        elseif mode == "name" then
            if a.name ~= b.name then return a.name < b.name end
        else
            local d = ByDist(a, b)
            if d ~= nil then return d end
            if a.cost ~= b.cost then return a.cost < b.cost end
        end
        if a.name ~= b.name then return a.name < b.name end
        return a.slot < b.slot
    end)
    DWE.flightOffset = 0
    return DWE.FlightKeysApplyFilter()
end
local function Entry(slot)
    for _, e in ipairs(all) do if e.slot == slot then return e end end
end

-- Icone du trajet choisi en surbrillance, comme au survol (Nearyn 13/12) ; on ne rend que ce
-- qu'on a allume nous-memes.
local function IconHot(btn)
    local hot = DWE.flightHot ~= nil and btn.dweSlot == DWE.flightHot
    if hot and not btn.dweLit and btn.LockHighlight then
        btn.dweLit = true
        pcall(btn.LockHighlight, btn)
    elseif not hot and btn.dweLit then
        btn.dweLit = nil
        if btn.UnlockHighlight then pcall(btn.UnlockHighlight, btn) end
    end
end
DWE.FlightIconHot = IconHot
-- Pastille numerotee posee sur un bouton de destination.
local function Badge(btn, k)
    IconHot(btn)
    local b = btn.dweFlightKey
    if not k then
        if b then b:Hide() end
        return
    end
    if not b then
        b = CreateFrame("Frame", nil, btn)
        b:SetAllPoints(btn)
        -- (sans cadre : le chiffre seul, contour noir, Nearyn 06/12) ; son coin bas-droit, pas son
        -- centre, est pose contre l'icone : tous les chiffres a la meme distance (un "1" etroit
        -- centre dans une case paraissait plus loin qu'un "2", 06/12).
        local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        -- (13/12 : par le centre du chiffre, un peu plus loin du coin de l'icone. Pose par son coin
        -- bas-droit, un "2" ou un "1" dont le trait touche ce coin paraissait colle a l'icone, un "4"
        -- plus loin ; le centre met tous les chiffres a la meme distance a l'oeil, et le chiffre
        -- grossi en surbrillance grandit autour de sa place.)
        fs:SetJustifyH("CENTER")
        fs:SetPoint("CENTER", btn, "TOPLEFT", DWE.FLIGHT_BADGE_DX or -1, DWE.FLIGHT_BADGE_DY or 1)
        -- (11 : un peu plus petits, ils couvraient la carte ; Nearyn 13/12)
        local font = fs:GetFont()
        if font then fs:SetFont(font, DWE.FLIGHT_BADGE_SIZE or 11, "OUTLINE") end
        b.text = fs
        btn.dweFlightKey = b
    end
    -- Couleur des numeros de la liste (celle du theme choisi), pas un jaune fixe (Nearyn 13/12).
    -- Trajet choisi (survol, ligne de la liste ou curseur manette) : son numero en surbrillance,
    -- plus clair et un peu plus grand.
    local hot = DWE.flightHot ~= nil and btn.dweSlot == DWE.flightHot
    if b.hot ~= hot then
        b.hot = hot
        local font = b.text:GetFont()
        if font then b.text:SetFont(font, hot and (DWE.FLIGHT_BADGE_HOT or 14) or (DWE.FLIGHT_BADGE_SIZE or 11), "OUTLINE") end
    end
    -- (surbrillance : la meme couleur en plus clair, pas du blanc ; Nearyn 13/12)
    local c = DWE.flightKeyColor or { 1, 0.82, 0 }
    if hot then
        local t = DWE.FLIGHT_BADGE_HOT_LIGHTEN or 0.45
        c = { c[1] + (1 - c[1]) * t, c[2] + (1 - c[2]) * t, c[3] + (1 - c[3]) * t }
    end
    b.text:SetTextColor(c[1] or 1, c[2] or 0.82, c[3] or 0)
    b:SetFrameLevel((btn:GetFrameLevel() or 1) + 5)
    b.text:SetText(k == 10 and "0" or tostring(k))
    b:Show()
end

-- Destinations d'OpenMap Flightmap : boutons portant .node (avec .slot), sous sa vue.
local function ScanStbu(fr, depth, seen)
    if not fr or depth > 5 or not fr.GetChildren then return end
    for _, c in ipairs({ fr:GetChildren() }) do
        local node = rawget(c, "node")
        if type(node) == "table" and node.slot then
            seen[c] = true
            c.dweSlot = node.slot
            Badge(c, node.isTaxiSlot ~= false and DWE.FlightNumbersShown() and keyOf[node.slot] or nil)
        end
        ScanStbu(c, depth + 1, seen)
    end
end
local stbuPins = {}
function DWE.FlightStbuPin(slot)
    local view = rawget(_G, "STBU_OpenMapFlightViewport")
    if not (view and view:IsVisible()) then return nil end
    for pin in pairs(stbuPins) do
        local node = rawget(pin, "node")
        if type(node) == "table" and node.slot == slot and pin:IsShown() then return pin end
    end
end
-- Manette en main : les chiffres 1 a 0 (raccourcis clavier) sont caches, sur la carte et dans la
-- liste ; ils reviennent des que la souris ou le clavier reprend la main (Nearyn 13/12).
-- (etat propre a la carte : decide a l'ouverture, puis seulement par une vraie entree ; le jeu
-- deplace le curseur a l'ouverture, ce n'est pas la souris. Nearyn 13/12)
local numbersShown = true
function DWE.FlightNumbersShown() return numbersShown end
function DWE.FlightNumbersSet(on, why)
    on = on and true or false
    if on == numbersShown then return end
    numbersShown = on
    if DWE.padLog then
        DWE.padLog[#DWE.padLog + 1] = { t = GetTime and GetTime() or 0, line = "carte de vol : " .. (on and "clavier/souris" or "manette") .. " (" .. tostring(why or "?") .. ")" }
        if #DWE.padLog > 300 then table.remove(DWE.padLog, 1) end
    end
    pcall(DWE.FlightKeysBadges)
    pcall(DWE.FlightListRefresh)
    pcall(DWE.FlightMapHint)
end
function DWE.FlightKeysBadges()
    local n = (NumTaxiNodes and NumTaxiNodes()) or 0
    local show = DWE.FlightNumbersShown()
    for i = 1, n do
        local btn = rawget(_G, "TaxiButton" .. i)
        if btn then
            btn.dweSlot = i
            Badge(btn, show and keyOf[i] or nil)
            -- Icone du trajet choisi dans la liste en surbrillance, comme a son survol (Nearyn 13/12).
            -- On ne rend que ce qu'on a allume nous-memes.
            local on = DWE.flightHot == i and DWE.flightHotFromList
            if on and not btn.dweLit and btn.LockHighlight then btn:LockHighlight(); btn.dweLit = true
            elseif not on and btn.dweLit and btn.UnlockHighlight then btn:UnlockHighlight(); btn.dweLit = nil end
        end
    end
    local view = rawget(_G, "STBU_OpenMapFlightViewport")
    if view then
        local seen = {}
        ScanStbu(view, 1, seen)
        -- (boutons rendus a leur reserve par OpenMap Flightmap : plus de pastille)
        for pin in pairs(stbuPins) do if not seen[pin] then Badge(pin, nil) end end
        stbuPins = seen
    end
end

-- Liste discrete a cote de la carte (Nearyn, 06/12) : pour chaque numero, la destination, la
-- distance du trajet, le temps de vol estime et le prix. Distance et temps : d'apres les etapes du
-- trajet sur la carte du continent, si le jeu donne de quoi les convertir en metres ; sinon rien.
DWE.FLIGHT_YD_PER_SEC = 24 -- (vitesse moyenne estimee, trajet en ligne droite ; 06/12 : 30 donnait des vols trop courts)
local ContinentMap
function ContinentMap()
    local cm = rawget(_G, "C_Map")
    if not (cm and cm.GetBestMapForUnit and cm.GetMapInfo) then return nil end
    local okB, id = pcall(cm.GetBestMapForUnit, "player")
    id = okB and id or nil
    for _ = 1, 8 do
        if not id then return nil end
        local okI, info = pcall(cm.GetMapInfo, id)
        if not (okI and info) then return nil end
        if info.mapType == 2 then return id end
        id = info.parentMapID
    end
end
local function WorldYd(cont, x, y)
    local cm = rawget(_G, "C_Map")
    local mk = rawget(_G, "CreateVector2D")
    if not (cont and cm and cm.GetWorldPosFromMapPos and mk and x and y) then return nil end
    local ok, _, pos = pcall(cm.GetWorldPosFromMapPos, cont, mk(x, y))
    if not (ok and pos and pos.GetXY) then return nil end
    return pos:GetXY()
end
-- Longueur du trajet (metres du jeu, en yards), etape par etape ; nil si inconnue. Et sa duree :
-- les temps mesures par OpenMap s'il est la (chaque etape deja volee, "measured" dans sa carte),
-- sinon une estimation a DWE.FLIGHT_YD_PER_SEC ; mesure = true si tout le trajet est mesure.
local function OpenMapLegTime(a, b)
    local om = rawget(_G, "OpenMap")
    if not (a and b and type(om) == "table" and om.GetModule) then return nil end
    local ok, mod = pcall(om.GetModule, om, "worldmap", true)
    local times = ok and type(mod) == "table" and type(mod.db) == "table" and mod.db.flightTimes
    if type(times) ~= "table" then return nil end
    local short = function(n) return (tostring(n):match("^[^,]+")) end
    return tonumber(times[a .. "|" .. b]) or tonumber(times[short(a) .. "|" .. short(b)])
end
function DWE.FlightRouteYd(slot)
    local cont = ContinentMap()
    if not (cont and GetNumRoutes and TaxiGetSrcX) then return nil end
    local okR, n = pcall(GetNumRoutes, slot)
    if not (okR and type(n) == "number" and n > 0 and n < 50) then return nil end
    local total, sec, measured = 0, 0, true
    for j = 1, n do
        local ax, ay = WorldYd(cont, TaxiGetSrcX(slot, j), TaxiGetSrcY(slot, j))
        local bx, by = WorldYd(cont, TaxiGetDestX(slot, j), TaxiGetDestY(slot, j))
        if not (ax and bx) then return nil end
        local leg = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
        total = total + leg
        local t
        if TaxiGetNodeSlot and TaxiNodeName then
            local okA, sa = pcall(TaxiGetNodeSlot, slot, j, true)
            local okB, sb = pcall(TaxiGetNodeSlot, slot, j, false)
            if okA and okB and sa and sb then t = OpenMapLegTime(TaxiNodeName(sa), TaxiNodeName(sb)) end
        end
        if t then sec = sec + t else sec = sec + leg / DWE.FLIGHT_YD_PER_SEC; measured = false end
    end
    return total, n, sec, measured
end
local fr = (GetLocale and GetLocale() or "enUS") == "frFR"
local function Dist(yd)
    if fr then
        local m = yd * 0.9144
        return m >= 1000 and string.format("%.1f km", m / 1000) or string.format("%d m", math.floor(m + 0.5))
    end
    return string.format("%d yd", math.floor(yd + 0.5))
end
DWE.FlightDistText = Dist
local function Time(sec)
    sec = math.floor(sec + 0.5)
    return sec >= 60 and string.format("%d:%02d", math.floor(sec / 60), sec % 60) or string.format("0:%02d", sec)
end
-- Prix en or / argent / cuivre, avec les icones du jeu (GetCoinTextureString n'existe pas
-- partout : sur Forever les prix ne s'affichaient pas, 06/12).
local COIN = { "Interface\\MoneyFrame\\UI-GoldIcon", "Interface\\MoneyFrame\\UI-SilverIcon", "Interface\\MoneyFrame\\UI-CopperIcon" }
function DWE.FlightMoney(copper)
    copper = math.floor(tonumber(copper) or 0)
    local v = { math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100 }
    local out = {}
    for i = 1, 3 do
        if v[i] > 0 then out[#out + 1] = string.format("%d|T%s:0:0:1:0|t", v[i], COIN[i]) end
    end
    return table.concat(out, " ")
end
local SEARCH_H, SORT_W
local ROW_H = 21 -- (hauteur d'une ligne : la liste respire, Nearyn 06/12 ; suit la police)
-- Taille du texte : celle des choix de la roue moins 2 (15 -> 13), entre 11 et 16 (Nearyn 06/12).
function DWE.FlightFontSize()
    local cs = DWE.ChoiceSize and DWE.ChoiceSize() or 15
    return math.max(11, math.min(16, (tonumber(cs) or 15) - 2))
end
-- Decoche par defaut depuis 1.20.3 (Nearyn, 23/12 : la carte de vol du jeu, sauf choix du
-- joueur) ; case dans les options (Commandes). L'ancien reglage "coupe" reste respecte.
-- (pas pendant le maitre de vol en conversation : la roue a la main ; la liste revient avec
-- « Montrez-moi la carte »)
function DWE.FlightKeysEnabled()
    return DialogueWheelE_FlightListOn == true and DialogueWheelE_FlightOff ~= true
        and not (DWE.FlightTalkWanted and DWE.FlightTalkWanted())
end
local inListMode = false -- (Triangle : curseur du jeu dans la liste, voir DWE.FlightPadJump)
local list = CreateFrame("Frame", "DWE_FlightList", UIParent)
list:Hide()
list:SetClampedToScreen(true)
list:SetFrameStrata("HIGH")
list.bg = list:CreateTexture(nil, "BACKGROUND", nil, -8)
list.bg:SetAllPoints()
list.rows = {}
-- (molette sur la liste : elle defile, les numeros suivent)
list:EnableMouseWheel(true)
list:SetScript("OnMouseWheel", function(_, delta) pcall(DWE.FlightListScroll, -delta) end)
-- (ou l'on en est : "11-20 / 34", seulement quand tout ne tient pas)
list.range = list:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
list.range:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -8, 4)
list.range:Hide()
-- Habillage du theme Storytale, comme la roue : bulle du theme (style "pill"), cadre du theme, ou
-- un simple fond sombre ; l'opacite est celle du reglage d'opacite de Storytale.
local function Hex(c)
    local function B(v) return math.max(0, math.min(255, math.floor((tonumber(v) or 1) * 255 + 0.5))) end
    return string.format("|cff%02x%02x%02x", B(c[1]), B(c[2]), B(c[3]))
end
local sel -- ligne choisie a la manette (croix haut / bas)
DWE.FLIGHT_LINE_ALPHA = 0.18
function DWE.FlightFadeLine(t, c, rising)
    local r, g, b, a = c[1] or 1, c[2] or 1, c[3] or 1, DWE.FLIGHT_LINE_ALPHA
    t:SetColorTexture(1, 1, 1, 1)
    local mk = rawget(_G, "CreateColor")
    local okG = false
    if t.SetGradient and mk then
        local c0, c1 = mk(r, g, b, 0), mk(r, g, b, a)
        okG = pcall(t.SetGradient, t, "HORIZONTAL", rising and c0 or c1, rising and c1 or c0)
    end
    if not okG and t.SetGradientAlpha then
        okG = pcall(t.SetGradientAlpha, t, "HORIZONTAL", r, g, b, rising and 0 or a, r, g, b, rising and a or 0)
    end
    if not okG then t:SetColorTexture(r, g, b, a * 0.6) end
end
local function Look(fr)
    fr = fr or list
    local pill = DWE.WheelPillStyle and DWE.WheelPillStyle()
    local id = (not pill) and DWE.WheelThemeId and DWE.WheelThemeId() or nil
    local op = tonumber(DialogueWheelE_Opacity) or 1
    if pill and DWE.SkinPill then
        pcall(DWE.SkinPill, fr, pill, false, false)
        if fr.dweTex then fr.dweTex:Show() end
        fr.bg:Hide()
    else
        if fr.dweTex then fr.dweTex:Hide() end
        fr.bg:Show()
        fr.bg:SetColorTexture(0, 0, 0, 0.6 * op)
    end
    if id and DWE.CreateThemeParts and DWE.PaintThemeParts then
        fr.parts = fr.parts or DWE.CreateThemeParts(fr, fr:GetFrameLevel())
        if pcall(DWE.PaintThemeParts, fr.parts, fr, nil, id) then fr.bg:Hide() end
    elseif fr.parts and DWE.ClearThemeParts then
        DWE.ClearThemeParts(fr.parts)
    end
    local pal = DWE.WheelPalette and DWE.WheelPalette() or {}
    return pal
end
-- Fleche (replier / deplier) : dans la liste ouverte, en haut a gauche ; liste repliee, dans un
-- petit onglet au theme contre la carte. Image a sa taille d'origine, teintee aux couleurs du theme.
local tab = CreateFrame("Frame", "DWE_FlightTab", UIParent)
tab:Hide()
tab:SetSize(24, 40)
tab:SetFrameStrata("HIGH")
tab.bg = tab:CreateTexture(nil, "BACKGROUND", nil, -8)
tab.bg:SetAllPoints()
local fold = CreateFrame("Button", "DWE_FlightFold", UIParent)
fold:Hide()
fold:SetSize(16, 16)
fold:SetFrameStrata("HIGH")
fold.icon = fold:CreateTexture(nil, "ARTWORK")
fold.icon:SetAllPoints()
fold.icon:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
fold:SetScript("OnClick", function()
    DialogueWheelE_FlightFold = (DialogueWheelE_FlightFold ~= true) and true or nil
    pcall(DWE.FlightListRefresh)
end)
-- Champ de recherche, leger : loupe, texte d'invite discret et un fin trait, aux couleurs du theme.
-- Le texte tape filtre la liste et les numeros de la carte.
SEARCH_H = 26
SORT_W = 70
do
    local eb = CreateFrame("EditBox", "DWE_FlightSearch", list)
    eb:SetAutoFocus(false)
    eb:SetHeight(18)
    eb:SetPoint("TOPLEFT", list, "TOPLEFT", 46, -6)
    eb:SetPoint("TOPRIGHT", list, "TOPRIGHT", -10 - SORT_W, -6)
    if eb.SetFontObject then eb:SetFontObject("GameFontHighlightSmall") end
    if eb.SetTextInsets then eb:SetTextInsets(0, 0, 0, 0) end
    eb.icon = eb:CreateTexture(nil, "ARTWORK")
    eb.icon:SetSize(14, 14)
    eb.icon:SetPoint("RIGHT", eb, "LEFT", -4, 0)
    eb.icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    eb.hint = eb:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    eb.hint:SetPoint("LEFT", eb, "LEFT", 0, 0)
    eb.hint:SetText(rawget(_G, "SEARCH") or "Search")
    -- Trait tres discret sous la recherche : il s'efface vers les deux bouts (deux moities en
    -- degrade), au lieu d'une barre pleine (Nearyn 06/12).
    eb.lineL = eb:CreateTexture(nil, "ARTWORK")
    eb.lineL:SetHeight(1)
    eb.lineL:SetPoint("BOTTOMLEFT", eb, "BOTTOMLEFT", -18, -2)
    eb.lineL:SetPoint("BOTTOMRIGHT", eb, "BOTTOM", -9, -2)
    eb.lineR = eb:CreateTexture(nil, "ARTWORK")
    eb.lineR:SetHeight(1)
    eb.lineR:SetPoint("BOTTOMLEFT", eb, "BOTTOM", -9, -2)
    eb.lineR:SetPoint("BOTTOMRIGHT", eb, "BOTTOMRIGHT", 0, -2)
    local function Hint(self)
        self.hint:SetShown((self:GetText() or "") == "" and not (self.HasFocus and self:HasFocus()))
    end
    eb:HookScript("OnTextChanged", function(self)
        Hint(self)
        -- (le jeu appelle aussi ceci sans que le texte change, ex. police remise 4 fois par
        -- seconde : la liste remontait aussitot en haut, Nearyn 17/12)
        local txt = self:GetText() or ""
        if txt == DWE.flightFilter then return end
        DWE.flightFilter = txt
        sel = nil
        DWE.flightOffset = 0
        DWE.FlightKeysApplyFilter()
        pcall(DWE.FlightKeysBadges)
        pcall(DWE.FlightListRefresh)
    end)
    eb:HookScript("OnEditFocusGained", Hint)
    eb:HookScript("OnEditFocusLost", Hint)
    eb:HookScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if slotOf[1] and TakeTaxiNode then pcall(TakeTaxiNode, slotOf[1]) end
    end)
    eb:HookScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
    end)
    list.search = eb
    -- Bouton de tri, a droite de la recherche : son texte dit le tri actuel, un clic passe au
    -- suivant (distance, prix, nom).
    local sb = CreateFrame("Button", "DWE_FlightSort", list)
    sb:SetSize(SORT_W - 6, 18)
    sb:SetPoint("LEFT", eb, "RIGHT", 6, 0)
    sb.fs = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sb.fs:SetPoint("RIGHT", sb, "RIGHT", 0, 0)
    sb.fs:SetJustifyH("RIGHT")
    sb:SetScript("OnClick", function() DWE.FlightSortNext() end)
    sb:SetScript("OnEnter", function(self)
        self.hover = true
        pcall(DWE.FlightListRefresh)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText((DWE.L or {}).FLIGHT_SORT_TIP or "Sort: distance, price or name")
            GameTooltip:Show()
        end
    end)
    sb:SetScript("OnLeave", function(self)
        self.hover = nil
        pcall(DWE.FlightListRefresh)
        if GameTooltip then GameTooltip:Hide() end
    end)
    list.sort = sb
end

function DWE.FlightRowHi(row, on)
    local pill = DWE.WheelPillStyle and DWE.WheelPillStyle()
    if pill and DWE.SkinPill and row.pill then
        row.selTex:Hide()
        if on then pcall(DWE.SkinPill, row.pill, pill, true, false) end
        row.pill:SetShown(on and true or false)
        return
    end
    if row.pill then row.pill:Hide() end
    local pal = DWE.WheelPalette and DWE.WheelPalette() or {}
    local c = pal.selected or { 1, 0.82, 0 }
    row.selTex:SetColorTexture(c[1] or 1, c[2] or 0.82, c[3] or 0, 0.22)
    row.selTex:SetShown(on and true or false)
end
-- Replace un cadre seulement si sa place change : la liste est rafraichie 4 fois par seconde, et un
-- cadre decroche (ClearAllPoints) n'a plus de place valable jusqu'a l'image suivante. La navigation
-- manette du jeu renvoyait alors son curseur sur le premier bouton (Nearyn 13/12, video).
local function Place(f, point, rel, relPoint, x, y)
    local key = point .. "|" .. tostring(rel) .. "|" .. relPoint .. "|" .. x .. "|" .. y
    if f.dwePlace == key then return end
    f.dwePlace = key
    f:ClearAllPoints()
    f:SetPoint(point, rel, relPoint, x, y)
end
DWE.FlightPlace = Place
function DWE.FlightListRefresh()
    local anchor = rawget(_G, "TaxiFrame")
    if not (anchor and anchor:IsShown()) or not all[1] or not DWE.FlightKeysEnabled() then
        list:Hide(); fold:Hide(); tab:Hide()
        return
    end
    local folded = DialogueWheelE_FlightFold == true
    local pal = folded and (DWE.WheelPalette and DWE.WheelPalette() or {}) or Look(list)
    local nc = pal.normal or { 1, 1, 1 }
    fold.icon:SetVertexColor(nc[1] or 1, nc[2] or 1, nc[3] or 1)
    -- (image : fleche vers la droite ; retournee vers la gauche pour replier)
    if folded then fold.icon:SetTexCoord(0, 1, 0, 1) else fold.icon:SetTexCoord(1, 0, 0, 1) end
    if folded then
        -- (liste repliee : la fleche seule contre la carte, sans cadre ; Nearyn 06/12)
        list:Hide()
        tab:Hide()
        if fold:GetParent() ~= anchor then fold:SetParent(anchor) end
        if not fold.exitsSet then fold.exitsSet = DWE.FlightFoldExits() end
        Place(fold, "TOPLEFT", anchor, "TOPRIGHT", 6, -34)
        fold:Show()
        return
    end
    tab:Hide()
    local fsize = DWE.FlightFontSize()
    ROW_H = fsize + 8
    local eb = list.search
    if eb then
        if DWE.ApplyWheelFont then pcall(DWE.ApplyWheelFont, eb.hint, GameFontDisableSmall, fsize, true) end
        local fp, _, ff = eb.hint:GetFont()
        if fp and eb.SetFont then pcall(eb.SetFont, eb, fp, fsize, ff) end
        eb:SetTextColor(nc[1] or 1, nc[2] or 1, nc[3] or 1)
        local dc = pal.dim or pal.disabled or { 0.6, 0.6, 0.6 }
        eb.hint:SetTextColor(dc[1] or 0.6, dc[2] or 0.6, dc[3] or 0.6)
        eb.icon:SetVertexColor(dc[1] or 0.6, dc[2] or 0.6, dc[3] or 0.6)
        -- (texte grise : dit que les touches 1-0, ou la manette, prennent un vol ; Nearyn 06/12)
        local Lc = DWE.L or {}
        local hint = Lc.FLIGHT_HINT_KEYS or (rawget(_G, "SEARCH") or "Search")
        -- (meme etat que les numeros : manette des l'ouverture, sans attendre un bouton ; Nearyn 13/12)
        if not DWE.FlightNumbersShown() and DWE.PadKeyText and Lc.FLIGHT_HINT_PAD then
            local function K(k) local ok, t = pcall(DWE.PadKeyText, k); return ok and t or nil end
            local up, dn, a, b, y = K("PADDUP"), K("PADDDOWN"), K("PAD1"), K("PAD2"), K("PAD4")
            local x = K("PAD3")
            if DWE.FlightInList() then
                if up and dn and a and y and x and Lc.FLIGHT_HINT_FOCUS then
                    hint = string.format(Lc.FLIGHT_HINT_FOCUS, up .. dn, a, x, y)
                end
            elseif y and x and Lc.FLIGHT_HINT_OUT then
                -- (hors de la liste : seulement ce qui y marche, entrer dans la liste et trier)
                hint = string.format(Lc.FLIGHT_HINT_OUT, y, x)
            end
        end
        eb.hint:SetText(hint)
        DWE.FlightFadeLine(eb.lineL, nc, true)
        DWE.FlightFadeLine(eb.lineR, nc, false)
    end
    local sb = list.sort
    if sb then
        local Lc = DWE.L or {}
        local m = DWE.FlightSortMode()
        local label = (m == "cost" and (Lc.FLIGHT_SORT_COST or "Price")) or (m == "name" and (Lc.FLIGHT_SORT_NAME or "Name"))
            or (Lc.FLIGHT_SORT_DIST or "Distance")
        if DWE.ApplyWheelFont then pcall(DWE.ApplyWheelFont, sb.fs, GameFontHighlightSmall, fsize, true) end
        local sc = sb.hover and (pal.selected or { 1, 0.82, 0 }) or (pal.dim or pal.disabled or { 0.6, 0.6, 0.6 })
        sb.fs:SetTextColor(sc[1] or 1, sc[2] or 1, sc[3] or 1)
        sb.fs:SetText(label)
        sb:SetWidth(math.max(SORT_W - 6, (sb.fs:GetStringWidth() or 0) + 2))
    end
    local cName = Hex(pal.normal or { 1, 1, 1 })
    -- Numeros de la carte : la couleur des numeros de la liste, eclaircie si elle est sombre (themes
    -- clairs : Velin dore, Bulle enluminee, Arcane, Sylvestre, Vieux parchemin, Folio... ; foncee,
    -- elle ne se lisait pas sur la carte, Nearyn 13/12). Changee : les numeros suivent aussitot.
    local kc = pal.selected or { 1, 0.82, 0 }
    local lum = 0.299 * (kc[1] or 1) + 0.587 * (kc[2] or 1) + 0.114 * (kc[3] or 1)
    if lum < 0.55 then
        local t = DWE.FLIGHT_BADGE_LIGHTEN or 0.6
        kc = { (kc[1] or 0) + (1 - (kc[1] or 0)) * t, (kc[2] or 0) + (1 - (kc[2] or 0)) * t, (kc[3] or 0) + (1 - (kc[3] or 0)) * t }
    end
    local old = DWE.flightKeyColor
    DWE.flightKeyColor = kc
    if not (old and old[1] == kc[1] and old[2] == kc[2] and old[3] == kc[3]) then pcall(DWE.FlightKeysBadges) end
    local cKey = Hex(pal.selected or { 1, 0.82, 0 })
    local cDim = Hex(pal.dim or pal.disabled or { 0.63, 0.63, 0.63 })
    local w = 150
    for k = 1, DWE.FLIGHT_KEYS_MAX do
        local slot = slotOf[k]
        local row = list.rows[k]
        if slot then
            if not row then
                -- (ligne cliquable : le vol part, comme sur la carte ; Nearyn 06/12)
                row = CreateFrame("Button", nil, list)

                -- Surbrillance (survol, choix a la manette) : celle du theme, comme un choix
                -- surligne de la roue ; sans theme a bulles, la couleur de surbrillance du theme.
                row.selTex = row:CreateTexture(nil, "BACKGROUND")
                row.selTex:SetAllPoints()
                row.pill = CreateFrame("Frame", nil, row)
                row.pill:SetAllPoints()
                row.pill:SetFrameLevel(math.max(0, row:GetFrameLevel() - 1))
                row.pill:EnableMouse(false)
                row.pill:Hide()
                row.fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.fs:SetJustifyH("LEFT")
                row.fs:SetPoint("LEFT", row, "LEFT", 4, 0)
                row:SetScript("OnClick", function(self) if self.slot and TakeTaxiNode then pcall(TakeTaxiNode, self.slot) end end)
                -- (survol : le trajet se dessine sur la carte de Blizzard, comme en survolant l'icone)
                -- (avec OpenMap Flightmap : comme le survol de sa destination, trajet et bulle d'aide)
                row:SetScript("OnEnter", function(self)
                    self.hover = true
                    DWE.FlightRowHi(self, true)
                    local pin = self.slot and DWE.FlightStbuPin(self.slot)
                    local h = pin and pin:GetScript("OnEnter")
                    self.pinEntered = h and true or nil
                    if h then pcall(h, pin) return end
                    local b = self.slot and rawget(_G, "TaxiButton" .. self.slot)
                    local fn = rawget(_G, "TaxiNodeOnButtonEnter")
                    if b and fn then pcall(fn, b) end
                end)
                row:SetScript("OnLeave", function(self)
                    self.hover, self.pinEntered = nil, nil
                    DWE.FlightRowHi(self, sel ~= nil and list.rows[sel] == self)
                    local pin = self.slot and DWE.FlightStbuPin(self.slot)
                    local h = pin and pin:GetScript("OnLeave")
                    if h then pcall(h, pin) return end
                    local b = self.slot and rawget(_G, "TaxiButton" .. self.slot)
                    local fn = rawget(_G, "TaxiNodeOnButtonLeave")
                    if b and fn then pcall(fn, b) elseif GameTooltip then GameTooltip:Hide() end
                end)
                list.rows[k] = row
            end
            row.slot = slot
            Place(row, "TOPLEFT", list, "TOPLEFT", 4, -SEARCH_H - 6 - (k - 1) * ROW_H)
            row:SetHeight(ROW_H)
            local e = Entry(slot) or {}
            local name = e.name and e.name:match("^[^,]+") or "?"
            if DWE.ApplyWheelFont then pcall(DWE.ApplyWheelFont, row.fs, GameFontHighlightSmall, fsize, true) end
            DWE.FlightRowHi(row, row.hover or sel == k or (DWE.flightHot ~= nil and slot == DWE.flightHot))
            local parts = { DWE.FlightNumbersShown() and string.format("%s%s.|r  %s%s|r", cKey, k == 10 and "0" or tostring(k), cName, name)
                or string.format("%s%s|r", cName, name) }
            if e.yd then
                -- (temps mesure par OpenMap : sans "~" ; estime : avec)
                -- (duree masquable : option « Afficher la duree du vol », demande d'un joueur 14/12)
                local tm = DialogueWheelE_FlightTimeHidden ~= true
                    and ("  " .. (e.measured and "" or "~") .. Time(e.sec or e.yd / DWE.FLIGHT_YD_PER_SEC)) or ""
                parts[#parts + 1] = cDim .. Dist(e.yd) .. tm .. "|r"
            end
            if (e.cost or 0) > 0 then parts[#parts + 1] = DWE.FlightMoney(e.cost) end
            row.fs:SetText(table.concat(parts, "   "))
            row:Show()
            w = math.max(w, row.fs:GetStringWidth() or 0)
        elseif row then
            row:Hide()
        end
    end
    -- (lignes en trop, d'une liste plus longue avant : cachees)
    for k = DWE.FLIGHT_KEYS_MAX + 1, #list.rows do list.rows[k]:Hide() end
    local n = #slotOf
    -- (la recherche commence a 46 et finit a 10 du bord : la liste s'elargit pour son texte grise)
    if eb and eb.hint then w = math.max(w, (eb.hint:GetStringWidth() or 0) + 44 + SORT_W) end
    for k = 1, n do if list.rows[k] then list.rows[k]:SetWidth(w + 8) end end
    local total = DWE.flightTotal or 0
    local extra = 0
    if total > DWE.FLIGHT_KEYS_MAX then
        local off = DWE.flightOffset or 0
        list.range:SetText(string.format("%d-%d / %d", off + 1, off + n, total))
        if DWE.ApplyWheelFont then pcall(DWE.ApplyWheelFont, list.range, GameFontDisableSmall, math.max(9, fsize - 2), true) end
        local dc = pal.dim or pal.disabled or { 0.6, 0.6, 0.6 }
        list.range:SetTextColor(dc[1] or 0.6, dc[2] or 0.6, dc[3] or 0.6)
        list.range:Show()
        extra = (list.range:GetStringHeight() or 10) + 4
    else
        list.range:Hide()
    end
    list:SetSize(w + 16, SEARCH_H + math.max(1, n) * ROW_H + 12 + extra)
    -- La liste fait partie de la carte de vol : la navigation manette du jeu parcourt ses lignes
    -- comme les points de la carte (un seul curseur : droite / gauche entre carte et liste, haut /
    -- bas dans la liste, A part). Le jeu interdit a un addon de mettre sa navigation en pause
    -- (ADDON_ACTION_FORBIDDEN, Nearyn 13/12) : on ne la touche pas, on s'y insere.
    if list:GetParent() ~= anchor then
        list:SetParent(anchor)
        fold:SetParent(anchor)
    end
    -- Liste mise a part pour la navigation du jeu (sous-section) : le curseur de la carte ne peut
    -- pas y entrer a la croix ; seul Triangle l'y fait entrer et sortir (Nearyn 13/12 : deux menus
    -- separes, rien d'autre).
    if not list.navApart and not (InCombatLockdown and InCombatLockdown()) then
        local mark = rawget(_G, "SmartNavigation_MarkFrameSubSection")
        if type(mark) == "function" and pcall(mark, list, "StorytaleFlightList") then list.navApart = true end
    end
    list:SetFrameLevel((anchor:GetFrameLevel() or 0) + 20)
    Place(list, "TOPLEFT", anchor, "TOPRIGHT", 2, -30)
    local was = list:IsShown() and list.navRows
    list:Show()
    fold:SetFrameLevel(list:GetFrameLevel() + 10)
    Place(fold, "TOPLEFT", list, "TOPLEFT", 8, -7)
    fold:Show()
    if was ~= n then
        list.navRows = n
        pcall(DWE.FlightLockRows, n)
        DWE.FlightListIgnore(not inListMode)
        local sn = rawget(_G, "SmartNavigation")
        if sn and type(sn.RefreshButtonGroups) == "function" and sn.IsVisible and sn:IsVisible() then
            pcall(sn.RefreshButtonGroups, sn, anchor)
        end
    end
end
function DWE.FlightPadFocus() return false end
-- Curseur du jeu verrouille dans la liste (Nearyn 13/12 : il en sortait en la parcourant) : haut /
-- bas restent dans la liste et bouclent, gauche / droite ne font rien ; Triangle en ressort. Par les
-- renvois de direction que le jeu prevoit pour les addons (sans danger hors combat, d'apres lui).
function DWE.FlightLockRows(n)
    local add, dirs = rawget(_G, "SmartNavigation_AddJumpNavigationOverride"), rawget(_G, "SMART_NAV_INPUT_DIRECTION")
    local clear = rawget(_G, "SmartNavigation_ClearJumpNavigationOverrides")
    if type(add) ~= "function" or type(dirs) ~= "table" or (InCombatLockdown and InCombatLockdown()) then return false end
    local rows = list.rows or {}
    local above, below = DWE.FlightListMore()
    for k, row in ipairs(rows) do
        if k <= n then
            -- (au bord : la liste defile, le curseur reste sur la ligne ; sinon il boucle)
            add(row, dirs.UP, rows[k > 1 and k - 1 or (above and 1 or n)])
            add(row, dirs.DOWN, rows[k < n and k + 1 or (below and n or 1)])
            add(row, dirs.LEFT, true)
            add(row, dirs.RIGHT, true)
        elseif type(clear) == "function" then
            clear(row)
        end
    end
    return true
end
-- Deux menus separes (Nearyn 13/12) : sur la carte, la navigation manette du jeu ignore la liste
-- (le curseur ne peut pas y entrer) ; Triangle / Y passe dans la liste, seule accessible, curseur
-- verrouille dedans ; Triangle / Y de nouveau revient au point de la carte d'ou il venait. Par les
-- marques que le jeu prevoit pour les addons (sans danger hors combat, d'apres lui).
local mapButton
function DWE.FlightInList() return inListMode end
function DWE.FlightListIgnore(on)
    local mark, clear = rawget(_G, "SmartNavigation_MarkFrameIgnored"), rawget(_G, "SmartNavigation_ClearIgnoreStatus")
    if type(mark) ~= "function" or type(clear) ~= "function" or (InCombatLockdown and InCombatLockdown()) then return false end
    if on then pcall(mark, list) else pcall(clear, list) end
    -- (la fleche qui replie la liste fait partie du menu de la carte : jamais marquee ici. Le
    -- 13/12, la marquer pendant que le curseur etait dessus l'y coincait.)
    pcall(clear, fold)
    -- Dans la liste, seules les lignes : la recherche (on ne tape pas a la manette) et le bouton de
    -- tri (Carre trie) accrochaient le curseur, sans issue (Nearyn 13/12).
    if list.search then pcall(mark, list.search) end
    local sb = rawget(_G, "DWE_FlightSort")
    if sb then pcall(mark, sb) end
    DWE.FlightFoldExits()
    return true
end
-- Fleche (menu de la carte) : gauche, haut et bas ramenent sur un vol de la carte, droite rien ;
-- elle n'a ni voisin fiable ni verrou sinon.
function DWE.FlightMapFirst()
    for k = 1, #slotOf do
        local b = rawget(_G, "TaxiButton" .. slotOf[k])
        if b and b:IsShown() then return b end
    end
end
function DWE.FlightFoldExits()
    local add, dirs = rawget(_G, "SmartNavigation_AddJumpNavigationOverride"), rawget(_G, "SMART_NAV_INPUT_DIRECTION")
    if type(add) ~= "function" or type(dirs) ~= "table" or (InCombatLockdown and InCombatLockdown()) then return false end
    local function back() return DWE.FlightMapFirst() or true end
    pcall(add, fold, dirs.LEFT, back)
    pcall(add, fold, dirs.UP, back)
    pcall(add, fold, dirs.DOWN, back)
    pcall(add, fold, dirs.RIGHT, true)
    return true
end
-- Dans la liste, le reste de la carte est ignore aussi : les verrous de direction ne valent que pour
-- les 4 directions exactes de la croix, le stick passait a cote (Nearyn 13/12). On ne rend que ce
-- qu'on a marque nous-memes.
local mapIgnored = {}
function DWE.FlightMapIgnore(on)
    local mark, clear = rawget(_G, "SmartNavigation_MarkFrameIgnored"), rawget(_G, "SmartNavigation_ClearIgnoreStatus")
    local anchor = rawget(_G, "TaxiFrame")
    if type(mark) ~= "function" or type(clear) ~= "function" or (InCombatLockdown and InCombatLockdown()) then return false end
    if on and anchor and anchor.GetChildren then
        for _, c in ipairs({ anchor:GetChildren() }) do
            if c ~= list and not mapIgnored[c] and rawget(c, "smartNavigationIgnored") ~= true then
                mapIgnored[c] = true
                pcall(mark, c)
            end
        end
    elseif not on then
        for c in pairs(mapIgnored) do pcall(clear, c) end
        wipe(mapIgnored)
    end
    return true
end
function DWE.FlightPadJump()
    local sn, anchor = rawget(_G, "SmartNavigation"), rawget(_G, "TaxiFrame")
    if not (sn and anchor and type(sn.SetTargetButtonForFrame) == "function") then return false end
    if InCombatLockdown and InCombatLockdown() then return false end
    if inListMode then
        inListMode = false
        DWE.FlightMapIgnore(false)
        -- (point de depart plus valable, ou la fleche : le premier vol de la carte ; sans cible, le
        -- curseur restait sur la liste devenue inaccessible, Nearyn 13/12)
        local target = mapButton
        if not (target and target ~= fold and target.IsShown and target:IsShown()) then
            target = DWE.FlightMapFirst()
        end
        if target then pcall(sn.SetTargetButtonForFrame, sn, anchor, target) end
        DWE.FlightListIgnore(true)
        pcall(DWE.FlightListRefresh)
        return true
    end
    local row = list.rows and list.rows[1]
    if not (row and row:IsShown()) then return false end
    local okC, cur = pcall(sn.GetCurrentButton, sn)
    mapButton = okC and cur or nil
    inListMode = true
    DWE.FlightListIgnore(false)
    DWE.FlightMapIgnore(true)
    pcall(sn.SetTargetButtonForFrame, sn, anchor, row)
    pcall(DWE.FlightListRefresh)
    return true
end
-- Manette : croix haut / bas = choisir une ligne (le trajet se dessine), A / Croix = partir.
function DWE.FlightPadStep(d)
    local n = #slotOf
    if n == 0 then return false end
    local prev = sel and list.rows[sel]
    if prev and prev:GetScript("OnLeave") then pcall(prev:GetScript("OnLeave"), prev) end
    sel = sel and ((sel - 1 + d) % n + 1) or (d > 0 and 1 or n)
    pcall(DWE.FlightListRefresh)
    local row = list.rows[sel]
    if row and row:GetScript("OnEnter") then pcall(row:GetScript("OnEnter"), row) end
    return true
end
function DWE.FlightPadTake()
    local slot = sel and slotOf[sel]
    if slot and TakeTaxiNode then pcall(TakeTaxiNode, slot) return true end
    return false
end

local keys = CreateFrame("Frame", "DWE_FlightKeys", UIParent)
keys:SetFrameStrata("DIALOG")
keys:Hide()
keys:EnableKeyboard(true)
if keys.SetPropagateKeyboardInput then pcall(keys.SetPropagateKeyboardInput, keys, true) end
local DIGIT = { ["1"] = 1, ["2"] = 2, ["3"] = 3, ["4"] = 4, ["5"] = 5, ["6"] = 6, ["7"] = 7, ["8"] = 8, ["9"] = 9, ["0"] = 10,
    NUMPAD1 = 1, NUMPAD2 = 2, NUMPAD3 = 3, NUMPAD4 = 4, NUMPAD5 = 5, NUMPAD6 = 6, NUMPAD7 = 7, NUMPAD8 = 8, NUMPAD9 = 9, NUMPAD0 = 10 }
keys:SetScript("OnKeyDown", function(self, key)
    if type(key) == "string" and not key:find("^PAD") then DWE.FlightNumbersSet(true, "touche " .. key) end
    local k = DIGIT[key]
    local mods = (IsShiftKeyDown and IsShiftKeyDown()) or (IsControlKeyDown and IsControlKeyDown()) or (IsAltKeyDown and IsAltKeyDown())
    local slot = k and not mods and slotOf[k]
    local fight = InCombatLockdown and InCombatLockdown()
    if self.SetPropagateKeyboardInput and not fight then pcall(self.SetPropagateKeyboardInput, self, not slot) end
    if slot and TakeTaxiNode then pcall(TakeTaxiNode, slot) end
end)
if keys.EnableGamePadButton then
    pcall(keys.EnableGamePadButton, keys, true)
    if keys.SetPropagateGamePadInput then pcall(keys.SetPropagateGamePadInput, keys, true) end
    keys:SetScript("OnGamePadButtonDown", function(self, button)
        local mine = false
        if not (DWE.PadStickKey and DWE.PadStickKey(button)) then
            DWE.FlightPadPressed()
            DWE.FlightNumbersSet(false, "bouton " .. tostring(button))
        end
        -- (croix, A, B : a la navigation du jeu, qui parcourt carte et liste ; X / Carre : le tri ;
        -- Y / Triangle : son curseur saute de la carte a la liste et retour)
        if DWE.FlightOpenMapButton(button, true) then mine = true end
        if list:IsShown() and button == "PAD3" then pcall(DWE.FlightSortNext); mine = true end
        if list:IsShown() and button == "PAD4" then mine = DWE.FlightPadJump() end
        if self.SetPropagateGamePadInput and not (InCombatLockdown and InCombatLockdown()) then
            pcall(self.SetPropagateGamePadInput, self, not mine)
        end
    end)
end
-- Trajet choisi en ce moment : ligne de la liste survolee (souris ou curseur manette), point de la
-- carte sous la souris ou sous le curseur manette du jeu.
function DWE.FlightHotSlot()
    for _, r in ipairs(list.rows or {}) do
        if r:IsShown() and r.hover and r.slot then return r.slot, true end
    end
    local sn = rawget(_G, "SmartNavigation")
    if sn and type(sn.GetCurrentButton) == "function" then
        local okC, cur = pcall(sn.GetCurrentButton, sn)
        if okC and type(cur) == "table" and cur.dweSlot and cur.IsVisible and cur:IsVisible() then return cur.dweSlot end
    end
    for i = 1, ((NumTaxiNodes and NumTaxiNodes()) or 0) do
        local b = rawget(_G, "TaxiButton" .. i)
        if b and b:IsVisible() and b.IsMouseOver and b:IsMouseOver() then return i end
    end
end
-- Carte d'OpenMap Flightmap a la manette (Nearyn 13/12) : L1 zoome, R1 dezoome, en continu tant
-- qu'on tient ; L1 + R1 tenus, la croix deplace la vue. Les sticks restent au jeu (WoW les lui
-- envoie quoi qu'un addon fasse) ; les boutons, Storytale les garde : rien ne bouge en jeu.
-- Par la vue d'OpenMap (TaxiMap.SetViewTarget, MapEngine.Size) et la place de ses points de vol
-- (node.u / node.v) : ni curseur ni rien de son interieur.
local zoomPad = { held = {} }
local function OpenMapView()
    local view = rawget(_G, "STBU_OpenMapFlightViewport")
    local om = rawget(_G, "STBU_OpenMapFlightmap")
    local tm = type(om) == "table" and om.TaxiMap
    if not (view and view.IsVisible and view:IsVisible() and type(tm) == "table" and type(tm.SetViewTarget) == "function") then return nil end
    return view, tm, om
end
DWE.FlightOpenMapView = OpenMapView
-- Ou en est la vue : centre (u, v), pixels d'ecran par unite (pu, pv) et zoom, d'apres les points
-- de vol affiches (positions ramenees a l'ecran : la carte d'OpenMap est a l'echelle du zoom).
function DWE.FlightOpenMapFrame(view)
    -- D'abord par le fond de carte lui-meme (cadre de la taille de la carte, a l'echelle du zoom) :
    -- marche a tous les zooms, meme sans point de vol a l'ecran (Nearyn 13/12 : trop zoome, plus
    -- rien ne marchait).
    local om = rawget(_G, "STBU_OpenMapFlightmap")
    local eng = type(om) == "table" and om.MapEngine
    local vk = view.GetEffectiveScale and view:GetEffectiveScale() or 1
    local W, H
    if type(eng) == "table" and type(eng.Size) == "function" then
        local okS, w, h = pcall(eng.Size)
        if okS and tonumber(w) and tonumber(h) and w > 0 and h > 0 then W, H = w, h end
    end
    local vw, vh = view:GetSize()
    local vcx, vcy = view:GetCenter()
    if W and vw and vh and vw > 0 and vh > 0 and vcx and vcy and view.GetChildren then
        for _, c in ipairs({ view:GetChildren() }) do
            local cw, ch = c:GetSize()
            if cw and ch and math.abs(cw - W) < 0.5 and math.abs(ch - H) < 0.5 then
                local l, t = c:GetLeft(), c:GetTop()
                local ce = c.GetEffectiveScale and c:GetEffectiveScale() or 1
                if l and t and ce > 0 then
                    local pu, pv = W * ce, H * ce
                    local u = (vcx * vk - l * ce) / pu
                    local v = (t * ce - vcy * vk) / pv
                    local z = (ce / vk) / math.min(vw / W, vh / H)
                    return u, v, pu, pv, z
                end
            end
        end
    end
    local pins = {}
    local function Walk(f, depth)
        if not f or depth > 6 or not f.GetChildren then return end
        for _, c in ipairs({ f:GetChildren() }) do
            local node = rawget(c, "node")
            if type(node) == "table" and node.u and node.v and c.IsVisible and c:IsVisible() then
                local x, y = c:GetCenter()
                local k = c.GetEffectiveScale and c:GetEffectiveScale() or 1
                if x and y then pins[#pins + 1] = { u = node.u, v = node.v, x = x * k, y = y * k } end
            end
            Walk(c, depth + 1)
        end
    end
    Walk(view, 1)
    if #pins < 2 then return nil end
    local a, bu, bv = pins[1], nil, nil
    for i = 2, #pins do
        local p = pins[i]
        if math.abs(p.u - a.u) > 1e-4 and (not bu or math.abs(p.u - a.u) > math.abs(bu.u - a.u)) then bu = p end
        if math.abs(p.v - a.v) > 1e-4 and (not bv or math.abs(p.v - a.v) > math.abs(bv.v - a.v)) then bv = p end
    end
    if not (bu and bv) then return nil end
    local pu = (bu.x - a.x) / (bu.u - a.u)
    local pv = (a.y - bv.y) / (bv.v - a.v) -- (v grandit vers le bas de l'ecran)
    if math.abs(pu) < 1e-3 or math.abs(pv) < 1e-3 then return nil end
    local cx, cy = view:GetCenter()
    if not (cx and cy) then return nil end
    local vk = view.GetEffectiveScale and view:GetEffectiveScale() or 1
    cx, cy = cx * vk, cy * vk
    -- zoom d'OpenMap : pixels par unite = largeur de la carte x min(vw / W, vh / H) x zoom
    local z
    local om = rawget(_G, "STBU_OpenMapFlightmap")
    local eng = type(om) == "table" and om.MapEngine
    if type(eng) == "table" and type(eng.Size) == "function" then
        local okS, W, H = pcall(eng.Size)
        local vw, vh = view:GetSize()
        if okS and W and H and W > 0 and H > 0 and vw and vh and vw > 0 and vh > 0 then
            z = pu / (vk * W * math.min(vw / W, vh / H))
        end
    end
    return a.u + (cx - a.x) / pu, a.v + (a.y - cy) / pv, pu, pv, z
end
local function PadDown(k)
    if zoomPad.held[k] then return true end
    local ok, d = pcall(IsKeyDown, k)
    return ok and d == true
end
-- (croix : l'etat du jeu seul, jamais un "tenu" garde de cote)
local function RawDown(k) local ok, d = pcall(IsKeyDown, k) return ok and d == true end
local function MaxZoom(om)
    local cfg = type(om) == "table" and om.Config
    local ok, z = pcall(function() return cfg.Get("maxZoom") end)
    return (ok and tonumber(z)) or 48
end
-- Boutons pris par la carte d'OpenMap (appele a chaque appui) : vrai = Storytale le garde.
function DWE.FlightOpenMapButton(button, down)
    if not OpenMapView() then zoomPad.held[button] = nil return false end
    if down == false then
        local mine = zoomPad.held[button] ~= nil
        zoomPad.held[button] = nil
        return mine
    end
    if button == "PADLSHOULDER" or button == "PADRSHOULDER" then
        zoomPad.held[button] = true
        zoomPad.press = { b = button, t = 0 }
        return true
    end
    if type(button) == "string" and button:find("^PADD[UDLR]") and PadDown("PADLSHOULDER") and PadDown("PADRSHOULDER") then
        zoomPad.held[button] = true
        return true
    end
    return false
end
-- Croix prise a la navigation manette du jeu pendant L1 + R1 : elle passe par des raccourcis
-- prioritaires (comme la roue en conversation) ; un cadre ne la recoit pas avant elle (video de
-- Nearyn 13/12 : la croix choisissait les points de vol au lieu de deplacer la carte).
local padNop
local function DpadTake(on)
    on = on and true or false
    if (zoomPad.dpad or false) == on or (InCombatLockdown and InCombatLockdown()) then return end
    if not (SetOverrideBindingClick and ClearOverrideBindings) then return end
    if on then
        if not padNop then
            padNop = CreateFrame("Button", "DWE_FlightPadNop", UIParent)
            padNop:SetScript("OnClick", function() end)
        end
        for _, k in ipairs({ "PADDUP", "PADDDOWN", "PADDLEFT", "PADDRIGHT" }) do
            pcall(SetOverrideBindingClick, keys, true, k, "DWE_FlightPadNop")
        end
    else
        pcall(ClearOverrideBindings, keys)
    end
    zoomPad.dpad = on
end
DWE.FlightDpadTake = DpadTake
-- Cible de la vue (centre u, v et zoom), lue sur la vue une fois puis tenue par Storytale tant
-- qu'on enchaine : la vue d'OpenMap glisse vers elle avec du retard, la relire faisait sauter.
-- ku / kv : pixels d'ecran par unite et par point de zoom (pour deplacer a vitesse d'ecran).
local function Target(view)
    local T = zoomPad.target
    if T then return T end
    local u, v, pu, pv, z = DWE.FlightOpenMapFrame(view)
    if not (u and z and z > 0) then return nil end
    T = { u = u, v = v, z = z, ku = pu / z, kv = pv / z }
    zoomPad.target = T
    return T
end
function DWE.FlightPadZoomTick(el)
    local view, tm, om = OpenMapView()
    if not view then
        zoomPad.press, zoomPad.target = nil, nil
        wipe(zoomPad.held)
        DpadTake(false)
        return false
    end
    -- (relache pendant que Storytale n'ecoutait pas : IsKeyDown fait foi)
    for k in pairs(zoomPad.held) do
        local ok, d = pcall(IsKeyDown, k)
        if ok and not d then zoomPad.held[k] = nil end
    end
    local L, R = PadDown("PADLSHOULDER"), PadDown("PADRSHOULDER")
    -- Croix prise des qu'une gachette est tenue (croix lachee), rendue quand plus aucune ne l'est
    -- (croix lachee) : appuyer R1 et la croix presque ensemble, en zoomant a L1, la donnait encore
    -- a la navigation du jeu. Un appui commence chez la navigation du jeu y finit, sinon elle
    -- garde la direction enfoncee et la croix reste bloquee (Nearyn 13/12).
    local dpadDown = RawDown("PADDUP") or RawDown("PADDDOWN") or RawDown("PADDLEFT") or RawDown("PADDRIGHT")
    if (L or R) and not dpadDown then DpadTake(true)
    elseif not (L or R) and not dpadDown then DpadTake(false) end
    if L and R then
        -- (les deux ensemble : pas de zoom ; toute la manette reste a Storytale, la croix ne va
        -- pas aux points de vol)
        zoomPad.wasChord = true
        -- (prise seulement croix lachee, et rendue seulement croix lachee : un appui commence chez
        -- la navigation du jeu y finit, sinon elle garde la direction enfoncee et la croix reste
        -- bloquee ; Nearyn 13/12)
        if not zoomPad.dpad then return true end
        if keys.SetPropagateGamePadInput and not (InCombatLockdown and InCombatLockdown()) then
            pcall(keys.SetPropagateGamePadInput, keys, false)
        end
        local dx = (RawDown("PADDRIGHT") and 1 or 0) - (RawDown("PADDLEFT") and 1 or 0)
        local dy = (RawDown("PADDUP") and 1 or 0) - (RawDown("PADDDOWN") and 1 or 0)
        if dx == 0 and dy == 0 then return true end
        local T = Target(view)
        if not T then return true end
        zoomPad.panned, zoomPad.idle, zoomPad.oneT = true, 0, 0
        local speed = (DWE.FLIGHT_PAN_PX or 500) * el
        T.u = math.max(-0.15, math.min(1.15, T.u + dx * speed / (T.ku * T.z)))
        T.v = math.max(-0.15, math.min(1.15, T.v - dy * speed / (T.kv * T.z)))
        pcall(tm.SetViewTarget, T.u, T.v, T.z, false)
        return true
    end
    -- Zoom : la gachette tenue decide, a chaque image (Nearyn 13/12 : alterner vite L1 / R1, ou
    -- deplacer puis zoomer, bloquait). Deplacement et zoom partagent une seule cible (centre +
    -- zoom), gardee de l'un a l'autre : on enchaine sans saut ni attente.
    local dir = (L and not R) and 1 or (R and not L) and -1 or nil
    if not dir then
        zoomPad.panned, zoomPad.wasChord, zoomPad.oneT = nil, nil, nil
        zoomPad.idle = (zoomPad.idle or 0) + el
        if zoomPad.idle > 0.4 then zoomPad.target = nil end
        return false
    end
    zoomPad.oneT = (zoomPad.oneT or 0) + el
    -- (un court instant au tout premier appui : l'autre gachette peut suivre pour L1 + R1 ; et
    -- juste apres un deplacement, le temps de relacher l'autre gachette ; pas quand on enchaine)
    if not zoomPad.target and not zoomPad.wasChord and zoomPad.oneT < 0.12 then return true end
    if zoomPad.panned and zoomPad.oneT < 0.08 then return true end
    local T = Target(view)
    if not T then return true end
    zoomPad.idle = 0
    -- Zoom continu, autour du centre de la vue : x2 en 0,6 s environ.
    T.z = math.max(0.85, math.min(MaxZoom(om), T.z * 2 ^ (dir * (DWE.FLIGHT_ZOOM_RATE or 1.6) * el)))
    pcall(tm.SetViewTarget, T.u, T.v, T.z, false)
    return true
end
-- Ligne choisie dont le point d'OpenMap n'etait pas a l'ecran (cache hors de la vue) : son trajet
-- ne se dessinait pas. Des que la vue l'a rejoint et que le point est affiche, on le survole
-- comme a l'ordinaire : trajet et bulle d'aide d'OpenMap (Nearyn 13/12).
function DWE.FlightRowPinRetry()
    for _, r in ipairs(list.rows or {}) do
        if r:IsShown() and r.hover and r.slot and not r.pinEntered then
            local pin = DWE.FlightStbuPin(r.slot)
            local h = pin and pin:GetScript("OnEnter")
            if h then
                r.pinEntered = true
                pcall(h, pin)
            end
            return
        end
    end
end
-- Trajet choisi hors de la vue d'OpenMap (dans la liste) : la vue glisse jusqu'a lui, au meme
-- zoom (Nearyn 13/12). Rien ne bouge s'il est deja a l'ecran.
function DWE.FlightRevealSlot(slot)
    local view, tm = OpenMapView()
    if not (view and slot) then return false end
    local node
    local function Walk(f, depth)
        if node or not f or depth > 6 or not f.GetChildren then return end
        for _, c in ipairs({ f:GetChildren() }) do
            local nd = rawget(c, "node")
            if type(nd) == "table" and nd.slot == slot and nd.u and nd.v then node = nd return end
            Walk(c, depth + 1)
        end
    end
    Walk(view, 1)
    if not node then return false end
    local u, v, pu, pv, z = DWE.FlightOpenMapFrame(view)
    if not u then return false end
    local vw, vh = view:GetSize()
    local vk = view.GetEffectiveScale and view:GetEffectiveScale() or 1
    if not (vw and vh) then return false end
    local margin = 40
    local dx, dy = (node.u - u) * pu, (node.v - v) * pv
    if math.abs(dx) <= vw * vk / 2 - margin and math.abs(dy) <= vh * vk / 2 - margin then return false end
    pcall(tm.SetViewTarget, node.u, node.v, nil, false)
    -- (la cible du zoom / deplacement a la manette repart de la nouvelle vue)
    zoomPad.target = (z and z > 0) and { u = node.u, v = node.v, z = z, ku = pu / z, kv = pv / z } or nil
    return true
end
-- Aide sur la carte d'OpenMap, manette en main : comment zoomer et la deplacer.
function DWE.FlightMapHint()
    local view = OpenMapView()
    local Lc = DWE.L or {}
    local show = view and not DWE.FlightNumbersShown() and Lc.FLIGHT_HINT_MAP and DWE.PadKeyText
    if not show then
        if keys.mapHint then keys.mapHint:Hide() end
        return
    end
    local function K(k) local ok, t = pcall(DWE.PadKeyText, k); return ok and t or nil end
    local l1, r1 = K("PADLSHOULDER"), K("PADRSHOULDER")
    local dpad = (K("PADDUP") or "") .. (K("PADDDOWN") or "") .. (K("PADDLEFT") or "") .. (K("PADDRIGHT") or "")
    if not (l1 and r1) then if keys.mapHint then keys.mapHint:Hide() end return end
    local fs = keys.mapHint
    if not fs then
        fs = keys:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        keys.mapHint = fs
    end
    local pal = (DWE.WheelPalette and DWE.WheelPalette()) or {}
    local c = pal.normal or { 1, 1, 1 }
    if DWE.ApplyWheelFont then pcall(DWE.ApplyWheelFont, fs, GameFontHighlightSmall, DWE.FlightFontSize and DWE.FlightFontSize() or 12, true) end
    fs:SetTextColor(c[1] or 1, c[2] or 1, c[3] or 1)
    fs:ClearAllPoints()
    fs:SetPoint("BOTTOM", view, "BOTTOM", 0, 10)
    fs:SetText(string.format(Lc.FLIGHT_HINT_MAP, l1, r1, l1, r1, dpad))
    fs:Show()
end

-- Bascule manette <-> clavier / souris de la carte de vol (numeros, aides), sur toutes les entrees
-- (Nearyn 13/12) : touche ou clic, et aussi un vrai mouvement de souris ; bouton de manette, et
-- aussi un stick pousse. Le curseur que la navigation manette du jeu deplace (sur le point choisi)
-- ne compte pas comme la souris : seulement s'il bouge sans manette touchee depuis 0,6 s.
local lastPadAt, curX, curY = 0, nil, nil
function DWE.FlightInputTick()
    local now = GetTime and GetTime() or 0
    local okT, touched = pcall(DWE.PadReallyTouched or function() return false end, true)
    if okT and touched then
        lastPadAt = now
        DWE.FlightNumbersSet(false, "manette touchee")
    end
    if not GetCursorPosition then return end
    local x, y = GetCursorPosition()
    if curX and (math.abs(x - curX) + math.abs(y - curY)) > 8 and now - lastPadAt > 0.6
        and not ((DWE.padMouseGraceUntil or 0) > now) then
        DWE.FlightNumbersSet(true, "souris deplacee")
    end
    curX, curY = x, y
end
function DWE.FlightPadPressed() lastPadAt = GetTime and GetTime() or 0 end
if keys.EnableGamePadButton and keys.HasScript and keys:HasScript("OnGamePadButtonUp") then
    keys:SetScript("OnGamePadButtonUp", function(self, button)
        -- (relacher d'un bouton que la carte d'OpenMap a garde : il ne va pas non plus au jeu)
        local mine = DWE.FlightOpenMapButton(button, false)
        if self.SetPropagateGamePadInput and not (InCombatLockdown and InCombatLockdown()) then
            pcall(self.SetPropagateGamePadInput, self, not mine)
        end
    end)
end
-- Croix haut / bas sur la premiere / derniere ligne : la liste defile d'une ligne (le curseur du
-- jeu y reste, voir DWE.FlightLockRows) ; au bout, retour en haut / en bas comme avant.
local padScroll = {}
function DWE.FlightPadScrollTick()
    if not (inListMode and list:IsShown()) then padScroll.cur, padScroll.up, padScroll.dn = nil, nil, nil return end
    local sn = rawget(_G, "SmartNavigation")
    local cur
    if sn and type(sn.GetCurrentButton) == "function" then
        local ok, b = pcall(sn.GetCurrentButton, sn)
        cur = ok and b or nil
    end
    local up = RawDown("PADDUP")
    local dn = RawDown("PADDDOWN")
    local n = #slotOf
    local last = padScroll.cur
    if last and n > 0 then
        if dn and not padScroll.dn and last == list.rows[n] then
            if not DWE.FlightListScroll(1) and (DWE.flightOffset or 0) > 0 then
                -- (bout de la liste : le curseur est reparti en haut, la liste aussi)
                DWE.FlightListScroll(-(DWE.flightTotal or 0))
            end
        elseif up and not padScroll.up and last == list.rows[1] then
            if not DWE.FlightListScroll(-1) and (DWE.flightTotal or 0) > DWE.FLIGHT_KEYS_MAX then
                DWE.FlightListScroll(DWE.flightTotal or 0)
            end
        end
    end
    padScroll.cur, padScroll.up, padScroll.dn = cur, up, dn
end
keys:SetScript("OnUpdate", function(self, el)
    pcall(DWE.FlightInputTick)
    pcall(DWE.FlightPadScrollTick)
    pcall(DWE.FlightPadZoomTick, el)
    -- (pas de zoom de la camera ici : le jeu le bloque carte ouverte, et l'imiter faisait aussi
    -- tourner la camera ; lui rendre la main demande un appel interdit aux addons. Nearyn 13/12)
    -- (surbrillance du numero suivie de pres ; le reste 4 fois par seconde)
    local okH, hot, fromList = pcall(DWE.FlightHotSlot)
    hot = okH and hot or nil
    fromList = okH and fromList or nil
    if hot ~= DWE.flightHot or fromList ~= DWE.flightHotFromList then
        if hot and fromList and hot ~= DWE.flightHot then pcall(DWE.FlightRevealSlot, hot) end
        -- (voir plus bas : trajet dessine quand le point arrive a l'ecran)
        DWE.flightHot, DWE.flightHotFromList = hot, fromList
        pcall(DWE.FlightKeysBadges)
        pcall(DWE.FlightListRefresh)
    end
    pcall(DWE.FlightRowPinRetry)
    self.t = (self.t or 0) + el
    if self.t < 0.25 then return end
    self.t = 0
    pcall(DWE.FlightKeysBadges)
    pcall(DWE.FlightListRefresh)
    pcall(DWE.FlightMapHint)
end)
keys:SetScript("OnEvent", function(self, ev)
    if ev == "GLOBAL_MOUSE_DOWN" then
        if self:IsShown() then DWE.FlightNumbersSet(true, "clic") end
        return
    end
    list.navRows = nil
    inListMode = false
    DWE.FlightMapIgnore(false)
    -- (le jeu deplace le curseur sur la carte qui s'ouvre : ce n'est pas la souris)
    if ev == "TAXIMAP_OPENED" and GetTime then DWE.padMouseGraceUntil = GetTime() + 1.0 end
    if ev == "TAXIMAP_OPENED" then
        -- (manette branchee et mode manette : numeros caches d'office, la souris ou le clavier les
        -- rend ; sinon montres)
        numbersShown = not (DWE.GamePadOn and DWE.GamePadOn())
    end
    if ev == "TAXIMAP_OPENED" and DWE.FlightKeysEnabled() then
        sel = nil
        DWE.flightFilter = ""
        if list.search then list.search:SetText("") end
        pcall(DWE.FlightKeysBuild)
        pcall(DWE.FlightKeysBadges)
        pcall(DWE.FlightListRefresh)
        self.t = 0
        self:Show()
    else
        wipe(keyOf); wipe(slotOf); wipe(all)
        DWE.flightHot, DWE.flightHotFromList = nil, nil
        zoomPad.press, zoomPad.target = nil, nil
        wipe(zoomPad.held)
        pcall(DpadTake, false)
        if keys.mapHint then keys.mapHint:Hide() end
        for i = 1, 60 do
            local b = rawget(_G, "TaxiButton" .. i)
            if b and b.dweLit and b.UnlockHighlight then b:UnlockHighlight(); b.dweLit = nil end
        end
        if list.search then list.search:ClearFocus() end
        pcall(DWE.FlightKeysBadges)
        list:Hide(); fold:Hide(); tab:Hide()
        sel = nil
        self:Hide()
    end
end)
DWE.FlightContinentMap = ContinentMap
-- La carte demandee pendant le maitre de vol en conversation : la liste s'ouvre comme a
-- l'ouverture de la carte.
function DWE.FlightKeysOpen()
    local h = keys:GetScript("OnEvent")
    if h then h(keys, "TAXIMAP_OPENED") end
end
pcall(keys.RegisterEvent, keys, "TAXIMAP_OPENED")
pcall(keys.RegisterEvent, keys, "TAXIMAP_CLOSED")
pcall(keys.RegisterEvent, keys, "GLOBAL_MOUSE_DOWN")
