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
-- Manette vraiment en service : le reglage du jeu ET une manette reconnue. (Le reglage seul,
-- reste a 1 sans manette branchee, verrouillait le decalage et la hauteur, vu le 01/12.)
function DWE.CamPadActive()
    if CVarNum("GamePadEnable") ~= 1 then return false end
    local G = rawget(_G, "C_GamePad")
    if not G then return true end
    if G.GetActiveDeviceID then
        local ok, id = pcall(G.GetActiveDeviceID)
        if ok and id ~= nil then return true end
    end
    if G.GetAllDeviceIDs then
        local ok, ids = pcall(G.GetAllDeviceIDs)
        if ok and type(ids) == "table" then return #ids > 0 end
    end
    return false
end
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
    -- En conversation, le personnage passe du cote oppose a la roue : la roue ne se met plus entre
    -- lui et le PNJ (demande de Nearyn, 01/12). Positif = personnage a droite de l'ecran. Le
    -- reglage donne l'ecart ; le cote suit celui de la roue (pas pendant le reglage de la vue).
    if side ~= 0 and cam.on and not cam.setup and DWE.WheelLeft then
        side = math.abs(side) * (DWE.WheelLeft() and 1 or -1)
    end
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
-- (hauteur suivie a 100 % : a 75 %, un PNJ perche, sur une caisse ou un etage, sortait du haut de l'image, 01/12)
-- (les options "Garder le personnage au centre" et "Reduire les mouvements de camera" du jeu
-- bloquent cette rotation : coupees le temps que la case est cochee)
local FOCUS = { test_cameraTargetFocusInteractEnable = 1, test_cameraTargetFocusInteractStrengthYaw = 1,
    test_cameraTargetFocusInteractStrengthPitch = 1, CameraKeepCharacterCentered = 0, CameraReduceUnexpectedMovement = 0 }
cam.focusSaved = {}
local Quiet -- (plus bas)
function DWE.ConvCamFocusSync(force)
    if not SetCVar then return end
    local want = force
    if want == nil then
        -- Seulement en conversation : actif en permanence, la camera se tournait vers les PNJ et
        -- objets en marchant, personnage de travers (01/12). Hors conversation : reglages du jeu.
        want = DialogueWheelE_ConvCam == true and DialogueWheelE_ConvCamSaved == true and DialogueWheelE_ConvCamFocus == true
            and (cam.on or cam.setup) and not (cam.on and cam.turn) and true or false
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
    -- 01/12) : c'est le cadre d'evenements du jeu (EventRouting) qui la demande. Le temps que nos
    -- reglages passent, ce cadre n'ecoute plus l'evenement, il le reprend une seconde apres. (Avant :
    -- sa definition etait retiree, et le jeu levait une erreur « Dialog ... does not exist ».)
    local ev = "EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED"
    if GetFramesRegisteredForEvent then
        if not cam.muted then
            local list = {}
            local okF, frames = pcall(function() return { GetFramesRegisteredForEvent(ev) } end)
            for _, f in ipairs(okF and frames or {}) do
                if type(f) == "table" and f.UnregisterEvent and pcall(f.UnregisterEvent, f, ev) then list[#list + 1] = f end
            end
            if #list > 0 then cam.muted = list end
        end
        if cam.muted then
            -- (chaque nouveau reglage repousse la reprise d'une seconde)
            cam.muteGen = (cam.muteGen or 0) + 1
            local gen = cam.muteGen
            local function Back()
                if cam.muteGen ~= gen then return end
                for _, f in ipairs(cam.muted or {}) do pcall(f.RegisterEvent, f, ev) end
                cam.muted = nil
            end
            if C_Timer and C_Timer.After then C_Timer.After(1, Back) else Back() end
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
DWE.CamQuiet = function() return Quiet() end
local function Push(c)
    if not SetCVar then return end
    Quiet()
    local w = Wanted(c)
    -- Entree en conversation : les reglages continus (cote, champ, marge) glissent en meme temps
    -- que la vue, sur la meme duree, au lieu de sauter d'un coup au debut ("bascules brutales",
    -- Nearyn 06/12). Les interrupteurs, et les reglages en direct (mise au point), tout de suite.
    -- (Apply a deja mis cam.on : il le signale par cam.entering ; sans cela l'entree sautait d'un
    -- coup, cote, marge et champ compris : video du 07/12)
    local entering = (cam.entering or not cam.on) and not cam.setup
    local tFrom, tTo = {}, {}
    local function Set(k, v)
        if Has(k) then
            -- (valeur du joueur : celle que le retour en cours visait, pas celle du moment, a
            -- mi-chemin ; voir cam.pending dans Apply)
            if cam.saved[k] == nil then
                local pv = cam.pending and cam.pending[k]
                cam.saved[k] = pv ~= nil and pv or CVarNum(k)
                DWE.CamRemember(k, v)
            end
            local cur = CVarNum(k)
            if cur ~= v then
                if entering and DWE.CAM_SMOOTH_KEYS and DWE.CAM_SMOOTH_KEYS[k] and cur then
                    tFrom[k], tTo[k] = cur, v
                else
                    pcall(SetCVar, k, tostring(v))
                end
            end
        end
    end
    -- Camera dynamique allumee a l'entree : sa marge part de presque rien (aucun effet), puis glisse
    -- vers celle de la conversation (comme au retour, a l'envers) ; l'allumer d'un coup avec la
    -- marge du joueur faisait un saut.
    local DPK, PADK = "test_cameraDynamicPitch", "test_cameraDynamicPitchBaseFovPad"
    if entering and w[DPK] == 1 and CVarNum(DPK) == 0 and w[PADK] and Has(PADK) then
        if cam.saved[PADK] == nil then
            local pv = cam.pending and cam.pending[PADK]
            cam.saved[PADK] = pv ~= nil and pv or CVarNum(PADK)
            DWE.CamRemember(PADK, w[PADK])
        end
        pcall(SetCVar, PADK, "0.01")
    end
    for k, v in pairs(w) do if k ~= DPK then Set(k, v) end end
    if w[DPK] then Set(DPK, w[DPK]) end
    if next(tTo) and DWE.CamTweenTo then DWE.CamTweenTo(tFrom, tTo) end
    HidePopup()
    for k, old in pairs(cam.saved) do
        if w[k] == nil then
            if CVarNum(k) ~= old then pcall(SetCVar, k, tostring(old)) end
            cam.saved[k] = nil
            if type(DialogueWheelE_CamOrig) == "table" and cam.focusSaved[k] == nil then DialogueWheelE_CamOrig[k] = nil end
        end
    end
end
-- Retour en douceur (Nearyn 06/12 : la camera se recadrait en deux temps a la fin) : les
-- reglages continus (decalage de cote, champ, hauteur du cadre) reviennent progressivement
-- pendant que la vue glisse ; les interrupteurs, a la fin.
local SMOOTH_KEYS = { test_cameraOverShoulder = true, cameraFov = true, test_cameraDynamicPitchBaseFovPad = true,
    test_cameraDynamicPitchBaseFovPadFlying = true, test_cameraDynamicPitchBaseFovPadDownScale = true }
DWE.CAM_SMOOTH_KEYS = SMOOTH_KEYS
-- (meme duree que le glissement de la vue : avec 0,9 s, cote et champ bougeaient encore apres
-- que l'angle soit arrive, un second mouvement, Nearyn 06/12)
DWE.CAM_BACK_TIME = 0.55
-- Duree d'un changement de vue : celle que met la distance a arriver (le jeu ne la fait pas plus
-- vite : ~1,1 s pour 17 de distance a la vitesse de zoom maximale, video du 07/12). Cote, marge et
-- champ glissent sur la meme duree, pour finir ensemble.
DWE.CAM_ZOOM_RATE = 16
function DWE.CamMoveTime(dz)
    dz = math.abs(tonumber(dz) or 0)
    return math.max(DWE.CAM_BACK_TIME, math.min(1.2, dz / DWE.CAM_ZOOM_RATE))
end
local popper = CreateFrame("Frame", "DWE_CamPop")
popper:Hide()
local function PopSmooth(T)
    popper.T = T
    if not SetCVar then cam.saved = {} return end
    local from, to, later = {}, {}, {}
    for k, old in pairs(cam.saved) do
        if SMOOTH_KEYS[k] then from[k], to[k] = CVarNum(k) or old, old else later[k] = old end
        if type(DialogueWheelE_CamOrig) == "table" and cam.focusSaved[k] == nil then DialogueWheelE_CamOrig[k] = nil end
    end
    -- Camera dynamique : allumee pour la conversation, eteinte d'un coup a la fin du retour ; c'est
    -- le recul vu en second temps (journal du 06/12 : dp 1 -> 0 a 0,9 s). Sa marge descend a 0
    -- pendant le retour (plus aucun effet), puis on l'eteint et on rend la marge du joueur.
    local DP, PAD = "test_cameraDynamicPitch", "test_cameraDynamicPitchBaseFovPad"
    if later[DP] ~= nil and tonumber(later[DP]) == 0 and CVarNum(DP) == 1 and to[PAD] ~= nil then
        popper.padBack = to[PAD]
        to[PAD] = 0
    else
        popper.padBack = nil
    end
    cam.saved = {}
    popper.entering = nil
    popper.t, popper.from, popper.to, popper.later = 0, from, to, later
    popper:Show()
end
popper:SetScript("OnUpdate", function(self, el)
    -- (nouvelle conversation pendant le retour : on termine tout de suite)
    self.t = self.t + el
    local T = self.T or DWE.CAM_BACK_TIME
    local done = (cam.on and not self.entering) or self.t >= T
    local f = done and 1 or (self.t / T)
    f = f * f * (3 - 2 * f) -- (depart et arrivee en douceur)
    for k, b in pairs(self.to) do
        local a = self.from[k] or b
        pcall(SetCVar, k, tostring(a + (b - a) * f))
    end
    if done then
        for k, v in pairs(self.later) do if CVarNum(k) ~= v then pcall(SetCVar, k, tostring(v)) end end
        -- (camera dynamique eteinte : la marge du joueur revient, sans effet visible)
        if self.padBack then pcall(SetCVar, "test_cameraDynamicPitchBaseFovPad", tostring(self.padBack)); self.padBack = nil end
        self:Hide()
    end
end)
-- Entree : glisse les reglages continus vers ceux de la conversation (meme moteur que le retour).
function DWE.CamTweenTo(from, to, T)
    -- (un retour encore en cours : ses interrupteurs et la marge du joueur d'abord)
    if popper:IsShown() and not popper.entering then
        for k, v in pairs(popper.later or {}) do if CVarNum(k) ~= v then pcall(SetCVar, k, tostring(v)) end end
    end
    popper.t, popper.from, popper.to, popper.later, popper.padBack = 0, from, to, {}, nil
    popper.T = T or cam.moveT
    popper.entering = true
    popper:Show()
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

-- Cadrage fourni avec l'addon (regle par Nearyn le 01/12, repris de sa vue le 02/12). Le jeu ne laisse ni lire ni ecrire
-- l'angle et l'inclinaison d'une vue (cameraYawE... renvoient nil sur Forever, vu le 01/12) : il
-- ne retient une vue qu'en la gardant dans un de ses emplacements (SaveView 2 a 5). Ce cadrage
-- est donc pose pas a pas (voir DWE.CamPlaceDefault), puis enregistre comme une vue du joueur.
DWE.CONV_CAM_DEFAULT = { yaw = 20.60, pitch = 7.45, dist = 4.01, side = 0.52, height = 0.34, fov = 57, focus = true }
-- Inclinaison de la camera apres ResetView(4) (nil : inconnue, le
-- cadrage par defaut garde alors l'inclinaison de depart du jeu).
DWE.CAM_RESET_PITCH = 30 -- (mesure le 01/12 : ResetView(4), /reload, cameraSavedPitch)

-- Vues du joueur (01/12) : jusqu'a 3, une par emplacement libre du jeu (5, 3, 2 ; le 4 garde la
-- camera d'avant la conversation). Les emplacements sont ceux des raccourcis "Enregistrer la vue"
-- du jeu (et de DynamicCam, Cinematic Assistant...) : partages, comme l'explique le reglage.
-- DialogueWheelE_CamViews[emplacement] = { name, side, height, fov, focus } ;
-- DialogueWheelE_CamViewActive = emplacement de la vue des conversations.
DWE.CAM_SLOTS = { 5, 3, 2 }
local function Views()
    local t = DialogueWheelE_CamViews
    if type(t) ~= "table" then t = {}; DialogueWheelE_CamViews = t end
    -- (format d'avant, par nom et sans emplacement : la vue 5 du jeu, enregistree par le reglage,
    -- devient "Ma vue" ; rien ne se perd)
    local old = false
    for k in pairs(t) do if type(k) ~= "number" then old = true end end
    if old then
        for k in pairs(t) do if type(k) ~= "number" then t[k] = nil end end
        DialogueWheelE_CamViewActive = nil
    end
    if (old or next(t) == nil) and DialogueWheelE_ConvCamSaved == true and not t[VIEW] and not DialogueWheelE_CamMigrated then
        t[VIEW] = { name = L.CAM_DEFAULT_NAME or "Storytale", side = DialogueWheelE_ConvCamShoulder, height = DialogueWheelE_ConvCamHeight,
            fov = DialogueWheelE_ConvCamFov, focus = DialogueWheelE_ConvCamFocus }
        DialogueWheelE_CamViewActive = VIEW
    end
    -- (vue reprise le 01/12 sous le nom "Ma vue" : c'est la vue Storytale)
    if DialogueWheelE_CamMigrated == true and t[VIEW] and t[VIEW].name == (L.CAM_MY_VIEW or "My view") then
        t[VIEW].name = L.CAM_DEFAULT_NAME or "Storytale"
    end
    DialogueWheelE_CamMigrated = 2
    if DialogueWheelE_CamViewActive and not t[DialogueWheelE_CamViewActive] then DialogueWheelE_CamViewActive = nil end
    return t
end
function DWE.CamViewNames()
    local t, list = Views(), {}
    for _, s in ipairs(DWE.CAM_SLOTS) do if t[s] then list[#list + 1] = s end end
    return list
end
function DWE.CamFreeSlot()
    local t = Views()
    for _, s in ipairs(DWE.CAM_SLOTS) do if not t[s] then return s end end
end
function DWE.CamViewLabel(s)
    local v = s and Views()[s]
    return v and v.name or (L.CAM_NO_VIEW or "none")
end
function DWE.CamViewData(s) return s and Views()[s] end
DWE.CamViewMigrate = Views
-- La vue choisie devient celle des conversations (son emplacement, et nos reglages).
function DWE.CamViewUse(s)
    local v = DWE.CamViewData(s)
    if not v then return end
    DialogueWheelE_CamViewActive = s
    DialogueWheelE_ConvCamShoulder = (tonumber(v.side) or 0) ~= 0 and v.side or nil
    DialogueWheelE_ConvCamHeight = v.height
    DialogueWheelE_ConvCamFov = v.fov
    DialogueWheelE_ConvCamFocus = v.focus and true or nil
    DialogueWheelE_ConvCamNpcRel = tonumber(v.npcRel)
    DialogueWheelE_ConvCamSaved = true
    DialogueWheelE_ConvCam = true
    if DWE.ConvCamFocusSync then DWE.ConvCamFocusSync() end
end
-- Camera du moment gardee dans l'emplacement s, sous un nom.
function DWE.CamViewStore(s, name, st)
    if not s then return end
    pcall(SaveView, s)
    local okZ, zd = pcall(GetCameraZoom)
    -- (zd : distance de la vue, pour faire arriver la distance avec l'angle ; l'ancien champ
    -- "dist", appris pendant les conversations, pouvait etre faux : ignore, 07/12)
    Views()[s] = { name = (type(name) == "string" and name ~= "") and name or (L.CAM_MY_VIEW or "My view"),
        side = st.side, height = st.height, fov = st.fov, focus = st.focus and true or nil, npcRel = st.npcRel,
        zd = okZ and tonumber(zd) or nil }
    DWE.CamViewUse(s)
end
function DWE.CamViewDelete(s)
    local t = Views()
    if not (s and t[s]) then return end
    t[s] = nil
    if ResetView then pcall(ResetView, s) end -- (l'emplacement redevient celui du jeu)
    if DialogueWheelE_CamViewActive == s then
        DialogueWheelE_CamViewActive = nil
        local first = DWE.CamViewNames()[1]
        if first then DWE.CamViewUse(first)
        else DialogueWheelE_ConvCamSaved = nil; DialogueWheelE_ConvCam = nil end
    end
end
local function ActiveSlot()
    local t = Views() -- (d'abord : peut reprendre une vue du format d'avant)
    local s = DialogueWheelE_CamViewActive
    if s and t[s] then return s end
end
-- Option cochee sans vue : le reglage s'ouvre sur le cadrage fourni avec l'addon.
function DWE.CamApplyDefault()
    if ActiveSlot() then DWE.CamViewUse(ActiveSlot()) return end
    -- (la vue Storytale fournie, posee pour le cote de la roue ; sinon le reglage s'ouvre)
    if DWE.CamBuildDefault and DWE.CamBuildDefault() then return end
    if DWE.CamSetupStart then DWE.CamSetupStart() end
end
function DWE.ConvCamOn()
    return DialogueWheelE_ConvCam == true and SetView ~= nil and ActiveSlot() ~= nil
end
-- Manette : le jeu tourne le personnage avec la camera (GamePadTurnWithCamera). Quand une vue
-- enregistree tourne la camera, le personnage suivait, la vue (relative a lui) repartait : la
-- camera tournoyait en fermant la conversation (video du 01/12). Coupe le temps de la vue et du
-- retour, puis remis comme le joueur l'avait.
local function TurnHold(on)
    if not (SetCVar and Has("GamePadTurnWithCamera")) then return end
    if on then
        if cam.turnSaved == nil and CVarNum("GamePadEnable") == 1 then
            cam.turnSaved = CVarNum("GamePadTurnWithCamera")
            DWE.CamRemember("GamePadTurnWithCamera", 0)
            pcall(SetCVar, "GamePadTurnWithCamera", "0")
        end
    elseif cam.turnSaved ~= nil then
        pcall(SetCVar, "GamePadTurnWithCamera", tostring(cam.turnSaved))
        if type(DialogueWheelE_CamOrig) == "table" then DialogueWheelE_CamOrig.GamePadTurnWithCamera = nil end
        cam.turnSaved = nil
    end
end
local FOV_LIMIT = 90
local function Apply()
    if cam.on then return end
    local s = ActiveSlot()
    if not s then return end
    cam.on = true
    TurnHold(true)
    -- Reparler au PNJ pendant que la camera revient : elle est a mi-chemin. La garder comme "camera
    -- du joueur" la faisait revenir ensuite, de travers (saut de 45 degres, Nearyn 06/12). On
    -- garde alors la camera du joueur deja enregistree (et sa distance).
    local returning = cam.backUntil and GetTime and GetTime() < cam.backUntil
    if not returning then
        do local okZ, z = pcall(GetCameraZoom); cam.zoom0 = okZ and tonumber(z) or nil end
    end
    -- (PNJ plus haut ou plus bas que le joueur, voir HeightCam.lua)
    local hc = DWE.HeightCompensation and DWE.HeightCompensation()
    if not returning then pcall(SaveView, BACK) end
    -- Reglages (cote, hauteur, champ, suivi du PNJ) poses AVANT de passer a la vue : la camera
    -- arrive d'un coup au cadrage final, au lieu de couper vers la vue puis de se recaler vers le
    -- PNJ un instant plus tard (vu le 02/12, PNJ perche sur une caisse).
    -- Cadrage garde par rapport au PNJ, pas a l'orientation du personnage (Nearyn 06/12 : il
    -- changeait selon la position du joueur, et "tourner vers le PNJ" s'en ecartait) : la
    -- camera tourne de l'ecart entre la direction du PNJ maintenant et celle du reglage. Dans ce
    -- cas, le "tourner vers le PNJ" du jeu est laisse de cote (il recentrerait le PNJ).
    cam.turn = nil
    -- COUPE (06/12) : en jeu, la camera de conversation explosait et le personnage marchait de
    -- travers ensuite (FlipCameraYaw laisse un decalage, comme pour le clic gauche). Garde pour plus tard.
    if DWE.camNpcTurnOn and DWE.NpcBearing and FlipCameraYaw then
        local okB, rel = pcall(DWE.NpcBearing, "npc")
        if okB and type(rel) == "number" then
            local d = math.deg(rel) - (tonumber(DialogueWheelE_ConvCamNpcRel) or 0)
            d = (d + 180) % 360 - 180
            if math.abs(d) <= 150 then cam.turn = d end
        end
    end
    local c = Saved()
    if hc and hc.fov then
        c.fov = math.min(FOV_LIMIT, (tonumber(c.fov) or CVarNum("cameraFov") or 72) + hc.fov)
    end
    -- Entree en glissant, comme le retour (video du 07/12 : l'entree etait une coupure nette). Le
    -- jeu ne prend le "fondu des vues" qu'a l'image suivante (07/12 : l'angle coupait encore a
    -- l'entree, alors que le retour, le fondu deja pose, glissait) : tout part une image apres.
    local function Go()
        if not cam.on or cam.setup then return end
        -- Reparler pendant que la camera revient : les reglages sont a mi-chemin. On garde comme
        -- "reglages du joueur" ceux que le retour visait ; avant, les valeurs a mi-chemin etaient
        -- gardees, et le retour suivant s'y arretait (camera decalee et dynamique jusqu'au
        -- /reload, journal de Nearyn du 07/12).
        cam.pending = nil
        if popper:IsShown() and not popper.entering then
            local pv = {}
            for k, v in pairs(popper.to or {}) do pv[k] = v end
            for k, v in pairs(popper.later or {}) do pv[k] = v end
            if popper.padBack then pv.test_cameraDynamicPitchBaseFovPad = popper.padBack end
            cam.pending = pv
            -- (le retour s'arrete la ; l'entree glisse depuis les reglages du moment)
            popper.padBack, popper.later, popper.to, popper.from = nil, {}, {}, {}
            popper:Hide()
        end
        local okZ0, z0 = pcall(GetCameraZoom)
        -- Distance : la cible est connue (celle de la vue, apprise a la conversation d'avant), pas lue
        -- juste apres SetView, qui rend encore l'ancienne distance (video du 07/12).
        -- (distance gardee a l'enregistrement de la vue ; la vue fournie : la sienne)
        local v = DWE.CamViewData(s)
        local target = v and tonumber(v.zd) or (s == VIEW and DWE.CONV_CAM_DEFAULT.dist) or nil
        if target and hc and hc.zoom then target = target + hc.zoom end
        cam.moveT = DWE.CamMoveTime(okZ0 and target and (z0 - target) or 0)
        cam.entering = true
        Push(c)
        cam.entering = nil
        cam.pending = nil
        DWE.ConvCamFocusSync()
        pcall(SetView, s)
        if okZ0 and DWE.CamZoomSync then DWE.CamZoomSync(z0, target) end
        DWE.CamBackLogStart("in")
        if cam.turn and math.abs(cam.turn) > 2 then pcall(FlipCameraYaw, (DWE.CAM_TURN_SIGN or 1) * cam.turn) end
        -- Recul pour la hauteur donne dans le meme mouvement que la vue (avant : 0,8 s plus tard).
        -- /storytale recul <s> pour essayer un delai en jeu.
        local delay = DWE.heightZoomDelay or 0
        if hc and hc.zoom and CameraZoomOut and delay <= 0 then pcall(CameraZoomOut, hc.zoom) end
        if hc and hc.zoom and CameraZoomOut and delay > 0 and C_Timer and C_Timer.After then
            C_Timer.After(delay, function()
                if cam.on then pcall(CameraZoomOut, hc.zoom) end
            end)
        end
    end
    -- Le jeu ne fait glisser que d'une vue posee a une autre : une camera bougee a la souris
    -- passait d'un coup a la vue de conversation (test du 07/12 : coupure avec et sans la camera
    -- dynamique, avec et sans "tourner vers le PNJ" ; le retour, lui, part d'une vue posee et
    -- glisse). On pose d'abord la camera du joueur comme vue (elle ne bouge pas : c'est la meme),
    -- puis la vue de conversation part a l'image suivante.
    local changed = DWE.CamBlendOn()
    local anchored = false
    if not returning then anchored = pcall(SetView, BACK) end
    if (changed or anchored) and C_Timer and C_Timer.After then C_Timer.After(0, Go) else Go() end
end
-- Journal du retour (06/12, pour mesurer le "deux temps" : l'angle, puis un recul) : distance et
-- champ de vision toutes les 0,05 s pendant 2 s, garde dans DialogueWheelE_CamBackLog (lu apres
-- un /reload). Les 3 derniers retours seulement.
local backLog = CreateFrame("Frame")
backLog:Hide()
backLog:SetScript("OnUpdate", function(self, el)
    self.t = self.t + el
    self.acc = self.acc + el
    if self.acc < 0.05 and self.t < 2 then return end
    self.acc = 0
    local okZ, z = pcall(GetCameraZoom)
    local fov = CVarNum("cameraFov")
    local sh = CVarNum("test_cameraOverShoulder")
    self.rows[#self.rows + 1] = string.format("%.2f dp=%s pad=%s fe=%s fy=%s fp=%s", self.t,
        tostring(CVarNum("test_cameraDynamicPitch")), tostring(CVarNum("test_cameraDynamicPitchBaseFovPad")),
        tostring(CVarNum("test_cameraTargetFocusInteractEnable")), tostring(CVarNum("test_cameraTargetFocusInteractStrengthYaw")),
        tostring(CVarNum("test_cameraTargetFocusInteractStrengthPitch")))
    self.rows[#self.rows + 1] = string.format("%.2f z=%s fov=%s sh=%s", self.t,
        okZ and z and string.format("%.2f", z) or "?", fov and string.format("%.1f", fov) or "?", sh and string.format("%.2f", sh) or "?")
    if self.t >= 2 then self:Hide() end
end)
function DWE.CamBackLogStart(tag)
    if type(DialogueWheelE_CamBackLog) ~= "table" then DialogueWheelE_CamBackLog = {} end
    local rows = { (tag or "back") .. " blend=" .. tostring(CVarNum("cameraViewBlendStyle")) .. " zoom0=" .. tostring(cam.zoom0)
        .. " speed=" .. tostring(CVarNum("cameraZoomSpeed")) .. " base=" .. tostring(cam.zoomSpeed0) .. " target=" .. tostring(cam.zoomTarget) }
    table.insert(DialogueWheelE_CamBackLog, rows)
    while #DialogueWheelE_CamBackLog > 6 do table.remove(DialogueWheelE_CamBackLog, 1) end
    backLog.t, backLog.acc, backLog.rows = 0, 1, rows
    backLog:Show()
end
-- Vitesse du zoom pendant un changement de vue : la distance arrive avec l'angle (duree du
-- fondu, DWE.CAM_BLEND_TIME), puis la vitesse du joueur revient.
local function ZoomSync(fromZ, toZ)
    cam.zoomTarget = toZ
    if not tonumber(toZ) then
        local okZ, z = pcall(GetCameraZoom)
        toZ = okZ and z or nil
    end
    if not (tonumber(toZ) and tonumber(fromZ) and SetCVar) then return end
    local d = math.abs(toZ - fromZ)
    if d < 0.2 then return end
    local base = cam.zoomSpeed0 or CVarNum("cameraZoomSpeed")
    if not base then return end
    local speed = math.min(50, math.max(base, d / (DWE.CAM_BLEND_TIME or 0.6)))
    if speed <= base then return end
    cam.zoomSpeed0 = base
    DWE.CamRemember("cameraZoomSpeed", speed) -- (rendue au chargement si le jeu se ferme avant)
    pcall(SetCVar, "cameraZoomSpeed", tostring(speed))
    cam.zoomTok = (cam.zoomTok or 0) + 1
    local tok = cam.zoomTok
    if C_Timer and C_Timer.After then
        C_Timer.After(1.4, function()
            if tok ~= cam.zoomTok or not cam.zoomSpeed0 then return end
            pcall(SetCVar, "cameraZoomSpeed", tostring(cam.zoomSpeed0))
            cam.zoomSpeed0 = nil
            if type(DialogueWheelE_CamOrig) == "table" then DialogueWheelE_CamOrig.cameraZoomSpeed = nil end
        end)
    end
end
DWE.CamZoomSync = ZoomSync

-- Retour a la camera du joueur. Une vue enregistree active coupe le suivi de la camera du jeu
-- (le personnage parait de travers et la camera ne suit plus ses deplacements, vu le 01/12) :
-- une fois la camera revenue, l'emplacement 4 est remis a zero, le jeu reprend son suivi normal.
-- Fondu des vues pendant nos changements de vue (entree et retour), puis le reglage du joueur.
function DWE.CamBlendOn()
    if not SetCVar then return end
    local b = CVarNum("cameraViewBlendStyle")
    if b ~= 1 then
        if cam.blend0 == nil then cam.blend0 = b; DWE.CamRemember("cameraViewBlendStyle", 1) end
        pcall(SetCVar, "cameraViewBlendStyle", "1")
        return true
    end
end
function DWE.CamBlendOff()
    if cam.blend0 == nil or not SetCVar then return end
    pcall(SetCVar, "cameraViewBlendStyle", tostring(cam.blend0))
    cam.blend0 = nil
    if type(DialogueWheelE_CamOrig) == "table" then DialogueWheelE_CamOrig.cameraViewBlendStyle = nil end
end
local function BackToPlayer()
    -- Manette : la camera gardee au debut pouvait etre de face (01/12), et le retour instantane
    -- faisait une coupure. Ici : la vue 4 remise a zero (la camera du jeu, derriere le personnage),
    -- puis le jeu y glisse doucement ; la distance d'avant revient en douceur (zoom du jeu).
    -- (version d'avant : glissement des vues coupe, a rendre au joueur)

    -- Retour en un seul mouvement a la camera du joueur d'avant la conversation (vue 4, gardee
    -- au debut : orientation et distance comprises), en glissant. (06/12 : avant, a la manette,
    -- la vue 4 etait d'abord remise a zero, camera par defaut, puis la distance corrigee 0,6 s
    -- plus tard : deux temps, et pas la camera du joueur.)
    DWE.CamBlendOn()
    local okZ0, z0 = pcall(GetCameraZoom)
    pcall(SetView, BACK)
    -- (cible connue : la distance du joueur gardee a l'entree)
    if okZ0 then ZoomSync(z0, cam.zoom0) end
    DWE.CamBackLogStart("back")
    cam.backT = (cam.backT or 0) + 1
    cam.backUntil = GetTime and (GetTime() + 1.5) or nil
    local id = cam.backT
    local function Free()
        if id ~= cam.backT or cam.on or cam.setup then return end
        DWE.CamBlendOff()
        -- (plus de ResetView(BACK) ici : la vue en cours etant BACK, le jeu y sautait, a sa
        -- position par defaut vue d'en haut, d'un coup, apres le retour en douceur ; video du 06/12)
        TurnHold(false)
    end
    if C_Timer and C_Timer.After then C_Timer.After(1.4, Free) else Free() end
end
DWE.CamBackToPlayer = BackToPlayer
local function Restore()
    if not cam.on then return end
    cam.on = false
    cam.turn = nil
    local okZ, z = pcall(GetCameraZoom)
    local T = DWE.CamMoveTime(okZ and cam.zoom0 and (z - cam.zoom0) or 0)
    BackToPlayer()
    PopSmooth(T)
    if DWE.ConvCamFocusSync then DWE.ConvCamFocusSync() end
end
DWE.ConvCamRestore = Restore
-- Camera de conversation en place (pas l'ecran de reglage) : la roue et la bulle y ont leur propre
-- ecart (DialogueWheelE_CamOff, voir Storytale_Core).
function DWE.CamConvActive() return (cam.on and not cam.setup) and true or false end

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
        local t0 = GetTime and GetTime() or 0
        cam.leaveAt = t0 + 0.35
        local function Check()
            if not cam.leaveAt then return end
            local now = GetTime and GetTime() or 0
            if now < cam.leaveAt then
                if C_Timer and C_Timer.After then C_Timer.After(0.1, Check) end
                return
            end
            -- Encore "en conversation" (la bulle du PNJ finit de s'effacer...) : on revoit un peu
            -- plus tard. Avant, on abandonnait ici, et si plus rien ne relancait la verification,
            -- la camera restait sur la vue de conversation jusqu'au /reload (Nearyn 07/12). Au
            -- plus 5 s sans roue ni replique : retour quoi qu'il arrive.
            local still = DWE.ConvTalking and DWE.ConvTalking()
            local wheelOrText = (DWE.choiceBox and DWE.choiceBox:IsShown()) or (DWE.textBox and DWE.textBox:IsShown())
            if still and DWE.ConvCamOn() and (wheelOrText or now - t0 < 5) then
                cam.leaveAt = now + 0.2
                if C_Timer and C_Timer.After then C_Timer.After(0.1, Check) end
                return
            end
            cam.leaveAt = nil
            if wheelOrText and DWE.ConvCamOn() then return end
            Restore()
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
-- Fin du reglage : plus rien ne fait tourner la camera (touche ou stick tenus au moment de
-- fermer : la camera continuait de tourner toute seule ensuite, jusqu'au /reload).
function DWE.CamStopMoves()
    if over then Tilt(nil) end
    DWE.CamPadLook(0, 0)
    for _, d in ipairs({ "Up", "Down", "Left", "Right" }) do
        local f = _G["MoveView" .. d .. "Stop"]
        if f then pcall(f) end
    end
end
local PAD_HOLD = { PADDLEFT = "left", PADDRIGHT = "right", PADDUP = "up", PADDDOWN = "down",
    PADLSHOULDER = "narrow", PADRSHOULDER = "wide", PADLTRIGGER = "zin", PADRTRIGGER = "zout" }
-- (Carre / X : la vue par defaut, seule remise a zero ; L3 n'est plus pris)
local PAD_PRESS = { PAD1 = "save", PAD2 = "cancel", PAD3 = "default", PAD4 = "focus", PADSOCIAL = "next", PADBACK = "next",
    PADRSTICK = "saveas" }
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
    -- (icones des boutons de la manette branchee, comme partout ailleurs dans Storytale ; les
    -- boutons du bas et la case montrent deja les leurs : pas repetes ici)
    local padT = (L.CAM_PAD or "Gamepad\nRight stick: turn the camera\n{LT} – {RT}: closer / further\n{LB} – {RB}: narrower / wider view")
        .. "\n{SHARE}" .. (L.CAM_PAD_NEXT or ": next view")
    f.padT = padT
    f.padHelp:SetText(DWE.PadText and DWE.PadText(padT) or padT)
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
    f.cbText = cbText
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
    f.axes = pad
    -- Valeurs, sous le carre.
    f.state = Text(14, 1, 0.82, 0.35, "LEFT")
    f.state:SetPoint("TOPLEFT", pad, "BOTTOMLEFT", 0, -14)
    -- Mode manette du jeu actif : il n'applique pas le decalage ni la hauteur (verifie le 01/12) ;
    -- on le dit sous les valeurs.
    f.padNote = Text(12, 1, 0.55, 0.45, "LEFT")
    f.padNote:SetPoint("TOPLEFT", f.state, "BOTTOMLEFT", 0, -8)
    f.padNote:SetPoint("RIGHT", f, "RIGHT", -24, 0) -- (renvoi a la ligne avant le bord de l'ecran)
    f.padNote:SetText(L.CAM_PAD_NOSIDE or "Gamepad mode is on: the game ignores left / right and height.")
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
        b.fs, b.kb = fs, label
        return b
    end
    -- Icones de la manette au niveau du texte (le jeu les pose plus haut que la ligne, 01/12).
    local function Lower(t, dy)
        return (t:gsub("|A:([^:|]+):(%d+):(%d+)|a", "|A:%1:%2:%3:0:" .. dy .. "|a"))
    end
    DWE.CamIconLower = Lower
    -- Texte d'un bouton : avec la touche clavier, ou avec l'icone du bouton de la manette.
    local function ButtonMode(b, pad, padKey)
        local t = b.kb
        if pad then
            t = t:gsub("%s*%b()%s*$", "")
            local icon = padKey and DWE.PadKeyText and DWE.PadKeyText(padKey)
            if icon then t = t .. "  " .. icon end
        end
        b.fs:SetText(Lower(t, -10))
        b:SetSize((b.fs:GetStringWidth() or 120) + 24, 32)
    end
    local save = KeyButton(L.CAM_SAVE or "Save this view (Enter)", function() DWE.CamSetupEnd(true) end)
    save:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -30, 56)
    local cancel = KeyButton(L.CAM_CANCEL or "Cancel (Esc)", function() DWE.CamSetupEnd(false) end)
    cancel:SetPoint("BOTTOMLEFT", f, "BOTTOM", 30, 56)
    -- A gauche, au milieu : les vues du joueur ; un clic en charge une (on la voit tout de suite).
    f.viewsT = Text(15, 1, 0.82, 0.35, "LEFT")
    f.viewsT:SetPoint("LEFT", f, "LEFT", 60, 120)
    f.viewsT:SetText(L.CAM_VIEWS or "Views")
    -- (emplacements du jeu partages : dit une fois, en petit, sous la liste)
    f.slotsNote = Text(12, 0.75, 0.75, 0.75, "LEFT")
    f.slotsNote:SetPoint("TOPLEFT", f.viewsT, "BOTTOMLEFT", 0, -6 - 3 * 24 - 8)
    f.slotsNote:SetWidth(260)
    f.slotsNote:SetText(L.CAM_SLOTS_NOTE or "Uses the game's saved view slots 2, 3 and 5.")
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
    -- Aides et boutons selon l'appareil utilise en dernier (comme le reste de Storytale) : a la
    -- manette, ses aides et ses icones ; au clavier ou a la souris, les leurs.
    function f.SetPadMode(self, pad)
        self.padMode = pad
        -- Decalage et hauteur grises seulement quand on se sert vraiment de la manette, en mode
        -- manette du jeu (qui les ignore alors) ; jamais a la souris ou au clavier (01/12).
        local off = pad and CVarNum("GamePadEnable") == 1 or false
        self.sideOff = off
        if self.padNote then self.padNote:SetShown(off) end
        if self.axes then
            self.axes:SetAlpha(off and 0.3 or 1)
            if self.axes.EnableMouse then self.axes:EnableMouse(not off) end
        end
        if self.heightSl then
            self.heightSl:SetAlpha(off and 0.3 or 1)
            if self.heightSl.EnableMouse then self.heightSl:EnableMouse(not off) end
        end
        self.padHelp:SetShown(pad)
        self.mouse:SetShown(not pad)
        self.keys:SetShown(not pad)
        ButtonMode(save, pad, "PAD1")
        ButtonMode(cancel, pad, "PAD2")
        ButtonMode(saveAs, pad, "PADRSTICK")
        ButtonMode(def, pad, "PAD3")
        -- (case "tournee vers le PNJ" : sa touche, F ou le bouton Y / Triangle)
        local ft = L.CAM_FOCUS_BOX or "Turn the camera towards the NPC during conversations (F)"
        if pad then
            local icon = DWE.PadKeyText and DWE.PadKeyText("PAD4")
            ft = ft:gsub("%s*%b()%s*$", "") .. (icon and ("  " .. icon) or "")
        end
        self.cbText:SetText(Lower(ft, -10))
        -- (a la manette, pas de clic droit : on parle au PNJ avec son bouton habituel)
        if not self.hintFull then
            self.hint:SetText(pad and (L.CAM_HINT_PAD or "Talk to an NPC to frame a real conversation.")
                or (L.CAM_HINT or "Right-click an NPC to frame a real conversation."))
        end
        if pad and self.padT and DWE.PadText then self.padHelp:SetText(Lower(DWE.PadText(self.padT), -12)) end
    end
    def:SetPoint("BOTTOM", f, "BOTTOM", 0, 20)
    f.defBtn = def
    -- Clavier : pris au jeu pendant le reglage (le personnage ne bouge pas).
    f.held = {}
    f:EnableKeyboard(true)
    if f.SetPropagateKeyboardInput then pcall(f.SetPropagateKeyboardInput, f, false) end
    f:SetScript("OnKeyDown", function(self, key)
        -- (les boutons de la manette arrivent aussi ici, nommes PAD... : ils gardent le mode manette)
        if type(key) == "string" and key:find("^PAD") then
            DWE.padUsed, DWE.padActive, DWE.padUsedAt = true, true, GetTime and GetTime() or 0
            self.inputPad = true
        elseif not self.fromPad then DWE.padUsed, DWE.padActive = false, nil; self.inputPad = false end
        if self.nameBox:HasFocus() then return end
        if key == "ESCAPE" then DWE.CamSetupEnd(false) return end
        if key == "ENTER" then DWE.CamSetupEnd(true) return end
        -- (lu avant nos raccourcis de manette : une fois poses, le jeu ne renvoie plus que les notres)
        local okA, act = pcall(GetBindingAction, key, true)
        local talkKey = (self.talkKeys and self.talkKeys[key]) or (okA and type(act) == "string" and act:find("INTERACT") ~= nil)
            -- (boutons de manette dont le reglage ne se sert pas : laisses au jeu)
            or (type(key) == "string" and key:find("^PAD") and not PAD_HOLD[key] and not PAD_PRESS[key])
        if (key == "PRINTSCREEN" or talkKey) and self.SetPropagateKeyboardInput then
            -- (capture d'ecran, et la touche ou le bouton pour parler aux PNJ : laisses au jeu)
            pcall(self.SetPropagateKeyboardInput, self, true)
            if C_Timer and C_Timer.After then C_Timer.After(0, function() pcall(self.SetPropagateKeyboardInput, self, false) end) end
            return
        end
        if key == "F" and self.focusCb:IsShown() then
            self.focus = not self.focus; self.focusCb:SetChecked(self.focus)
            DWE.ConvCamFocusSync(self.focus); Live(); Status() return
        end
        if key == "BACKSPACE" then DWE.CamSetupDefault() return end
        if key == "R" then DWE.CamSetupDefault() return end
        local dir = KEYS[key] or FOV_KEYS[key]
        if dir then self.held[dir] = true end
    end)
    f:SetScript("OnKeyUp", function(self, key)
        local dir = KEYS[key] or FOV_KEYS[key]
        if dir then self.held[dir] = nil end
    end)
    f:SetScript("OnUpdate", function(self, el)
        -- Appareil du moment, suivi ici seulement (le jeu, en mode manette, rebasculait sans cesse
        -- entre les deux et les aides clignotaient, 01/12) : touche ou clic -> clavier / souris ;
        -- bouton ou stick franchement pousse -> manette ; souris deplacee nettement -> souris.
        do
            local okC, cx, cy = pcall(GetCursorPosition)
            if okC and cx then
                if self.curX and (math.abs(cx - self.curX) + math.abs(cy - self.curY)) > 40 then self.inputPad = false end
                self.curX, self.curY = cx, cy
            end
        end
        local pad = self.padOn and self.inputPad and true or false
        if pad ~= self.padMode then self:SetPadMode(pad) end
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
        -- (mode manette du jeu : decalage et hauteur ignores par le jeu, on ne les change pas)
        if self.sideOff then dx, dy = 0, 0 end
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
    -- (clic de souris pendant le reglage : retour aux aides clavier / souris)
    do
        local m = CreateFrame("Frame", nil, f)
        pcall(m.RegisterEvent, m, "GLOBAL_MOUSE_DOWN")
        m:SetScript("OnEvent", function() f.inputPad = false end)
    end
    -- (le client doit connaitre ce script : sinon SetScript leve une erreur)
    if f.EnableGamePadStick and f.HasScript and f:HasScript("OnGamePadStick") then
        f:SetScript("OnGamePadStick", function(self, stick, x, y)
            -- (un stick pousse : on est a la manette, ses aides reviennent)
            -- (seulement les vrais sticks, franchement pousses : le jeu envoie aussi un stick
            -- "curseur" qui suit la souris)
            local real = stick == "Camera" or stick == "Right" or stick == "Movement" or stick == "Left"
            if real and (math.abs(x or 0) > 0.5 or math.abs(y or 0) > 0.5) then
                DWE.padUsed, DWE.padActive, DWE.padUsedAt = true, true, GetTime and GetTime() or 0
                self.inputPad = true
            end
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

-- Boutons de la manette pendant le reglage : par des raccourcis prioritaires (comme la roue en
-- conversation), un cadre seul ne recevait pas la croix (gauche / droite et hauteur sans effet a la
-- manette, vu le 01/12). Tenus : appui et relachement ; Share / Vue : vue suivante.
local padBtns = {}
local function PadButton(key)
    if padBtns[key] then return padBtns[key] end
    local b = CreateFrame("Button", "StorytaleCamPad" .. key, UIParent)
    b:RegisterForClicks("AnyDown", "AnyUp")
    b:SetScript("OnClick", function(_, _, down)
        if not (cam.setup and over) then return end
        DWE.padUsed, DWE.padActive, DWE.padUsedAt = true, true, GetTime and GetTime() or 0
        over.inputPad = true
        local hold = PAD_HOLD[key]
        if hold then over.held[hold] = down and true or nil return end
        if not down then return end
        local act = PAD_PRESS[key]
        if act == "save" then DWE.CamSetupEnd(true)
        elseif act == "cancel" then DWE.CamSetupEnd(false)
        elseif act == "focus" then over.fromPad = true; over:GetScript("OnKeyDown")(over, "F"); over.fromPad = nil
        elseif act == "default" then DWE.CamSetupDefault()
        elseif act == "saveas" then
            -- (a la manette, pas de nom a taper : "Vue 3", renommable plus tard au clavier)
            local slot = DWE.CamFreeSlot()
            if slot then DWE.CamSetupEnd(true, string.format(L.CAM_AUTO_NAME or "View %d", slot))
            else DWE.CamSetupEnd(true, "") end
        elseif act == "next" then
            local list = DWE.CamViewNames()
            if #list > 0 then
                local nextOne = list[1]
                for i, n in ipairs(list) do if n == over.loadedView then nextOne = list[i % #list + 1] end end
                DWE.CamSetupLoad(nextOne)
            end
        end
    end)
    padBtns[key] = b
    return b
end
local function PadBind(on)
    if not over or (InCombatLockdown and InCombatLockdown()) or not SetOverrideBindingClick then return end
    ClearOverrideBindings(over)
    if not on then return end
    -- (le bouton qui parle aux PNJ reste au jeu : on doit pouvoir lancer une vraie conversation
    -- depuis le reglage, seule facon de voir le decalage et la hauteur en mode manette)
    -- (tout bouton dont l'action du jeu sert a interagir, quel que soit son nom exact)
    local keep = {}
    local function IsTalk(k)
        local okA, act = pcall(GetBindingAction, k, true)
        return okA and type(act) == "string" and act:find("INTERACT") ~= nil
    end
    for k in pairs(PAD_HOLD) do if IsTalk(k) then keep[k] = true end end
    for k in pairs(PAD_PRESS) do if IsTalk(k) then keep[k] = true end end
    over.talkKeys = keep
    for k in pairs(PAD_HOLD) do if not keep[k] then SetOverrideBindingClick(over, true, k, PadButton(k):GetName()) end end
    for k in pairs(PAD_PRESS) do if not keep[k] then SetOverrideBindingClick(over, true, k, PadButton(k):GetName()) end end
    -- (enregistrer garde un bouton si A / Croix sert a parler : Start / Options)
    if keep.PAD1 then SetOverrideBindingClick(over, true, "PADFORWARD", PadButton("PAD1"):GetName()) end
end

function DWE.CamSetupStart(withDefault)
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
    -- (R : meme chose que Vue par defaut, le bouton du bas le montre)
    table.remove(lines)
    if Has("cameraFov") then lines[#lines + 1] = L.CAM_FOV_KEYS or "Page Up / Page Down: narrower / wider view" end
    table.remove(lines, 4) -- (F : la case a cocher au centre le montre)
    if not Has("test_cameraOverShoulder") then table.remove(lines, 2) end
    over.keys:SetText(table.concat(lines, "\n"))
    if cam.on then Restore() end
    cam.setup = true
    TurnHold(true)
    -- (camera du joueur gardee : elle revient a la fin du reglage ; sa distance aussi, au cas
    -- ou l'emplacement 4 sert a poser le cadrage par defaut)
    pcall(SaveView, BACK)
    local okZ, z = pcall(GetCameraZoom)
    cam.startZoom = okZ and tonumber(z) or nil
    cam.zoom0 = cam.startZoom
    cam.backLost = nil
    DWE.CamViewMigrate()
    -- (on part de la vue des conversations, s'il y en a une)
    local act = ActiveSlot()
    if act and SetView then pcall(SetView, act) end
    local c = Saved()
    over.side, over.focus, over.fov = tonumber(c.side) or 0, c.focus and true or false, tonumber(c.fov)
    over.held = {}
    over.loadedView = act
    DWE.CamSetupViews()
    over.nameBox:Hide()
    over.hintFull = nil
    over.hint:SetText(L.CAM_HINT or "Right-click an NPC to frame a real conversation.")
    over.hint:SetTextColor(1, 0.82, 0.35)
    over.focusCb:SetChecked(over.focus)
    over.height = tonumber(c.height)
    over.heightSl:SetShown(Has("test_cameraDynamicPitchBaseFovPad"))
    -- Manette branchee et activee : ses commandes, au-dessus de celles de la souris.
    local gp = rawget(_G, "C_GamePad")
    local padOn = DialogueWheelE_GamePad ~= false and gp and gp.GetAllDeviceIDs and #(gp.GetAllDeviceIDs() or {}) > 0
    over.padOn = padOn and true or false
    -- (decalage et hauteur : grises seulement a la manette, voir SetPadMode)
    over.inputPad = DWE.PadInUse and DWE.PadInUse() and true or false
    over.curX = nil
    over:SetPadMode(over.padOn and over.inputPad and true or false)
    if padOn and over.EnableGamePadStick then pcall(over.EnableGamePadStick, over, true) end
    if padOn then PadBind(true) end
    over.focusCb:SetShown(Has("test_cameraTargetFocusInteractEnable"))
    DWE.ConvCamFocusSync(over.focus)
    Live()
    Status()
    cam.reopen = DWE.OptionsWindowShown and DWE.OptionsWindowShown()
    if DWE.CloseOptionsWindow then DWE.CloseOptionsWindow() end
    -- L'interface s'efface (comme Alt+Z), le cadre de la camera se voit en entier.
    -- (cachee pour de vrai, comme Alt+Z : transparente, elle restait cliquable, une potion bue en
    -- cliquant dans le reglage, 01/12)
    cam.uiHidden = UIParent and UIParent:IsShown() and pcall(UIParent.Hide, UIParent) or nil
    -- (et ce qui ne suit pas l'interface : noms, icones de la mini-carte... comme en dialogue)
    DWE.camSetupActive = true
    if DWE.UpdateCinemaBars then DWE.UpdateCinemaBars() end
    over:Show()
    if withDefault then DWE.CamSetupDefault() end
end

-- Plus d'emplacement libre (3 vues) : le reglage le dit et reste ouvert.
local function Full()
    if not (over and over.hint) then return end
    over.hintFull = true
    over.hint:SetText(L.CAM_VIEWS_FULL or "3 views at most: delete one first, or load one and save over it.")
    over.hint:SetTextColor(1, 0.45, 0.35)
    over.hint:Show()
end
function DWE.CamSetupAskName()
    if not (cam.setup and over) then return end
    if not DWE.CamFreeSlot() then Full() return end
    over.held = {}
    local cur = over.loadedView and DWE.CamViewData(over.loadedView)
    over.nameBox:SetText(cur and cur.name or "")
    over.nameBox:Show()
    over.nameBox:SetFocus()
    over.nameBox:HighlightText()
end
-- Charger une vue pendant le reglage (on la voit ; Echap rend la vue d'avant).
function DWE.CamSetupLoad(n)
    if not (cam.setup and over) then return end
    local v = DWE.CamViewData(n)
    if not v then return end
    pcall(SetView, n)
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
    -- Les 3 emplacements, toujours dans le meme ordre : chacun dit quelle vue du jeu il occupe,
    -- les libres aussi (grises, rien a charger).
    for i, n in ipairs(DWE.CAM_SLOTS) do
        local used = DWE.CamViewData(n) ~= nil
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
        local on = used and (n == cur)
        local slot = string.format(L.CAM_SLOT or "game view %d", n)
        b.fs:SetText((on and "• " or "   ") .. (used and (DWE.CamViewLabel(n) .. "  |cffa0a0a0(" .. slot .. ")|r")
            or ("|cff8c8c8c" .. (L.CAM_SLOT_FREE or "free") .. " (" .. slot .. ")|r")))
        b.r, b.g, b.b = on and 1 or 0.92, on and 0.82 or 0.92, on and 0.35 or 0.92
        b.fs:SetTextColor(b.r, b.g, b.b)
        b:SetSize((b.fs:GetStringWidth() or 100) + 10, 22)
        b:SetScript("OnClick", used and function() DWE.CamSetupLoad(n) end or nil)
        b:SetScript("OnEnter", used and function(self) self.fs:SetTextColor(1, 0.82, 0.35) end or nil)
        b:Show()
    end
end
-- Cadrage fourni avec l'addon, pose pas a pas : camera remise a sa place de depart (emplacement
-- 4 remis a zero), tournee de l'angle exact, zoom a la distance exacte, puis inclinee le temps
-- qu'il faut a vitesse connue. Ensuite le joueur l'ajuste et l'enregistre.
local place = CreateFrame("Frame")
place:Hide()
DWE.camPlace = place
local PITCH_RATE = 0.1 -- (vitesse d'inclinaison, fraction de cameraPitchMoveSpeed : lent = precis)
place:SetScript("OnUpdate", function(self, el)
    self.t = (self.t or 0) + el
    if self.step == "wait" and self.t >= 0.8 then
        local d = DWE.CONV_CAM_DEFAULT
        -- (roue a gauche : cadrage en miroir, l'angle de l'autre cote)
        local yaw = (self.mirror and -1 or 1) * d.yaw
        if FlipCameraYaw then pcall(FlipCameraYaw, yaw) end
        local okZ, z = pcall(GetCameraZoom)
        z = okZ and tonumber(z)
        if z then
            if d.dist > z and CameraZoomOut then pcall(CameraZoomOut, d.dist - z)
            elseif d.dist < z and CameraZoomIn then pcall(CameraZoomIn, z - d.dist) end
        end
        local p0 = DWE.CAM_RESET_PITCH
        local speed = (CVarNum("cameraPitchMoveSpeed") or 90) * PITCH_RATE
        if p0 and speed > 0 and math.abs(d.pitch - p0) > 0.05 and MoveViewDownStart then
            self.dir = d.pitch > p0 and "Up" or "Down" -- (MoveViewUp releve l'inclinaison, vu en jeu le 01/12)
            self.dur = math.abs(d.pitch - p0) / speed
            pcall(_G["MoveView" .. self.dir .. "Start"], PITCH_RATE)
            self.step, self.t = "pitch", 0
        else
            self.step = nil; self:Hide()
            if self.onDone then local f = self.onDone; self.onDone = nil; C_Timer.After(0.2, f) end
        end
    elseif self.step == "pitch" and self.t >= (self.dur or 0) then
        pcall(_G["MoveView" .. self.dir .. "Stop"])
        self.step = nil; self:Hide()
        if self.onDone then local f = self.onDone; self.onDone = nil; C_Timer.After(0.2, f) end
    end
end)
function DWE.CamPlaceDefault(mirror, onDone)
    if not (ResetView and SetView) then return end
    if place.step == "pitch" and place.dir then pcall(_G["MoveView" .. place.dir .. "Stop"]) end
    cam.backLost = true
    pcall(ResetView, BACK)
    pcall(SetView, BACK)
    place.mirror, place.onDone = mirror and true or nil, onDone
    place.step, place.t = "wait", 0
    place:Show()
end
-- Vue "Storytale" fournie avec l'addon (01/12) : posee pas a pas puis gardee dans l'emplacement 5,
-- cadree pour le cote de la roue (le personnage de l'autre cote : roue a gauche = cadrage miroir).
-- Refaite si le joueur change le cote de la roue (seulement cette vue-la, pas les siennes).
function DWE.CamWheelSideTag() return (DWE.WheelLeft and DWE.WheelLeft()) and "left" or "right" end
function DWE.CamBuildDefault(quiet)
    if not (SaveView and SetView and ResetView) or cam.on or cam.setup or cam.building then return false end
    if InCombatLockdown and InCombatLockdown() then return false end
    local t = Views()
    if t[VIEW] and not t[VIEW].auto then
        -- (l'emplacement 5 est pris par une vue du joueur : on en prend un autre libre, sinon rien)
        local free = DWE.CamFreeSlot()
        if not free then return false end
    end
    local slot = (t[VIEW] and not t[VIEW].auto) and DWE.CamFreeSlot() or VIEW
    local tag = DWE.CamWheelSideTag()
    local okZ, z0 = pcall(GetCameraZoom)
    cam.building = true
    DWE.CamPlaceDefault(tag == "left", function()
        pcall(SaveView, slot)
        local d = DWE.CONV_CAM_DEFAULT
        Views()[slot] = { name = L.CAM_DEFAULT_NAME or "Storytale", side = d.side and math.abs(d.side) or nil,
            height = d.height, fov = d.fov, focus = d.focus and true or nil, auto = tag }
        DWE.CamViewUse(slot)
        -- retour a la camera du joueur : derriere lui, a sa distance d'avant
        pcall(ResetView, BACK)
        pcall(SetView, BACK)
        local okN, z = pcall(GetCameraZoom)
        z0, z = okZ and tonumber(z0), okN and tonumber(z)
        if z0 and z then
            if z0 > z and CameraZoomOut then pcall(CameraZoomOut, z0 - z)
            elseif z0 < z and CameraZoomIn then pcall(CameraZoomIn, z - z0) end
        end
        cam.building = nil
        if not quiet and DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Storytale|r: " .. (L.CAM_DEFAULT_READY or "the Storytale view is ready for your conversations."))
        end
    end)
    return true
end
-- Cote de la roue change : la vue Storytale fournie se refait pour l'autre cote.
function DWE.CamWheelSideChanged()
    local auto
    for _, s in ipairs(DWE.CAM_SLOTS) do
        local w = Views()[s]
        if w and w.auto then auto = w end
    end
    if auto and auto.auto ~= DWE.CamWheelSideTag() then DWE.CamBuildDefault() end
end
-- "Vue par defaut" : la camera et les reglages du jeu par defaut (Blizzard), rien de Storytale :
-- camera remise derriere le personnage, sans decalage, hauteur ni champ de vision changes.
function DWE.CamSetupDefault()
    if not (cam.setup and over) then return end
    if place:IsShown() then
        if place.step == "pitch" and place.dir then pcall(_G["MoveView" .. place.dir .. "Stop"]) end
        place.step = nil; place:Hide()
    end
    DWE.CamStopMoves()
    if ResetView and SetView then
        cam.backLost = true
        pcall(ResetView, BACK)
        pcall(SetView, BACK)
    end
    -- (la case "tournee vers le PNJ" reste comme le joueur l'a mise : c'est un choix a part)
    over.side, over.height, over.fov = 0, nil, nil
    over.loadedView = nil
    Live(); Status()
    DWE.CamSetupViews()
end
function DWE.CamSetupEnd(save, name)
    if not cam.setup then return end
    if save and not ((not name and over and over.loadedView) or DWE.CamFreeSlot()) then Full() return end
    if over and over.nameBox and over.nameBox:IsShown() then over.nameBox:ClearFocus(); over.nameBox:Hide() end
    cam.setup = nil
    DWE.CamStopMoves()
    if place:IsShown() then
        if place.step == "pitch" and place.dir then pcall(_G["MoveView" .. place.dir .. "Stop"]) end
        place.step = nil; place:Hide()
    end
    if over then PadBind(false); over:Hide(); over.held = {} end
    if cam.uiHidden and UIParent then pcall(UIParent.Show, UIParent) end
    cam.uiHidden = nil
    DWE.camSetupActive = nil
    if save then
        -- "Enregistrer" : dans la vue chargee ; "Enregistrer sous" ou rien de charge : un
        -- emplacement libre (s'il n'y en a plus, le reglage a demande d'en supprimer une).
        local slot = (not name) and over and over.loadedView or nil
        local label = name or (slot and DWE.CamViewLabel(slot)) or nil
        slot = slot or DWE.CamFreeSlot()
        if slot then
            local side = over and over.side or 0
            -- (ou etait le PNJ cible par rapport au personnage : la conversation le remettra au
            -- meme endroit de l'image, quelle que soit la position du joueur, Nearyn 06/12)
            local npcRel
            if UnitExists and UnitExists("target") and not (UnitIsUnit and UnitIsUnit("target", "player")) and DWE.NpcBearing then
                local okB, r = pcall(DWE.NpcBearing, "target")
                if okB and type(r) == "number" then npcRel = math.floor(math.deg(r) * 10 + 0.5) / 10 end
            end
            DWE.CamViewStore(slot, label, { npcRel = npcRel, side = side ~= 0 and side or nil,
                height = over and over.height and math.floor(over.height * 100 + 0.5) / 100 or nil,
                fov = over and over.fov and math.floor(over.fov + 0.5) or nil,
                focus = over and over.focus })
            if DEFAULT_CHAT_FRAME then
                DEFAULT_CHAT_FRAME:AddMessage("|cffd4af37Storytale|r : " .. (L.CAM_SAVED or "conversation view saved."))
            end
        end
    end
    -- (option cochee puis reglage annule sans vue enregistree : elle se decoche)
    if not save and DialogueWheelE_ConvCamSaved ~= true then DialogueWheelE_ConvCam = nil end
    -- La camera du joueur reprend sa place et ses reglages d'avant (emplacement 4 repris pour le
    -- cadrage par defaut : sa distance au moins).
    BackToPlayer()
    if cam.backLost and cam.startZoom and C_Timer and C_Timer.After then
        local zTo = cam.startZoom
        C_Timer.After(0.8, function()
            local okZ, z = pcall(GetCameraZoom)
            z = okZ and tonumber(z)
            if not z or cam.setup then return end
            if zTo > z then pcall(CameraZoomOut, zTo - z) elseif zTo < z then pcall(CameraZoomIn, z - zTo) end
        end)
    end
    cam.backLost, cam.startZoom = nil, nil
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
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function(_, event)
        -- Combat pendant le reglage : on le quitte tout de suite (l'interface doit revenir).
        if event == "PLAYER_REGEN_DISABLED" then
            if cam.setup then DWE.CamSetupEnd(false) end
            return
        end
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
