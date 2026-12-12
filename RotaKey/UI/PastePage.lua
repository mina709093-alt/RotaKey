-- (0.19.0) 메인 창 성장 › 전투 매크로 › [붙여 넣기·AI]
--   왼쪽 카드 "AI에게 물어볼 글": 하고 싶은 일을 적으면, 내 직업·레벨·배운 주문 이름과 WoW Forever 규칙을 담은
--     질문 글을 만들어 줍니다. 애드온은 밖의 AI를 부를 수 없으므로, 사용자가 Ctrl+A, Ctrl+C로 복사해 AI에게 붙여 넣습니다.
--   오른쪽 카드 "받은 매크로 검사": AI의 답을 붙여 넣으면 ``` 줄과 줄 끝 빈칸을 지우고, 글자 수·설명·검사(Engine)를 바로 보여 줍니다.
--     [만들기] = 새 게임 매크로 (TemplatePage.Create와 같은 검사), [RK 시험] = "RK 시험" 칸에 넣어 단축바에서 눌러 보기.
--   검사는 글 모양만 봅니다. 실제 동작은 게임에서 눌러 확인해야 합니다.
local ADDON, NS = ...
NS = NS or {}
local PP = {}
NS.PastePage = PP

local function MP() return NS.MacroPage end
local function TPG() return NS.TemplatePage end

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

local function plainStr(v)
  local f = rawget(_G, "issecretvalue")
  if type(f) == "function" then
    local ok, s = pcall(f, v)
    if not ok or s then return nil end
  end
  return type(v) == "string" and v or nil
end

---------------------------------------------------------------------------
-- 붙여 넣은 글 다듬기
---------------------------------------------------------------------------
-- ``` 줄(언어 이름 포함) 지우기, \r 지우기, 줄 끝 빈칸 지우기, 앞뒤 빈 줄 지우기
function PP.CleanPaste(text)
  text = tostring(text or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
  local lines = {}
  for l in (text .. "\n"):gmatch("(.-)\n") do
    if not l:match("^%s*```") then
      lines[#lines + 1] = (l:gsub("%s+$", ""))
    end
  end
  while #lines > 0 and lines[1] == "" do table.remove(lines, 1) end
  while #lines > 0 and lines[#lines] == "" do table.remove(lines) end
  return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- 내 캐릭터 정보 (질문 글에 넣음)
---------------------------------------------------------------------------
PP.MAX_SPELLS = 80

local function addName(list, seen, name, max)
  name = plainStr(name)
  if name and name ~= "" and not seen[name] and #list < max then
    seen[name] = true
    list[#list + 1] = name
  end
end

-- 배운 주문 이름 (지속 효과·아직 못 배운 주문·길드 줄은 뺌). 새 주문책 API → 예전 API 순서로 시도
function PP.KnownSpells(max)
  max = max or PP.MAX_SPELLS
  local list, seen = {}, {}
  local sb = rawget(_G, "C_SpellBook")
  local enum = rawget(_G, "Enum")
  local bank = type(enum) == "table" and type(enum.SpellBookSpellBank) == "table" and enum.SpellBookSpellBank.Player
  if type(sb) == "table" and type(sb.GetNumSpellBookSkillLines) == "function" and type(sb.GetSpellBookItemInfo) == "function" then
    local future = type(enum) == "table" and type(enum.SpellBookItemType) == "table" and enum.SpellBookItemType.FutureSpell
    local okN, n = pcall(sb.GetNumSpellBookSkillLines)
    for i = 1, okN and tonumber(n) or 0 do
      local okL, line = pcall(sb.GetSpellBookSkillLineInfo, i)
      if okL and type(line) == "table" and not line.isGuild then
        local first = tonumber(line.itemIndexOffset) or 0
        for slot = first + 1, first + (tonumber(line.numSpellBookItems) or 0) do
          local okI, it = pcall(sb.GetSpellBookItemInfo, slot, bank or 0)
          if okI and type(it) == "table" and not it.isPassive and not it.isOffSpec
            and not (future and it.itemType == future) then
            addName(list, seen, it.name, max)
          end
        end
      end
    end
    if #list > 0 then return list end
  end
  local nTabs, tabInfo, itemName = rawget(_G, "GetNumSpellTabs"), rawget(_G, "GetSpellTabInfo"), rawget(_G, "GetSpellBookItemName")
  if type(nTabs) == "function" and type(tabInfo) == "function" and type(itemName) == "function" then
    local passive = rawget(_G, "IsPassiveSpell")
    local okN, n = pcall(nTabs)
    for t = 1, okN and tonumber(n) or 0 do
      local okT, _, _, offset, count = pcall(tabInfo, t)
      if okT then
        for slot = (tonumber(offset) or 0) + 1, (tonumber(offset) or 0) + (tonumber(count) or 0) do
          local okI, name = pcall(itemName, slot, "spell")
          local isPas = false
          if type(passive) == "function" then
            local okP, p = pcall(passive, slot, "spell")
            isPas = okP and p and true or false
          end
          if okI and not isPas then addName(list, seen, name, max) end
        end
      end
    end
  end
  return list
end

function PP.ClassInfo()
  local cls, lvl
  local uc = rawget(_G, "UnitClass")
  if type(uc) == "function" then
    local ok, name = pcall(uc, "player")
    if ok then cls = plainStr(name) end
  end
  local ul = rawget(_G, "UnitLevel")
  if type(ul) == "function" then
    local ok, l = pcall(ul, "player")
    if ok then lvl = tonumber(l) end
  end
  return cls, lvl
end

-- WoW Forever에서 지켜야 할 것 (연구: research/macro_maker/ — 버프·체력·재사용 조건 없음, /interact 없음, 255글자)
PP.RULES = {
  "전체 255글자 이하(한글도 1글자로 셈).",
  "명령은 영어로: #showtooltip, /cast, /castsequence, /use, /target, /assist, /startattack, /stopattack, /stopcasting, /petattack, /petfollow 같은 것.",
  "조건은 [@mouseover,help,nodead] [@target,harm] [mod:shift] [combat] [nocombat] [stealth] [form:1] [nochanneling] 같은 것만. 버프·체력·재사용 대기시간 조건은 없음([nobuff], [hp<50] 등 쓰지 않기).",
  "@focus, @cursor 쓰지 않기.",
  "/run, /script로 전투 중에 판단(if 문)하지 않기. 전투 중에는 막혀요.",
  "/interact 명령은 없음.",
  "도움 주문은 [@mouseover,help,nodead][@target,help,nodead][@player], 공격 주문은 [@mouseover,harm,nodead][@target,harm,nodead] 순서를 쓰기.",
  "주문 이름은 아래 '배운 주문' 목록과 글자 하나까지 똑같이 쓰기. 목록에 없는 주문은 쓰지 말고 따로 알려 주기.",
  "답은 매크로 글만 담은 코드 블록 하나, 그 아래 한두 줄 설명.",
}

-- 질문 글 만들기 (info = { class, level, spells } 를 주면 그것을 씀 → 시험)
function PP.AIText(goal, info)
  info = info or {}
  local cls, lvl = info.class, info.level
  if not (cls or lvl) then cls, lvl = PP.ClassInfo() end
  local spells = info.spells or PP.KnownSpells()
  goal = tostring(goal or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local t = {}
  t[#t + 1] = "WoW Forever(클라이언트 1.60.1) 게임 매크로를 하나 만들어 주세요."
  t[#t + 1] = ""
  t[#t + 1] = "[하고 싶은 일]"
  t[#t + 1] = goal ~= "" and goal or "(여기에 하고 싶은 일을 적어 주세요)"
  t[#t + 1] = ""
  t[#t + 1] = "[내 캐릭터]"
  t[#t + 1] = "직업: " .. tostring(cls or "모름") .. " / 레벨: " .. tostring(lvl or "모름")
  t[#t + 1] = "배운 주문: " .. (#spells > 0 and table.concat(spells, ", ") or "(읽지 못함)")
  t[#t + 1] = ""
  t[#t + 1] = "[꼭 지킬 규칙]"
  for i, r in ipairs(PP.RULES) do t[#t + 1] = i .. ". " .. r end
  return table.concat(t, "\n")
end

---------------------------------------------------------------------------
-- 만들기 · 시험 (화면 없이도 부를 수 있음)
---------------------------------------------------------------------------
function PP.DoCreate(pg)
  local body = PP.CleanPaste(pg and pg.paste or "")
  if body == "" then out("붙여 넣은 매크로 글이 없어요.") return "empty" end
  local tpg = TPG()
  if not tpg then return "fail" end
  local r, a = tpg.Create(pg.name, body, pg.scope)
  tpg.AfterCreate(r, a, pg.name, pg.scope)
  return r
end

function PP.DoTest(pg)
  local mp = MP()
  if not mp then return "fail" end
  local r, a, c = mp.TestSlot(PP.CleanPaste(pg and pg.paste or ""))
  mp.TestReport(r, a, c)
  return r
end

---------------------------------------------------------------------------
-- 화면
---------------------------------------------------------------------------
local SCOPES = { { "char", "이 캐릭터" }, { "acc", "공용" } }

local function caption(s, parent, text, col)
  local fs = s.Text(parent, false, s.TYPE.caption, col or s.T.text2)
  fs:SetText(text or "")
  pcall(fs.SetWordWrap, fs, true)
  return fs
end

local function BuildAsk(pg, s, card)
  local T = s.T
  local b = card.body
  b.cap = caption(s, b, "하고 싶은 일을 적고 [질문 글 만들기]를 누르세요. 내 직업·배운 주문·Forever 규칙이 함께 들어가요.")
  b.cap:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
  b.cap:SetPoint("RIGHT", b, "RIGHT", 0, 0)
  pcall(b.cap.SetMaxLines, b.cap, 2)
  b.make = s.NewButton(b, "질문 글 만들기", "primary", 116, 26)
  b.make:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -32)
  b.make:SetScript("OnClick", function() PP.MakeAsk(pg) end)
  b.goal = s.Input(b, 200, 26)
  b.goal:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -32)
  b.goal:SetPoint("RIGHT", b.make, "LEFT", -6, 0)
  b.goal:SetScript("OnEnterPressed", function(e) e:ClearFocus() PP.MakeAsk(pg) end)
  b.goal:SetScript("OnTextChanged", function(e, user) if user then pg.goal = e:GetText() or "" end end)
  b.out = MP().CodeEdit(b, s, function(_, user)
    -- 읽기 전용: 손으로 바꾸면 만든 글로 되돌림
    if user and pg.ask then b.out:SetCode(pg.ask) b.out.eb:HighlightText() end
  end)
  b.out:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -66)
  b.out:SetPoint("RIGHT", b, "RIGHT", 0, 0)
  b.out:SetPoint("BOTTOM", b, "BOTTOM", 0, 22)
  if b.out.eb.HookScript then
    b.out.eb:HookScript("OnEditFocusGained", function(e) e:HighlightText() end)
  end
  b.copy = caption(s, b, "글을 누르면 전체가 골라져요. Ctrl+C로 복사해서 AI(ChatGPT, Claude 등)에게 붙여 넣으세요.", T.muted)
  b.copy:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 2)
  b.copy:SetPoint("RIGHT", b, "RIGHT", 0, 0)
  pcall(b.copy.SetMaxLines, b.copy, 1)
  pg.ask_ui = b
end

local function BuildCheck(pg, s, card)
  local T = s.T
  local b = card.body
  b.cap = caption(s, b, "AI의 답을 통째로 붙여 넣으세요. ``` 줄은 알아서 지워요.")
  b.cap:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
  b.cap:SetPoint("RIGHT", b, "RIGHT", 0, 0)
  pcall(b.cap.SetMaxLines, b.cap, 1)
  b.code = MP().CodeEdit(b, s, function(text, user)
    if user then pg.paste = text PP.Recheck(pg) end
  end)
  b.code:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -20)
  b.code:SetPoint("RIGHT", b, "RIGHT", 0, 0)
  b.code:SetPoint("BOTTOM", b, "BOTTOM", 0, 116)
  b.count = s.Text(b, true, s.TYPE.caption, T.text2)
  b.count:SetPoint("TOPLEFT", b.code, "BOTTOMLEFT", 0, -6)
  b.count:SetPoint("RIGHT", b, "RIGHT", 0, 0)
  b.issue = caption(s, b, "")
  b.issue:SetPoint("TOPLEFT", b.count, "BOTTOMLEFT", 0, -3)
  b.issue:SetPoint("RIGHT", b, "RIGHT", 0, 0)
  pcall(b.issue.SetMaxLines, b.issue, 2)
  -- 이름 · 칸
  b.nameLabel = s.Text(b, false, s.TYPE.bodyS, T.text2)
  b.nameLabel:SetText("이름 · 칸")
  b.nameLabel:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 42)
  b.name = s.Input(b, 130, 24)
  b.name:SetPoint("LEFT", b.nameLabel, "RIGHT", 8, 0)
  b.name:SetScript("OnEnterPressed", function(e) e:ClearFocus() end)
  b.name:SetScript("OnTextChanged", function(e, user) if user then pg.name = e:GetText() or "" end end)
  b.scope = {}
  local prev = b.name
  for i, v in ipairs(SCOPES) do
    local btn = s.NewButton(b, v[2], "secondary", 72, 24)
    btn:SetPoint("LEFT", prev, "RIGHT", i == 1 and 8 or 6, 0)
    btn:SetScript("OnClick", function() pg.scope = v[1] PP.DrawScope(pg) end)
    btn.val = v[1]
    b.scope[i] = btn
    prev = btn
  end
  b.make = s.NewButton(b, "만들기", "primary", 100, 28)
  b.make:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
  b.make:SetScript("OnClick", function() PP.DoCreate(pg) end)
  b.test = s.NewButton(b, "RK 시험", "secondary", 88, 28)
  b.test:SetPoint("LEFT", b.make, "RIGHT", 6, 0)
  b.test:SetScript("OnClick", function() PP.DoTest(pg) end)
  b.hint = caption(s, b, "[RK 시험]은 진짜 매크로를 바꾸지 않고 시험 칸에만 넣어요.", T.muted)
  b.hint:SetPoint("LEFT", b.test, "RIGHT", 10, 0)
  b.hint:SetPoint("RIGHT", b, "RIGHT", 0, 0)
  pcall(b.hint.SetMaxLines, b.hint, 2)
  pg.chk_ui = b
end

function PP.Build(parent, pg)
  local K, s = get("Kit"), get("Skin")
  if not (K and s and MP() and TPG()) then return end
  PP.page = pg
  pg.goal, pg.paste, pg.name, pg.scope = pg.goal or "", pg.paste or "", pg.name or "새 매크로", pg.scope or "char"
  pg.left = K.Section(parent, "AI에게 물어볼 글")
  pg.right = K.Section(parent, "받은 매크로 검사")
  local function layout()
    local w = K.W(parent)
    local lw = math.floor((w - K.GAP) * 0.46)
    pg.left:ClearAllPoints()
    pg.left:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    pg.left:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
    pg.left:SetWidth(lw)
    pg.right:ClearAllPoints()
    pg.right:SetPoint("TOPLEFT", pg.left, "TOPRIGHT", K.GAP, 0)
    pg.right:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
  end
  K.OnSize(parent, layout)
  layout()
  BuildAsk(pg, s, pg.left)
  BuildCheck(pg, s, pg.right)
  pg.chk_ui.name:SetText(pg.name)
  PP.DrawScope(pg)
  PP.Recheck(pg)
end

function PP.OnShow(pg)
  if pg and pg.chk_ui then PP.Recheck(pg) end
end

function PP.MakeAsk(pg)
  local b = pg and pg.ask_ui
  if not b then return end
  pg.goal = b.goal:GetText() or pg.goal or ""
  pg.ask = PP.AIText(pg.goal)
  b.out:SetCode(pg.ask)
  b.out.eb:SetFocus()
  b.out.eb:HighlightText()
  return pg.ask
end

function PP.DrawScope(pg)
  local b = pg and pg.chk_ui
  if not b then return end
  for _, btn in ipairs(b.scope) do btn:SetKind(btn.val == pg.scope and "selected" or "secondary") end
end

-- 붙여 넣은 글 검사 → 글자 수 · 첫 문제(없으면 하는 일)
function PP.Recheck(pg)
  local s = get("Skin")
  local b = pg and pg.chk_ui
  if not (s and b) then return end
  local T = s.T
  local body = PP.CleanPaste(pg.paste)
  if body == "" then
    b.count:SetText("붙여 넣으면 여기에 글자 수와 검사 결과가 보여요.")
    s.Ink(b.count, T.muted)
    b.issue:SetText("")
    return
  end
  local chk = MP().Check(body)
  pg.chk = chk
  b.count:SetText(("%d / 255글자 · 오류 %d · 주의 %d · 참고 %d"):format(chk.len, chk.count.E, chk.count.W, chk.count.I))
  s.Ink(b.count, (chk.len > 255 or chk.count.E > 0) and T.danger or T.text2)
  local first
  for _, sev in ipairs({ "E", "W" }) do
    for _, r in ipairs(chk.res) do if r.sev == sev then first = r break end end
    if first then break end
  end
  if first then
    b.issue:SetText((first.line and (first.line .. "줄: ") or "") .. first.msg)
    s.Ink(b.issue, first.sev == "E" and T.danger or T.warning)
  else
    local e = chk.explain[#chk.explain]
    b.issue:SetText(e and ("하는 일: " .. e.text) or "")
    s.Ink(b.issue, T.text2)
  end
end

-- 코어에 작은 탭으로 등록 (Companion.lua에서 부름)
function PP.Register(ac)
  if not (type(ac) == "table" and type(ac.RegisterPagePart) == "function" and get("Kit") and MP() and TPG()) then return false end
  local ok, r = pcall(ac.RegisterPagePart, "growth", "macro", "paste", {
    title = "붙여 넣기·AI", order = 17, module = ADDON, pageTitle = "전투 매크로", pageOrder = 70,
    build = PP.Build, onShow = PP.OnShow,
  })
  return ok and r == true
end
