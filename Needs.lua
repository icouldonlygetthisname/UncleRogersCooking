-- Needs.lua
--
-- The buying list: which books, recipes and fish your characters still need, and how many to buy
-- once what they already hold is counted.

local _, ns = ...

local Needs = {}
ns.Needs = Needs

-- How many more to get. A character needing one uses their own first; any others you hold,
-- on whoever, are spares that can be posted.
-- Returns how many could be used today, and how many in all.
local function toBuy(people, holding)
  local lacking, now, spare = #people, 0, 0
  local needs = {}
  for _, p in ipairs(people) do
    needs[p.c.name] = true
    if p.ready and not holding[p.c.name] then now = now + 1 end
  end
  for name, held in pairs(holding) do
    if needs[name] then
      lacking = lacking - 1
      spare = spare + held.total - 1
    else
      spare = spare + held.total
    end
  end
  return math.max(0, now - spare), math.max(0, lacking - spare)
end

local function teachingEntry(itemID, name, chars, untilSkill)
  local R = ns.Recipes
  local people = {}
  for _, c in ipairs(chars) do
    local status, skill, underLevel = R.Status(c, itemID)
    if (status == R.READY or status == R.LOW) and not (untilSkill and skill >= untilSkill) then
      people[#people + 1] = { c = c, skill = skill, ready = status == R.READY, underLevel = underLevel }

    end
  end
  if #people == 0 then return nil end
  local holding = ns.Characters.Holding(itemID)
  local now, all = toBuy(people, holding)
  -- Copies to pass on: any held by someone who doesn't need it, or beyond the one they do.
  local needs, spares = {}, {}
  for _, p in ipairs(people) do needs[p.c.name] = true end
  for _, c in ipairs(chars) do
    local held = holding[c.name]
    local extra = held and held.total - (needs[c.name] and 1 or 0) or 0
    if extra > 0 then spares[#spares + 1] = { c = c, count = extra, held = held } end
  end
  return { itemID = itemID, name = name, people = people, holding = holding,
    buyNow = now, buy = all, spares = spares, teaches = R.Teaches(itemID) }
end

local function sorted(entries, key)
  table.sort(entries, function(a, b)
    if a[key] ~= b[key] then return a[key] < b[key] end
    return a.itemID < b.itemID
  end)
  return entries
end

function Needs.Books(chars)
  local out = {}
  for itemID, book in pairs(ns.Recipes.BOOKS) do
    out[#out + 1] = teachingEntry(itemID, book.name, chars)
  end
  return sorted(out, "itemID")
end

-- When a recipe from the guide stops being worth buying: the guide's own limit, or earlier if
-- the recipe has gone grey by then.
local function recipeLimit(recipe)
  local grey = ns.Recipes.Grey(recipe.itemID)
  return grey and math.min(grey, recipe.untilSkill) or recipe.untilSkill
end

function Needs.Recipes(chars)
  local out = {}
  for itemID, recipe in pairs(ns.Guide.Get().recipes) do
    local entry = teachingEntry(itemID, recipe.name, chars, recipeLimit(recipe))
    if entry then
      entry.untilSkill = recipeLimit(recipe)
      out[#out + 1] = entry
    end
  end
  return sorted(out, "untilSkill")
end

-- A character's need for one of the guide's materials, or nil.
function Needs.Material(c, material)
  local cooking = c.skills[ns.COOKING]
  if not cooking then return nil end
  if material.quest then
    if cooking.max >= 300 then return nil end
  elseif cooking.level >= material.untilSkill then
    return nil
  end
  return { c = c, skill = cooking.level, count = material.count }
end

function Needs.Materials(chars)
  local out = {}
  for itemID, material in pairs(ns.Guide.Get().materials) do
    local people = {}
    for _, c in ipairs(chars) do people[#people + 1] = Needs.Material(c, material) end
    if #people > 0 then
      out[#out + 1] = { itemID = itemID, name = material.name, people = people, count = material.count,
        quest = material.quest, untilSkill = material.untilSkill or 225,
        holding = ns.Characters.Holding(itemID) }
    end
  end
  return sorted(out, "untilSkill")
end

-- Books and recipes someone could use today, that aren't already covered by what you hold.
function Needs.ReadyToBuy(chars)
  local out = {}
  for _, list in ipairs({ Needs.Books(chars), Needs.Recipes(chars) }) do
    for _, entry in ipairs(list) do
      if entry.buyNow > 0 then out[#out + 1] = entry end
    end
  end
  return out
end
