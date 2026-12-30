-- Sellers.lua
--
-- Where a book or recipe is sold, from QuestieDB. Not from Zygor: some of its coordinates have
-- been wrong, and it names one seller where QuestieDB often has one closer to home.

local ADDON_NAME, ns = ...

local Sellers = {}
ns.Sellers = Sellers

local CONTRACT = 7
local CAPITALS = { [1519] = true, [1537] = true, [1657] = true, [1637] = true, [1638] = true, [1497] = true }

local lib, zoneMap

local function sourceTable(source)
  if type(source) == "table" then return source end
  local chunk = type(source) == "string" and loadstring(source)
  if not chunk then return nil end
  setfenv(chunk, {})
  local ok, value = pcall(chunk)
  return ok and type(value) == "table" and value or nil
end

-- QuestieDB files spawns by area; this turns an area into a map ID (as HandInRoute does).
local function connect()
  if lib then return true end
  if type(GetLibQuestieDB) ~= "function" then return false end
  local ok, got = pcall(GetLibQuestieDB, CONTRACT, ADDON_NAME)
  if not (ok and type(got) == "table" and got.Item and got.Npc) then return false end
  local support = got.Support
  local found, zoneDB = false, nil
  if type(support) == "table" and type(support.Get) == "function" then
    found, zoneDB = pcall(support.Get, "ZoneDB")
  end
  local private = found and type(zoneDB) == "table" and zoneDB.private or {}
  local area = sourceTable(private.areaIdToUiMapId) or {}
  local parent = sourceTable(private.subZoneToParentZone) or {}
  local areaOverride = sourceTable(private.areaIdToUiMapIdOverride) or {}
  local parentOverride = sourceTable(private.subZoneToParentZoneOverride) or {}
  zoneMap = function(id)
    local up = parentOverride[id] or parent[id]
    return areaOverride[id] or area[id] or (up and (areaOverride[up] or area[up]))
  end
  lib = got
  return true
end

local cache = {}

-- Sellers your faction can use: { npc, name, faction, map, zone, x, y, capital }, capital cities first.
function Sellers.List(itemID)
  if cache[itemID] then return cache[itemID] end
  if not connect() then return {} end
  local mine = UnitFactionGroup("player") == "Horde" and "H" or "A"
  local out = {}
  for _, npc in ipairs(lib.Item.vendors(itemID) or {}) do
    local side = lib.Npc.friendlyToFaction(npc)
    if side and side:find(mine, 1, true) then
      for area, points in pairs(lib.Npc.spawns(npc) or {}) do
        local map = zoneMap(area)
        local info = map and C_Map.GetMapInfo(map)
        if info and points[1] then
          out[#out + 1] = { npc = npc, name = lib.Npc.name(npc),
            faction = ns.Prices.Faction(lib.Npc.factionID(npc)), map = map, zone = info.name,
            x = points[1][1], y = points[1][2], capital = CAPITALS[area] or false }
        end
      end
    end
  end
  table.sort(out, function(a, b)
    if a.capital ~= b.capital then return a.capital end
    return a.npc < b.npc
  end)
  cache[itemID] = out
  return out
end

-- "Tansy Puddlefizz, Ironforge 48, 7 (+4 more)", or nil.
function Sellers.Text(itemID)
  local list = Sellers.List(itemID)
  local s = list[1]
  if not s then return nil end
  local text = ("%s, %s %d, %d"):format(s.name, s.zone, math.floor(s.x + 0.5), math.floor(s.y + 0.5))
  if #list > 1 then text = text .. (" (+%d more)"):format(#list - 1) end
  return text
end
