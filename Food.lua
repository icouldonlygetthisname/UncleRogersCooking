-- Food.lua
--
-- Is there a cheaper food that does the same job, and who can cook it? Which food suits a class
-- or spec is Forever Leveling BiS's business; this only compares foods that raise the same stats.

local _, ns = ...

local Food = {}
ns.Food = Food

local byOutput

-- { [cooked item] = { recipeID, quantity, reagents } }, built once.
local function crafts()
  if byOutput then return byOutput end
  local api = SkillUpForever and SkillUpForever.API
  if not (api and api.Recipes and api.Recipe) then return {} end
  local built = {}
  for _, recipeID in ipairs(api.Recipes(ns.COOKING) or {}) do
    local recipe = api.Recipe(recipeID)
    if recipe and recipe.output and ns.FoodData[recipe.output.itemID] then
      built[recipe.output.itemID] = { recipeID = recipeID, reagents = recipe.reagents,
        quantity = math.max(1, recipe.output.quantity or 1) }
    end
  end
  if next(built) then byOutput = built end
  return built
end

-- The characters who know how to cook it.
function Food.Cooks(itemID, chars)
  local out, craft = {}, crafts()[itemID]
  if craft then
    for _, c in ipairs(chars) do
      if ns.Recipes.Knows(c, craft.recipeID) then out[#out + 1] = c end
    end
  end
  return out
end

-- Where to learn a food you can't cook yet: lines of text, or nil if you can, or if you haven't
-- got cooking and an alt can already make it.
function Food.LearnText(itemID, chars)
  local craft = crafts()[itemID]
  if not craft then return nil end
  local you
  for _, c in ipairs(chars) do if c.you then you = c end end
  if you and ns.Recipes.Knows(you, craft.recipeID) then return nil end
  local cooking = you and you.skills[ns.COOKING]
  if not cooking and #Food.Cooks(itemID, chars) > 0 then return nil end
  if cooking and not ns.Recipes.HasScan(you, ns.COOKING) then
    return { "Open your Cooking window once, so I know if you've learnt it" }
  end

  local api = SkillUpForever.API
  local need = api.RecipeRequirement(craft.recipeID)
  local head = "Recipe not learnt"
  if need and need.skill then
    head = head .. (", needs %d cooking"):format(need.skill)
    if cooking and cooking.level < need.skill then head = head .. (" (you have %d)"):format(cooking.level) end
  end
  local lines = { head }
  if need and need.source == "trainer" then
    lines[2] = "Taught by cooking trainers"
    return lines
  end
  local recipeItem = need and need.recipeItem
  local seller = recipeItem and ns.Sellers.Text(recipeItem)
  if seller then lines[#lines + 1] = "Sold by " .. seller end
  if not seller then
    local from = api.RecipeSources and api.RecipeSources(craft.recipeID)
    local quest, drop
    for _, q in ipairs(from and from.quests or {}) do
      if q.usable ~= false and not quest then quest = q.title end
    end
    for _, d in ipairs(from and from.drops or {}) do
      if not drop or (d.chance or 0) > (drop.chance or 0) then drop = d end
    end
    if quest then lines[#lines + 1] = "From the quest " .. quest end
    if drop then
      lines[#lines + 1] = ("Drops from %s%s"):format(drop.name, drop.zone and ", " .. drop.zone or "")
    elseif from and from.world then
      lines[#lines + 1] = "Drops from monsters in the world"
    end
    if #lines == 1 then lines[2] = "I don't know where it comes from" end
  end
  local price = recipeItem and ns.Prices.Text(recipeItem, chars, you and { { c = you } } or {})
  if price then lines[#lines + 1] = price end
  return lines
end

-- What the ingredients for one cost, or nil if any has no known price. Also the age in days of
-- the oldest auction price used.
local function toCook(itemID)
  local craft = crafts()[itemID]
  if not craft then return nil end
  local total, oldest = 0, 0
  for _, reagent in ipairs(craft.reagents) do
    local each, age = ns.Prices.Each(reagent.itemID)
    if not each then return nil end
    total = total + each * reagent.quantity
    oldest = math.max(oldest, age)
  end
  return total / craft.quantity, oldest
end

-- The cheapest way to get one: { itemID, price, age, cooks, cook }, `cook` when making it is the
-- cheaper way. Nil when there's no price.
function Food.Cost(itemID, chars)
  local cooks = Food.Cooks(itemID, chars)
  local price, age = ns.Prices.Each(itemID)
  local cook = false
  if #cooks > 0 then
    local making, makingAge = toCook(itemID)
    if making and (not price or making < price) then price, age, cook = making, makingAge, true end
  end
  return price and { itemID = itemID, price = price, age = age, cooks = cooks, cook = cook } or nil
end

-- Raises the same stats, each by at least as much.
local function asGood(other, stats)
  for stat, amount in pairs(stats) do
    if (other[stat] or 0) < amount then return false end
  end
  for stat in pairs(other) do
    if not stats[stat] then return false end
  end
  return true
end

-- The level it needs: the game's own answer, or the table's until the game has loaded the item.
function Food.Level(itemID)
  return select(5, C_Item.GetItemInfo(itemID)) or ns.FoodData[itemID].level
end

-- The cheapest food as good as this one that you, or anyone who can eat this one, can eat.
-- It may be this one. Nil when no price is known.
function Food.Cheapest(itemID, chars)
  local food = ns.FoodData[itemID]
  local level = math.max(Food.Level(itemID), UnitLevel("player"))
  local best = Food.Cost(itemID, chars)
  for id, other in pairs(ns.FoodData) do
    if id ~= itemID and asGood(other.stats, food.stats) and Food.Level(id) <= level then
      local cost = Food.Cost(id, chars)
      if cost and (not best or cost.price < best.price
        or (cost.price == best.price and best.itemID ~= itemID and id < best.itemID)) then best = cost end
    end
  end
  return best
end

local ORDER = { "strength", "agility", "stamina", "intellect", "spirit", "attack power", "ranged attack power",
  "spell damage", "healing", "crit rating", "armor", "bonus armor", "mana per 5 sec" }

-- "+40 attack power"
function Food.StatText(itemID)
  local stats, parts = ns.FoodData[itemID].stats, {}
  for _, stat in ipairs(ORDER) do
    -- Attack power food lists ranged as well; once is enough.
    if stats[stat] and not (stat == "ranged attack power" and stats["attack power"] == stats[stat]) then
      parts[#parts + 1] = ("+%d %s"):format(stats[stat], stat)
    end
  end
  return table.concat(parts, ", ")
end

function Food.CookNames(cooks)
  local names = {}
  for _, c in ipairs(cooks) do names[#names + 1] = c.you and "you" or ns.Characters.Coloured(c, true) end
  return table.concat(names, ", ")
end

-- "2s 89c to cook", "3s to buy (2 days old)"
function Food.CostText(cost)
  local old = cost.age > 0 and (" (%d %s old)"):format(cost.age, cost.age == 1 and "day" or "days") or ""
  return ns.Prices.Money(cost.price) .. (cost.cook and " to cook" or " to buy") .. old
end
