-- Tooltip.lua
--
-- Recipe items and skill books: who to send it to, who knows it, who already has one waiting.
-- Fish and other guide materials: which characters still need them for cooking.
-- Food: a cheaper one that does the same, who can cook it, and where the recipe
-- is sold if you haven't learnt it.

local _, ns = ...

local GREEN, GOLD, GREY, RED = "|cff40ff40", "|cffffd100", "|cff9d9d9d", "|cffff6060"

local function readable(value)
  return not (issecretvalue and issecretvalue(value))
end

-- Soulbound or bind on pickup: another character can't have this one.
local function cannotSend(data)
  local binding = Enum.TooltipDataItemBinding
  if not (binding and data.lines and readable(data.lines)) then return false end
  for _, line in ipairs(data.lines) do
    local bonding = line.bonding
    if readable(bonding) and (bonding == binding.Soulbound or bonding == binding.BindOnPickup) then
      return true
    end
  end
  return false
end

-- The text beside one character's name.
function ns.RecipeText(c, itemID, holding, bound)
  local R = ns.Recipes
  local status, skill, underLevel = R.Status(c, itemID)
  if not status then return nil end
  local held = holding[c.name]
  if status == R.KNOWN then
    if not held then return GREY .. "knows it|r", status end
    local spare = held.total > 1 and ("%d spares"):format(held.total) or "a spare"
    return GREY .. "knows it, |r" .. GOLD .. ("has %s (%s)|r"):format(spare, ns.Characters.Where(held)), status
  end
  local t = R.Teaches(itemID)
  if held then
    return GOLD .. ("has %s (%s)|r"):format(held.total > 1 and held.total or "one", ns.Characters.Where(held)), "holding"
  end
  if status == R.LOW then
    if underLevel then return RED .. ("needs level %d (%d)|r"):format(t.level, c.level), status end
    return RED .. ("needs %d skill (%d)|r"):format(t.skill, skill), status
  end
  if status == R.UNSURE then return GREY .. "open their profession window once|r", status end
  if c.you then return GREEN .. "you can learn it|r", status end
  if bound then return GREY .. "can learn it, but it's bound|r", status end
  -- Their level isn't known until they've logged in with this addon.
  if t.level and not c.level then return GREEN .. ("send it if they're level %d|r"):format(t.level), status end
  return GREEN .. "send it to them|r", status
end

local function addRecipe(tooltip, itemID, chars, bound)
  local holding = ns.Characters.Holding(itemID)
  local rows, allKnow = {}, true
  for _, c in ipairs(chars) do
    local text, status = ns.RecipeText(c, itemID, holding, bound)
    if text then
      rows[#rows + 1] = { ns.Characters.Coloured(c), text }
      if status ~= ns.Recipes.KNOWN then allKnow = false end
    end
  end
  tooltip:AddLine(" ")
  if #rows == 0 then
    tooltip:AddLine("Uncle Roger: none of your characters has this profession", 0.6, 0.6, 0.6, true)
  elseif allKnow then
    tooltip:AddLine("Uncle Roger: everyone already knows this. Sell it!", 0.6, 0.6, 0.6, true)
  else
    tooltip:AddLine("Uncle Roger says:", 1, 0.5, 0.1)
    for _, row in ipairs(rows) do tooltip:AddDoubleLine(row[1], row[2]) end
  end
end

local function addMaterial(tooltip, itemID, material, chars)
  local holding
  for _, c in ipairs(chars) do
    local need = ns.Needs.Material(c, material)
    if need then
      if not holding then
        holding = ns.Characters.Holding(itemID)
        tooltip:AddLine(" ")
        tooltip:AddLine(material.quest and "Uncle Roger: needed for Artisan Cooking"
          or ("Uncle Roger: needed for cooking to %d"):format(material.untilSkill), 1, 0.5, 0.1)
      end
      local held = holding[c.name]
      local amount = material.quest and tostring(need.count) or ("up to %d"):format(need.count)
      tooltip:AddDoubleLine(ns.Characters.Coloured(c),
        ("%s%s|r %s(has %d)|r"):format(GREEN, amount, GREY, held and held.total or 0))
    end
  end
end

local function addFood(tooltip, itemID, chars)
  local F = ns.Food
  local cooks = F.Cooks(itemID, chars)
  local best = F.Cheapest(itemID, chars)
  local learn = F.LearnText(itemID, chars)
  if not best and #cooks == 0 and not learn then return end
  local function addLearn(lines)
    for i, line in ipairs(lines or {}) do
      if i == 1 then tooltip:AddLine(line, 1, 0.82, 0) else tooltip:AddLine(line, 1, 1, 1) end
    end
  end
  tooltip:AddLine(" ")
  if best and best.itemID ~= itemID then
    local mine = F.Cost(itemID, chars)
    local name = C_Item.GetItemNameByID(best.itemID) or ns.FoodData[best.itemID].name
    tooltip:AddLine(mine and "Uncle Roger: haiyaa, too expensive! Eat this instead:"
      or "Uncle Roger: no price for this one. Cheapest I know:", 1, 0.5, 0.1)
    tooltip:AddDoubleLine(name, GREEN .. F.CostText(best) .. "|r")
    tooltip:AddLine(F.StatText(best.itemID) .. (", from level %d"):format(F.Level(best.itemID)), 1, 1, 1)
    if #best.cooks > 0 then tooltip:AddLine("Can cook it: " .. F.CookNames(best.cooks), 1, 1, 1) end
    addLearn(F.LearnText(best.itemID, chars))
    -- This one's auction price is left out: Auctionator already puts it in the tooltip.
    local toCook = mine and mine.cook
    if toCook or #cooks > 0 or learn then tooltip:AddLine(" ") end
    if toCook then
      tooltip:AddDoubleLine("This one", RED .. F.CostText(mine) .. "|r")
    elseif #cooks > 0 or learn then
      tooltip:AddLine("This one:", 1, 1, 1)
    end
  elseif best then
    tooltip:AddLine(("Uncle Roger: fuiyoh, cheapest for %s!"):format(F.StatText(itemID)), 1, 0.5, 0.1)
    if best.cook then tooltip:AddDoubleLine("This one", GREEN .. F.CostText(best) .. "|r") end
  else
    tooltip:AddLine("Uncle Roger says:", 1, 0.5, 0.1)
  end
  if #cooks > 0 then tooltip:AddLine("Can cook this one: " .. F.CookNames(cooks), 1, 1, 1) end
  addLearn(learn)
end

local function onItemTooltip(tooltip, data)
  if not (ns.db and data) then return end
  local itemID = data.id
  -- Midnight: tooltip data can be secret; leave those alone.
  if not readable(itemID) or type(itemID) ~= "number" then return end
  if ns.Recipes.Teaches(itemID) then
    addRecipe(tooltip, itemID, ns.Characters.List(), cannotSend(data))
    return
  end
  local material = ns.Guide.Get().materials[itemID]
  if material then addMaterial(tooltip, itemID, material, ns.Characters.List()) end
  if ns.FoodData[itemID] then addFood(tooltip, itemID, ns.Characters.List()) end
end

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, onItemTooltip)
