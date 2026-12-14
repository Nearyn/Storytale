-- Storytale : le maitre de vol en conversation (Nearyn 14/12, mode par defaut).
-- Au lieu de la carte, le maitre de vol repond dans la bulle et la roue propose les regions,
-- puis leurs destinations ; « Montrez-moi la carte » rend la carte (celle d'OpenMap Flightmap si
-- installe, avec la liste de Storytale si elle est activee). La carte du jeu reste ouverte, mais
-- invisible et traversable, tant que la roue est la : c'est elle qui tient la session de vol.
local DWE = DWE
if not DWE then return end

-- Active par defaut ; case « Maitre de vol en conversation » dans les options (Commandes).
function DWE.FlightTalkEnabled() return DialogueWheelE_FlightTalkOff ~= true end

-- Etat de la conversation en cours (nil hors carte de vol) :
-- region = region choisie (nil : liste des regions), map = carte demandee, leaving = depart.
DWE.flightTalk = nil
function DWE.FlightTalkOn() return DWE.flightTalk ~= nil and not DWE.flightTalk.map end

local DIRECT_MAX = 6 -- jusqu'a ce nombre de destinations, pas de regions : les destinations tout de suite
local ICON_FLY = "Interface\\GossipFrame\\TaxiGossipIcon"
local ICON_REGION = "Interface\\Icons\\INV_Misc_Map_01"
local ICON_MAP = "Interface\\Icons\\INV_Misc_Map02"
local ICON_BACK = "Interface\\GossipFrame\\GossipGossipIcon"

local function L() return DWE.L or {} end
local function Pick(t, seed)
    if type(t) ~= "table" then return t end
    if #t == 0 then return nil end
    return t[(seed % #t) + 1]
end

-- Capitales : leur propre carte dans le jeu, mais elles font partie de leur zone (Hurlevent dans
-- la foret d'Elwynn, Forgefer dans Dun Morogh ; Nearyn 14/12). Carte de la ville -> carte de la zone.
local CITY_ZONE = {
    [1453] = 1429, [1455] = 1426, [1457] = 1438, -- Hurlevent, Forgefer, Darnassus
    [1454] = 1411, [1456] = 1412, [1458] = 1420, -- Orgrimmar, Les Pitons-du-Tonnerre, Fossoyeuse
    [1954] = 1941, [1947] = 1943, [1955] = 1952, -- Lune-d'argent, L'Exodar, Shattrath
}
DWE.FLIGHT_CITY_ZONE = CITY_ZONE
-- Positions des destinations sur la carte du continent (celles de TaxiNodePosition sont celles
-- du dessin de la carte de vol, decalees : Lakeshire tombait dans une autre zone, 14/12).
local function ContinentSpots(cont)
    local spots = {}
    local tm = rawget(_G, "C_TaxiMap")
    if not (cont and tm and tm.GetAllTaxiNodes) then return spots end
    local ok, nodes = pcall(tm.GetAllTaxiNodes, cont)
    if not (ok and type(nodes) == "table") then return spots end
    for _, n in ipairs(nodes) do
        local pos = n.position
        local x, y
        if type(pos) == "table" then
            if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end
        end
        if n.slotIndex and x and y then spots[n.slotIndex] = { x = x, y = y } end
    end
    return spots
end
-- La zone (pas une sous-zone, pas une ville a part) de la carte `id`.
local ZONE = 3 -- (Enum.UIMapType.Zone)
local function ZoneOf(cm, id)
    for _ = 1, 6 do
        local okI, info = pcall(cm.GetMapInfo, id)
        if not (okI and type(info) == "table") then return nil end
        local city = CITY_ZONE[info.mapID or id]
        if city then
            local okZ, zi = pcall(cm.GetMapInfo, city)
            return okZ and type(zi) == "table" and zi.name or nil
        end
        if info.mapType == ZONE then return info.name end
        if (info.mapType or 0) < ZONE then return nil end -- (continent, monde : trop haut)
        id = info.parentMapID
        if not id then return nil end
    end
end
-- Region d'une destination : sa zone sur la carte du continent ; la fin de son nom (« Lakeshire,
-- Redridge ») fait foi si elle ne colle pas avec la zone trouvee ; sinon « Ailleurs ».
local function RegionOf(slot, name, spots, cont)
    local tail = type(name) == "string" and name:match(",%s*(.-)%s*$")
    if tail == "" then tail = nil end
    local zone
    local cm = rawget(_G, "C_Map")
    local sp = spots and spots[slot]
    if sp and cont and cm and cm.GetMapInfoAtPosition and cm.GetMapInfo then
        local okI, info = pcall(cm.GetMapInfoAtPosition, cont, sp.x, sp.y)
        if okI and type(info) == "table" and info.mapID and info.mapID ~= cont then zone = ZoneOf(cm, info.mapID) end
    end
    if zone and tail and not zone:lower():find(tail:lower(), 1, true) then
        if DWE.FLog then DWE.FLog("vol : zone " .. zone .. " ne colle pas avec " .. tostring(name) .. ", gardee : " .. tail) end
        zone = nil
    end
    return zone or tail or (L().FT_ELSEWHERE or "Elsewhere")
end

-- Destinations atteignables, avec region, distance et prix ; regions triees par la destination la
-- plus proche, destinations par distance.
function DWE.FlightTalkData()
    local dests, byRegion, regions = {}, {}, {}
    local cont = DWE.FlightContinentMap and DWE.FlightContinentMap()
    local spots = ContinentSpots(cont)
    local n = (NumTaxiNodes and NumTaxiNodes()) or 0
    for i = 1, n do
        local okT, t = pcall(TaxiNodeGetType, i)
        if okT and t == "REACHABLE" then
            local okN, name = pcall(TaxiNodeName, i)
            name = okN and type(name) == "string" and name or "?"
            local okC, cost = pcall(TaxiNodeCost, i)
            local yd = DWE.FlightRouteYd and select(1, DWE.FlightRouteYd(i)) or nil
            local d = { slot = i, name = name, short = name:match("^[^,]+") or name, cost = okC and tonumber(cost) or 0,
                yd = yd, region = RegionOf(i, name, spots, cont) }
            dests[#dests + 1] = d
        end
    end
    local function Near(a, b)
        if a.yd and b.yd and a.yd ~= b.yd then return a.yd < b.yd end
        if (a.yd ~= nil) ~= (b.yd ~= nil) then return a.yd ~= nil end
        return a.name < b.name
    end
    table.sort(dests, Near)
    for _, d in ipairs(dests) do
        local r = byRegion[d.region]
        if not r then
            r = { name = d.region, dests = {} }
            byRegion[d.region] = r
            regions[#regions + 1] = r -- (dans l'ordre de la plus proche destination)
        end
        r.dests[#r.dests + 1] = d
    end
    return dests, regions
end

local function Money(cost)
    if DWE.FlightMoney then return DWE.FlightMoney(cost) end
    return tostring(cost)
end
-- Prix en toutes lettres pour la bulle (les icones ne s'ecrivent pas lettre a lettre).
local function MoneyWords(cost)
    local f = rawget(_G, "GetCoinText")
    if f then
        local ok, s = pcall(f, cost, " ")
        if ok and type(s) == "string" and s ~= "" then return s end
    end
    local g, s, c = math.floor(cost / 10000), math.floor(cost / 100) % 100, cost % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. " " .. (rawget(_G, "GOLD") or "Gold") end
    if s > 0 then parts[#parts + 1] = s .. " " .. (rawget(_G, "SILVER") or "Silver") end
    if c > 0 or #parts == 0 then parts[#parts + 1] = c .. " " .. (rawget(_G, "COPPER") or "Copper") end
    return table.concat(parts, " ")
end

-- La replique du maitre de vol, selon l'etape.
function DWE.FlightTalkLine()
    local st = DWE.flightTalk
    if not st then return "" end
    return st.line or ""
end

local function Rebuild()
    if DWE.FlightTalkRebuild then DWE.FlightTalkRebuild() end
end

-- Choix de la roue (appele par Storytale a l'ouverture et a chaque etape).
function DWE.BuildFlightOptions(AddOption)
    local st = DWE.flightTalk
    if not st then return end
    if st.leaving then return end -- (depart en cours : plus de choix, la bulle parle)
    local dests, regions = DWE.FlightTalkData()
    local money = (GetMoney and GetMoney()) or math.huge
    local function AddDest(d, withRegion)
        local label = (withRegion and d.region ~= d.short) and (d.short .. " (" .. d.region .. ")") or d.short
        if (d.cost or 0) > 0 then label = label .. "   " .. Money(d.cost) end
        AddOption({
            icon = ICON_FLY, rawLabel = label, disabled = (d.cost or 0) > money, flightSlot = d.slot,
            action = function() DWE.FlightTalkGo(d) end,
        })
    end
    if st.region then
        local r
        for _, x in ipairs(regions) do if x.name == st.region then r = x end end
        for _, d in ipairs(r and r.dests or {}) do AddDest(d, false) end
        AddOption({ icon = ICON_BACK, rawLabel = rawget(_G, "BACK") or "Back", flightBack = true, action = function()
            st.region = nil
            st.line = st.greet
            Rebuild()
        end })
    elseif #dests <= DIRECT_MAX or #regions <= 1 then
        for _, d in ipairs(dests) do AddDest(d, #regions > 1) end
    else
        for _, r in ipairs(regions) do
            if #r.dests == 1 then
                AddDest(r.dests[1], true)
            else
                local name = r.name
                AddOption({ icon = ICON_REGION, rawLabel = name .. "  (" .. #r.dests .. ")", flightRegion = name, action = function()
                    st.region = name
                    st.line = string.format(L().FT_REGION or "%s, then. Where exactly?", name)
                    Rebuild()
                end })
            end
        end
    end
    AddOption({ icon = ICON_MAP, rawLabel = L().FT_MAP or "Show me the map", flightMap = true, action = function()
        DWE.FlightTalkShowMap()
    end })
end

-- Depart : le maitre de vol le dit, puis on s'envole (le temps de lire la replique).
DWE.FLIGHT_TALK_GO_DELAY = 1.8
function DWE.FlightTalkGo(d)
    local st = DWE.flightTalk
    if not (st and d and d.slot) then return end
    st.leaving = d.slot
    local price = (d.cost or 0) > 0 and MoneyWords(d.cost) or nil
    st.line = price and string.format(L().FT_GO or "To %s it is. That'll be %s. Hold on tight!", d.short, price)
        or string.format(L().FT_GO_FREE or "To %s it is. Hold on tight!", d.short)
    Rebuild()
    local function Fly()
        local now = DWE.flightTalk
        if not (now and now.leaving == d.slot) then return end
        if TakeTaxiNode then pcall(TakeTaxiNode, d.slot) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(DWE.FLIGHT_TALK_GO_DELAY, Fly) else Fly() end
end

-- « Montrez-moi la carte » : la roue s'en va, la carte (et la liste de Storytale si activee) revient.
function DWE.FlightTalkShowMap()
    local st = DWE.flightTalk
    if not st then return end
    st.map = true
    if DWE.DisableKeys then DWE.DisableKeys() end
    if DWE.RefreshHiddenFrames then pcall(DWE.RefreshHiddenFrames) end
    if DWE.FlightKeysOpen then pcall(DWE.FlightKeysOpen) end
end

-- La carte qui s'ouvre sera-t-elle prise en conversation ? (la liste de Storytale ne s'ouvre pas
-- alors ; l'ordre des deux evenements n'est pas garanti)
function DWE.FlightTalkWanted()
    local st = DWE.flightTalk
    if st and st.map then return false end
    if not DWE.FlightTalkEnabled() or (InCombatLockdown and InCombatLockdown()) then return false end
    return #(DWE.FlightTalkData()) > 0
end
-- Ouverture de la carte de vol : vrai si Storytale la prend en conversation.
function DWE.FlightTalkStart()
    DWE.flightTalk = nil
    if not DWE.FlightTalkEnabled() or (InCombatLockdown and InCombatLockdown()) then return false end
    local dests = DWE.FlightTalkData()
    if #dests == 0 then return false end -- (aucune destination connue : la carte du jeu)
    local seed = math.floor((GetTime and GetTime() or 0) * 10)
    local greet = Pick(L().FT_GREET, seed) or "Where are you headed, friend?"
    DWE.flightTalk = { line = greet, greet = greet }
    return true
end
-- Fermeture de la carte de vol : vrai si la conversation etait la notre.
function DWE.FlightTalkEnd()
    local st = DWE.flightTalk
    DWE.flightTalk = nil
    return st ~= nil and not st.map
end

--------------------------------------------------------------------------------
-- Le carnet de route (essai 1, 14/12) : une page de parchemin a cote de la roue, le continent
-- dessine comme une vieille carte (la carte du jeu, en sepia), les destinations a l'encre, le
-- trajet du choix en cours trace a la plume, et sous la carte : nom, region, distance, prix.
--------------------------------------------------------------------------------
local ADDON = "Interface\\AddOns\\Storytale\\"
local INK = { 0.24, 0.14, 0.07 }
local CW, CH = 320, 395         -- carnet
local MW, MH = 280, 280         -- carte dessinee (carree, comme celle de la carte de vol)
local carnet = CreateFrame("Frame", "DWE_FlightCarnet", UIParent)
carnet:Hide()
carnet:SetSize(CW, CH)
carnet:SetFrameStrata("MEDIUM")
carnet.bg = carnet:CreateTexture(nil, "BACKGROUND")
carnet.bg:SetAllPoints()
carnet.bg:SetTexture(ADDON .. "Parchment.png")
carnet.map = CreateFrame("Frame", nil, carnet)
carnet.map:SetSize(MW, MH)
carnet.map:SetPoint("TOP", carnet, "TOP", 0, -20)
if carnet.map.SetClipsChildren then carnet.map:SetClipsChildren(true) end
carnet.tiles, carnet.dots, carnet.lines = {}, {}, {}
local function Font(fs, size, file)
    fs:SetFont(file or "Fonts\\FRIZQT__.TTF", size, "")
    fs:SetTextColor(INK[1], INK[2], INK[3])
    fs:SetShadowOffset(0, 0)
end
carnet.title = carnet:CreateFontString(nil, "OVERLAY")
Font(carnet.title, 20, "Fonts\\MORPHEUS.TTF")
carnet.title:SetPoint("TOP", carnet.map, "BOTTOM", 0, -10)
carnet.sub = carnet:CreateFontString(nil, "OVERLAY")
Font(carnet.sub, 12)
carnet.sub:SetPoint("TOP", carnet.title, "BOTTOM", 0, -4)
carnet.info = carnet:CreateFontString(nil, "OVERLAY")
Font(carnet.info, 12)
carnet.info:SetPoint("TOP", carnet.sub, "BOTTOM", 0, -6)
DWE.flightCarnet = carnet

-- Le dessin de la carte de vol du jeu (SetTaxiMap : le meme que sa fenetre, donc les points et
-- les trajets tombent juste), teinte vieille carte.
-- Cartes dessinees de Storytale, a la place du dessin du jeu (meme cadrage que la carte de vol,
-- donc meme repere pour les points) : identifiant du fichier de la carte du jeu -> image.
DWE.FLIGHT_ART = {
    [8033753] = "FlightMapEK.png", -- Royaumes de l'Est (Forever)
}
local function DrawMap()
    local t = carnet.art
    if not t then
        t = carnet.map:CreateTexture(nil, "ARTWORK")
        t:SetAllPoints(carnet.map)
        carnet.art = t
    end
    local set = rawget(_G, "SetTaxiMap")
    if not set then t:Hide() return false end
    t:SetTexCoord(0, 1, 0, 1)
    local ok = pcall(set, t)
    if not ok then t:Hide() return false end
    local okF, fid = pcall(function() return t.GetTextureFileID and t:GetTextureFileID() or t:GetTexture() end)
    local art = okF and DWE.FLIGHT_ART[tonumber(fid) or -1]
    if art then
        t:SetTexture(ADDON .. art)
        t:SetTexCoord(0, 1, 0, 1)
        if t.SetDesaturated then t:SetDesaturated(false) end
        t:SetVertexColor(1, 1, 1)
        t:SetAlpha(1)
    else
        if t.SetDesaturated then t:SetDesaturated(true) end
        t:SetVertexColor(1.0, 0.86, 0.62)
        t:SetAlpha(0.6)
    end
    t:Show()
    return true
end

local function MapXY(x, y) return x * MW, -y * MH end
local function Dot(i, x, y, size, r, g, b, a)
    local d = carnet.dots[i] or carnet.map:CreateTexture(nil, "OVERLAY")
    carnet.dots[i] = d
    d:SetTexture("Interface\\COMMON\\Indicator-Gray")
    d:SetSize(size, size)
    d:SetVertexColor(r, g, b, a or 1)
    local px, py = MapXY(x, y)
    d:ClearAllPoints()
    d:SetPoint("CENTER", carnet.map, "TOPLEFT", px, py)
    d:Show()
    return d
end
local function Line(i)
    if not carnet.map.CreateLine then return nil end
    local l = carnet.lines[i] or carnet.map:CreateLine(nil, "OVERLAY")
    carnet.lines[i] = l
    l:SetColorTexture(INK[1], INK[2], INK[3], 0.9)
    l:SetThickness(2.5)
    return l
end

-- Le trajet de `slot` (etapes) en coordonnees de la carte ; nil si inconnu.
local function Legs(slot)
    if not (slot and GetNumRoutes and TaxiGetSrcX) then return nil end
    local okR, n = pcall(GetNumRoutes, slot)
    if not (okR and type(n) == "number" and n > 0 and n < 50) then return nil end
    local legs = {}
    for j = 1, n do
        local ax, ay, bx, by = TaxiGetSrcX(slot, j), TaxiGetSrcY(slot, j), TaxiGetDestX(slot, j), TaxiGetDestY(slot, j)
        if not (ax and ay and bx and by) then return nil end
        legs[#legs + 1] = { ax, ay, bx, by }
    end
    return legs
end

-- Trace la plume : chaque etape a son tour, en DWE.FLIGHT_INK_TIME secondes en tout.
DWE.FLIGHT_INK_TIME = 0.7
local ink = { legs = nil, t = 0 }
local function InkStep(el)
    local legs = ink.legs
    if not legs then return end
    ink.t = ink.t + (el or 0)
    local per = DWE.FLIGHT_INK_TIME / #legs
    for j, lg in ipairs(legs) do
        local l = Line(j)
        if l then
            local f = math.max(0, math.min(1, (ink.t - (j - 1) * per) / per))
            if f <= 0 then
                l:Hide()
            else
                local ax, ay = MapXY(lg[1], lg[2])
                local bx, by = MapXY(lg[3], lg[4])
                l:SetStartPoint("TOPLEFT", carnet.map, ax, ay)
                l:SetEndPoint("TOPLEFT", carnet.map, ax + (bx - ax) * f, ay + (by - ay) * f)
                l:Show()
            end
        end
    end
    for j = #legs + 1, #carnet.lines do carnet.lines[j]:Hide() end
    if ink.t >= DWE.FLIGHT_INK_TIME then ink.done = true end
end
carnet:SetScript("OnUpdate", function(_, el) if ink.legs and not ink.done then InkStep(el) end end)

-- Le carnet pour le choix en cours de la roue : une destination (son trajet), une region (ses
-- destinations), sinon toutes les destinations.
function DWE.FlightCarnetUpdate()
    local st = DWE.flightTalk
    local box = DWE.choiceBox
    if not (st and not st.map and box and box:IsShown()) then carnet:Hide() return end
    carnet:ClearAllPoints()
    carnet:SetPoint("RIGHT", box, "LEFT", -24, 0)
    carnet:Show()
    DrawMap()
    local dests, regions = DWE.FlightTalkData()
    local opt = DWE.currentOptions and DWE.currentOptions[DWE.selectedIndex]
    local slot = opt and (opt.flightSlot or (st.leaving and st.leaving))
    local region = opt and opt.flightRegion or st.region
    -- points : les destinations (celles de la region en avant), ici, et la destination choisie
    for _, d in ipairs(carnet.dots) do d:Hide() end
    local n = 0
    for _, d in ipairs(dests) do
        local okP, x, y = pcall(TaxiNodePosition, d.slot)
        if okP and x and y then
            n = n + 1
            local hot = d.slot == slot
            local inRegion = region and d.region == region
            Dot(n, x, y, hot and 14 or (inRegion and 10 or 7), INK[1], INK[2], INK[3], (hot or inRegion) and 1 or 0.55)
        end
    end
    local here
    for i = 1, ((NumTaxiNodes and NumTaxiNodes()) or 0) do
        local okT, t = pcall(TaxiNodeGetType, i)
        if okT and t == "CURRENT" then here = i end
    end
    if here then
        local okP, x, y = pcall(TaxiNodePosition, here)
        if okP and x and y then n = n + 1; Dot(n, x, y, 14, 0.55, 0.08, 0.05, 1) end
    end
    -- trajet a la plume (redessine seulement si la destination change)
    if slot ~= ink.slot then
        ink.slot = slot
        ink.legs = slot and Legs(slot) or nil
        ink.t, ink.done = 0, false
        for _, l in ipairs(carnet.lines) do l:Hide() end
        if ink.legs then InkStep(0) end
    end
    -- texte
    local d
    for _, x in ipairs(dests) do if x.slot == slot then d = x end end
    if d then
        carnet.title:SetText(d.short)
        carnet.sub:SetText(d.region)
        local parts = {}
        if d.yd and DWE.FlightDistText then parts[#parts + 1] = DWE.FlightDistText(d.yd) end
        local legs = ink.legs and #ink.legs or 0
        if legs > 1 then parts[#parts + 1] = string.format(L().FT_STOPS or "%d stops", legs - 1) end
        if (d.cost or 0) > 0 then parts[#parts + 1] = Money(d.cost) end
        carnet.info:SetText(table.concat(parts, "   ·   "))
    elseif region then
        local count = 0
        for _, r in ipairs(regions) do if r.name == region then count = #r.dests end end
        carnet.title:SetText(region)
        carnet.sub:SetText(string.format(L().FT_DESTS or "%d destinations", count))
        carnet.info:SetText("")
    else
        carnet.title:SetText(L().FT_CARNET or "Flight routes")
        carnet.sub:SetText(string.format(L().FT_DESTS or "%d destinations", #dests))
        carnet.info:SetText("")
    end
end
if hooksecurefunc then
    hooksecurefunc(DWE, "UpdateVisuals", function() pcall(DWE.FlightCarnetUpdate) end)
end
if DWE.choiceBox then DWE.choiceBox:HookScript("OnHide", function() carnet:Hide() end) end
