-- Travel.lua
--
-- Clicking a line in /roger: a Shortest Path Forever journey to the closest seller, or to the
-- closest place you have caught that fish yourself. A map pin when Shortest Path isn't there.

local _, ns = ...

local Travel = {}
ns.Travel = Travel

local OWNER = "Uncle Roger's Cooking"
local ESTIMATE_LIMIT = 12 -- Shortest Path estimates per click; about 2.5 ms each when cold

-- Fish spots already in the user's FishingSpots addon, for fish not in the catch log yet.
local KNOWN_SPOTS = {
  [8365] = { -- Raw Mithril Head Trout
    { map = 1445, x = 0.5995, y = 0.3454, name = "inland pond" },
    { map = 1443, x = 0.2147, y = 0.7418, name = "Mithril Head Trout" },
  },
}

local function gatherMate()
  local ace = LibStub and LibStub("AceAddon-3.0", true)
  local gm = ace and ace:GetAddon("GatherMate2", true)
  if gm and gm.DecodeLoc and gm.GetNameForNode then return gm end
end

-- Every kind of fishing pool GatherMate2 has recorded, by name: { name, places }. The user's
-- GatherMate2 records a pool on mouse over as well as when it's fished, for all characters.
function Travel.Pools()
  local gm = gatherMate()
  if not gm then return {} end
  local byName, out = {}, {}
  for map, nodes in pairs(GatherMate2FishDB or {}) do
    if C_Map.GetMapInfo(map) then
      for coord, nodeID in pairs(nodes) do
        local name = gm:GetNameForNode("Fishing", nodeID)
        if name then
          if not byName[name] then
            byName[name] = { name = name, places = {} }
            out[#out + 1] = byName[name]
          end
          local x, y = gm:DecodeLoc(coord)
          table.insert(byName[name].places, { map = map, x = x, y = y, name = name })
        end
      end
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

-- Where your characters have caught this fish: FishingSpots logs every catch by place, with the
-- average position you stood at.
function Travel.FishPlaces(itemID)
  local out = {}
  local stats = FishingSpotsDB and FishingSpotsDB.stats
  for _, rec in pairs(stats and stats.loot or {}) do
    if rec.items and rec.items[itemID] and rec.map and (rec.n or 0) > 0 then
      local name = rec.sub ~= "" and rec.sub or rec.zone
      out[#out + 1] = { map = rec.map, x = rec.sx / rec.n / 100, y = rec.sy / rec.n / 100, name = name }
    end
  end
  if #out > 0 then return out, true end
  return KNOWN_SPOTS[itemID] or out, false
end

local function sellerPlaces(itemID)
  local out = {}
  for _, s in ipairs(ns.Sellers.List(itemID)) do
    out[#out + 1] = { map = s.map, x = s.x / 100, y = s.y / 100, name = s.name }
  end
  return out
end

-- Everywhere to get an item, and whether those are places to fish.
function Travel.Places(itemID)
  local sellers = sellerPlaces(itemID)
  if #sellers > 0 then return sellers, false end
  return (Travel.FishPlaces(itemID)), true
end

local function worldPos(map, x, y)
  local ok, continent, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
  if ok and continent and pos then return continent, pos:GetXY() end
end

-- Yards from the player, very far on another continent or when the client won't say.
local function distances(places)
  local map = C_Map.GetBestMapForUnit("player")
  local pos = map and C_Map.GetPlayerMapPosition(map, "player")
  local continent, px, py
  if pos then continent, px, py = worldPos(map, pos:GetXY()) end
  local out = {}
  for _, place in ipairs(places) do
    local c, x, y = worldPos(place.map, place.x, place.y)
    out[place] = continent and c == continent and math.sqrt((x - px) ^ 2 + (y - py) ^ 2) or 1e9
  end
  return out
end

-- The quickest place by Shortest Path's travel time, and the seconds; else the nearest.
local function closest(api, places)
  local yards, sorted = distances(places), {}
  for i, place in ipairs(places) do sorted[i] = place end
  table.sort(sorted, function(a, b) return yards[a] < yards[b] end)
  local best, bestSeconds = sorted[1], nil
  for i = 1, api and math.min(#sorted, ESTIMATE_LIMIT) or 0 do
    local p = sorted[i]
    local ok, seconds = pcall(api.Estimate, "player", nil, nil, p.map, p.x, p.y)
    if ok and type(seconds) == "number" and (not bestSeconds or seconds < bestSeconds) then
      best, bestSeconds = p, seconds
    end
  end
  return best, bestSeconds
end

function Travel.Go(itemName, places, fishing)
  if #places == 0 then
    ns.Say(("Haiyaa, no known place for %s yet. Fishing Spots remembers where you catch things, so it'll learn."):format(itemName))
    return
  end
  if InCombatLockdown() then
    ns.Say("can't start a journey in combat.")
    return
  end
  local api = ShortestPathForever and ShortestPathForever.API
  local best, seconds = closest(api, places)
  local info = C_Map.GetMapInfo(best.map)
  local where = ("%s, %s"):format(best.name, info and info.name or "?")
  if api then
    local title = (fishing and "Fish: " or "Buy: ") .. itemName
    local ok, started = pcall(api.Navigate, OWNER, best.map, best.x, best.y, title)
    if not (ok and started) then
      ns.Say("Shortest Path couldn't start the journey. Check that journeys are on in /path.")
      return
    end
    local eta = seconds and (", about %d min"):format(math.max(1, math.floor(seconds / 60 + 0.5))) or ""
    ns.Say(("%s: off to %s%s."):format(itemName, where, eta))
  else
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(best.map, best.x, best.y))
    C_SuperTrack.SetSuperTrackedUserWaypoint(true)
    ns.Say(("%s: map pin at %s."):format(itemName, where))
  end
end
