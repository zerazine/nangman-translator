local D = NangmanTranslator_LinkData or {}
local Q, QK, I, IK, S, R = D.q or {}, D.qk or {}, D.i or {}, D.ik or {}, D.s or {}, D.r or {}
local KI
local function kiName(k)
  if not KI then KI = {} for id, v in pairs(IK) do if not KI[v] then KI[v] = I[id] end end end
  return KI[k]
end
local ko = GetLocale and GetLocale() == "koKR"
local function learn() NangmanTranslatorLinkLearn = NangmanTranslatorLinkLearn or {} return NangmanTranslatorLinkLearn end
local function sec(v) return issecretvalue and issecretvalue(v) end
local function hasKo(s) return s:find("[\234-\237][\128-\191][\128-\191]") ~= nil end

local PROF = { Alchemy = "연금술", Blacksmithing = "대장기술", Enchanting = "마법부여", Engineering = "기계공학", Leatherworking = "가죽세공", Tailoring = "재봉술", Cooking = "요리", ["First Aid"] = "응급치료", Fishing = "낚시", Mining = "채광", Herbalism = "약초채집", Skinning = "무두질", Jewelcrafting = "보석세공", Inscription = "주문각인", Poisons = "독", Smelting = "제련" }
local PROFEN = {}
for k, v in pairs(PROF) do PROFEN[v] = k end
local SFX = {
  ["지능의"] = "of Intellect", ["정신력의"] = "of Spirit", ["체력의"] = "of Stamina", ["힘의"] = "of Strength", ["민첩성의"] = "of Agility",
  ["올빼미의"] = "of the Owl", ["독수리의"] = "of the Eagle", ["고래의"] = "of the Whale", ["원숭이의"] = "of the Monkey", ["곰의"] = "of the Bear",
  ["고릴라의"] = "of the Gorilla", ["매의"] = "of the Falcon", ["멧돼지의"] = "of the Boar", ["늑대의"] = "of the Wolf", ["호랑이의"] = "of the Tiger",
  ["전투력의"] = "of Power", ["마법의"] = "of Magic", ["치유의"] = "of Healing", ["방어의"] = "of Defense", ["회복의"] = "of Regeneration",
  ["정신집중의"] = "of Concentration", ["회피의"] = "of Eluding",
  ["비전 보호의"] = "of Arcane Protection", ["화염 보호의"] = "of Fire Protection", ["냉기 보호의"] = "of Frost Protection", ["자연 보호의"] = "of Nature Protection", ["암흑 보호의"] = "of Shadow Protection",
  ["마술사의"] = "of the Sorcerer", ["장로의"] = "of the Elder", ["역술사의"] = "of the Channeler", ["의사의"] = "of the Physician", ["예언자의"] = "of the Prophet",
  ["제사장의"] = "of the Hierophant", ["산적의"] = "of the Bandit", ["야수의"] = "of the Beast", ["용사의"] = "of the Champion", ["파수병의"] = "of the Defender", ["기사의"] = "of the Knight",
  ["성난 비전의"] = "of Arcane Wrath", ["성난 화염의"] = "of Fiery Wrath", ["성난 냉기의"] = "of Frozen Wrath", ["성난 신성의"] = "of Holy Wrath", ["성난 자연의"] = "of Nature's Wrath", ["성난 암흑의"] = "of Shadow Wrath",
  ["비전 저항의"] = "of Arcane Resistance", ["화염 저항의"] = "of Fire Resistance", ["냉기 저항의"] = "of Frost Resistance", ["자연 저항의"] = "of Nature Resistance", ["암흑 저항의"] = "of Shadow Resistance" }
local SFXKO = {}
for k, v in pairs(SFX) do SFXKO[v] = k end
local tip
local function hasSta(h)
  local l = h and h:match("|H(.-)|h")
  if not l then return false end
  tip = tip or CreateFrame("GameTooltip", "NangmanLinkTip", nil, "GameTooltipTemplate")
  tip:SetOwner(WorldFrame, "ANCHOR_NONE") tip:ClearLines()
  pcall(tip.SetHyperlink, tip, l)
  local st = false
  for k = 2, tip:NumLines() do
    local t = _G["NangmanLinkTipTextLeft" .. k] and _G["NangmanLinkTipTextLeft" .. k]:GetText()
    if type(t) == "string" and t:find("^체력 %+") then st = true break end
  end
  tip:Hide()
  return st
end
local function sfxEN(nm, b, base, h)
  if type(b) ~= "string" or b == "" or #nm <= #b + 1 or nm:sub(-#b - 1) ~= " " .. b then return nil end
  local pre = nm:sub(1, #nm - #b - 1)
  local sx = SFX[pre]
  if pre == "비전 저항의" and hasSta(h) then sx = "of Arcane Protection" end
  return sx and (base .. " " .. sx) or base
end
local function sfxCut(nm)
  for en in pairs(SFXKO) do
    if #nm > #en + 1 and nm:sub(-#en - 1) == " " .. en then return nm:sub(1, #nm - #en - 1) end
  end
  return nm
end
local function sfxKO(nm, en, base)
  if type(en) ~= "string" or #nm <= #en + 4 or nm:sub(1, #en + 3) ~= en .. " of" then return base end
  local sx = SFXKO[nm:sub(#en + 2)]
  return sx and (sx .. " " .. base) or base
end

local QP1, QP2 = "%[%[(%d+)%] ([^%[%]|]-) %((%d+)%)%]", "%[([^%[%]|]-) %((%d+)%)%]"
local function qEN(id) id = tonumber(id) return id and (Q[id] or learn()[id]) end
local function plainEN(t)
  if not t:find(" (", 1, true) then return t end
  t = t:gsub(QP1, function(lv, nm, id)
    local en = hasKo(nm) and qEN(id)
    if en then return "[[" .. lv .. "] " .. en .. " (" .. id .. ")]" end
  end)
  t = t:gsub(QP2, function(nm, id)
    local en = hasKo(nm) and qEN(id)
    if en then return "[" .. en .. " (" .. id .. ")]" end
  end)
  return t
end

function NangmanTranslator_LinkEN(t, force)
  if not ko or type(t) ~= "string" or sec(t) then return t end
  if not force then
    local bare = t:gsub("|H.-|h.-|h", ""):gsub(QP1, ""):gsub(QP2, "")
    if hasKo(bare) then return t end
  end
  t = plainEN(t)
  if not t:find("|H", 1, true) then return t end
  return (t:gsub("(|H(%a+):(%d+)[^|]*|h)%[(.-)%](|h)", function(h, k, id, nm, e)
    if not hasKo(nm) then return nil end
    id = tonumber(id)
    local en
    if k == "quest" then en = Q[id] or learn()[id]
    elseif k == "item" then
      local f = C_Item and C_Item.GetItemNameByID
      local ok, b = false, nil
      if f then ok, b = pcall(f, id) end
      if not (ok and type(b) == "string" and hasKo(b)) then b = IK[id] end
      local ie = I[id] or (learn().i and learn().i[id])
      if b == nil or b == nm then en = ie elseif ie then en = sfxEN(nm, b, ie, h) end
    elseif k == "spell" then en = S[id] or (learn().s and learn().s[id])
    elseif k == "enchant" then
      local pf, rest = nm:match("^(.-): (.+)$")
      if not (pf and PROFEN[pf]) then rest = nm end
      en = S[id] or R[rest] or kiName(rest)
      if en and pf and PROFEN[pf] then en = PROFEN[pf] .. ": " .. en end
    end
    if en then return h .. "[" .. en .. "]" .. e end
  end):gsub("(|Htrade:[^|]*|h)%[(.-)%](|h)", function(h, nm, e)
    if not hasKo(nm) then return nil end
    local sid = h:match(":(%d+):%d+|h$") or h:match(":(%d+)|h$")
    local en = (sid and S[tonumber(sid)]) or PROFEN[nm]
    if en then return h .. "[" .. en .. "]" .. e end
  end))
end

local function koQuest(id)
  local f = C_QuestLog and (C_QuestLog.GetTitleForQuestID or C_QuestLog.GetQuestInfo)
  if f then
    local ok, t = pcall(f, id)
    if ok and type(t) == "string" and hasKo(t) then return t end
  end
  return QK[id]
end
local function koItem(id)
  local f = (C_Item and C_Item.GetItemNameByID) or (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if f then
    local ok, n = pcall(f, id)
    if ok and type(n) == "string" and hasKo(n) then return n end
  end
  return IK[id]
end

local function qie(t)
  if not t:find("[[", 1, true) then return t end
  t = t:gsub("|Hquestie:(%d+)[^|]*|h%[%[(%d+)%] ([^%[%]|]-) %(%d+%)%]|h", "|Hquest:%1:%2|h[%3]|h")
  local out, pos = {}, 1
  while true do
    local s, e, lv, nm, id = t:find("%[%[(%d+)%] ([^%[%]|]-) %((%d+)%)%]", pos)
    if not s then break end
    out[#out + 1] = t:sub(pos, s - 1)
    if s > 2 and t:sub(s - 2, s - 1) == "|h" then out[#out + 1] = t:sub(s, e)
    else out[#out + 1] = "|cffffff00|Hquest:" .. id .. ":" .. lv .. "|h[" .. nm .. "]|h|r" end
    pos = e + 1
  end
  out[#out + 1] = t:sub(pos)
  return table.concat(out)
end

local function mine(sender, ev, guid)
  if ev == "CHAT_MSG_WHISPER_INFORM" or ev == "CHAT_MSG_BN_WHISPER_INFORM" then return true end
  if type(guid) == "string" and not sec(guid) and UnitGUID and guid == UnitGUID("player") then return true end
  if type(sender) ~= "string" or sec(sender) then return false end
  return (Ambiguate and Ambiguate(sender, "short") or sender:match("^[^-]+")) == UnitName("player")
end

local function koSpell(id)
  local f = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
  if not f then return nil end
  local ok, n = pcall(f, id)
  if ok and type(n) == "string" and hasKo(n) then return n end
end
local function koTrade(h, nm)
  local sid = h:match(":(%d+):%d+|h$") or h:match(":(%d+)|h$")
  return (sid and koSpell(tonumber(sid))) or PROF[nm]
end

function NangmanTranslator_LinkKO(t, sender, ev, guid)
  if mine(sender, ev, guid) then return t end
  if not ko or type(t) ~= "string" or sec(t) then return t end
  t = qie(t)
  if not t:find("|H", 1, true) then return t end
  return (t:gsub("(|H(%a+):(%d+)[^|]*|h)%[(.-)%](|h)", function(h, k, id, nm, e)
    if hasKo(nm) then return nil end
    id = tonumber(id)
    if k == "quest" and not Q[id] and nm ~= "" and not nm:find("[^ -~]") then learn()[id] = nm end
    if k == "item" and not I[id] and nm ~= "" and not nm:find("[^ -~]") then local L = learn() L.i = L.i or {} L.i[id] = sfxCut(nm) end
    if k == "spell" and not S[id] and nm ~= "" and not nm:find("[^ -~]") then local L = learn() L.s = L.s or {} L.s[id] = nm end
    local n
    if k == "quest" then n = koQuest(id)
    elseif k == "item" then n = koItem(id) if n then n = sfxKO(nm, I[id] or (learn().i and learn().i[id]), n) end
    elseif k == "spell" then n = koSpell(id)
    elseif k == "enchant" then
      n = koSpell(id)
      local pf = nm:match("^(.-): ")
      if n and pf and PROF[pf] then n = PROF[pf] .. ": " .. n end
    end
    if n then return h .. "[" .. n .. "]" .. e end
  end):gsub("(|Htrade:[^|]*|h)%[(.-)%](|h)", function(h, nm, e)
    if hasKo(nm) then return nil end
    local n = koTrade(h, nm)
    if n then return h .. "[" .. n .. "]" .. e end
  end))
end

if ko and ChatFrame_AddMessageEventFilter then
  local function filt(_, ev, msg, ...)
    if type(msg) ~= "string" or sec(msg) or not (msg:find("|H", 1, true) or msg:find("[[", 1, true)) then return false end
    local ok, n = pcall(NangmanTranslator_LinkKO, msg, (...), ev, (select(11, ...)))
    if ok and type(n) == "string" and n ~= msg then return false, n, ... end
    return false
  end
  for _, e in ipairs({ "SAY", "YELL", "EMOTE", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER", "GUILD", "OFFICER", "WHISPER", "WHISPER_INFORM", "BN_WHISPER", "BN_WHISPER_INFORM", "CHANNEL" }) do
    ChatFrame_AddMessageEventFilter("CHAT_MSG_" .. e, filt)
  end
end

do local f = CreateFrame("Frame") f:RegisterEvent("PLAYER_LOGIN") f:SetScript("OnEvent", function() local L = learn() L.sfxScan = nil L.sfxIds = nil end) end
