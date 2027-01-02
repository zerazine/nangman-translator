local NT = NangmanTr
if not NT or NT.inert then return end

local T = {}
NT.T = T
local db = NT.tr
local secret = NT.secret
local function chatEB()
  local f = ChatEdit_GetActiveWindow or (ChatFrameUtil and ChatFrameUtil.GetActiveWindow)
  if f then local ok, eb = pcall(f) if ok and eb then return eb end end
  local kb = NT.kbFocus()
  if kb and not (kb.IsForbidden and kb:IsForbidden()) and kb.GetName then local n = kb:GetName() if type(n) == "string" and n:find("^ChatFrame%d+EditBox$") then return kb end end
  return ChatFrame1EditBox
end

local function b64(s)
  local out, n = {}, #s
  for i = 1, n, 3 do
    local a, b, c = s:byte(i, i + 2)
    b, c = b or 0, c or 0
    local v = a * 65536 + b * 256 + c
    out[#out + 1] = math.floor(v / 262144) % 64
    out[#out + 1] = math.floor(v / 4096) % 64
    if i + 1 <= n then out[#out + 1] = math.floor(v / 64) % 64 end
    if i + 2 <= n then out[#out + 1] = v % 64 end
  end
  return out
end

local function cellPx() local c = tonumber(db().cell) return (c == 6 or c == 9) and c or 3 end
local PAYLOAD = 130
local BYTES = 96
local function nPay() return math.floor(PAYLOAD * 3 / cellPx()) end
local function nBytes() local c = cellPx() if c == 3 then return BYTES end return math.floor(nPay() * 6 / 8) end
local HEAD = 10
local HOLD = 0.1
local MAC = IsMacClient and IsMacClient() and true or false
local function framed()
  local g = (C_CVar and C_CVar.GetCVar) or GetCVar
  local ok, v = pcall(g, "gxMaximize")
  return ok and tostring(v) == "0"
end
local MACX = IsMacClient and IsMacClient() and 48 or 0
local LV = { 0, 40 / 255, 80 / 255, 120 / 255 }
local strip, cells
function NT.stripX() return MACX end
function NT.stripGeo() return MACX + cellPx() * (HEAD + nPay()), cellPx() end
NT.stripY = function(f, x, y)
  local ph = NT.screenH()
  if not (ph and ph > 0 and x and y and f) then return y end
  local es = f:GetEffectiveScale()
  local u = 768 / ph
  local cp = cellPx()
  if x * es >= u * (MACX + cp * (HEAD + nPay()) + 10) then return y end
  local need = u * (cp + 5) / es
  return y < need and need or y
end
local seq, lastShow, shownAny = 0, 0, false
local pendBytes = ""
local pendMid = ""

local function layout()
  local ph = NT.screenH()
  if not ph or ph <= 0 then ph = 1080 end
  if not MAC then MACX = db().side and framed() and 48 or 0 end
  local sz = (768 / ph) * cellPx()
  strip:ClearAllPoints()
  strip:SetPoint("BOTTOMLEFT", nil, "BOTTOMLEFT", (768 / ph) * MACX, 0)
  strip:SetSize(sz * (HEAD + nPay()), sz)
  for i = 1, HEAD + PAYLOAD do
    local t = cells[i]
    if not t then
      t = strip:CreateTexture(nil, "OVERLAY")
      if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) t:SetTexelSnappingBias(0) end
      cells[i] = t
    end
    t:ClearAllPoints()
    t:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", (i - 1) * sz, 0)
    t:SetSize(sz, sz)
  end
end
function NT.side()
  if MAC or not strip or not framed() then return end
  db().side = not db().side or nil
  layout()
  T.lastFeed = nil
end
local function makeStrip()
  if strip then return end
  strip = CreateFrame("Frame", "NangmanTrTranslateStrip", nil)
  strip:SetFrameStrata("TOOLTIP")
  strip:SetFrameLevel(9000)
  strip:SetScale(1)
  strip:EnableMouse(false)
  cells = {}
  layout()
  strip:Hide()
end
local function paint(i, v)
  local t = cells[i]
  t:SetColorTexture(LV[math.floor(v / 16) % 4 + 1], LV[math.floor(v / 4) % 4 + 1], LV[v % 4 + 1], 1)
  t:Show()
end
local function showPacket(vals)
  seq = (seq + 1) % 4096
  for k = 0, 3 do cells[k + 1]:SetColorTexture(LV[k + 1], LV[k + 1], LV[k + 1], 1) cells[k + 1]:Show() end
  local n, sum = #vals, 0
  for i = 1, n do sum = (sum + vals[i] * ((i % 7) + 1)) % 4096 end
  paint(5, math.floor(seq / 64)) paint(6, seq % 64)
  paint(7, math.floor(n / 64)) paint(8, n % 64)
  paint(9, math.floor(sum / 64)) paint(10, sum % 64)
  for i = 1, PAYLOAD do
    if i <= n then paint(HEAD + i, vals[i]) else cells[HEAD + i]:Hide() end
  end
  strip:Show()
end
local function clean(s)
  s = tostring(s or "")
  return (s:gsub("[\t\r\n]", " "))
end
local function recOf(...)
  local n = select("#", ...)
  local parts = {}
  for i = 1, n do parts[i] = clean((select(i, ...))) end
  return table.concat(parts, "\t") .. "\n"
end
local function push(...)
  local rec = recOf(...)
  if #pendBytes > 12000 then return end
  pendBytes = pendBytes .. rec
end
local function pushMid(...)
  pendMid = pendMid .. recOf(...)
  while #pendMid > 6000 do
    local nl = pendMid:find("\n", 1, true)
    if not nl then pendMid = "" break end
    pendMid = pendMid:sub(nl + 1)
  end
end
local function pushS(...)
  local rec = recOf(...)
  local nl = pendBytes:find("\n", 1, true)
  if nl then pendBytes = pendBytes:sub(1, nl) .. rec .. pendBytes:sub(nl + 1) else pendBytes = pendBytes .. rec end
end
function NT.trAck(sq) pushS("B", sq) end
do
  local got
  local ack = NT.trAck
  function NT.trAck(sq) if sq == "hi" then got = true end ack(sq) end
  local hf = CreateFrame("Frame")
  hf:RegisterEvent("PLAYER_ENTERING_WORLD")
  NT.onEvent(hf, function(_, _, isLogin)
    if not isLogin then return end
    got = nil
    for _, s in ipairs({ 5, 12, 20, 30, 45 }) do C_Timer.After(s, function() if not got then pushS("B", "hi") end end) end
  end)
end
local pendLow = ""
T.push = push
NT.push = push
local function pump(now)
  if now - lastShow < HOLD then return end
  local nb0 = nBytes()
  while #pendBytes < nb0 and #pendMid > 0 do
    local nl = pendMid:find("\n", 1, true)
    if nl then pendBytes = pendBytes .. pendMid:sub(1, nl) pendMid = pendMid:sub(nl + 1) else pendBytes = pendBytes .. pendMid pendMid = "" end
  end
  if #pendBytes == 0 and #pendLow > 0 then
    local nl = pendLow:find("\n", 1, true)
    if nl then pendBytes = pendLow:sub(1, nl) pendLow = pendLow:sub(nl + 1) else pendLow = "" end
  end
  if #pendBytes > 0 then
    local take = nb0
    if #pendBytes < take then take = #pendBytes end
    local chunk
    while take > 1 and take < #pendBytes do
      local nb = pendBytes:byte(take + 1)
      if nb >= 128 and nb < 192 then take = take - 1 else break end
    end
    chunk = pendBytes:sub(1, take)
    pendBytes = pendBytes:sub(take + 1)
    showPacket(b64(chunk))
    lastShow = now
    shownAny = true
  elseif shownAny and now - lastShow > 0.6 then
    strip:Hide()
    shownAny = false
  end
end

local KBN = { { "char", "TOGGLECHARACTER0" }, { "talent", "TOGGLETALENTS" }, { "bag", "OPENALLBAGS" }, { "lfg", "TOGGLELFGPARENT", "TOGGLEGROUPFINDER", "TOGGLELFG" }, { "book", "TOGGLESPELLBOOK" }, { "guild", "TOGGLEGUILDTAB", "TOGGLESOCIAL" }, { "menu", "TOGGLEGAMEMENU" } }
function NT.keyBinds()
  local o = {}
  for _, e in ipairs(KBN) do
    for i = 2, #e do
      local ok, v = pcall(GetBindingKey, e[i])
      if ok and type(v) == "string" and v ~= "" then o[#o + 1] = e[1] .. "=" .. v break end
    end
  end
  return table.concat(o, ";")
end

function NT.stripInfo() return strip ~= nil, #pendBytes + #pendMid + #pendLow, shownAny end

local EV = {
  "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE",
  "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
  "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
  "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM", "CHAT_MSG_CHANNEL", "CHAT_MSG_COMMUNITIES_CHANNEL",
}
local function chanDisp(n)
  if type(n) ~= "string" or secret(n) then return n end
  if n:find("^Community:") then
    local r
    local res = ChatFrame_ResolveChannelName or (ChatFrameUtil and ChatFrameUtil.ResolveChannelName)
    if res then local ok, v = pcall(res, n) if ok and type(v) == "string" and not secret(v) and v ~= "" then r = v end end
    if (not r or r == n) and C_Club and C_Club.GetClubInfo then
      local cid, sid = n:match("^Community:(%d+):(%d+)")
      if cid then
        local ok, ci = pcall(C_Club.GetClubInfo, cid)
        local ok2, si = pcall(C_Club.GetStreamInfo, cid, sid)
        local cn = ok and type(ci) == "table" and ci.name or nil
        local sn = ok2 and type(si) == "table" and si.name or nil
        if type(cn) == "string" and cn ~= "" then r = (type(sn) == "string" and sn ~= "") and (cn .. " - " .. sn) or cn end
      end
    end
    if r then n = r end
  end
  return (n:gsub("[;=\t]", " "))
end
NT.chanDisp = chanDisp
local function hexOf(r, g, b) return string.format("%02x%02x%02x", math.floor((r or 1) * 255 + 0.5), math.floor((g or 1) * 255 + 0.5), math.floor((b or 1) * 255 + 0.5)) end
NT.hexOf = hexOf
local function classHex(guid)
  if not guid or guid == "" or secret(guid) or not GetPlayerInfoByGUID then return "", "" end
  local ok, _, cls, _, _, sx = pcall(GetPlayerInfoByGUID, guid)
  if not ok or not cls then return "", "" end
  if sx == nil or secret(sx) then sx = "" end
  local c = (CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[cls]) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls])
  if not c then return "", tostring(sx) end
  return hexOf(c.r, c.g, c.b), tostring(sx)
end
NT.classHex = classHex
local myName = UnitName("player")
local pendLines = {}
local seenIDs = {}
local function playerLineID(t)
  return t:match("|Hplayer:[^:|]*:(%d+):") or t:match("|HBNplayer:[^:]*:[^:|]*:(%d+):")
end
local lineNo = 0
local SID = tostring(math.random(100000, 999999))
local recent = {}
local function remember(f)
  recent[#recent + 1] = { at = GetTime(), f = f }
  while #recent > 30 do table.remove(recent, 1) end
end
local function replay(now)
  if #pendLow > 0 then return end
  for _, r in ipairs(recent) do
    if now - r.at < 600 then
      local f = r.f
      pendLow = pendLow .. recOf(f[1], f[2], f[3], f[4], f[5], f[6], f[7], f[8], f[9], f[10], f[11], SID, "1")
    end
  end
end

local evf = CreateFrame("Frame")
for _, e in ipairs(EV) do pcall(evf.RegisterEvent, evf, e) end
local function onChatEv(_, ev, msg, sender, lang, chanStr, target, flags, zoneId, chanIdx, chanBase, _, lineID, guid, bnID)
  if secret(msg) or secret(sender) then
    NT.lockN = NT.lockN or {} NT.lockN[ev] = (NT.lockN[ev] or 0) + 1
    if T.onLock then pcall(T.onLock, ev) end
    if NT.dotPush and NT.trUse() then pcall(NT.dotPush, ev, sender, msg, chanIdx) end
    return
  end
  if T.onRead then pcall(T.onRead, ev) end
  if NT.dotPush and NT.bgTesting and NT.bgTesting() then pcall(NT.dotPush, ev, sender, msg, chanIdx) end
  if secret(chanStr) then chanStr = nil end
  if secret(chanBase) then chanBase = nil end
  if secret(chanIdx) then chanIdx = nil end
  if secret(target) then target = nil end
  if secret(lineID) then lineID = nil end
  if secret(guid) then guid = nil end
  if secret(bnID) then bnID = nil end
  if ev == "CHAT_MSG_CHANNEL" and NT.chDrop and NT.chDrop(msg, chanStr, chanBase, lineID, guid) then return end
  if NangmanTranslator_LinkKO then msg = NangmanTranslator_LinkKO(msg, sender, ev, guid) end
  if lineID and not secret(lineID) then
    local key = ":" .. tostring(lineID) .. ":"
    for i = #pendLines, 1, -1 do if pendLines[i][1]:find(key, 1, true) then table.remove(pendLines, i) end end
    seenIDs[tostring(lineID)] = GetTime()
  end
  local t = ev:sub(10)
  if t == "COMMUNITIES_CHANNEL" then t = "CHANNEL" end
  local me = 0
  local mine = UnitName("player") or myName
  if t == "WHISPER_INFORM" or t == "BN_WHISPER_INFORM" then me = 1
  elseif t ~= "WHISPER" and t ~= "BN_WHISPER" and (
    (type(guid) == "string" and not secret(guid) and guid == UnitGUID("player")) or
    (sender and mine and (sender == mine or sender:match("^([^%-]+)") == mine))) then me = 1 end
  local cnum, cname = "", ""
  if t == "CHANNEL" then cnum = tostring(chanIdx or "") cname = tostring(chanDisp(chanBase or chanStr) or "") end
  if (t == "BN_WHISPER" or t == "BN_WHISPER_INFORM") and type(bnID) == "number" and not secret(bnID) then
    cnum = tostring(bnID)
    if type(sender) ~= "string" or sender == "" or sender:find("|K", 1, true) then
      local nm
      if C_BattleNet and C_BattleNet.GetAccountInfoByID then
        local ok, info = pcall(C_BattleNet.GetAccountInfoByID, bnID)
        if ok and type(info) == "table" and type(info.battleTag) == "string" then nm = info.battleTag:match("^([^#]+)") end
      end
      if not nm and BNGetFriendInfoByID then
        local ok, _, _, tag = pcall(BNGetFriendInfoByID, bnID)
        if ok and type(tag) == "string" then nm = tag:match("^([^#]+)") end
      end
      if nm and nm ~= "" then sender = nm end
    end
  end
  local col = ChatTypeInfo and ChatTypeInfo[t == "CHANNEL" and ("CHANNEL" .. tostring(chanIdx or "")) or t]
  if not col and ChatTypeInfo then col = ChatTypeInfo[t] end
  lineNo = lineNo + 1
  local hx, sx = classHex(guid)
  if me == 1 then sx = "" end
  local f = { "C", t, cnum, cname, sender or "", hx, col and hexOf(col.r, col.g, col.b) or "ffffff", msg or "", me, 0, lineNo, SID }
  if NT.dotHid then local ok, r = pcall(NT.dotHid, f) if ok and r then return end end
  ((me ~= 1 and (t == "CHANNEL" or t == "SAY" or t == "YELL" or t == "EMOTE")) and pushMid or push)(f[1], f[2], f[3], f[4], f[5], f[6], f[7], f[8], f[9], f[10], f[11], SID, "0", sx)
  remember(f)
  local function re() pushMid(f[1], f[2], f[3], f[4], f[5], f[6], f[7], f[8], f[9], f[10], f[11], SID, "2", sx) end
  if t ~= "CHANNEL" or me == 1 then C_Timer.After(1.2, re) end
  if me == 1 then C_Timer.After(5, re) end
end
local function pkv(...) return select("#", ...), { ... } end
NT.onEvent(evf, function(self, ev, ...)
  local n, args = pkv(...)
  local getF = ChatFrame_GetMessageEventFilters or (ChatFrameUtil and ChatFrameUtil.GetMessageEventFilters)
  local okf, fl = pcall(function() return getF and getF(ev) end)
  if okf and type(fl) == "table" then
    for _, fn in ipairs(fl) do
      local _, r = pkv(pcall(fn, ChatFrame1, ev, unpack(args, 1, n)))
      if r[1] and r[2] then return end
    end
  end
  return onChatEv(self, ev, unpack(args, 1, n))
end)
local function hookCF()
  if not ChatFrame1 or T.hooked then return end
  T.hooked = true
  NT.hsf(ChatFrame1, "AddMessage", function(_, text, r, g, b)
    if type(text) ~= "string" or secret(text) or not text:find("%S") then return end
    if text:find("|HplayerCommunity:", 1, true) and text:find("|K", 1, true) then return end
    pendLines[#pendLines + 1] = { text, hexOf(r, g, b) }
  end)
end
local catOf, evTy = {}, {}
local CAT = { CHAT_MSG_LOOT = "loot", CHAT_MSG_MONEY = "loot", CHAT_MSG_CURRENCY = "loot", CHAT_MSG_COMBAT_XP_GAIN = "xp", CHAT_MSG_COMBAT_FACTION_CHANGE = "xp", CHAT_MSG_COMBAT_HONOR_GAIN = "xp", CHAT_MSG_SKILL = "xp", CHAT_MSG_MONSTER_SAY = "npc", CHAT_MSG_MONSTER_YELL = "npc", CHAT_MSG_MONSTER_EMOTE = "npc", CHAT_MSG_MONSTER_WHISPER = "npc", CHAT_MSG_RAID_BOSS_EMOTE = "npc", CHAT_MSG_RAID_BOSS_WHISPER = "npc" }
do
  local cf = CreateFrame("Frame")
  for e in pairs(CAT) do pcall(cf.RegisterEvent, cf, e) end
  NT.onEvent(cf, function(_, e, msg)
    if type(msg) == "string" and not secret(msg) and msg ~= "" then catOf[#catOf + 1] = { msg, CAT[e], GetTime(), evTy[e] } end
  end)
end
local FCL = { { "CHAT", "CHAT_CONFIG_CHAT_LEFT" }, { "CREATURE", "CHAT_CONFIG_CHAT_CREATURE_LEFT" }, { "COMBAT", "CHAT_CONFIG_OTHER_COMBAT" }, { "PVP", "CHAT_CONFIG_OTHER_PVP" }, { "SYSTEM", "CHAT_CONFIG_OTHER_SYSTEM", "OTHER" } }
local TALK = { SAY = 1, EMOTE = 1, YELL = 1, GUILD = 1, OFFICER = 1, WHISPER = 1, BN_WHISPER = 1, PARTY = 1, PARTY_LEADER = 1, RAID = 1, RAID_LEADER = 1, RAID_WARNING = 1, INSTANCE_CHAT = 1, INSTANCE_CHAT_LEADER = 1, GUILD_DISCORD = 1, VOICE_TEXT = 1 }
local function fcLists()
  if not _G.CHAT_CONFIG_OTHER_SYSTEM then
    local ld = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if ld then pcall(ld, "Blizzard_ChatConfig") end
  end
  local n = 0
  for _, g in ipairs(FCL) do if type(_G[g[2]]) == "table" then n = n + 1 end end
  return n > 0
end
local function fcSafe(v) return (tostring(v or ""):gsub("[;=|:]", " ")) end
local function fcLabel(e)
  local tx = e.text
  if type(tx) == "function" then local ok, v = pcall(tx) tx = ok and v or nil end
  if type(tx) ~= "string" or tx == "" then tx = _G[e.type] end
  if type(tx) ~= "string" or tx == "" then tx = e.type end
  return tx
end
function NT.fcGroups()
  if not T.s2 or not fcLists() then return end
  local out = {}
  for _, g in ipairs(FCL) do
    local l = _G[g[2]]
    if type(l) == "table" then
      local items = {}
      for _, e in ipairs(l) do
        if type(e) == "table" and type(e.type) == "string" then
          local ci = ChatTypeInfo and ChatTypeInfo[e.type]
          local ok = type(ci) == "table" and type(ci.r) == "number"
          items[#items + 1] = { e.type, fcLabel(e), ok and ci.r or 1, ok and ci.g or 1, ok and ci.b or 1 }
        end
      end
      local hd = _G[g[3] or g[1]]
      out[#out + 1] = { k = g[1], head = type(hd) == "string" and hd or g[1], items = items }
    end
  end
  return out
end
local function filtCat()
  if not fcLists() then return end
  local out = {}
  for _, g in ipairs(FCL) do
    local l = _G[g[2]]
    if type(l) == "table" then
      local p = {}
      for _, e in ipairs(l) do
        if type(e) == "table" and type(e.type) == "string" then
          local tx = fcLabel(e)
          local ci, hx = ChatTypeInfo and ChatTypeInfo[e.type], ""
          if type(ci) == "table" and type(ci.r) == "number" then hx = "=" .. string.format("%02x%02x%02x", math.floor(ci.r * 255 + 0.5), math.floor((ci.g or 1) * 255 + 0.5), math.floor((ci.b or 1) * 255 + 0.5)) end
          p[#p + 1] = e.type .. "=" .. fcSafe(tx) .. hx
        end
      end
      local hd = _G[g[3] or g[1]]
      out[#out + 1] = g[1] .. ":" .. fcSafe(type(hd) == "string" and hd or g[1]) .. ":" .. table.concat(p, ";")
    end
  end
  if #out > 0 then push("FC", table.concat(out, "|")) end
end
local function s2Reg()
  if T.s2Reg or not fcLists() or type(ChatTypeGroup) ~= "table" then return end
  T.s2Reg = true
  local cf = CreateFrame("Frame")
  for _, g in ipairs(FCL) do
    local l = _G[g[2]]
    if type(l) == "table" then
      for _, e in ipairs(l) do
        local ty = type(e) == "table" and e.type
        local evs = type(ty) == "string" and not TALK[ty] and ChatTypeGroup[ty]
        if type(evs) == "table" then
          for _, ev in pairs(evs) do
            if type(ev) == "string" and ev:find("^CHAT_MSG_") and ev ~= "CHAT_MSG_CHANNEL" and not evTy[ev] then
              evTy[ev] = ty
              if not CAT[ev] then pcall(cf.RegisterEvent, cf, ev) end
            end
          end
        end
      end
    end
  end
  NT.onEvent(cf, function(_, e, msg)
    if T.s2 and evTy[e] and type(msg) == "string" and not secret(msg) and msg ~= "" then catOf[#catOf + 1] = { msg, nil, GetTime(), evTy[e] } end
  end)
end
function NT.tyOf(text)
  if type(text) ~= "string" or secret(text) then return end
  local now = GetTime()
  for i = #catOf, 1, -1 do
    local x = catOf[i]
    if now - x[3] > 3 then break end
    if x[4] and text:find(x[1], 1, true) then return x[4] end
  end
end
function NT.s2On(on)
  T.s2 = on and true or false
  if T.s2 then pcall(s2Reg) pcall(filtCat) if NT.palRoster then C_Timer.After(1, NT.palRoster) end end
end
local function catFor(text, now)
  local c, ty, hit = "", "", false
  for i = #catOf, 1, -1 do
    local x = catOf[i]
    if now - x[3] > 3 then table.remove(catOf, i)
    elseif not hit and (x[2] or T.s2) and text:find(x[1], 1, true) then
      hit = true
      if x[2] then c = "/" .. x[2] end
      ty = x[4] or ""
    end
  end
  return c, ty
end

local FAKE = {
  { "Testwulf", "WHISPER", "d18f5a", "Hallo! Suchst du noch eine Gruppe für die Höhlen?" },
  { "Emmalyn", "PARTY", "f58cba", "tank can u pull next pack? i need to drink first" },
  { "Pierrot", "WHISPER", "69ccf0", "Salut ! Tu peux m'aider pour cette quête ?" },
  { "Ivanko", "PARTY", "c79c6e", "Привет всем, я танк. Идём в подземелье?" },
  { "Lucía", "WHISPER", "fff569", "¿Tienes hueco en el grupo? Soy sanadora." },
  { "Mirelle", "GUILD", "ff7d0a", "raid tonight 8pm server time, dont be late" },
  { "Kaelthorn", "CHANNEL", "40c7eb", "LF2M SFK need heal and dps, PST" },
  { "Haruka", "WHISPER", "abd473", "こんにちは！一緒にクエストしませんか？" },
}
local fakeAt, fakeI = 0, 0
local function fake(now)
  if not db().test or now < fakeAt then return end
  fakeAt = now + 15
  fakeI = fakeI % #FAKE + 1
  local f = FAKE[fakeI]
  local col = ChatTypeInfo and ChatTypeInfo[f[2] == "CHANNEL" and "CHANNEL4" or f[2]]
  lineNo = lineNo + 1
  push("C", f[2], f[2] == "CHANNEL" and "4" or "", f[2] == "CHANNEL" and "LookingForGroup" or "", f[1], f[3], col and hexOf(col.r, col.g, col.b) or "ffffff", f[4], 0, 1, lineNo, SID, "0")
end

local function chatPanel() return _G.NangmanTrChat end
local lastEdit, lastVis
local edT0
function NT.realTyping()
  if NT.machBusy and NT.machBusy() then return false end
  local eb = chatEB()
  if not NT.focus(eb) then edT0 = nil return false end
  local now = GetTime() edT0 = edT0 or now
  local tx = eb:GetText() or ""
  if tx:sub(1, 1) == "/" then return false end
  if tx == "" and now - edT0 < 0.8 then return false end
  return true
end
local function applyHide()
  local p = chatPanel()
  if not p then return end
  local on = db().on
  local eb = chatEB()
  local typing = NT.focus(eb)
  local w = on and 0 or 1
  if on and T.onAt then local age = GetTime() - T.onAt if age < 0.4 then w = 1 elseif age < 0.7 then w = 1 - (age - 0.4) / 0.3 end end
  for _, k in ipairs({ p:GetChildren() }) do
    if k.AddMessage and k.ScrollToBottom and math.abs(k:GetAlpha() - w) > 0.01 then k:SetAlpha(w) end
  end
  if p.chrome then
    if on then
      local cw = NT.realTyping() and 1 or 0
      if T.onAt and GetTime() - T.onAt < 0.7 and not typing then local age = GetTime() - T.onAt cw = (age < 0.4) and 1 or (1 - (age - 0.4) / 0.3) end
      if p.chrome:GetAlpha() ~= cw then p.chrome:SetAlpha(cw) end
      T.chromeForced = true
    elseif T.chromeForced then
      T.chromeForced = nil
      p.chrome:SetAlpha(1)
    end
  end
  if GetTime() > (T.stAt or 0) then T.stAt = GetTime() + 2 lastEdit = nil T.lastKb = nil T.cbN = (T.cbN or 0) + 1 if T.cbN % 3 == 0 then T.lastCb = nil end end
  local cb = InCombatLockdown and InCombatLockdown() and 1 or 0
  if cb ~= T.lastCb then T.lastCb = cb pushS("Q", cb) end
  if typing ~= lastEdit then lastEdit = typing pushS("E", typing and 1 or 0) end
  if GetTime() > (T.ebAt or 0) then
    T.ebAt = GetTime() + 10
    local k1, k2 = GetBindingKey("OPENCHAT")
    local en = k1 == "ENTER" or k2 == "ENTER"
    if not en then pushS("EB", 0) end
    local ck = en and "ENTER" or k1 or k2 or "-"
    if ck ~= T.ck or GetTime() > (T.ckAt or 0) then T.ck = ck T.ckAt = GetTime() + 60 pushS("CK", ck) end
    local sb = NT.sigOk and NT.sigOk()
    if sb == false and NT.sigBind and not InCombatLockdown() then pcall(NT.sigBind) sb = NT.sigOk() end
    if sb ~= nil and (sb ~= T.sb or GetTime() > (T.sbAt or 0)) then T.sb = sb T.sbAt = GetTime() + 60 pushS("SB", sb and 1 or 0) end
  end
  if on then
    local kb = NT.kbFocus() ~= nil
    if kb ~= T.lastKb then T.lastKb = kb pushS("K", kb and 1 or 0) end
    local vis = (p:IsVisible() or (NT.chatDual and NT.chatDual())) and true or false
    if vis ~= lastVis then lastVis = vis pushS("V", vis and 1 or 0) end
  end
end

local function info()
  local name, realm
  if UnitFullName then name, realm = UnitFullName("player") end
  if not name then name = UnitName("player") end
  if not realm or realm == "" then realm = GetRealmName and GetRealmName() or "" end
  local _, cls = UnitClass("player")
  local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
  if db().on then push("P", name or "", realm or "", c and hexOf(c.r, c.g, c.b) or "", db().test and 1 or 0, GetLocale and GetLocale() or "", NT.chatFontSize and NT.chatFontSize() or "")
  else
    local eb = chatEB()
    local ty = (NT.focus(eb) or NT.kbFocus() ~= nil) and 1 or 0
    push("X", ty, (InCombatLockdown and InCombatLockdown()) and 1 or 0, (T.userOff or db().bgOff) and 1 or 0, db().bgOff and 1 or 0)
  end
end
local lastChan = ""
local function chans()
  local t, sv = {}, {}
  local L = NT.chanList()
  local step = (type(L[3]) == "boolean" or (L[3] == nil and #L >= 3)) and 3 or 2
  for i = 1, #L, step do
    local id, nm = L[i], L[i + 1]
    if type(id) == "number" and type(nm) == "string" and not (NT.isDataCh and NT.isDataCh(nm)) then t[#t + 1] = id .. "=" .. chanDisp(nm) end
  end
  if EnumerateServerChannels then for _, n in ipairs({ EnumerateServerChannels() }) do if type(n) == "string" then sv[#sv + 1] = n end end end
  local g = table.concat(t, ";") .. "\t" .. table.concat(sv, ";")
  if g ~= lastChan then lastChan = g push("N", table.concat(t, ";"), table.concat(sv, ";")) end
end
NT.chans = function() lastChan = "" pcall(chans) end
do local cf = CreateFrame("Frame") cf:RegisterEvent("CHANNEL_UI_UPDATE") cf:RegisterEvent("PLAYER_ENTERING_WORLD") for _, e in ipairs({ "CHAT_MSG_CHANNEL_NOTICE", "CHANNEL_COUNT_UPDATE" }) do pcall(cf.RegisterEvent, cf, e) end NT.onEvent(cf, function() C_Timer.After(1, function() pcall(chans) end) end) C_Timer.NewTicker(5, function() pcall(chans) end) end
local lastGeo = ""
local function geo()
  local p = chatPanel()
  if not p or not p:GetLeft() then return end
  local ph = NT.screenH()
  local s = p:GetEffectiveScale() * ph / 768
  local sh = (UIParent:GetTop() or 768) * UIParent:GetEffectiveScale() * ph / 768
  local L, Tp = p:GetLeft() * s, sh - p:GetTop() * s
  local lk = (NT.chatCfg and NT.chatCfg().locked) and "1" or "0"
  local g = string.format("%d\t%d\t%d\t%d\t%.4f\t%s\t%.0f", math.floor(L + 0.5), math.floor(Tp + 0.5), math.floor(p:GetWidth() * s + 0.5), math.floor(p:GetHeight() * s + 0.5), s, lk, NT.chatCfg and NT.chatCfg().gseq or 0)
  if g ~= lastGeo then lastGeo = g push("G", g) end
  local ug = NT.undockGeo and NT.undockGeo() or ""
  if ug ~= T.lastUG then T.lastUG = ug push("Z", ug) end
  local og = ""
  local cf
  local has = ChatFrame_ContainsMessageGroup or (ChatFrameUtil and ChatFrameUtil.ContainsMessageGroup)
  if has then
    for _, grp in ipairs({ "INSTANCE_CHAT", "PARTY", "RAID" }) do
      for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local f = _G["ChatFrame" .. i]
        if f and f:IsVisible() then
          local ok, yes = pcall(has, f, grp)
          if ok and yes then cf = f break end
        end
      end
      if cf then break end
    end
  end
  if not cf then
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
      local f = _G["ChatFrame" .. i]
      if f and f:IsVisible() then cf = f break end
    end
  end
  if NT.chatNative and NT.chatNative() and cf and cf:IsVisible() and cf:GetLeft() then
    local cs = cf:GetEffectiveScale() * ph / 768
    og = string.format("%d\t%d\t%d\t%d\t%d", math.floor(cf:GetLeft() * cs + 0.5), math.floor(sh - cf:GetTop() * cs + 0.5), math.floor(cf:GetWidth() * cs + 0.5), math.floor(cf:GetHeight() * cs + 0.5), MACX > 0 and ph or 0)
  end
  if og ~= T.lastOG then T.lastOG = og push("GO", og) end
  local mm = NT.modeNow and NT.modeNow() or ""
  if mm ~= T.lastMM then T.lastMM = mm push("MM", mm) end
end
function NT.geoNow() lastGeo = "" pcall(geo) end
function NT.pushUG()
  if not db().on then return end
  local ug = NT.undockGeo and NT.undockGeo() or ""
  if ug ~= T.lastUG then T.lastUG = ug push("Z", ug) end
end

local tick, infoAt = 0, 0
do local pe = CreateFrame("Frame") pe:RegisterEvent("PLAYER_ENTERING_WORLD") pcall(pe.RegisterEvent, pe, "LOADING_SCREEN_DISABLED")
  NT.onEvent(pe, function() infoAt = 0 tick = 2 C_Timer.After(1, function() infoAt = 0 tick = 2 end) end) end
NT.infoNow = function() infoAt = 0 end
NT.feedNow = function() T.lastFeed = nil end
local drv = CreateFrame("Frame")
local errAt = {}
local function guard(tag, fn, ...)
  local ok, er = pcall(fn, ...)
  if ok then return end
  local now = GetTime()
  if now - (errAt[tag] or -60) < 30 then return end
  errAt[tag] = now
  push("ER", tag, tostring(er):sub(1, 180))
end
local function lines(now)
  local pl = pendLines
  pendLines = {}
  for _, l in ipairs(pl) do
    guard("S", function()
      local id = playerLineID(l[1])
      if not (id and seenIDs[id]) then
        local c, ty = catFor(l[1], now)
        if T.s2 then push("S2", l[2], ty, l[1]) else push("S", l[2] .. c, l[1]) end
      end
    end)
  end
  for id, at in pairs(seenIDs) do if now - at > 5 then seenIDs[id] = nil end end
end
local function slow(now, el)
  tick = tick + el
  if tick > 1 then
    tick = 0
    if now - lastShow > 4 then lastVis = nil end
    geo()
    if now > infoAt then infoAt = now + 12 lastGeo = "" T.lastUG = nil T.lastOG = nil T.lastMM = nil lastEdit = nil lastVis = nil T.lastFeed = nil T.lastKb = nil info() if (T.chanN or 0) <= 0 then T.chanN = 5 lastChan = "" end T.chanN = T.chanN - 1 pcall(chans) end
    local fg = NT.feedGeo and NT.feedGeo()
    local fon = (NT.feedEnabled and NT.feedEnabled()) and "1" or "0"
    if fg and (fg .. fon) ~= T.lastFeed then
      T.lastFeed = fg .. fon
      local a, b, c, d, e, h, m, z, mv = strsplit("\t", fg)
      push("F", a, b, c, d, e, h, m, z or "13", mv or "0", fon)
    end
  end
end
NT.onUpdate(drv, function(_, el)
  local now = GetTime()
  if #pendLines > 0 then guard("L", lines, now) end
  guard("T", slow, now, el)
  guard("K", fake, now)
  if now > (T.replayAt or 0) then T.replayAt = now + 30 guard("R", replay, now) end
  if strip then pump(now) end
  guard("H", applyHide)
end)

local function look() if NT.btnLook then pcall(NT.btnLook) end end
local function setOn(on, quiet)
  local d = db()
  d.on = on and true or false
  if d.on then
    if NT.feedClear then pcall(NT.feedClear) end
    makeStrip() layout() hookCF()
    infoAt = 0 lastGeo = ""
    T.onAt = GetTime()
    if not quiet then if UIErrorsFrame then UIErrorsFrame:AddMessage("번역창을 대화창으로 써요 (번역 프로그램이 켜져 있어야 해요)", 1, 0.84, 0.42) end end
    C_Timer.After(1.5, function() if NT.tabsPush then pcall(NT.tabsPush) end end)
  else
    push("X", 0, (InCombatLockdown and InCombatLockdown()) and 1 or 0, (T.userOff or d.bgOff) and 1 or 0, d.bgOff and 1 or 0)
    d.test = false
    infoAt = 0
    if not quiet then if UIErrorsFrame then UIErrorsFrame:AddMessage("게임 대화창으로 돌아왔어요", 1, 0.84, 0.42) end end
  end
  T.lastFeed = nil
  if NT.feedRefresh then pcall(NT.feedRefresh) end
  look()
end
function NT.setTranslate(on)
  local d = db()
  d.autoOff = nil
  T.userOff = (not on) and true or nil
  d.userOff = nil
  if on and NT.trRead() then infoAt = 0 look() return end
  d.bgOff = nil d.lockOff = nil
  if on and T.modeCheck then C_Timer.After(0.5, T.modeCheck) end
  if (d.on and true or false) ~= (on and true or false) then setOn(on) else infoAt = 0 look() end
end
SLASH_NTTRANSLATE1 = "/nttr"
SLASH_NTTRANSLATE2 = "/번역"
SlashCmdList.NTTRANSLATE = function(arg)
  arg = (arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if NT.seen and arg ~= "안내" and arg ~= "guide" then NT.seen() end
  if arg:find("^켜기") then arg = "켜기" elseif arg:find("^끄기") then arg = "끄기" end
  if arg == "안내" or arg == "guide" then if NT.instShow then NT.instShow("install") end return end
  if arg == "테스트" or arg == "test" then
    local d = db()
    if not d.on then NT.setTranslate(true) end
    d.test = not d.test
    fakeAt = GetTime() + 2
    infoAt = 0
    NT.say(d.test and "테스트 모드 켜짐 - 가짜 외국인 대화가 15초마다 와요 · 답장은 내 캐릭에게 귓말로 가요" or "테스트 모드 꺼짐")
    return
  end
  if arg == "켜기" or arg == "on" then NT.setTranslate(true) return end
  if arg == "끄기" or arg == "off" then NT.setTranslate(false) return end
  NT.setTranslate(not NT.trUse())
end

local ld = CreateFrame("Frame")
ld:RegisterEvent("PLAYER_LOGIN")
ld:RegisterEvent("DISPLAY_SIZE_CHANGED")
ld:RegisterEvent("UI_SCALE_CHANGED")
NT.onEvent(ld, function(_, ev)
  myName = UnitName("player")
  if ev == "PLAYER_LOGIN" then
    makeStrip() layout() hookCF()
    do local d = db() d.test = false end
    infoAt = 0
  elseif strip then
    if ev == "DISPLAY_SIZE_CHANGED" then NT.physH = nil end
    layout()
    lastGeo = ""
    T.lastFeed = nil
  end
end)
function NT.setCell(v)
  v = tonumber(v)
  if not (v == 3 or v == 6 or v == 9) then return end
  local d = db()
  if (tonumber(d.cell) or 3) == v then return end
  d.cell = v ~= 3 and v or nil
  if strip then
    layout()
    lastGeo = ""
    T.lastFeed = nil
    pcall(geo)
  end
end
function NT.setScreenH(h)
  if NT.physH == h then return end
  NT.physH = h
  if strip then
    layout()
    lastGeo = ""
    T.lastFeed = nil
    pcall(geo)
  end
  if NT.feedNow then pcall(NT.feedNow) end
end

do
  local rf, sent, due, near = CreateFrame("Frame"), {}, false, {}
  local function mapOf(u)
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local ok, id = pcall(C_Map.GetBestMapForUnit, u)
    if ok and type(id) == "number" and not secret(id) then return id end
  end
  local function roster()
    due = false
    if not T.s2 or not (IsInGroup and IsInGroup()) then wipe(near) return end
    local inI, it = IsInInstance()
    local dun, zone, myMap = "", "", nil
    if inI and (it == "party" or it == "raid") then local ok, nm = pcall(GetInstanceInfo) if ok and type(nm) == "string" and not secret(nm) then dun = nm end
    elseif not inI then
      local ok, z = pcall(GetRealZoneText)
      if ok and type(z) == "string" and not secret(z) then zone = z end
      myMap = mapOf("player")
    end
    local pre = IsInRaid() and "raid" or "party"
    for i = 1, GetNumGroupMembers() do
      local u = pre .. i
      if UnitExists(u) and not UnitIsUnit(u, "player") and UnitIsPlayer(u) then
        local nm, rl = UnitName(u)
        local lv = UnitLevel(u)
        if type(nm) == "string" and not secret(nm) and nm ~= "" and nm ~= UNKNOWNOBJECT then
          if type(rl) == "string" and rl ~= "" and not secret(rl) then nm = nm .. "-" .. rl end
          if secret(lv) or type(lv) ~= "number" then lv = 0 end
          local inst = dun
          if inst == "" then
            local z = (zone ~= "" and myMap and mapOf(u) == myMap) and zone or nil
            local w = near[nm]
            if z and not (w and w.z == z) then near[nm] = { z = z, t = GetTime() } elseif not z then near[nm] = nil end
            if z and GetTime() - near[nm].t >= 300 then inst = z end
          end
          local k = nm .. "|" .. lv .. "|" .. inst
          if sent[nm] ~= k then sent[nm] = k push("PM", nm, lv, classHex(UnitGUID(u)), inst) end
        end
      end
    end
  end
  NT.palRoster = function() wipe(sent) pcall(roster) end
  C_Timer.NewTicker(60, function() if T.s2 and IsInGroup and IsInGroup() then pcall(roster) end end)
  for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "UNIT_LEVEL" }) do pcall(rf.RegisterEvent, rf, e) end
  pcall(rf.RegisterEvent, rf, "CHAT_MSG_WHISPER")
  NT.onEvent(rf, function(_, ev, _, sender, _, _, _, _, _, _, _, _, _, guid)
    if ev == "CHAT_MSG_WHISPER" then
      if not T.s2 or type(guid) ~= "string" or secret(guid) or not (C_FriendList and C_FriendList.IsFriend) then return end
      local ok, fr = pcall(C_FriendList.IsFriend, guid)
      if ok and fr == true and type(sender) == "string" and not secret(sender) then
        local lv = 0
        if C_FriendList.GetFriendInfo then local okf, fi = pcall(C_FriendList.GetFriendInfo, (sender:match("^[^-]+"))) if okf and type(fi) == "table" and type(fi.level) == "number" and not secret(fi.level) then lv = fi.level end end
        push("PF", sender, lv)
      end
      return
    end
    if not due then due = true C_Timer.After(2, function() pcall(roster) end) end
  end)
end

do
  local jf = CreateFrame("Frame")
  jf:RegisterEvent("GROUP_JOINED") jf:RegisterEvent("GROUP_LEFT") jf:RegisterEvent("PLAYER_ENTERING_WORLD")
  NT.onEvent(jf, function(_, ev)
    C_Timer.After(0.5, function()
      if not (IsInGroup and IsInGroup()) then
        push("J", "SOLO")
        local eb = ChatFrame1EditBox
        local ct = eb and eb:GetAttribute("chatType")
        if ct and ct:find("^PARTY") or ct and ct:find("^RAID") or ct and ct:find("^INSTANCE") then
          if not InCombatLockdown() then pcall(eb.SetAttribute, eb, "chatType", "SAY") pcall(eb.SetAttribute, eb, "stickyType", "SAY") end
        end
        return
      end
      if ev ~= "GROUP_JOINED" then return end
      local t = (IsInGroup(LE_PARTY_CATEGORY_INSTANCE or 2) and "INSTANCE_CHAT") or (IsInRaid and IsInRaid() and "RAID") or "PARTY"
      push("J", t)
      local eb = ChatFrame1EditBox
      if eb and not InCombatLockdown() then pcall(eb.SetAttribute, eb, "chatType", t) pcall(eb.SetAttribute, eb, "stickyType", t) end
    end)
  end)
end

do
  local alive, waited, contact
  function NT.alive() return alive and true or false end
  local hf = CreateFrame("Frame")
  hf:RegisterEvent("PLAYER_ENTERING_WORLD")
  NT.onEvent(hf, function(_, _, isLogin, isReload) if isLogin or isReload then local d0 = db() if d0.seenT and time() - d0.seenT < 900 then alive = true end C_Timer.After(4, function() local uh, th = "", "" if NT.chatHello then local ok, a, b = pcall(NT.chatHello) if ok then uh, th = a, b end end push("A", 1, "m", uh, th, alive and 1 or 0, T.s2 and 1 or 0) if NT.keyBinds then local okk, kb = pcall(NT.keyBinds) if okk and kb then push("KB", kb) end end end) end end)
  function NT.seen()
    local was = alive
    alive = true
    contact = true
    db().seenT = time()
    if not was and waited then
      waited = nil
      if RaidNotice_AddMessage and RaidWarningFrame then pcall(RaidNotice_AddMessage, RaidWarningFrame, "번역기 연결됨 · 번역을 시작합니다", { r = 0.55, g = 0.9, b = 0.55 }, 3) end
    end
    if NT.instSeen then NT.instSeen() end
    if not was then look() end
    if not was and NT.chatSettingsRefresh then C_Timer.After(0, NT.chatSettingsRefresh) end
    local d = db()
    if d.autoOff then
      d.autoOff = nil
      if not T.userOff and not d.on then setOn(true) end
    end
  end
  local of = CreateFrame("Frame")
  of:RegisterEvent("PLAYER_LOGOUT")
  NT.onEvent(of, function() if alive and db().on then db().seenT = time() end end)
  local first, last, acts = nil, 0, 0
  local af = CreateFrame("Frame")
  for _, e in ipairs({ "GLOBAL_MOUSE_DOWN", "PLAYER_STARTED_MOVING", "PLAYER_STARTED_TURNING", "PLAYER_TARGET_CHANGED" }) do pcall(af.RegisterEvent, af, e) end
  NT.onEvent(af, function()
    if contact then return end
    local now = GetTime()
    first = first or now
    if now - last >= 1 then last = now acts = acts + 1 end
  end)
  local since = 0
  local function played() return (first and acts >= 8 and last - first >= 45) or GetTime() - since > 1800 end
  local pf = CreateFrame("Frame")
  pf:RegisterEvent("PLAYER_ENTERING_WORLD")
  NT.onEvent(pf, function(_, _, isLogin, isReload)
    if not (isLogin or isReload) then return end
    contact = nil
    first, last, acts = nil, 0, 0
    since = GetTime()
    local d1 = db()
    local recent = d1.seenT and time() - d1.seenT < 900
    local tries = 0
    local function ask()
      if contact or tries >= 12 then return end
      tries = tries + 1
      if tries % 4 == 0 and NT.side then NT.side() end
      pushS("B", "hi")
      C_Timer.After(3, ask)
    end
    C_Timer.After(2, ask)
    local function late()
      if contact then return end
      if recent and db().on and not played() then C_Timer.After(5, late) return end
      alive = false
      local d = db()
      if d.on then setOn(false) d.autoOff = true else look() end
      local n = 0
      local function again()
        if contact or not db().autoOff then return end
        n = n + 1
        if n % 3 == 0 and NT.side then NT.side() end
        pushS("B", "hi")
        C_Timer.After(5, again)
      end
      again()
      if not d.seenT or isReload then return end
      waited = true
      NT.say("번역기가 꺼져 있다면 바탕화면 '낭만타우렌 와우 포에버 번역기'를 켜 주세요")
      if RaidNotice_AddMessage and RaidWarningFrame then
        pcall(RaidNotice_AddMessage, RaidWarningFrame, "번역기 연결을 기다리는 중이에요", { r = 1, g = 0.82, b = 0.4 })
      end
    end
    C_Timer.After(recent and (isReload and 60 or 180) or isReload and 15 or 45, late)
  end)
end

do
  local last
  local function qnow()
    local t = ""
    local ok, n = pcall(GetNumQuestWatches)
    if ok and n and n > 0 and GetQuestIndexForWatch then
      local ok2, idx = pcall(GetQuestIndexForWatch, 1)
      if ok2 and idx then local ok3, ti = pcall(GetQuestLogTitle, idx) if ok3 and type(ti) == "string" and not NT.secret(ti) then t = ti end end
    end
    local z = GetRealZoneText and GetRealZoneText() or ""
    if type(z) ~= "string" or NT.secret(z) then z = "" end
    if t == "" and GetNumQuestLogEntries then
      local okn, num = pcall(GetNumQuestLogEntries)
      local head, first = nil, nil
      for i = 1, (okn and num or 0) do
        local okt, ti, _, _, isHeader = pcall(GetQuestLogTitle, i)
        if okt and type(ti) == "string" and not NT.secret(ti) then
          if isHeader then head = ti
          else
            first = first or ti
            if head == z then t = ti break end
          end
        end
      end
      if t == "" and first then t = first end
    end
    local s = t .. "\t" .. z
    if s == last then return end
    last = s
    push("Q", t, z)
  end
  local lastL
  local function qlist()
    local Q = C_QuestLog
    local mod = Q and Q.GetInfo and Q.GetNumQuestLogEntries
    if not mod and not (GetNumQuestLogEntries and GetQuestLogTitle) then return end
    local num = mod and Q.GetNumQuestLogEntries() or GetNumQuestLogEntries()
    if type(num) ~= "number" or NT.secret(num) then return end
    local have = {}
    local function add(id, done)
      if type(id) ~= "number" or NT.secret(id) or id <= 0 or have[id] ~= nil then return end
      if done == nil and Q and Q.IsComplete then local ok, d = pcall(Q.IsComplete, id) if ok then done = d end end
      if NT.secret(done) then done = nil end
      have[id] = not (done == true or done == 1)
    end
    for i = 1, num do
      if mod then
        local t = Q.GetInfo(i)
        if t and not t.isHeader then add(t.questID) end
      else
        local _, _, _, head, _, done, _, id = GetQuestLogTitle(i)
        if not head then add(id, done or false) end
      end
    end
    NangmanTranslatorCharDB = NangmanTranslatorCharDB or {}
    local on = Q and Q.IsOnQuest
    for id in pairs(type(NangmanTranslatorCharDB.quests) == "table" and NangmanTranslatorCharDB.quests or {}) do
      if have[id] == nil and on then local ok, y = pcall(on, id) if ok and not NT.secret(y) and y then add(id) end end
    end
    NangmanTranslatorCharDB.quests = have
    local o = {}
    for id, y in pairs(have) do if y then o[#o + 1] = id end end
    table.sort(o)
    local s = table.concat(o, ",")
    if s == lastL then return end
    lastL = s
    push("QL", s)
  end
  function NT.qReset() last, lastL = nil, nil pcall(qnow) pcall(qlist) end
  local qf, pend = CreateFrame("Frame"), nil
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "QUEST_WATCH_LIST_CHANGED", "QUEST_WATCH_UPDATE", "QUEST_LOG_UPDATE", "ZONE_CHANGED_NEW_AREA" }) do pcall(qf.RegisterEvent, qf, e) end
  NT.onEvent(qf, function()
    if pend then return end
    pend = true
    C_Timer.After(1, function() pend = nil pcall(qnow) pcall(qlist) end)
  end)
end

do
  local wf = CreateFrame("Frame")
  wf:RegisterEvent("PLAYER_ENTERING_WORLD")
  NT.onEvent(wf, function(_, _, isLogin, isReload)
    if isLogin and not isReload then push("W", UnitName("player") or "") end
  end)
end

function NT.reply(name)
  if type(name) ~= "string" or name == "" or secret(name) then return end
  if db().on then push("R", name)
  else local fn = ChatFrame_SendTell or (ChatFrameUtil and ChatFrameUtil.SendTell) if fn then pcall(fn, name) end end
end

SLASH_NTBNTELL1 = "/ntbn"
SlashCmdList.NTBNTELL = function(arg)
  local id, msg = (arg or ""):match("^%s*(%d+)%s+(.+)$")
  id = tonumber(id)
  if id and msg and BNSendWhisper then pcall(BNSendWhisper, id, msg) end
end
do
  local wait = {}
  local function itemId(link) return tonumber(link:match("^item:(%d+)")) end
  local function getInfo(x) local gi = (C_Item and C_Item.GetItemInfo) or GetItemInfo if not gi then return end local ok, name, full = pcall(gi, x) if ok then return name, full end end
  local function refShown() return ItemRefTooltip and ItemRefTooltip:IsShown() end
  local function forceShow(link)
    if not ItemRefTooltip then return end
    if not refShown() then pcall(ShowUIPanel, ItemRefTooltip) end
    if not refShown() then pcall(ItemRefTooltip.SetOwner, ItemRefTooltip, UIParent, "ANCHOR_PRESERVE") pcall(ItemRefTooltip.Show, ItemRefTooltip) end
    pcall(ItemRefTooltip.SetHyperlink, ItemRefTooltip, link)
  end
  local ev = CreateFrame("Frame")
  pcall(ev.RegisterEvent, ev, "GET_ITEM_INFO_RECEIVED")
  ev:SetScript("OnEvent", function(_, _, id, ok)
    local w = id and wait[id]
    if not w then return end
    wait[id] = nil
    if ok == false or GetTime() - w.t > 4 then return end
    if refShown() then pcall(ItemRefTooltip.SetHyperlink, ItemRefTooltip, w.link) end
  end)
  function NT.openLink(link, text, button, cf)
    button = button or "LeftButton"
    cf = cf or DEFAULT_CHAT_FRAME
    if secret(link) or type(link) ~= "string" then if SetItemRef then pcall(SetItemRef, link, text, button, cf) end return end
    if link == "" then return end
    local id = itemId(link)
    if id and not getInfo(id) then
      wipe(wait) wait[id] = { link = link, t = GetTime() }
      if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    end
    if type(text) ~= "string" or secret(text) or text == "" then
      text = "[" .. link .. "]"
      if id then local _, full = getInfo(link) if type(full) == "string" then text = full end end
    end
    local before = refShown()
    if SetItemRef then pcall(SetItemRef, link, text, button, cf) end
    if id and not before and not refShown() and not IsModifiedClick() then forceShow(link) end
  end
end

SLASH_NTKAKAO1 = "/ㅋ"
SLASH_NTKAKAO2 = "/z"
SLASH_NTKAKAO3 = "/kt"
SLASH_NTKAKAO4 = "/카톡"
local ktN = 0
SlashCmdList.NTKAKAO = function(arg)
  arg = (arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if arg == "" or secret(arg) or not (NT.alive and NT.alive()) then return end
  ktN = ktN + 1
  local id = tostring(math.floor(GetTime() * 1000)) .. ".k" .. ktN
  push("KT", id, "LINK", "", arg)
  C_Timer.After(0.5, function() push("KT", id, "LINK", "", arg) end)
end

SLASH_NTLINK1 = "/ntlink"
SlashCmdList.NTLINK = function(arg)
  arg = (arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local mode, rest = arg:match("^(d)%s+(.+)$")
  if mode then arg = rest end
  if not arg:match("^%a+:[^%s|%[%]]+$") then return end
  if mode == "d" then
    if not arg:match("^item:") then return end
    local gi = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local full
    if gi then local ok, _, f = pcall(gi, arg) if ok and type(f) == "string" then full = f end end
    full = full or ("|cffffffff|H" .. arg .. "|h[" .. arg .. "]|h|r")
    local f = DressUpItemLink or DressUpLink
    if f then pcall(f, full) end
    return
  end
  NT.openLink(arg, nil, "LeftButton")
end

do
  local links, nid, busy = {}, 0, false
  local typingAt, swallowAt = nil, 0
  function NT.trTypingAt() return typingAt end
  local lastLink, lastAt = nil, 0
  local pendLink, pendAt = nil, 0
  local function trTyping() return typingAt and GetTime() - typingAt < 180 end
  local function gameTyping()
    local f = ChatEdit_GetActiveWindow or (ChatFrameUtil and ChatFrameUtil.GetActiveWindow)
    if not f then return false end
    local ok, eb = pcall(f)
    return ok and eb and eb.IsVisible and eb:IsVisible() and true or false
  end
  local function hideSplit() if StackSplitFrame and StackSplitFrame:IsShown() then StackSplitFrame:Hide() end end
  local function send(text)
    if NangmanTranslator_LinkEN then text = NangmanTranslator_LinkEN(text, true) end
    nid = nid % 99 + 1
    links[nid] = text
    push("H", nid, text)
    swallowAt = GetTime()
    hideSplit()
    return nid
  end
  T.linkSend = send
  local function onLink(text)
    if type(text) ~= "string" or secret(text) or not text:find("|H", 1, true) then return end
    if gameTyping() then if NT.lkLog then NT.lkLog("onLink: 게임 입력창 열림 → 통과") end return end
    local now = GetTime()
    if text == lastLink and now - lastAt < 0.1 then return end
    lastLink, lastAt = text, now
    if trTyping() then
      local q = tonumber(text:match("|Hquest:(%d+):"))
      if q then T.qLink, T.qAt = q, now end
      send(text)
      if NT.lkLog then NT.lkLog("onLink: 번역창으로 보냄") end
    else pendLink, pendAt = text, now if NT.lkLog then NT.lkLog("onLink: 입력창 없음 → 대기") end end
  end
  do
    local busy = false
    local function undo(fn, qid)
      if busy or not T.qLink or qid ~= T.qLink or GetTime() - (T.qAt or 0) > 0.2 then return end
      busy = true pcall(fn, qid) busy = false
    end
    local Q = C_QuestLog
    if Q then
      if Q.RemoveQuestWatch and Q.AddQuestWatch then
        hooksecurefunc(Q, "RemoveQuestWatch", function(qid) undo(Q.AddQuestWatch, qid) end)
        hooksecurefunc(Q, "AddQuestWatch", function(qid) undo(Q.RemoveQuestWatch, qid) end)
      end
      if Q.RemoveWorldQuestWatch and Q.AddWorldQuestWatch then
        hooksecurefunc(Q, "RemoveWorldQuestWatch", function(qid) undo(Q.AddWorldQuestWatch, qid) end)
      end
    end
  end
  local function questLink(qid, title, level, idx)
    qid = tonumber(qid)
    if not qid then return nil end
    if GetQuestLink then
      for _, a in ipairs({ qid, idx }) do
        if a then
          local ok, l = pcall(GetQuestLink, a)
          if ok and type(l) == "string" and l:find("|Hquest:" .. qid .. ":", 1, true) then return l end
        end
      end
    end
    if (not title or not level) and idx and GetQuestLogTitle then
      local ok, tt, lv = pcall(GetQuestLogTitle, idx)
      if ok then title = title or tt level = level or lv end
    end
    if not title or title == "" then return nil end
    return string.format("|cffffff00|Hquest:%d:%d|h[%s]|h|r", qid, tonumber(level) or 0, title)
  end
  if not ForeverKit_LinkQuest or ForeverKit_LinkQuestBasic then
    ForeverKit_LinkQuestBasic = nil
    function ForeverKit_LinkQuest(qid, title, level, idx)
      if NT.inert then return false end
      local l = questLink(qid, title, level, idx)
      if not l then return false end
      local g, t = gameTyping(), trTyping()
      if not (g or t) then
        local open = ChatFrame_OpenChat or (ChatFrameUtil and ChatFrameUtil.OpenChat)
        if not open or not pcall(open, "") or not gameTyping() then return false end
        g = true
      end
      if g then
        local ins = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
        if not ins then return false end
        local ok = pcall(ins, l)
        return ok
      end
      T.qLink, T.qAt = tonumber(qid), GetTime()
      send(l)
      return true
    end
  end
  local function plainQuest(text)
    if type(text) ~= "string" or text:find("|H", 1, true) then return text end
    local lv, nm, id = text:match("^%[%[(%d+)%] (.-) %((%d+)%)%]$")
    if not id then nm, id = text:match("^%[(.-) %((%d+)%)%]$") end
    if not id then return text end
    return questLink(id, nm, lv) or text
  end
  local function questieLink()
    local L = QuestieLoader
    if type(L) ~= "table" or type(L.ImportModule) ~= "function" then return end
    local ok, ts = pcall(L.ImportModule, L, "TrackerShortcuts")
    if not ok or type(ts) ~= "table" or type(ts.IsLinkClick) ~= "function" or ts.__ntLink then return end
    local base = ts.IsLinkClick
    ts.__ntLink = true
    ts.IsLinkClick = function(button, ...)
      if base(button, ...) then return true end
      return button == "LeftButton" and IsShiftKeyDown() and not IsControlKeyDown() and not IsAltKeyDown() and not gameTyping() and trTyping() and true or false
    end
  end
  do
    local function qlIdx(self)
      local off = (FauxScrollFrame_GetOffset and QuestLogListScrollFrame) and FauxScrollFrame_GetOffset(QuestLogListScrollFrame) or 0
      return (self.GetID and self:GetID() or 0) + off
    end
    local function pre(self, button)
      self.__ntW = nil
      if button ~= "LeftButton" or not IsShiftKeyDown() or gameTyping() or not trTyping() or not GetQuestLogTitle then return end
      local idx = qlIdx(self)
      local ok, title, level, _, isHeader, _, _, _, qid = pcall(GetQuestLogTitle, idx)
      if not ok or isHeader or not title or not qid then return end
      self.__ntW = { idx = idx, w = (IsQuestWatched and IsQuestWatched(idx)) and true or false }
      local l = questLink(qid, title, level, idx)
      if l then send(l) end
    end
    local function post(self)
      local w = self.__ntW self.__ntW = nil
      if not w or not IsQuestWatched then return end
      local now = IsQuestWatched(w.idx) and true or false
      if now ~= w.w then
        if w.w then pcall(AddQuestWatch, w.idx) else pcall(RemoveQuestWatch, w.idx) end
        if QuestWatch_Update then pcall(QuestWatch_Update) end
        if QuestLog_Update then pcall(QuestLog_Update) end
      end
    end
    local function hookQL()
      for i = 1, (QUESTS_DISPLAYED or 27) do
        local b = _G["QuestLogTitle" .. i]
        if b and b.HookScript and not b.__ntLink then b.__ntLink = true b:HookScript("PreClick", NT.safe(pre)) b:HookScript("PostClick", NT.safe(post)) end
      end
    end
    local qe = CreateFrame("Frame")
    qe:RegisterEvent("PLAYER_LOGIN")
    NT.onEvent(qe, function() pcall(hookQL) pcall(questieLink) end)
    if QuestLogFrame and QuestLogFrame.HookScript then QuestLogFrame:HookScript("OnShow", function() pcall(hookQL) end) end
  end
  if HandleModifiedItemClick then NT.hsf("HandleModifiedItemClick", function(link) if not IsModifiedClick or IsModifiedClick("CHATLINK") then onLink(link) end end) end
  if ChatEdit_InsertLink then NT.hsf("ChatEdit_InsertLink", function(text) onLink(plainQuest(text)) end) end
  if ChatFrameUtil and ChatFrameUtil.InsertLink then NT.hsf(ChatFrameUtil, "InsertLink", onLink) end
  if StackSplitFrame then StackSplitFrame:HookScript("OnShow", function(self) if GetTime() - swallowAt < 0.3 then self:Hide() end end) end
  local on = CreateFrame("Button", "NangmanTrTypingOn")
  on:SetScript("OnClick", function()
    typingAt = GetTime()
    if pendLink and GetTime() - pendAt < 0.6 then local t = pendLink pendLink = nil send(t) end
  end)
  local off = CreateFrame("Button", "NangmanTrTypingOff")
  off:SetScript("OnClick", function() typingAt = nil pendLink = nil end)
  local pasted, pastedEb, pastedAt = nil, nil, 0
  NT.ours = NT.ours or {}
  NT.st = NT.st or {}
  local function track(eb, user)
    local s = NT.st[eb] if not s then s = {} NT.st[eb] = s end
    local x = eb:GetText()
    if type(x) ~= "string" or secret(x) then s.text = nil s.pre = nil return end
    if not user then local now = GetTime() if s.nuAt ~= now then s.pre = s.text s.nuAt = now end end
    s.text = x
  end
  local mUntil, mBare = 0
  local locked = NT.locked
  local function auto(t)
    local cmd = t:match("^/ntchat (.+ #%d%d%d%d%d%d%d%d%d%d%d%d%d)$") or t:match("^/ntchat (hi s%d+ p%d+)$")
    if cmd and not (" " .. cmd):find(" tell ", 1, true) then return SlashCmdList.NTCHATSET, cmd, (" " .. cmd):find(" [hu]i ") end
    cmd = t:match("^/nttr (켜기)$") or t:match("^/nttr (끄기)$")
    if cmd then return SlashCmdList.NTTRANSLATE, cmd, true end
  end
  local lastT = {}
  local function swap(eb, user)
    pcall(track, eb, user)
    if busy then return end
    local t = eb:GetText()
    if type(t) ~= "string" or secret(t) then lastT[eb] = nil return end
    local fresh = (lastT[eb] or "") == ""
    lastT[eb] = t
    if fresh and t:sub(1, 3) == "/nt" and not locked() then
      local f, cmd, slow = auto(t)
      if f then
        busy = true pcall(eb.SetText, eb, "") busy = false
        lastT[eb] = nil
        if slow then C_Timer.After(0.4, function() NT.safe(f)(cmd) end) else NT.safe(f)(cmd) end
        return
      end
    end
    if t == "" then pasted = nil NT.ours[eb] = nil local s = NT.st[eb] if s then s.soft = nil end end
    if NangmanTranslator_LinkEN and not t:find("{fk", 1, true) and not locked() then
      local c = NangmanTranslator_LinkEN(t)
      if c ~= t then busy = true pcall(eb.SetText, eb, c) busy = false t = c end
    end
    if pasted and pastedEb == eb and GetTime() - pastedAt < 3 and not t:find("{fks}", 1, true) then
      if #t > #pasted and t:sub(1, #pasted) == pasted and not locked() then
        busy = true pcall(eb.SetText, eb, pasted) busy = false
      else
        pasted = t
      end
      return
    end
    if not t:find("{fks}", 1, true) then
      local fi = t:find("/ntchat ", 2, true)
      if fi then busy = true pcall(eb.SetText, eb, t:sub(fi)) busy = false return end
      local pre, cmd = t:match("^([%w ]+)(/nt%a+.*)$")
      if pre and cmd then busy = true pcall(eb.SetText, eb, cmd) busy = false return end
    end
    local nt = t
    local mark = nt:find("{fks}", 1, true)
    if mark then NT.ours[eb] = GetTime() pushS("B", "px") end
    if not mark and t ~= "" and mUntil > GetTime() and not t:find("^/[nf][tk]%a") then
      local s = NT.st[eb]
      NT.ours[eb] = GetTime()
      if s and not s.soft then s.soft = true pushS("B", "px") end
    end
    if mark then nt = nt:match("{fks}(.*)$") or "" end
    if not nt:find("{fkl", 1, true) and nt == t then return end
    nt = nt:gsub("{fkl(%d+)}", function(i) return links[tonumber(i)] or "" end)
    if NangmanTranslator_LinkEN then nt = NangmanTranslator_LinkEN(nt, true) end
    if nt ~= t then busy = true pcall(eb.SetText, eb, nt) busy = false end
    if mark then
      local now = eb:GetText()
      pasted, pastedEb, pastedAt = (type(now) == "string" and not secret(now)) and now or nt, eb, GetTime()
    end
  end
  local bootSince
  local function bootNote(on) if NT.chatBootNote then pcall(NT.chatBootNote, on) end end
  function NT.machBusy() return mUntil > GetTime() end
  local function ebList() local t = {} for i = 1, (NUM_CHAT_WINDOWS or 10) do local e = _G["ChatFrame" .. i .. "EditBox"] if e then t[#t + 1] = e end end return t end
  local mf = CreateFrame("Frame") mf:Hide()
  mf:SetScript("OnUpdate", function(self)
    if mUntil <= GetTime() then self:Hide() return end
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
      local e = _G["ChatFrame" .. i .. "EditBox"]
      if e and e.__ntMt and e:GetAlpha() > 0 then e:SetAlpha(0) end
    end
  end)
  local function wipe(e)
    if not (e:IsShown() and not NT.focus(e)) then return end
    local t = e:GetText()
    if type(t) ~= "string" or secret(t) or t == "" then return end
    push("MO", "남은 글 지움", t:match("^/%S+") or "")
    e:SetText("")
    local off = ChatEdit_DeactivateChat or (ChatFrameUtil and ChatFrameUtil.DeactivateChat)
    if off then pcall(off, e) else e:Hide() end
  end
  local function machShow() if mUntil > 0 then for _, e in ipairs(ebList()) do if e.__ntMt then pcall(wipe, e) end end end mUntil = 0 mf:Hide() for _, e in ipairs(ebList()) do if e.__ntMt then pcall(e.SetAlpha, e, e.__ntMt) e.__ntMt = nil end end end
  NT.machEnd = machShow
  local mOn = CreateFrame("Button", "NangmanTrMachOn")
  mOn:SetScript("OnClick", function()
    mUntil = GetTime() + 6
    mBare = GetTime()
    mf:Show()
    if NT.seen then pcall(NT.seen) end
    pcall(function()
      local kf = NT.kbFocus()
      if not kf then return end
      for _, e in ipairs(ebList()) do if e == kf then return end end
      if kf.IsForbidden and kf:IsForbidden() then return end
      push("MO", "딴 칸 풂", kf:GetName() or "?")
      kf:ClearFocus()
    end)
    bootSince = nil bootNote(false)
    for _, e in ipairs(ebList()) do if e.__ntMt == nil then e.__ntMt = e:GetAlpha() end pcall(e.SetAlpha, e, 0) end
    C_Timer.After(6.2, function() if mUntil > 0 and GetTime() >= mUntil then machShow() end end)
  end)
  local function machAct(eb)
    if not (eb and mUntil > GetTime()) then return end
    mBare = nil
    if eb.__ntMt == nil then eb.__ntMt = eb:GetAlpha() end
    pcall(eb.SetAlpha, eb, 0)
  end
  if ChatEdit_ActivateChat then NT.hsf("ChatEdit_ActivateChat", machAct) end
  if ChatFrameUtil and type(ChatFrameUtil.ActivateChat) == "function" then NT.hsf(ChatFrameUtil, "ActivateChat", machAct) end
  local function bootAct(eb)
    if eb ~= ChatFrame1EditBox or mUntil > GetTime() then return end
    if (NT.chatDual and NT.chatDual()) or (NT.chatNative and NT.chatNative()) or not db().on then return end
    if NT.trTypingAt and NT.trTypingAt() then return end
    if NT.alive and NT.alive() then return end
    if bootSince and GetTime() - bootSince > 30 then return end
    C_Timer.After(0.3, function()
      if mUntil > GetTime() or not NT.focus(eb) then return end
      local ok, t = pcall(eb.GetText, eb)
      if not ok or t ~= "" then return end
      bootSince = bootSince or GetTime()
      local off = ChatEdit_DeactivateChat or (ChatFrameUtil and ChatFrameUtil.DeactivateChat)
      if off then pcall(off, eb) else pcall(eb.ClearFocus, eb) end
      bootNote(true)
      C_Timer.After(3, function() bootNote(false) end)
    end)
  end
  if ChatEdit_ActivateChat then NT.hsf("ChatEdit_ActivateChat", bootAct) end
  if ChatFrameUtil and type(ChatFrameUtil.ActivateChat) == "function" then NT.hsf(ChatFrameUtil, "ActivateChat", bootAct) end
  local mOff = CreateFrame("Button", "NangmanTrMachOff")
  mOff:SetScript("OnClick", function()
    machShow()
    if mBare and GetTime() - mBare < 0.5 and NT.dotPoke then NT.dotPoke() end
    mBare = nil
  end)
  local function machBind()
    for _, k in ipairs({ "CTRL-F10", "CTRL-SHIFT-F10" }) do SetOverrideBindingClick(mOn, true, k, "NangmanTrMachOn") end
    for _, k in ipairs({ "CTRL-F9", "CTRL-SHIFT-F9" }) do SetOverrideBindingClick(mOff, true, k, "NangmanTrMachOff") end
  end
  local bound, hooked = false, false
  local w = CreateFrame("Frame")
  w:RegisterEvent("PLAYER_LOGIN") w:RegisterEvent("PLAYER_REGEN_ENABLED") w:RegisterEvent("UPDATE_BINDINGS")
  local function sigBind()
    if InCombatLockdown() or not SetOverrideBindingClick then return end
    for _, k in ipairs({ "CTRL-F11", "CTRL-SHIFT-F11" }) do SetOverrideBindingClick(on, true, k, "NangmanTrTypingOn") end
    for _, k in ipairs({ "CTRL-F12", "CTRL-SHIFT-F12" }) do SetOverrideBindingClick(off, true, k, "NangmanTrTypingOff") end
    machBind()
  end
  NT.sigBind = sigBind
  function NT.sigOk()
    if not bound or not GetBindingAction then return nil end
    for _, k in ipairs({ "CTRL-F9", "CTRL-F10", "CTRL-F11", "CTRL-F12" }) do
      local ok, a = pcall(GetBindingAction, k, true)
      if not ok or type(a) ~= "string" or not a:find("NangmanTr", 1, true) then return false end
    end
    return true
  end
  NT.onEvent(w, function(_, e)
    if e == "UPDATE_BINDINGS" then if bound then pcall(sigBind) end return end
    if not hooked then
      hooked = true
      for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local eb = _G["ChatFrame" .. i .. "EditBox"]
        if eb and eb.HookScript then eb:HookScript("OnTextChanged", NT.safe(swap)) end
      end
    end
    if not bound and not InCombatLockdown() and SetOverrideBindingClick then
      bound = true
      for _, k in ipairs({ "CTRL-F11", "CTRL-SHIFT-F11" }) do SetOverrideBindingClick(on, true, k, "NangmanTrTypingOn") end
      for _, k in ipairs({ "CTRL-F12", "CTRL-SHIFT-F12" }) do SetOverrideBindingClick(off, true, k, "NangmanTrTypingOff") end
      machBind()
      local nop = CreateFrame("Button", "NangmanTrCtrlV")
      nop:SetScript("OnClick", function()
        if db().on or InCombatLockdown() or not GetCVar then return end
        pcall(SetCVar, "nameplateShowAll", GetCVar("nameplateShowAll") == "1" and "0" or "1")
      end)
      SetOverrideBindingClick(nop, true, "CTRL-V", "NangmanTrCtrlV")
    end
  end)
end

do
  local qf = CreateFrame("Frame")
  qf:RegisterEvent("PLAYER_REGEN_DISABLED") qf:RegisterEvent("PLAYER_REGEN_ENABLED") qf:RegisterEvent("PLAYER_ENTERING_WORLD")
  NT.onEvent(qf, function(_, e)
    local on = (e == "PLAYER_REGEN_DISABLED") or (e == "PLAYER_ENTERING_WORLD" and InCombatLockdown and InCombatLockdown())
    push("Q", on and 1 or 0)
  end)
end

do
  local pf, last, acc = CreateFrame("Frame"), nil, 0
  NT.onUpdate(pf, function(_, el)
    acc = acc + el if acc < 0.1 then return end acc = 0
    local on = false
    for i = 1, 4 do local p = _G["StaticPopup" .. i] if p and p:IsShown() then on = true break end end
    if on ~= last then last = on push("U", on and 1 or 0) end
  end)
end

do
  local lastN, lastT = nil, 0
  local function onTell(name)
    if type(name) ~= "string" or name == "" or secret(name) then return end
    if not db().on or not NT.alive() then return end
    if NT.chatDual and NT.chatDual() then return end
    local now = GetTime()
    if name == lastN and now - lastT < 0.5 then return end
    lastN, lastT = name, now
    local f = ChatEdit_GetActiveWindow or (ChatFrameUtil and ChatFrameUtil.GetActiveWindow)
    local ok, eb = pcall(f or function() end)
    if ok and eb then
      local off = ChatEdit_DeactivateChat or (ChatFrameUtil and ChatFrameUtil.DeactivateChat)
      if off then pcall(off, eb) elseif eb.Hide then pcall(eb.ClearFocus, eb) pcall(eb.Hide, eb) end
    end
    push("R", name)
  end
  local function bnTag(id)
    if C_BattleNet and C_BattleNet.GetAccountInfoByID then
      local ok, info = pcall(C_BattleNet.GetAccountInfoByID, id)
      if ok and type(info) == "table" and type(info.battleTag) == "string" and not secret(info.battleTag) then return info.battleTag:match("^([^#]+)") end
    end
    if BNGetFriendInfoByID then
      local ok, _, _, tag = pcall(BNGetFriendInfoByID, id)
      if ok and type(tag) == "string" and not secret(tag) then return tag:match("^([^#]+)") end
    end
  end
  function NT.bnTell(name)
    if not BNet_GetBNetIDAccount then return false end
    local ok, id = pcall(BNet_GetBNetIDAccount, name)
    if not ok or type(id) ~= "number" or secret(id) then return false end
    local nm = bnTag(id)
    if not nm or nm == "" then return false end
    push("R", "bn:" .. id .. ":" .. nm)
    return true
  end
  local function onBNTell(name)
    if not db().on or not NT.alive() then return end
    if NT.chatDual and NT.chatDual() then return end
    local now = GetTime()
    if name == lastN and now - lastT < 0.5 then return end
    lastN, lastT = name, now
    local f = ChatEdit_GetActiveWindow or (ChatFrameUtil and ChatFrameUtil.GetActiveWindow)
    local ok, eb = pcall(f or function() end)
    if ok and eb then
      local off = ChatEdit_DeactivateChat or (ChatFrameUtil and ChatFrameUtil.DeactivateChat)
      if off then pcall(off, eb) elseif eb.Hide then pcall(eb.ClearFocus, eb) pcall(eb.Hide, eb) end
    end
    NT.bnTell(name)
  end
  local hb, hbu = false, false
  local hg, hu = false, false
  local function hook()
    if not hb and type(ChatFrame_SendBNetTell) == "function" then hb = true NT.hsf("ChatFrame_SendBNetTell", onBNTell) end
    if not hbu and ChatFrameUtil and type(ChatFrameUtil.SendBNetTell) == "function" then hbu = true NT.hsf(ChatFrameUtil, "SendBNetTell", onBNTell) end
    if not hg and type(ChatFrame_SendTell) == "function" then hg = true NT.hsf("ChatFrame_SendTell", onTell) end
    if not hu and ChatFrameUtil and type(ChatFrameUtil.SendTell) == "function" then hu = true NT.hsf(ChatFrameUtil, "SendTell", onTell) end
  end
  hook()
  local hf = CreateFrame("Frame")
  hf:RegisterEvent("ADDON_LOADED") hf:RegisterEvent("PLAYER_LOGIN")
  NT.onEvent(hf, function() hook() if hg and hu then hf:UnregisterAllEvents() end end)
end

do
  local lastAct, actBy = 0, nil
  local function relay(eb, untilAt, quiet)
    local now = GetTime()
    local t = eb:IsShown() and eb:GetText() or ""
    if t ~= "" and not secret(t) and not t:find("{fk", 1, true) then eb:SetText("") push("M", t) quiet = now end
    if eb:IsShown() and now < untilAt and now - quiet < 0.5 then C_Timer.After(0.05, function() pcall(relay, eb, untilAt, quiet) end) return end
    if eb:IsShown() then
      local off = ChatEdit_DeactivateChat or (ChatFrameUtil and ChatFrameUtil.DeactivateChat)
      if off then pcall(off, eb) else pcall(eb.ClearFocus, eb) end
    end
  end
  local SLASHOK = { SAY = true, YELL = true, PARTY = true, RAID = true, RAID_WARNING = true, INSTANCE_CHAT = true, GUILD = true, OFFICER = true, CHANNEL = true, WHISPER = true, BN_WHISPER = true }
  local check
  check = function(eb, n, slash)
    if NT.chatDual and NT.chatDual() then return end
    if not (db().on and NT.alive()) then return end
    if not NT.focus(eb) then eb = chatEB() end
    if not (eb and eb.IsShown and eb:IsShown() and NT.focus(eb)) then return end
    local t = eb:GetText() or ""
    if secret(t) or t:find("{fk", 1, true) then return end
    if t:sub(1, 1) == "/" then
      n = (n or 0) + 1
      if n < 40 then C_Timer.After(0.25, function() pcall(check, eb, n, true) end) end
      return
    end
    local o = NT.ours and NT.ours[eb]
    if (NT.machBusy and NT.machBusy()) or (o and GetTime() - o < 8) or (t == "" and not slash and (n or 0) < 4) then
      n = (n or 0) + 1
      if n < 30 then C_Timer.After(0.5, function() pcall(check, eb, n, slash) end) end
      return
    end
    if t == "" and not slash then
      push("MO", actBy and "번역기" or "게임", ("%.1f초"):format(GetTime() - lastAct))
      if actBy then
        local off = ChatEdit_DeactivateChat or (ChatFrameUtil and ChatFrameUtil.DeactivateChat)
        if off then pcall(off, eb) else pcall(eb.ClearFocus, eb) end
        return
      end
    end
    local ct = eb:GetAttribute("chatType")
    local tell = eb:GetAttribute("tellTarget")
    if slash and not (type(ct) == "string" and not secret(ct) and SLASHOK[ct]) then return end
    local links = {}
    local plain = t:gsub("(|c[^|]*|H.-|h.-|h|r)", function(l) links[#links + 1] = l return "" end)
    plain = plain:gsub("(|H.-|h.-|h)", function(l) links[#links + 1] = l return "" end)
    plain = plain:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    eb:SetText("")
    if ct == "BN_WHISPER" and tell and tell ~= "" and NT.bnTell and NT.bnTell(tell) then
    elseif (ct == "WHISPER" or ct == "BN_WHISPER") and type(tell) == "string" and not secret(tell) and tell ~= "" then push("R", tell)
    elseif slash and type(ct) == "string" and not secret(ct) then
      local cn = ct == "CHANNEL" and eb:GetAttribute("channelTarget") or ""
      push("CT", ct, (type(cn) == "string" or type(cn) == "number") and tostring(cn) or "")
    end
    push("M", plain)
    for _, l in ipairs(links) do if T.linkSend then pcall(T.linkSend, l) end end
    relay(eb, GetTime() + 2, GetTime())
  end
  local function grab(eb)
    if NT.chatDual and NT.chatDual() then return end
    if not (db().on and NT.alive()) then return end
    if NT.machBusy and NT.machBusy() then return end
    if not (NT.trTypingAt and NT.trTypingAt()) then return end
    if not NT.focus(eb) then eb = chatEB() end
    if not (eb and eb.IsShown and eb:IsShown() and NT.focus(eb)) then return end
    local t = eb:GetText() or ""
    if secret(t) or t:find("{fk", 1, true) or t:find("|H", 1, true) or t:find("^/[nf][tk]%a") then return end
    local o = NT.ours and NT.ours[eb]
    if o and GetTime() - o < 8 then return end
    eb:SetText("")
    local off = ChatEdit_DeactivateChat or (ChatFrameUtil and ChatFrameUtil.DeactivateChat)
    if off then pcall(off, eb) else pcall(eb.ClearFocus, eb) end
    push("M", t)
  end
  local function onAct(eb)
    local now = GetTime()
    if now - lastAct < 0.2 then return end
    lastAct = now
    actBy = NT.machBusy and NT.machBusy() or nil
    eb = eb or chatEB()
    C_Timer.After(0.05, function() pcall(grab, eb) end)
    C_Timer.After(1, function() pcall(check, eb) end)
  end
  if ChatEdit_ActivateChat then NT.hsf("ChatEdit_ActivateChat", onAct) end
  if ChatFrameUtil and type(ChatFrameUtil.ActivateChat) == "function" then NT.hsf(ChatFrameUtil, "ActivateChat", onAct) end
  local slashAt = {}
  local function onTxt(eb)
    if not NT.focus(eb) then slashAt[eb] = nil return end
    local t = eb:GetText() or ""
    if secret(t) then return end
    if t:sub(1, 1) == "/" then slashAt[eb] = GetTime() return end
    local at = slashAt[eb]
    slashAt[eb] = nil
    if at and GetTime() - at < 30 then C_Timer.After(0.05, function() pcall(check, eb, 0, true) end) end
  end
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local eb = _G["ChatFrame" .. i .. "EditBox"]
    if eb and eb.HookScript then pcall(eb.HookScript, eb, "OnTextChanged", onTxt) end
  end
end

do
  local bf = CreateFrame("Frame")
  bf:RegisterEvent("PLAYER_ENTERING_WORLD") bf:RegisterEvent("ZONE_CHANGED_NEW_AREA")
  local GRP = { CHAT_MSG_SAY = true, CHAT_MSG_YELL = true, CHAT_MSG_PARTY = true, CHAT_MSG_PARTY_LEADER = true, CHAT_MSG_RAID = true, CHAT_MSG_RAID_LEADER = true, CHAT_MSG_RAID_WARNING = true, CHAT_MSG_INSTANCE_CHAT = true, CHAT_MSG_INSTANCE_CHAT_LEADER = true }
  local lockAt, readAt, calmAt = 0, 0, nil
  local function enter()
    local d = db()
    if not d.on then return false end
    d.bgOff = true setOn(false, true)
    return true
  end
  local function leave()
    local d = db()
    d.bgOff = nil d.lockOff = nil calmAt = nil
    if not d.on and not T.userOff then setOn(true, true) end
  end
  local MODE = { party = "인던", raid = "레이드", pvp = "전장", arena = "투기장", scenario = "인던" }
  function NT.modeNow() local d = db() return (d.on or d.bgOff) and d.modeNm or "" end
  local function auto(typ)
    local d = db()
    local nm = MODE[typ]
    if not (NT.setDual and NT.chatDualOn) then return end
    if nm then
      local fresh = d.modeNm ~= nm
      d.modeNm = nm
      if not d.autoDual and NT.dualAuto() then NT.setDual(false) end
      if d.autoDual then
        if not NT.chatDualOn() then NT.setDual(true, true) end
      elseif not (NT.dotHope and NT.dotHope()) and not NT.chatDualOn() and (d.on or d.bgOff) then
        d.autoDual = true
        if NT.dotPin then NT.dotPin() end
        NT.setDual(true, true)
        if NT.dualPlace then pcall(NT.dualPlace, true) C_Timer.After(2, function() if db().autoDual then pcall(NT.dualPlace, true) end end) end
      end
      if fresh then
        if NT.alive and NT.alive() then push("MD", nm) else NT.say(((nm == "전장" or nm == "투기장") and nm or "인던") .. "모드 시작") end
      end
    elseif d.modeNm or d.autoDual or NT.dualAuto() then
      local was = d.modeNm
      d.modeNm = nil
      if NT.dualAuto() or (d.autoDual and not d.dualV) then NT.setDual(false) end
      d.autoDual = nil d.dualV = 1
      if was then NT.say(((was == "전장" or was == "투기장") and was or "인던") .. "모드 끝") end
    end
  end
  function NT.bgOffNow() return db().bgOff and true or false end
  function NT.bgTesting() return T.bgTest and true or false end
  function NT.bgTest(on)
    if on then
      if not db().on then return false end
      T.bgTest = true
      pcall(auto, "pvp")
      return enter()
    end
    T.bgTest = nil
    leave()
    pcall(auto, NT.instType() or "none")
    return true
  end
  local function check()
    if T.bgTest then return end
    local typ = NT.instType()
    if not typ then C_Timer.After(5, function() pcall(check) end) return end
    local d = db()
    if InCombatLockdown() then C_Timer.After(2, function() pcall(check) end) return end
    pcall(auto, typ)
    if (typ == "pvp" or typ == "arena") and not (NT.dotHope and NT.dotHope()) then
      d.lockOff = nil
      enter()
    elseif d.bgOff then
      if d.lockOff and typ ~= "none" then return end
      leave()
    end
    if typ == "none" then d.lockN = nil end
  end
  T.modeCheck = function() pcall(check) end
  T.dotTurn = function(on)
    local d = db()
    if T.bgTest then return end
    if on then
      if d.bgOff then leave() end
      if d.autoDual and (NT.instType() or "none") == "none" then pcall(auto, "none") end
    end
    pcall(check)
  end
  local function calm()
    local d = db()
    if not (d.bgOff and d.lockOff) or T.bgTest then return end
    if InCombatLockdown() or (NT.locked() and readAt <= lockAt) then calmAt = nil return end
    calmAt = calmAt or GetTime()
    local inside = NT.instType() ~= "none"
    if inside and (d.lockN or 0) >= 2 then return end
    if GetTime() - math.max(calmAt, lockAt) >= (inside and 45 or 10) then leave() end
  end
  T.onLock = function(ev)
    if not GRP[ev] and ev ~= "CHAT_MSG_GUILD" and ev ~= "CHAT_MSG_OFFICER" then return end
    lockAt = GetTime()
    local d = db()
    if d.bgOff or (NT.dotHope and NT.dotHope()) then return end
    if enter() then d.lockOff = true d.lockN = (d.lockN or 0) + 1 end
  end
  T.onRead = function(ev)
    if GRP[ev] then readAt = GetTime() end
  end
  NT.onEvent(bf, function() C_Timer.After(1, function() pcall(check) end) end)
  local dsN = 0
  C_Timer.NewTicker(2, function()
    pcall(calm)
    if not InCombatLockdown() then
      local typ = NT.instType()
      local ok, err = true, nil
      if typ then ok, err = pcall(auto, T.bgTest and "pvp" or typ) end
      if not ok and err ~= T.autoErr then T.autoErr = err push("ER", "auto " .. tostring(err)) end
    end
    if NT.chatDualOn and ((NT.alive and NT.alive()) or NT.trOn()) then
      dsN = dsN + 1
      local dv = NT.chatDualOn() and "1" or "0"
      if dv ~= T.dsSent or dsN % 8 == 0 then T.dsSent = dv NT.pushDual() end
      local ok, gp = pcall(function() return InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() == true end)
      local gv = (ok and gp) and "1" or "0"
      if gv ~= T.gpSent or dsN % 8 == 0 then T.gpSent = gv push("GP", gv) end
    end
  end)
end

do
  local IN = {}
  for _, c in ipairs({ "ntchat", "ntbn", "ntlink", "nttr" }) do IN[c] = true end
  local function inner(t)
    if type(t) ~= "string" then return false end
    local c = t:match("^%s*/(%S+)")
    if c and IN[c:lower()] then return true end
    local l = t:lower()
    for k in pairs(IN) do
      local at = l:find("/?" .. k .. "%s")
      if at then return true, at end
    end
    return false
  end
  local function run(t)
    local c, rest = t:match("^%s*/(%S+)%s*(.*)$")
    if not c then return end
    c = "/" .. c:lower()
    for k, h in pairs(SlashCmdList) do
      if _G["SLASH_" .. k .. "1"] == c then pcall(h, rest) return end
    end
  end
  local CAT = { SAY = "say", YELL = "say", PARTY = "party", PARTY_LEADER = "party", RAID = "raid", RAID_LEADER = "raid", RAID_WARNING = "raid", INSTANCE_CHAT = "inst", INSTANCE_CHAT_LEADER = "inst", GUILD = "guild", OFFICER = "guild", WHISPER = "whisper", BN_WHISPER = "whisper" }
  local function chCat(num)
    local name = ""
    if GetChannelName then local ok, _, nm = pcall(GetChannelName, num) if ok and type(nm) == "string" and not secret(nm) then name = nm end end
    local l = name:lower()
    if l:find("lookingforgroup", 1, true) or l:find("lfg", 1, true) or name:find("파티찾기", 1, true) or name:find("파티 찾기", 1, true) or name:find("구인", 1, true) then return "lfg", name end
    if l:find("trade", 1, true) or name:find("거래", 1, true) then return "trade", name end
    if l:find("general", 1, true) or l:find("localdefense", 1, true) or l:find("worlddefense", 1, true) or name:find("공개", 1, true) or name:find("일반", 1, true) or name:find("수비", 1, true) then return "general", name end
    return "otherch", name
  end
  local function wantTr(ct, target)
    local st = NT.db().trState
    if type(st) ~= "table" or type(st.tr) ~= "table" then return false end
    if ct == "CHANNEL" then
      local cat, name = chCat(tonumber(target) or target)
      if cat == "otherch" then
        local l = name:lower()
        if type(st.och) == "table" then
          for _, oc in ipairs(st.och) do if type(oc.n) == "string" and oc.n:lower() == l then return oc.on and true or false end end
          for _, oc in ipairs(st.och) do if type(oc.n) == "string" and oc.n ~= "" and l:find(oc.n:lower(), 1, true) then return oc.on and true or false end end
        end
        if name:find("한국", 1, true) or name:find("한인", 1, true) then return false end
        local pad = " " .. l .. " "
        for _, w in ipairs({ "krus", "korea", "korean", "kor", "kr" }) do if pad:find("[^%a]" .. w .. "[^%a]") then return false end end
      end
      return st.tr[cat] and true or false
    end
    local c = CAT[ct]
    return (c and st.tr[c]) and true or false
  end
  local koSeen = {}
  do
    local kf = CreateFrame("Frame")
    for _, e in ipairs({ "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_GUILD", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_CHANNEL" }) do pcall(kf.RegisterEvent, kf, e) end
    kf:SetScript("OnEvent", function(_, e, msg, who, ...)
      if type(msg) ~= "string" or secret(msg) then return end
      if not msg:find("[\234-\237][\128-\191][\128-\191]") then return end
      if e == "CHAT_MSG_BN_WHISPER" then
        local bid = select(11, ...)
        if type(bid) == "number" and not secret(bid) then koSeen["bn:" .. bid] = true end
        return
      end
      if type(who) ~= "string" or secret(who) then return end
      local l = who:lower()
      koSeen[l] = true
      koSeen[(l:gsub("%-.*$", ""))] = true
    end)
  end
  local function dualTo(ct, target)
    if not wantTr(ct, target) then return nil end
    if (ct == "WHISPER" or ct == "BN_WHISPER") and type(target) == "string" and not secret(target) then
      local l0 = target:lower()
      if koSeen[l0] or koSeen[(l0:gsub("%-.*$", ""))] then return nil end
      local kp = NT.koPeers
      if type(kp) == "table" then
        local l = target:lower()
        if kp[l] or kp[(l:gsub("%-.*$", ""))] then return nil end
        for k in pairs(kp) do if k:gsub("%-.*$", "") == l then return nil end end
      end
    end
    local tg = ""
    if (ct == "WHISPER" or ct == "CHANNEL") and not secret(target) and target ~= nil then tg = tostring(target) end
    if ct == "BN_WHISPER" then
      if secret(target) or target == nil or not BNet_GetBNetIDAccount then return nil end
      local okB, id = pcall(BNet_GetBNetIDAccount, target)
      if not okB or not id or secret(id) then return nil end
      if koSeen["bn:" .. tostring(id)] then return nil end
      tg = tostring(id)
    end
    return tg
  end
  local ksN = 0
  local function dualGrab(msg, ct, target)
    if not (NT.chatDual and NT.chatDual()) then return false end
    if not ((db().on or db().bgOff) and NT.alive()) then return false end
    if type(msg) ~= "string" or secret(msg) or msg == "" or type(ct) ~= "string" or secret(ct) then return false end
    if msg:find("{fk", 1, true) then return false end
    if NT.machBusy and NT.machBusy() then return false end
    local plain = msg:gsub("|c[^|]*|H.-|h.-|h|r", ""):gsub("|H.-|h.-|h", "")
    if not (plain:find("[\234-\237][\128-\191][\128-\191]") or plain:find("\227[\132-\134][\128-\191]")) then return false end
    local tg = dualTo(ct, target)
    if not tg then return false end
    local okS, sh = pcall(IsShiftKeyDown)
    if okS and not secret(sh) and sh then return false end
    local function tok(l) local id = T.linkSend and T.linkSend(l) return id and ("{L" .. id .. "}") or "" end
    local text = msg:gsub("(|c[^|]*|H.-|h.-|h|r)", tok):gsub("(|H.-|h.-|h)", tok)
    ksN = ksN + 1
    local id = tostring(math.floor(GetTime() * 1000)) .. "." .. ksN
    push("KT", id, ct, tg, text)
    C_Timer.After(0.5, function() push("KT", id, ct, tg, text) end)
    return true
  end
  local function closeAfter(eb)
    C_Timer.After(0, function()
      if not NT.focus(eb) or (eb:GetText() or "") ~= "" then return end
      local f = ChatEdit_DeactivateChat or (ChatFrameUtil and ChatFrameUtil.DeactivateChat)
      if f then pcall(f, eb) else pcall(eb.ClearFocus, eb) end
    end)
  end
  local function preSend(eb)
    if not eb or not eb.GetText then return end
    closeAfter(eb)
    local t = eb:GetText()
    if type(t) ~= "string" or t == "" or secret(t) then return end
    local hit, at = inner(t)
    if hit then
      eb:SetText("")
      if at then local cmd = t:sub(at) if cmd:sub(1, 1) ~= "/" then cmd = "/" .. cmd end run(cmd) else run(t) end
      return
    end
    local o = NT.ours and NT.ours[eb]
    if o and GetTime() - o < 8 then return end
    local s = NT.st and NT.st[eb]
    if s and s.nuAt == GetTime() and type(s.pre) == "string" and s.pre ~= "" and s.pre ~= t and not s.pre:find("{fk", 1, true) then
      local best
      for _, c in ipairs({ s.pre, s.pre:match("^/%S+%s+(.+)$"), s.pre:match("^/%S+%s+%S+%s+(.+)$") }) do
        if c and c ~= "" and t:find(c, 1, true) and (not best or #c > #best) then best = c end
      end
      if best then t = best end
    end
    local ct = eb.GetAttribute and eb:GetAttribute("chatType")
    local target
    if ct == "WHISPER" or ct == "BN_WHISPER" then target = eb:GetAttribute("tellTarget") elseif ct == "CHANNEL" then target = eb:GetAttribute("channelTarget") end
    local ok, grab = pcall(dualGrab, t, ct, target)
    if ok and grab then eb:SetText("") end
  end
  local pv = {}
  local function pvOff()
    pv.due = nil
    if pv.on then pv.on = nil pv.last = nil push("KP", "", "", 0, 0, 0, "") end
  end
  local function pvRun(eb)
    pv.due = nil
    if not (eb:IsVisible() and NT.focus(eb)) then pvOff() return end
    if not (NT.chatDual and NT.chatDual()) or not ((db().on or db().bgOff) and NT.alive()) then pvOff() return end
    local t = eb:GetText()
    if type(t) ~= "string" or secret(t) or t == "" or t:sub(1, 1) == "/" or t:find("{fk", 1, true) then pvOff() return end
    local plain = t:gsub("|c[^|]*|H.-|h.-|h|r", " "):gsub("|H.-|h.-|h", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if not (plain:find("[\234-\237][\128-\191][\128-\191]") or plain:find("\227[\132-\134][\128-\191]")) then pvOff() return end
    local ct = eb.GetAttribute and eb:GetAttribute("chatType")
    if type(ct) ~= "string" or secret(ct) then pvOff() return end
    local target
    if ct == "WHISPER" or ct == "BN_WHISPER" then target = eb:GetAttribute("tellTarget") elseif ct == "CHANNEL" then target = eb:GetAttribute("channelTarget") end
    local ok, tg = pcall(dualTo, ct, target)
    if not ok or not tg then pvOff() return end
    local l, tp, w = eb:GetLeft(), eb:GetTop(), eb:GetWidth()
    if not (l and tp and w) then return end
    local ph = NT.screenH()
    local s = eb:GetEffectiveScale() * ph / 768
    local sh = (UIParent:GetTop() or 768) * UIParent:GetEffectiveScale() * ph / 768
    local x, y, ww = math.floor(l * s + 0.5), math.floor(sh - tp * s + 0.5), math.floor(w * s + 0.5)
    local key = ct .. "\t" .. tg .. "\t" .. plain .. "\t" .. x .. "\t" .. y .. "\t" .. ww
    if key == pv.last then return end
    pv.last = key pv.on = true
    push("KP", ct, tg, x, y, ww, plain)
  end
  local function pvKick(eb)
    if not pv.on and not (NT.chatDual and NT.chatDual()) then return end
    pv.due = GetTime() + 0.4
    C_Timer.After(0.42, function() if pv.due and GetTime() >= pv.due then pcall(pvRun, eb) end end)
  end
  local ebRing = {}
  local function ebSnap(eb, ev)
    local tex
    for _, r in ipairs({ eb:GetRegions() }) do if r.GetObjectType and r:GetObjectType() == "Texture" and r:IsShown() then tex = r:GetAlpha() break end end
    local p = eb:GetParent()
    local o = NT.ours and NT.ours[eb]
    local nm = (eb:GetName() or "?"):gsub("^ChatFrame", ""):gsub("EditBox$", "")
    ebRing[#ebRing + 1] = ("%s %s %s 보임=%s 초점=%s 투명=%.2f 테두리=%s 부모=%s 같이=%s 연결=%s 번역기명령=%s"):format(date("%H:%M:%S"), nm, ev, eb:IsShown() and "예" or "아니", NT.focus(eb) and "예" or "아니", eb:GetAlpha(), tex and ("%.2f"):format(tex) or "-", p and (p:GetName() or "이름없음") or "-", (NT.chatDual and NT.chatDual()) and "예" or "아니", (NT.alive and NT.alive()) and "예" or "아니", o and ("%.1f초 전"):format(GetTime() - o) or "-")
    if #ebRing > 40 then table.remove(ebRing, 1) end
  end
  function NT.ebLog() return ebRing end
  local pvHooked = {}
  local function pvHook(eb)
    if not eb or pvHooked[eb] or not eb.HookScript then return end
    pvHooked[eb] = true
    for _, ev in ipairs({ "OnShow", "OnHide", "OnEditFocusGained", "OnEditFocusLost" }) do eb:HookScript(ev, function(self) pcall(ebSnap, self, ev:gsub("^On", "")) end) end
    eb:HookScript("OnTextChanged", function(self) pvKick(self) end)
    eb:HookScript("OnEditFocusLost", function() pcall(pvOff) end)
    eb:HookScript("OnHide", function() pcall(pvOff) end)
  end
  local hooked = {}
  local function hookEB(eb)
    if not eb or hooked[eb] or type(eb.ParseText) ~= "function" then return end
    hooked[eb] = true
    hooksecurefunc(eb, "ParseText", function(self, send) if send == 1 then pcall(preSend, self) end end)
  end
  if EventRegistry and EventRegistry.RegisterCallback then pcall(EventRegistry.RegisterCallback, EventRegistry, "ChatFrame.OnEditBoxPreSendText", function(_, eb) pcall(preSend, eb) end, IN) end
  if type(ChatEdit_ParseText) == "function" then hooksecurefunc("ChatEdit_ParseText", function(eb, send) if send == 1 then pcall(preSend, eb) end end) end
  function NT.ebInfo() local a, b = 0, 0 for _ in pairs(hooked) do a = a + 1 end for _ in pairs(pvHooked) do b = b + 1 end return a, b end
  function NT.pvProbe(ct) local ok, tg = pcall(dualTo, ct or "SAY") return ok and tg ~= nil end
  local seen = {}
  local function quiet(eb)
    if not eb or seen[eb] or not eb.HookScript then return end
    seen[eb] = true
    eb:HookScript("OnTextChanged", function(self)
      local t = self:GetText() or ""
      if NT.machBusy and NT.machBusy() and AutoCompleteBox and AutoCompleteBox:IsShown() then pcall(AutoCompleteBox.Hide, AutoCompleteBox) end
      local pl = self.__ntqLen or 0
      self.__ntqLen = #t
      local hide = inner(t)
      local c = t:match("^/(%S+)$")
      if not hide and c and #c >= 2 then c = c:lower() for k in pairs(IN) do if k:sub(1, #c) == c then hide = true break end end end
      if hide and not self.__ntq then
        local o = NT.ours and NT.ours[self]
        hide = (NT.machBusy and NT.machBusy()) or (o and GetTime() - o < 8) or #t - pl >= 3
      end
      if hide then if not self.__ntq then self.__ntq = self:GetAlpha() end self:SetAlpha(0)
      elseif self.__ntq then self:SetAlpha(self.__ntq) self.__ntq = nil end
    end)
    eb:HookScript("OnHide", function(self) self.__ntqLen = 0 if self.__ntq then self:SetAlpha(self.__ntq) self.__ntq = nil end end)
  end
  local qf = CreateFrame("Frame")
  qf:RegisterEvent("PLAYER_LOGIN")
  qf:SetScript("OnEvent", function()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do local e = _G["ChatFrame" .. i .. "EditBox"] quiet(e) hookEB(e) pvHook(e) end
  end)
end

do
  local last, n = nil, 0
  C_Timer.NewTicker(1, function()
    local v = NT.locked() and 1 or 0
    n = n + 1
    if v ~= last or n >= 15 then last, n = v, 0 push("LK", v) end
  end)
end
