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
local q, again, late = {}, {}, {}
local REST = { 60, 300, 1800 }
local function rest(add)
  local d, now = NT.tr(), time()
  local r = type(d.dotRest) == "table" and d.dotRest or nil
  if r and (now - r.at > 7200 or now < r.at) then r = nil end
  if add then
    r = { n = r and r.n + 1 or 1, at = now }
    r.till = now + REST[math.min(r.n, #REST)]
  end
  d.dotRest = r
  return r ~= nil and now < r.till
end
local KEEP, WAKEMAX = 600, 150
local seq = math.random(0, 4095)

local function layout()
  local ph = NT.screenH()
  if not ph or ph <= 0 then return end
  local w, h = UIParent:GetWidth(), UIParent:GetHeight()
  if NT.secret(w) or NT.secret(h) or not h or h <= 0 then return end
  local pw = math.floor(ph * w / h + 0.5)
  local x0, cp = NT.stripGeo()
  local c = cp <= 3 and (NT.stripX() > 0 and 3 or 2) or cp <= 6 and 4 or 6
  local x, y = x0 + 12, 0
  local a = 4 * c + gx
  local cols = math.floor((pw - x - 4) / a)
  if cols < 48 then x, y = NT.stripX(), cp + 3 cols = math.floor((pw - x - 4) / a) end
  if cols < 24 then return end
  if cols > 256 then cols = 256 end
  local rows = math.min(8, math.ceil((262 + NAMEMAX) / cols))
  return { x = x, y = y, c = c, cp = cp, cols = cols, rows = rows, ph = ph, a = a, b = 4 * c + gy, key = table.concat({ x, y, c, cols, rows, ph, gx, gy }, " ") }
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

local function apply()
  local g = layout()
  if not g then return false end
  if geo and geo.key == g.key then return true end
  if #slots == 0 then
    for i = 1, SLOTS do
      local b = CreateFrame("Frame", nil, nil)
      b:SetFrameStrata("TOOLTIP")
      b:SetFrameLevel(9001)
      b:SetScale(1)
      b:EnableMouse(false)
      local bg = b:CreateTexture(nil, "BACKGROUND")
      bg:SetAllPoints(b)
      bg:SetColorTexture(0, 0, 0, 1)
      b:Hide()
      slots[i] = { box = b, fs = b:CreateFontString(nil, "OVERLAY") }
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
    fs:SetTextColor(0.36, 0.36, 0.36, 1)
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
  geo = g
  if #q > 0 then drv:Show() end
  return true
end

local function sure()
  local d = NT.tr()
  return geo ~= nil and not bad and d.dotOk == geo.key
end
local function soon()
  return geo == nil and loads < 30 and waits < 35 and (not bad or bad == "font") and NT.tr().dotOk ~= nil
end
function NT.dotReady() return sure() or soon() end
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
  local a, b = live() and 1 or 0, sure() and 1 or 0
  if a == liveWas and b == readyWas then return end
  liveWas, readyWas = a, b
  NT.push("DL", a, b)
end
function NT.dotSet(on)
  if not geo or (on and rest()) then return end
  if not on and sure() then rest(true) end
  if on and not sure() then NT.dotWake(1) end
  NT.tr().dotOk = on and geo.key or nil
  tellLive()
  if NT.T.dotTurn then pcall(NT.T.dotTurn, on) end
end
function NT.dotTell()
  local ok = apply()
  if ok then NT.push("DT", geo.x, geo.y, geo.c, geo.cp, geo.cols, geo.rows, sure() and 1 or 0, SLOTS, gx, gy) elseif bad ~= "font" or loads >= 30 then NT.push("DT", "0", bad or "size") end
  return ok
end

drv = CreateFrame("Frame")
drv:Hide()
local shownAt, frames, busy = 0, 0, 0
local function put(sl, it)
  local n = it.n
  local head = S .. it.t .. B64:sub(it.ch + 1, it.ch + 1) .. B64:sub(math.floor(n / 64) + 1, math.floor(n / 64) + 1) .. B64:sub(n % 64 + 1, n % 64 + 1)
  return pcall(sl.fs.SetFormattedText, sl.fs, head .. "%s" .. M .. "%s" .. E, it.who, it.msg)
end
local function take(old)
  local it = not old and table.remove(q, 1)
  if it then return it end
  while #again > 0 and GetTime() - again[1].at > 45 do table.remove(again, 1) end
  if #again > 0 and GetTime() - again[1].at > 1.2 then return table.remove(again, 1) end
end
local function fill()
  local ripe = #again > 0 and GetTime() - again[1].at > 1.2 and #q > 0 and 1 or 0
  local want = math.max(1, math.min(SLOTS, #q + ripe))
  local n = 0
  while n < want do
    local it = take(ripe == 1 and n == want - 1)
    if not it then break end
    local sl = slots[n + 1]
    if put(sl, it) then
      n = n + 1
      sl.box:Show()
      if not it.re and it.t ~= "Z" then
        it.re, it.at = true, GetTime()
        again[#again + 1] = it
        while #again > 60 do table.remove(again, 1) end
        if NT.tr().dotLate then
          late[#late + 1] = { it = it, at = GetTime() }
          while #late > 150 do table.remove(late, 1) end
        end
        NT.push("DN", it.n)
      end
    else
      bad = "text"
      NT.push("DT", "0", "text")
      q, again = {}, {}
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
  if busy > 0 and (GetTime() - shownAt < HOLD or frames < 3) then return end
  if not fill() and #again == 0 then self:Hide() end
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

function NT.dotHid(f)
  if not sure() then return false end
  local a, b = tostring(f[5] or ""), tostring(f[8] or "")
  if not (b:find("|K", 1, true) or (f[2] == "CHANNEL" and a:find("|K", 1, true))) then return false end
  return add(TY.KSTR, 0, a, b, function(n) NT.push("CD", n, f[2], f[3], f[4], f[5], f[6], f[7], f[9], f[11], f[12]) end)
end

local testAt, told = 0, 0
function NT.dotTest(quiet)
  testAt = GetTime()
  bad = nil
  if not NT.dotTell() then return end
  if quiet and sure() and told < 2 then told = told + 1 return end
  told = 0
  local t = "다람쥐"
  for i = 1, math.ceil((geo.cols + 12) / 8) do t = t .. " node" .. (100 + i) end
  add("Z", 0, (geo.cols - 16) % 8 <= 1 and "Nang" or "Nangman", t)
end
function NT.dotInfo() return bad and ("안 됨 " .. bad) or geo and ("켜짐 " .. geo.key) or "쉼" end

local wakeAt
function NT.dotWake(d) if #late > 0 then wakeAt = GetTime() + (d or 0.5) end end
local function relate()
  local now = GetTime()
  while #late > 0 and now - late[1].at > KEEP do table.remove(late, 1) end
  if not wakeAt or now < wakeAt or #q > 0 or not sure() then return end
  wakeAt = nil
  local n = 0
  for i = #late, 1, -1 do
    local x = late[i]
    if n >= WAKEMAX then break end
    if not x.woke and now - x.at > 3 then
      x.woke, n = true, n + 1
      if x.it.pre then x.it.pre(x.it.n) end
      table.insert(q, 1, x.it)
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
  local want = not was or (lv and lv ~= zone) or (lv and gap > 85 and now - lastAt > 85) or (not sure() and tries < 4 and gap > 15) or (bad == "font" and loads < 30)
  if geo and gap > 2 then local g = layout() if g and g.key ~= geo.key then want = true end end
  if want and not rest() then
    if bad == "font" then loads = loads + 1 else tries = tries + 1 end
    pcall(NT.dotTest, not lv)
  end
  was, zone = on, lv
end)
