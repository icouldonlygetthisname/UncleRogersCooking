-- Characters.lua
--
-- Who your characters are, their profession skills, and what they hold.
-- Skills: our own record first (written on every login and skill-up), else the copy Zygor
-- keeps for each character, so alts count before they've logged in with this addon.
-- Items: Syndicator (Baganator's data).

local _, ns = ...

ns.COOKING, ns.FISHING, ns.FIRST_AID = 185, 356, 129

local Characters = {}
ns.Characters = Characters

-- "First Surname": Forever names carry a surname, and Zygor, SkillUp Forever and Syndicator
-- all file characters under the full name.
function Characters.MyName()
  local name, surname = UnitName("player")
  if type(surname) == "string" and surname ~= "" then
    return name .. (CHARACTERNAME_SURNAME_SEPARATOR or " ") .. surname
  end
  return name
end

function Characters.Record()
  local skills = {}
  -- pairs, not ipairs: a missing profession leaves a hole in the list.
  for _, index in pairs({ GetProfessions() }) do
    local _, _, level, max, _, _, line = GetProfessionInfo(index)
    if line and level and max then skills[line] = { level = level, max = max } end
  end
  -- Skill lines can arrive empty at login; that isn't every profession dropped.
  if not next(skills) then return end
  local _, class = UnitClass("player")
  local me = Characters.MyName()
  local db = ns.db.chars
  db[me] = db[me] or { learned = {} }
  local c = db[me]
  c.skills, c.class, c.level, c.seen = skills, class, UnitLevel("player"), time()
  c.standings = ns.Prices.Standings()
end

local function syndicatorDetails()
  local out = {}
  local api = Syndicator and Syndicator.API
  if not (api and api.IsReady and api.IsReady()) then return out end
  for _, key in ipairs(api.GetAllCharacters()) do
    local data = api.GetCharacter(key)
    if data and data.details and data.details.character then
      out[data.details.character] = data.details
    end
  end
  return out
end

local function zygorSkills(saved)
  local skills = {}
  for _, skill in pairs(saved.SkillsKnown or {}) do
    if type(skill) == "table" and skill.active and skill.skillID then
      skills[skill.skillID] = { level = skill.level or 0, max = skill.max or 0 }
    end
  end
  return skills
end

-- Every character you can post to, you included: { name, you, class, level, skills, standings }, by name.
-- `level` and `standings` are nil until the character has logged in with this addon.
function Characters.List()
  local me = Characters.MyName()
  local details = syndicatorDetails()
  local mine = details[me]
  local byName = {}

  local zygor = ZygorGuidesViewerClassicSettings and ZygorGuidesViewerClassicSettings.char
  for name, saved in pairs(zygor or {}) do
    if type(saved) == "table" then byName[name] = { name = name, skills = zygorSkills(saved) } end
  end
  for name, c in pairs(ns.db.chars) do
    byName[name] = { name = name, skills = c.skills or {}, class = c.class, level = c.level,
      standings = c.standings }
  end

  local list = {}
  for name, c in pairs(byName) do
    local d = details[name]
    c.you = name == me or nil
    c.class = c.class or (d and d.className)
    -- Mail doesn't cross factions or rulesets.
    local reachable = not (d and mine)
      or (d.faction == mine.faction and d.realmNormalized == mine.realmNormalized)
    if next(c.skills) and (c.you or reachable) then list[#list + 1] = c end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  -- First names for the window, where space is tight; the full name if two share one.
  local shared = {}
  for _, c in ipairs(list) do
    c.short = c.name:match("^%S+")
    shared[c.short] = (shared[c.short] or 0) + 1
  end
  for _, c in ipairs(list) do
    if shared[c.short] > 1 then c.short = c.name end
  end
  return list
end

-- { [character name] = { bags, bank, mail, total } } for one item.
function Characters.Holding(itemID)
  local out = {}
  local api = Syndicator and Syndicator.API
  if not (api and api.IsReady and api.IsReady()) then return out end
  local info = api.GetInventoryInfoByItemID(itemID, true, true)
  for _, c in ipairs(info and info.characters or {}) do
    local total = c.bags + c.bank + c.mail
    if total > 0 then
      out[c.character] = { bags = c.bags, bank = c.bank, mail = c.mail, total = total }
    end
  end
  return out
end

-- "bags, bank"
function Characters.Where(held)
  local places = {}
  for _, place in ipairs({ "bags", "bank", "mail" }) do
    if held[place] > 0 then places[#places + 1] = place end
  end
  return table.concat(places, ", ")
end

function Characters.Coloured(c, short)
  local name = short and c.short or c.name
  local colour = c.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
  return colour and colour:WrapTextInColorCode(name) or name
end
