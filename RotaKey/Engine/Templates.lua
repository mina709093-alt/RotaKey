-- 매크로메이커 템플릿 (0.18.0) — 질문에 답하면 매크로 글을 만들어 주는 틀 30개
--   근거: research/macro_maker/MACRO_MAKER_CLASS_TEMPLATES.md (4장 직업별, 6장 A등급), 결정 D-5(직업당 3~5개, 전체 30개 이하),
--         D-11(새로 만들 때 슬롯 방식은 "순서 시전" 템플릿으로 흡수)
--   · 모든 템플릿은 게임에서 아직 시험하지 않았습니다(grade "A" = 측정된 문법만 씀, 그래도 동작은 [추정]).
--     화면은 늘 "게임 시험 전"으로 보여 주고, 만든 뒤 직접 눌러 확인하라고 안내합니다.
--   · 주문은 번호(클래식 1등급 번호)로 들고, 이름은 실행 때 게임에서 얻습니다(C_Spell.GetSpellInfo). 못 얻으면 적어 둔 한국어 이름.
--   · 게임 함수는 부르지 않습니다(순수 Lua 5.1). 게임 값은 env 인자로 받음 → 시험에서 가짜로 넣을 수 있음.
local _, NS = ...
NS = NS or {}
local TP = {}
NS.MacroTemplates = TP

-- 대상 고르기 ------------------------------------------------------------------------
TP.HELP_T = { { "MO_T_P", "마우스 올린 아군 → 대상 → 나" }, { "T_P", "대상 → 나" }, { "MO_T", "마우스 올린 아군 → 대상" } }
TP.HARM_T = { { "MO_T", "마우스 올린 적 → 대상" }, { "T", "지금 대상만" } }
TP.MODS = { { "shift", "Shift" }, { "ctrl", "Ctrl" }, { "alt", "Alt" } }
TP.ONOFF = { { "on", "켬" }, { "off", "끔" } }
TP.RESETS = { { "target", "대상이 바뀌면" }, { "combat", "전투가 끝나면" }, { "target/combat", "둘 다" } }
TP.TRINKETS = { { "both", "13·14 둘 다" }, { "13", "13번만" }, { "14", "14번만" } }

-- 아군 대상 조건: mod가 있으면 묶음마다 앞에 붙임(3.1절 결합 규칙 1)
local function H(t, mod)
  local m = mod and ("mod:" .. mod .. ",") or ""
  if t == "T_P" then return "[" .. m .. "help,nodead][" .. m .. "@player]" end
  if t == "MO_T" then return "[" .. m .. "@mouseover,help,nodead][" .. m .. "help,nodead]" end
  return "[" .. m .. "@mouseover,help,nodead][" .. m .. "help,nodead][" .. m .. "@player]"
end
-- 적 대상 조건
local function X(t, mod)
  local m = mod and ("mod:" .. mod .. ",") or ""
  if t == "T" then return "[" .. m .. "harm,nodead]" end
  return "[" .. m .. "@mouseover,harm,nodead][" .. m .. "harm,nodead]"
end
TP.H, TP.X = H, X

local function has(s) return type(s) == "string" and s ~= "" end

-- 수정키 갈래 치유·해제·버프: Ctrl(C) → Shift(B) → 평소(A). 없는 칸은 뺌
local function helpBranch(v)
  -- #showtooltip은 인자 없이: 세 갈래면 조건을 붙였을 때 255글자를 넘음(주술사 치유 모음 기준 286 → 241)
  local parts = {}
  if has(v.C) then parts[#parts + 1] = H(v.TARGET, "ctrl") .. " " .. v.C end
  if has(v.B) then parts[#parts + 1] = H(v.TARGET, "shift") .. " " .. v.B end
  parts[#parts + 1] = H(v.TARGET) .. " " .. v.A
  return "#showtooltip\n/cast " .. table.concat(parts, "; ")
end

local function helpOne(v)
  return "#showtooltip " .. v.SPELL .. "\n/cast " .. H(v.TARGET) .. " " .. v.SPELL
end

local function harmOne(v, stop)
  local t = "#showtooltip " .. v.SPELL .. "\n"
  if stop then t = t .. "/stopcasting\n" end
  t = t .. "/cast " .. X(v.TARGET) .. " " .. v.SPELL
  if v.ATTACK == "on" then t = t .. "\n/startattack [harm,nodead]" end
  return t
end

-- 매개변수 모양
--   { key, kind = "spell"|"enum", label, ids = { 주문 번호, ... }(앞에서부터 아는 것), name = "적어 둔 이름",
--     optional = true(비워도 됨), hidden = true(묻지 않음: 태세 이름 등), values = TP.X, default = "값" }
local function SP(key, label, ids, name, opt) return { key = key, kind = "spell", label = label, ids = ids, name = name, optional = opt } end
local function FIX(key, ids, name) return { key = key, kind = "spell", ids = ids, name = name, hidden = true } end
local function EN(key, label, values, default) return { key = key, kind = "enum", label = label, values = values, default = default } end
local HELP = function() return EN("TARGET", "누구에게", TP.HELP_T, "MO_T_P") end
local HARM = function() return EN("TARGET", "누구에게", TP.HARM_T, "MO_T") end

-- 템플릿 30개 ----------------------------------------------------------------------------
-- class = "ANY"(공통) 또는 게임 직업 영문 이름(UnitClass 둘째 값)
TP.LIST = {
  -- 공통 6
  { id = "COM-01", class = "ANY", cat = "공격", title = "장신구 + 주력기", short = "장신구",
    desc = "큰 기술을 쓸 때 장신구(13·14번 칸)를 같이 씁니다. 장신구는 전역 쿨다운이 없어 같은 누름에 함께 나갑니다.",
    tips = "사용 효과가 없는 장신구 칸이면 누를 때마다 오류 글이 떠요.",
    params = { SP("SPELL", "주력기", nil, nil), EN("TRINKET", "장신구 칸", TP.TRINKETS, "both") },
    build = function(v)
      local t = "#showtooltip " .. v.SPELL .. "\n"
      if v.TRINKET ~= "14" then t = t .. "/use [combat] 13\n" end
      if v.TRINKET ~= "13" then t = t .. "/use [combat] 14\n" end
      return t .. "/cast " .. v.SPELL
    end },
  { id = "COM-02", class = "ANY", cat = "공격", title = "대상 없으면 잡고 공격", short = "잡고공격",
    desc = "적 대상이 없거나 죽었으면 가까운 적을 잡고, 평타를 시작한 뒤 주문을 씁니다.",
    tips = "근처의 재운(양·혼절) 적을 깨울 수 있어요.",
    params = { SP("SPELL", "쓸 주문", nil, nil) },
    build = function(v) return "#showtooltip " .. v.SPELL .. "\n/targetenemy [noharm][dead]\n/startattack\n/cast " .. v.SPELL end },
  { id = "COM-03", class = "ANY", cat = "아군", title = "아군에게 (마우스 올린 대상 먼저)", short = "아군주문",
    desc = "마우스를 올린 아군에게 먼저, 없으면 지금 대상, 그것도 아니면 나에게 씁니다. 치유·버프·해제에 씁니다.",
    tips = "[@mouseover]만 쓰면 마우스 올린 대상이 없어도 넘어가지 않아요. 이 틀은 help·nodead를 같이 넣어 그 문제를 피합니다.",
    params = { SP("SPELL", "쓸 주문", nil, nil), HELP() },
    build = helpOne },
  { id = "COM-04", class = "ANY", cat = "적", title = "적에게 (마우스 올린 대상 먼저)", short = "적주문",
    desc = "마우스를 올린 적에게 먼저, 없으면 지금 대상에게 씁니다. 도트·디버프·차단에 씁니다.",
    params = { SP("SPELL", "쓸 주문", nil, nil), HARM(), EN("ATTACK", "평타 시작", TP.ONOFF, "off") },
    build = function(v) return harmOne(v) end },
  { id = "COM-05", class = "ANY", cat = "키", title = "Shift·Ctrl로 다른 주문", short = "키갈래",
    desc = "평소에는 첫 주문, Shift를 누르고 있으면 둘째, Ctrl이면 셋째 주문을 씁니다. 키 하나에 주문 여러 개.",
    params = { SP("A", "평소", nil, nil), SP("B", "Shift", nil, nil), SP("C", "Ctrl", nil, nil, true) },
    build = function(v)
      local p = {}
      if has(v.C) then p[#p + 1] = "[mod:ctrl] " .. v.C end
      p[#p + 1] = "[mod:shift] " .. v.B
      p[#p + 1] = v.A
      local b = table.concat(p, "; ")
      return "#showtooltip " .. b .. "\n/cast " .. b
    end },
  { id = "COM-06", class = "ANY", cat = "순서", title = "순서대로 시전 (연타 한 키)", short = "순서시전",
    desc = "누를 때마다 다음 주문으로 넘어갑니다(앞 주문이 성공해야 넘어감). 예전 그룹 편집의 슬롯 방식과 같은 일을 합니다.",
    tips = "복수·제압처럼 조건이 맞아야 쓸 수 있는 기술을 넣으면 거기서 멈춰요. 그런 기술은 [Shift·Ctrl로 다른 주문]을 쓰세요.",
    params = { SP("A", "첫째", nil, nil), SP("B", "둘째", nil, nil), SP("C", "셋째", nil, nil, true),
      EN("RESET", "처음으로", TP.RESETS, "target/combat"), EN("ATTACK", "평타 시작", TP.ONOFF, "on") },
    build = function(v)
      local l = { v.A, v.B }
      if has(v.C) then l[#l + 1] = v.C end
      local t = "#showtooltip\n/castsequence reset=" .. v.RESET .. " " .. table.concat(l, ", ")
      if v.ATTACK == "on" then t = t .. "\n/startattack [harm,nodead]" end
      return t
    end },
  -- 전사 3
  { id = "WAR-01", class = "WARRIOR", cat = "공격", title = "평타 + 주력기", short = "평타",
    desc = "분노가 모자라 기술이 실패해도 평타는 시작합니다. 기본 공격 키.",
    tips = "영웅의 일격을 계속 누르면 분노가 바닥나요.",
    params = { SP("SPELL", "주력기", { 78 }, "영웅의 일격") },
    build = function(v) return "#showtooltip\n/startattack [harm,nodead]\n/cast [harm,nodead] " .. v.SPELL end },
  { id = "WAR-05", class = "WARRIOR", cat = "탱커", title = "도발 (마우스 올린 적) + Shift 도발의 일격", short = "도발",
    desc = "마우스 올린 적 → 대상에게 도발. Shift면 도발의 일격. [태세 자동]을 켜면 태세가 다를 때 먼저 바꿉니다(처음 값은 끔).",
    tips = "태세 자동을 켜면: 태세를 바꾼 그 누름에는 기술이 안 나가고(한 번 더 눌러야 함), Shift를 누를 때마다 태세가 왔다 갔다 해서 태세 1초 재사용 대기에 막혀요(RK 시험 확인). 그래서 처음 값은 끔.",
    params = { SP("TAUNT", "도발", { 355 }, "도발"), SP("MOCK", "Shift", { 694 }, "도발의 일격"),
      EN("STANCE", "태세 자동", TP.ONOFF, "off"), FIX("BATTLE", { 2457 }, "전투 태세"), FIX("DEF", { 71 }, "방어 태세") },
    build = function(v)
      local t = "#showtooltip [mod:shift] " .. v.MOCK .. "; " .. v.TAUNT .. "\n"
      if v.STANCE == "on" then t = t .. "/cast [mod:shift,nostance:1] " .. v.BATTLE .. "; [nomod,nostance:2] " .. v.DEF .. "\n" end
      return t .. "/cast [mod:shift,@mouseover,harm,nodead][mod:shift] " .. v.MOCK .. "; [@mouseover,harm,nodead][] " .. v.TAUNT
    end },
  { id = "WAR-11", class = "WARRIOR", cat = "탱커", title = "마우스 올린 적에게 방어구 가르기", short = "가르기",
    desc = "마우스 올린 적 → 대상에게 방어구 가르기를 쓰고 평타를 시작합니다. 여러 적에게 위협을 나눌 때.",
    params = { SP("SPELL", "기술", { 7386 }, "방어구 가르기"), HARM() },
    build = function(v) v.ATTACK = "on" return harmOne(v) end },
  -- 성기사 3
  { id = "PAL-01", class = "PALADIN", cat = "치유", title = "치유 (Shift = 큰 치유)", short = "치유",
    desc = "마우스 올린 아군 → 대상 → 나 순서로 치유. Shift면 큰 치유.",
    params = { SP("A", "평소", { 19750, 635 }, "빛의 섬광"), SP("B", "Shift", { 635 }, "성스러운 빛", true), HELP() },
    build = helpBranch },
  { id = "PAL-02", class = "PALADIN", cat = "아군", title = "해제 (순화/정화)", short = "해제",
    desc = "마우스 올린 아군 → 대상 → 나 순서로 해로운 효과를 지웁니다. 순화를 배웠으면 순화, 아니면 정화.",
    params = { SP("SPELL", "해제 주문", { 4987, 1152 }, "정화"), HELP() },
    build = helpOne },
  { id = "PAL-03", class = "PALADIN", cat = "아군", title = "축복 (Shift = 다른 축복)", short = "축복",
    desc = "평소 축복과 Shift 축복을 한 키에. 대상 고르기는 치유와 같습니다.",
    tips = "성기사 한 명이 한 대상에게 건 축복은 하나만 남아요(덮어씀).",
    params = { SP("A", "평소", { 19740 }, "힘의 축복"), SP("B", "Shift", { 19742 }, "지혜의 축복", true), HELP() },
    build = helpBranch },
  -- 사냥꾼 2
  { id = "HUN-05", class = "HUNTER", cat = "소환수", title = "소환수 공격 / Ctrl = 불러오기", short = "펫공격",
    desc = "마우스 올린 적 → 대상을 소환수가 공격합니다. Ctrl을 누르고 있으면 소환수를 불러옵니다.",
    params = { HARM(), EN("MOD", "불러오기 키", TP.MODS, "ctrl") },
    build = function(v)
      return "/petfollow [mod:" .. v.MOD .. "]\n/stopmacro [mod:" .. v.MOD .. "]\n/petattack " .. X(v.TARGET)
    end },
  { id = "HUN-08", class = "HUNTER", cat = "공격", title = "사냥꾼의 징표 + 소환수 공격", short = "징표",
    desc = "마우스 올린 적 → 대상에게 징표를 걸고 소환수를 공격시킵니다.",
    params = { SP("SPELL", "징표", { 1130 }, "사냥꾼의 징표"), HARM(), EN("PET", "소환수 공격", TP.ONOFF, "on") },
    build = function(v)
      local t = "#showtooltip " .. v.SPELL .. "\n/cast " .. X(v.TARGET) .. " " .. v.SPELL
      if v.PET == "on" then t = t .. "\n/petattack [harm,nodead]" end
      return t
    end },
  -- 도적 3
  { id = "ROG-01", class = "ROGUE", cat = "공격", title = "기본 공격 (은신이면 기습기)", short = "기본",
    desc = "은신 중이면 기습기, 아니면 일반 기술. 은신 중에는 평타를 시작하지 않아 은신이 깨지지 않게 합니다.",
    tips = "평타 시작을 조건 없이 맨 위에 두면 은신이 깨져요.",
    params = { SP("OPENER", "은신 중", { 8676 }, "매복"), SP("BUILDER", "평소", { 1752 }, "사악한 일격") },
    build = function(v) return "#showtooltip\n/cast [stealth] " .. v.OPENER .. "; " .. v.BUILDER .. "\n/startattack [nostealth,harm,nodead]" end },
  { id = "ROG-04", class = "ROGUE", cat = "차단", title = "차단 (마우스 올린 적 먼저)", short = "발차기",
    desc = "마우스 올린 적 → 대상의 주문 시전을 끊습니다.",
    params = { SP("SPELL", "차단", { 1766 }, "발차기"), HARM() },
    build = function(v) v.ATTACK = "off" return harmOne(v) end },
  { id = "ROG-05", class = "ROGUE", cat = "공격", title = "마무리 일격 (Shift = 다른 마무리)", short = "마무리",
    desc = "평소 마무리 일격과 Shift 마무리를 한 키에, 평타 시작 포함.",
    params = { SP("A", "평소", { 2098 }, "절개"), SP("B", "Shift", { 5171 }, "난도질") },
    build = function(v) return "#showtooltip [mod:shift] " .. v.B .. "; " .. v.A .. "\n/cast [mod:shift] " .. v.B .. "; [harm,nodead] " .. v.A .. "\n/startattack [harm,nodead]" end },
  -- 사제 3
  { id = "PRI-01", class = "PRIEST", cat = "치유", title = "치유 (Shift = 다른 치유)", short = "치유",
    desc = "마우스 올린 아군 → 대상 → 나 순서로 치유. Shift면 다른 치유.",
    params = { SP("A", "평소", { 2061, 2054 }, "순간 치유"), SP("B", "Shift", { 2054 }, "치유", true), HELP() },
    build = helpBranch },
  { id = "PRI-02", class = "PRIEST", cat = "아군", title = "보호막 (마우스 올린 아군 먼저)", short = "보호막",
    desc = "마우스 올린 아군 → 대상 → 나에게 보호막.",
    tips = "주문 이름의 쌍점·띄어쓰기('신의 권능: 보호막')가 정확해야 해요.",
    params = { SP("SPELL", "주문", { 17 }, "신의 권능: 보호막"), HELP() },
    build = helpOne },
  { id = "PRI-05", class = "PRIEST", cat = "아군", title = "해제 (Shift = 질병 치료)", short = "해제",
    desc = "마법 효과 지우기와 Shift 질병 치료를 한 키에.",
    params = { SP("A", "평소", { 527 }, "마법 무효화"), SP("B", "Shift", { 528 }, "질병 치료", true), HELP() },
    build = helpBranch },
  -- 주술사 3
  { id = "SHA-01", class = "SHAMAN", cat = "차단", title = "차단 (대지 충격, 마우스 올린 적 먼저)", short = "차단",
    desc = "하던 시전을 멈추고 마우스 올린 적 → 대상에게 대지 충격을 씁니다.",
    params = { SP("SPELL", "차단", { 8042 }, "대지 충격"), HARM(), EN("ATTACK", "평타 시작", TP.ONOFF, "on") },
    build = function(v) return harmOne(v, true) end },
  { id = "SHA-04", class = "SHAMAN", cat = "치유", title = "치유 모음 (Shift·Ctrl)", short = "힐 모음",
    desc = "평소 하급 치유의 물결, Shift 치유의 물결, Ctrl 연쇄 치유. 마우스 올린 아군 → 대상 → 나 순서.",
    tips = "세 갈래 모두 쓰면 255글자에 가까워요(글자 수 확인).",
    params = { SP("A", "평소", { 8004 }, "하급 치유의 물결"), SP("B", "Shift", { 331 }, "치유의 물결", true),
      SP("C", "Ctrl", { 1064 }, "연쇄 치유", true), HELP() },
    build = helpBranch },
  { id = "SHA-05", class = "SHAMAN", cat = "아군", title = "해제 (Shift = 질병 치료)", short = "해제",
    desc = "해독과 Shift 질병 치료를 한 키에. 마우스 올린 아군 → 대상 → 나.",
    params = { SP("A", "평소", { 526 }, "해독"), SP("B", "Shift", { 2870 }, "질병 치료", true), HELP() },
    build = helpBranch },
  -- 마법사 3
  { id = "MAG-01", class = "MAGE", cat = "공격", title = "주력기 (Shift = 보조기)", short = "주력",
    desc = "적에게 평소 주력기, Shift면 보조기.",
    params = { SP("A", "평소", { 116 }, "얼음 화살"), SP("B", "Shift", { 2136 }, "화염 작렬") },
    build = function(v) return "#showtooltip\n/cast [mod:shift,harm,nodead] " .. v.B .. "; [harm,nodead] " .. v.A end },
  { id = "MAG-02", class = "MAGE", cat = "제어", title = "변이 (마우스 올린 적 먼저)", short = "변이",
    desc = "하던 시전을 멈추고 마우스 올린 적 → 대상에게 변이.",
    tips = "이미 다른 적에게 건 변이가 옮겨 갈 수 있어요.",
    params = { SP("SPELL", "주문", { 118 }, "변이"), HARM() },
    build = function(v) v.ATTACK = "off" return harmOne(v, true) end },
  { id = "MAG-03", class = "MAGE", cat = "차단", title = "마법 차단 (마우스 올린 적 먼저)", short = "차단",
    desc = "하던 시전을 멈추고 마우스 올린 적 → 대상의 시전을 끊습니다.",
    params = { SP("SPELL", "차단", { 2139 }, "마법 차단"), HARM() },
    build = function(v) v.ATTACK = "off" return harmOne(v, true) end },
  -- 흑마법사 2
  { id = "WLK-01", class = "WARLOCK", cat = "공격", title = "소환수 공격 + 주력기", short = "주력",
    desc = "소환수에게 지금 대상을 공격시키고 주력기를 씁니다.",
    params = { SP("SPELL", "주력기", { 686 }, "어둠의 화살") },
    build = function(v) return "#showtooltip\n/petattack [harm,nodead]\n/cast [harm,nodead] " .. v.SPELL end },
  { id = "WLK-03", class = "WARLOCK", cat = "저주", title = "저주 (Shift = 다른 저주)", short = "저주",
    desc = "마우스 올린 적 → 대상에게 평소 저주, Shift면 다른 저주.",
    params = { SP("A", "평소", { 980 }, "고통의 저주"), SP("B", "Shift", { 704 }, "무모함의 저주"), HARM() },
    build = function(v)
      return "#showtooltip\n/cast " .. X(v.TARGET, "shift") .. " " .. v.B .. "; " .. X(v.TARGET) .. " " .. v.A
    end },
  -- 드루이드 2
  { id = "DRU-06", class = "DRUID", cat = "치유", title = "치유 모음 (Shift·Ctrl)", short = "치유",
    desc = "평소 회복, Shift 치유의 손길, Ctrl 재생. 마우스 올린 아군 → 대상 → 나 순서.",
    tips = "변신 중에는 치유를 못 써요(형태 풀기는 이 틀에 없음).",
    params = { SP("A", "평소", { 774 }, "회복"), SP("B", "Shift", { 5185 }, "치유의 손길", true),
      SP("C", "Ctrl", { 8936 }, "재생", true), HELP() },
    build = helpBranch },
  { id = "DRU-07", class = "DRUID", cat = "아군", title = "해제 (Shift = 독 해제)", short = "해제",
    desc = "저주 해제와 Shift 독 해제를 한 키에. 마우스 올린 아군 → 대상 → 나.",
    params = { SP("A", "평소", { 2782 }, "저주 해제"), SP("B", "Shift", { 2893 }, "독 해제", true), HELP() },
    build = helpBranch },
}

TP.CLASS_NAME = {
  ANY = "공통", WARRIOR = "전사", PALADIN = "성기사", HUNTER = "사냥꾼", ROGUE = "도적", PRIEST = "사제",
  SHAMAN = "주술사", MAGE = "마법사", WARLOCK = "흑마법사", DRUID = "드루이드",
}

function TP.Get(id)
  for _, t in ipairs(TP.LIST) do if t.id == id then return t end end
end

-- 직업에 맞는 목록: 그 직업 + 공통 (mode = "class"|"any"|"all")
function TP.For(class, mode)
  local res = {}
  for _, t in ipairs(TP.LIST) do
    local ok = mode == "all" or (mode == "any" and t.class == "ANY") or (mode ~= "any" and mode ~= "all" and t.class == class)
    if mode == nil then ok = t.class == class or t.class == "ANY" end
    if ok then res[#res + 1] = t end
  end
  return res
end

-- 주문 이름 찾기: env.spellName(id) -> 이름|nil, env.known(id) -> true|false|nil
--   번호 목록 앞에서부터 배운 것 → 없으면 이름을 얻은 첫 번호 → 없으면 적어 둔 이름
--   돌려줌: 이름, 상태("known" 배움 / "name" 이름만 얻음 / "fallback" 적어 둔 이름 / "empty")
function TP.ResolveSpell(p, env)
  env = env or {}
  local firstName
  for _, id in ipairs(p.ids or {}) do
    local name = env.spellName and env.spellName(id)
    if type(name) == "string" and name ~= "" then
      if env.known and env.known(id) then return name, "known" end
      firstName = firstName or name
    end
  end
  if firstName then return firstName, "name" end
  if p.name then return p.name, "fallback" end
  return "", "empty"
end

-- 처음 값: { key = 값 }, 상태: { key = 상태 }
function TP.Defaults(t, env)
  local v, st = {}, {}
  for _, p in ipairs(t.params) do
    if p.kind == "spell" then v[p.key], st[p.key] = TP.ResolveSpell(p, env)
    else v[p.key] = p.default or (p.values and p.values[1][1]) end
  end
  return v, st
end

-- 빠진 꼭 필요한 주문 칸 (없으면 nil)
function TP.Missing(t, v)
  for _, p in ipairs(t.params) do
    if p.kind == "spell" and not p.optional and not has(v[p.key]) then return p end
  end
end

-- 글 만들기: 앞뒤 공백 정리한 값으로 build. 빠진 칸이 있으면 nil, 그 칸
function TP.Build(t, v)
  local w = {}
  for k, x in pairs(v or {}) do w[k] = type(x) == "string" and x:gsub("^%s+", ""):gsub("%s+$", "") or x end
  local miss = TP.Missing(t, w)
  if miss then return nil, miss end
  return t.build(w)
end
