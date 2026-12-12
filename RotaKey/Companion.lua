-- (0.14.0) 아제로스 비서 코어(AzerothCompanion)에 "연결"만 합니다.
--   · 코어가 없으면 아무것도 하지 않습니다. 이 애드온은 지금처럼 혼자 동작합니다.
--   · 코어가 있으면: 모듈 "RotaKey"(옵션, 끌 수 없음 toggle = false), /비서 상태 줄 한 줄
--   · 끄기는 아직 지원하지 않습니다(기존 애드온 끄기는 나중에 한꺼번에, 2026-12-05 사용자 결정). 코어 설정 창에 [항상]으로 보입니다.
--   · 코어는 PLAYER_LOGIN 때 찾습니다(로드 순서에 기대지 않음). 상태 줄은 저장 자료를 읽기만 합니다.
--   · 새 전역·새 저장 칸은 만들지 않습니다. 모든 코어 호출은 pcall.
local ADDON, NS = ...

local function core()
    local ac = rawget(_G, "AzerothCompanion")
    if type(ac) ~= "table" or type(ac.version) ~= "number" or ac.version < 1 then return nil end
    if type(ac.RegisterModule) ~= "function" then return nil end
    return ac
end

local function plain(v)
    local f = rawget(_G, "issecretvalue")
    if type(f) == "function" then
        local ok, s = pcall(f, v)
        if not ok or s then return nil end
    end
    return v
end

local function version()
    local f = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
    local ok, v = pcall(f, ADDON, "Version")
    v = ok and plain(v)
    return type(v) == "string" and v or "?"
end

-- /비서 상태 줄: 이 캐릭터의 그룹 수 (RotaKeyDB는 캐릭터별 저장 자료)
local function statusLines()
    local db = rawget(_G, "RotaKeyDB")
    local n = (type(db) == "table" and type(db.groups) == "table") and #db.groups or 0
    return { string.format("매크로메이커 %s: 이 캐릭터 그룹 %d개", version(), n) }
end

-- (0.15.0) 비서 창(코어 0.2.0): [열기] = 설정창(미니맵 단추 왼쪽 클릭과 같음)
-- (0.20.0) 예전 창을 없애서 [열기] = 메인 창 성장 › 전투 매크로 › [그룹]
local function openMain()
    local ui = rawget(_G, "RotaKeyUI")
    if type(ui) == "table" and type(ui.OpenPage) == "function" then ui.OpenPage() end
end

-- (0.15.0) 옛 미니맵 단추: 코어가 "숨김"이면 숨기고, 아니면 보입니다(이 애드온에는 숨김 설정이 없음).
--   옛 코어(OldMinimapHidden 없음)면 아무것도 안 합니다.
local function applyMinimap(ac)
    local b = rawget(_G, "RotaKeyMinimapButton")
    if type(b) ~= "table" or not b.SetShown then return end
    local ok, hide = pcall(ac.OldMinimapHidden)
    b:SetShown(not (ok and hide == true))
end

local function watchMinimap(ac)
    if type(ac.OldMinimapHidden) ~= "function" then return end
    pcall(applyMinimap, ac)
    if type(ac.Subscribe) == "function" then pcall(ac.Subscribe, "OLD_MINIMAP_CHANGED", function() applyMinimap(ac) end) end
    if C_Timer and C_Timer.After then C_Timer.After(1, function() pcall(applyMinimap, ac) end) end
end

local function connect()
    local ac = core()
    if not ac then return end
    pcall(ac.RegisterModule, ADDON, {
        title = "매크로메이커",
        kind = "option",
        addon = ADDON,
        toggle = false, -- 끄기 미지원: 설정 창에 [항상] (코어 0.1.4)
        open = openMain, -- (0.15.0) 코어 0.2.0 비서 창 [열기]. 옛 코어는 이 칸을 무시
        slash = "/rk, /퀵클릭",
    })
    if type(ac.AddStatus) == "function" then pcall(ac.AddStatus, ADDON, statusLines, 81) end
    watchMinimap(ac)
    -- (0.16.0) 통합 메인 창 2단계(코어 0.4.1+): 매크로 편집 창을 메인 창 성장 › 전투 매크로 페이지 안에 띄움.
    --   전투 중에는 열지 않습니다(secure 페이지: 코어가 전투 뒤에 엶). 조건 단추·낚시 단추(보안 단추)는 화면에 따로 그대로.
    --   /rk·미니맵 단추 등 여는 방법은 그대로이고, 예전 창 스위치면 예전처럼 따로 뜸.
    -- (0.17.0) 코어 Kit이 있으면 페이지를 작은 탭으로: [내 매크로](새 화면, UI/MacroPage.lua) + (0.20.0) [그룹](UI/GroupPage.lua) + [퀵클릭].
    --   코어가 옛 판(작은 탭·Kit 없음)이면 예전처럼 창 하나만.
    local parts = type(NS) == "table" and NS.MacroPage and NS.MacroPage.Register(ac)
    -- (0.18.0) [새로 만들기] 작은 탭: 템플릿 질문으로 새 게임 매크로 만들기 (UI/TemplatePage.lua)
    if parts and NS.TemplatePage then NS.TemplatePage.Register(ac) end
    if parts and NS.PastePage then NS.PastePage.Register(ac) end
    -- (0.20.0) [그룹] 작은 탭: 예전 [그룹 편집(예전)] 창 대신 카드 화면 (UI/GroupPage.lua). 예전 창은 없앰
    if parts and NS.GroupPage then NS.GroupPage.Register(ac) end
    -- RotaKeyFrame은 이제 퀵클릭 창. 코어 Kit이 있으면 [퀵클릭] 작은 탭으로, 없으면 예전처럼 페이지 하나로
    if type(ac.EmbedWindow) == "function" then
        local def = {
            cat = "growth", id = "macro", title = "전투 매크로", order = 70, module = ADDON, secure = true,
            frame = "RotaKeyFrame", top = 38, -- 제목 줄만큼 올림
            open = function() local f = rawget(_G, "RotaKeyFrame") if type(f) == "table" then f:Show() end end,
        }
        if parts then
            def.part, def.title, def.order, def.pageTitle, def.pageOrder = "quick", "퀵클릭", 30, "전투 매크로", 70
            def.top = 38
        end
        pcall(ac.EmbedWindow, def)
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    pcall(connect)
end)

-- 시험용
if type(NS) == "table" then NS.CompanionStatus = statusLines end
