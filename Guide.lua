-- Guide.lua
--
-- Reads the shopping out of Zygor's own guides as they are installed, so it follows Zygor's
-- updates and nothing of theirs is copied here: the recipes and fish in "Cooking & Fishing
-- (1-300)". Where things are sold comes from QuestieDB (Sellers.lua).

local _, ns = ...

local Guide = {}
ns.Guide = Guide

local MAIN = "PROFESSIONS\\Cooking\\Cooking & Fishing (1-300)"

local RACES = {
  Human = "Alliance", Dwarf = "Alliance", Gnome = "Alliance", NightElf = "Alliance",
  Orc = "Horde", Troll = "Horde", Tauren = "Horde", Undead = "Horde", Scourge = "Horde",
}

-- Whether a guide line is for your faction. Lines for one race count for its whole faction.
local function forFaction(line, faction)
  local condition = line:match("|only [io]f (.+)$") -- "only of" is a typo in the guide
  if not condition or condition:find("^not ") then return true end
  local restricted = false
  for word in condition:gmatch("%a+") do
    local side = (word == "Alliance" or word == "Horde") and word or RACES[word]
    if side == faction then return true end
    if side or word:find("^Skyborn") then restricted = true end
  end
  return not restricted
end

-- One step: its lines for this faction, in order.
local function readStep(lines, out)
  local cookingCap
  local recipes, materials = {}, {}
  for _, line in ipairs(lines) do
    cookingCap = cookingCap or tonumber(line:match('complete skill%("Cooking"%)%s*>=%s*(%d+)'))

    local what, id = line:match("^buy ([^#|]+)##(%d+)")
    if what then
      id = tonumber(id)
      local count, item = what:match("^(%d+) (.+)$")
      if not count then
        recipes[#recipes + 1] = { itemID = id, name = what }
      elseif line:find("|q 6610", 1, true) then
        materials[#materials + 1] = { itemID = id, name = item, count = tonumber(count), quest = true }
      end
    end

    local count, item, collectID = line:match("^collect (%d+) ([^#|]+)##(%d+)")
    if count then
      materials[#materials + 1] = { itemID = tonumber(collectID), name = item, count = tonumber(count),
        quest = line:find("|q 6610", 1, true) ~= nil }
    end

  end

  for _, r in ipairs(recipes) do
    if r.name:find("^Recipe: ") and not out.recipes[r.itemID] then
      out.recipes[r.itemID] = { itemID = r.itemID, name = r.name, untilSkill = cookingCap or 300 }
    end
  end
  for _, m in ipairs(materials) do
    -- Quest 6610 (Clamlette Surprise) teaches Artisan Cooking. Anything else is for levelling.
    if m.quest or cookingCap then
      m.untilSkill = not m.quest and cookingCap or nil
      out.materials[m.itemID] = out.materials[m.itemID] or m
    end
  end
end

function Guide.Parse(text, faction, out)
  local step = {}
  for line in (text .. "\nstep\n"):gmatch("([^\r\n]*)\r?\n") do
    line = line:gsub("%s+$", "")
    if line == "step" then
      readStep(step, out)
      step = {}
    elseif forFaction(line, faction) then
      step[#step + 1] = line
    end
  end
end

local cache

-- { recipes = { [itemID] = { itemID, name, untilSkill } },
--   materials = { [itemID] = { itemID, name, count, untilSkill | quest } },
--   found = whether Zygor's guide was there }
function Guide.Get()
  if cache then return cache end
  local out = { recipes = {}, materials = {}, found = false }
  local zygor = ZygorGuidesViewer
  if not (zygor and zygor.GetGuideByTitle and zygor.registeredguides) then return out end
  local faction = UnitFactionGroup("player")
  local guide = zygor:GetGuideByTitle(MAIN)
  if guide and type(guide.rawdata) == "string" then
    Guide.Parse(guide.rawdata, faction, out)
    out.found = true
  end
  if out.found then cache = out end -- else Zygor may still be loading its guides: look again
  return out
end

