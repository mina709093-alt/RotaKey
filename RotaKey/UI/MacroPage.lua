-- (0.17.0) 메인 창 성장 › 전투 매크로 › [내 매크로] — 게임 매크로 전부 보기 · 설명 · 검사 · 편집 · 안전 저장
--   설계: research/macro_maker/DECISION_REPORT.md (D-1~D-12, 2026-12-12 사용자 승인 "추천대로 진행, 쓰면서 고치자")
--   · 코어 공통 페이지 틀(AzerothCompanion.Get("Kit")) ListDetail로 그립니다(AGENTS.md 0-0절). 예전 창을 띄우지 않음.
--   · 왼쪽: 게임에 있는 매크로 전부(공용 1~120, 캐릭터 121~). RotaKey 그룹이 만든 매크로는 표시.
--   · 오른쪽: 고른 매크로의 한국어 설명(Engine.Explain) + 검사 결과(Engine.Validate) + [편집]
--   · 편집: 여러 줄 입력칸(이 파일의 CodeEdit, 나중에 코어 Kit으로 올릴 후보) + 글자 수 + 바로 검사
--   · 저장(MP.Save) 안전장치
--       1) 255글자(UTF-8 글자 수) 넘으면 저장 안 함
--       2) 편집을 시작한 뒤 게임 쪽 글이 바뀌었으면(drift) 묻기: 덮어쓰기 / 취소 / 게임 쪽 글 불러오기
--       3) 바꾸기 전 글을 기록(매크로마다 최근 10개, RotaKeyDB.macroHistory) → [이전 글]로 편집칸에 되돌림
--       4) 넣은 뒤 다시 읽어(read-back) 실제로 들어간 글을 기준으로 삼음
--       5) 전투 중이면 저장하지 않고 "전투 끝나면 저장"으로 한 개 대기(이 접속 동안만). 전투가 끝나면 2)부터 다시 확인
--   · RotaKey 그룹 매크로를 여기서 고치면 그 그룹은 "적힌 그대로(verbatim)" 저장 방식이 됩니다(0.16.1 가져오기와 같음).
--   · 게임 함수는 모두 pcall 또는 존재 확인 뒤 부릅니다. 비밀값(issecretvalue)은 건너뜀.
local ADDON, NS = ...
NS = NS or {}
local MP = {}
NS.MacroPage = MP

MP.HISTORY_MAX = 10
MP.LIMIT = 255

local function E() return NS.MacroEngine end
local function UI() return rawget(_G, "RotaKeyUI") end
local function DB()
  local db = rawget(_G, "RotaKeyDB")
  return type(db) == "table" and db or nil
end

local function out(msg)
  local ui = UI()
  if ui and ui.out then ui.out(msg) end
end

local function plain(v)
  local f = rawget(_G, "issecretvalue")
  if type(f) == "function" then
    local ok, s = pcall(f, v)
    if not ok or s then return nil end
  end
  return v
end

local function inCombat()
  local f = rawget(_G, "InCombatLockdown")
  return type(f) == "function" and f() and true or false
end

local function normBody(s)
  return (tostring(s or ""):gsub("\r", ""):gsub("%s+$", ""))
end
MP.normBody = normBody

local function now()
  local f = rawget(_G, "time")
  return type(f) == "function" and f() or 0
end

---------------------------------------------------------------------------
-- 자료: 게임 매크로 읽기
---------------------------------------------------------------------------
local function accountMax()
  return tonumber(rawget(_G, "MAX_ACCOUNT_MACROS")) or 120
end

-- 그 이름을 만든 RotaKey 그룹
function MP.GroupOf(name)
  local db = DB()
  if not (db and type(db.groups) == "table" and name) then return nil end
  for _, g in ipairs(db.groups) do
    if g.savedMacro == name then return g end
  end
  return nil
end

local function info(idx)
  local f = rawget(_G, "GetMacroInfo")
  if type(f) ~= "function" then return nil end
  local ok, name, icon, body = pcall(f, idx)
  if not ok then return nil end
  name, icon, body = plain(name), plain(icon), plain(body)
  if type(name) ~= "string" then return nil end
  return name, icon, type(body) == "string" and body or ""
end
MP.Info = info

-- 검사 한 번: 구문 트리 · 결과 · 개수 · 설명
-- (0.19.1) 읽은 그때 이 주문을 쓸 수 있나: true / false(태세·조건·재사용 대기 등) / nil(모름: 주문 이름이 아님, 함수 없음, 비밀값)
--   기력·분노·마나만 모자라면 true(누를 때는 찰 수 있으니)
function MP.SpellUsable(name)
  local cs = rawget(_G, "C_Spell")
  if not (type(cs) == "table" and type(cs.GetSpellInfo) == "function") then return nil end
  local okI, info = pcall(cs.GetSpellInfo, name)
  if not okI or type(info) ~= "table" then return nil end
  local f = cs.IsSpellUsable or rawget(_G, "IsUsableSpell")
  if type(f) ~= "function" then return nil end
  local ok, u, noPower = pcall(f, name)
  if not ok then return nil end
  u, noPower = plain(u), plain(noPower)
  if u == nil then return nil end
  if u or noPower then return true end
  return false
end
MP.env = { spellUsable = function(name) return MP.SpellUsable(name) end }

function MP.Check(body)
  local EN = E()
  if not EN then return nil end
  local tree = EN.Parse(body or "")
  local res = EN.Validate(tree, MP.env, body or "")
  return { tree = tree, res = res, count = EN.Count(res), explain = EN.Explain(tree), len = EN.Len(body or "") }
end

-- 게임 매크로 전부 → { { key, idx, name, icon, body, scope = "acc"|"char", group, chk }, ... }
function MP.ReadAll()
  local list = {}
  local f = rawget(_G, "GetNumMacros")
  if type(f) ~= "function" then return list end
  local ok, nAcc, nChar = pcall(f)
  if not ok then return list end
  nAcc, nChar = tonumber(plain(nAcc)) or 0, tonumber(plain(nChar)) or 0
  local function add(idx, scope)
    local name, icon, body = info(idx)
    if not name then return end
    list[#list + 1] = {
      key = scope .. ":" .. idx .. ":" .. name, idx = idx, name = name, icon = icon, body = body,
      scope = scope, group = MP.GroupOf(name), chk = MP.Check(body),
    }
  end
  for i = 1, nAcc do add(i, "acc") end
  local base = accountMax()
  for i = 1, nChar do add(base + i, "char") end
  return list
end

-- 이름으로 지금 위치 찾기 (만들기·지우기로 번호가 밀릴 수 있어 저장 때마다 다시 찾음)
function MP.IndexOf(name, scope)
  local f = rawget(_G, "GetMacroIndexByName")
  if type(f) ~= "function" then return 0 end
  local ok, idx = pcall(f, name)
  idx = ok and tonumber(plain(idx)) or 0
  -- 같은 이름이 공용·캐릭터에 둘 다 있으면 GetMacroIndexByName은 하나만 줌: 범위가 다르면 목록에서 다시 찾음
  if idx > 0 and scope then
    local isChar = idx > accountMax()
    if (scope == "char") ~= isChar then
      for _, it in ipairs(MP.ReadAll()) do
        if it.name == name and it.scope == scope then return it.idx end
      end
    end
  end
  return idx
end

---------------------------------------------------------------------------
-- 기록 (매크로마다 최근 10개, 새것이 앞)
---------------------------------------------------------------------------
local function histKey(name, scope) return (scope or "char") .. ":" .. tostring(name) end

function MP.History(name, scope)
  local db = DB()
  if not db then return {} end
  local h = type(db.macroHistory) == "table" and db.macroHistory[histKey(name, scope)]
  return type(h) == "table" and h or {}
end

function MP.PushHistory(name, scope, body)
  local db = DB()
  if not db or type(body) ~= "string" then return end
  if type(db.macroHistory) ~= "table" then db.macroHistory = {} end
  local k = histKey(name, scope)
  local h = type(db.macroHistory[k]) == "table" and db.macroHistory[k] or {}
  if h[1] and normBody(h[1].body) == normBody(body) then return end
  table.insert(h, 1, { t = now(), body = body })
  while #h > MP.HISTORY_MAX do table.remove(h) end
  db.macroHistory[k] = h
end

---------------------------------------------------------------------------
-- 저장
---------------------------------------------------------------------------
local function splitLines(body)
  local lines = {}
  for l in (normBody(body) .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = l end
  return lines
end

-- RotaKey 그룹이면 그룹 자료를 게임 글에 맞춤 (적힌 그대로 저장 방식)
local function syncGroup(g, applied)
  if not g then return end
  if g.custom then g.linesBackup, g.linesBackupVerbatim = g.lines, g.verbatim end
  g.custom, g.verbatim, g.lines = true, true, splitLines(applied)
  g.appliedBody = applied
  g.dirty = nil
  local ui = UI()
  if ui and ui.F and ui.F.Refresh then pcall(ui.F.Refresh) end
end

-- job = { name, scope, base = 편집 시작 때 게임 글, body = 새 글 }
-- 돌려줌: "ok", 실제 글, 다르게 들어갔나 / "queued" / "invalid", 이유 / "drift", 지금 게임 글 / "gone" / "fail", 이유
function MP.Save(job, force)
  if type(job) ~= "table" or type(job.name) ~= "string" or type(job.body) ~= "string" then return "fail", "잘못된 요청" end
  local EN = E()
  local len = EN and EN.Len(job.body) or #job.body
  if len > MP.LIMIT then
    return "invalid", ("%d글자예요. %d글자 이하로 줄여야 저장할 수 있어요."):format(len, MP.LIMIT)
  end
  if inCombat() then
    MP.pending = { name = job.name, scope = job.scope, base = job.base, body = job.body }
    MP.WatchCombat()
    return "queued"
  end
  local idx = MP.IndexOf(job.name, job.scope)
  if idx <= 0 then return "gone" end
  local name, icon, cur = info(idx)
  if not name then return "gone" end
  if not force and job.base ~= nil and normBody(cur) ~= normBody(job.base) then return "drift", cur end
  if normBody(cur) ~= normBody(job.body) then MP.PushHistory(job.name, job.scope, cur) end
  local edit = rawget(_G, "EditMacro")
  if type(edit) ~= "function" then return "fail", "EditMacro 없음" end
  local ok, err = pcall(edit, idx, name, icon, job.body)
  if not ok then return "fail", tostring(err) end
  local _, _, back = info(MP.IndexOf(job.name, job.scope))
  local applied = type(back) == "string" and back or job.body
  syncGroup(MP.GroupOf(job.name), applied)
  return "ok", applied, normBody(applied) ~= normBody(job.body)
end

-- 전투가 끝나면 대기한 저장 한 개를 다시 시도 (이 접속 동안만)
local watcher
function MP.WatchCombat()
  if watcher then return end
  local cf = rawget(_G, "CreateFrame")
  if type(cf) ~= "function" then return end
  watcher = cf("Frame")
  watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
  watcher:SetScript("OnEvent", function() MP.RunPending() end)
end

function MP.RunPending()
  local job = MP.pending
  if not job then return nil end
  MP.pending = nil
  local r, a = MP.Save(job)
  if r == "ok" then
    out("[" .. job.name .. "] 전투가 끝나서 미뤄 둔 매크로를 저장했어요.")
  elseif r == "drift" then
    out("[" .. job.name .. "] 전투 중에 게임 쪽 글이 바뀌어서 저장하지 않았어요. 메인 창 › 전투 매크로에서 다시 확인해 주세요.")
    MP.lastDrift = { job = job, cur = a }
  elseif r ~= "queued" then
    out("[" .. job.name .. "] 미뤄 둔 저장을 못 했어요: " .. tostring(a or r))
  end
  if MP.page then MP.Refresh(MP.page) end
  return r
end

---------------------------------------------------------------------------
-- 화면 (코어 Kit)
---------------------------------------------------------------------------
local function core()
  local ac = rawget(_G, "AzerothCompanion")
  return type(ac) == "table" and ac or nil
end
local function Kit()
  local ac = core()
  if not (ac and type(ac.Get) == "function") then return nil end
  local ok, k = pcall(ac.Get, "Kit")
  return ok and type(k) == "table" and k or nil
end
local function Skin()
  local ac = core()
  if not (ac and type(ac.Get) == "function") then return nil end
  local ok, s = pcall(ac.Get, "Skin")
  return ok and type(s) == "table" and s or nil
end
function MP.Active() return Kit() ~= nil and Skin() ~= nil end

local SEV = { E = { "오류", "danger" }, W = { "주의", "warning" }, I = { "참고", "info" } }
local SCOPE = { acc = "공용", char = "이 캐릭터" }
local FILTERS = { { "all", "전체" }, { "char", "이 캐릭터" }, { "acc", "공용" }, { "rk", "RotaKey 그룹" } }

local function firstLine(body)
  for l in (tostring(body or "") .. "\n"):gmatch("(.-)\n") do
    local t = l:gsub("^%s+", "")
    if t ~= "" and t:sub(1, 1) ~= "#" then return t end
  end
  return "(빈 매크로)"
end

-- 설명 글 (줄마다, 갈래는 들여쓰기).
--   (0.19.1) 화면에 보이는 줄 수로 자름: maxLines(기본 10) · perLine(한 줄에 들어가는 글자 수, 기본 44).
--   긴 줄은 접혀 두 줄 이상이 되므로 그만큼 셈. 넘치면 마지막 줄에 "… N줄 더"
function MP.ExplainText(chk, maxLines, perLine)
  if not chk then return "" end
  maxLines, perLine = maxLines or 10, perLine or 44
  local EN = E()
  local function cost(txt)
    local n = EN and EN.Len(txt) or #txt
    return 1 + math.floor(math.max(0, n - 1) / perLine)
  end
  local rows = {}
  for _, it in ipairs(chk.explain or {}) do
    rows[#rows + 1] = ("%d줄 · %s"):format(it.line, it.text or "")
    for _, b in ipairs(it.branches or {}) do rows[#rows + 1] = "      · " .. b end
  end
  if #rows == 0 then return "빈 매크로예요." end
  local t, used = {}, 0
  for i, r in ipairs(rows) do
    local c = cost(r)
    local last = i == #rows
    if used + c > (last and maxLines or maxLines - 1) then
      t[#t + 1] = ("… 설명 %d줄 더 (전체는 [편집]에서)"):format(#rows - i + 1)
      break
    end
    t[#t + 1] = r
    used = used + c
  end
  return table.concat(t, "\n")
end

-- (0.19.1) 상세 카드 크기 → 설명 글에 쓸 줄 수·한 줄 글자 수 (아래 검사 목록 2줄과 단추 줄 자리를 남김)
function MP.ExplainFit(pg)
  local K = Kit()
  local d = pg and pg.P and pg.P.detail
  local h = K and K.H and K.H(d) or 452
  local w = K and K.W and K.W(d) or 400
  local lines = math.floor((h - 290) / 15)
  return math.max(3, math.min(14, lines)), math.max(20, math.floor(w / 12.5))
end

-- 검사 결과 → 목록 줄 (Kit.List item)
function MP.IssueItems(chk, T)
  local items = {}
  for i, r in ipairs(chk and chk.res or {}) do
    local sv = SEV[r.sev] or SEV.I
    items[#items + 1] = {
      key = i, title = r.msg,
      sub = (r.line and (r.line .. "줄") or "전체") .. " · 근거: " .. tostring(r.ev or "-"),
      pill = { sv[1], T and T[sv[2]] },
    }
  end
  if #items == 0 then
    items[1] = { key = "ok", title = "문제를 찾지 못했어요.", sub = "검사는 글 모양만 봐요. 실제 동작은 게임에서 눌러 확인해 주세요.",
      pill = { "통과", T and T.success } }
  end
  return items
end

local function countText(c)
  return ("오류 %d · 주의 %d · 참고 %d"):format(c.E, c.W, c.I)
end

-- 목록 줄
function MP.ListItem(it, T)
  local c = it.chk and it.chk.count or { E = 0, W = 0, I = 0 }
  local pill
  if c.E > 0 then pill = { "오류 " .. c.E, T and T.danger }
  elseif c.W > 0 then pill = { "주의 " .. c.W, T and T.warning }
  elseif it.group then pill = { "RotaKey", T and T.accent } end
  return {
    key = it.key, title = it.name, sub = firstLine(it.body), icon = it.icon,
    right = ("%d/%d"):format(it.chk and it.chk.len or 0, MP.LIMIT), pill = pill,
  }
end

function MP.Filter(list, mode, q)
  local res = {}
  q = q and q ~= "" and q:lower() or nil
  for _, it in ipairs(list) do
    local ok = mode == "all" or mode == nil or (mode == "rk" and it.group ~= nil) or it.scope == mode
    if ok and q then
      ok = it.name:lower():find(q, 1, true) ~= nil or it.body:lower():find(q, 1, true) ~= nil
    end
    if ok then res[#res + 1] = it end
  end
  return res
end

-- 여러 줄 입력칸 (B안: bg1 바탕 + 테두리, 누르고 있으면 청록 테두리). 휠·커서 따라 넘김
local function CodeEdit(parent, s, onChange)
  local T = s.T
  local box = CreateFrame("Frame", nil, parent)
  box.bg = box:CreateTexture(nil, "BACKGROUND")
  box.bg:SetAllPoints(box)
  s.Solid(box.bg, T.bg1, 1)
  box.edge = s.Edge(box, T.lineStrong, 1)
  local sf = CreateFrame("ScrollFrame", nil, box)
  sf:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -8)
  sf:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -8, 8)
  local eb = CreateFrame("EditBox", nil, sf)
  eb:SetMultiLine(true)
  eb:SetAutoFocus(false)
  pcall(eb.SetMaxLetters, eb, 0)
  if eb.SetFontObject then pcall(eb.SetFontObject, eb, "ChatFontNormal") end
  s.Font(eb, false, s.TYPE.body)
  if eb.SetTextColor then eb:SetTextColor(T.text[1], T.text[2], T.text[3], 1) end
  eb:SetWidth(300)
  eb:SetHeight(200)
  sf:SetScrollChild(eb)
  local function fitWidth()
    local w = tonumber(sf:GetWidth()) or 0
    if w > 20 then eb:SetWidth(w - 4) end
  end
  sf:SetScript("OnSizeChanged", fitWidth)
  local function scrollTo(v)
    local max = tonumber(sf.GetVerticalScrollRange and sf:GetVerticalScrollRange()) or 0
    if v > max then v = max end
    if v < 0 then v = 0 end
    sf:SetVerticalScroll(v)
  end
  sf:EnableMouseWheel(true)
  sf:SetScript("OnMouseWheel", function(self, d) scrollTo((tonumber(self:GetVerticalScroll()) or 0) - (d or 0) * 20) end)
  eb:SetScript("OnCursorChanged", function(_, _, y, _, h)
    local top, cur = -(tonumber(y) or 0), tonumber(sf:GetVerticalScroll()) or 0
    local sh = tonumber(sf:GetHeight()) or 0
    h = tonumber(h) or 14
    if top < cur then scrollTo(top) elseif sh > 0 and top + h > cur + sh then scrollTo(top + h - sh) end
  end)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  eb:SetScript("OnEditFocusGained", function() box.edge:Color(T.accent, 1) end)
  eb:SetScript("OnEditFocusLost", function() box.edge:Color(T.lineStrong, 1) end)
  eb:SetScript("OnTextChanged", function(self, user) if onChange then onChange(self:GetText() or "", user) end end)
  box:EnableMouse(true)
  box:SetScript("OnMouseDown", function() eb:SetFocus() end)
  box.sf, box.eb = sf, eb
  function box.SetCode(self, t) self.eb:SetText(t or "") pcall(self.eb.SetCursorPosition, self.eb, 0) scrollTo(0) end
  function box.GetCode(self) return self.eb:GetText() or "" end
  box.fitWidth = fitWidth
  return box
end
MP.CodeEdit = CodeEdit

-- 편집 화면 (상세 카드 안, 보기 화면과 번갈아 보임)
local function BuildEditor(pg, s)
  local T = s.T
  local host = pg.P.detailCard.body
  local ed = CreateFrame("Frame", nil, host)
  ed:SetAllPoints(host)
  ed:Hide()
  ed.title = s.Text(ed, true, s.TYPE.titleM, T.text)
  ed.title:SetPoint("TOPLEFT", ed, "TOPLEFT", 0, 0)
  ed.title:SetPoint("RIGHT", ed, "RIGHT", -96, 0)
  -- (0.19.0) 쓰던 글을 "RK 시험" 칸에 넣어 단축바에서 눌러 보기(진짜 매크로는 안 바뀜)
  ed.test = s.NewButton(ed, "RK 시험", "secondary", 88, 22)
  ed.test:SetPoint("TOPRIGHT", ed, "TOPRIGHT", 0, 0)
  ed.test:SetScript("OnClick", function() MP.TestReport(MP.TestSlot(ed.code:GetCode())) end)
  ed.hint = s.Text(ed, false, s.TYPE.caption, T.text2)
  ed.hint:SetPoint("TOPLEFT", ed.title, "BOTTOMLEFT", 0, -4)
  ed.hint:SetPoint("RIGHT", ed, "RIGHT", 0, 0)
  ed.hint:SetText("한 줄에 명령 하나. 저장하기 전까지는 게임 매크로가 바뀌지 않아요.")
  ed.code = CodeEdit(ed, s, function(text) MP.OnEditText(pg, text) end)
  ed.code:SetPoint("TOPLEFT", ed.hint, "BOTTOMLEFT", 0, -8)
  ed.code:SetPoint("RIGHT", ed, "RIGHT", 0, 0)
  ed.code:SetPoint("BOTTOM", ed, "BOTTOM", 0, 92)
  ed.count = s.Text(ed, true, s.TYPE.bodyS, T.text2)
  ed.count:SetPoint("TOPLEFT", ed.code, "BOTTOMLEFT", 0, -8)
  ed.issue = s.Text(ed, false, s.TYPE.bodyS, T.text2)
  ed.issue:SetPoint("TOPLEFT", ed.count, "BOTTOMLEFT", 0, -4)
  ed.issue:SetPoint("RIGHT", ed, "RIGHT", 0, 0)
  pcall(ed.issue.SetWordWrap, ed.issue, true)
  pcall(ed.issue.SetMaxLines, ed.issue, 2)
  ed.save = s.NewButton(ed, "저장", "primary", 96, 28)
  ed.save:SetPoint("BOTTOMLEFT", ed, "BOTTOMLEFT", 0, 0)
  ed.save:SetScript("OnClick", function() MP.DoSave(pg) end)
  ed.cancel = s.NewButton(ed, "취소", "secondary", 80, 28)
  ed.cancel:SetPoint("LEFT", ed.save, "RIGHT", 6, 0)
  ed.cancel:SetScript("OnClick", function() MP.StopEdit(pg) end)
  ed.prev = s.NewButton(ed, "이전 글", "secondary", 100, 28)
  ed.prev:SetPoint("LEFT", ed.cancel, "RIGHT", 6, 0)
  ed.prev:SetScript("OnClick", function() MP.PrevBody(pg) end)
  ed.reset = s.NewButton(ed, "처음 글로", "ghost", 90, 28)
  ed.reset:SetPoint("LEFT", ed.prev, "RIGHT", 6, 0)
  ed.reset:SetScript("OnClick", function()
    if pg.edit then ed.code:SetCode(pg.edit.base) MP.OnEditText(pg, pg.edit.base) end
  end)
  pg.ed = ed
  return ed
end

function MP.Build(parent, pg)
  local K, s = Kit(), Skin()
  if not (K and s) then return end
  MP.page = pg
  pg.mode, pg.q = pg.mode or "all", ""
  pg.P = K.ListDetail(parent, {
    toolbar = true, stats = 3, ratio = 0.42,
    listTitle = "게임 매크로", detailTitle = "설명 · 검사",
    list = { twoLine = true, rowH = 44, rightW = 56, titleW = 140, empty = "게임에 매크로가 없어요.",
      onSelect = function(it) MP.Select(pg, it.key) end },
  })
  pg.P.toolbar:SetPills(FILTERS, pg.mode, function(k) pg.mode = k pg.P.toolbar:SetCurrent(k) MP.Draw(pg) end)
  pg.P.toolbar:AddSearch(170, function(q) pg.q = q MP.Draw(pg) end, "이름·내용 검색")
  pg.P.toolbar:SetPrimary("다시 읽기", function() MP.Refresh(pg) end, 96)
  BuildEditor(pg, s)
  -- 게임 매크로가 바뀌면(게임 매크로 창, 예전 그룹 편집 등) 보이는 동안 다시 읽음
  local ev = CreateFrame("Frame", nil, parent)
  ev:RegisterEvent("UPDATE_MACROS")
  ev:SetScript("OnEvent", function()
    if parent.IsVisible and parent:IsVisible() then MP.Refresh(pg) else pg.stale = true end
  end)
  pg.ev = ev
end

function MP.OnShow(pg)
  if pg and pg.P and (pg.stale or not pg.list) then pg.stale = nil MP.Refresh(pg) end
end

function MP.Refresh(pg)
  pg = pg or MP.page
  if not (pg and pg.P) then return end
  pg.list = MP.ReadAll()
  MP.Draw(pg)
end

function MP.Find(pg, key)
  for _, it in ipairs(pg.list or {}) do if it.key == key then return it end end
end

function MP.Draw(pg)
  local s = Skin()
  if not (pg and pg.P and s) then return end
  local T = s.T
  local list = pg.list or {}
  local nAcc, nChar, nRk, nBad = 0, 0, 0, 0
  for _, it in ipairs(list) do
    if it.scope == "acc" then nAcc = nAcc + 1 else nChar = nChar + 1 end
    if it.group then nRk = nRk + 1 end
    if it.chk and it.chk.count.E > 0 then nBad = nBad + 1 end
  end
  local st = pg.P.stats
  st:Set(1, "게임 매크로", #list, ("공용 %d · 이 캐릭터 %d"):format(nAcc, nChar))
  st:Set(2, "검사 오류", nBad, nBad > 0 and "오류가 있는 매크로는 눌러도 일부가 동작하지 않아요" or "글 모양 검사 기준",
    nBad > 0 and T.danger or T.success)
  st:Set(3, "RotaKey 그룹 매크로", nRk, "[그룹] 화면에서 만든 매크로")
  local items = {}
  for _, it in ipairs(MP.Filter(list, pg.mode, pg.q)) do items[#items + 1] = MP.ListItem(it, T) end
  pg.P.list:SetItems(items, true)
  -- (0.18.0) [새로 만들기]에서 막 만든 매크로를 골라 둠
  if MP.wantSel then
    for _, it in ipairs(list) do
      if it.name == MP.wantSel.name and it.scope == MP.wantSel.scope then pg.sel = it.key pg.mode = "all" end
    end
    MP.wantSel = nil
    if pg.mode == "all" then
      pg.P.toolbar:SetCurrent("all")
      items = {}
      for _, it in ipairs(MP.Filter(list, "all", pg.q)) do items[#items + 1] = MP.ListItem(it, T) end
      pg.P.list:SetItems(items, true)
    end
  end
  if pg.sel and not MP.Find(pg, pg.sel) then pg.sel = nil end
  if not pg.sel and items[1] then pg.sel = items[1].key end
  pg.P.list:Select(pg.sel)
  if not pg.edit then MP.ShowDetail(pg) end
end

function MP.Select(pg, key)
  if pg.edit then
    -- 편집 중에는 다른 매크로로 옮기지 않음(쓰던 글을 잃지 않게)
    pg.P.list:Select(pg.edit.key)
    MP.Status(pg, "편집 중이에요. 저장하거나 취소한 뒤 골라 주세요.", "warning")
    return
  end
  pg.sel = key
  MP.Status(pg, nil) -- (0.19.1) 남아 있던 알림 띠 지움
  MP.ShowDetail(pg)
end

function MP.Status(pg, text, col)
  local s = Skin()
  if not (pg and pg.P and s) then return end
  pg.P.detailCard:SetHeadPill(text, col and s.T[col] or nil)
end

function MP.ShowDetail(pg)
  local s = Skin()
  if not (pg and pg.P and s) then return end
  local T = s.T
  local it = pg.sel and MP.Find(pg, pg.sel)
  pg.ed:Hide()
  pg.P.detail:Show()
  if not it then pg.P.detail:ShowItem(nil) return end
  local c = it.chk.count
  local sub = ("%s 매크로 · %d/%d글자"):format(SCOPE[it.scope] or "", it.chk.len, MP.LIMIT)
  if it.group then sub = sub .. " · RotaKey 그룹 '" .. tostring(it.group.name) .. "'" end
  local state, scol = "게임에 있는 그대로", T.text
  if MP.pending and MP.pending.name == it.name then state, scol = "전투가 끝나면 저장 대기 중", T.warning end
  local nh = #MP.History(it.name, it.scope)
  local buttons = { { "편집", "primary", function() MP.StartEdit(pg) end, 90 } }
  if it.group then
    buttons[#buttons + 1] = { "그룹 화면", "secondary", function()
      local ac = core()
      if ac and type(ac.OpenMain) == "function" then pcall(ac.OpenMain, "growth", "macro", "groups") end
    end, 130 }
  end
  pg.P.detail:ShowItem({
    title = it.name, sub = sub,
    kv = {
      { "검사", countText(c), c.E > 0 and T.danger or (c.W > 0 and T.warning or T.success) },
      { "상태", state, scol },
      { "바꾼 기록", nh > 0 and (nh .. "개 (편집 화면 [이전 글])") or "없음" },
    },
    text = MP.ExplainText(it.chk, MP.ExplainFit(pg)),
    listTitle = it.name == MP.TEST_NAME and "시험 기록 (최근 것이 위) · 검사 결과" or "검사 결과",
    list = it.name == MP.TEST_NAME and MP.TestItems(it.chk, T) or MP.IssueItems(it.chk, T),
    buttons = buttons,
  })
end

function MP.StartEdit(pg)
  local it = pg.sel and MP.Find(pg, pg.sel)
  if not it then return end
  pg.edit = { key = it.key, name = it.name, scope = it.scope, base = it.body, hist = 0 }
  pg.P.detail:Hide()
  pg.ed:Show()
  pg.ed.title:SetText("편집: " .. it.name)
  pg.ed.code.fitWidth()
  pg.ed.code:SetCode(it.body)
  MP.OnEditText(pg, it.body)
  MP.Status(pg, nil)
end

function MP.StopEdit(pg)
  pg.edit = nil
  MP.Status(pg, nil) -- (0.19.1) "편집 중이에요" 띠가 남던 문제
  pg.ed.code.eb:ClearFocus()
  MP.Refresh(pg)
end

function MP.OnEditText(pg, text)
  local s = Skin()
  if not (pg and pg.ed and s) then return end
  local T = s.T
  local chk = MP.Check(text)
  if not chk then return end
  local over = chk.len > MP.LIMIT
  pg.ed.count:SetText(("%d / %d글자 · %s"):format(chk.len, MP.LIMIT, countText(chk.count)))
  s.Ink(pg.ed.count, over and T.danger or (chk.count.E > 0 and T.danger or T.text2))
  local first
  for _, sev in ipairs({ "E", "W", "I" }) do
    for _, r in ipairs(chk.res) do if r.sev == sev then first = r break end end
    if first then break end
  end
  if first then
    pg.ed.issue:SetText((first.line and (first.line .. "줄: ") or "") .. first.msg)
    s.Ink(pg.ed.issue, first.sev == "E" and T.danger or (first.sev == "W" and T.warning or T.text2))
  else
    pg.ed.issue:SetText("문제를 찾지 못했어요.")
    s.Ink(pg.ed.issue, T.success)
  end
  local nh = pg.edit and #MP.History(pg.edit.name, pg.edit.scope) or 0
  pg.ed.prev:SetLabel(nh > 0 and ("이전 글 " .. nh) or "이전 글 없음")
end

-- [이전 글]: 기록을 차례로 편집칸에 넣음(저장은 따로)
function MP.PrevBody(pg)
  local e = pg.edit
  if not e then return end
  local h = MP.History(e.name, e.scope)
  if #h == 0 then MP.Status(pg, "기록이 없어요.", "text2") return end
  e.hist = (e.hist % #h) + 1
  pg.ed.code:SetCode(h[e.hist].body)
  MP.OnEditText(pg, h[e.hist].body)
  MP.Status(pg, ("이전 글 %d/%d (저장해야 바뀌어요)"):format(e.hist, #h), "info")
end

local function finish(pg, r, a, b)
  local e = pg.edit
  if r == "ok" then
    out("[" .. e.name .. "] 저장했어요." .. (b and " 게임이 글을 조금 바꿔 넣었어요. 지금 보이는 글이 실제 들어간 글이에요." or ""))
    pg.edit = nil
    MP.Refresh(pg)
    MP.Status(pg, b and "저장됨 (게임이 글을 고침)" or "저장됨", b and "warning" or "success")
  elseif r == "queued" then
    MP.Status(pg, "전투 중: 끝나면 저장", "warning")
    out("[" .. e.name .. "] 전투 중이라 전투가 끝나면 저장할게요. 그 사이 게임 쪽 글이 바뀌면 저장하지 않아요.")
    pg.edit = nil
    pg.ed:Hide()
    MP.ShowDetail(pg)
  elseif r == "drift" then
    local pop = rawget(_G, "StaticPopup_Show")
    if type(pop) == "function" then
      pop("ROTAKEY_PAGE_DRIFT", e.name, a, { pg = pg, cur = a })
    end
  elseif r == "invalid" then
    MP.Status(pg, "저장 안 됨: 너무 김", "danger")
    out(a)
  elseif r == "gone" then
    MP.Status(pg, "게임에 그 매크로가 없어요", "danger")
    out("[" .. e.name .. "] 게임에서 이 매크로를 찾지 못했어요. 지워졌거나 이름이 바뀌었을 수 있어요. [취소] 뒤 [다시 읽기]를 눌러 주세요.")
  else
    MP.Status(pg, "저장 못 함", "danger")
    out("[" .. e.name .. "] 저장하지 못했어요: " .. tostring(a))
  end
end

function MP.DoSave(pg, force)
  local e = pg and pg.edit
  if not e then return end
  local body = pg.ed.code:GetCode()
  local r, a, b = MP.Save({ name = e.name, scope = e.scope, base = e.base, body = body }, force)
  finish(pg, r, a, b)
  return r
end

local pops = rawget(_G, "StaticPopupDialogs")
if type(pops) == "table" then
  pops["ROTAKEY_PAGE_DRIFT"] = {
    text = "게임에 있는 [%s] 매크로가 편집을 시작한 뒤 바뀌었어요(게임 매크로 창이나 다른 애드온).\n\n지금 게임 쪽 글:\n%s\n\n[덮어쓰기]: 내가 쓴 글로 바꿈(게임 쪽 글은 기록에 남음)\n[게임 쪽 글 불러오기]: 편집칸을 게임 쪽 글로 바꿈",
    button1 = "덮어쓰기",
    button2 = "취소",
    button3 = "게임 쪽 글 불러오기",
    OnAccept = function(_, data) if data and data.pg then MP.DoSave(data.pg, true) end end,
    OnAlt = function(_, data)
      local pg = data and data.pg
      if not (pg and pg.edit) then return end
      pg.edit.base = data.cur
      pg.ed.code:SetCode(data.cur)
      MP.OnEditText(pg, data.cur)
      MP.Status(pg, "게임 쪽 글을 불러왔어요", "info")
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
  }
end

---------------------------------------------------------------------------
-- (0.19.0) "RK 시험" 칸 (결정 D-7): 시험 글을 캐릭터 매크로 한 칸에만 넣고, 사용자가 단축바에서 직접 누름.
--   진짜 매크로는 건드리지 않음. 칸이 없으면 이 캐릭터 칸에 새로 만들고(남은 칸이 없으면 알림), 있으면 글만 바꿈.
--   넣은 뒤 5분 동안 내 시전 결과(성공·실패·오류 글)를 기록 → [내 매크로]에서 "RK 시험"을 고르면 보임(이 접속 동안만).
---------------------------------------------------------------------------
MP.TEST_NAME = "RK 시험"
MP.TEST_SECONDS = 300
MP.TEST_LOG_MAX = 8   -- 화면에 보이는 수
MP.TEST_KEEP = 40     -- (0.19.1) 저장해 두는 수 (RotaKeyDB.testLog, 캐릭터별)
MP.testLog = MP.testLog or {}

-- (0.19.1) 시험 기록: 저장 변수가 있으면 거기(/reload 뒤에도 남아 파일로 볼 수 있음), 없으면 이 접속 동안만
function MP.TestLog()
  local db = DB()
  if db then
    if type(db.testLog) ~= "table" then db.testLog = {} end
    MP.testLog = db.testLog
  end
  return MP.testLog
end

local function gameTime()
  local f = rawget(_G, "GetTime")
  return type(f) == "function" and (tonumber(f()) or 0) or 0
end

local function wallTime()
  local f = rawget(_G, "time")
  if type(f) ~= "function" then
    local o = rawget(_G, "os")
    f = type(o) == "table" and o.time or nil
  end
  return type(f) == "function" and f() or 0
end

local addLog -- 아래 기록 부분에서 정함

-- 돌려줌: "ok", 번호, 새로 만들었나 / "combat" / "invalid", 이유 / "full" / "fail", 이유
function MP.TestSlot(body)
  if type(body) ~= "string" or normBody(body) == "" then return "invalid", "시험할 글이 비어 있어요." end
  local EN = E()
  local len = EN and EN.Len(body) or #body
  if len > MP.LIMIT then return "invalid", ("%d글자예요. 255글자 이하여야 게임에 넣을 수 있어요."):format(len) end
  if inCombat() then return "combat" end
  local idx = MP.IndexOf(MP.TEST_NAME, "char")
  local created = false
  if idx > 0 then
    local edit = rawget(_G, "EditMacro")
    if type(edit) ~= "function" then return "fail", "EditMacro를 쓸 수 없어요." end
    local name, icon = info(idx)
    local ok, err = pcall(edit, idx, name or MP.TEST_NAME, icon or 134400, body)
    if not ok then return "fail", tostring(err) end
  else
    local f = rawget(_G, "GetNumMacros")
    local nChar = 0
    if type(f) == "function" then
      local ok, _, c = pcall(f)
      nChar = ok and tonumber(c) or 0
    end
    local maxChar = tonumber(rawget(_G, "MAX_CHARACTER_MACROS")) or 18
    if nChar >= maxChar then return "full" end
    local make = rawget(_G, "CreateMacro")
    if type(make) ~= "function" then return "fail", "CreateMacro를 쓸 수 없어요." end
    local ok, r = pcall(make, MP.TEST_NAME, 134400, body, true)
    if not ok then return "fail", tostring(r) end
    created = true
    idx = MP.IndexOf(MP.TEST_NAME, "char")
  end
  MP.testUntil = gameTime() + MP.TEST_SECONDS
  MP.WatchTest()
  addLog({ t = gameTime(), put = true, text = "시험 글을 넣음 (" .. tostring(len) .. "글자)", body = body })
  -- (0.19.2) 넣은 글은 따로 보관(연타 기록에 밀려 사라지지 않게)
  local db = DB()
  if db then db.testLast = { body = body, at = wallTime(), t = gameTime() } end
  MP.testLast = { body = body, t = gameTime() }
  return "ok", idx, created
end

function MP.TestReport(r, a, created)
  if r == "ok" then
    if created then
      out("[" .. MP.TEST_NAME .. "] 시험 칸을 이 캐릭터 매크로에 만들었어요. 게임 매크로 창(/macro)에서 '" .. MP.TEST_NAME .. "'을 단축바에 한 번만 올려 두세요. 다음부터는 [RK 시험]을 누르면 그 칸의 글만 바뀌어요.")
      local pick = rawget(_G, "PickupMacro")
      if type(pick) == "function" and type(a) == "number" and a > 0 then pcall(pick, a) end
    else
      out("[" .. MP.TEST_NAME .. "] 칸에 시험 글을 넣었어요. 단축바의 '" .. MP.TEST_NAME .. "'을 눌러 보세요. 5분 동안 시전 결과를 기록해요.")
    end
  elseif r == "combat" then
    out("전투 중에는 시험 칸을 바꿀 수 없어요. 전투가 끝난 뒤 눌러 주세요.")
  elseif r == "full" then
    out("이 캐릭터 매크로 칸이 가득 차서 '" .. MP.TEST_NAME .. "' 칸을 만들 수 없어요. 매크로 하나를 지우거나 공용으로 옮긴 뒤 다시 눌러 주세요.")
  else
    out(tostring(a or r))
  end
  if MP.page and r == "ok" then MP.page.stale = true end
end

-- (0.19.2) 같은 누름(같은 GetTime 값)에서 생긴 기록은 한 줄로 묶고, 같은 글은 한 번만
MP.SAME_PRESS = 0.02
function addLog(e)
  local log = MP.TestLog()
  e.at = e.at or wallTime()
  local top = log[1]
  if not e.put and top and not top.put and math.abs((tonumber(top.t) or -1) - (tonumber(e.t) or 0)) <= MP.SAME_PRESS then
    top.parts = top.parts or { { ok = top.ok, text = top.text } }
    local dup
    for _, p in ipairs(top.parts) do if p.text == e.text then dup = true end end
    if not dup then
      top.parts[#top.parts + 1] = { ok = e.ok, text = e.text }
      local t = {}
      for _, p in ipairs(top.parts) do t[#t + 1] = p.text end
      top.text = table.concat(t, " · ")
    end
    top.ok = top.ok or e.ok
  else
    if not e.put then e.parts = { { ok = e.ok, text = e.text } } end
    table.insert(log, 1, e)
  end
  while #log > MP.TEST_KEEP do table.remove(log) end
  if MP.page and MP.page.P and not MP.page.edit then
    local it = MP.page.sel and MP.Find(MP.page, MP.page.sel)
    if it and it.name == MP.TEST_NAME then MP.ShowDetail(MP.page) end
  end
end

local function spellNameOf(id)
  local cs = rawget(_G, "C_Spell")
  if type(cs) == "table" and type(cs.GetSpellInfo) == "function" then
    local ok, inf = pcall(cs.GetSpellInfo, id)
    if ok and type(inf) == "table" then return plain(inf.name) end
  end
  return nil
end

-- 기록할 일: 시전 성공 / 실패 / 오류 글 (시험 칸에 글을 넣은 뒤 5분 동안만)
function MP.OnTestEvent(ev, a1, a2, a3)
  if not (MP.testUntil and gameTime() <= MP.testUntil) then return end
  local t = gameTime()
  if ev == "UNIT_SPELLCAST_SUCCEEDED" and a1 == "player" then
    addLog({ t = t, ok = true, text = (spellNameOf(plain(a3)) or ("주문 " .. tostring(plain(a3)))) .. " 시전 성공" })
  elseif ev == "UNIT_SPELLCAST_FAILED" and a1 == "player" then
    addLog({ t = t, ok = false, text = (spellNameOf(plain(a3)) or ("주문 " .. tostring(plain(a3)))) .. " 시전 실패" })
  elseif ev == "UI_ERROR_MESSAGE" then
    local msg = plain(a2)
    if type(msg) == "string" and msg ~= "" then addLog({ t = t, ok = false, text = "오류 글: " .. msg }) end
  end
end

local testWatcher
function MP.WatchTest()
  if testWatcher then return end
  local cf = rawget(_G, "CreateFrame")
  if type(cf) ~= "function" then return end
  testWatcher = cf("Frame")
  if testWatcher.RegisterUnitEvent then
    testWatcher:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    testWatcher:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
  end
  testWatcher:RegisterEvent("UI_ERROR_MESSAGE")
  testWatcher:SetScript("OnEvent", function(_, ev, ...) MP.OnTestEvent(ev, ...) end)
end

-- (0.19.2) 마지막으로 넣은 뒤의 기록을 훑어 실패 원인을 한국어로 요약
--   게임 오류 글(한국어 클라이언트)의 낱말로 나눔. 돌려줌: { { key, title, sub, n }, ... } (많은 것부터)
MP.CAUSES = {
  { key = "stance", find = { "태세에서만", "형상에서만", "변신 상태에서만" },
    title = "태세·형상을 바꾼 그 누름에는 그 태세 기술이 안 나가요",
    sub = "태세는 누름이 끝난 뒤에 바뀌어요. 한 번 더 누르거나, 태세를 미리 맞춰 두세요." },
  { key = "cd", find = { "준비가 되지 않았" },
    title = "재사용 대기 중에 눌렀어요",
    sub = "태세 바꾸기는 1초, 기술은 각자 재사용 대기가 있어요. 태세가 왔다 갔다 하는 매크로면 매번 막혀요." },
  { key = "power", find = { "분노가 부족", "기력이 부족", "마나가 부족", "집중이 부족", "룬 마력이 부족" },
    title = "분노·기력·마나가 모자랐어요",
    sub = "자원이 차면 나가요. 자원이 드는 기술을 앞에 두면 뒤 줄이 막힐 수 있어요." },
  { key = "target", find = { "올바른 대상", "대상이 없", "공격할 대상", "대상이 너무 멉", "시야", "대상을 선택" },
    title = "대상 문제(대상 없음·아군·거리)",
    sub = "적을 대상으로 잡고 거리 안에서 눌러 주세요. 마우스 올린 대상 조건이면 마우스를 적 위에 두세요." },
}

function MP.TestCauses(log)
  local count, any = {}, false
  for _, e in ipairs(log or MP.TestLog()) do
    if e.put then break end
    if e.ok then any = true end
    for _, p in ipairs(e.parts or { { text = e.text } }) do
      local txt = tostring(p.text or "")
      for _, c in ipairs(MP.CAUSES) do
        for _, w in ipairs(c.find) do
          if txt:find(w, 1, true) then count[c.key] = (count[c.key] or 0) + 1 break end
        end
      end
    end
  end
  local out_ = {}
  for _, c in ipairs(MP.CAUSES) do
    if count[c.key] then out_[#out_ + 1] = { key = "cause:" .. c.key, title = c.title .. (" (%d번)"):format(count[c.key]), sub = c.sub, n = count[c.key] } end
  end
  table.sort(out_, function(a, b) return a.n > b.n end)
  return out_, any
end

local function bodyPreview(body)
  local t = {}
  for l in (tostring(body or "") .. "\n"):gmatch("(.-)\n") do
    l = l:gsub("^%s+", "")
    if l ~= "" and l:sub(1, 1) ~= "#" then t[#t + 1] = l end
    if #t >= 2 then break end
  end
  return table.concat(t, "  ·  ")
end

-- [내 매크로]에서 "RK 시험"을 골랐을 때 목록: 넣은 글 → 원인 요약 → 누름별 기록(최근 8) → 검사 결과
function MP.TestItems(chk, T)
  local items = {}
  local now = gameTime()
  local log = MP.TestLog()
  local db = DB()
  local last = (db and db.testLast) or MP.testLast
  if last and last.body then
    items[#items + 1] = { key = "last", title = "넣은 글: " .. bodyPreview(last.body), sub = "마지막으로 [RK 시험]에 넣은 글 (원인은 이 글 기준)",
      pill = { "넣음", T and T.info } }
  end
  local causes, anyOk = MP.TestCauses(log)
  for _, c in ipairs(causes) do
    items[#items + 1] = { key = c.key, title = c.title, sub = c.sub, pill = { "원인", T and T.warning } }
  end
  if #causes == 0 and anyOk then
    items[#items + 1] = { key = "cause:ok", title = "시전에 성공했어요", sub = "실패 원인을 찾지 못했어요.", pill = { "좋음", T and T.success } }
  end
  local shown = 0
  for i, e in ipairs(log) do
    if not e.put then
      shown = shown + 1
      if shown > MP.TEST_LOG_MAX then break end
      local ago = math.floor(now - (tonumber(e.t) or now))
      local sub = (ago >= 0 and ago < 86400) and ("%d초 전"):format(ago) or "지난 접속"
      items[#items + 1] = { key = "log" .. i, title = e.text, sub = sub,
        pill = { e.ok and "성공" or "실패", T and (e.ok and T.success or T.danger) } }
    end
  end
  if shown == 0 then
    items[#items + 1] = { key = "log0", title = "아직 기록이 없어요.", sub = "단축바의 '" .. MP.TEST_NAME .. "'을 눌러 보면 여기에 시전 결과가 남아요(넣은 뒤 5분 동안)." }
  end
  for _, it in ipairs(MP.IssueItems(chk, T)) do
    if it.key ~= "ok" then items[#items + 1] = it end
  end
  return items
end

-- 코어에 작은 탭으로 등록 (Companion.lua에서 부름). 코어 0.4.2+ (RegisterPagePart) + Kit 필요
function MP.Register(ac)
  if not (type(ac) == "table" and type(ac.RegisterPagePart) == "function" and MP.Active()) then return false end
  local ok, r = pcall(ac.RegisterPagePart, "growth", "macro", "mine", {
    title = "내 매크로", order = 10, module = ADDON, pageTitle = "전투 매크로", pageOrder = 70,
    build = MP.Build, onShow = MP.OnShow, refresh = MP.Refresh,
  })
  return ok and r == true
end
