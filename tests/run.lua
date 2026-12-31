-- Offline test against the installed Zygor guides and SkillUp Forever data.
-- Usage, from the repo root: lua tests/run.lua "<_forever_ AddOns>" ["<SavedVariables folder>"]
-- With the second argument it also prints the buying list for the real saved characters.

local addons, saved = arg[1], arg[2]
assert(addons, "pass the _forever_ AddOns folder")

local printed, postCall = {}, nil
local function noop() end
local function stub()
  return setmetatable({}, { __index = function(t, k)
    if k == "IsShown" then return function() return rawget(t, "shown") end end
    if k == "SetShown" then return function(_, v) t.shown = v if v and t.onshow then t.onshow() end end end
    if k == "SetScript" then return function(_, n, fn) if n == "OnShow" then t.onshow = fn elseif n == "OnEvent" then t.onevent = fn end end end
    if k == "SetText" then return function(_, text) t.text = text end end
    if k == "CreateFontString" or k == "CreateTexture" then return function() return stub() end end
    if type(k) == "string" and k:match("^%u") then return noop end
  end })
end
local frames = {}
function CreateFrame() local f = stub() frames[#frames + 1] = f return f end
UIParent, UISpecialFrames, SlashCmdList, tinsert = {}, {}, {}, table.insert
GameTooltip_Hide, time = noop, os.time
C_Timer = { After = function(_, fn) fn() end }
C_Item = { GetItemInfo = noop, GetItemIconByID = noop, GetItemNameByID = noop, RequestLoadItemDataByID = noop }
C_SpellBook = { IsSpellKnown = function() return false end }
Enum = { ItemBind = { OnAcquire = 1 }, TooltipDataType = { Item = 0 }, TooltipDataItemBinding = { Soulbound = 3, BindOnPickup = 6 } }
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) postCall = fn end }
local realPrint = print
local merchant = {}
function GetMerchantNumItems() return #merchant end
function GetMerchantItemID(i) return merchant[i] end
local charged, reaction = {}, 4
C_MerchantFrame = { GetItemInfo = function(i) return { price = charged[merchant[i]] or 0, stackCount = 1, hasExtendedCost = false } end }
function UnitReaction() return reaction end
local myRep = {}
C_Reputation = { GetFactionDataByID = function(id) return myRep[id] and { reaction = myRep[id] } or nil end }
local auctions = {}
Auctionator = { API = { v1 = {
  GetAuctionPriceByItemID = function(caller, id) assert(type(caller) == "string") return auctions[id] and auctions[id][1] end,
  GetAuctionAgeByItemID = function(_, id) return auctions[id] and auctions[id][2] end,
} } }
function UnitName() return "Me", "Test" end
function UnitClass() return "Druid", "DRUID" end
function UnitLevel() return 25 end
function UnitFactionGroup() return "Alliance" end
local mySkills = { { 356, 150, 150 }, { 185, 144, 150 } }
function GetProfessions() return nil, nil, nil, 1, 2 end -- holes, as the client returns them
function GetProfessionInfo(i) local s = mySkills[i] return "", 0, s[2], s[3], 0, 0, s[1] end

-- Zygor: the guide files call RegisterGuide(title, header, data).
local guides = {}
ZygorGuidesViewer = { registeredguides = guides }
function ZygorGuidesViewer:RegisterGuide(title, _, data)
  title = title:gsub("^Profession.-\\", "PROFESSIONS\\")
  guides[#guides + 1] = { title = title, rawdata = data }
end
function ZygorGuidesViewer:GetGuideByTitle(title)
  for _, g in ipairs(guides) do if g.title == title then return g end end
end
local zygorStub = setmetatable({}, { __index = function() return noop end })
for _, file in ipairs({ "Common", "Alliance" }) do
  local chunk = assert(loadfile(addons .. "/ZygorGuidesViewerForever/Guides-Forever/Professions/ZygorProfessions" .. file .. "CLASSIC.lua"))
  local viewer = setmetatable({}, { __index = function(_, k)
    if ZygorGuidesViewer[k] then return ZygorGuidesViewer[k] end
    if k == "registeredguides" then return guides end
    return noop
  end })
  setfenv(chunk, setmetatable({ ZygorGuidesViewer = viewer, ZGV = viewer }, { __index = _G }))
  local ok, err = pcall(chunk, "Zygor", zygorStub)
  if not ok then realPrint("note: " .. file .. " guide file stopped early: " .. tostring(err)) end
end

-- SkillUp Forever: its real recipe tables behind a small stand-in for its API.
local data = {}
local chunk = assert(loadfile(addons .. "/SkillUpForever/Data/Recipes.lua"))
chunk("SkillUpForever", data)
local learned = {
  ["Me Test-1"] = { [2538] = true },
  ["Alt Ready-1"] = { [2538] = true },
  ["Alt Knows-1"] = { [20916] = true },
  ["Alt Low-1"] = { [2538] = true },
  ["Alt-Realm"] = { [20916] = true },
}
SkillUpForever = { API = {
  Recipes = function(line) local out = {} for id, r in pairs(data.RecipeData or {}) do if (r.skillLine or r[1]) == line then out[#out + 1] = id end end return out end,
  RecipeRequirement = function(id) local s = data.RecipeScrolls[id] if s then return { skill = s[2], source = "item", recipeItem = s[1] } end return nil, "none" end,
  Recipe = function(id) local r = data.RecipeData[id] return r and { skillLineID = r.skillLine, output = r.output, reagents = r.reagents } end,
  Characters = function() local out = {} for k in pairs(learned) do out[#out + 1] = k end return out end,
  Knows = function(key, id) return learned[key] and learned[key][id] == true or false end,
} }

local holdings = {}
Syndicator = { API = {
  IsReady = function() return true end,
  GetAllCharacters = function() return {} end,
  GetCharacter = noop,
  GetInventoryInfoByItemID = function(id) return { characters = holdings[id] or {} } end,
} }

local function zskill(line, level, max) return { active = true, skillID = line, level = level, max = max } end
ZygorGuidesViewerClassicSettings = { char = {
  ["Alt Ready"] = { SkillsKnown = { a = zskill(185, 180, 225), b = zskill(356, 150, 150), [""] = { active = false } } },
  ["Alt Knows"] = { SkillsKnown = { a = zskill(185, 200, 225) } },
  ["Alt Low"] = { SkillsKnown = { a = zskill(185, 60, 75) } },
  ["Alt Unscanned"] = { SkillsKnown = { a = zskill(185, 200, 225) } },
  ["Alt None"] = { SkillsKnown = {} },
} }

-- QuestieDB: the installed one, with stand-ins for the client functions it needs (as in QuestBin).
dofile("tests/encoding.lua")
do
  local dir, meta, files = addons .. "/QuestieDB", {}, {}
  for line in io.lines(dir .. "/QuestieDB_Forever.toc") do
    local k, v = line:match("^## ([^:]+): (.*)$")
    if k then meta[k] = v
    elseif line:match("%.lua%s*$") and not line:match("^#") then files[#files + 1] = (line:gsub("%s+$", "")) end
  end
  C_AddOns = { GetAddOnMetadata = function(_, key) return meta[key] end }
  GetLocale = function() return "enUS" end
  UnitRace = function() return "Human", "Human", 1 end
  UnitClassBase = function() return "DRUID", 11 end
  GetBuildInfo = function() return "12.0.7", "1", "", 120007 end
  C_Seasons = { GetActiveSeason = function() return 0 end, HasActiveSeason = function() return false end }
  WOW_PROJECT_ID, WOW_PROJECT_MAINLINE = 1, 1
  C_Timer.NewTicker = function() return { Cancel = noop } end
  C_Map = { GetMapInfo = function(map) return { name = "map" .. map } end }
  bit = bit or { band = function(a, b)
    local r, p = 0, 1
    while a > 0 and b > 0 do
      if a % 2 == 1 and b % 2 == 1 then r = r + p end
      a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
    end
    return r
  end }
  local dbNs = {}
  for _, f in ipairs(files) do assert(loadfile(dir .. "/" .. f:gsub("\\", "/")))("QuestieDB", dbNs) end
end

local ns = {}
for _, file in ipairs({ "Prices", "Characters", "Guide", "Sellers", "Recipes", "Needs", "FoodData", "Food", "Travel", "Tooltip", "Window", "Core" }) do
  assert(loadfile(file .. ".lua"))("UncleRogersCooking", ns)
end
print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
local core
for _, f in ipairs(frames) do if f.onevent then core = f.onevent end end
core(nil, "ADDON_LOADED", "UncleRogersCooking")
core(nil, "PLAYER_LOGIN")

local failed = 0
local function check(what, got, want)
  local ok = got == want
  if not ok then failed = failed + 1 end
  realPrint((ok and "ok    " or "FAIL  ") .. what .. (ok and "" or (": got " .. tostring(got) .. ", want " .. tostring(want))))
end
local function hover(itemID, bonding)
  local lines = {}
  postCall({ AddLine = function(_, t) lines[#lines + 1] = t end,
    AddDoubleLine = function(_, l, r) lines[l] = r end }, { id = itemID, lines = { { bonding = bonding } } })
  return lines
end
local function has(text, part) return text ~= nil and text:find(part, 1, true) ~= nil end

do
  local short = {}
  for _, c in ipairs(ns.Characters.List()) do short[c.name] = c.short end
  check("first name when it's unique", short["Me Test"], "Me")
  check("full name when shared", short["Alt Ready"], "Alt Ready")
end

local MITHRIL = 17062 -- Recipe: Mithril Head Trout, skill 175
local guide = ns.Guide.Get()
check("guide found", guide.found, true)
check("mithril recipe is on the list", guide.recipes[MITHRIL] ~= nil, true)
check("Alliance cookbook seller", ns.Sellers.Text(16072), "Shandrina, map1440 49, 67")
check("fishing book seller", ns.Sellers.Text(16083), "Old Man Heming, map1434 27, 77")
check("first aid book seller", ns.Sellers.Text(16084), "Deneb Walker, map1417 27, 59")
check("a capital city seller comes first", ns.Sellers.Text(17062), "Tansy Puddlefizz, map1455 48, 7 (+4 more)")
check("trout to save", guide.materials[8365] and guide.materials[8365].count, 60)
check("trout until 225", guide.materials[8365] and guide.materials[8365].untilSkill, 225)
check("quest item flagged", guide.materials[7974] and guide.materials[7974].quest, true)

local t = hover(MITHRIL)
check("send to an alt who can learn it", has(t["Alt Ready"], "send it"), true)
check("alt who knows it", has(t["Alt Knows"], "knows it"), true)
check("alt with too little skill", has(t["Alt Low"], "needs 175 skill (60)"), true)
check("never-scanned alt isn't guessed at", has(t["Alt Unscanned"], "open their profession window"), true)
check("alt without the profession isn't listed", t["Alt None"], nil)
check("your own row", has(t["Me Test"], "needs 175 skill (144)"), true)
holdings[MITHRIL] = { { character = "Alt Ready", bags = 0, bank = 1, mail = 0 } }
check("alt with one in the bank", has(hover(MITHRIL)["Alt Ready"], "has one (bank)"), true)
-- Reported 2026-12-30: an alt bought two, learned one, and the spare wasn't mentioned.
holdings[MITHRIL] = { { character = "Alt Knows", bags = 1, bank = 0, mail = 0 } }
check("spare on an alt who knows it", has(hover(MITHRIL)["Alt Knows"], "has a spare (bags)"), true)
do
  local entry
  for _, e in ipairs(ns.Needs.Recipes(ns.Characters.List())) do if e.itemID == MITHRIL then entry = e end end
  check("window knows who has the spare", entry and entry.spares[1] and entry.spares[1].c.name, "Alt Knows")
end
holdings[MITHRIL] = { { character = "Alt Ready", bags = 1, bank = 0, mail = 0 } }
do
  local entry
  for _, e in ipairs(ns.Needs.Recipes(ns.Characters.List())) do if e.itemID == MITHRIL then entry = e end end
  check("the one they need isn't a spare", entry and #entry.spares, 0)
end
holdings[MITHRIL] = nil
check("soulbound can't be sent", has(hover(MITHRIL, 3)["Alt Ready"], "bound"), true)

t = hover(16083)
check("fishing book: ready alt", has(t["Alt Ready"], "send it if they're level 20"), true)
check("fishing book: you", has(t["Me Test"], "you can learn it"), true)
check("cookbook: already past 150", has(hover(16072)["Alt Ready"], "knows it"), true)
check("fish tooltip", has(hover(8365)["Alt Ready"], "up to 60"), true)
check("fish tooltip skips finished cooks", #hover(2447), 0)

local function buying(itemID)
  for _, e in ipairs(ns.Needs.Books(ns.Characters.List())) do if e.itemID == itemID then return e.buyNow end end
end
check("two fishing books to buy", buying(16083), 2)
holdings[16083] = { { character = "Me Test", bags = 2, bank = 0, mail = 0 } }
check("a spare in your bags covers the alt", buying(16083), 0)
holdings[16083] = nil

check("login reminder", has(printed[1], "Expert Fishing"), true)
printed, merchant = {}, { 159, 16083 }
charged[159], charged[16083] = 5, 10000
core(nil, "MERCHANT_SHOW")
check("merchant shout", #printed == 1 and has(printed[1], "Alt Ready"), true)
-- Prices: auction house against vendor, with the 10% Honored discount.
do
  local P, list = ns.Prices, ns.Characters.List()
  local function person(name) for _, c in ipairs(list) do if c.name == name then return c end end end
  local need = { { c = person("Alt Ready") } }
  local function text(id) return P.Text(id, list, need) or "" end
  check("money", P.Money(10526), "1g 5s 26c")
  check("no auction price", text(MITHRIL), "Vendor 22s (19s 80c if Honored), no AH price yet")
  auctions[MITHRIL] = { 2000, 0 }
  check("auction house cheaper", has(text(MITHRIL), "AH saves 2s"), true)
  auctions[MITHRIL] = { 3455, 3 }
  check("vendor cheaper, old scan", has(text(MITHRIL), "vendor saves 12s 55c") and has(text(MITHRIL), "(3 days old)"), true)
  person("Alt Low").standings = { [72] = 6 }
  check("Honored alt buys for the others", has(text(MITHRIL), "Vendor 19s 80c if Alt Low buys from Lindea Rabonne"), true)
  person("Alt Low").standings = { [72] = 5 }
  check("Friendly gets nothing off", has(text(MITHRIL), "Vendor 22s"), true)
  person("Alt Low").standings = { [21] = 7 }
  check("standing must be with a seller", has(text(16072), "Vendor 1g"), true)
  person("Alt Low").standings = { [72] = 6 }
  C_Item.GetItemInfo = function() return "x", nil, 1, 1, 1, "", "", 1, "", 1, 1, 1, 1, 1 end
  check("bind on pickup: only who needs it", has(text(MITHRIL), "Vendor 22s"), true)
  C_Item.GetItemInfo = noop
  check("cheaper elsewhere", has(P.Cheaper(MITHRIL, 2200, list, need), "Alt Low pays 19s 80c"), true)
  auctions[MITHRIL] = { 1000, 0 }
  check("cheaper at the AH", has(P.Cheaper(MITHRIL, 2200, list, need), "AH had it for 10s"), true)
  auctions[13758] = { 16, 0 }
  check("fish has only an auction price", text(13758), "AH 16c")
  merchant, charged[8932], reaction = { 8932 }, 720, 6
  P.SeeMerchant()
  check("list price worked back from a discount", ns.db.listPrices[8932], 800)
  myRep = { [21] = 6 }
  ns.Characters.Record()
  check("your standings are recorded", ns.db.chars["Me Test"].standings[21], 6)
  myRep, auctions[MITHRIL], auctions[13758] = {}, nil, nil
  ns.Characters.Record()
end

-- Food: asked for with these two, which give the same buff.
do
  local SALMON, STEAK, RAW = 13932, 13934, 13760
  check("same buff", ns.Food.StatText(SALMON) == "+40 attack power" and ns.Food.StatText(STEAK) == "+40 attack power", true)
  auctions[STEAK], auctions[SALMON], auctions[RAW] = { 1196, 0 }, { 300, 0 }, { 289, 1 }
  local t = hover(STEAK)
  check("steak: buy the salmon when nobody cooks it", has(t["Poached Sunscale Salmon"], "3s to buy"), true)
  learned["Alt Knows-1"][18244] = true
  t = hover(STEAK)
  check("steak: cook the salmon", has(t["Poached Sunscale Salmon"], "2s 89c to cook (1 day old)"), true)
  check("steak: names the cook", has(table.concat(t, "|"), "Can cook it: Alt Knows"), true)
  check("steak: its own auction price is left to Auctionator", has(table.concat(t, "|"), "11s 96c") or t["This one"] ~= nil, false)
  t = hover(SALMON)
  check("salmon is the cheapest", has(table.concat(t, "|"), "cheapest for +40 attack power"), true)
  auctions[SALMON] = nil
  SkillUpForeverDB = { vendor = { [RAW] = 100 } }
  check("vendor ingredient used when cheaper", ns.Food.Cost(SALMON, ns.Characters.List()).price, 100)
  SkillUpForeverDB = nil
  auctions[STEAK] = { 50, 0 }
  local level = UnitLevel
  UnitLevel = function() return 35 end
  check("never suggests food above your level", ns.Food.Cheapest(SALMON, ns.Characters.List()).itemID, SALMON)
  UnitLevel = level
  auctions[STEAK], auctions[RAW], learned["Alt Knows-1"][18244] = nil, nil, nil
  -- Asked for 2026-12-31: who sells the recipe, and where, when it isn't learnt.
  t = table.concat(hover(SALMON), "|")
  check("not learnt: skill needed", has(t, "Recipe not learnt, needs 250 cooking (you have 144)"), true)
  check("not learnt: who sells it and where", has(t, "Sold by Gikkix, map1446 67, 22"), true)
  check("not learnt: recipe price", has(t, "Vendor 2g"), true)
  auctions[STEAK], auctions[SALMON] = { 1196, 0 }, { 300, 0 }
  t = table.concat(hover(STEAK), "|")
  check("both recipes' sellers", has(t, "Sold by Gikkix") and has(t, "Sold by Vivianna"), true)
  learned["Me Test-1"][18244] = true
  check("learnt: no seller", has(table.concat(hover(SALMON), "|"), "Sold by"), false)
  learned["Me Test-1"][18244] = nil
  SkillUpForever.API.RecipeSources = function() return { vendors = {}, quests = {}, drops = { { name = "Ogre", zone = "Feralas", chance = 1 } } } end
  check("not sold: where it drops", has(table.concat(hover(250081), "|"), "Drops from Ogre, Feralas"), true)
  auctions[STEAK], auctions[SALMON] = nil, nil
end

local pools = { [1444] = { [1] = 107, [2] = 107 }, [1424] = { [3] = 108 } }
GatherMate2FishDB = pools
local gm = { DecodeLoc = function(_, c) return c / 10, 0.5 end,
  GetNameForNode = function(_, _, id) return id == 107 and "Oily Blackmouth School" or "Sagefish School" end }
LibStub = function() return { GetAddon = function() return gm end } end
check("pools grouped by kind", #ns.Travel.Pools() == 2 and #ns.Travel.Pools()[1].places, 2)

-- Travel: the quickest by Shortest Path's estimate wins, not the first listed.
local went
InCombatLockdown = function() return false end
CreateVector2D = function(x, y) return { GetXY = function() return x, y end } end
C_Map.GetBestMapForUnit = function() return 1453 end
C_Map.GetPlayerMapPosition = function() return CreateVector2D(0.5, 0.5) end
C_Map.GetWorldPosFromMapPos = function(map, v) local x, y = v.GetXY() return 0, CreateVector2D(map * 1000 + x, y) end
ShortestPathForever = { API = {
  Estimate = function(_, _, _, map) return map == 1424 and 60 or 600 end,
  Navigate = function(_, map, x, y) went = ("%d %.4f %.4f"):format(map, x, y) return true end,
} }
local function go(id, name) ns.Travel.Go(name, ns.Travel.Places(id)) end
go(MITHRIL, "Recipe: Mithril Head Trout")
check("travels to the quickest seller", went, "1424 0.5001 0.6271")
go(8365, "Raw Mithril Head Trout")
check("fish with no log uses the known spot", went ~= nil and went:sub(1, 4) == "1445" or went:sub(1, 4) == "1443", true)
FishingSpotsDB = { stats = { loot = { a = { zone = "Feralas", sub = "", map = 1444, sx = 100, sy = 80, n = 2, items = { [8365] = 3 } } } } }
go(8365, "Raw Mithril Head Trout")
check("your own catches come first", went, "1444 0.5000 0.4000")
went, printed = nil, {}
go(13758, "Raw Redgill")
check("unknown fish says so", went == nil and has(printed[1], "no known place"), true)
FishingSpotsDB = nil
SlashCmdList.UNCLEROGERSCOOKING()
check("window draws", true, true)

if saved then
  realPrint("\n== Your characters")
  local function load(name) assert(loadfile(saved .. "/" .. name .. ".lua"))() end
  load("ZygorGuidesViewerForever") load("SkillUpForever") load("Syndicator")
  learned = SkillUpForeverDB.learned
  -- Play as whichever saved character comes first by name.
  local names = {}
  for name in pairs(ZygorGuidesViewerClassicSettings.char) do names[#names + 1] = name end
  table.sort(names)
  local first, surname = names[1]:match("^(%S+) ?(.*)$")
  UnitName = function() return first, surname end
  ns.db.chars, ns.db.listPrices = {}, {}
  Syndicator.API.GetAllCharacters = function() local o = {} for k in pairs(SYNDICATOR_DATA.Characters) do o[#o + 1] = k end return o end
  Syndicator.API.GetCharacter = function(k) return SYNDICATOR_DATA.Characters[k] end
  local function count(t, id)
    local n = 0
    for _, v in pairs(type(t) == "table" and t or {}) do
      if type(v) == "table" then n = n + (v.itemID == id and (v.itemCount or 1) or count(v, id)) end
    end
    return n
  end
  Syndicator.API.GetInventoryInfoByItemID = function(id)
    local out = {}
    for _, c in pairs(SYNDICATOR_DATA.Characters) do
      out[#out + 1] = { character = c.details.character, bags = count(c.bags, id), bank = count(c.bank, id) + count(c.bankTabs, id), mail = count(c.mail, id) }
    end
    return { characters = out }
  end
  local chars = ns.Characters.List()
  for _, list in ipairs({ "Books", "Recipes", "Materials" }) do
    realPrint("-- " .. list)
    for _, e in ipairs(ns.Needs[list](chars)) do
      local who = {}
      for _, p in ipairs(e.people) do
        who[#who + 1] = p.c.name .. " " .. p.skill .. (e.holding[p.c.name] and " (has it)" or p.ready and " (ready)" or "")
      end
      realPrint("    " .. tostring(ns.Prices.Text(e.itemID, chars, e.people)))
      realPrint(("%s | %s | %s | %s"):format(e.name, e.buy and ("buy " .. e.buyNow .. " now, " .. e.buy .. " in all") or ("up to " .. e.count), table.concat(who, ", ") .. (e.spares and e.spares[1] and " / SPARE: " .. e.spares[1].c.name or ""), ns.Sellers.Text(e.itemID) or ""))
    end
  end
end

realPrint(failed == 0 and "\nAll passed" or ("\n" .. failed .. " FAILED"))
os.exit(failed == 0 and 0 or 1)
