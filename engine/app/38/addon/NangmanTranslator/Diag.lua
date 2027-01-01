local NT = NangmanTr
if not NT then return end

local CHAT_UI = { "ElvUI", "FlareUI", "Prat-3.0", "Chattynator", "Glass", "Chatter", "WIM", "BasicChatMods", "Tukui", "ls_UI", "NDui", "SUI", "LUI", "KkthnxUI", "GW2_UI" }

local function addOn(name)
  local f = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  if not f then return false end
  local ok, v = pcall(f, name)
  return ok and v and true or false
end

local function meta(name, key)
  local f = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
  if not f then return "?" end
  local ok, v = pcall(f, name, key)
  return ok and v or "?"
end

local function loadedList()
  local o = {}
  local nf = C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns
  local gi = C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
  if not (nf and gi) then return o end
  local ok, n = pcall(nf)
  if not ok or not n then return o end
  for i = 1, n do
    local ok2, name = pcall(gi, i)
    if ok2 and name and addOn(name) then o[#o + 1] = name end
  end
  return o
end

local function chatUI()
  local o = {}
  for _, n in ipairs(CHAT_UI) do if addOn(n) then o[#o + 1] = n end end
  return o
end

local function chatShown()
  local f = ChatFrame1
  if not f then return false, "없음" end
  local ok, vis = pcall(f.IsVisible, f)
  if not ok then return nil, "확인 불가" end
  if not vis then return false, "숨겨짐" end
  local a = 1
  pcall(function() a = f:GetEffectiveAlpha() end)
  if a < 0.05 then return false, "투명" end
  local l, b, w, h
  pcall(function() l, b, w, h = f:GetRect() end)
  if not l or not w or w < 20 or h < 20 then return false, "크기 0" end
  local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
  local es = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
  if l * es > sw or b * es > sh or (l + w) * es < 0 or (b + h) * es < 0 then return false, "화면 밖" end
  return true, "보임"
end

local function scale()
  local pw, ph = GetPhysicalScreenSize()
  local es = UIParent:GetEffectiveScale()
  local ideal = ph and ph > 0 and 768 / ph or nil
  return es, ideal, pw, ph
end

local function covers()
  local o = {}
  local strip = _G.NangmanTrTranslateStrip
  local ph = NT.screenH and NT.screenH() or select(2, GetPhysicalScreenSize())
  if not ph or ph <= 0 then return o end
  local u = 768 / ph
  local sw, sh = 140 * 3 * u, 3 * u
  local f = EnumerateFrames and EnumerateFrames()
  local n = 0
  while f and n < 20000 do
    n = n + 1
    if f ~= strip and not f.ntDot then
      local ok, hit = pcall(function()
        if not f:IsVisible() or f:GetFrameStrata() ~= "TOOLTIP" or f:GetFrameLevel() < 9000 then return false end
        local l, b, w, h = f:GetRect()
        if not l then return false end
        local k = f:GetEffectiveScale()
        l, b, w, h = l * k, b * k, w * k, h * k
        return l < sw and l + w > 0 and b < sh and b + h > 0
      end)
      if ok and hit then
        local okn, nm = pcall(function()
          local src = f.GetSourceLocation and tostring(f:GetSourceLocation() or ""):match("[Aa]dd[Oo]ns[/\\]([^/\\]+)")
          if src then return src .. " " .. f:GetFrameLevel() end
          return f:GetName() or f:GetParent() and f:GetParent():GetName() or f:GetDebugName() end)
        if not okn or nm == "" then nm = nil end
        o[#o + 1] = nm or "이름 없는 창"
        if #o >= 3 then break end
      end
    end
    local ok, nx = pcall(EnumerateFrames, f)
    f = ok and nx or nil
  end
  return o
end

function NT.diag()
  local L, code = {}, {}
  local ver = meta("NangmanTranslator", "Version")
  local alive = NT.alive and NT.alive() or false
  L[#L + 1] = "[낭만 진단] 애드온 " .. tostring(ver) .. " · 번역기 " .. (alive and "연결됨" or "연결 안 됨")
  code[#code + 1] = "v=" .. tostring(ver)

  local cv = covers()
  if #cv > 0 then L[#L + 1] = "⚠ 화면 왼쪽 아래 가림: " .. table.concat(cv, ", ") code[#code + 1] = "cv=" .. cv[1]:sub(1, 24)
  else L[#L + 1] = "✓ 화면 왼쪽 아래: 가린 창 없음" end

  local cu = chatUI()
  local vis, why = chatShown()
  local cname = #cu > 0 and table.concat(cu, ", ") or "기본"
  if vis == nil then L[#L + 1] = "? 기본 대화창: 확인 불가"
  elseif vis then L[#L + 1] = "✓ 기본 대화창: " .. cname .. " · 보임"
  else L[#L + 1] = "⚠ 기본 대화창: " .. cname .. " · " .. why .. " (전장에서 대화를 못 읽음)" end
  code[#code + 1] = "c=" .. (vis and "1" or "0") .. (#cu > 0 and ("," .. cu[1]) or "")

  local es, ideal, pw, ph = scale()
  local sline = ("UI 배율 %.2f"):format(es or 0)
  if ideal then sline = sline .. (" (해상도 %dx%d · 딱 맞는 값 %.2f)"):format(pw or 0, ph or 0, ideal) end
  local elv = addOn("ElvUI")
  if elv and ideal and math.abs(es - ideal) > 0.02 then L[#L + 1] = "⚠ " .. sline .. " · ElvUI 배율이 해상도와 안 맞음" code[#code + 1] = ("s=%.2f/%.2f"):format(es, ideal)
  else L[#L + 1] = "✓ " .. sline end

  local dual = NT.chatDual and NT.chatDual() or false
  local native = NT.chatNative and NT.chatNative() or false
  local has = ChatFrame_ContainsMessageGroup or (ChatFrameUtil and ChatFrameUtil.ContainsMessageGroup)
  local cf, why2 = nil, {}
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local f = _G["ChatFrame" .. i]
    if f then
      local okv, v = pcall(f.IsVisible, f)
      why2[#why2 + 1] = i .. (okv and v and "보임" or "숨김")
      if okv and v and not cf then
        if has then
          for _, grp in ipairs({ "INSTANCE_CHAT", "PARTY", "RAID" }) do
            local ok, yes = pcall(has, f, grp)
            if ok and yes then cf = f break end
          end
        end
      end
    end
  end
  if not cf then for i = 1, (NUM_CHAT_WINDOWS or 10) do local f = _G["ChatFrame" .. i] if f and f:IsVisible() then cf = f break end end end
  local rl = "전장 읽기 자리: "
  if not native then rl = rl .. "번역창 (같이 쓰기 꺼짐)" code[#code + 1] = "o=-"
  elseif cf and cf:GetLeft() then rl = rl .. (cf:GetName() or "?") .. ("  %d,%d %dx%d"):format(cf:GetLeft(), cf:GetBottom(), cf:GetWidth(), cf:GetHeight()) code[#code + 1] = "o=1"
  else rl = "⚠ " .. rl .. "못 찾음 · 보이는 기본 대화창 없음 (" .. table.concat(why2, " ") .. ")" code[#code + 1] = "o=0" end
  L[#L + 1] = rl .. " · 같이 쓰기 " .. (dual and "켬" or "끔")

  local lk = NT.locked and NT.locked()
  L[#L + 1] = "대화 잠김(전장·보스전): " .. (lk and "예" or "아니오")
  code[#code + 1] = "l=" .. (lk and "1" or "0")
  code[#code + 1] = "d=" .. (dual and "1" or "0")

  local ads = loadedList()
  L[#L + 1] = "애드온 " .. #ads .. "개: " .. table.concat(ads, ", ")
  code[#code + 1] = "a=" .. table.concat(ads, ","):gsub("[;\t\n]", ""):sub(1, 400)
  return table.concat(L, "\n"), table.concat(code, ";")
end

function NT.diagPush()
  local ok, a, code = pcall(NT.diag)
  if not (ok and code) then code = "v=" .. tostring(meta("NangmanTranslator", "Version")) .. ";e=" .. (tostring(a or "?"):gsub("[;\t\n=]", " ")):sub(1, 160) end
  if NT.push then pcall(NT.push, "DG", code) end
end

local function sec(v)
  if issecretvalue and issecretvalue(v) then return "잠김" end
  if v == nil then return "없음" end
  return tostring(v)
end

local function palDiag()
  local o = { "[낭만 친구 진단]" }
  local function add(s) o[#o + 1] = s end
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  add("파티 인원 " .. sec(n) .. " · 레이드 " .. sec(IsInRaid and IsInRaid()))
  local pre = (IsInRaid and IsInRaid()) and "raid" or "party"
  for i = 1, math.min(5, math.max(n, 4)) do
    local u = pre .. i
    if UnitExists(u) then
      local ok1, nm, rl = pcall(UnitName, u)
      local ok2, _, cf = pcall(UnitClass, u)
      local ok3, lv = pcall(UnitLevel, u)
      local ok4, g = pcall(UnitGUID, u)
      local line = u .. " 이름=" .. sec(ok1 and nm) .. " 서버=" .. sec(ok1 and rl) .. " 직업=" .. sec(ok2 and cf) .. " 레벨=" .. sec(ok3 and lv) .. " GUID=" .. ((ok4 and g and not (issecretvalue and issecretvalue(g))) and "있음" or sec(ok4 and g))
      if ok4 and g and C_FriendList and C_FriendList.IsFriend then local okf, f = pcall(C_FriendList.IsFriend, g) line = line .. " 친구=" .. sec(okf and f) end
      if ok4 and g and GetPlayerInfoByGUID then local okp, c2, _, r2 = pcall(GetPlayerInfoByGUID, g) line = line .. " GUID직업=" .. sec(okp and c2) end
      add(line)
    end
  end
  if C_FriendList and C_FriendList.GetNumFriends then
    local ok, nf = pcall(C_FriendList.GetNumFriends)
    add("친구 수=" .. sec(ok and nf))
    if ok and type(nf) == "number" and nf > 0 and C_FriendList.GetFriendInfoByIndex then
      for i = 1, math.min(nf, 3) do
        local okf, fi = pcall(C_FriendList.GetFriendInfoByIndex, i)
        if okf and type(fi) == "table" then add("친구" .. i .. " 이름=" .. sec(fi.name) .. " 레벨=" .. sec(fi.level) .. " 직업=" .. sec(fi.className) .. " 접속=" .. sec(fi.connected) .. " GUID=" .. (fi.guid and "있음" or "없음")) else add("친구" .. i .. " 정보 못 읽음") end
      end
    end
  else add("C_FriendList 없음") end
  local okI, iname, itype, diff, dname, maxp, _, _, iid = pcall(GetInstanceInfo)
  add("지금 장소=" .. sec(okI and iname) .. " 종류=" .. sec(okI and itype) .. " 번호=" .. sec(okI and iid))
  local okZ, z = pcall(GetRealZoneText)
  local okS, sz = pcall(GetSubZoneText)
  add("지역=" .. sec(okZ and z) .. " 세부=" .. sec(okS and sz))
  if C_Map and C_Map.GetBestMapForUnit then
    for _, u in ipairs({ "player", pre .. "1" }) do
      if UnitExists(u) then
        local okm, mid = pcall(C_Map.GetBestMapForUnit, u)
        local mn = "-"
        if okm and type(mid) == "number" and C_Map.GetMapInfo then local oki, mi = pcall(C_Map.GetMapInfo, mid) if oki and type(mi) == "table" then mn = sec(mi.name) end end
        add(u .. " 지도=" .. sec(okm and mid) .. " " .. mn)
      end
    end
  else add("C_Map 없음") end
  return table.concat(o, "\n")
end

local function show(fn)
  local ok, t = pcall(fn or NT.diag)
  if not ok then t = "[낭만 진단] 점검 중 오류: " .. tostring(t) end
  local w = _G.NangmanDiagWin
  if not w then
    w = CreateFrame("Frame", "NangmanDiagWin", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    w:SetSize(520, 300) w:SetPoint("CENTER") w:SetFrameStrata("DIALOG") w:EnableMouse(true) w:SetMovable(true)
    w:RegisterForDrag("LeftButton") w:SetScript("OnDragStart", w.StartMoving) w:SetScript("OnDragStop", w.StopMovingOrSizing)
    if w.SetBackdrop then w:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 }) w:SetBackdropColor(0.05, 0.05, 0.05, 0.95) w:SetBackdropBorderColor(0.88, 0.73, 0.35, 0.8) end
    local sf = CreateFrame("ScrollFrame", nil, w, "UIPanelScrollFrameTemplate") sf:SetPoint("TOPLEFT", 10, -10) sf:SetPoint("BOTTOMRIGHT", -30, 32)
    local eb = CreateFrame("EditBox", nil, sf) eb:SetMultiLine(true) eb:SetFontObject(ChatFontNormal) eb:SetWidth(470) eb:SetAutoFocus(false)
    eb:SetScript("OnEscapePressed", function() w:Hide() end) sf:SetScrollChild(eb) w.eb = eb
    local x = CreateFrame("Button", nil, w, "UIPanelButtonTemplate") x:SetSize(60, 20) x:SetPoint("BOTTOMRIGHT", -8, 6) x:SetText("닫기") x:SetScript("OnClick", function() w:Hide() end)
    tinsert(UISpecialFrames, "NangmanDiagWin")
  end
  w.eb:SetText(t) w:Show() w.eb:SetFocus() w.eb:HighlightText()
  if not fn then NT.diagPush() end
end

local function fnCheck()
  local o = {}
  local function add(pass, name, val) o[#o + 1] = (pass == nil and "· " or (pass and "✓ " or "⚠ ")) .. name .. " · " .. tostring(val) end
  local bv, bb = GetBuildInfo()
  add(nil, "애드온", tostring(meta("NangmanTranslator", "Version")) .. " · 클라이언트 " .. tostring(bv) .. "." .. tostring(bb))
  local alive = NT.alive and NT.alive() or false
  add(alive, "번역기 연결", alive and "됨" or "안 됨 (번역기를 켜 주세요)")
  local on = NT.trUse()
  add(nil, "번역", NT.trRead() and "켬 · 대화창 글자 읽는 중" or on and "켬" or "끔")
  local dual = NT.chatDual and NT.chatDual() or false
  local native = NT.chatNative and NT.chatNative() or false
  add(nil, "대화창 방식", dual and "기본창 같이 쓰기" or (native and "기본 대화창" or "번역 대화창"))
  local p = _G.NangmanTrChat
  local pw, ph = p and p:GetWidth() or 0, p and p:GetHeight() or 0
  add(p ~= nil and p:GetLeft() ~= nil and pw > 50 and ph > 30, "번역 대화창 자리", p and ("%dx%d · %s"):format(pw, ph, (NT.chatCfg and NT.chatCfg().locked) and "잠김" or "풀림") or "없음")
  if NT.stripInfo then
    local has, q = NT.stripInfo()
    add(has and q < 6000, "신호 띠", (has and "있음" or "없음") .. " · 보낼 대기 " .. q .. "바이트")
  end
  local eb = _G.ChatFrame1EditBox
  local okc, ct = pcall(function() return eb and eb:GetAttribute("chatType") end)
  local sct = okc and ct ~= nil and not (issecretvalue and issecretvalue(ct))
  add(sct, "입력창 대화 종류 읽기", sct and tostring(ct) or "못 읽음")
  if NT.ebInfo then
    local nb = 0
    for i = 1, (NUM_CHAT_WINDOWS or 10) do if _G["ChatFrame" .. i .. "EditBox"] then nb = nb + 1 end end
    local a, b = NT.ebInfo()
    add(a >= nb and b >= nb and nb > 0, "기본 입력창 연결", "보내기 " .. a .. " · 미리보기 " .. b .. " / 입력창 " .. nb)
  end
  local st = NT.db and NT.db().trState
  local trs = type(st) == "table" and type(st.tr) == "table"
  add(trs, "번역 설정 받음", trs and "됨" or "아직 (번역기와 연결되면 받아요)")
  if trs and NT.pvProbe then
    local w = {}
    for _, c in ipairs({ "SAY", "PARTY", "RAID", "GUILD" }) do w[#w + 1] = c .. (NT.pvProbe(c) and "=번역" or "=그대로") end
    add(nil, "보낼 때 번역", table.concat(w, " "))
  end
  local um = UpdateAddOnMemoryUsage or (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage)
  local gm = GetAddOnMemoryUsage or (C_AddOns and C_AddOns.GetAddOnMemoryUsage)
  if um and gm then
    pcall(um)
    local okm, kb = pcall(gm, "NangmanTranslator")
    if okm and type(kb) == "number" then add(kb < 40000, "애드온 메모리", ("%.1fMB"):format(kb / 1024)) end
  end
  local okf, fps = pcall(GetFramerate)
  if okf and type(fps) == "number" then add(nil, "지금 프레임", ("%.0f"):format(fps)) end
  local okd, dt = pcall(NT.diag)
  if okd and type(dt) == "string" then
    for ln in dt:gmatch("[^\n]+") do
      if ln:find("^✓") or ln:find("^⚠") then o[#o + 1] = ln end
    end
  end
  local lg = NT.ebLog and NT.ebLog()
  if lg and #lg > 0 then
    o[#o + 1] = "[입력창 기록]"
    for i = math.max(1, #lg - 14), #lg do o[#o + 1] = lg[i] end
  end
  return o
end

function NT.fnCheck()
  local o = fnCheck()
  local n1, n2 = 0, 0
  for _, l in ipairs(o) do if l:find("^✓") then n1 = n1 + 1 elseif l:find("^⚠") then n2 = n2 + 1 end end
  if NT.push then pcall(NT.push, "CK", unpack(o)) C_Timer.After(3, function() pcall(NT.push, "CK", unpack(o)) end) end
  return "[낭만 기능 점검 · 게임 쪽] 통과 " .. n1 .. " · 확인 필요 " .. n2 .. "\n" .. table.concat(o, "\n") .. "\n\n프로그램 쪽 점검은 번역 대화창에 결과가 떠요 (10초쯤 걸려요)"
end

SLASH_NTPAL1 = "/ntpal"
SlashCmdList.NTPAL = function() show(palDiag) end

SLASH_NTDIAG1 = "/낭만진단"
SLASH_NTDIAG2 = "/ntdiag"
SlashCmdList.NTDIAG = function() show() NT.diagPush() end

SLASH_NTBGTEST1 = "/낭만전장시험"
SLASH_NTBGTEST2 = "/ntbgtest"
SLASH_NTFNCHK1 = "/낭만점검"
SLASH_NTFNCHK2 = "/ntcheck"
SlashCmdList.NTFNCHK = function() show(NT.fnCheck) end

SlashCmdList.NTBGTEST = function()
  if not NT.bgTest then return end
  local msg
  if NT.bgTesting and NT.bgTesting() then
    NT.bgTest(false)
    msg = "전장 읽기 시험 끝"
  elseif NT.bgOffNow and NT.bgOffNow() then
    msg = "지금은 이미 전장·인던 읽기 중이에요"
  elseif NT.bgTest(true) then
    msg = "전장 읽기 시험 시작 · 전장처럼 게임 대화창을 화면에서 읽어요 · 다시 입력하면 끝"
  else
    msg = "번역창을 켠 상태에서 입력해 주세요"
  end
  if UIErrorsFrame then UIErrorsFrame:AddMessage(msg, 1, 0.84, 0.42) end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
local due = 0
ev:SetScript("OnEvent", function()
  due = due + 1
  local my = due
  C_Timer.After(15, function() if my == due then NT.diagPush() end end)
end)
