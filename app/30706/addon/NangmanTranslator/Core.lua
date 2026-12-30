local NT = {}
NangmanTr = NT

function NT.screenH()
  if NT.physH then return NT.physH end
  local _, ph = GetPhysicalScreenSize()
  return ph
end

NT.MEDIA = "Interface\\AddOns\\NangmanTranslator\\media\\"
pcall(function()
  local hold = {}
  for i, nm in ipairs({ "GJ_MapleBold", "GJ_MapleLight", "GJ_UI", "GJ_UILight", "GJ_Binggrae", "GJ_MalgunBold", "GJ_Malgun", "Pretendard-Bold", "Pretendard-Light", "GJ_WarhavenBold", "GJ_Warhaven", "dot" }) do
    local ok, fo = pcall(CreateFont, "NangmanPreFont" .. i)
    if ok and fo and pcall(fo.SetFont, fo, NT.MEDIA .. nm .. ".ttf", 12, "") then
      pcall(function() local h = UIParent:CreateFontString(nil, "OVERLAY") h:SetFontObject(fo) h:SetText("가A") h:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2, 2) h:SetAlpha(0.02) hold[#hold + 1] = h end)
    end
  end
  if C_Timer then C_Timer.After(8, function() for _, h in ipairs(hold) do pcall(h.Hide, h) end end) end
end)

local function loaded(name)
  if C_AddOns and C_AddOns.IsAddOnLoaded then
    local ok, v = pcall(C_AddOns.IsAddOnLoaded, name)
    if ok and v then return true end
  end
  if IsAddOnLoaded then
    local ok, v = pcall(IsAddOnLoaded, name)
    if ok and v then return true end
  end
  return false
end
NT.inert = (ForeverKitTranslate ~= nil)

function NT.secret(v) return issecretvalue and issecretvalue(v) end
local foc = setmetatable({}, { __mode = "k" })
local function watch(eb)
  if foc[eb] ~= nil or not eb.HookScript then return end
  foc[eb] = false
  pcall(eb.HookScript, eb, "OnEditFocusGained", function(s) foc[s] = true end)
  pcall(eb.HookScript, eb, "OnEditFocusLost", function(s) foc[s] = false end)
end
function NT.focus(eb)
  if not eb or not eb.HasFocus then return false end
  watch(eb)
  local ok, v = pcall(eb.HasFocus, eb)
  if ok and not NT.secret(v) then v = v and true or false foc[eb] = v return v end
  return foc[eb] and true or false
end
for i = 1, (NUM_CHAT_WINDOWS or 10) do local eb = _G["ChatFrame" .. i .. "EditBox"] if eb then watch(eb) end end
function NT.kbFocus()
  if not GetCurrentKeyBoardFocus then return nil end
  local ok, v = pcall(GetCurrentKeyBoardFocus)
  if not ok or NT.secret(v) then return nil end
  return v
end
function NT.chanList()
  if not GetChannelList then return {} end
  local l = { GetChannelList() }
  for i = 1, select("#", GetChannelList()) do if NT.secret(l[i]) then return {} end end
  return l
end
function NT.instType()
  if not IsInInstance then return end
  local ok, inst, typ = pcall(IsInInstance)
  if not ok or NT.secret(inst) or NT.secret(typ) then return end
  if typ == "party" and C_Garrison and C_Garrison.IsOnGarrisonMap then
    local okG, g = pcall(C_Garrison.IsOnGarrisonMap)
    if okG and not NT.secret(g) and g then return "none" end
  end
  return typ or "none"
end

function NT.locked()
  local f = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
  if f then local ok, v = pcall(f) if ok and not NT.secret(v) then return v and true or false end end
  return NT.instType() ~= "none"
end

function NT.db()
  NangmanTranslatorDB = NangmanTranslatorDB or {}
  return NangmanTranslatorDB
end
function NT.tr()
  local d = NT.db()
  if type(d.translate) ~= "table" then d.translate = {} end
  return d.translate
end
function NT.trOn()
  local d = NangmanTranslatorDB
  return d and type(d.translate) == "table" and d.translate.on and true or false
end

function NT.trRead()
  local d = NangmanTranslatorDB
  return d and type(d.translate) == "table" and d.translate.bgOff and not d.translate.on and (not NT.alive or NT.alive()) and true or false
end
function NT.trUse() return NT.trOn() or NT.trRead() end

function NT.trLive() return NT.trOn() and (not NT.alive or NT.alive()) end

function NT.say(t) print("|cffe6c066[번역기]|r " .. t) end

do
  local seen = {}
  function NT.safe(fn)
    return function(...)
      local ok, e = pcall(fn, ...)
      if not ok then
        local k = tostring(e)
        if not seen[k] then
          seen[k] = true
          local h = geterrorhandler and geterrorhandler()
          if h then pcall(h, k) end
        end
      end
    end
  end
  function NT.onUpdate(f, fn) f:SetScript("OnUpdate", fn and NT.safe(fn) or nil) end
  function NT.onEvent(f, fn) f:SetScript("OnEvent", fn and NT.safe(fn) or nil) end
  function NT.hsf(a, b, c) if c ~= nil then hooksecurefunc(a, b, NT.safe(c)) else hooksecurefunc(a, NT.safe(b)) end end
end

do
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_LOGIN")
  f:SetScript("OnEvent", function()
    if NT.inert then
      print("|cffe6c066[번역기]|r ForeverKit 번역 기능이 켜져 있어서 낭만타우렌 번역기 애드온은 쉬어요 (툴킷 번역 기능을 그대로 씀)")
    end
  end)
end

do
  local SRV = { "공개", "거래", "수비", "파티찾기", "세계", "서비스", "초보", "general", "trade", "localdefense", "lookingforgroup", "worlddefense", "services", "newcomer" }
  local function base(n)
    if type(n) ~= "string" or NT.secret(n) then return nil end
    n = n:gsub("^%d+%.%s*", ""):gsub("%s+%-%s+.*$", ""):lower()
    if n == "" or n:find("^community:") then return nil end
    for _, w in ipairs(SRV) do if n:find(w, 1, true) then return nil end end
    return n
  end
  local function cls(m)
    if type(m) ~= "string" or NT.secret(m) then return "n" end
    if m:find("|H", 1, true) then return "h" end
    local s = m:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local ns = s:gsub("%s", "")
    if #ns < 2 then return "n" end
    local sym = select(2, ns:gsub("[#$%%&*()+/:<=>@%[%]\\{}_`]", ""))
    if #ns >= 10 and sym / #ns >= 0.15 then return "d" end
    local a = s:match("^(%S+)%s")
    if a and #a <= 6 and a:find("^%u[%u%d]+$") and s:find("%d[%.:,]") then return "d" end
    if s:find("[\234-\237][\128-\191][\128-\191]") then return "h" end
    local w = 0
    for t in s:gmatch("%S+") do if #t >= 2 and t:find("^%a*%l%a*[%.,!%?]*$") then w = w + 1 end end
    return w >= 2 and "h" or "n"
  end
  local function cdb() local d = NT.db() if type(d.dataCh) ~= "table" then d.dataCh = {} end return d.dataCh end
  function NT.isDataCh(n) local b = base(n) return (b and cdb()[b]) and true or false end
  local hits, human, memo, memoN = {}, {}, {}, 0
  local function unlist(name)
    local rm = ChatFrame_RemoveChannel or (ChatFrameUtil and ChatFrameUtil.RemoveChannel)
    if not rm then return end
    for i = 1, (NUM_CHAT_WINDOWS or 10) do local f = _G["ChatFrame" .. i] if f then pcall(rm, f, name) end end
  end
  local function judge(msg, chanStr, chanBase, lineID, guid)
    local nm = (type(chanBase) == "string" and chanBase ~= "" and not NT.secret(chanBase)) and chanBase or chanStr
    local b = base(nm)
    if not b then return false end
    local key = (lineID and not NT.secret(lineID)) and lineID or (b .. "\1" .. tostring(msg))
    if memo[key] ~= nil then return memo[key] end
    local d, drop = cdb(), false
    local mine = type(guid) == "string" and not NT.secret(guid) and guid == UnitGUID("player")
    local c = mine and "h" or cls(msg)
    if c == "h" then
      human[b] = (human[b] or 0) + (mine and 2 or 1)
      if d[b] and human[b] >= 2 then d[b] = nil if NT.chans then pcall(NT.chans) end end
    elseif d[b] then drop = true
    elseif c == "d" and not human[b] then
      hits[b] = (hits[b] or 0) + 1
      drop = true
      if hits[b] >= 3 then d[b] = true unlist(nm) if NT.chans then pcall(NT.chans) end end
    end
    memoN = memoN + 1 if memoN > 400 then memo, memoN = {}, 0 end
    memo[key] = drop
    return drop
  end
  function NT.chDrop(msg, chanStr, chanBase, lineID, guid)
    local ok, r = pcall(judge, msg, chanStr, chanBase, lineID, guid)
    return ok and r or false
  end
  local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
  if add then pcall(add, "CHAT_MSG_CHANNEL", function(_, _, msg, _, _, chanStr, _, _, _, _, chanBase, _, lineID, guid)
    if NT.inert then return false end
    return NT.chDrop(msg, chanStr, chanBase, lineID, guid)
  end) end
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_ENTERING_WORLD")
  f:SetScript("OnEvent", function()
    C_Timer.After(5, function()
      if NT.inert or not GetChannelList then return end
      local l = NT.chanList()
      local step = (type(l[3]) == "boolean" or (l[3] == nil and #l >= 3)) and 3 or 2
      for i = 1, #l, step do local nm = l[i + 1] if type(nm) == "string" and NT.isDataCh(nm) then unlist(nm) end end
    end)
  end)
end

do
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_LOGIN")
  f:SetScript("OnEvent", function()
    local d = NT.db()
    if d.bgSnd then return end
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    local set = (C_CVar and C_CVar.SetCVar) or SetCVar
    if not get or not set then return end
    local ok, v = pcall(get, "Sound_EnableSoundWhenGameIsInBackground")
    if not ok or v == nil then return end
    if tostring(v) ~= "1" then pcall(set, "Sound_EnableSoundWhenGameIsInBackground", "1") end
    d.bgSnd = true
  end)
end
