local NT = NangmanTr
if not NT or NT.inert or not NT.stripGeo then return end

local FONT = "Interface\\AddOns\\NangmanTranslator\\media\\dot.ttf"
local B64 = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"
local S, M, E = "\238\128\128", "\238\128\129", "\238\128\130"
local TY = {
  CHAT_MSG_SAY = "A", CHAT_MSG_YELL = "B", CHAT_MSG_EMOTE = "C", CHAT_MSG_PARTY = "D", CHAT_MSG_PARTY_LEADER = "E",
  CHAT_MSG_RAID = "F", CHAT_MSG_RAID_LEADER = "G", CHAT_MSG_RAID_WARNING = "H", CHAT_MSG_INSTANCE_CHAT = "I", CHAT_MSG_INSTANCE_CHAT_LEADER = "J",
  CHAT_MSG_GUILD = "K", CHAT_MSG_OFFICER = "L", CHAT_MSG_WHISPER = "M", CHAT_MSG_WHISPER_INFORM = "N", CHAT_MSG_BN_WHISPER = "O", CHAT_MSG_BN_WHISPER_INFORM = "P",
  CHAT_MSG_CHANNEL = "Q", CHAT_MSG_COMMUNITIES_CHANNEL = "Q", KSTR = "R", TEST = "Z",
}
local HOLD, NAMEMAX, WAITMAX = 0.1, 24, 120
local SLOTS = 3
local lastAt = 0
local slots, probe, geo, bad = {}
local loads, waits, drv = 0, 0
local gx, gy = 0, 0
local q, late = {}, {}
local REST = { 60, 300, 1800 }
local function rest(add)
  local d, now = NT.tr(), time()
  local r = type(d.dotRest) == "table" and d.dotRest or nil
  if r and (now - r.at > 7200 or now < r.at or (d.dotAck and not r.ack)) then r = nil end
  if add then
    r = { n = r and r.n + 1 or 1, at = now, ack = d.dotAck }
    r.till = now + REST[math.min(r.n, #REST)]
  end
  d.dotRest = r
  return r ~= nil and now < r.till
end
local KEEP, WAKEMAX = 600, 150
local seq = math.random(0, 4095)

local tryAt
local function layout()
  local ph = NT.screenH()
  if not ph or ph <= 0 then return end
  local w, h = UIParent:GetWidth(), UIParent:GetHeight()
  if NT.secret(w) or NT.secret(h) or not h or h <= 0 then return end
  local pw = math.floor(ph * w / h + 0.5)
  local x0, cp = NT.stripGeo()
  local c = cp <= 3 and (IsMacClient and IsMacClient() and 3 or 2) or cp <= 6 and 4 or 6
  local hi = NT.tr().dotHi
  if hi then c = c < 4 and c + 1 or 6 end
  local x, y = x0 + 12, 0
  local a = 4 * c + gx
  local cols = math.floor((pw - x - 4) / a)
  if cols < 48 then x, y = NT.stripX(), cp + 3 cols = math.floor((pw - x - 4) / a) end
  if cols < 24 then return end
  if cols > 256 then cols = 256 end
  local rows = math.min(8, math.ceil((262 + NAMEMAX) / cols))
  return { x = x, y = y, c = c, cp = cp, cols = cols, rows = rows, ph = ph, a = a, b = 4 * c + gy, key = table.concat({ x, y, c, cols, rows, ph, gx, gy }, " ") .. (hi and " h" or "") }
end

local function size(t, f)
  probe:SetText(t)
  local v = f(probe)
  return not NT.secret(v) and tonumber(v) or -1
end
local function gap(one, many, n, u, px)
  local g = (many - one) / (n - 1) / u - px
  local r = math.floor(g + 0.5)
  if math.abs(g - r) < 0.1 then g = r else g = math.floor(g * 100 + 0.5) / 100 end
  if math.abs(one / u - px) < 0.2 * px and g >= 0 and g < px then return g end
end

local function shade()
  local full = NT.tr().dotFull
  for i = 1, #slots do
    local bg = slots[i].bg
    bg:ClearAllPoints()
    if full or not pcall(bg.SetAllPoints, bg, slots[i].fs) then bg:SetAllPoints(slots[i].box) end
  end
end
local function apply()
  local g = layout()
  if not g then return false end
  if geo and geo.key == g.key then return true end
  if #slots == 0 then
    for i = 1, SLOTS do
      local b = CreateFrame("Frame", nil, nil)
      b:SetFrameStrata("TOOLTIP")
      b:SetFrameLevel(9990)
      pcall(b.SetFrameLevel, b, 10000)
      b.ntDot = true
      b:SetScale(1)
      b:EnableMouse(false)
      local bg = b:CreateTexture(nil, "BACKGROUND")
      bg:SetColorTexture(0, 0, 0, 1)
      b:Hide()
      slots[i] = { box = b, fs = b:CreateFontString(nil, "OVERLAY"), bg = bg }
    end
    probe = slots[1].box:CreateFontString(nil, "OVERLAY")
    probe:SetAlpha(0)
  end
  local u = 768 / g.ph
  local sz = 4 * g.c * u
  local ok, r = pcall(probe.SetFont, probe, FONT, sz, "MONOCHROME")
  if not ok or r == false then bad = "font" return false end
  probe:ClearAllPoints()
  probe:SetPoint("BOTTOMLEFT", slots[1].box, "BOTTOMLEFT", 0, 0)
  local px = 4 * g.c
  local w1, w40 = size("A", probe.GetStringWidth), size(("A"):rep(40), probe.GetStringWidth)
  local h1, h5 = size("A", probe.GetStringHeight), size("A\nA\nA\nA\nA", probe.GetStringHeight)
  local nx, ny = gap(w1, w40, 40, u, px), gap(h1, h5, 5, u, px)
  if not nx or not ny then bad = ("size %d %.2f %.2f %.2f %.2f"):format(px, w1 / u, w40 / u, h1 / u, h5 / u) return false end
  if nx ~= gx or ny ~= gy then
    gx, gy = nx, ny
    g = layout()
    if not g then return false end
  end
  probe:SetText("")
  bad = nil
  for i = 1, SLOTS do
    local box, fs = slots[i].box, slots[i].fs
    box:ClearAllPoints()
    box:SetPoint("BOTTOMLEFT", nil, "BOTTOMLEFT", g.x * u, (g.y + (i - 1) * g.rows * g.b) * u)
    box:SetSize((g.cols * g.a + 2) * u, g.rows * g.b * u)
    fs:SetFont(FONT, sz, "MONOCHROME")
    fs:SetTextColor(0.18, 0.18, 0.18, 1)
    fs:SetShadowColor(0, 0, 0, 0)
    fs:SetSpacing(0)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("BOTTOM")
    fs:SetWordWrap(true)
    if fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(true) end
    fs:SetWidth((g.cols * g.a - gx + 1) * u)
    fs:ClearAllPoints()
    fs:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)
  end
  shade()
  if geo and geo.key ~= g.key and NT.tr().dotOk == geo.key then tryAt = GetTime() end
  geo = g
  if #q > 0 then drv:Show() end
  return true
end

local function inside() return (NT.instType() or "none") ~= "none" end
local function stay()
  local t = NT.tr().dotStay
  return type(t) == "number" and math.abs(time() - t) < 14400
end
function NT.dotPin() NT.tr().dotStay = time() end
local function sure()
  local d = NT.tr()
  return geo ~= nil and not bad and d.dotOk == geo.key and not stay()
end
local function soon()
  return geo == nil and loads < 30 and waits < 35 and (not bad or bad == "font") and NT.tr().dotOk ~= nil and not stay()
end
function NT.dotReady() return sure() or soon() end
local hopeAt, inWas = -999, false
local function trying() return tryAt ~= nil and (NT.tr().dotAck or GetTime() - tryAt < 20) end
function NT.dotHope()
  local i, now = inside(), GetTime()
  if sure() or (i and not inWas) then hopeAt = now end
  inWas = i
  if NT.dotReady() then return true end
  if stay() or (bad and bad ~= "font") or not (NT.trUse() and NT.alive()) then return false end
  rest()
  return trying() or (not NT.tr().dotRest and now - hopeAt < (NT.tr().dotAck and 60 or 12))
end
local function live()
  return NT.trRead() or (NT.trUse() and (NT.instType() or "none") ~= "none")
end
local liveWas, readyWas, turnWas
local function tellLive()
  local c = NT.dotReady()
  if c ~= turnWas then
    turnWas = c
    if not c and not geo then q = {} NT.tr().dotOk = nil end
    if NT.T.dotTurn then pcall(NT.T.dotTurn, c) end
  end
  local a, b = live() and 1 or 0, (sure() or inside() and NT.dotHope()) and 1 or 0
  if a == liveWas and b == readyWas then return end
  liveWas, readyWas = a, b
  NT.push("DL", a, b)
end
local hits, okAt, outAt, downAt = {}, -9999
local function strike()
  local now = GetTime()
  while hits[1] and now - hits[1] > 600 do table.remove(hits, 1) end
  local last = hits[#hits]
  downAt = downAt or now
  if #hits >= 3 or (last and now - last < 300 and okAt < last) then
    hits = {}
    if NT.tr().dotAck and not NT.tr().dotHi then
      NT.tr().dotHi = true
    elseif now - okAt > 1800 or now - downAt > 180 then
      NT.tr().dotHi = nil tryAt = nil downAt = nil
      return false
    end
  end
  hits[#hits + 1] = now
  tryAt = now
  if not NT.tr().dotFull then NT.tr().dotFull = true shade() end
  for _, s in ipairs({ 1, 3, 5 }) do C_Timer.After(s, function() if trying() or sure() then pcall(NT.dotTest) end end) end
  return true
end
function NT.dotSet(on)
  if not geo or stay() or (on and rest() and not trying()) then return end
  if on then okAt, tryAt, downAt = GetTime() end
  if not on and (sure() or trying() or not rest()) then
    if strike() then return end
    hopeAt = -999
    rest(true)
    if inside() then NT.dotPin() end
  end
  if on and not sure() then NT.dotWake(1) end
  NT.tr().dotOk = on and geo.key or nil
  liveWas = nil
  tellLive()
  if NT.T.dotTurn then pcall(NT.T.dotTurn, on) end
end
function NT.dotTell()
  local ok = apply()
  if ok then NT.push("DT", geo.x, geo.y, geo.c, geo.cp, geo.cols, geo.rows, sure() and not tryAt and 1 or 0, SLOTS, gx, gy) elseif bad ~= "font" or loads >= 30 then NT.push("DT", "0", bad or "size") end
  return ok
end

drv = CreateFrame("Frame")
drv:Hide()
local shownAt, frames, busy = 0, 0, 0
local function put(sl, it)
  local n = it.n
  local head = S .. it.t .. B64:sub(it.ch + 1, it.ch + 1) .. B64:sub(math.floor(n / 64) + 1, math.floor(n / 64) + 1) .. B64:sub(n % 64 + 1, n % 64 + 1)
  local ok = pcall(sl.fs.SetFormattedText, sl.fs, head .. "%s" .. M .. "%s" .. E, it.who, it.msg)
  if not ok and not NT.tr().dotFull then
    NT.tr().dotFull = true
    shade()
    ok = pcall(sl.fs.SetFormattedText, sl.fs, head .. "%s" .. M .. "%s" .. E, it.who, it.msg)
  end
  return ok
end
local keep = HOLD
local function fill()
  keep = HOLD
  local want = math.max(1, math.min(SLOTS, #q))
  local n = 0
  while n < want do
    local it = table.remove(q, 1)
    if not it then break end
    local sl = slots[n + 1]
    if put(sl, it) then
      n = n + 1
      if it.t == "Z" and (tryAt or not sure()) then keep = 0.3 end
      sl.box:Show()
      if sl.box.Raise then pcall(sl.box.Raise, sl.box) end
      if it.t ~= "Z" and not it.re then
        it.re = true
        if NT.tr().dotLate then
          late[#late + 1] = { it = it, at = GetTime() }
          while #late > 150 do table.remove(late, 1) end
        end
        NT.push("DN", it.n)
      end
    else
      bad = "text"
      NT.push("DT", "0", "text")
      q = {}
      break
    end
  end
  for i = n + 1, busy do slots[i].fs:SetText("") slots[i].box:Hide() end
  busy = n
  shownAt, frames = GetTime(), 0
  return n > 0
end
drv:SetScript("OnUpdate", function(self)
  frames = frames + 1
  if busy > 0 and (GetTime() - shownAt < keep or frames < 3) then return end
  if not fill() then self:Hide() end
end)

local function add(t, ch, who, msg, pre)
  local wait = soon()
  if not wait and (bad or not apply()) then return false end
  seq = (seq + 1) % 4096
  if pre then pre(seq) end
  if t ~= "Z" then lastAt = GetTime() end
  q[#q + 1] = { t = t, ch = ch, n = seq, who = who, msg = msg, pre = pre, at = GetTime() }
  while #q > WAITMAX do table.remove(q, 1) end
  if not wait then drv:Show() end
  return true
end

function NT.dotPush(ev, who, msg, idx)
  local t = TY[ev]
  if not t or type(msg) ~= "string" or type(who) ~= "string" then return false end
  local ch = (type(idx) == "number" and not NT.secret(idx) and idx >= 0 and idx < 64) and idx or 0
  return add(t, ch, who, msg)
end

local testAt, told = 0, 0
function NT.dotHid(f)
  local a, b = tostring(f[5] or ""), tostring(f[8] or "")
  if not (b:find("|K", 1, true) or (f[2] == "CHANNEL" and a:find("|K", 1, true))) then return false end
  if not sure() then
    if not NT.tr().dotAck or stay() or rest() or (IsMacClient and IsMacClient()) then return false end
    if GetTime() - testAt > 30 then pcall(NT.dotTest) end
  end
  return add(TY.KSTR, 0, a, b, function(n) NT.push("CD", n, f[2], f[3], f[4], f[5], f[6], f[7], f[9], f[11], f[12]) end)
end

function NT.dotTest(quiet)
  testAt = GetTime()
  bad = nil
  if not NT.dotTell() then return end
  if quiet and sure() and told < 1 then told = told + 1 return end
  told = 0
  local t = "다람쥐"
  for i = 1, math.ceil((geo.cols + 12) / 8) do t = t .. " node" .. (100 + i) end
  add("Z", 0, (geo.cols - 16) % 8 <= 1 and "Nang" or "Nangman", t)
end
function NT.dotInfo() return bad and ("안 됨 " .. bad) or geo and ("켜짐 " .. geo.key) or "쉼" end

local wakeAt, wakeIn
function NT.dotWake(d, s) if #late > 0 then wakeAt, wakeIn = GetTime() + (d or 0.5), s or KEEP end end
local function again(x)
  if x.it.pre then x.it.pre(x.it.n) end
  table.insert(q, 1, x.it)
end
function NT.dotPoke()
  if #late == 0 then return end
  NT.dotWake()
  if NT.tr().dotAsk then C_Timer.After(8, function() if #late > 0 then NT.push("DN", late[#late].it.n) end end) end
end
function NT.dotRe(s)
  if not sure() then return end
  local n = {}
  for a, b in tostring(s):gmatch("(%d+)%-?(%d*)") do
    a = tonumber(a)
    for i = a, math.min(tonumber(b) or a, a + 200) do n[i] = true end
  end
  local c = 0
  for i = #late, 1, -1 do
    local x = late[i]
    if n[x.it.n] and c < 90 then c = c + 1 again(x) NT.push("DN", x.it.n) end
  end
  if c > 0 then drv:Show() end
end
local function relate()
  local now = GetTime()
  while #late > 0 and now - late[1].at > KEEP do table.remove(late, 1) end
  if #q > 0 or not sure() then return end
  if not NT.tr().dotAsk then
    for i = #late, 1, -1 do
      local x = late[i]
      if now - x.at > 30 then break end
      if now - x.at > 15 and not x.two then x.two = true again(x) end
    end
    if #q > 0 then drv:Show() return end
  end
  if not wakeAt or now < wakeAt then return end
  wakeAt = nil
  local n = 0
  for i = #late, 1, -1 do
    local x = late[i]
    if n >= WAKEMAX then break end
    if not x.woke and now - x.at > 3 and now - x.at < wakeIn then
      x.woke, n = true, n + 1
      again(x)
    end
  end
  if n > 0 then drv:Show() end
end

local was, zone, tries = false, nil, 0
function NT.dotAgain() was = false liveWas = nil NT.dotWake(4) end
C_Timer.NewTicker(1, function()
  if not geo then waits = waits + 1 end
  local on = NT.trUse() and NT.alive() and true or false
  if not on then was = false liveWas = nil return end
  if not was then tries = 0 end
  pcall(tellLive)
  pcall(relate)
  local lv = live()
  local now = GetTime()
  local gap = now - testAt
  local want = not was or (lv and lv ~= zone) or (lv and gap > 85 and now - lastAt > 85) or ((tryAt or not sure()) and (tries < 4 or trying()) and gap > (NT.tr().dotAck and 7 or 15)) or (bad == "font" and loads < 30)
  if geo and gap > 2 then local g = layout() if g and g.key ~= geo.key then want = true end end
  if want and not rest() and not stay() then
    if bad == "font" then loads = loads + 1 else tries = tries + 1 end
    pcall(NT.dotTest, not lv)
  end
  if inside() then outAt = nil elseif NT.tr().dotStay then
    outAt = outAt or now
    if now - outAt > 4 then NT.tr().dotStay = nil end
  end
  was, zone = on, lv
end)
