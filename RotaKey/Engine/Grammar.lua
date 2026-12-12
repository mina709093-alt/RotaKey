-- 매크로메이커 새 엔진 (0.17.0) — 문법 표
-- 근거 수준: "확인"(블리자드 원본·공식) / "측정"(Forever 게임 기록) / "추정" / "미확인"
-- 자료: research/macro_maker/MACRO_SYSTEM_REFERENCE.md (2026-12-11)
-- 이 파일은 표만 담습니다. 게임 함수는 부르지 않습니다(오프라인 시험 가능).
local _, NS = ...
NS = NS or {}
local GR = {}
NS.MacroGrammar = GR

-- 명령: cond = 대괄호 조건을 받는가, verb = 설명 낱말, ev = 근거
-- kind: "spell"(주문·아이템 이름을 받음) / "seq" / "unit" / "plain" / "lua" / "chat" / "stop"
GR.COMMANDS = {
  ["/cast"]          = { cond = true,  kind = "spell", verb = "시전", ev = "측정" },
  ["/use"]           = { cond = true,  kind = "spell", verb = "사용", ev = "측정" },
  ["/castsequence"]  = { cond = true,  kind = "seq",   verb = "순서대로 시전", ev = "측정" },
  ["/castrandom"]    = { cond = true,  kind = "seq",   verb = "무작위로 시전", ev = "확인" },
  ["/userandom"]     = { cond = true,  kind = "seq",   verb = "무작위로 사용", ev = "확인" },
  ["/target"]        = { cond = true,  kind = "unit",  verb = "대상으로 잡기", ev = "측정" },
  ["/targetexact"]   = { cond = true,  kind = "unit",  verb = "이름이 정확히 같은 대상 잡기", ev = "확인" },
  ["/targetenemy"]   = { cond = true,  kind = "plain", verb = "가까운 적 대상 잡기", ev = "확인" },
  ["/targetfriend"]  = { cond = true,  kind = "plain", verb = "가까운 아군 대상 잡기", ev = "확인" },
  ["/targetlasttarget"] = { cond = true, kind = "plain", verb = "이전 대상 다시 잡기", ev = "확인" },
  ["/targetlastenemy"]  = { cond = true, kind = "plain", verb = "이전 적 다시 잡기", ev = "확인" },
  ["/cleartarget"]   = { cond = true,  kind = "plain", verb = "대상 해제", ev = "확인" },
  ["/assist"]        = { cond = true,  kind = "unit",  verb = "대상의 대상 잡기", ev = "확인" },
  ["/focus"]         = { cond = true,  kind = "unit",  verb = "주시 대상 정하기", ev = "측정" },
  ["/clearfocus"]    = { cond = true,  kind = "plain", verb = "주시 대상 해제", ev = "확인" },
  ["/startattack"]   = { cond = true,  kind = "unit",  verb = "자동 공격 시작", ev = "측정" },
  ["/stopattack"]    = { cond = true,  kind = "plain", verb = "자동 공격 멈춤", ev = "측정" },
  ["/stopcasting"]   = { cond = true,  kind = "plain", verb = "하던 시전 멈춤", ev = "측정" },
  ["/stopspelltarget"] = { cond = true, kind = "plain", verb = "주문 대상 지정 취소", ev = "확인" },
  ["/stopmacro"]     = { cond = true,  kind = "stop",  verb = "매크로를 여기서 멈춤", ev = "측정" },
  ["/petattack"]     = { cond = true,  kind = "unit",  verb = "소환수 공격", ev = "확인" },
  ["/petfollow"]     = { cond = true,  kind = "plain", verb = "소환수 따라오기", ev = "확인" },
  ["/petstay"]       = { cond = true,  kind = "plain", verb = "소환수 대기", ev = "확인" },
  ["/petpassive"]    = { cond = true,  kind = "plain", verb = "소환수 방어 안 함", ev = "확인" },
  ["/petdefensive"]  = { cond = true,  kind = "plain", verb = "소환수 방어", ev = "확인" },
  ["/petassist"]     = { cond = true,  kind = "plain", verb = "소환수 지원", ev = "확인" },
  ["/petautocaston"] = { cond = true,  kind = "spell", verb = "소환수 자동 시전 켜기", ev = "확인" },
  ["/petautocastoff"] = { cond = true, kind = "spell", verb = "소환수 자동 시전 끄기", ev = "확인" },
  ["/cancelaura"]    = { cond = true,  kind = "spell", verb = "효과 취소", ev = "확인" },
  ["/cancelform"]    = { cond = true,  kind = "plain", verb = "변신(형상) 취소", ev = "확인" },
  ["/dismount"]      = { cond = true,  kind = "plain", verb = "탈것에서 내리기", ev = "측정" },
  ["/equip"]         = { cond = true,  kind = "spell", verb = "장착", ev = "측정" },
  ["/equipslot"]     = { cond = true,  kind = "spell", verb = "칸에 장착", ev = "확인" },
  ["/equipset"]      = { cond = true,  kind = "spell", verb = "장비 세트 장착", ev = "확인" },
  ["/click"]         = { cond = true,  kind = "plain", verb = "단추 누르기", ev = "확인" },
  ["/run"]           = { cond = false, kind = "lua",   verb = "Lua 코드 실행", ev = "측정" },
  ["/script"]        = { cond = false, kind = "lua",   verb = "Lua 코드 실행", ev = "측정" },
  ["/console"]       = { cond = false, kind = "plain", verb = "게임 설정 바꾸기", ev = "확인" },
  ["/say"]  = { cond = false, kind = "chat", verb = "일반 대화", ev = "확인" },
  ["/s"]    = { cond = false, kind = "chat", verb = "일반 대화", ev = "확인" },
  ["/yell"] = { cond = false, kind = "chat", verb = "외치기", ev = "확인" },
  ["/y"]    = { cond = false, kind = "chat", verb = "외치기", ev = "확인" },
  ["/party"] = { cond = false, kind = "chat", verb = "파티 대화", ev = "확인" },
  ["/p"]    = { cond = false, kind = "chat", verb = "파티 대화", ev = "확인" },
  ["/raid"] = { cond = false, kind = "chat", verb = "공격대 대화", ev = "확인" },
  ["/ra"]   = { cond = false, kind = "chat", verb = "공격대 대화", ev = "확인" },
  ["/instance"] = { cond = false, kind = "chat", verb = "인스턴스 대화", ev = "확인" },
  ["/i"]    = { cond = false, kind = "chat", verb = "인스턴스 대화", ev = "확인" },
  ["/guild"] = { cond = false, kind = "chat", verb = "길드 대화", ev = "확인" },
  ["/g"]    = { cond = false, kind = "chat", verb = "길드 대화", ev = "확인" },
  ["/emote"] = { cond = false, kind = "chat", verb = "감정 표현 글", ev = "확인" },
  ["/e"]    = { cond = false, kind = "chat", verb = "감정 표현 글", ev = "확인" },
  ["/me"]   = { cond = false, kind = "chat", verb = "감정 표현 글", ev = "확인" },
  ["/whisper"] = { cond = false, kind = "chat", verb = "귓속말", ev = "확인" },
  ["/w"]    = { cond = false, kind = "chat", verb = "귓속말", ev = "확인" },
}

-- 한국어 별칭 (koKR GlobalStrings, 확인)
GR.ALIASES = {
  ["/시전"] = "/cast", ["/연속시전"] = "/castsequence", ["/사용"] = "/use",
  ["/대상"] = "/target", ["/매크로중지"] = "/stopmacro", ["/실행"] = "/run",
}

-- 이 클라이언트에 없다고 확인된 명령
GR.MISSING = {
  ["/interact"] = "이 클라이언트에는 /interact 명령이 없습니다(블리자드 원본·사용자 확인 2026-11-21). 매크로 창은 아무 글이나 저장하지만 실행하면 '알 수 없는 명령' 안내만 나옵니다.",
}

-- 조건: arg = "none"(인자 없음) / "opt"(있어도 됨) / "req"(꼭 필요), say = 설명(인자 %s), ev = 근거
GR.CONDS = {
  mod        = { arg = "opt",  say = "%s 키를 누르고 있으면", sayAny = "수정키를 누르고 있으면", no = "%s 키를 누르지 않았으면", noAny = "수정키를 누르지 않았으면", ev = "측정" },
  button     = { arg = "req",  say = "마우스 %s 단추로 눌렀으면", no = "마우스 %s 단추로 누르지 않았으면", ev = "확인" },
  help       = { arg = "none", say = "아군이면", no = "아군이 아니면", ev = "측정" },
  harm       = { arg = "none", say = "적이면", no = "적이 아니면", ev = "측정" },
  dead       = { arg = "none", say = "죽어 있으면", no = "살아 있으면", ev = "측정" },
  exists     = { arg = "none", say = "있으면", no = "없으면", ev = "측정" },
  combat     = { arg = "none", say = "전투 중이면", no = "전투 중이 아니면", ev = "측정" },
  stance     = { arg = "opt",  say = "태세·형상 %s번이면", sayAny = "태세·형상 중이면", no = "태세·형상 %s번이 아니면", noAny = "태세·형상이 없으면", ev = "측정" },
  stealth    = { arg = "none", say = "은신 중이면", no = "은신 중이 아니면", ev = "측정" },
  mounted    = { arg = "none", say = "탈것을 탔으면", no = "탈것을 타지 않았으면", ev = "확인" },
  flying     = { arg = "none", say = "날고 있으면", no = "날고 있지 않으면", ev = "확인" },
  flyable    = { arg = "none", say = "날 수 있는 곳이면", no = "날 수 없는 곳이면", ev = "확인" },
  swimming   = { arg = "none", say = "헤엄치고 있으면", no = "헤엄치고 있지 않으면", ev = "확인" },
  indoors    = { arg = "none", say = "실내면", no = "실내가 아니면", ev = "확인" },
  outdoors   = { arg = "none", say = "실외면", no = "실외가 아니면", ev = "확인" },
  group      = { arg = "opt",  say = "%s 중이면", sayAny = "파티나 공격대 중이면", no = "%s 중이 아니면", noAny = "파티·공격대 중이 아니면", ev = "확인" },
  pet        = { arg = "opt",  say = "소환수(%s)가 있으면", sayAny = "소환수가 있으면", no = "소환수(%s)가 없으면", noAny = "소환수가 없으면", ev = "확인" },
  known      = { arg = "req",  say = "%s을(를) 배웠으면", no = "%s을(를) 배우지 않았으면", ev = "측정" },
  equipped   = { arg = "req",  say = "%s을(를) 장착했으면", no = "%s을(를) 장착하지 않았으면", ev = "측정" },
  channeling = { arg = "opt",  say = "정신 집중(%s) 중이면", sayAny = "정신 집중 중이면", no = "정신 집중(%s) 중이 아니면", noAny = "정신 집중 중이 아니면", ev = "확인" },
  actionbar  = { arg = "req",  say = "행동 단축바 %s쪽이면", no = "행동 단축바 %s쪽이 아니면", ev = "확인" },
  bonusbar   = { arg = "opt",  say = "보조 단축바 %s이면", sayAny = "보조 단축바면", no = "보조 단축바 %s이 아니면", noAny = "보조 단축바가 아니면", ev = "확인" },
  resting    = { arg = "none", say = "휴식 중이면", no = "휴식 중이 아니면", ev = "확인" },
  cursor     = { arg = "none", say = "커서에 무언가 들고 있으면", no = "커서가 비어 있으면", ev = "확인" },
  vehicleui  = { arg = "none", say = "탈것 조종 화면이면", no = "탈것 조종 화면이 아니면", ev = "확인" },
  overridebar = { arg = "none", say = "대체 단축바면", no = "대체 단축바가 아니면", ev = "확인" },
  possessbar = { arg = "none", say = "지배 단축바면", no = "지배 단축바가 아니면", ev = "확인" },
  extrabar   = { arg = "none", say = "추가 단추가 있으면", no = "추가 단추가 없으면", ev = "확인" },
  petbattle  = { arg = "none", say = "애완동물 대전 중이면", no = "애완동물 대전 중이 아니면", ev = "확인" },
  party      = { arg = "none", say = "파티원이면", no = "파티원이 아니면", ev = "확인" },
  raid       = { arg = "none", say = "공격대원이면", no = "공격대원이 아니면", ev = "확인" },
  spec       = { arg = "req",  say = "전문화 %s이면", no = "전문화 %s이 아니면", ev = "추정" },
  unithasvehicleui = { arg = "none", say = "대상이 탈것 조종 중이면", no = "대상이 탈것 조종 중이 아니면", ev = "확인" },
}
GR.COND_ALIAS = { modifier = "mod", btn = "button", form = "stance", worn = "equipped", bar = "actionbar" }

-- 매크로에는 없는 조건(사람·AI가 자주 쓰는 잘못)
GR.IMPOSSIBLE = {
  buff = "버프", debuff = "디버프", aura = "효과", health = "체력", hp = "체력", mana = "마나", power = "자원",
  cooldown = "재사용 대기시간", cd = "재사용 대기시간", range = "거리", inrange = "거리", usable = "사용 가능 여부",
}

-- 수정키 이름
GR.MOD_SAY = { shift = "Shift", ctrl = "Ctrl", alt = "Alt", lshift = "왼쪽 Shift", rshift = "오른쪽 Shift",
  lctrl = "왼쪽 Ctrl", rctrl = "오른쪽 Ctrl", lalt = "왼쪽 Alt", ralt = "오른쪽 Alt" }
GR.BUTTON_SAY = { ["1"] = "왼쪽", ["2"] = "오른쪽", ["3"] = "가운데", LeftButton = "왼쪽", RightButton = "오른쪽" }

-- 대상 단위
GR.UNITS = {
  player = "나", target = "지금 대상", focus = "주시 대상", mouseover = "마우스 올린 대상", cursor = "커서 위치",
  pet = "소환수", none = "대상 없이", vehicle = "탈것", npc = "대화 중인 NPC",
}
GR.UNIT_EV = { focus = "미확인", cursor = "추정", mouseover = "측정", player = "측정", target = "측정" }

function GR.Unit(u)
  if not u or u == "" then return nil end
  u = u:lower()
  local n = 0
  -- 끝에 붙은 "target"은 "~의 대상" (targettarget, mouseovertarget, party1target)
  while #u > 6 and u:sub(-6) == "target" do u = u:sub(1, -7) n = n + 1 end
  local ok = GR.UNITS[u] or u:match("^party[1-4]$") or u:match("^raid%d+$") or u:match("^partypet[1-4]$")
    or u:match("^raidpet%d+$") or u:match("^arena[1-5]$") or u:match("^boss[1-8]$")
  if not ok then return nil end
  local say = GR.UNITS[u] or u
  for _ = 1, n do say = say .. "의 대상" end
  return say
end
