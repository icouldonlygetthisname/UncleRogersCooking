-- Recipes.lua
--
-- What a recipe item or skill book teaches, and where each character stands with it. Works for
-- every profession: SkillUp Forever knows which item teaches which recipe, and remembers the
-- recipes each character has learned.

local _, ns = ...

local Recipes = {}
ns.Recipes = Recipes

-- Books that raise the skill cap from 150 to 225. They aren't recipes, so SkillUp Forever's
-- recipe list hasn't got them. Skill and level come from its rank data (ns.RankBooks).
Recipes.BOOKS = {
  [16072] = { name = "Expert Cookbook", line = ns.COOKING, skill = 125, cap = 225 },
  [16083] = { name = "Expert Fishing - The Bass and You", line = ns.FISHING, skill = 125, cap = 225, level = 20 },
  [16084] = { name = "Expert First Aid - Under Wraps", line = ns.FIRST_AID, skill = 125, cap = 225 },
}

local LINES = { 164, 165, 171, 185, 186, 197, 202, 333, 129, 356, 182, 393 }

local function skillUp()
  return SkillUpForever and SkillUpForever.API
end

local byItem

-- { [recipe item] = { line, skill, recipeID } }, built once.
local function index()
  if byItem then return byItem end
  local api = skillUp()
  if not (api and api.Recipes and api.RecipeRequirement) then return {} end
  local built = {}
  for _, line in ipairs(LINES) do
    for _, recipeID in ipairs(api.Recipes(line) or {}) do
      local need, why = api.RecipeRequirement(recipeID)
      if why == "loading" then return {} end
      if need and need.recipeItem then
        built[need.recipeItem] = { line = line, skill = need.skill or 0, recipeID = recipeID }
      end
    end
  end
  if next(built) then byItem = built end
  return built
end

function Recipes.Teaches(itemID)
  return Recipes.BOOKS[itemID] or index()[itemID]
end

-- The skill at which a recipe turns grey, nil when not known.
function Recipes.Grey(itemID)
  local recipe = index()[itemID]
  local api = skillUp()
  local bands = recipe and api and api.RecipeSkill and api.RecipeSkill(recipe.recipeID)
  return bands and bands.grey
end

-- SkillUp Forever's key for a character: "First Surname-<server>". Its older keys have no
-- surname, so they never match a full name.
local function skillUpKey(name)
  local api = skillUp()
  for _, key in ipairs(api and api.Characters and api.Characters() or {}) do
    if key:match("^(.-)%-") == name then return key end
  end
end

function Recipes.Knows(c, recipeID)
  local own = ns.db.chars[c.name]
  if own and own.learned and own.learned[recipeID] then return true end
  if c.you and C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(recipeID) then return true end
  local key = skillUpKey(c.name)
  return key ~= nil and skillUp().Knows(key, recipeID) == true
end

-- SkillUp Forever only learns what a character knows when their profession window is open. With
-- not one recipe on record, "hasn't learned it" would be a guess.
local scanned = {}
function Recipes.HasScan(c, line)
  local id = c.name .. ":" .. line
  if scanned[id] then return true end
  local key = skillUpKey(c.name)
  if not key then return false end
  local api = skillUp()
  for _, recipeID in ipairs(api.Recipes(line) or {}) do
    if api.Knows(key, recipeID) then
      scanned[id] = true
      return true
    end
  end
  return false
end

Recipes.KNOWN, Recipes.READY, Recipes.LOW, Recipes.UNSURE = "known", "ready", "low", "unsure"

-- Where a character stands with a recipe item or book: a status and their skill, or nil when
-- they haven't got the profession. LOW also covers a character under the book's level, and
-- then the third result is true.
function Recipes.Status(c, itemID)
  local t = Recipes.Teaches(itemID)
  local skill = t and c.skills[t.line]
  if not skill then return nil end
  if t.cap then
    if skill.max >= t.cap then return Recipes.KNOWN, skill.level end
  elseif Recipes.Knows(c, t.recipeID) then
    return Recipes.KNOWN, skill.level
  end
  if skill.level < t.skill then return Recipes.LOW, skill.level end
  if t.level and c.level and c.level < t.level then return Recipes.LOW, skill.level, true end
  if not t.cap and not Recipes.HasScan(c, t.line) then return Recipes.UNSURE, skill.level end
  return Recipes.READY, skill.level
end

function Recipes.NoteLearned(recipeID)
  local c = ns.db.chars[ns.Characters.MyName()]
  if not c or type(recipeID) ~= "number" then return end
  c.learned = c.learned or {}
  c.learned[recipeID] = true
end
