-- Camera de conversation (option decochee par defaut ; demande de Tiradox, 01/12).
-- Mode de reglage plein ecran : l'interface s'efface, le clavier n'agit plus sur le jeu (le
-- personnage ne bouge pas), un panneau explique les commandes :
--   clic maintenu + glisser : tourner la camera ; molette : zoom (la vraie camera du jeu) ;
--   touches gauche / droite (fleches, ou celles de deplacement du joueur) : decaler la camera ;
--   touches haut / bas : l'incliner ;
--   F : la camera se tourne vers le PNJ ; R : decalages a zero ;
--   Entree : enregistrer ; Echap : annuler.
-- A chaque conversation avec un PNJ, la camera glisse jusqu'a cette vue, et revient ou elle
-- etait a la fin.
-- Le jeu ne laisse pas un addon placer la camera directement : il retient des vues (2 a 5) et y
-- revient. La vue de conversation est la 5, celle d'avant la conversation la 4 ; elles sont
-- relatives au personnage (la vue suit sa direction). Les decalages sont des variables de la
-- camera du jeu, mises le temps de la conversation, puis remises comme le joueur les avait.
local DWE = DWE
if not DWE then return end
local L = DWE.L or {}

local VIEW, BACK = 5, 4
DWE.CONV_VIEW, DWE.CONV_BACK = VIEW, BACK

local cam = { on = false, saved = {} }
DWE.convCam = cam

local function CVarNum(name)
    if not GetCVar then return nil end
    local ok, v = pcall(GetCVar, name)
    return ok and tonumber(v) or nil
end
local function Has(name) return CVarNum(name) ~= nil end
-- Valeur du joueur de chaque reglage du jeu que Storytale change, gardee dans la sauvegarde : un
-- /reload au milieu d'un reglage ne la perd plus, et a la deconnexion la configuration du jeu
-- retrouve les valeurs du joueur (sinon le jeu ouvre son avertissement "camera experimentale"
-- a chaque chargement, vu le 01/12).
function DWE.CamRemember(k, v)
    if type(DialogueWheelE_CamOrig) ~= "table" then DialogueWheelE_CamOrig = {} end
    if DialogueWheelE_CamOrig[k] ~= nil then return end
    local cur = CVarNum(k)
    -- (deja a notre valeur : laissee par une version d'avant ; celle du jeu par defaut)
    if cur == v and GetCVarDefault then
        local okD, d = pcall(GetCVarDefault, k)
        if okD and tonumber(d) then cur = tonumber(d) end
    end
    DialogueWheelE_CamOrig[k] = cur
end
-- Tous les reglages experimentaux que Storytale a pu toucher (nettoyage unique des anciennes
-- versions, qui les laissaient dans la configuration).
DWE.CAM_EXPERIMENTAL = { "test_cameraOverShoulder", "test_cameraDynamicPitch", "test_cameraDynamicPitchBaseFovPad",
    "test_cameraDynamicPitchBaseFovPadDownScale", "test_cameraDynamicPitchSmartPivotCutoffDist",
    "test_cameraTargetFocusInteractEnable", "test_cameraTargetFocusInteractStrengthYaw",
    "test_cameraTargetFocusInteractStrengthPitch" }
DWE.CamCVarNum = CVarNum

-- Variables de la camera du jeu voulues pour un reglage { side, focus }.
-- (Les decalages sont ignores par le jeu tant que "Garder le personnage au centre" est active,
-- comme par defaut : coupee le temps de la conversation.)
-- (0 et 1 exacts sont ignores par le jeu : on les evite d'un centieme)
function DWE.CamSafePad(v)
    return math.max(0.01, math.min(0.67, v))
end
local function Wanted(c)
    local w = {}
    local side = tonumber(c.side) or 0
    if side ~= 0 then
        w.test_cameraOverShoulder = side
        w.CameraKeepCharacterCentered = 0
    end
    -- Hauteur du cadre (variable de la camera dynamique du jeu, comme la reglette du debut).
    -- Hauteur du cadre : la "marge" de la camera dynamique du jeu. Le jeu ignore 0 et 1 exacts
    -- (le cadre revient a sa place par defaut, d'ou les sauts du 01/12) ; sa reduction et sa
    -- coupure de pivot sont fixees pour que le cadre ne bouge pas avec le zoom.
    local height = tonumber(c.height)
    if height then
        w.test_cameraDynamicPitchBaseFovPad = DWE.CamSafePad(height)
        w.test_cameraDynamicPitchBaseFovPadDownScale = 0.25
        w.test_cameraDynamicPitchSmartPivotCutoffDist = 39
        w.test_cameraDynamicPitch = 1
        w.CameraKeepCharacterCentered = 0
        w.CameraReduceUnexpectedMovement = 0
    end
    -- Champ de vision (objectif plus serre ou plus large), si le jeu le permet.
    local fov = tonumber(c.fov)
    if fov then w.cameraFov = fov end
    return w
end
-- Camera tournee vers le PNJ (verifie en jeu le 01/12 : marche aussi sur Forever, et se voit en
-- reglage) : le jeu decide de tourner au tout debut de l'interaction, avant que
-- Storytale n'affiche la conversation. Le reglage reste donc actif tant que l'option et la case
-- sont cochees (pas seulement pendant la conversation), et reprend la valeur du joueur sinon.
-- (les options "Garder le personnage au centre" et "Reduire les mouvements de camera" du jeu
-- bloquent cette rotation : coupees le temps que la case est cochee)
local FOCUS = { test_cameraTargetFocusInteractEnable = 1, test_cameraTargetFocusInteractStrengthYaw = 1,
    test_cameraTargetFocusInteractStrengthPitch = 0.75, CameraKeepCharacterCentered = 0, CameraReduceUnexpectedMovement = 0 }
cam.focusSaved = {}
local Quiet -- (plus bas)
function DWE.ConvCamFocusSync(force)
    if not SetCVar then return end
    local want = force
    if want == nil then
        want = DialogueWheelE_ConvCam == true and DialogueWheelE_ConvCamSaved == true and DialogueWheelE_ConvCamFocus == true
    end
    local need
    for k, v in pairs(FOCUS) do
        if (want and Has(k) and CVarNum(k) ~= v) or (not want and cam.focusSaved[k] ~= nil) then need = true end
    end
    if need then Quiet() end
    for k, v in pairs(FOCUS) do
        if want and Has(k) then
            if cam.focusSaved[k] == nil then cam.focusSaved[k] = CVarNum(k); DWE.CamRemember(k, v) end
            if CVarNum(k) ~= v then pcall(SetCVar, k, tostring(v)) end
        elseif not want and cam.focusSaved[k] ~= nil then
            -- (valeur "du joueur" qui est deja la notre : laissee par une version d'avant dans la
            -- configuration du jeu ; on remet alors celle du jeu par defaut)
            local back = cam.focusSaved[k]
            if back == v and GetCVarDefault then
                local okD, d = pcall(GetCVarDefault, k)
                if okD and tonumber(d) then back = tonumber(d) end
            end
            if CVarNum(k) ~= back then pcall(SetCVar, k, tostring(back)) end
            if type(DialogueWheelE_CamOrig) == "table" and cam.saved[k] == nil then DialogueWheelE_CamOrig[k] = nil end
            cam.focusSaved[k] = nil
        end
    end
end
-- Le jeu affiche un avertissement ("fonctions de camera experimentales") a chaque changement :
-- l'evenement est tu, et la fenetre fermee si elle s'ouvre quand meme (sans "Desactiver" : les
-- reglages restent).
local function HidePopup()
    for _, which in ipairs({ "EXPERIMENTAL_CVAR_WARNING", "EXPERIMENTAL_CVAR_CONFIRMATION" }) do
        if StaticPopup_Hide then pcall(StaticPopup_Hide, which) end
    end
    for i = 1, (STATICPOPUP_NUMDIALOGS or 4) do
        local p = _G["StaticPopup" .. i]
        if p and p:IsShown() and type(p.which) == "string" and p.which:find("EXPERIMENTAL") then pcall(p.Hide, p) end
    end
end
function Quiet()
    if UIParent and UIParent.UnregisterEvent then pcall(UIParent.UnregisterEvent, UIParent, "EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED") end
    -- La fenetre s'ouvrait quand meme (puis se refermait : son bruit a chaque chargement, vu le
    -- 01/12) : le temps que nos reglages passent, sa definition est mise de cote, le jeu n'a
    -- alors rien a ouvrir ; elle revient une seconde apres.
    local D = rawget(_G, "StaticPopupDialogs")
    if type(D) == "table" then
        cam.stash = cam.stash or {}
        local any
        for k, v in pairs(D) do
            if type(k) == "string" and k:find("EXPERIMENTAL") then cam.stash[k] = v; D[k] = nil; any = true end
        end
        if any and C_Timer and C_Timer.After then
            C_Timer.After(1, function()
                for k, v in pairs(cam.stash or {}) do if D[k] == nil then D[k] = v end end
                cam.stash = nil
            end)
        end
    end
    if not cam.hooked and hooksecurefunc and StaticPopup_Show then
        cam.hooked = true
        hooksecurefunc("StaticPopup_Show", function(which)
            if type(which) == "string" and which:find("EXPERIMENTAL") and (cam.on or cam.setup or next(cam.saved) or next(cam.focusSaved or {})
                or (DialogueWheelE_ConvCam == true and DialogueWheelE_ConvCamFocus == true)) then
                if C_Timer and C_Timer.After then C_Timer.After(0, HidePopup) else HidePopup() end
            end
        end)
    end
end
-- Met les variables voulues (la valeur du joueur est gardee la premiere fois) ; celles qui ne
-- sont plus voulues reprennent la valeur du joueur.
local function Push(c)
    if not SetCVar then return end
    Quiet()
    local w = Wanted(c)
    -- (la marge avant d'allumer la camera dynamique : sinon le cadre saute)
    local function Set(k, v)
        if Has(k) then
            if cam.saved[k] == nil then cam.saved[k] = CVarNum(k); DWE.CamRemember(k, v) end
            if CVarNum(k) ~= v then pcall(SetCVar, k, tostring(v)) end
        end
    end
    for k, v in pairs(w) do if k ~= "test_cameraDynamicPitch" then Set(k, v) end end
    if w.test_cameraDynamicPitch then Set("test_cameraDynamicPitch", w.test_cameraDynamicPitch) end
    HidePopup()
    for k, old in pairs(cam.saved) do
        if w[k] == nil then
            if CVarNum(k) ~= old then pcall(SetCVar, k, tostring(old)) end
            cam.saved[k] = nil
            if type(DialogueWheelE_CamOrig) == "table" and cam.focusSaved[k] == nil then DialogueWheelE_CamOrig[k] = nil end
        end
    end
end
local function Pop()
    if SetCVar then
        for k, old in pairs(cam.saved) do
            if CVarNum(k) ~= old then pcall(SetCVar, k, tostring(old)) end
            if type(DialogueWheelE_CamOrig) == "table" and cam.focusSaved[k] == nil then DialogueWheelE_CamOrig[k] = nil end
        end
    end
    cam.saved = {}
end
local function Saved()
    return { side = DialogueWheelE_ConvCamShoulder, focus = DialogueWheelE_ConvCamFocus == true, fov = DialogueWheelE_ConvCamFov, height = DialogueWheelE_ConvCamHeight }
end
function DWE.CamShoulderAvailable() return Has("test_cameraOverShoulder") end

-- Vue de conversation fournie avec l'addon (reglee par Nearyn le 01/12) : la vue 5 du jeu est
-- gardee dans sa configuration (cameraYawE, cameraPitchE, cameraDistanceE), qu'on peut ecrire.
DWE.CONV_CAM_DEFAULT = { yaw = 10.46, pitch = 7.71, dist = 6.01, side = 0.95, height = 0.2, fov = 72, focus = true }
function DWE.CamApplyDefault()
    if not (SetCVar and Has("cameraYawE") and Has("cameraPitchE") and Has("cameraDistanceE")) then
        if DWE.CamSetupStart then DWE.CamSetupStart() end -- (vue impossible a ecrire : on la regle)
        return
    end
    DWE.CamViewUse(DialogueWheelE_CamViewActive)
end
-- Vues du joueur (01/12) : plusieurs cadrages enregistres sous un nom, a choisir dans les options
-- ou dans le reglage. La vue fournie avec l'addon est toujours la, et ne se supprime pas.
-- DialogueWheelE_CamViews[nom] = { yaw, pitch, dist, side, height, fov, focus } ;
-- DialogueWheelE_CamViewActive = nom (nil : la vue Storytale).
local function Views()
    if type(DialogueWheelE_CamViews) ~= "table" then DialogueWheelE_CamViews = {} end
    return DialogueWheelE_CamViews
end
function DWE.CamViewNames()
    local list = {}
    for n in pairs(Views()) do list[#list + 1] = n end
    table.sort(list, function(a, b) return a:lower() < b:lower() end)
    table.insert(list, 1, false) -- (false : la vue Storytale)
    return list
end
function DWE.CamViewLabel(n) return n or (L.CAM_DEFAULT_NAME or "Storytale") end
function DWE.CamViewData(n)
    if not n then return DWE.CONV_CAM_DEFAULT end
    return Views()[n]
end
-- La vue choisie devient celle des conversations (vue 5 du jeu, et nos reglages).
function DWE.CamViewUse(n)
    local v = DWE.CamViewData(n)
    if not v then return end
    DialogueWheelE_CamViewActive = n or nil
    DWE.CamPutView(v.yaw, v.pitch, v.dist)
    DialogueWheelE_ConvCamShoulder = (tonumber(v.side) or 0) ~= 0 and v.side or nil
    DialogueWheelE_ConvCamHeight = v.height
    DialogueWheelE_ConvCamFov = v.fov
    DialogueWheelE_ConvCamFocus = v.focus and true or nil
    DialogueWheelE_ConvCamSaved = true
    DialogueWheelE_ConvCam = true
    if DWE.ConvCamFocusSync then DWE.ConvCamFocusSync() end
end
-- Vue du moment (apres SaveView) gardee sous un nom.
function DWE.CamViewStore(n, st)
    if type(n) ~= "string" or n == "" then return end
    Views()[n] = { yaw = CVarNum("cameraYawE"), pitch = CVarNum("cameraPitchE"), dist = CVarNum("cameraDistanceE"),
        side = st.side, height = st.height, fov = st.fov, focus = st.focus and true or nil }
    DialogueWheelE_CamViewActive = n
end
function DWE.CamViewDelete(n)
    if not n or not Views()[n] then return end
    Views()[n] = nil
    if DialogueWheelE_CamViewActive == n then DWE.CamViewUse(nil) end
end
-- (vue reglee avant les vues nommees : elle devient "Ma vue", rien ne se perd)
function DWE.CamViewMigrate()
    if DialogueWheelE_ConvCamSaved == true and DialogueWheelE_CamViews == nil and Has("cameraYawE") then
        local name = L.CAM_MY_VIEW or "My view"
        Views()[name] = { yaw = CVarNum("cameraYawE"), pitch = CVarNum("cameraPitchE"), dist = CVarNum("cameraDistanceE"),
            side = DialogueWheelE_ConvCamShoulder, height = DialogueWheelE_ConvCamHeight, fov = DialogueWheelE_ConvCamFov,
            focus = DialogueWheelE_ConvCamFocus }
        DialogueWheelE_CamViewActive = name
    end
end
function DWE.ConvCamOn()
    return DialogueWheelE_ConvCam == true and DialogueWheelE_ConvCamSaved == true and SetView ~= nil
end

-- Ecrire la vue 5. Le jeu recopie en continu la camera dans la vue en cours : si la vue 5 est
-- en cours, nos valeurs etaient aussitot ecrasees (Vue par defaut sans effet, vu le 01/12). On
-- passe donc un instant par la vue 1 (premiere personne, rien a garder) pour l'ecrire, puis on y
-- revient si on y etait (show).
function DWE.CamPutView(yaw, pitch, dist, show)
    if not (SetCVar and Has("cameraYawE")) then return end
    Quiet()
    if show then pcall(SetView, 1) end
    if yaw then pcall(SetCVar, "cameraYawE", tostring(yaw)) end
    if pitch then pcall(SetCVar, "cameraPitchE", tostring(pitch)) end
    if dist then pcall(SetCVar, "cameraDistanceE", tostring(dist)) end
    if show then pcall(SetView, VIEW) end
end
-- Vue de conversation choisie, telle qu'enregistree (la camera bougee en conversation ne la
-- modifie pas : on la remet en sortant).
local function ActiveView()
    local n = DialogueWheelE_CamViewActive
    if n and type(DialogueWheelE_CamViews) == "table" and DialogueWheelE_CamViews[n] then return DialogueWheelE_CamViews[n] end
    if n == nil and type(DialogueWheelE_CamViews) == "table" then return DWE.CONV_CAM_DEFAULT end
end
local function Apply()
    if cam.on then return end
    cam.on = true
    pcall(SaveView, BACK)
    pcall(SetView, VIEW)
    Push(Saved())
end
local function Restore()
    if not cam.on then return end
    cam.on = false
    pcall(SetView, BACK)
    local v = ActiveView()
    if v then DWE.CamPutView(v.yaw, v.pitch, v.dist) end
    Pop()
    if DWE.ConvCamFocusSync then DWE.ConvCamFocusSync() end
end
DWE.ConvCamRestore = Restore

-- Appele par DWE.UpdateCinemaBars a chaque changement (texte, roue, bulle montres ou caches).
-- Fin de conversation : un court delai, pour ne pas faire l'aller-retour entre deux fenetres
-- d'un meme PNJ (dialogue -> quete).
function DWE.ConvCamUpdate(talking)
    if not cam.setup then DWE.ConvCamFocusSync() end
    local want = talking and DWE.ConvCamOn() and not DWE.bookMode and not cam.setup
        and not (DWE.libraryBook) and true or false
    if want then
        cam.leaveAt = nil
        Apply()
    elseif cam.on and not cam.leaveAt then
        cam.leaveAt = (GetTime and GetTime() or 0) + 0.35
        local function Check()
            if not cam.leaveAt then return end
            if (GetTime and GetTime() or 0) < cam.leaveAt then
                if C_Timer and C_Timer.After then C_Timer.After(0.1, Check) end
                return
            end
            cam.leaveAt = nil
            local still = DWE.ConvTalking and DWE.ConvTalking()
            if not (still and DWE.ConvCamOn()) then Restore() end
        end
        if C_Timer and C_Timer.After then C_Timer.After(0.1, Check) else cam.leaveAt = nil; Restore() end
    end
end

--------------------------------------------------------------------------------
-- Mode de reglage plein ecran
--------------------------------------------------------------------------------
local SIDE_MAX, SIDE_SPEED = 3, 1.6     -- decalage de cote (unites du jeu), par seconde
local TILT_SPEED = 0.35                 -- inclinaison (vitesse de la camera du jeu)
local HEIGHT_SPEED = 0.3                -- hauteur du cadre (marge), par seconde
-- Plage utile, mesuree en jeu le 01/12 : au-dela, le cadre ne bouge plus (0 exact est ignore
-- par le jeu). Affichee de 0 % (le plus bas) a 100 % (le plus haut).
local PAD_MIN, PAD_MAX = 0.01, 0.67
local function HeightPct(pad) return math.floor((PAD_MAX - pad) / (PAD_MAX - PAD_MIN) * 100 + 0.5) end
local ZOOM_SPEED = 6                    -- gachettes de la manette : distance par seconde
local FOV_MIN, FOV_MAX, FOV_SPEED = 50, 90, 20 -- champ de vision (degres), par seconde
-- (champ de vision : touches fixes, les memes sur tous les claviers)
local FOV_KEYS = { PAGEUP = "narrow", PAGEDOWN = "wide", NUMPADPLUS = "narrow", NUMPADMINUS = "wide" }
-- Touches : les fleches, et celles de deplacement du joueur (ses raccourcis, quelle que soit
-- la disposition de son clavier : ZQSD, WASD, ou autre).
local KEYS
local MOVES = { up = { "MOVEFORWARD" }, down = { "MOVEBACKWARD" },
    left = { "STRAFELEFT", "TURNLEFT" }, right = { "STRAFERIGHT", "TURNRIGHT" } }
local function BuildKeys()
    KEYS = { LEFT = "left", RIGHT = "right", UP = "up", DOWN = "down" }
    local names = {}
    for _, dir in ipairs({ "up", "left", "down", "right" }) do
        for _, act in ipairs(MOVES[dir]) do
            local keys = GetBindingKey and { GetBindingKey(act) } or {}
            for _, k in ipairs(keys) do
                if type(k) == "string" and not k:find("-") and not KEYS[k] then
                    KEYS[k] = dir
                    if not names[dir] then names[dir] = (GetBindingText and GetBindingText(k, "KEY_")) or k end
                end
            end
        end
    end
    return names
end
local over

local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function Live() Push({ side = over.side, focus = over.focus, fov = over.fov, height = over.height }) end
local function Status()
    if not over then return end
    local lines = {}
    if DWE.CamShoulderAvailable() then lines[#lines + 1] = string.format(L.CAM_STATE2 or "Side offset: %+.1f", over.side or 0) end
    local pad = over.height or cam.saved.test_cameraDynamicPitchBaseFovPad or CVarNum("test_cameraDynamicPitchBaseFovPad")
    if pad and Has("test_cameraDynamicPitchBaseFovPad") then
        lines[#lines + 1] = string.format(L.CAM_HEIGHT_STATE or "Height: %d%%", HeightPct(DWE.CamSafePad(pad)))
    end
    local okZ, z = pcall(GetCameraZoom)
    if okZ and type(z) == "number" then lines[#lines + 1] = string.format(L.CAM_DISTANCE or "Distance: %.1f", z) end
    local fov = over.fov or CVarNum("cameraFov")
    if fov then lines[#lines + 1] = string.format(L.CAM_FOV_STATE or "Field of view: %d°", math.floor(fov + 0.5)) end
    over.state:SetText(table.concat(lines, "\n"))
    -- le point du carre et la reglette
    local SZ = over.pad:GetWidth() or 170
    local px = ((over.side or 0) / SIDE_MAX + 1) / 2
    local py = pad and (PAD_MAX - pad) / (PAD_MAX - PAD_MIN) or 0.5
    over.dot:ClearAllPoints()
    over.dot:SetPoint("CENTER", over.pad, "BOTTOMLEFT", Clamp(px, 0, 1) * SZ, Clamp(py, 0, 1) * SZ)
    if pad then
        over.loading = true
        over.heightSl:SetValue(pad)
        over.loading = nil
    end
end
-- Inclinaison : la camera du jeu tourne vers le haut ou le bas tant que la touche est tenue.
local function Tilt(dir)
    if not over or over.tilt == dir then return end
    if over.tilt == "up" and MoveViewUpStop then pcall(MoveViewUpStop) end
    if over.tilt == "down" and MoveViewDownStop then pcall(MoveViewDownStop) end
    over.tilt = dir
    if dir == "up" and MoveViewUpStart then pcall(MoveViewUpStart, TILT_SPEED) end
    if dir == "down" and MoveViewDownStart then pcall(MoveViewDownStart, TILT_SPEED) end
end

-- Stick droit de la manette (pris pendant le reglage) : la camera tourne comme avec la souris.
do
    local cur = {}
    local function Drive(axis, startA, stopA, startB, stopB, v)
        local want = (v > 0.25 and "a") or (v < -0.25 and "b") or nil
        local spd = math.min(1, math.abs(v)) * 0.6
        if cur[axis] ~= want or (want and math.abs((cur[axis .. "s"] or 0) - spd) > 0.1) then
            if cur[axis] == "a" and stopA then pcall(stopA) end
            if cur[axis] == "b" and stopB then pcall(stopB) end
            cur[axis], cur[axis .. "s"] = want, spd
            if want == "a" and startA then pcall(startA, spd) end
            if want == "b" and startB then pcall(startB, spd) end
        end
    end
    function DWE.CamPadLook(x, y)
        Drive("x", MoveViewRightStart, MoveViewRightStop, MoveViewLeftStart, MoveViewLeftStop, x or 0)
        Drive("y", MoveViewUpStart, MoveViewUpStop, MoveViewDownStart, MoveViewDownStop, y or 0)
    end
end
local function MakeOverlay()
    -- (sur WorldFrame : reste visible quand l'interface du jeu est effacee)
    local f = CreateFrame("Frame", "StorytaleCameraSetup", WorldFrame)
    f:SetAllPoints(WorldFrame)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(false) -- la souris va au jeu : tourner et zoomer, comme d'habitude
    -- Sobre, comme les sous-titres de Storytale : du texte a meme l'ecran, avec son ombre, reparti
    -- autour de l'ecran pour laisser le centre (le PNJ) libre.
    local face = DWE.FontPath and DWE.ThemeFontId and DWE.FontPath(DWE.ThemeFontId()) or STANDARD_TEXT_FONT
    local function Text(size, r, g, b, justify)
        local fs = f:CreateFontString(nil, "OVERLAY")
        if not pcall(fs.SetFont, fs, face, size, "") then fs:SetFont(STANDARD_TEXT_FONT, size, "") end
        fs:SetTextColor(r, g, b)
        fs:SetShadowColor(0, 0, 0, 1)
        fs:SetShadowOffset(1.5, -1.5)
        fs:SetJustifyH(justify or "CENTER")
        fs:SetSpacing(6)
        return fs
    end
    -- En haut au centre : le titre, et une ligne d'explication.
    local title = Text(24, 1, 0.82, 0.35)
    title:SetPoint("TOP", f, "TOP", 0, -40)
    title:SetText(L.CAM_SETUP_TITLE or "Conversation camera")
    local note = Text(14, 0.92, 0.92, 0.92)
    note:SetPoint("TOP", title, "BOTTOM", 0, -8)
    note:SetText(L.CAM_NOTE or "Frame the conversation as you like. The view follows your character's facing.")
    -- En bas a gauche : la souris ; en bas a droite : le clavier.
    f.mouse = Text(15, 0.95, 0.95, 0.95, "LEFT")
    f.mouse:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 60, 60)
    f.padHelp = Text(15, 0.95, 0.95, 0.95, "LEFT")
    f.padHelp:SetPoint("BOTTOMLEFT", f.mouse, "TOPLEFT", 0, 24)
    f.padHelp:SetText(L.CAM_PAD or "Gamepad\nRight stick: turn the camera\nLeft stick or D-pad: left / right, height\nLT / L2 – RT / R2: closer / further\nLB / L1 – RB / R1: narrower / wider view\nY / Triangle: face the NPC   X / Square: reset\nA / Cross: save   B / Circle: cancel")
    f.padHelp:Hide()
    f.keys = Text(15, 0.95, 0.95, 0.95, "RIGHT")
    f.keys:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -60, 60)
    -- Au centre en bas : pour voir le vrai cadrage, parler a un PNJ pendant le reglage (clic
    -- droit dessus : la souris va au jeu). "Tournee vers le PNJ" ne se voit qu'en conversation.
    f.hint = Text(15, 1, 0.82, 0.35)
    f.hint:SetPoint("BOTTOM", f, "BOTTOM", 0, 150)
    f.hint:SetText(L.CAM_HINT or "Right-click an NPC to frame a real conversation.")
    -- Case "tournee vers le PNJ" : son effet ne se voit qu'en conversation, alors son etat se
    -- voit ici, coche ou non (clic, ou F).
    local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    cb:SetSize(28, 28)
    local cbText = Text(16, 1, 1, 1, "LEFT")
    cbText:SetParent(cb)
    cbText:SetPoint("LEFT", cb, "RIGHT", 4, 1)
    cbText:SetText(L.CAM_FOCUS_BOX or "Turn the camera towards the NPC during conversations (F)")
    if cb.Text and cb.Text ~= cbText and cb.Text.SetText then cb.Text:SetText("") end
    local w = 28 + 4 + (cbText:GetStringWidth() or 300)
    cb:SetPoint("BOTTOMLEFT", f, "BOTTOM", -w / 2, 104)
    cb:SetScript("OnClick", function(self)
        f.focus = self:GetChecked() and true or false
        DWE.ConvCamFocusSync(f.focus)
        Live(); Status()
    end)
    f.focusCb = cb
    -- A droite, au milieu : les axes. Un carre (gauche / droite en largeur, hauteur du cadre en
    -- hauteur) dont le point se deplace a la souris, une reglette verticale pour la hauteur, et
    -- les valeurs du moment dessous (la distance suit la molette).
    local W8 = [[Interface\Buttons\WHITE8X8]]
    local function Line(parent, a, b, x1, y1, x2, y2, alpha)
        local t = parent:CreateTexture(nil, "ARTWORK")
        t:SetTexture(W8)
        t:SetVertexColor(1, 1, 1, alpha)
        t:SetPoint(a, parent, a, x1, y1)
        t:SetPoint(b, parent, b, x2, y2)
        return t
    end
    local SZ = 170
    local pad = CreateFrame("Frame", nil, f)
    pad:SetSize(SZ, SZ)
    pad:SetPoint("RIGHT", f, "RIGHT", -110, 40)
    pad:EnableMouse(true)
    -- cadre et croix
    local function Edge(a, b, w, h)
        local t = pad:CreateTexture(nil, "ARTWORK")
        t:SetTexture(W8); t:SetVertexColor(1, 1, 1, 0.55)
        t:SetPoint(a); t:SetPoint(b)
        if w then t:SetWidth(w) else t:SetHeight(h) end
    end
    Edge("TOPLEFT", "TOPRIGHT", nil, 1); Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    Edge("TOPLEFT", "BOTTOMLEFT", 1); Edge("TOPRIGHT", "BOTTOMRIGHT", 1)
    local vx = pad:CreateTexture(nil, "ARTWORK"); vx:SetTexture(W8); vx:SetVertexColor(1, 1, 1, 0.22)
    vx:SetPoint("TOP"); vx:SetPoint("BOTTOM"); vx:SetWidth(1)
    f.padH = pad:CreateTexture(nil, "ARTWORK"); f.padH:SetTexture(W8); f.padH:SetVertexColor(1, 1, 1, 0.22)
    f.padH:SetHeight(1); f.padH:SetPoint("LEFT"); f.padH:SetPoint("RIGHT")
    local dot = pad:CreateTexture(nil, "OVERLAY")
    dot:SetTexture(W8); dot:SetVertexColor(1, 0.82, 0.35, 1); dot:SetSize(9, 9)
    f.dot = dot
    local padT = Text(13, 0.95, 0.95, 0.95)
    padT:SetPoint("BOTTOM", pad, "TOP", 0, 8)
    -- (le carre porte le nom de son axe propre ; la hauteur a celui de sa reglette, a cote)
    padT:SetText(L.CAM_SHOULDER or "Left / right")
    f.pad = pad
    local function FromCursor()
        local x, y = GetCursorPosition()
        local sc = pad:GetEffectiveScale()
        local l, b = pad:GetLeft(), pad:GetBottom()
        if not (l and b and sc and sc > 0) then return end
        local px = Clamp((x / sc - l) / SZ, 0, 1)
        local py = Clamp((y / sc - b) / SZ, 0, 1)
        if DWE.CamShoulderAvailable() then f.side = math.floor(((px * 2 - 1) * SIDE_MAX) * 10 + 0.5) / 10 end
        if Has("test_cameraDynamicPitchBaseFovPad") then
            f.height = DWE.CamSafePad(PAD_MAX - py * (PAD_MAX - PAD_MIN))
        end
        Live(); Status()
    end
    pad:SetScript("OnMouseDown", function(self, b) if b == "LeftButton" then self.dragging = true; FromCursor() end end)
    pad:SetScript("OnMouseUp", function(self) self.dragging = nil end)
    pad:SetScript("OnUpdate", function(self) if self.dragging then FromCursor() end end)
    -- Reglette verticale de la hauteur, a droite du carre (en haut : le personnage monte).
    local vs = CreateFrame("Slider", nil, f)
    vs:SetOrientation("VERTICAL")
    vs:SetSize(24, SZ)
    vs:SetPoint("LEFT", pad, "RIGHT", 26, 0)
    vs:SetMinMaxValues(PAD_MIN, PAD_MAX)
    vs:SetValueStep(0.01)
    if vs.SetObeyStepOnDrag then vs:SetObeyStepOnDrag(true) end
    local track = vs:CreateTexture(nil, "BACKGROUND")
    track:SetTexture(W8); track:SetVertexColor(1, 1, 1, 0.55)
    track:SetPoint("TOP"); track:SetPoint("BOTTOM"); track:SetWidth(2)
    local thumb = vs:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(W8); thumb:SetVertexColor(1, 0.82, 0.35, 1); thumb:SetSize(16, 6)
    vs:SetThumbTexture(thumb)
    vs:EnableMouse(true)
    vs:SetScript("OnValueChanged", function(_, v)
        if f.loading then return end
        f.height = DWE.CamSafePad(v)
        Live(); Status()
    end)
    local vsT = Text(13, 0.95, 0.95, 0.95)
    vsT:SetPoint("BOTTOM", vs, "TOP", 0, 8)
    vsT:SetText(L.CAM_HEIGHT or "Height")
    f.heightSl = vs
    -- Valeurs, sous le carre.
    f.state = Text(14, 1, 0.82, 0.35, "LEFT")
    f.state:SetPoint("TOPLEFT", pad, "BOTTOMLEFT", 0, -14)
    -- En bas au centre : enregistrer, annuler (cliquables aussi).
    local function KeyButton(label, fn)
        local b = CreateFrame("Button", nil, f)
        local fs = Text(18, 1, 1, 1)
        fs:SetParent(b)
        fs:SetPoint("CENTER")
        fs:SetText(label)
        b:SetSize((fs:GetStringWidth() or 120) + 24, 32)
        b:SetScript("OnEnter", function() fs:SetTextColor(1, 0.82, 0.35) end)
        b:SetScript("OnLeave", function() fs:SetTextColor(1, 1, 1) end)
        b:SetScript("OnClick", fn)
        return b
    end
    local save = KeyButton(L.CAM_SAVE or "Save this view (Enter)", function() DWE.CamSetupEnd(true) end)
    save:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -30, 56)
    local cancel = KeyButton(L.CAM_CANCEL or "Cancel (Esc)", function() DWE.CamSetupEnd(false) end)
    cancel:SetPoint("BOTTOMLEFT", f, "BOTTOM", 30, 56)
    -- A gauche, au milieu : les vues du joueur ; un clic en charge une (on la voit tout de suite).
    f.viewsT = Text(15, 1, 0.82, 0.35, "LEFT")
    f.viewsT:SetPoint("LEFT", f, "LEFT", 60, 120)
    f.viewsT:SetText(L.CAM_VIEWS or "Views")
    f.viewBtns = {}
    -- "Enregistrer sous..." : un nom, tape ici (l'interface du jeu est cachee pendant le reglage).
    local saveAs = KeyButton(L.CAM_SAVE_AS or "Save as…", function() DWE.CamSetupAskName() end)
    -- (sur la meme ligne qu'Enregistrer et Annuler, au milieu)
    saveAs:SetPoint("BOTTOM", f, "BOTTOM", 0, 56)
    save:ClearAllPoints(); save:SetPoint("RIGHT", saveAs, "LEFT", -40, 0)
    cancel:ClearAllPoints(); cancel:SetPoint("LEFT", saveAs, "RIGHT", 40, 0)
    local eb = CreateFrame("EditBox", nil, f)
    eb:SetSize(260, 30)
    eb:SetPoint("BOTTOM", f, "BOTTOM", 0, 110)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(32)
    pcall(eb.SetFont, eb, face, 18, "")
    eb:SetTextColor(1, 1, 1)
    eb:SetJustifyH("CENTER")
    local ebLine = eb:CreateTexture(nil, "ARTWORK")
    ebLine:SetTexture([[Interface\Buttons\WHITE8X8]]); ebLine:SetVertexColor(1, 0.82, 0.35, 0.8)
    ebLine:SetPoint("BOTTOMLEFT"); ebLine:SetPoint("BOTTOMRIGHT"); ebLine:SetHeight(1)
    local ebT = Text(15, 1, 0.82, 0.35)
    ebT:SetPoint("BOTTOM", eb, "TOP", 0, 6)
    ebT:SetText(L.CAM_NAME_PROMPT or "Name of this view (Enter to save, Esc to cancel):")
    ebT:SetParent(eb)
    eb:SetScript("OnEnterPressed", function(self)
        local name = (self:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        self:ClearFocus(); self:Hide()
        if name ~= "" and name ~= DWE.CamViewLabel(nil) then DWE.CamSetupEnd(true, name) end
    end)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus(); self:Hide() end)
    -- (le temps de taper le nom, la case du PNJ et le conseil s'effacent : meme endroit)
    eb:SetScript("OnShow", function() f.focusCb:SetAlpha(0); f.focusCb:EnableMouse(false) end)
    eb:SetScript("OnHide", function() f.focusCb:SetAlpha(1); f.focusCb:EnableMouse(true) end)
    eb:Hide()
    f.nameBox = eb
    -- Revenir a la vue fournie avec l'addon (volontairement, ici : on la voit, Echap l'annule).
    local def = KeyButton(L.CAM_DEFAULT or "Default view", function() DWE.CamSetupDefault() end)
    def:SetPoint("BOTTOM", f, "BOTTOM", 0, 20)
    f.defBtn = def
    -- Clavier : pris au jeu pendant le reglage (le personnage ne bouge pas).
    f.held = {}
    f:EnableKeyboard(true)
    if f.SetPropagateKeyboardInput then pcall(f.SetPropagateKeyboardInput, f, false) end
    f:SetScript("OnKeyDown", function(self, key)
        if self.nameBox:HasFocus() then return end
        if key == "ESCAPE" then DWE.CamSetupEnd(false) return end
        if key == "ENTER" then DWE.CamSetupEnd(true) return end
        if key == "PRINTSCREEN" and self.SetPropagateKeyboardInput then
            -- (capture d'ecran : laissee au jeu)
            pcall(self.SetPropagateKeyboardInput, self, true)
            if C_Timer and C_Timer.After then C_Timer.After(0, function() pcall(self.SetPropagateKeyboardInput, self, false) end) end
            return
        end
        if key == "F" and self.focusCb:IsShown() then
            self.focus = not self.focus; self.focusCb:SetChecked(self.focus)
            DWE.ConvCamFocusSync(self.focus); Live(); Status() return
        end
        if key == "BACKSPACE" then DWE.CamSetupDefault() return end
        if key == "R" then
            self.side, self.fov, self.height = 0, nil, nil
            Live(); Status() return
        end
        local dir = KEYS[key] or FOV_KEYS[key]
        if dir then self.held[dir] = true end
    end)
    f:SetScript("OnKeyUp", function(self, key)
        local dir = KEYS[key] or FOV_KEYS[key]
        if dir then self.held[dir] = nil end
    end)
    f:SetScript("OnUpdate", function(self, el)
        local talking = UnitExists and UnitExists("npc")
        self.hint:SetShown(not talking and not self.nameBox:IsShown())
        -- (distance : suit la molette en direct)
        -- Maj + molette : champ de vision (la molette seule reste au jeu : la distance).
        local shift = IsShiftKeyDown and IsShiftKeyDown() and Has("cameraFov") and true or false
        if shift ~= self.wheelOn then
            self.wheelOn = shift
            if self.EnableMouseWheel then pcall(self.EnableMouseWheel, self, shift) end
        end
        self.tick = (self.tick or 0) + el
        if self.tick > 0.1 then self.tick = 0; Status() end
        local h = self.held
        -- Manette : gachettes = distance, stick gauche = comme les fleches, stick droit = tourner.
        if h.zin and CameraZoomIn then pcall(CameraZoomIn, ZOOM_SPEED * el) end
        if h.zout and CameraZoomOut then pcall(CameraZoomOut, ZOOM_SPEED * el) end
        local ls, rs = self.stickL or {}, self.stickR or {}
        local sx = (math.abs(ls.x or 0) > 0.3) and ls.x or 0
        local sy = (math.abs(ls.y or 0) > 0.3) and ls.y or 0
        self.stickDX, self.stickDY = sx, sy
        DWE.CamPadLook(rs.x or 0, rs.y or 0)
        -- (haut / bas : la hauteur du cadre ; l'inclinaison reste a la souris)
        local dy = (h.up and 1 or 0) - (h.down and 1 or 0) + (self.stickDY or 0)
        local dx = (h.right and 1 or 0) - (h.left and 1 or 0) + (self.stickDX or 0)
        local df = (h.wide and 1 or 0) - (h.narrow and 1 or 0)
        if dx == 0 and df == 0 and dy == 0 then return end
        if dy ~= 0 and Has("test_cameraDynamicPitchBaseFovPad") then
            -- (le personnage monte a l'ecran quand la marge baisse)
            local base = self.height or cam.saved.test_cameraDynamicPitchBaseFovPad or CVarNum("test_cameraDynamicPitchBaseFovPad") or 0.4
            self.height = Clamp(base - dy * HEIGHT_SPEED * el, PAD_MIN, PAD_MAX)
        end
        self.side = Clamp((self.side or 0) + dx * SIDE_SPEED * el, -SIDE_MAX, SIDE_MAX)
        if df ~= 0 and Has("cameraFov") then
            self.fov = Clamp((self.fov or cam.saved.cameraFov or CVarNum("cameraFov") or 90) + df * FOV_SPEED * el, FOV_MIN, FOV_MAX)
        end
        Live()
        Status()
    end)
    -- Manette (si elle est activee dans le jeu) : boutons et sticks pris le temps du reglage.
    local PAD = { PADDLEFT = "left", PADDRIGHT = "right", PADDUP = "up", PADDDOWN = "down",
        PADLSHOULDER = "narrow", PADRSHOULDER = "wide", PADLTRIGGER = "zin", PADRTRIGGER = "zout" }
    if f.EnableGamePadButton then
        pcall(f.EnableGamePadButton, f, true)
        f:SetScript("OnGamePadButtonDown", function(self, b)
            if b == "PAD1" then DWE.CamSetupEnd(true) return end
            if b == "PAD2" then DWE.CamSetupEnd(false) return end
            if b == "PAD3" then self:GetScript("OnKeyDown")(self, "R") return end
            if b == "PAD4" then self:GetScript("OnKeyDown")(self, "F") return end
            if PAD[b] then self.held[PAD[b]] = true end
        end)
        f:SetScript("OnGamePadButtonUp", function(self, b) if PAD[b] then self.held[PAD[b]] = nil end end)
    end
    if f.EnableGamePadStick then
        f:SetScript("OnGamePadStick", function(self, stick, x, y)
            if stick == "Camera" or stick == "Right" then self.stickR = { x = x, y = y }
            elseif stick == "Movement" or stick == "Left" then self.stickL = { x = x, y = y } end
        end)
    end
    f:SetScript("OnMouseWheel", function(self, delta)
        if not Has("cameraFov") then return end
        self.fov = Clamp((self.fov or cam.saved.cameraFov or CVarNum("cameraFov") or 90) - delta * 3, FOV_MIN, FOV_MAX)
        Live(); Status()
    end)
    f:SetScript("OnHide", function(self)
        self.wheelOn = nil
        if self.EnableMouseWheel then pcall(self.EnableMouseWheel, self, false) end
        self.held = {}; Tilt(nil); self.stickL, self.stickR = nil, nil; DWE.CamPadLook(0, 0)
        if self.EnableGamePadStick then pcall(self.EnableGamePadStick, self, false) end
    end)
    f:Hide()
    return f
end

function DWE.CamSetupStart()
    -- (en combat, le jeu interdit de prendre le clavier)
    if InCombatLockdown and InCombatLockdown() then
        if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT or "You can't do that while in combat", 1, 0.2, 0.2) end
        return
    end
    over = over or MakeOverlay()
    local n = BuildKeys()
    local function Pair(a, b) return (n[a] and n[b]) and (n[a] .. " " .. n[b]) or nil end
    local lr, ud = Pair("left", "right"), Pair("up", "down")
    local arrows = L.CAM_ARROWS or "arrows"
    over.mouse:SetText(L.CAM_MOUSE or "Mouse\nHold a button and drag: turn the camera\nWheel: closer / further")
    local kt = string.format(L.CAM_KEYS or "Keyboard\n%s: move the camera left / right\n%s: tilt the camera up / down\nF: face the NPC (during the conversation)\nR: no side offset",
        lr and (lr .. " / " .. arrows) or arrows, ud and (ud .. " / " .. arrows) or arrows)
    -- (ce que le jeu de ce client ne permet pas n'est pas propose)
    local lines = {}
    for line in (kt .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
    if Has("cameraFov") then table.insert(lines, #lines, L.CAM_FOV_KEYS or "Page Up / Page Down: narrower / wider view") end
    table.remove(lines, 4) -- (F : la case a cocher au centre le montre)
    if not Has("test_cameraOverShoulder") then table.remove(lines, #lines); table.remove(lines, 2) end
    over.keys:SetText(table.concat(lines, "\n"))
    if cam.on then Restore() end
    cam.setup = true
    -- (camera du joueur gardee : elle revient a la fin du reglage)
    pcall(SaveView, BACK)
    -- (vue 5 gardee telle quelle : Echap la rend, meme si la camera a bouge entre-temps)
    cam.prevView = { CVarNum("cameraYawE"), CVarNum("cameraPitchE"), CVarNum("cameraDistanceE") }
    -- (on part de la vue deja enregistree, s'il y en a une)
    if DialogueWheelE_ConvCamSaved == true and SetView then pcall(SetView, VIEW) end
    local c = Saved()
    over.side, over.focus, over.fov = tonumber(c.side) or 0, c.focus and true or false, tonumber(c.fov)
    over.held = {}
    over.loadedView = nil
    DWE.CamViewMigrate()
    DWE.CamSetupViews()
    over.nameBox:Hide()
    over.focusCb:SetChecked(over.focus)
    over.height = tonumber(c.height)
    over.heightSl:SetShown(Has("test_cameraDynamicPitchBaseFovPad"))
    -- Manette branchee et activee : ses commandes, au-dessus de celles de la souris.
    local gp = rawget(_G, "C_GamePad")
    local padOn = DialogueWheelE_GamePad ~= false and gp and gp.GetAllDeviceIDs and #(gp.GetAllDeviceIDs() or {}) > 0
    over.padHelp:SetShown(padOn and true or false)
    if padOn and over.EnableGamePadStick then pcall(over.EnableGamePadStick, over, true) end
    over.focusCb:SetShown(Has("test_cameraTargetFocusInteractEnable"))
    DWE.ConvCamFocusSync(over.focus)
    Live()
    Status()
    cam.reopen = DWE.OptionsWindowShown and DWE.OptionsWindowShown()
    if DWE.CloseOptionsWindow then DWE.CloseOptionsWindow() end
    -- L'interface s'efface (comme Alt+Z), le cadre de la camera se voit en entier.
    cam.uiAlpha = UIParent and UIParent:GetAlpha() or 1
    if UIParent then UIParent:SetAlpha(0) end
    -- (et ce qui ne suit pas l'interface : noms, icones de la mini-carte... comme en dialogue)
    DWE.camSetupActive = true
    if DWE.UpdateCinemaBars then DWE.UpdateCinemaBars() end
    over:Show()
end

function DWE.CamSetupAskName()
    if not (cam.setup and over) then return end
    over.held = {}
    over.nameBox:SetText(DialogueWheelE_CamViewActive or "")
    over.nameBox:Show()
    over.nameBox:SetFocus()
    over.nameBox:HighlightText()
end
-- Charger une vue pendant le reglage (on la voit ; Echap rend la vue d'avant).
function DWE.CamSetupLoad(n)
    if not (cam.setup and over) then return end
    if not n then DWE.CamSetupDefault() return end
    local v = DWE.CamViewData(n)
    if not v then return end
    DWE.CamPutView(v.yaw, v.pitch, v.dist, true)
    over.side, over.height, over.fov = tonumber(v.side) or 0, v.height, v.fov
    over.focus = v.focus and true or false
    over.focusCb:SetChecked(over.focus)
    DWE.ConvCamFocusSync(over.focus)
    over.loadedView = n
    Live(); Status(); DWE.CamSetupViews()
end
function DWE.CamSetupViews()
    if not over then return end
    for _, b in ipairs(over.viewBtns) do b:Hide() end
    local cur = over.loadedView
    if cur == nil then cur = DialogueWheelE_CamViewActive or false end
    for i, n in ipairs(DWE.CamViewNames()) do
        local b = over.viewBtns[i]
        if not b then
            b = CreateFrame("Button", nil, over)
            b.fs = b:CreateFontString(nil, "OVERLAY")
            local face = DWE.FontPath and DWE.ThemeFontId and DWE.FontPath(DWE.ThemeFontId()) or STANDARD_TEXT_FONT
            if not pcall(b.fs.SetFont, b.fs, face, 15, "") then b.fs:SetFont(STANDARD_TEXT_FONT, 15, "") end
            b.fs:SetShadowColor(0, 0, 0, 1); b.fs:SetShadowOffset(1.5, -1.5)
            b.fs:SetPoint("LEFT")
            b:SetScript("OnEnter", function(self) self.fs:SetTextColor(1, 0.82, 0.35) end)
            b:SetScript("OnLeave", function(self) self.fs:SetTextColor(self.r, self.g, self.b) end)
            over.viewBtns[i] = b
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", over.viewsT, "BOTTOMLEFT", 0, -6 - (i - 1) * 24)
        local on = (n == cur)
        b.fs:SetText((on and "• " or "   ") .. DWE.CamViewLabel(n or nil))
        b.r, b.g, b.b = on and 1 or 0.92, on and 0.82 or 0.92, on and 0.35 or 0.92
        b.fs:SetTextColor(b.r, b.g, b.b)
        b:SetSize((b.fs:GetStringWidth() or 100) + 10, 22)
        b:SetScript("OnClick", function() over.loadedView = n; DWE.CamSetupLoad(n or nil) end)
        b:Show()
    end
end
function DWE.CamSetupDefault()
    if not (cam.setup and over and SetCVar and Has("cameraYawE")) then return end
    local d = DWE.CONV_CAM_DEFAULT
    DWE.CamPutView(d.yaw, d.pitch, d.dist, true)
    over.side = Has("test_cameraOverShoulder") and d.side or 0
    over.height = Has("test_cameraDynamicPitchBaseFovPad") and d.height or nil
    over.fov = Has("cameraFov") and d.fov or nil
    over.focus = Has("test_cameraTargetFocusInteractEnable") and d.focus or false
    over.focusCb:SetChecked(over.focus)
    DWE.ConvCamFocusSync(over.focus)
    over.loadedView = false
    Live(); Status()
    DWE.CamSetupViews()
end
function DWE.CamSetupEnd(save, name)
    if not cam.setup then return end
    if over and over.nameBox and over.nameBox:IsShown() then over.nameBox:ClearFocus(); over.nameBox:Hide() end
    cam.setup = nil
    local pv = cam.prevView
    cam.prevView = nil
    if over then over:Hide(); over.held = {} end
    if UIParent then UIParent:SetAlpha(cam.uiAlpha or 1) end
    DWE.camSetupActive = nil
    if save then
        pcall(SaveView, VIEW)
        DialogueWheelE_ConvCamSaved = true
        DialogueWheelE_ConvCam = true
        local side = over and over.side or 0
        DialogueWheelE_ConvCamShoulder = side ~= 0 and side or nil
        DialogueWheelE_ConvCamHeight = over and over.height and math.floor(over.height * 100 + 0.5) / 100 or nil
        DialogueWheelE_ConvCamFocus = over and over.focus and true or nil
        DialogueWheelE_ConvCamFov = over and over.fov and math.floor(over.fov + 0.5) or nil
        -- Vue gardee sous son nom : "Enregistrer sous" (nom tape), ou la vue chargee ; la vue
        -- Storytale ne se remplace pas : enregistree, elle devient "Ma vue".
        local target = name
        if not target then
            local cur = over and over.loadedView
            if cur == nil then cur = DialogueWheelE_CamViewActive end
            target = cur or (L.CAM_MY_VIEW or "My view")
        end
        DWE.CamViewStore(target, { side = DialogueWheelE_ConvCamShoulder, height = DialogueWheelE_ConvCamHeight,
            fov = DialogueWheelE_ConvCamFov, focus = DialogueWheelE_ConvCamFocus })
        if DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("|cffd4af37Storytale|r : " .. (L.CAM_SAVED or "conversation view saved."))
        end
    end
    -- (option cochee puis reglage annule sans vue enregistree : elle se decoche)
    if not save and DialogueWheelE_ConvCamSaved ~= true then DialogueWheelE_ConvCam = nil end
    -- La camera du joueur reprend sa place et ses reglages d'avant.
    pcall(SetView, BACK)
    -- (annule : la vue 5 d'avant le reglage, ecrite une fois sortis de la vue 5)
    if not save and pv then DWE.CamPutView(pv[1], pv[2], pv[3]) end
    Pop()
    DWE.ConvCamFocusSync()
    if cam.reopen and DWE.OpenOptionsWindow then DWE.OpenOptionsWindow() end
    cam.reopen = nil
    for _, r in ipairs(DWE.optionRefreshers or {}) do pcall(r) end
    if DWE.UpdateCinemaBars then DWE.UpdateCinemaBars() end
end

-- A la connexion : le reglage "tournee vers le PNJ" suit l'option (voir ConvCamFocusSync).
do
    local ev = CreateFrame("Frame")
    -- L'avertissement du jeu vient des reglages experimentaux enregistres dans sa configuration :
    -- en quittant (et a chaque /reload), on y remet les valeurs du joueur ; on remet les notres
    -- une fois le jeu charge, en silence. La fenetre ne s'ouvre plus du tout (vu le 01/12).
    ev:RegisterEvent("PLAYER_LOGOUT")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_LOGOUT" then
            if not SetCVar then return end
            -- valeurs du joueur remises dans la configuration (la sauvegarde les garde pour la suite)
            for k, v in pairs(type(DialogueWheelE_CamOrig) == "table" and DialogueWheelE_CamOrig or {}) do
                if CVarNum(k) ~= v then pcall(SetCVar, k, tostring(v)) end
            end
            -- (une fois : ce que les versions d'avant ont laisse revient aux valeurs du jeu)
            if DialogueWheelE_CamClean ~= true and GetCVarDefault then
                DialogueWheelE_CamClean = true
                for _, k in ipairs(DWE.CAM_EXPERIMENTAL) do
                    if not (type(DialogueWheelE_CamOrig) == "table" and DialogueWheelE_CamOrig[k] ~= nil) then
                        local okD, d = pcall(GetCVarDefault, k)
                        if okD and tonumber(d) and CVarNum(k) and CVarNum(k) ~= tonumber(d) then pcall(SetCVar, k, d) end
                    end
                end
            end
            return
        end
        local function Again() Quiet(); pcall(DWE.ConvCamFocusSync) end
        if C_Timer and C_Timer.After then C_Timer.After(2, Again) else Again() end
    end)
end
