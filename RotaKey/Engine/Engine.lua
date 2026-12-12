-- 매크로메이커 새 엔진 (0.17.0) — 해석(Parse) · 출력(Print) · 검사(Validate) · 설명(Explain)
-- 설계: research/macro_maker/MACRO_MAKER_ARCHITECTURE.md (구문 트리 중심 하이브리드)
-- 원칙
--  1) 원문을 잃지 않음: 줄마다 raw를 두고, 고치지 않은 줄은 Print가 raw 그대로 냄 → Print(Parse(x)) == x
--  2) 게임 함수는 부르지 않음(순수 Lua 5.1). 게임 값이 필요한 검사는 env 인자로 받음
--  3) 모르는 것은 "모른다"고 표시: 오류(E)·주의(W)·참고(I), 근거 수준 함께
local _, NS = ...
NS = NS or {}
local GR = NS.MacroGrammar
local E = {}
NS.MacroEngine = E

E.LIMIT = 255

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- UTF-8 글자 수 (한글 1글자 = 1)
function E.Len(s)
  local _, n = tostring(s or ""):gsub("[^\128-\191]", "")
  return n
end

---------------------------------------------------------------------------
-- 해석
---------------------------------------------------------------------------
-- 조건 원자 하나: "@mouseover" / "target=player" / "nomod:shift" / "equipped:낚싯대"
local function ParseAtom(tok)
  local a = { raw = tok }
  local t = trim(tok)
  if t:sub(1, 1) == "@" then a.target = trim(t:sub(2)) return a end
  local lt = t:lower()
  if lt:sub(1, 7) == "target=" then a.target = trim(t:sub(8)) a.long = true return a end
  local name, args = t:match("^([^:]+):(.*)$")
  name = trim(name or t)
  local lname = name:lower()
  if GR.COND_ALIAS[lname] then a.alias = lname lname = GR.COND_ALIAS[lname] end
  if not GR.CONDS[lname] and lname:sub(1, 2) == "no" then
    local base = lname:sub(3)
    base = GR.COND_ALIAS[base] or base
    if GR.CONDS[base] or GR.IMPOSSIBLE[base] then a.neg = true lname = base end
  end
  a.name = lname
  if args then
    a.args = {}
    for v in (args .. "/"):gmatch("([^/]*)/") do a.args[#a.args + 1] = trim(v) end
  end
  return a
end

-- 절 하나: "[a,b][c] 인자"
local function ParseClause(s, line)
  local c = { raw = s, sets = nil }
  local rest = s:gsub("^%s+", "")
  while rest:sub(1, 1) == "[" do
    local close = rest:find("]", 2, true)
    if not close then
      line.errs = line.errs or {}
      line.errs[#line.errs + 1] = "BRACKET"
      c.broken = true
      break
    end
    local inner = rest:sub(2, close - 1)
    local set = {}
    for tok in (inner .. ","):gmatch("([^,]*),") do
      if trim(tok) ~= "" then set[#set + 1] = ParseAtom(tok) end
    end
    c.sets = c.sets or {}
    c.sets[#c.sets + 1] = set
    rest = rest:sub(close + 1):gsub("^%s+", "")
  end
  c.arg = trim(rest)
  return c
end

-- ; 로 나누기 (대괄호 안의 ; 는 무시)
local function SplitClauses(s)
  local parts, depth, start = {}, 0, 1
  for i = 1, #s do
    local ch = s:sub(i, i)
    if ch == "[" then depth = depth + 1
    elseif ch == "]" then if depth > 0 then depth = depth - 1 end
    elseif ch == ";" and depth == 0 then
      parts[#parts + 1] = s:sub(start, i - 1)
      start = i + 1
    end
  end
  parts[#parts + 1] = s:sub(start)
  return parts
end

-- castsequence 인자: "reset=combat/target/3 가, 나, 다"
local function ParseSeq(arg)
  local q = { items = {} }
  local r, rest = arg:match("^[Rr][Ee][Ss][Ee][Tt]=(%S+)%s*(.*)$")
  if r then
    q.reset = {}
    for v in (r .. "/"):gmatch("([^/]*)/") do if v ~= "" then q.reset[#q.reset + 1] = v end end
    arg = rest
  end
  for v in (arg .. ","):gmatch("([^,]*),") do
    v = trim(v)
    if v ~= "" then q.items[#q.items + 1] = v end
  end
  return q
end

-- 줄 하나
function E.ParseLine(raw)
  local L = { raw = raw }
  local t = trim(raw)
  if t == "" then L.kind = "blank" return L end
  if t:sub(1, 1) == "#" then
    L.kind = "meta"
    local word, rest = t:match("^(#%S+)%s*(.*)$")
    L.cmd = word
    L.key = word:lower()
    L.args = rest
    if (L.key == "#showtooltip" or L.key == "#show") and rest ~= "" then
      L.clauses = {}
      for _, part in ipairs(SplitClauses(rest)) do L.clauses[#L.clauses + 1] = ParseClause(part, L) end
    end
    return L
  end
  if t:sub(1, 1) ~= "/" then L.kind = "chat" L.args = t return L end
  L.kind = "cmd"
  local word, rest = t:match("^(%S+)%s*(.*)$")
  L.cmd = word
  local key = word:lower()
  L.key = GR.ALIASES[word] or GR.ALIASES[key] or key
  L.alias = (L.key ~= key) and word or nil
  L.def = GR.COMMANDS[L.key]
  L.args = rest
  if L.def and L.def.cond then
    L.clauses = {}
    for _, part in ipairs(SplitClauses(rest)) do
      local c = ParseClause(part, L)
      if L.def.kind == "seq" then c.seq = ParseSeq(c.arg) end
      L.clauses[#L.clauses + 1] = c
    end
  end
  return L
end

-- 매크로 전체 → 트리
function E.Parse(body)
  local tree = { lines = {} }
  body = tostring(body or "")
  tree.crlf = body:find("\r\n", 1, true) and true or nil
  local text = body:gsub("\r\n", "\n")
  tree.trailingNewline = text:sub(-1) == "\n" or nil
  if tree.trailingNewline then text = text:sub(1, -2) end
  if text == "" and not tree.trailingNewline then return tree end
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do tree.lines[#tree.lines + 1] = E.ParseLine(line) end
  return tree
end

---------------------------------------------------------------------------
-- 출력: 고치지 않은 줄은 raw 그대로. 새로 만들거나 고친 줄(L.dirty)만 정규 표기로
---------------------------------------------------------------------------
local function PrintAtom(a)
  if a.target then return (a.long and "target=" or "@") .. a.target end
  local s = (a.neg and "no" or "") .. (a.alias or a.name)
  if a.args then s = s .. ":" .. table.concat(a.args, "/") end
  return s
end

local function PrintClause(c)
  local s = ""
  for _, set in ipairs(c.sets or {}) do
    local parts = {}
    for i, a in ipairs(set) do parts[i] = PrintAtom(a) end
    s = s .. "[" .. table.concat(parts, ",") .. "]"
  end
  if c.seq then
    local arg = table.concat(c.seq.items, ", ")
    if c.seq.reset then arg = "reset=" .. table.concat(c.seq.reset, "/") .. " " .. arg end
    c.arg = arg
  end
  if c.arg and c.arg ~= "" then s = (s ~= "" and (s .. " ") or "") .. c.arg end
  return s
end

function E.PrintLine(L)
  if not L.dirty then return L.raw end
  if L.kind == "blank" then return "" end
  if L.kind == "chat" then return L.args or "" end
  local head = L.cmd or L.key
  if L.clauses then
    local parts = {}
    for i, c in ipairs(L.clauses) do parts[i] = PrintClause(c) end
    local body = table.concat(parts, "; ")
    return body ~= "" and (head .. " " .. body) or head
  end
  return (L.args and L.args ~= "") and (head .. " " .. L.args) or head
end

function E.Print(tree)
  local out = {}
  for i, L in ipairs(tree.lines) do out[i] = E.PrintLine(L) end
  local s = table.concat(out, "\n")
  if tree.trailingNewline then s = s .. "\n" end
  if tree.crlf then s = s:gsub("\n", "\r\n") end
  return s
end

---------------------------------------------------------------------------
-- 검사
---------------------------------------------------------------------------
-- 결과: { { sev = "E"/"W"/"I", code, line = 줄 번호(없으면 전체), msg, ev = 근거 } ... }
local SECRET_API = { "GetSpellCooldown", "UnitHealth", "UnitPower", "UnitAura", "C_UnitAuras", "GetSpellCharges", "UnitBuff", "UnitDebuff" }

local function add(res, sev, code, line, msg, ev)
  res[#res + 1] = { sev = sev, code = code, line = line, msg = msg, ev = ev }
end

local function clauseAlways(c)
  if not c.sets then return true end
  for _, set in ipairs(c.sets) do
    local hasCond = false
    for _, a in ipairs(set) do if not a.target then hasCond = true end end
    if not hasCond then return true end -- [] 또는 [@player]
  end
  return false
end

local function checkAtoms(res, i, c)
  for _, set in ipairs(c.sets or {}) do
    for _, a in ipairs(set) do
      if a.target then
        if not GR.Unit(a.target) then
          add(res, "W", "TARGET_UNKNOWN", i, "대상 '" .. a.target .. "'은(는) 알려진 대상 이름이 아니에요. 오타인지 확인해 주세요.", "확인")
        elseif a.target:lower() == "focus" then
          add(res, "I", "FOCUS_UNVERIFIED", i, "주시 대상(@focus)은 Forever에서 시전 성공 기록이 아직 없어요(게임 확인 전).", "미확인")
        end
      elseif GR.IMPOSSIBLE[a.name] then
        add(res, "E", "COND_IMPOSSIBLE", i, "매크로에는 '" .. GR.IMPOSSIBLE[a.name] .. "' 조건이 없어요([" .. a.raw .. "]). 게임이 '알 수 없는 매크로 항목' 오류를 냅니다. 버프·체력·쿨다운으로 고르는 매크로는 만들 수 없어요.", "측정")
      elseif not GR.CONDS[a.name] then
        add(res, "E", "COND_UNKNOWN", i, "알 수 없는 조건 [" .. a.raw .. "] 이에요. 오타인지 확인해 주세요.", "확인")
      else
        local d = GR.CONDS[a.name]
        if d.arg == "req" and not a.args then
          add(res, "W", "COND_NOARG", i, "[" .. a.raw .. "] 조건에는 ':값'이 필요해요(예: " .. a.name .. ":1).", "확인")
        elseif d.arg == "none" and a.args then
          add(res, "W", "COND_EXTRAARG", i, "[" .. a.raw .. "] 조건은 ':값'을 받지 않아요.", "확인")
        end
      end
    end
  end
end

-- (0.19.1) 같은 것을 다시 쓰면 풀리거나 실패할 수 있는 태세·변신·은신 (이름 앞 '!'이면 풀리지 않음)
E.TOGGLES = {
  ["전투 태세"] = "stance", ["방어 태세"] = "stance", ["광폭 태세"] = "stance",
  ["곰 변신"] = "form", ["광포한 곰 변신"] = "form", ["표범 변신"] = "form", ["여행 변신"] = "form",
  ["바다표범 변신"] = "form", ["치타 상"] = "form", ["그림자 형상"] = "form", ["은신"] = "stealth",
}
local GUARD = { stance = { stance = true }, form = { stance = true }, stealth = { stealth = true } }

-- 이 갈래에 태세·은신 조건이 붙어 있나
local function guarded(c, kind)
  for _, set in ipairs(c.sets or {}) do
    for _, a in ipairs(set) do
      if a.name and GUARD[kind][a.name] then return true end
    end
  end
  return false
end

-- env(선택): { spellKnown = function(name) -> true/false/nil,
--              spellUsable = function(name) -> true/false/nil (0.19.1: 읽은 그때 쓸 수 있나, 기력·분노 부족은 true) }
function E.Validate(tree, env, body)
  local res = {}
  body = body or E.Print(tree)
  local n = E.Len(body)
  if n > E.LIMIT then
    add(res, "E", "LEN", nil, ("매크로가 %d글자예요. %d글자 이하로 %d글자 줄여야 해요."):format(n, E.LIMIT, n - E.LIMIT), "추정")
  end
  local lastUncondCast -- GCD 참고용
  local skillLine -- (0.19.1) 태세가 아닌 기술을 쓰는 첫 줄
  for i, L in ipairs(tree.lines) do
    if L.errs then
      for _, code in ipairs(L.errs) do
        if code == "BRACKET" then add(res, "E", "BRACKET", i, "'['를 닫는 ']'가 없어요.", "확인") end
      end
    end
    if L.kind == "meta" then
      if (L.key == "#showtooltip" or L.key == "#show") and i ~= 1 then
        add(res, "W", "SHOWTIP_POS", i, L.cmd .. "는 첫 줄에 있어야 아이콘·툴팁에 쓰여요.", "확인")
      end
      if L.clauses then for _, c in ipairs(L.clauses) do checkAtoms(res, i, c) end end
    elseif L.kind == "chat" then
      add(res, "W", "CHAT_LINE", i, "'/'로 시작하지 않는 줄은 채팅으로 말해져요: " .. L.args, "확인")
    elseif L.kind == "cmd" then
      if GR.MISSING[L.key] then
        add(res, "E", "CMD_MISSING", i, GR.MISSING[L.key], "확인")
      elseif not L.def then
        add(res, "I", "CMD_UNKNOWN", i, L.cmd .. "는 이 도구가 모르는 명령이에요. 감정 표현이거나 다른 애드온 명령일 수 있어요.", "추정")
      else
        if not L.def.cond and L.args:sub(1, 1) == "[" then
          add(res, "W", "CMD_NOCOND", i, L.cmd .. "는 [조건]을 읽지 않아요. 조건 글이 그대로 " .. (L.def.kind == "chat" and "말해져요." or "인자로 넘어가요."), "확인")
        end
        if L.def.kind == "lua" then
          local hit
          for _, api in ipairs(SECRET_API) do if L.args:find(api, 1, true) then hit = api break end end
          if hit then
            add(res, "W", "RUN_SECRET", i, "전투 중에는 " .. hit .. " 값이 비밀값이라 비교하면 Lua 오류가 날 수 있어요(Forever 12.x 규칙). 전투 밖에서만 동작할 수 있어요.", "추정")
          else
            add(res, "I", "RUN_UNVERIFIED", i, "/run 명령은 등록돼 있지만 Forever에서 실제 실행 여부는 아직 게임 확인 전이에요.", "미확인")
          end
        end
        if L.key == "/click" then
          add(res, "I", "CLICK", i, "/click으로 다른 매크로 단추를 이어 누르는 방식은 11.0.2부터 막혔어요.", "확인")
        end
        if L.clauses then
          local always
          for ci, c in ipairs(L.clauses) do
            if always then
              add(res, "W", "UNREACHABLE", i, ("%d번째 갈래는 앞 갈래가 늘 참이라 쓰이지 않아요."):format(ci), "확인")
              break
            end
            checkAtoms(res, i, c)
            if (L.def.kind == "spell" or L.def.kind == "seq") and c.arg == "" and not c.broken then
              add(res, "W", "EMPTY_ARG", i, ("%d번째 갈래에 주문·아이템 이름이 없어요."):format(ci), "확인")
            end
            if clauseAlways(c) and c.arg ~= "" then always = true end
            if env and env.spellKnown and L.def.kind == "spell" and c.arg ~= "" and L.key ~= "/equip" then
              local name = c.arg:gsub("^!", "")
              if not tonumber(name) and env.spellKnown(name) == false then
                add(res, "W", "SPELL_UNKNOWN", i, "'" .. name .. "'은(는) 주문책·가방에서 찾지 못했어요. 이름이 맞는지 확인해 주세요.", "측정")
              end
            end
            -- (0.19.1) 태세·변신·은신을 조건 없이 다시 쓰면: 이미 그 상태면 풀리거나(12.x) 실패
            if L.key == "/cast" and c.arg ~= "" then
              local bang = c.arg:sub(1, 1) == "!"
              local name = c.arg:gsub("^!", "")
              local kind = E.TOGGLES[name]
              if kind and not bang and not guarded(c, kind) then
                local fix = kind == "stealth" and "[nostealth]" or "[nostance:번호]"
                add(res, "W", "TOGGLE_NOGUARD", i, ("'%s'을(를) 조건 없이 써요. 이미 그 상태면 풀리거나 실패해서 다음 줄이 막힐 수 있어요. %s 조건을 붙이거나 이름 앞에 '!'를 붙이세요(예: /cast !%s)."):format(name, fix, name), "추정")
              end
              if kind and skillLine and skillLine < i then
                add(res, "W", "TOGGLE_ORDER", i, ("'%s' 줄이 %d줄 기술보다 아래에 있어요. 그 태세·변신에서만 되는 기술이면 바꾸는 줄을 위로 올려야 해요."):format(name, skillLine), "추정")
              end
              if not kind and not skillLine and not tonumber(name) then skillLine = i end
              -- (0.19.1) 읽은 그때 못 쓰는 주문 (태세·조건·재사용 대기 등)
              if not kind and env and env.spellUsable and not tonumber(name) and env.spellUsable(name) == false then
                add(res, "W", "SPELL_UNUSABLE", i, ("'%s'은(는) 검사한 그때 쓸 수 없는 상태였어요(태세·형상, 대상 조건, 재사용 대기, 발동 조건 등). 누를 때도 같으면 이 줄은 실패해요."):format(name), "측정")
              end
            end
          end
          -- 조건 없는 /cast 두 줄 연속: 한 번 누름에 전역 쿨다운 주문은 하나만
          if L.key == "/cast" and #L.clauses == 1 and not L.clauses[1].sets then
            if lastUncondCast then
              add(res, "I", "GCD_ONE", i, "한 번 누름에 전역 쿨다운이 있는 주문은 하나만 나가요. 앞 줄 주문이 나가면 이 줄은 전역 쿨다운이 없는 주문일 때만 함께 나가요.", "확인")
            end
            lastUncondCast = i
          elseif L.key ~= "/startattack" and L.key ~= "/stopcasting" then
            lastUncondCast = nil
          end
        end
      end
    end
  end
  return res
end

-- 개수 세기
function E.Count(res)
  local c = { E = 0, W = 0, I = 0 }
  for _, r in ipairs(res) do c[r.sev] = c[r.sev] + 1 end
  return c
end

---------------------------------------------------------------------------
-- 설명 (한국어)
---------------------------------------------------------------------------
local function argSay(name, args)
  if name == "mod" then
    local t = {}
    for i, v in ipairs(args) do t[i] = GR.MOD_SAY[v:lower()] or v end
    return table.concat(t, " 또는 ")
  elseif name == "button" then
    local t = {}
    for i, v in ipairs(args) do t[i] = GR.BUTTON_SAY[v] or v end
    return table.concat(t, "/")
  elseif name == "group" then
    local t = {}
    for i, v in ipairs(args) do t[i] = (v == "raid" and "공격대") or (v == "party" and "파티") or v end
    return table.concat(t, " 또는 ")
  end
  return table.concat(args, " 또는 ")
end

local function atomSay(a)
  local d = GR.CONDS[a.name]
  if not d then return "[" .. a.raw .. "] 조건이면" end
  local phrase
  if a.neg then phrase = (not a.args and d.noAny) or d.no else phrase = (not a.args and d.sayAny) or d.say end
  if not phrase then return "[" .. a.raw .. "] 조건이면" end
  if phrase:find("%s", 1, true) then
    if not a.args then return "[" .. a.raw .. "] 조건이면" end
    phrase = phrase:format(argSay(a.name, a.args))
  end
  return phrase
end

local function andForm(s)
  return (s:gsub("이면$", "이고"):gsub("으면$", "고"):gsub("면$", "고"))
end

-- 대괄호 묶음 하나 → "마우스 올린 대상이 아군이고 살아 있으면", 대상
local function setSay(set)
  local target, conds = nil, {}
  for _, a in ipairs(set) do
    if a.target then target = a.target else conds[#conds + 1] = a end
  end
  local tsay = target and GR.Unit(target) or nil
  local unitConds, other = {}, {}
  local UNIT_C = { help = true, harm = true, dead = true, exists = true, party = true, raid = true }
  for _, a in ipairs(conds) do
    if UNIT_C[a.name] then unitConds[#unitConds + 1] = atomSay(a) else other[#other + 1] = atomSay(a) end
  end
  local parts = {}
  for _, s in ipairs(other) do parts[#parts + 1] = s end
  if #unitConds > 0 then
    local subj = (tsay or "지금 대상") .. "이(가) "
    for k, s in ipairs(unitConds) do
      -- "아군이면" + "살아 있으면" → "아군이고 살아 있으면"
      if k < #unitConds then s = andForm(s) end
      unitConds[k] = s
    end
    parts[#parts + 1] = subj .. table.concat(unitConds, " ")
  end
  for k = 1, #parts - 1 do parts[k] = andForm(parts[k]) end
  return table.concat(parts, " "), tsay
end

local function verbOf(L)
  if L.def then return L.def.verb end
  return "실행"
end

-- 결과: { { line = i, text = "...", branches = { "..." } } }
function E.Explain(tree)
  local out = {}
  for i, L in ipairs(tree.lines) do
    local item = { line = i }
    if L.kind == "blank" then
      item = nil
    elseif L.kind == "meta" then
      item.text = (L.key == "#showtooltip" or L.key == "#show") and "아이콘과 툴팁을 주문에 맞춰 보여 줘요." or (L.cmd .. " (설정 줄)")
    elseif L.kind == "chat" then
      item.text = "채팅으로 '" .. L.args .. "'라고 말해요."
    elseif GR.MISSING[L.key] then
      item.text = L.cmd .. " — 이 클라이언트에 없는 명령이라 아무 일도 하지 않아요."
    elseif not L.def then
      item.text = L.cmd .. (L.args ~= "" and (" " .. L.args) or "") .. " — 감정 표현이나 다른 애드온 명령으로 보여요."
    elseif not L.clauses then
      if L.def.kind == "lua" then item.text = "Lua 코드를 실행해요(게임 확인 전)."
      elseif L.def.kind == "chat" then item.text = L.def.verb .. "로 '" .. L.args .. "'라고 말해요."
      else item.text = L.def.verb .. (L.args ~= "" and (": " .. L.args) or "") .. "." end
    else
      local verb = verbOf(L)
      local branches = {}
      for ci, c in ipairs(L.clauses) do
        local what = c.arg
        if c.seq then
          what = table.concat(c.seq.items, " → ")
          if c.seq.reset then what = what .. " (처음으로: " .. table.concat(c.seq.reset, "·") .. ")" end
        end
        -- 대괄호 묶음 하나하나가 갈래 하나(앞에서부터 처음 맞는 것)
        local sets = c.sets or { false }
        for si, set in ipairs(sets) do
          local head, tsay = "", nil
          if set then head, tsay = setSay(set) end
          if head == "" and (ci > 1 or si > 1) then head = "그 밖에는" end
          local tail
          if L.def.kind == "stop" then
            tail = verb
          elseif what ~= "" then
            tail = (tsay and (tsay .. "에게 ") or "") .. "'" .. what .. "' " .. verb
          else
            tail = (tsay and (tsay .. "에게 ") or "") .. verb
          end
          branches[#branches + 1] = (head ~= "" and (head .. " → ") or "") .. tail
        end
      end
      if #branches == 1 then item.text = branches[1] .. "."
      else item.text = "앞에서부터 처음 맞는 하나만 해요."; item.branches = branches end
    end
    if item then out[#out + 1] = item end
  end
  return out
end
