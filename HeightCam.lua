-- Camera de conversation : PNJ plus haut ou plus bas que le joueur.
-- Le jeu ne donne aux addons ni l'altitude du joueur (toujours 0) ni la position des PNJ. L'addon
-- Storytale Data donne l'altitude des PNJ qui parlent et des points au sol connus (trajets de
-- patrouille, creatures qui se deplacent) ; le sol mesure vient de Storytale Heights. Le sol du
-- joueur est estime d'apres sa position (lue, elle) ; l'ecart avec le PNJ fait reculer la camera.
-- Sans ces deux addons, rien ne change.
local DWE = DWE
if not DWE then return end

DWE.heightMode = DWE.heightMode or "zoom" -- "zoom" (recul), "fov" (champ de vision), "off"
DWE.heightDebug = DWE.heightDebug == true -- (/storytale hauteur : le calcul est ecrit dans la discussion)
local MIN_DIFF, MAX_DIFF = 1.0, 6.0 -- en dessous : rien ; au-dessus : sans doute un autre etage
local ZOOM_PER_M, ZOOM_MAX = 1.5, 6
local FOV_PER_M, FOV_MAX = 8, 90

local parsed = {} -- [map][cle] = { x, y, z, x, y, z, ... }
local function Cell(map, key)
    local hd = StorytaleHeightsData
    if not (hd and hd.g[map]) then return nil end
    parsed[map] = parsed[map] or {}
    local c = parsed[map][key]
    if c == nil then
        c = {}
        local s = hd.g[map][key]
        if s then
            for x, y, z in s:gmatch("(-?%d+) (-?%d+) (-?%d+)") do
                c[#c + 1] = tonumber(x); c[#c + 1] = tonumber(y); c[#c + 1] = tonumber(z) / 5
            end
        end
        parsed[map][key] = c
    end
    return c
end
-- Niveaux du sol a une position (geometrie du jeu, addon Storytale Heights) : liste d'altitudes.
local geoCache = {}
-- Bloc de g.block x g.block cases : cases separees par ",", niveaux codes en ecart avec le
-- precedent (un caractere de l'alphabet g.a), ou "~" + deux caracteres pour une valeur entiere.
local function GeoBlock(map, key)
    local g = StorytaleHeightsGeo and StorytaleHeightsGeo[map]
    local s = g and g.b[key]
    if not s then return nil end
    geoCache[map] = geoCache[map] or {}
    local c = geoCache[map][key]
    if c then return c end
    if not g.idx then
        g.idx = {}
        for k = 1, #g.a do g.idx[g.a:byte(k)] = k - 1 end
    end
    local N = #g.a
    local H = math.floor(N / 2)
    c = {}
    local i, prev, pos = 1, nil, 1
    local len = #s
    while pos <= len + 1 do
        local t
        local first
        while pos <= len do
            local b = s:byte(pos)
            if b == 44 then break end -- ","
            local v
            if b == 126 then -- "~"
                v = g.idx[s:byte(pos + 1)] * N + g.idx[s:byte(pos + 2)] - math.floor(N * N / 2) + (g.o or 0)
                pos = pos + 3
            else
                v = prev + g.idx[b] - H
                pos = pos + 1
            end
            prev = v
            t = t or {}
            t[#t + 1] = v * g.q
            first = first or v
        end
        if t then c[i] = t; prev = first end
        i = i + 1
        pos = pos + 1
    end
    geoCache[map][key] = c
    return c
end
function DWE.GeoLevels(map, x, y)
    local g = StorytaleHeightsGeo and StorytaleHeightsGeo[map]
    if not g then return nil end
    local function At(cx, cy)
        local bx, by = math.floor(cx / g.block), math.floor(cy / g.block)
        local blk = GeoBlock(map, (bx + 5000) * 10000 + (by + 5000))
        return blk and blk[(cx - bx * g.block) * g.block + (cy - by * g.block) + 1]
    end
    local cx, cy = math.floor(x / g.cell), math.floor(y / g.cell)
    local l = At(cx, cy)
    if l then return l end
    -- (case vide, au bord d'un mur : les cases voisines)
    local all = {}
    for dx = -1, 1 do for dy = -1, 1 do
        local n = At(cx + dx, cy + dy)
        if n then for _, z in ipairs(n) do all[#all + 1] = z end end
    end end
    return #all > 0 and all or nil
end
local function NpcId(unit)
    local okG, g = pcall(UnitGUID, unit or "npc")
    if not okG or type(g) ~= "string" then return nil end
    local sec = rawget(_G, "issecretvalue")
    if sec and sec(g) then return nil end
    local kind, _, _, _, _, id = strsplit("-", g)
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return tonumber(id)
end
-- Ecart d'altitude PNJ - sol du joueur (metres du jeu), ou nil si inconnu ; et une raison.
function DWE.NPCHeightDiff()
    local hd = StorytaleHeightsData
    if not hd then return nil, "pas de table" end
    local id = NpcId()
    if not id then return nil, "pas un PNJ" end
    local ok, px, py, _, map = pcall(UnitPosition, "player")
    if not (ok and type(px) == "number" and map) then return nil, "position illisible" end
    local s = hd.n[id]
    if not s then return nil, "PNJ " .. id .. " absent de la table" end
    local nz, nd, nx, ny
    for m, x, y, z in s:gmatch("(%d+) (-?%d+) (-?%d+) (-?%d+)") do
        if tonumber(m) == map then
            local d = math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
            if not nd or d < nd then nd, nz, nx, ny = d, tonumber(z) / 5, tonumber(x), tonumber(y) end
        end
    end
    if not nz or nd > 12 then return nil, "PNJ " .. id .. " loin de sa place connue" end
    -- Sol releve dans la geometrie du jeu (si la zone est couverte) : niveaux de la case du joueur ;
    -- on garde celui le plus proche du PNJ (en cas de doute, la camera ne bouge pas).
    local lv = DWE.GeoLevels and DWE.GeoLevels(map, px, py)
    if lv and #lv > 0 then
        local best
        for _, z in ipairs(lv) do
            if not best or math.abs(z - nz) < math.abs(best - nz) then best = z end
        end
        local diff = nz - best
        if math.abs(diff) > MAX_DIFF then return nil, string.format("geo : ecart %.1f, sans doute un autre etage", diff) end
        return diff, string.format("geo : PNJ %.1f, sol %.1f (%d niveau%s)", nz, best, #lv, #lv > 1 and "x" or "")
    end
    local size = hd.cell
    local cx, cy = math.floor(px / size), math.floor(py / size)
    local near = {}
    for dx = -1, 1 do
        for dy = -1, 1 do
            local c = Cell(map, (cx + dx + 2000) * 4000 + (cy + dy + 2000))
            if c then
                for i = 1, #c, 3 do
                    local d = math.sqrt((c[i] - px) ^ 2 + (c[i + 1] - py) ^ 2)
                    -- (le PNJ lui-meme n'est pas un point au sol)
                    local self = math.abs(c[i] - nx) <= 1 and math.abs(c[i + 1] - ny) <= 1 and math.abs(c[i + 2] - nz) <= 0.3
                    if d <= 15 and not self then near[#near + 1] = { d, c[i + 2] } end
                end
            end
        end
    end
    table.sort(near, function(a, b) return a[1] < b[1] end)
    for _, p in ipairs(near) do
        -- un point au niveau du PNJ tout pres : le joueur est sans doute a ce niveau aussi
        if p[1] <= 8 and math.abs(p[2] - nz) <= 0.8 then return 0, "meme niveau" end
    end
    local zs = {}
    for i = 1, math.min(9, #near) do zs[#zs + 1] = near[i][2] end
    if #zs < 3 then return nil, "trop peu de points au sol (" .. #zs .. ")" end
    table.sort(zs)
    local ground = zs[math.floor((#zs + 1) / 2)]
    local diff = nz - ground
    if math.abs(diff) > MAX_DIFF then return nil, string.format("ecart %.1f : sans doute un autre etage", diff) end
    return diff, string.format("PNJ %.1f, sol %.1f (%d points)", nz, ground, #zs)
end
-- Compensation : { zoom = recul en plus } ou { fov = champ de vision en plus }, ou nil.
function DWE.HeightCompensation()
    if DWE.heightMode == "off" then return nil end
    local ok, diff, why = pcall(DWE.NPCHeightDiff)
    if not ok then diff, why = nil, tostring(diff) end
    local a = diff and math.abs(diff) or 0
    local r
    if diff and a >= MIN_DIFF then
        if DWE.heightMode == "fov" then r = { fov = math.min(FOV_MAX, FOV_PER_M * a) }
        else r = { zoom = math.min(ZOOM_MAX, ZOOM_PER_M * a) } end
    end
    if DWE.heightDebug and print then
        print(string.format("|cff33ff99Storytale|r hauteur : %s%s -> %s", diff and string.format("%+.1f m, ", diff) or "",
            why or "", r and (r.zoom and string.format("recul +%.1f", r.zoom) or string.format("champ +%d", r.fov)) or "rien"))
    end
    return r
end

-- Direction de la camera, reconstituee (le jeu ne la donne pas). Observations de Nearyn (05/12,
-- a la manette) : le stick droit tourne la camera seule ; en avancant au stick gauche, c'est le
-- PERSONNAGE qui se tourne vers la camera (elle ne se replace jamais derriere lui) ; la souris
-- (clic droit) et le clavier tournent le personnage et la camera ensemble. Donc :
--  - en avancant : direction de la camera = celle du personnage, moins l'angle du stick gauche ;
--  - stick droit : la camera tourne de 180 deg/s x reglage "vitesse de la camera" x le stick
--    (mesure : un tour a la main ~400 deg en 14 s, reglage 1,3 -> 234 deg/s) ;
--  - le personnage tourne sans stick gauche (souris, clavier) : la camera tourne avec lui ;
--  - stick gauche sans avancer : le personnage tourne sous la camera, qui ne bouge pas.
-- Limite : la camera tournee seule a la souris (clic gauche) ne se voit pas ; recalee en avancant.
DWE.CAM_YAW_BASE = 180
local cam = { yaw = nil, lastFace = nil, src = "?" }
local function PadSticks()
    local gp = rawget(_G, "C_GamePad")
    if not (gp and gp.GetActiveDeviceID and gp.GetDeviceMappedState) then return nil end
    local okD, dev = pcall(gp.GetActiveDeviceID)
    if not okD or not dev then return nil end
    local okS, st = pcall(gp.GetDeviceMappedState, dev)
    if not okS or type(st) ~= "table" or type(st.sticks) ~= "table" then return nil end
    return st.sticks[1], st.sticks[2]
end
local function Wrap(a)
    while a > math.pi do a = a - 2 * math.pi end
    while a < -math.pi do a = a + 2 * math.pi end
    return a
end
function DWE.CamYawTick(dt)
    local okF, f = pcall(GetPlayerFacing)
    if not (okF and type(f) == "number") then return end
    local ls, rs = PadSticks()
    local lx, ly = ls and ls.x or 0, ls and ls.y or 0
    local rx = rs and rs.x or 0
    local leftOn = (lx * lx + ly * ly) > 0.0025
    local okV, speed = pcall(GetUnitSpeed, "player")
    local moving = okV and type(speed) == "number" and speed > 0
    if not cam.yaw then cam.yaw, cam.src = f, "depart (derriere le personnage)" end
    -- Clic gauche maintenu sur le monde : la camera tourne seule, sans que le jeu dise de combien
    -- (journal du 05/12 : le curseur est fige et GetCursorDelta reste a 0 pendant ce mouvement).
    local okB, lb = pcall(IsMouseButtonDown, "LeftButton")
    local okR, rb = pcall(IsMouseButtonDown, "RightButton")
    -- Clic droit : le jeu tourne aussitot le personnage dans la direction de la camera (journal du
    -- 05/12 : 101 -> 65 au clic droit). Direction de la camera = celle du personnage : recalage.
    -- (tant que le clic droit est tenu, la camera et le personnage tournent ensemble)
    local rightHeld = false
    -- Clic droit maintenu pour tourner (vue a la souris) : pendant ce mouvement le jeu repond
    -- "bouton droit relache" (journal de Nearyn 17/12 : jamais "recalee au clic droit" en
    -- tournant), la camera restait "incertaine" et Storytale ne voyait plus le PNJ passer derriere.
    -- IsMouselooking() le dit ; sans clic gauche, le personnage regarde la ou regarde la camera.
    local okML, ml = pcall(IsMouselooking)
    if okML and ml and not (okB and lb) then
        rb, okR = true, true
    end
    if okR and rb then
        cam.rbT = (cam.rbT or 0) + dt
        if cam.rbT > 0.05 then
            rightHeld = true
            cam.yaw, cam.unsure = f, nil
            cam.src = "recalee au clic droit"
        end
    else
        cam.rbT = nil
    end
    if okB and lb and not (okR and rb) then
        local focus
        local gmf = rawget(_G, "GetMouseFoci")
        if gmf then local okG, t = pcall(gmf) focus = okG and type(t) == "table" and t[1] or nil
        else local gm = rawget(_G, "GetMouseFocus") if gm then local okG, fr = pcall(gm) focus = okG and fr or nil end end
        if focus == nil or focus == WorldFrame then cam.unsure, cam.src = true, "souris (clic gauche) : incertaine" end
        if DWE.followLog and DWE.FLog and not cam.lbLogged then
            cam.lbLogged = true
            DWE.FLog("clic gauche tenu, souris sur " .. tostring(focus and (focus.GetName and focus:GetName() or "sans nom") or "rien"))
        end
    else
        cam.lbLogged = nil
    end
    -- Au clavier, en avancant, la camera revient derriere le personnage, sauf si le reglage du jeu
    -- "suivi de la camera" est sur "jamais" (cameraSmoothStyle = 0, le cas de Nearyn le 05/12).
    local smooth = tonumber(GetCVar and GetCVar("cameraSmoothStyle")) or 0
    if moving and not leftOn and smooth ~= 0 then
        cam.walkT = (cam.walkT or 0) + dt
        if cam.walkT > 0.6 then cam.yaw, cam.src, cam.unsure = f, "recalee en avancant (clavier)", nil end
    else
        cam.walkT = 0
    end
    if moving and leftOn then
        -- Le personnage regarde dans la direction du stick, vue depuis la camera (stick a gauche :
        -- il regarde a gauche de la camera, sens inverse des aiguilles d'une montre).
        cam.yaw, cam.src, cam.unsure = Wrap(f - math.atan2(-lx, ly)), "recalee en avancant", nil
    elseif not leftOn and not rightHeld and not (okR and rb) and cam.lastFace then
        local d = Wrap(f - cam.lastFace)
        if math.abs(d) > 0.0001 then cam.yaw, cam.src = Wrap(cam.yaw + d), "tournee avec le personnage" end
    end
    if math.abs(rx) > 0.01 then
        local sp = tonumber(GetCVar and GetCVar("GamePadCameraYawSpeed")) or 1
        cam.yaw = Wrap(cam.yaw - math.rad(DWE.CAM_YAW_BASE * sp * rx) * dt)
        cam.src = "stick droit"
    end
    cam.lastFace = f
    -- (journal du suivi : d'ou vient la direction de la camera, quand ca change)
    if DWE.followLog and DWE.FLog then
        local key = tostring(cam.src) .. (cam.unsure and " (incertaine)" or "")
        if key ~= cam.loggedSrc then
            cam.loggedSrc = key
            local okFo, foc = pcall(function()
                local gmf = rawget(_G, "GetMouseFoci")
                if gmf then local t = gmf() return t and t[1] end
                local gm = rawget(_G, "GetMouseFocus") return gm and gm()
            end)
            local fn = okFo and foc and (foc.GetName and foc:GetName() or "sans nom") or "rien"
            DWE.FLog("camera : " .. key .. " | souris sur " .. tostring(fn))
        end
    end
end
-- Camera tournee par un addon (Storytale compris) : FlipCameraYaw(+90) tourne d'un quart de tour
-- comme un glisser de la souris vers la gauche au clic gauche (vu en jeu le 05/12), sens inverse
-- des aiguilles d'une montre vu d'en haut, comme GetPlayerFacing.
DWE.FLIP_SIGN = 1
if hooksecurefunc then
    pcall(hooksecurefunc, "FlipCameraYaw", function(deg)
        if cam.yaw and type(deg) == "number" then
            cam.yaw, cam.src = Wrap(cam.yaw + DWE.FLIP_SIGN * math.rad(deg)), "tournee par l'addon"
            cam.flipSum = (cam.flipSum or 0) + deg
        end
    end)
    -- Vue remise a zero puis appliquee : camera derriere le personnage. Vue enregistree : inconnue.
    pcall(hooksecurefunc, "ResetView", function() cam.resetAt = GetTime and GetTime() end)
    pcall(hooksecurefunc, "SetView", function()
        local okF, f = pcall(GetPlayerFacing)
        if cam.resetAt and GetTime and GetTime() - cam.resetAt < 0.05 and okF and type(f) == "number" then
            cam.yaw, cam.src, cam.unsure = f, "vue remise derriere le personnage", nil
        else
            cam.unsure, cam.src = true, "vue enregistree : incertaine"
        end
        cam.resetAt = nil
    end)
end
function DWE.CamYaw() return cam.yaw, cam.src end
function DWE.CamUnsure() return cam.unsure == true end
-- (rotation faite par Storytale au clic gauche, en degres, sens inverse des aiguilles d'une montre)
function DWE.CamAddYaw(deg)
    if cam.yaw and type(deg) == "number" then
        cam.yaw, cam.src = Wrap(cam.yaw + math.rad(deg)), "tournee au clic gauche (Storytale)"
        cam.flipSum = (cam.flipSum or 0) + deg
    end
end
do
    local t = CreateFrame("Frame", "DWE_CamYaw")
    t:SetScript("OnUpdate", function(_, el) pcall(DWE.CamYawTick, el) end)
end

-- "GPS 3D" : ou le PNJ apparait-il a l'ecran ? Le jeu interdit de mesurer la roue accrochee a la
-- plaque du PNJ (05/12). Mais on connait la position du joueur (lue), son orientation, et la place
-- du PNJ (Storytale Heights). La camera du jeu est supposee derriere le personnage (le cas a la
-- manette et en se deplacant) : l'angle entre le regard et le PNJ donne sa place a l'ecran.
-- Renvoie x de -1 (bord gauche) a 1 (bord droit), et une raison, ou nil.
DWE.GPS_FOV = 90 -- champ horizontal suppose (degres) si le reglage du jeu est illisible
-- Place du PNJ par rapport au joueur (metres : vers l'ouest, vers le nord), ou nil et une raison.
local function NpcDelta(unit)
    local hd = StorytaleHeightsData
    local id = NpcId(unit)
    if not id then return nil, "pas un PNJ" end
    local s = hd and hd.n[id]
    local ok, p1, p2, _, map = pcall(UnitPosition, "player")
    if not (ok and type(p1) == "number" and map) then return nil, "position illisible" end
    if not s then
        -- PNJ absent des donnees : sa place relevee en jeu (Storytale Heights, Places_Storytale.lua,
        -- puis les releves pas encore ajoutes, voir DWE.NpcPlaceRecord).
        local pl = rawget(_G, "StorytaleHeightsPlaces")
        local ps = type(pl) == "table" and pl[id]
        if type(ps) == "string" then
            -- (plusieurs places possibles par carte : un PNJ par lieu sous le meme numero, comme les
            -- gardes ou les emissaires ; la plus proche du joueur, a portee de conversation)
            local bd, ba, bb
            for m, a, b in ps:gmatch("(%d+) (%-?[%d%.]+) (%-?[%d%.]+)") do
                a, b = tonumber(a), tonumber(b)
                local d = (a - p1) ^ 2 + (b - p2) ^ 2
                if tonumber(m) == map and d <= 25 * 25 and (not bd or d < bd) then bd, ba, bb = d, a, b end
            end
            if ba then return bb - p2, ba - p1, "places" end
        end
        local e1, e2, how = DWE.NpcPlaceEstimate and DWE.NpcPlaceEstimate(id, map, p1, p2)
        if not e1 then return nil, "PNJ " .. id .. " absent" end
        return e2 - p2, e1 - p1, how == "moyenne" and "releve" or "visee"
    end
    local best, b1, b2, count = nil, nil, nil, 0
    for m, a, b in s:gmatch("(%d+) (-?%d+) (-?%d+) %-?%d+") do
        if tonumber(m) == map then
            count = count + 1
            a, b = tonumber(a), tonumber(b)
            local d = (a - p1) ^ 2 + (b - p2) ^ 2
            if not best or d < best then best, b1, b2 = d, a, b end
        end
    end
    -- Plusieurs PNJ sous ce numero sur la carte (gardes, 05/12 : le GPS prenait un autre garde, a
    -- quelques metres, pour celui de la conversation) : la place connue la plus proche n'est la
    -- sienne que si elle est a portee de conversation. Sous le curseur (n'importe ou a l'ecran),
    -- on ne sait pas lequel c'est : rien.
    local limit = 40
    if count > 1 then
        -- (sauf si c'est le PNJ de la conversation : lui est a portee, on sait lequel c'est)
        local okI, same = pcall(UnitIsUnit, "mouseover", "npc")
        if unit == "mouseover" and not (okI and same) then return nil, "plusieurs PNJ sous ce numero" end
        limit = 8
    end
    if not best or best > limit * limit then
        -- Place connue trop loin (gardes nombreux, PNJ qui se deplacent, vu le 05/12) : sa place
        -- relevee pendant cette conversation (il est forcement tout pres du joueur).
        local e1, e2, how = DWE.NpcPlaceEstimate and DWE.NpcPlaceEstimate(id, map, p1, p2)
        if not e1 then return nil, "PNJ loin de sa place connue" end
        return e2 - p2, e1 - p1, how == "moyenne" and "releve" or "visee"
    end
    -- Sens des axes (corrige le 23/12) : le 1er nombre grandit vers le NORD, le 2e vers l'OUEST ;
    -- l'orientation part du nord, vers l'ouest. Du 05/12 au 23/12 le 1er etait pris pour l'est : tout
    -- le GPS etait tourne d'un quart de tour (video de Nearyn face a Gwennyth, 23/12). Verifie sur
    -- ses releves de PNJ aux places connues : le personnage regarde le PNJ a 12 degres pres en
    -- moyenne avec ces axes, a 97 degres avec les anciens.
    return b2 - p2, b1 - p1, "donnees"
end
-- Largeur du champ : "cameraFov" est le champ VERTICAL ; l'horizontal depend de l'ecran (05/12).
local function TanHalfH()
    local fov = tonumber(GetCVar and GetCVar("cameraFov")) or DWE.GPS_FOV
    fov = math.max(30, math.min(150, fov))
    local aspect = 16 / 9
    local okS, w, h = pcall(GetPhysicalScreenSize)
    if okS and type(w) == "number" and type(h) == "number" and h > 0 then aspect = w / h end
    return math.tan(math.rad(fov) / 2) * aspect, fov, aspect
end
-- Angle du PNJ vu depuis la camera (placee derriere le personnage a la distance du zoom),
-- positif : a droite de la direction de la camera.
local function RelFromCamera(dWest, dNorth, yaw)
    local zoom = tonumber(GetCameraZoom and GetCameraZoom()) or 0
    local w, n = dWest + zoom * math.sin(yaw), dNorth + zoom * math.cos(yaw)
    if w * w + n * n < 0.01 then return nil end
    local ang = math.atan2 and math.atan2(w, n) or math.atan(w, n)
    return Wrap(yaw - ang), ang, math.sqrt(w * w + n * n)
end
-- Clic de souris sur le PNJ : le curseur EST sur lui. Sa place a l'ecran donne la direction exacte
-- de la camera (on resout : quelle direction met le PNJ sous le curseur ?).
function DWE.CamCalibrateFromCursor(unit)
    -- unit = "mouseover" : n'importe quel PNJ connu sous le curseur (survol) ; sinon, le PNJ de
    -- la conversation, s'il est sous le curseur (clic).
    if unit ~= "mouseover" then
        local okM, over = pcall(UnitIsUnit, "mouseover", "npc")
        if not (okM and over) then return false end
    end
    local okV, vis = pcall(IsCursorVisible)
    if okV and vis == false then return false end
    local okC, cx = pcall(GetCursorPosition)
    if not (okC and type(cx) == "number") then return false end
    local sw = GetScreenWidth and GetScreenWidth() * UIParent:GetEffectiveScale()
    if not (sw and sw > 0) then return false end
    local nx = (cx / sw) * 2 - 1
    -- (bords de l'ecran : le PNJ peut deborder, l'estimation serait faussee)
    if math.abs(nx) > 0.95 then return false end
    local dW, dN, src = NpcDelta(unit == "mouseover" and "mouseover" or nil)
    -- (place seulement estimee d'apres celle du joueur : trop vague pour recaler la camera)
    if not dW or src == "releve" or src == "visee" then return false end
    local target = math.atan(nx * TanHalfH())
    local okF, yaw = pcall(GetPlayerFacing)
    yaw = (okF and type(yaw) == "number") and yaw or 0
    for _ = 1, 4 do
        local _, ang = RelFromCamera(dW, dN, yaw)
        if not ang then return false end
        yaw = Wrap(ang + target)
    end
    -- (mesure : de combien le GPS s'etait trompe depuis le dernier recalage, et combien l'addon
    -- avait tourne la camera entre-temps -> l'echelle reelle de FlipCameraYaw)
    if cam.yaw and not cam.unsure and (cam.flipSum or 0) ~= 0 and _G.DWE_GpsSee and _G.DWE_GpsSee:IsShown() and DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff33ff99[Storytale]|r recalage : erreur %.0f deg apres %.0f deg tournes par Storytale",
            math.deg(Wrap(yaw - cam.yaw)), cam.flipSum))
    end
    cam.flipSum = 0
    cam.yaw, cam.src, cam.unsure = yaw, string.format("recalee %s (x=%.2f)", unit == "mouseover" and "au survol d'un PNJ connu" or "au clic", nx), nil
    return true
end
-- Visee sur le PNJ de la conversation : camera sure et curseur sur lui -> la direction exacte du
-- PNJ vue de la camera (une droite). Sa place relevee (un pas devant le joueur) se trompait d'un
-- metre ou deux sur le cote : de pres, la bulle sortait de l'ecran (05/12). Les visees la corrigent.
function DWE.NpcAimRecord()
    if cam.unsure or not cam.yaw then return false end
    local okM, over = pcall(UnitIsUnit, "mouseover", "npc")
    if not (okM and over) then return false end
    local okV, vis = pcall(IsCursorVisible)
    if okV and vis == false then return false end
    local _, _, src = NpcDelta()
    if src == "donnees" or src == "places" then return false end
    local now = GetTime and GetTime() or 0
    if cam.aimT and now - cam.aimT < 0.5 then return false end
    cam.aimT = now
    return pcall(DWE.NpcPlaceRecord, true)
end
-- Survol : chaque PNJ connu des donnees sous le curseur recale la direction de la camera (la base
-- de donnees sert de pointeur : c'est ce qui rattrape une rotation au clic gauche, invisible).
do
    local f = CreateFrame("Frame", "DWE_CamHover")
    pcall(f.RegisterEvent, f, "UPDATE_MOUSEOVER_UNIT")
    -- Pas pendant une conversation : le curseur qui se promene sur le PNJ (ou un voisin) faisait
    -- croire a une autre direction de camera a chaque mouvement, et la roue sautait d'un cote a
    -- l'autre (schtifu, CurseForge 07/12, depuis la 1.19.5). Le recalage au clic reste.
    local function Talking()
        local cb, tb = DWE.choiceBox, DWE.textBox
        return (cb and cb:IsShown()) or (tb and tb:IsShown()) or (DWE.bubble and DWE.bubble:IsShown()) or false
    end
    DWE.CamHoverPaused = Talking
    f:SetScript("OnEvent", function()
        if not Talking() then pcall(DWE.CamCalibrateFromCursor, "mouseover") end
        pcall(DWE.NpcAimRecord) -- (les visees, elles, ne bougent rien a l'ecran)
    end)
    -- (le curseur bouge sur le meme PNJ sans nouvel evenement : on reprend la mesure 5 fois par seconde)
    f:SetScript("OnUpdate", function(self, el)
        self.t = (self.t or 0) + el
        if self.t < 0.2 then return end
        self.t = 0
        local okE, ex = pcall(UnitExists, "mouseover")
        if okE and ex then
            if not Talking() then pcall(DWE.CamCalibrateFromCursor, "mouseover") end
            pcall(DWE.NpcAimRecord)
        end
    end)
end
do
    local f = CreateFrame("Frame", "DWE_CamClick")
    for _, e in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }) do
        pcall(f.RegisterEvent, f, e)
    end
    f:SetScript("OnEvent", function() pcall(DWE.CamCalibrateFromCursor) end)
end
function DWE.NPCScreenX()
    local dWest, dNorth, psrc = NpcDelta()
    if not dWest then return nil, dNorth end
    local yaw, src = DWE.CamYaw()
    if type(yaw) ~= "number" then return nil, "direction de la camera inconnue" end
    local zoom = tonumber(GetCameraZoom and GetCameraZoom()) or 0
    local okPF, pf = pcall(GetPlayerFacing)
    DWE.gpsRaw = string.format("camera %.0f (%s), personnage %.0f, ecart (%.1f ; %.1f), zoom %.1f", math.deg(yaw) % 360,
        tostring(src), okPF and pf and math.deg(pf) % 360 or -1, -dWest, dNorth, zoom)
    if cam.unsure then return nil, "camera tournee a la souris : incertaine jusqu'au prochain recalage" end
    local rel, _, dist = RelFromCamera(dWest, dNorth, yaw)
    -- (distance a la camera : de pres, l'erreur sur la place du PNJ fausse tout, voir AnchorTo)
    DWE.gpsDist = dist
    if not rel then return nil, "PNJ sur la camera" end
    if math.abs(rel) >= math.pi / 2 then return nil, "PNJ derriere la camera" end
    local tanH, fov, aspect = TanHalfH()
    local x = math.tan(rel) / tanH
    -- Erreur possible due a la place du PNJ (donnees au metre pres, PNJ qui bouge sur place, sur
    -- une caisse...) : DWE.GPS_PLACE_ERR metres sur le cote. De loin c'est rien ; de pres c'est
    -- beaucoup (Renato a 3 m, 06/12 : le GPS le voyait a 0,31 au lieu du bord de l'ecran).
    local depth = (dist or 0) * math.cos(rel)
    DWE.gpsDepth = depth
    local perr = depth > 0.5 and (DWE.GPS_PLACE_ERR or 0) / (depth * tanH) or 1
    -- (limitee : de tout pres elle couvrait une grande part de l'ecran, et la roue passait de
    -- l'autre cote sans raison, alors que le PNJ etait bien au centre ; Nearyn 07/12)
    perr = math.min(perr, DWE.GPS_PLACE_ERR_MAX or 0.25)
    return x, string.format("angle %.0f, champ %d, ecran %.2f, place %s, erreur +-%.2f", math.deg(rel), fov, aspect, tostring(psrc), perr), psrc, perr
end

-- Hauteur du PNJ a l'ecran (de -1 en bas a 1 en haut), pour le point au-dessus de sa tete ou
-- se trouverait sa plaque. Altitude du PNJ : Storytale Data et Heights (DWE.NPCHeightDiff).
-- L'inclinaison de la camera, le jeu ne la donne pas : supposee DWE.GPS_PITCH (vers le bas).
-- top : hauteur du haut du PNJ au-dessus de ses pieds (metres).
DWE.GPS_PITCH = 12
DWE.GPS_CAM_PIVOT = 1.8 -- (la camera tourne autour d'un point a cette hauteur au-dessus du joueur)
local hdCache = { t = -10 }
function DWE.NPCScreenY(top)
    local depth = DWE.gpsDepth
    if not depth or depth < 0.5 then return nil end
    local now = GetTime and GetTime() or 0
    if now - hdCache.t > 1 then
        local okH, d = pcall(DWE.NPCHeightDiff)
        hdCache.t, hdCache.d = now, okH and type(d) == "number" and d or 0
    end
    local fov = tonumber(GetCVar and GetCVar("cameraFov")) or DWE.GPS_FOV
    fov = math.max(30, math.min(150, fov))
    local tanV = math.tan(math.rad(fov) / 2)
    local p = math.rad(DWE.GPS_PITCH or 0)
    local zoom = tonumber(GetCameraZoom and GetCameraZoom()) or 0
    local camZ = (DWE.GPS_CAM_PIVOT or 0) + zoom * math.sin(p)
    local e = math.atan(((hdCache.d or 0) + (top or 2.4) - camZ) / depth)
    local a = e + p
    if a >= math.pi / 2 - 0.05 then return 1.5 end
    return math.tan(a) / tanV
end

-- Direction du PNJ par rapport a l'orientation du personnage (radians, sens inverse des
-- aiguilles d'une montre : positif = a sa gauche), ou nil. Pour la camera de conversation.
function DWE.NpcBearing(unit)
    local okD, dW, dN = pcall(NpcDelta, unit or "npc")
    if not (okD and type(dW) == "number" and type(dN) == "number") then return nil end
    local okF, f = pcall(GetPlayerFacing)
    if not (okF and type(f) == "number") then return nil end
    local a = math.atan2 and math.atan2(dW, dN) or math.atan(dW, dN)
    return Wrap(a - f)
end

-- Journal de la camera (/storytale camlog) : pour reconstituer la direction de la camera, que le
-- jeu ne donne pas. Dix fois par seconde, s'il y a du changement : orientation du personnage,
-- vitesse, sticks de la manette ; et chaque barre de nom d'un PNJ connu qui apparait ou disparait,
-- avec sa direction depuis le joueur. Rien n'est enregistre tant que le journal est coupe.
DWE.camLog = DWE.camLog or {}
local camLogOn, camLogT0 = false, 0
local function CamLogAdd(line)
    local t = (GetTime and GetTime() or 0) - camLogT0
    local log = DWE.camLog
    log[#log + 1] = string.format("%.1f %s", t, line)
    if #log > 600 then table.remove(log, 1) end
end
local function Bearing(id)
    local hd = StorytaleHeightsData
    local s = hd and id and hd.n[id]
    if not s then return nil end
    local ok, p1, p2, _, map = pcall(UnitPosition, "player")
    if not (ok and type(p1) == "number") then return nil end
    local best, b1, b2
    for m, a, b in s:gmatch("(%d+) (-?%d+) (-?%d+) %-?%d+") do
        if tonumber(m) == map then
            a, b = tonumber(a), tonumber(b)
            local d = (a - p1) ^ 2 + (b - p2) ^ 2
            if not best or d < best then best, b1, b2 = d, a, b end
        end
    end
    if not best or best > 60 * 60 then return nil end
    local w, n = b2 - p2, b1 - p1
    return math.deg(math.atan2(w, n)) % 360, math.sqrt(best)
end
local function UnitNpcId(unit)
    local ok, g = pcall(UnitGUID, unit)
    if not ok or type(g) ~= "string" then return nil end
    local sec = rawget(_G, "issecretvalue")
    if sec and sec(g) then return nil end
    local kind, _, _, _, _, id = strsplit("-", g)
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return tonumber(id)
end
local function Sticks()
    local gp = rawget(_G, "C_GamePad")
    if not (gp and gp.GetActiveDeviceID and gp.GetDeviceMappedState) then return "" end
    local okD, dev = pcall(gp.GetActiveDeviceID)
    if not okD or not dev then return "" end
    local okS, st = pcall(gp.GetDeviceMappedState, dev)
    if not okS or type(st) ~= "table" or type(st.sticks) ~= "table" then return "" end
    local parts = {}
    for i, s in ipairs(st.sticks) do
        if type(s) == "table" then parts[#parts + 1] = string.format("s%d(%.2f,%.2f)", i, s.x or 0, s.y or 0) end
    end
    return table.concat(parts, " ")
end
do
    local f = CreateFrame("Frame", "DWE_CamLog")
    f:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    f:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
    f:SetScript("OnEvent", function(_, e, unit)
        if not camLogOn then return end
        local id = UnitNpcId(unit)
        local b, d = Bearing(id)
        if not b then return end
        local okF, fa = pcall(GetPlayerFacing)
        CamLogAdd(string.format("%s PNJ %d : direction %.0f, a %.1f m (face %.0f)",
            e == "NAME_PLATE_UNIT_ADDED" and "APPARAIT" or "DISPARAIT", id, b, d, okF and fa and math.deg(fa) or -1))
    end)
    local last
    f:SetScript("OnUpdate", function(self, el)
        if not camLogOn then return end
        -- (deplacement de la souris additionne a chaque image : GetCursorDelta ne donne que la derniere)
        local gcd0 = rawget(_G, "GetCursorDelta")
        if gcd0 then local okD, a = pcall(gcd0) if okD then self.sdx = (self.sdx or 0) + (tonumber(a) or 0) end end
        self.t = (self.t or 0) + el
        if self.t < 0.1 then return end
        self.t = 0
        local okF, fa = pcall(GetPlayerFacing)
        local okV, v = pcall(GetUnitSpeed, "player")
        -- Souris : boutons, deplacement du curseur (GetCursorDelta, si le jeu l'a), camera estimee.
        local okB, lb = pcall(IsMouseButtonDown, "LeftButton")
        local okR, rb = pcall(IsMouseButtonDown, "RightButton")
        local gcd = rawget(_G, "GetCursorDelta")
        local mdx, mdy = 0, 0
        if gcd then local okD, a, b = pcall(gcd) if okD then mdx, mdy = tonumber(a) or 0, tonumber(b) or 0 end end
        local okC, cx, cy = pcall(GetCursorPosition)
        local yaw = DWE.CamYaw and DWE.CamYaw()
        local line = string.format("face %.0f vit %.1f zoom %.1f %s | souris G=%s D=%s delta=%s cumul %.0f curseur %.0f,%.0f | camera %s",
            okF and fa and math.deg(fa) or -1, okV and v or -1, tonumber(GetCameraZoom and GetCameraZoom()) or -1, Sticks(),
            tostring(okB and lb), tostring(okR and rb), gcd and string.format("%.1f,%.1f", mdx, mdy) or "absent", self.sdx,
            okC and cx or -1, okC and cy or -1, yaw and string.format("%.0f", math.deg(yaw) % 360) or "?")
        if line ~= last then last = line; CamLogAdd(line) end
    end)
end
function DWE.CamLogToggle()
    camLogOn = not camLogOn
    if camLogOn then
        wipe(DWE.camLog)
        camLogT0 = GetTime and GetTime() or 0
        local lf = _G["DWE_CamLog"]
        if lf then lf.sdx = 0 end
        CamLogAdd("debut du journal (reglages : cameraYawMoveSpeed=" .. tostring(GetCVar and GetCVar("cameraYawMoveSpeed"))
            .. " mouseSpeed=" .. tostring(GetCVar and GetCVar("mouseSpeed")) .. ")")
    end
    return camLogOn
end

-- Places des PNJ relevees en jeu (05/12). Les PNJ ajoutes par WoW Forever, ou absents des donnees,
-- n'ont pas de place connue : le GPS 3D ne peut rien pour eux. A chaque conversation avec un tel
-- PNJ, Storytale note la place du joueur (forcement tout pres : a portee de conversation), son
-- orientation, et, au clic de souris quand la direction de la camera est sure, la direction du
-- curseur (le PNJ est dessous). Plusieurs releves donnent sa place : croisement des directions du
-- curseur si elles different assez, sinon moyenne des places du joueur un peu devant lui.
-- Rien n'est envoye nulle part : tout reste dans les sauvegardes (DialogueWheelE_NpcPlaces), et
-- /storytale pnj les affiche pour les ajouter aux donnees. Releves de Nearyn : tous droits reserves.
DWE.NPC_PLACE_MAX = 12   -- releves gardes par PNJ et par carte
DWE.NPC_PLACE_AHEAD = 1.5 -- metres devant le joueur, sans direction du curseur
local function Places(create)
    if type(DialogueWheelE_NpcPlaces) ~= "table" then
        if not create then return nil end
        DialogueWheelE_NpcPlaces = {}
    end
    return DialogueWheelE_NpcPlaces
end
function DWE.NpcPlaceRecord(aimOnly)
    local id = NpcId()
    if not id then return end
    local ok, p1, p2, _, map = pcall(UnitPosition, "player")
    if not (ok and type(p1) == "number" and map) then return end
    local hd = StorytaleHeightsData
    if hd and hd.n[id] then
        -- (PNJ deja connu a cet endroit : rien a relever ; connu ailleurs seulement, comme un garde
        -- parmi d'autres, il est releve ; memes regles que NpcDelta)
        local best, count = nil, 0
        for m, a, b in hd.n[id]:gmatch("(%d+) (%-?%d+) (%-?%d+) %-?%d+") do
            if tonumber(m) == map then
                count = count + 1
                local d = (tonumber(a) - p1) ^ 2 + (tonumber(b) - p2) ^ 2
                if not best or d < best then best = d end
            end
        end
        local limit = count > 1 and 8 or 40
        if best and best <= limit * limit then return end
    end
    local okF, f = pcall(GetPlayerFacing)
    if not (okF and type(f) == "number") then return end
    local rec = { x = math.floor(p1 * 10 + 0.5) / 10, y = math.floor(p2 * 10 + 0.5) / 10, f = math.floor(math.deg(f) + 0.5) }
    -- Direction du curseur, vue depuis la camera, quand on a clique sur le PNJ et que la direction
    -- de la camera est sure.
    local okM, over = pcall(UnitIsUnit, "mouseover", "npc")
    local yaw = cam.yaw
    if okM and over and yaw and not cam.unsure then
        local okC, cx = pcall(GetCursorPosition)
        local sw = GetScreenWidth and GetScreenWidth() * UIParent:GetEffectiveScale()
        if okC and type(cx) == "number" and sw and sw > 0 then
            local nx = (cx / sw) * 2 - 1
            local zoom = tonumber(GetCameraZoom and GetCameraZoom()) or 0
            -- camera : derriere le personnage, dans sa direction ; le PNJ est dans la direction yaw - angle
            rec.cx = math.floor((p1 - zoom * math.cos(yaw)) * 10 + 0.5) / 10 -- (1er nombre : vers le nord)
            rec.cy = math.floor((p2 - zoom * math.sin(yaw)) * 10 + 0.5) / 10 -- (2e : vers l'ouest)
            rec.v = 2
            rec.b = math.floor(math.deg(Wrap(yaw - math.atan(nx * TanHalfH()))) * 10 + 0.5) / 10
        end
    end
    if aimOnly and not rec.b then return end
    local t = Places(true)
    local key = id .. ":" .. map
    local e = t[key]
    if type(e) ~= "table" then
        local okN, name = pcall(UnitName, "npc")
        e = { n = (okN and type(name) == "string") and name or nil, r = {} }
        t[key] = e
    end
    table.insert(e.r, rec)
    while #e.r > DWE.NPC_PLACE_MAX do table.remove(e.r, 1) end
end
-- Place estimee (1er nombre, 2e nombre, comme UnitPosition) d'un PNJ releve, ou nil.
function DWE.NpcPlaceEstimate(id, map, near1, near2)
    local t = Places(false)
    local e = t and t[id .. ":" .. map]
    if not (e and e.r and #e.r > 0) then return nil end
    -- Releves d'avant le 23/12 : place de la camera calculee avec les axes tournes d'un quart de
    -- tour (voir NpcDelta) ; remise dans les vrais axes, une seule fois.
    for _, r in ipairs(e.r) do
        if r.cx and r.cy and r.v ~= 2 then
            r.cx, r.cy, r.v = r.x - (r.y - r.cy), r.y - (r.cx - r.x), 2
        end
    end
    -- Pres du joueur seulement (plusieurs PNJ du meme genre, comme les gardes, sont releves sous
    -- le meme numero a des endroits differents).
    if near1 then
        local keep = {}
        for _, r in ipairs(e.r) do
            if (r.x - near1) ^ 2 + (r.y - near2) ^ 2 <= 25 * 25 then keep[#keep + 1] = r end
        end
        if #keep == 0 then return nil end
        e = { n = e.n, r = keep }
    end
    -- Croisement des directions du curseur (moindres carres) : chaque releve est une droite.
    local rays = {}
    for _, r in ipairs(e.r) do if r.b and r.cx then rays[#rays + 1] = r end end
    if #rays >= 2 then
        local a11, a12, a22, b1, b2 = 0, 0, 0, 0, 0
        local minB, maxB
        for _, r in ipairs(rays) do
            local th = math.rad(r.b)
            -- direction dans les axes de UnitPosition (1er : nord, 2e : ouest)
            local ux, uy = math.cos(th), math.sin(th)
            -- projection orthogonale : I - u u^T
            local m11, m12, m22 = 1 - ux * ux, -ux * uy, 1 - uy * uy
            a11, a12, a22 = a11 + m11, a12 + m12, a22 + m22
            b1, b2 = b1 + m11 * r.cx + m12 * r.cy, b2 + m12 * r.cx + m22 * r.cy
            minB = minB and math.min(minB, r.b) or r.b
            maxB = maxB and math.max(maxB, r.b) or r.b
        end
        local det = a11 * a22 - a12 * a12
        if det > 0.05 and (maxB - minB) > 15 then
            return (a22 * b1 - a12 * b2) / det, (a11 * b2 - a12 * b1) / det, "croisement"
        end
    end
    -- Sinon : moyenne des places du joueur, un peu devant lui...
    local sx, sy = 0, 0
    for _, r in ipairs(e.r) do
        local th = math.rad(r.f or 0)
        sx = sx + r.x + DWE.NPC_PLACE_AHEAD * math.cos(th)
        sy = sy + r.y + DWE.NPC_PLACE_AHEAD * math.sin(th)
    end
    sx, sy = sx / #e.r, sy / #e.r
    -- ... ramenee sur la derniere visee (le PNJ est sur cette droite : l'erreur ne porte plus que
    -- sur la distance, pas sur le cote).
    local last = rays[#rays]
    if last then
        local th = math.rad(last.b)
        local ux, uy = math.cos(th), math.sin(th)
        local d = math.max(0.5, (sx - last.cx) * ux + (sy - last.cy) * uy)
        return last.cx + ux * d, last.cy + uy * d, "visee"
    end
    return sx, sy, "moyenne"
end
-- Texte des releves, pour les ajouter aux donnees (/storytale pnj).
function DWE.NpcPlacesText()
    local t = Places(false)
    local out = {}
    if t then
        for key, e in pairs(t) do
            local id, map = key:match("^(%d+):(%d+)$")
            local x, y, how = DWE.NpcPlaceEstimate(tonumber(id), tonumber(map))
            if x then
                out[#out + 1] = string.format("%s %s %.1f %.1f -- %s, %d releve(s), %s", id, map, x, y,
                    tostring(e.n or "?"), #e.r, how)
            end
        end
    end
    table.sort(out)
    return out
end
do
    local f = CreateFrame("Frame", "DWE_NpcPlaces")
    for _, ev in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }) do
        pcall(f.RegisterEvent, f, ev)
    end
    f:SetScript("OnEvent", function() pcall(DWE.NpcPlaceRecord) end)
end

-- Repere visuel du GPS (/storytale gpsvoir) : une ligne verticale la ou le GPS croit voir le PNJ,
-- avec la source de sa place et de la direction de la camera. Sur une capture, l'ecart avec le
-- vrai PNJ se voit d'un coup d'oeil.
do
    local f = CreateFrame("Frame", "DWE_GpsSee", UIParent)
    f:SetFrameStrata("TOOLTIP")
    f:SetSize(4, 300)
    f:Hide()
    local line = f:CreateTexture(nil, "OVERLAY")
    line:SetAllPoints()
    line:SetColorTexture(1, 0.2, 0.9, 0.85)
    local txt = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    txt:SetPoint("BOTTOM", f, "TOP", 0, 4)
    f:SetScript("OnUpdate", function(self, el)
        self.t = (self.t or 0) + el
        if self.t < 0.1 then return end
        self.t = 0
        local ok, x, why, src = pcall(DWE.NPCScreenX)
        local _, csrc = DWE.CamYaw()
        if ok and x then
            local half = UIParent:GetWidth() / 2
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "CENTER", math.max(-half + 2, math.min(half - 2, x * half)), 0)
            line:SetShown(true)
            txt:SetText(string.format("GPS x=%.2f | place %s | camera %s", x, tostring(src), tostring(csrc)))
        else
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            line:SetShown(false)
            txt:SetText("GPS : " .. tostring(why))
        end
    end)
    function DWE.GpsSeeToggle()
        f:SetShown(not f:IsShown())
        return f:IsShown()
    end
end

-- Clic gauche maintenu sur le monde pendant une conversation : c'est Storytale qui tourne la camera
-- (FlipCameraYaw), du meme geste. Le jeu, lui, ne dit pas de combien il la tourne (05/12) : le GPS
-- perdait la camera et la roue sortait de l'ecran. Ici l'angle est connu a chaque image.
-- Le clic droit (tourner le personnage) passe au travers, au jeu.
-- Rotation par MoveViewLeft/Right, comme les touches "tourner la camera" du jeu : la camera reste
-- celle du jeu et suit le personnage ensuite. (FlipCameraYaw, essaye le 05/12, laissait un
-- decalage : apres la conversation la camera ne suivait plus le personnage.) Vitesse connue
-- (cameraYawMoveSpeed x facteur) : l'angle tourne est compte image par image.
DWE.dragCatchOn = false -- (coupe le 06/12 : rotation inversee et angle compte faux)
DWE.MOVEVIEW_LEFT_CCW = true -- (MoveViewLeft : le regard part a gauche)
DWE.DRAG_DEG_PER_PX = 0.35
do
    local catch = CreateFrame("Frame", "DWE_DragCatch", UIParent)
    catch:SetAllPoints(UIParent)
    catch:SetFrameStrata("BACKGROUND")
    catch:SetFrameLevel(0)
    catch:EnableMouse(true)
    catch:Hide()
    local okP = catch.SetPassThroughButtons and pcall(catch.SetPassThroughButtons, catch, "RightButton", "MiddleButton", "Button4", "Button5")
    local okM = catch.SetPropagateMouseMotion and pcall(catch.SetPropagateMouseMotion, catch, true)
    DWE.dragCatchCaps = string.format("clic droit au travers=%s survol au travers=%s", tostring(okP == true), tostring(okM == true))
    local function CVarN(n, d) return tonumber(GetCVar and GetCVar(n)) or d end
    local pitchDir
    local function PitchStop()
        if pitchDir then pcall(_G["MoveView" .. pitchDir .. "Stop"]) pitchDir = nil end
    end
    local yawDir, yawRate
    local function YawStop()
        if yawDir then pcall(_G["MoveView" .. yawDir .. "Stop"]) yawDir, yawRate = nil, nil end
    end
    local function Finish(self)
        self.down = nil
        PitchStop()
        YawStop()
    end
    catch:SetScript("OnMouseDown", function(self, btn)
        if btn ~= "LeftButton" then return end
        local okC, x, y = pcall(GetCursorPosition)
        if not okC then return end
        self.down, self.x, self.y = true, x, y
        DWE.dragCatchUsed = (DWE.dragCatchUsed or 0) + 1
    end)
    catch:SetScript("OnMouseUp", function(self, btn) if btn == "LeftButton" then Finish(self) end end)
    catch:SetScript("OnHide", Finish)
    catch:SetScript("OnUpdate", function(self, dt)
        if not self.down then return end
        local yawSpeed = CVarN("cameraYawMoveSpeed", 180)
        -- Ce que la camera a tourne depuis l'image d'avant, a la vitesse demandee alors.
        if yawDir and yawRate and DWE.CamAddYaw then
            local ccw = (yawDir == "Left") == (DWE.MOVEVIEW_LEFT_CCW ~= false)
            DWE.CamAddYaw((ccw and 1 or -1) * yawRate * yawSpeed * dt)
        end
        local okB, lb = pcall(IsMouseButtonDown, "LeftButton")
        if okB and not lb then Finish(self) return end
        local okC, x, y = pcall(GetCursorPosition)
        if not okC or not x then return end
        local sc = UIParent:GetEffectiveScale() or 1
        local dx, dy = (x - self.x) / sc, (y - self.y) / sc
        self.x, self.y = x, y
        local k = DWE.DRAG_DEG_PER_PX * CVarN("cameraYawMoveSpeed", 180) / 180 * CVarN("mouseSpeed", 1)
        -- Souris vers la gauche -> le regard part a gauche (comme le jeu).
        local want = -dx * k
        if want ~= 0 and dt > 0 and yawSpeed > 0 then
            local left = (want > 0) == (DWE.MOVEVIEW_LEFT_CCW ~= false)
            local dir = left and "Left" or "Right"
            local rate = math.min(8, math.abs(want) / (dt * yawSpeed))
            if yawDir and yawDir ~= dir then YawStop() end
            pcall(_G["MoveView" .. dir .. "Start"], rate)
            yawDir, yawRate = dir, rate
        else
            YawStop()
        end
        -- (inclinaison : le jeu n'a pas d'equivalent exact ; vitesse reglee image par image)
        if GetCVar and GetCVar("mouseInvertPitch") == "1" then dy = -dy end
        local pitchSpeed = CVarN("cameraPitchMoveSpeed", 90)
        if dy ~= 0 and dt > 0 and pitchSpeed > 0 then
            local dir = dy > 0 and "Down" or "Up"
            local rate = math.min(4, math.abs(dy) * k / (dt * pitchSpeed))
            if pitchDir and pitchDir ~= dir then PitchStop() end
            pcall(_G["MoveView" .. dir .. "Start"], rate)
            pitchDir = dir
        else
            PitchStop()
        end
    end)
    local arm = CreateFrame("Frame", "DWE_DragArm")
    arm:SetScript("OnUpdate", function(self, el)
        self.t = (self.t or 0) + el
        if self.t < 0.1 then return end
        self.t = 0
        local want = DWE.dragCatchOn and DWE.gpsOn and okP and DWE.FollowActive and DWE.FollowActive()
        if want then
            if not catch:IsShown() then catch:Show() end
        elseif catch:IsShown() and not catch.down then
            catch:Hide()
        end
    end)
end
