-- (0.18.0, 0.19.0 RK 시험 단추) 메인 창 성장 › 전투 매크로 › [새로 만들기] — 템플릿을 고르고 질문 몇 개에 답하면 게임 매크로를 만듭니다
--   자료: Engine/Templates.lua (NS.MacroTemplates, 30개). 화면: 코어 Kit.ListDetail(왼쪽 템플릿 목록, 오른쪽 질문 카드).
--   · 질문: 주문(입력칸, 처음 값은 주문 번호로 얻은 이름) / 누구에게·키·켬끔(고르기 단추)
--   · 답할 때마다 미리보기 글 + 글자 수 + 검사(Engine.Validate)가 바로 바뀝니다.
--   · [만들기] = CreateMacro(이름, 물음표 아이콘, 글, 이 캐릭터/공용). 전투 중·이름 겹침·칸 가득·255 초과·검사 오류면 만들지 않음.
--     만든 뒤 [내 매크로] 작은 탭으로 가서 그 매크로를 골라 둡니다(거기서 바로 고치기·저장 가능).
--   · 모든 템플릿은 "게임 시험 전"으로 표시합니다. 동작한다고 말하지 않습니다.
local ADDON, NS = ...
NS = NS or {}
local TPG = {}
NS.TemplatePage = TPG

local function TP() return NS.MacroTemplates end
local function MP() return NS.MacroPage end
local function EN() return NS.MacroEngine end

local function out(msg)
  local ui = rawget(_G, "RotaKeyUI")
  if ui and ui.out then ui.out(msg) end
end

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

---------------------------------------------------------------------------
-- 게임 값 (env)
---------------------------------------------------------------------------
local function plainStr(v)
  local f = rawget(_G, "issecretvalue")
  if type(f) == "function" then
    local ok, s = pcall(f, v)
    if not ok or s then return nil end
  end
  return type(v) == "string" and v or nil
end

-- 주문 번호 → 이름
local function spellName(id)
  local cs = rawget(_G, "C_Spell")
  if type(cs) == "table" and type(cs.GetSpellInfo) == "function" then
    local ok, info = pcall(cs.GetSpellInfo, id)
    if ok and type(info) == "table" then return plainStr(info.name) end
  end
  local f = rawget(_G, "GetSpellInfo")
  if type(f) == "function" then
    local ok, name = pcall(f, id)
    if ok then return plainStr(name) end
  end
  return nil
end

-- 이 캐릭터가 배웠나 (함수가 없으면 nil = 모름)
local function known(id)
  for _, fn in ipairs({ "IsPlayerSpell", "IsSpellKnown" }) do
    local f = rawget(_G, fn)
    if type(f) == "function" then
      local ok, r = pcall(f, id)
      if ok then return r and true or false end
    end
  end
  return nil
end

-- 사용자가 적은 이름이 주문책에 있나 [추정: 이름으로 찾는 GetSpellInfo는 아는 주문만 돌려줌]
local function nameFound(name)
  if type(name) ~= "string" or name == "" then return nil end
  local cs = rawget(_G, "C_Spell")
  if type(cs) == "table" and type(cs.GetSpellInfo) == "function" then
    local ok, info = pcall(cs.GetSpellInfo, name)
    if ok then return type(info) == "table" end
  end
  return nil
end

TPG.env = { spellName = spellName, known = known }

local function playerClass()
  local f = rawget(_G, "UnitClass")
  if type(f) ~= "function" then return nil end
  local ok, _, file = pcall(f, "player")
  return ok and plainStr(file) or nil
end
TPG.PlayerClass = playerClass

---------------------------------------------------------------------------
-- 만들기 (화면 없이도 부를 수 있음 → 시험)
---------------------------------------------------------------------------
TPG.ICON = 134400 -- 물음표(게임이 #showtooltip로 주문 아이콘을 보여 줌)

local function macroCounts()
  local f = rawget(_G, "GetNumMacros")
  if type(f) ~= "function" then return 0, 0 end
  local ok, a, c = pcall(f)
  if not ok then return 0, 0 end
  return tonumber(a) or 0, tonumber(c) or 0
end

-- 돌려줌: "ok", 번호 / "combat" / "name" (이름 없음·겹침) / "full" / "invalid", 이유 / "fail", 이유
function TPG.Create(name, body, scope)
  name = type(name) == "string" and name:gsub("^%s+", ""):gsub("%s+$", "") or ""
  if name == "" then return "name", "매크로 이름을 적어 주세요." end
  local icl = rawget(_G, "InCombatLockdown")
  if type(icl) == "function" and icl() then return "combat" end
  local E = EN()
  local chk = MP() and MP().Check(body)
  if E and E.Len(body) > 255 then return "invalid", ("%d글자예요. 255글자 이하로 줄여 주세요."):format(E.Len(body)) end
  if chk and chk.count.E > 0 then
    for _, r in ipairs(chk.res) do if r.sev == "E" then return "invalid", r.msg end end
  end
  local byName = rawget(_G, "GetMacroIndexByName")
  if type(byName) == "function" then
    local ok, idx = pcall(byName, name)
    if ok and (tonumber(idx) or 0) > 0 then return "name", "같은 이름의 매크로가 이미 있어요: " .. name end
  end
  local nAcc, nChar = macroCounts()
  local maxAcc = tonumber(rawget(_G, "MAX_ACCOUNT_MACROS")) or 120
  local maxChar = tonumber(rawget(_G, "MAX_CHARACTER_MACROS")) or 18
  if scope == "acc" and nAcc >= maxAcc then return "full", "공용 매크로 칸이 가득 찼어요." end
  if scope ~= "acc" and nChar >= maxChar then return "full", "이 캐릭터 매크로 칸이 가득 찼어요." end
  local cm = rawget(_G, "CreateMacro")
  if type(cm) ~= "function" then return "fail", "CreateMacro 없음" end
  local ok, idx = pcall(cm, name, TPG.ICON, body, scope ~= "acc")
  if not ok then return "fail", tostring(idx) end
  return "ok", idx
end

---------------------------------------------------------------------------
-- 화면
---------------------------------------------------------------------------
local FILTERS = { { "class", "내 직업" }, { "any", "공통" }, { "all", "전체" } }
local SCOPES = { { "char", "이 캐릭터" }, { "acc", "공용" } }
local ROW_H = 32
local MAX_PILLS = 3

local function pillRow(s, parent)
  local r = CreateFrame("Frame", nil, parent)
  r:SetHeight(ROW_H)
  r.label = s.Text(r, false, s.TYPE.bodyS, s.T.text2)
  r.label:SetPoint("LEFT", r, "LEFT", 0, 0)
  r.label:SetWidth(84)
  r.pills = {}
  for i = 1, MAX_PILLS do
    local b = s.NewButton(r, "", "secondary", 80, 24)
    b:SetScript("OnClick", function(bb) if r.onPick then r.onPick(bb.val) end end)
    r.pills[i] = b
  end
  r.input = s.Input(r, 180, 24)
  r.input:SetPoint("LEFT", r.label, "RIGHT", 6, 0)
  r.input:SetScript("OnEnterPressed", function(e) e:ClearFocus() end)
  r.input:SetScript("OnTextChanged", function(e, user) if user and r.onText then r.onText(e:GetText() or "") end end)
  r.state = s.Text(r, false, s.TYPE.caption, s.T.muted)
  r.state:SetPoint("LEFT", r.input, "RIGHT", 8, 0)
  r.state:SetPoint("RIGHT", r, "RIGHT", 0, 0)
  return r
end

local function setPills(s, r, values, cur)
  local prev
  for i = 1, MAX_PILLS do
    local b, v = r.pills[i], values and values[i]
    if v then
      b.val = v[1]
      b:SetLabel(v[2])
      local tw = tonumber(b.cText:GetStringWidth()) or 0
      b:SetWidth(math.max(56, tw + 20))
      b:SetKind(v[1] == cur and "selected" or "secondary")
      b:ClearAllPoints()
      if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("LEFT", r.label, "RIGHT", 6, 0) end
      b:Show()
      prev = b
    else
      b:Hide()
    end
  end
end

local function BuildForm(pg, s)
  local T = s.T
  pg.P.detail:Hide()
  local host = pg.P.detailCard.body
  local f = CreateFrame("Frame", nil, host)
  f:SetAllPoints(host)
  pg.form = f
  f.title = s.Text(f, true, s.TYPE.titleM, T.text)
  f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  f.title:SetPoint("RIGHT", f, "RIGHT", -96, 0)
  f.grade = s.Pill(f)
  f.grade:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
  f.desc = s.Text(f, false, s.TYPE.caption, T.text2)
  f.desc:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
  f.desc:SetPoint("RIGHT", f, "RIGHT", 0, 0)
  pcall(f.desc.SetWordWrap, f.desc, true)
  pcall(f.desc.SetMaxLines, f.desc, 2)
  f.rows = {}
  for i = 1, 5 do
    local r = pillRow(s, f)
    r:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -40 - (i - 1) * ROW_H)
    r:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    r:Hide()
    f.rows[i] = r
  end
  f.nameRow = pillRow(s, f)
  f.nameRow.label:SetText("이름 · 칸")
  f.nameRow.input:SetWidth(130)
  f.nameRow.onText = function(t) pg.name = t end
  -- 이름 입력칸 오른쪽에 칸 고르기
  f.nameRow.onPick = function(v) pg.scope = v TPG.Draw(pg) end
  f.prev = CreateFrame("Frame", nil, f)
  f.prev.bg = f.prev:CreateTexture(nil, "BACKGROUND")
  f.prev.bg:SetAllPoints(f.prev)
  s.Solid(f.prev.bg, T.bg1, 1)
  f.prev.edge = s.Edge(f.prev, T.line, 1)
  f.code = s.Text(f.prev, false, s.TYPE.bodyS, T.text)
  f.code:SetPoint("TOPLEFT", f.prev, "TOPLEFT", 8, -6)
  f.code:SetPoint("BOTTOMRIGHT", f.prev, "BOTTOMRIGHT", -8, 6)
  f.code:SetJustifyV("TOP")
  pcall(f.code.SetWordWrap, f.code, true)
  f.count = s.Text(f, true, s.TYPE.caption, T.text2)
  f.issue = s.Text(f, false, s.TYPE.caption, T.text2)
  f.issue:SetPoint("RIGHT", f, "RIGHT", 0, 0)
  pcall(f.issue.SetWordWrap, f.issue, true)
  pcall(f.issue.SetMaxLines, f.issue, 2)
  f.make = s.NewButton(f, "만들기", "primary", 100, 28)
  f.make:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
  f.make:SetScript("OnClick", function() TPG.DoCreate(pg) end)
  -- (0.19.0) 만들기 전에 "RK 시험" 칸에 넣어 단축바에서 눌러 보기
  f.test = s.NewButton(f, "RK 시험", "secondary", 88, 28)
  f.test:SetPoint("LEFT", f.make, "RIGHT", 6, 0)
  f.test:SetScript("OnClick", function() TPG.DoTest(pg) end)
  f.hint = s.Text(f, false, s.TYPE.caption, T.muted)
  f.hint:SetPoint("LEFT", f.test, "RIGHT", 10, 0)
  f.hint:SetPoint("RIGHT", f, "RIGHT", 0, 0)
  f.hint:SetText("게임에서 아직 시험하지 않은 틀이에요. 만든 뒤 직접 눌러 확인해 주세요.")
  pcall(f.hint.SetWordWrap, f.hint, true)
  pcall(f.hint.SetMaxLines, f.hint, 2)
end

function TPG.Build(parent, pg)
  local K, s = get("Kit"), get("Skin")
  if not (K and s and TP()) then return end
  TPG.page = pg
  pg.mode, pg.scope = "class", "char"
  pg.class = playerClass()
  pg.P = K.ListDetail(parent, {
    toolbar = true, ratio = 0.34,
    listTitle = "템플릿", detailTitle = "질문에 답하기",
    list = { twoLine = true, rowH = 44, empty = "이 직업 템플릿이 아직 없어요. [공통]을 보세요.",
      onSelect = function(it) if not it.head then TPG.Select(pg, it.key) end end },
  })
  pg.P.toolbar:SetPills(FILTERS, pg.mode, function(k) pg.mode = k pg.P.toolbar:SetCurrent(k) TPG.DrawList(pg) end)
  BuildForm(pg, s)
end

function TPG.OnShow(pg)
  if pg and pg.P then
    pg.class = playerClass() or pg.class
    TPG.DrawList(pg)
  end
end

function TPG.Items(class, mode)
  local T = TP()
  local items = {}
  local list = mode == "class" and T.For(class, nil) or T.For(class, mode)
  local lastCls
  for _, t in ipairs(list) do
    if t.class ~= lastCls then
      items[#items + 1] = { key = "head:" .. t.class, head = true, title = T.CLASS_NAME[t.class] or t.class }
      lastCls = t.class
    end
    items[#items + 1] = { key = t.id, title = t.title, sub = t.cat .. " · " .. t.id }
  end
  return items
end

function TPG.DrawList(pg)
  local items = TPG.Items(pg.class, pg.mode)
  pg.P.list:SetItems(items, true)
  local found
  for _, it in ipairs(items) do if it.key == pg.sel then found = true end end
  if not found then
    pg.sel = nil
    for _, it in ipairs(items) do if not it.head then pg.sel = it.key break end end
  end
  pg.P.list:Select(pg.sel)
  TPG.Select(pg, pg.sel)
end

function TPG.Select(pg, id)
  local t = id and TP().Get(id)
  pg.sel, pg.tpl = id, t
  if t then
    pg.vals, pg.st = TP().Defaults(t, TPG.env)
    pg.name = t.short
  end
  TPG.Draw(pg)
end

-- 고른 템플릿의 질문 줄 + 미리보기 다시 그리기
function TPG.Draw(pg)
  local s = get("Skin")
  local f = pg and pg.form
  if not (s and f) then return end
  local T = s.T
  local t = pg.tpl
  f:SetShown(t ~= nil)
  if not t then return end
  f.title:SetText(t.title)
  s.SetPill(f.grade, "게임 시험 전", T.warning)
  f.desc:SetText(t.desc .. (t.tips and ("  " .. t.tips) or ""))
  local n = 0
  for _, p in ipairs(t.params) do
    if not p.hidden and n < #f.rows then
      n = n + 1
      local r = f.rows[n]
      r.label:SetText(p.label .. (p.optional and " (선택)" or ""))
      if p.kind == "spell" then
        setPills(s, r, nil)
        r.input:Show()
        r.state:Show()
        if not (r.input.HasFocus and r.input:HasFocus()) then r.input:SetText(pg.vals[p.key] or "") end
        r.onText = function(txt) pg.vals[p.key] = txt pg.st[p.key] = nil TPG.Preview(pg) TPG.SpellState(pg, r, p) end
        r.onPick = nil
        TPG.SpellState(pg, r, p)
      else
        r.input:Hide()
        r.state:Hide()
        setPills(s, r, p.values, pg.vals[p.key])
        r.onPick = function(v) pg.vals[p.key] = v TPG.Draw(pg) end
      end
      r:Show()
    end
  end
  for i = n + 1, #f.rows do f.rows[i]:Hide() end
  local top = 40 + n * ROW_H
  local nr = f.nameRow
  nr:ClearAllPoints()
  nr:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
  nr:SetPoint("RIGHT", f, "RIGHT", 0, 0)
  if not (nr.input.HasFocus and nr.input:HasFocus()) then nr.input:SetText(pg.name or "") end
  nr.state:Hide()
  setPills(s, nr, SCOPES, pg.scope)
  -- 칸 고르기 단추를 이름 입력칸 오른쪽에
  nr.pills[1]:ClearAllPoints()
  nr.pills[1]:SetPoint("LEFT", nr.input, "RIGHT", 8, 0)
  f.prev:ClearAllPoints()
  f.prev:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(top + ROW_H + 4))
  f.prev:SetPoint("RIGHT", f, "RIGHT", 0, 0)
  f.prev:SetPoint("BOTTOM", f, "BOTTOM", 0, 74)
  f.count:ClearAllPoints()
  f.count:SetPoint("TOPLEFT", f.prev, "BOTTOMLEFT", 0, -6)
  f.issue:ClearAllPoints()
  f.issue:SetPoint("TOPLEFT", f.count, "BOTTOMLEFT", 0, -3)
  f.issue:SetPoint("RIGHT", f, "RIGHT", 0, 0)
  TPG.Preview(pg)
end

function TPG.SpellState(pg, r, p)
  local s = get("Skin")
  if not s then return end
  local T = s.T
  local st = pg.st[p.key]
  local txt, col
  if st == "known" then txt, col = "배운 주문", T.success
  elseif st == "name" then txt, col = "배우지 않았을 수 있음", T.warning
  elseif st == "fallback" then txt, col = "이름 확인 필요", T.warning
  else
    local v = pg.vals[p.key]
    if not v or v == "" then txt, col = p.optional and "비워도 됨" or "주문 이름을 적어 주세요", p.optional and T.muted or T.danger
    else
      local fnd = nameFound(v)
      if fnd == true then txt, col = "주문책에 있음", T.success
      elseif fnd == false then txt, col = "주문책에서 못 찾음(아이템이면 괜찮음)", T.warning
      else txt, col = "", T.muted end
    end
  end
  r.state:SetText(txt)
  s.Ink(r.state, col)
end

function TPG.Preview(pg)
  local s = get("Skin")
  local f = pg.form
  if not (s and f and pg.tpl) then return end
  local T = s.T
  local body, miss = TP().Build(pg.tpl, pg.vals)
  pg.body = body
  if not body then
    f.code:SetText("(" .. miss.label .. " 칸을 채우면 여기에 매크로 글이 보여요)")
    s.Ink(f.code, T.muted)
    f.count:SetText("")
    f.issue:SetText("")
    return
  end
  f.code:SetText(body)
  s.Ink(f.code, T.text)
  local chk = MP() and MP().Check(body)
  if not chk then return end
  f.count:SetText(("%d / 255글자 · 오류 %d · 주의 %d · 참고 %d"):format(chk.len, chk.count.E, chk.count.W, chk.count.I))
  s.Ink(f.count, (chk.len > 255 or chk.count.E > 0) and T.danger or T.text2)
  local first
  for _, sev in ipairs({ "E", "W" }) do
    for _, r in ipairs(chk.res) do if r.sev == sev then first = r break end end
    if first then break end
  end
  if first then
    f.issue:SetText((first.line and (first.line .. "줄: ") or "") .. first.msg)
    s.Ink(f.issue, first.sev == "E" and T.danger or T.warning)
  else
    local e = chk.explain[#chk.explain]
    f.issue:SetText(e and ("하는 일: " .. e.text) or "")
    s.Ink(f.issue, T.text2)
  end
end

function TPG.DoCreate(pg)
  if not (pg and pg.tpl) then return end
  if not pg.body then
    local _, miss = TP().Build(pg.tpl, pg.vals)
    out((miss and miss.label or "주문") .. " 칸을 채워 주세요.")
    return "missing"
  end
  local r, a = TPG.Create(pg.name, pg.body, pg.scope)
  TPG.AfterCreate(r, a, pg.name, pg.scope)
  return r
end

-- 만든 뒤 알림 + [내 매크로]로 가서 새 매크로 고르기 (붙여 넣기 탭도 씀)
function TPG.AfterCreate(r, a, name, scope)
  if r == "ok" then
    local nm = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    out("[" .. nm .. "] 매크로를 만들었어요(" .. (scope == "acc" and "공용" or "이 캐릭터") .. "). 게임 매크로 창이나 [내 매크로]에서 단축바로 끌어다 놓고, 직접 눌러 확인해 주세요.")
    local mp = MP()
    if mp then mp.wantSel = { name = nm, scope = scope } end
    local ac = core()
    if ac and type(ac.OpenMain) == "function" then pcall(ac.OpenMain, "growth", "macro", "mine") end
    if mp and mp.page then mp.Refresh(mp.page) end
  elseif r == "combat" then
    out("전투 중에는 매크로를 만들 수 없어요. 전투가 끝난 뒤 눌러 주세요.")
  else
    out(tostring(a or r))
  end
end

-- (0.19.0) 미리보기 글을 "RK 시험" 칸에 넣기
function TPG.DoTest(pg)
  local mp = MP()
  if not (pg and pg.tpl and mp) then return end
  if not pg.body then
    local _, miss = TP().Build(pg.tpl, pg.vals)
    out((miss and miss.label or "주문") .. " 칸을 채워 주세요.")
    return "missing"
  end
  local r, a, c = mp.TestSlot(pg.body)
  mp.TestReport(r, a, c)
  return r
end

-- 코어에 작은 탭으로 등록 (Companion.lua에서 부름)
function TPG.Register(ac)
  if not (type(ac) == "table" and type(ac.RegisterPagePart) == "function" and get("Kit") and TP()) then return false end
  local ok, r = pcall(ac.RegisterPagePart, "growth", "macro", "new", {
    title = "새로 만들기", order = 15, module = ADDON, pageTitle = "전투 매크로", pageOrder = 70,
    build = TPG.Build, onShow = TPG.OnShow,
  })
  return ok and r == true
end
