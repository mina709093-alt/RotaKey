-- (0.20.0) 메인 창 성장 › 전투 매크로 › [그룹] — 스킬 로테이션 그룹 편집 (예전 매크로메이커 창을 대신함)
--   사용자 승인 2026-12-12: "옛 그룹 편집 정리" + "옛 창은 바로 지우기". 예전 창·[상세옵션] 줄 편집기는 없앰.
--   · 코어 공통 페이지 틀(AzerothCompanion.Get("Kit")) ListDetail로 그립니다(AGENTS.md 0-0절).
--   · 왼쪽: 그룹 목록(상태 알약: 저장됨 / 저장 안 함 / 게임과 다름 / 새 그룹). 위: 그룹 추가, 상태창·기능 확인 켬끔.
--   · 오른쪽 상세 카드: 아이콘·그룹 이름·아이콘(매크로) 이름 → 스킬 순서 칸(주문책에서 끌어 놓기, 칸 아래 단추로
--     순서/Shift/Ctrl/Alt) → 평타 → 미리보기(실제 매크로 글 + 검사 + 한국어 설명) → 상태 줄 → 단추 줄.
--   · 글로 적힌 그룹(g.custom)은 칸 대신 안내 + [슬롯 방식으로] / [예전 글로 되돌리기]. 글은 [글로 고치기]
--     → [내 매크로] 편집기에서 고침(저장하면 그룹도 같은 글로 맞춰짐).
--   · 자료 바꾸기·저장·확인 창은 모두 RotaKey.lua(RotaKeyUI)가 합니다. 이 파일은 화면만.
local ADDON, NS = ...
NS = NS or {}
local GP = {}
NS.GroupPage = GP

local function UI() return rawget(_G, "RotaKeyUI") end
local function MP() return NS.MacroPage end
local function core()
  local ac = rawget(_G, "AzerothCompanion")
  return type(ac) == "table" and ac or nil
end
local function get(what)
  local ac = core()
  if not (ac and type(ac.Get) == "function") then return nil end
  local ok, v = pcall(ac.Get, what)
  return ok and type(v) == "table" and v or nil
end
local function out(msg)
  local ui = UI()
  if ui and ui.out then ui.out(msg) end
end
local function inCombat()
  local f = rawget(_G, "InCombatLockdown")
  return type(f) == "function" and f() and true or false
end

GP.SLOT = 36      -- 칸 아이콘 크기
GP.STEP = 42      -- 칸 간격
GP.MODH = 16      -- 칸 아래 단추 높이
GP.ROWH = 60      -- 칸 한 줄 높이

-- 상태 키 → 알약 글, 색 이름
GP.STATE = {
  dirty = { "저장 안 함", "warning" },
  drift = { "게임과 다름", "danger" },
  saved = { "저장됨", "success" },
  new = { "새 그룹", "info" },
}

---------------------------------------------------------------------------
-- 목록
---------------------------------------------------------------------------
local function firstSpell(ui, g)
  for _, id in ipairs(g.slots or {}) do
    if id ~= 0 then return ui.spellName(id) end
  end
end

function GP.ListItem(g, T)
  local ui = UI()
  local st = ui.groupState(g)
  local s = GP.STATE[st] or GP.STATE.new
  local body = ui.buildBody(g)
  local sub
  if g.custom then
    sub = ("%s · 글 %d줄"):format(g.macroName or "", #(g.lines or {}))
  else
    local n = 0
    for _, id in ipairs(g.slots or {}) do if id ~= 0 then n = n + 1 end end
    sub = ("%s · 스킬 %d개%s"):format(g.macroName or "", n, n > 0 and (" · " .. tostring(firstSpell(ui, g) or "")) or "")
  end
  return {
    key = g.id, title = g.name, sub = sub, icon = ui.groupIcon(g),
    right = ("%d/%d"):format(ui.macroLen(body), ui.MACRO_LIMIT), pill = { s[1], T and T[s[2]] },
  }
end

---------------------------------------------------------------------------
-- 화면 만들기
---------------------------------------------------------------------------
local function caption(s, parent, text)
  local fs = s.Text(parent, false, s.TYPE.caption, s.T.text2)
  fs:SetText(text or "")
  return fs
end

local function tip(frame, title, lines)
  frame:HookScript("OnEnter", function(self)
    local gt = rawget(_G, "GameTooltip")
    if not gt then return end
    gt:SetOwner(self, "ANCHOR_RIGHT")
    gt:SetText(title)
    for _, l in ipairs(lines or {}) do gt:AddLine(l, 1, 1, 1, true) end
    gt:Show()
  end)
  frame:HookScript("OnLeave", function() local gt = rawget(_G, "GameTooltip") if gt then gt:Hide() end end)
end

-- 스킬 칸 하나: 아이콘 단추 + 아래 조건 키 단추
local function MakeSlot(s, parent, i)
  local T = s.T
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(GP.SLOT, GP.SLOT)
  b.index = i
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints(b)
  s.Solid(b.bg, T.bg1, 1)
  b.edge = s.Edge(b, T.lineStrong, 1)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
  b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
  b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
  b.cd:SetAllPoints(b.icon)
  b.plus = s.Text(b, true, s.TYPE.section, T.muted)
  b.plus:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.plus:SetText("+")
  b.num = s.Text(b, true, s.TYPE.caption, T.text)
  b.num:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -1)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnReceiveDrag", function(self) UI().SlotDrop(self.index) end)
  b:SetScript("OnClick", function(self, btn)
    if btn == "RightButton" then UI().SlotClear(self.index) else UI().SlotDrop(self.index) end
  end)
  b:SetScript("OnDragStart", function(self) UI().SlotPickup(self.index) end)
  b:SetScript("OnEnter", function(self)
    local ui = UI()
    local g = ui.G()
    local id = g and g.slots[self.index]
    local gt = rawget(_G, "GameTooltip")
    if not gt then return end
    gt:SetOwner(self, "ANCHOR_RIGHT")
    if id and id ~= 0 then
      pcall(gt.SetSpellByID, gt, id)
      gt:AddLine(ui.slotInfo(id), 0.7, 0.7, 0.7)
      gt:AddLine("끌어서 다른 칸에 놓기 = 자리 바꾸기 · 오른쪽 클릭 = 비우기", 0.7, 0.7, 0.7, true)
    else
      gt:SetText("빈 칸")
      gt:AddLine("주문책에서 스킬을 끌어다 놓으세요.", 1, 1, 1, true)
    end
    gt:Show()
  end)
  b:SetScript("OnLeave", function() local gt = rawget(_G, "GameTooltip") if gt then gt:Hide() end end)
  b.mod = s.NewButton(parent, "", "ghost", GP.SLOT + 4, GP.MODH)
  b.mod:SetPoint("TOP", b, "BOTTOM", 0, -2)
  b.mod:SetScript("OnClick", function() UI().CycleCond(i) end)
  tip(b.mod, "조건 키 (그룹당 3개까지)", {
    "누를 때마다 순서 → Shift → Ctrl → Alt 로 바뀝니다.",
    "조건 키가 붙은 스킬은 순서에서 빠지고, 그 키+퀵슬롯 또는 화면의 조건부 아이콘으로 씁니다.",
    "Shift+숫자는 기본 설정에서 액션바 넘기기라 Ctrl이나 Alt를 추천합니다.",
  })
  return b
end

function GP.Build(parent, pg)
  local K, s = get("Kit"), get("Skin")
  if not (K and s) then return end
  local T = s.T
  GP.page = pg
  pg.P = K.ListDetail(parent, {
    toolbar = true, ratio = 0.32,
    listTitle = "그룹", detailTitle = "그룹 설정",
    list = { twoLine = true, rowH = 44, rightW = 56, titleW = 110, empty = "그룹이 없어요.",
      onSelect = function(it) GP.Select(pg, it.key) end },
  })
  local tb = pg.P.toolbar
  tb:SetPrimary("그룹 추가", function() UI().AddGroup() end, 96)
  -- 상태창 · 기능 확인 켬끔 (예전 창 왼쪽 아래 단추)
  pg.tStatus = s.NewButton(tb, "상태창", "secondary", 80, 26)
  pg.tStatus:SetPoint("LEFT", tb, "LEFT", 0, 0)
  pg.tStatus:SetScript("OnClick", function() local db = UI().DB() UI().SetShowStatus(not (db and db.showStatus)) end)
  tip(pg.tStatus, "실행 상태창", { "저장된 그룹의 다음 스킬과 실행 여부를 작은 창으로 보여 줍니다." })
  pg.tLog = s.NewButton(tb, "기능 확인", "secondary", 90, 26)
  pg.tLog:SetPoint("LEFT", pg.tStatus, "RIGHT", 6, 0)
  pg.tLog:SetScript("OnClick", function() UI().ToggleLog() end)
  tip(pg.tLog, "기능 확인", { "켜 두면 아이콘을 연타할 때 시전된 스킬과 1번부터 다시 시작된 순간을 채팅창에 기록합니다." })
  pg.P.listCard:AddHeadButton("삭제", "ghost", 52, function() UI().AskDelete() end)
  pg.P.listCard:AddHeadButton("복제", "secondary", 52, function() UI().DupGroup() end)

  -- 상세 카드 (Kit Detail 대신 직접 그림)
  local host = pg.P.detailCard.body
  pg.P.detail:Hide()
  local v = CreateFrame("Frame", nil, host)
  v:SetAllPoints(host)
  pg.v = v
  -- 1) 아이콘 · 이름
  v.iconBtn = CreateFrame("Button", nil, v)
  v.iconBtn:SetSize(40, 40)
  v.iconBtn:SetPoint("TOPLEFT", v, "TOPLEFT", 0, 0)
  v.iconBtn.bg = v.iconBtn:CreateTexture(nil, "BACKGROUND")
  v.iconBtn.bg:SetAllPoints(v.iconBtn)
  s.Solid(v.iconBtn.bg, T.bg1, 1)
  s.Edge(v.iconBtn, T.lineStrong, 1)
  v.iconBtn.tex = v.iconBtn:CreateTexture(nil, "ARTWORK")
  v.iconBtn.tex:SetPoint("TOPLEFT", v.iconBtn, "TOPLEFT", 2, -2)
  v.iconBtn.tex:SetPoint("BOTTOMRIGHT", v.iconBtn, "BOTTOMRIGHT", -2, 2)
  v.iconBtn:SetScript("OnClick", function(self) UI().OpenIconPicker(self) end)
  tip(v.iconBtn, "아이콘 고르기", { "누르면 아이콘 목록이 열립니다. [자동]은 1번 칸 스킬 아이콘." })
  v.nameCap = caption(s, v, "그룹 이름")
  v.nameCap:SetPoint("TOPLEFT", v.iconBtn, "TOPRIGHT", 12, 0)
  v.name = s.Input(v, 140, 24)
  pcall(v.name.SetMaxLetters, v.name, 12)
  v.name:SetPoint("TOPLEFT", v.nameCap, "BOTTOMLEFT", 0, -2)
  v.macroCap = caption(s, v, "아이콘(매크로) 이름")
  v.macroCap:SetPoint("TOPLEFT", v.nameCap, "TOPLEFT", 152, 0)
  v.macro = s.Input(v, 140, 24)
  pcall(v.macro.SetMaxLetters, v.macro, 16)
  v.macro:SetPoint("TOPLEFT", v.macroCap, "BOTTOMLEFT", 0, -2)
  local function commit(e, fn)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() GP.Draw(pg) end)
    e:HookScript("OnEditFocusLost", function(self) fn(self:GetText() or "") end)
  end
  commit(v.name, function(t)
    local g = UI().G()
    if g and t ~= g.name then UI().SetName(t) end
  end)
  commit(v.macro, function(t)
    local g = UI().G()
    if g and t ~= (g.macroName or "") then UI().SetMacroName(t) end
  end)

  -- 2) 스킬 순서
  v.slotCap = s.Text(v, true, s.TYPE.bodyS, T.text)
  v.slotCap:SetText("스킬 순서")
  v.slotHint = caption(s, v, "주문책에서 끌어다 놓기 · 칸끼리 끌어 자리 바꾸기 · 오른쪽 클릭 비우기")
  v.slotHint:SetPoint("LEFT", v.slotCap, "RIGHT", 8, 0)
  v.minus = s.NewButton(v, "-", "secondary", 24, 20)
  v.minus:SetScript("OnClick", function() UI().RemoveSlot() end)
  v.plus = s.NewButton(v, "+", "secondary", 24, 20)
  v.plus:SetScript("OnClick", function() UI().AddSlot() end)
  v.count = caption(s, v, "")
  v.slotArea = CreateFrame("Frame", nil, v)
  v.slots = {}
  for i = 1, (UI().MAX_SLOTS or 10) do v.slots[i] = MakeSlot(s, v.slotArea, i) end
  -- 글로 적힌 그룹 안내 (칸 대신)
  v.custom = CreateFrame("Frame", nil, v)
  v.customText = s.Text(v.custom, false, s.TYPE.bodyS, T.text2)
  v.customText:SetPoint("TOPLEFT", v.custom, "TOPLEFT", 0, 0)
  v.customText:SetPoint("RIGHT", v.custom, "RIGHT", 0, 0)
  pcall(v.customText.SetWordWrap, v.customText, true)
  v.toBasic = s.NewButton(v.custom, "슬롯 방식으로", "secondary", 110, 22)
  v.toBasic:SetPoint("BOTTOMLEFT", v.custom, "BOTTOMLEFT", 0, 0)
  v.toBasic:SetScript("OnClick", function() UI().ToBasic() end)
  tip(v.toBasic, "슬롯 방식으로 바꾸기", { "지금 글은 보관해 두고, 칸(스킬 순서)으로 매크로를 다시 만듭니다." })
  v.restore = s.NewButton(v, "예전 글로 되돌리기", "ghost", 130, 22)
  v.restore:SetScript("OnClick", function() UI().RestoreOld() end)
  tip(v.restore, "예전 글로 되돌리기", { "보관해 둔 글과 지금 내용을 맞바꿉니다. [저장]을 눌러야 퀵슬롯 아이콘에 들어갑니다." })
  -- 3) 평타 · 설명
  v.attack = s.NewButton(v, "평타", "secondary", 96, 22)
  v.attack:SetScript("OnClick", function() local g = UI().G() if g then UI().SetAttack(not g.attack) end end)
  tip(v.attack, "기본 공격(평타)", { "켜면 매크로 맨 위에 /startattack 을 넣습니다." })
  v.desc = s.Text(v, false, s.TYPE.caption, T.text2)
  v.desc:SetPoint("LEFT", v.attack, "RIGHT", 10, 0)
  v.desc:SetPoint("RIGHT", v, "RIGHT", 0, 0)
  pcall(v.desc.SetWordWrap, v.desc, true)
  pcall(v.desc.SetMaxLines, v.desc, 3)
  -- 4) 미리보기 (왼쪽: 실제 글, 오른쪽: 검사 + 설명)
  v.prevBox = CreateFrame("Frame", nil, v)
  v.prevBox.bg = v.prevBox:CreateTexture(nil, "BACKGROUND")
  v.prevBox.bg:SetAllPoints(v.prevBox)
  s.Solid(v.prevBox.bg, T.bg1, 1)
  s.Edge(v.prevBox, T.line, 1)
  v.body = s.Text(v.prevBox, false, s.TYPE.caption, T.text)
  v.body:SetPoint("TOPLEFT", v.prevBox, "TOPLEFT", 8, -8)
  v.body:SetPoint("BOTTOMRIGHT", v.prevBox, "BOTTOMRIGHT", -8, 8)
  if v.body.SetJustifyV then v.body:SetJustifyV("TOP") end
  pcall(v.body.SetWordWrap, v.body, true)
  v.check = s.Text(v, true, s.TYPE.caption, T.text)
  v.check:SetPoint("TOPLEFT", v.prevBox, "TOPRIGHT", 10, 0)
  v.check:SetPoint("RIGHT", v, "RIGHT", 0, 0)
  v.explain = s.Text(v, false, s.TYPE.caption, T.text2)
  v.explain:SetPoint("TOPLEFT", v.check, "BOTTOMLEFT", 0, -4)
  v.explain:SetPoint("RIGHT", v, "RIGHT", 0, 0)
  v.explain:SetPoint("BOTTOM", v.prevBox, "BOTTOM", 0, 0)
  if v.explain.SetJustifyV then v.explain:SetJustifyV("TOP") end
  pcall(v.explain.SetWordWrap, v.explain, true)
  -- 5) 상태 줄 + 단추 줄
  v.status = s.Text(v, false, s.TYPE.caption, T.text2)
  v.status:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", 0, 34)
  v.status:SetPoint("RIGHT", v, "RIGHT", 0, 0)
  pcall(v.status.SetWordWrap, v.status, true)
  pcall(v.status.SetMaxLines, v.status, 2)
  v.save = s.NewButton(v, "저장", "primary", 80, 28)
  v.save:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", 0, 0)
  v.save:SetScript("OnClick", function() UI().Save() end)
  tip(v.save, "저장", { "게임 매크로(퀵슬롯 아이콘)를 만들거나 고칩니다.", "처음 만들면 커서에 아이콘이 올라가요. 퀵슬롯에 놓아 주세요." })
  v.pick = s.NewButton(v, "꺼내기", "secondary", 64, 28)
  v.pick:SetPoint("LEFT", v.save, "RIGHT", 6, 0)
  v.pick:SetScript("OnClick", function() UI().Pickup() end)
  tip(v.pick, "아이콘 꺼내기", { "저장된 아이콘을 커서에 올립니다. 퀵슬롯에 놓아 주세요." })
  v.test = s.NewButton(v, "RK 시험", "secondary", 72, 28)
  v.test:SetPoint("LEFT", v.pick, "RIGHT", 6, 0)
  v.test:SetScript("OnClick", function() GP.DoTest() end)
  tip(v.test, "RK 시험", { "저장하지 않고, 지금 글을 'RK 시험' 칸에 넣어 단축바에서 눌러 봅니다.", "결과는 [내 매크로]의 'RK 시험'에서 봐요." })
  v.edit = s.NewButton(v, "글로 고치기", "secondary", 88, 28)
  v.edit:SetPoint("LEFT", v.test, "RIGHT", 6, 0)
  v.edit:SetScript("OnClick", function() GP.EditText() end)
  tip(v.edit, "글로 고치기", { "[내 매크로] 편집기에서 이 그룹 매크로 글을 직접 고칩니다.", "거기서 저장하면 이 그룹은 '적힌 그대로' 방식이 됩니다." })
  v.move = s.NewButton(v, "조건부 위치", "ghost", 88, 28)
  v.move:SetPoint("LEFT", v.edit, "RIGHT", 6, 0)
  v.move:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  v.move:SetScript("OnClick", function(_, btn)
    local ui = UI()
    if btn == "RightButton" then ui.ResetCondPos() else ui.SetMoving(not ui.IsMoving()) end
  end)
  tip(v.move, "조건부 아이콘 위치", { "왼쪽 클릭: 위치 바꾸기 시작/끝. 하늘색 상자를 끌어 옮기세요.", "오른쪽 클릭: 처음 위치로" })

  K.OnSize(host, function() GP.Layout(pg) end)
  -- RotaKey.lua가 자료를 바꾸면 다시 그림 (보이지 않으면 열 때)
  local ui = UI()
  ui.Hook("refresh", function()
    if parent.IsVisible and parent:IsVisible() then GP.Draw(pg) else pg.stale = true end
  end)
  ui.Hook("status", function() GP.DrawStatus(pg) end)
  ui.Hook("cooldown", function() if parent.IsVisible and parent:IsVisible() then GP.DrawCooldowns(pg) end end)
  pg.stale = true
end

---------------------------------------------------------------------------
-- 배치 (칸 줄 수가 바뀌므로 그릴 때마다)
---------------------------------------------------------------------------
function GP.Layout(pg)
  local K = get("Kit")
  local v = pg and pg.v
  local ui = UI()
  if not (K and v and ui) then return end
  local g = ui.G()
  local w = K.W(v)
  local y = 52
  v.slotCap:ClearAllPoints()
  v.slotCap:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -y)
  v.plus:ClearAllPoints()
  v.plus:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, -y + 3)
  v.minus:ClearAllPoints()
  v.minus:SetPoint("RIGHT", v.plus, "LEFT", -4, 0)
  v.count:ClearAllPoints()
  v.count:SetPoint("RIGHT", v.minus, "LEFT", -8, 0)
  y = y + 20
  local custom = g and g.custom
  v.restore:ClearAllPoints()
  if custom then
    v.custom:ClearAllPoints()
    v.custom:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -y)
    v.custom:SetPoint("RIGHT", v, "RIGHT", 0, 0)
    v.custom:SetHeight(58)
    v.restore:SetPoint("LEFT", v.toBasic, "RIGHT", 6, 0)
    y = y + 66
  else
    local per = math.max(4, math.floor((w + GP.STEP - GP.SLOT) / GP.STEP))
    local n = g and #g.slots or 0
    local rows = math.max(1, math.ceil(n / per))
    v.slotArea:ClearAllPoints()
    v.slotArea:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -y)
    v.slotArea:SetSize(w, rows * GP.ROWH)
    for i, b in ipairs(v.slots) do
      local r, c = math.floor((i - 1) / per), (i - 1) % per
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", v.slotArea, "TOPLEFT", c * GP.STEP + 2, -r * GP.ROWH)
    end
    y = y + rows * GP.ROWH
    v.restore:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, -y)
  end
  v.attack:ClearAllPoints()
  v.attack:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -y)
  y = y + 44
  v.prevBox:ClearAllPoints()
  v.prevBox:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -y)
  v.prevBox:SetPoint("BOTTOM", v, "BOTTOM", 0, 64)
  v.prevBox:SetWidth(math.floor(w * 0.48))
  pg.prevH = math.max(0, K.H(v) - y - 64)
  pg.prevW = w - math.floor(w * 0.48) - 10
end

---------------------------------------------------------------------------
-- 그리기
---------------------------------------------------------------------------
function GP.OnShow(pg)
  if pg and pg.P and pg.stale then pg.stale = nil GP.Draw(pg) end
end

function GP.Refresh(pg)
  pg = pg or GP.page
  if pg and pg.P then GP.Draw(pg) end
end

function GP.Select(pg, key)
  local ui = UI()
  for i, g in ipairs(ui.Groups()) do
    if g.id == key then ui.Select(i) return end
  end
end

local function setKind(b, on) b:SetKind(on and "selected" or "secondary") end

function GP.Draw(pg)
  local s, ui = get("Skin"), UI()
  if not (pg and pg.P and s and ui) then return end
  pg.stale = nil
  local T = s.T
  local db = ui.DB() or {}
  setKind(pg.tStatus, db.showStatus)
  pg.tStatus:SetLabel(db.showStatus and "상태창 켬" or "상태창 끔")
  setKind(pg.tLog, db.logOn)
  pg.tLog:SetLabel(db.logOn and "기능 확인 켬" or "기능 확인 끔")
  local groups = ui.Groups()
  local items = {}
  for _, g in ipairs(groups) do items[#items + 1] = GP.ListItem(g, T) end
  pg.P.list:SetItems(items, true)
  local g = ui.G()
  pg.P.list:Select(g and g.id)
  pg.P.listCard:SetHeadPill(("%d/10"):format(#groups), T.text2)
  GP.Layout(pg)
  GP.DrawDetail(pg)
end

function GP.DrawDetail(pg)
  local s, ui = get("Skin"), UI()
  local v = pg.v
  local T = s.T
  local g = ui.G()
  v:SetShown(g ~= nil)
  if not g then return end
  local st = GP.STATE[ui.groupState(g)] or GP.STATE.new
  pg.P.detailCard:SetHeadPill(st[1], T[st[2]])
  pcall(v.iconBtn.tex.SetTexture, v.iconBtn.tex, ui.groupIcon(g))
  if not (v.name.HasFocus and v.name:HasFocus()) then v.name:SetText(g.name or "") end
  if not (v.macro.HasFocus and v.macro:HasFocus()) then v.macro:SetText(g.macroName or "") end
  -- 칸
  local custom = g.custom and true or false
  v.slotArea:SetShown(not custom)
  v.custom:SetShown(custom)
  v.plus:SetShown(not custom)
  v.minus:SetShown(not custom)
  v.slotHint:SetShown(not custom)
  v.count:SetText(custom and "" or ("칸 %d/%d"):format(#g.slots, ui.MAX_SLOTS))
  v.slotCap:SetText(custom and "매크로 글" or "스킬 순서")
  v.restore:SetShown(g.linesBackup ~= nil)
  if custom then
    v.customText:SetText(("글로 적힌 그룹이에요(%d줄, 적힌 그대로 저장). 글은 [글로 고치기]에서 고쳐요.\n칸으로 다시 만들려면 [슬롯 방식으로]를 누르세요.")
      :format(#(g.lines or {})))
  else
    local seq = 0
    for i, b in ipairs(v.slots) do
      local id = g.slots[i]
      local shown = i <= #g.slots
      b:SetShown(shown)
      b.mod:SetShown(shown and id ~= nil and id ~= 0)
      if shown then
        if id and id ~= 0 then
          pcall(b.icon.SetTexture, b.icon, ui.spellIcon(id))
          b.icon:Show()
          b.plus:Hide()
          local known = true
          local isKnown = rawget(_G, "IsPlayerSpell")
          if type(isKnown) == "function" then
            local ok, r = pcall(isKnown, id)
            if ok and r == false then known = false end
          end
          pcall(b.icon.SetDesaturated, b.icon, not known)
          local mod = g.conds and g.conds[i]
          if mod then
            b.mod:SetLabel(ui.MOD_LABEL[mod])
            b.mod:SetKind("selected")
            b.num:SetText("")
          elseif ui.isFreeSpell(id) then
            b.mod:SetLabel("매번")
            b.mod:SetKind("ghost")
            b.num:SetText("")
          else
            seq = seq + 1
            b.mod:SetLabel("순서")
            b.mod:SetKind("ghost")
            b.num:SetText(tostring(seq))
          end
          ui.updateCooldown(b.cd, id)
        else
          b.icon:Hide()
          b.plus:Show()
          b.num:SetText("")
          b.cd:Clear()
        end
      end
    end
  end
  -- 평타 · 설명
  v.attack:SetShown(not custom)
  setKind(v.attack, g.attack)
  v.attack:SetLabel(g.attack and "평타 켬" or "평타 끔")
  v.desc:ClearAllPoints()
  if custom then
    v.desc:SetPoint("TOPLEFT", v.attack, "TOPLEFT", 0, 0)
  else
    v.desc:SetPoint("LEFT", v.attack, "RIGHT", 10, 0)
  end
  v.desc:SetPoint("RIGHT", v, "RIGHT", 0, 0)
  v.desc:SetText(ui.describe(g))
  -- 미리보기
  local body = ui.buildBody(g)
  v.body:SetText(body ~= "" and body or "(빈 매크로)")
  local mp = MP()
  local chk = mp and mp.Check and mp.Check(body)
  if chk then
    local c = chk.count
    local col = c.E > 0 and T.danger or (c.W > 0 and T.warning or T.success)
    local first
    for _, r in ipairs(chk.res or {}) do
      if r.sev == "E" or r.sev == "W" then first = r.msg break end
    end
    v.check:SetText(("검사: 오류 %d · 주의 %d%s"):format(c.E, c.W, first and ("\n" .. first) or ""))
    s.Ink(v.check, col)
    local lines = math.max(2, math.floor(((pg.prevH or 120) - (first and 34 or 18)) / 14))
    local per = math.max(14, math.floor((pg.prevW or 200) / 11))
    v.explain:SetText(mp.ExplainText(chk, lines, per))
  else
    v.check:SetText("")
    v.explain:SetText("")
  end
  GP.DrawStatus(pg)
end

function GP.DrawStatus(pg)
  pg = pg or GP.page
  local ui, s = UI(), get("Skin")
  if not (pg and pg.v and ui and s) then return end
  local msg, col = ui.Status()
  pg.v.status:SetText(msg or "")
  if col then s.Ink(pg.v.status, col) end
  local on = ui.IsMoving()
  pg.v.move:SetLabel(on and "위치 저장" or "조건부 위치")
  pg.v.move:SetKind(on and "selected" or "ghost")
end

function GP.DrawCooldowns(pg)
  local ui = UI()
  local g = ui and ui.G()
  if not (pg and pg.v and g) or g.custom then return end
  for i, b in ipairs(pg.v.slots) do
    if b:IsShown() then ui.updateCooldown(b.cd, g.slots[i]) end
  end
end

---------------------------------------------------------------------------
-- 단추 동작
---------------------------------------------------------------------------
-- RK 시험: 저장하지 않고 지금 글을 "RK 시험" 칸에 넣음 (UI/MacroPage.lua)
function GP.DoTest()
  local ui, mp = UI(), MP()
  local g = ui and ui.G()
  if not (g and mp and mp.TestSlot) then return end
  local r, a, c = mp.TestSlot(ui.buildBody(g))
  mp.TestReport(r, a, c)
  return r
end

-- 글로 고치기: [내 매크로]로 가서 이 그룹 매크로를 골라 편집 시작
function GP.EditText()
  local ui, mp = UI(), MP()
  local g = ui and ui.G()
  if not (g and mp) then return end
  if not g.savedMacro then out("아직 게임에 만든 매크로가 없어요. 먼저 [저장]을 눌러 주세요.") return "unsaved" end
  if g.dirty then out("저장하지 않은 바뀐 내용이 있어요. 먼저 [저장]하거나, 그대로 두고 글을 고치려면 [저장]부터 해 주세요.") return "dirty" end
  mp.wantSel = { name = g.savedMacro, scope = "char" }
  local ac = core()
  if ac and type(ac.OpenMain) == "function" then pcall(ac.OpenMain, "growth", "macro", "mine") end
  if mp.page then
    mp.Refresh(mp.page)
    if not inCombat() then mp.StartEdit(mp.page) end
  end
  return "ok"
end

function GP.Register(ac)
  if not (type(ac) == "table" and type(ac.RegisterPagePart) == "function" and get("Kit") and UI()) then return false end
  local ok, r = pcall(ac.RegisterPagePart, "growth", "macro", "groups", {
    title = "그룹", order = 20, module = ADDON, pageTitle = "전투 매크로", pageOrder = 70,
    build = GP.Build, onShow = GP.OnShow, refresh = GP.Refresh,
  })
  local done = ok and r == true
  if done then UI().pageOn = true end
  return done
end
