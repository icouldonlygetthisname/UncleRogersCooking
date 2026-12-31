-- Prices.lua
--
-- Is the auction house cheaper than the trip to the vendor, and which character pays least there?
-- Auction prices: Auctionator's last scan. Vendor prices: the list price, less 10% for a character
-- who is Honored with the seller's faction.

local ADDON_NAME, ns = ...

local Prices = {}
ns.Prices = Prices

local HONORED = 6
local DISCOUNT = 0.9

-- List prices in copper. One seen at a merchant takes over (Prices.SeeMerchant).
local LIST = {
  [16072] = 10000, [16083] = 10000, [16084] = 10000, -- the skill books
  [6330] = 1200, [13941] = 16000, -- the guide's recipes for food with no buff
  -- Recipes for the food in FoodData.lua.
  [2697] = 400, [2698] = 400, [2699] = 800, [2700] = 400, [2701] = 1600, [2889] = 240, [3678] = 400,
  [3679] = 400, [3680] = 1600, [3681] = 1600, [3682] = 1600, [3683] = 1600, [3734] = 1600, [3735] = 1800,
  [4609] = 1000, [5489] = 1200, [5528] = 800, [6039] = 5000, [6325] = 40, [6326] = 40, [6328] = 400,
  [6368] = 400, [6892] = 250, [12228] = 5000, [12229] = 5000, [12231] = 3000, [12232] = 5000,
  [12233] = 3000, [12240] = 7000, [13939] = 16000, [13940] = 16000, [13945] = 20000, [13946] = 20000,
  [13947] = 20000, [13948] = 20000, [13949] = 20000, [16110] = 12000, [16111] = 12000, [16767] = 3000,
  [17062] = 2200, [18046] = 12000, [21099] = 500, [21219] = 5000,
}

-- QuestieDB gives a seller's faction template; reputation goes by faction.
local FACTION = {
  [12] = 72, [55] = 47, [80] = 69, [875] = 54,   -- Stormwind, Ironforge, Darnassus, Gnomeregan Exiles
  [29] = 76, [68] = 68, [104] = 81, [126] = 530, -- Orgrimmar, Undercity, Thunder Bluff, Darkspear Trolls
  [120] = 21, [69] = 470, [474] = 369,           -- Booty Bay, Ratchet, Gadgetzan
}

function Prices.Faction(template)
  return FACTION[template]
end

-- This character's standing with each of those factions: { [factionID] = 1 to 8 }.
function Prices.Standings()
  local out = {}
  for _, factionID in pairs(FACTION) do
    local data = C_Reputation.GetFactionDataByID(factionID)
    if data then out[factionID] = data.reaction end
  end
  return out
end

local function discounted(list)
  return math.floor(list * DISCOUNT + 0.5)
end

local function listPrice(itemID)
  return ns.db.listPrices[itemID] or LIST[itemID]
end

-- Learn list prices from an open merchant. Returns { [itemID] = what this character pays }.
function Prices.SeeMerchant()
  local paying = {}
  local reaction = UnitReaction("npc", "player")
  for i = 1, GetMerchantNumItems() do
    local itemID, info = GetMerchantItemID(i), C_MerchantFrame.GetItemInfo(i)
    if itemID and info and not info.hasExtendedCost and info.price > 0 then
      local each = info.price / math.max(1, info.stackCount)
      paying[itemID] = each
      if ns.Recipes.Teaches(itemID) or ns.Guide.Get().materials[itemID] then
        if reaction and reaction < HONORED then
          ns.db.listPrices[itemID] = each
        elseif reaction and not listPrice(itemID) then
          ns.db.listPrices[itemID] = math.floor(each / DISCOUNT + 0.5)
        end
      end
    end
  end
  return paying
end

-- Lowest price at the last scan, and how many days ago that was. Nil if never seen.
function Prices.Auction(itemID)
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if not (api and api.GetAuctionPriceByItemID) then return nil end
  local ok, price = pcall(api.GetAuctionPriceByItemID, ADDON_NAME, itemID)
  if not (ok and price) then return nil end
  local gotAge, age = pcall(api.GetAuctionAgeByItemID, ADDON_NAME, itemID)
  return price, gotAge and age or nil
end

-- Ask for the items' details early: the bind type below is unknown until the client has them.
function Prices.Preload()
  for itemID in pairs(LIST) do C_Item.RequestLoadItemDataByID(itemID) end
end

-- The least one of an item costs at the auction house or a vendor, and the auction price's age in
-- days (0 for a vendor's). SkillUp Forever records what vendors charge, but not in its API.
function Prices.Each(itemID)
  local auction, age = Prices.Auction(itemID)
  local seen = SkillUpForeverDB and SkillUpForeverDB.vendor
  local vendor = ns.db.listPrices[itemID] or (type(seen) == "table" and seen[itemID]) or nil
  if type(vendor) ~= "number" or vendor <= 0 then vendor = nil end
  if vendor and (not auction or vendor <= auction) then return vendor, 0 end
  if auction then return auction, age or 0 end
end

-- Bind on pickup can't be posted, so only the character who needs it can buy it.
local function bindsOnPickup(itemID)
  return select(14, C_Item.GetItemInfo(itemID)) == Enum.ItemBind.OnAcquire
end

-- { list, best, buyer, seller }: buyer and seller only when someone gets the discount.
-- `people` are the entries who need it. Anyone may buy for them unless it binds on pickup.
function Prices.Vendor(itemID, chars, people)
  local list = listPrice(itemID)
  local sellers = ns.Sellers.List(itemID)
  if not (list and #sellers > 0) then return nil end
  local buyers = chars
  if bindsOnPickup(itemID) then
    buyers = {}
    for _, p in ipairs(people) do buyers[#buyers + 1] = p.c end
  end
  local buyer, seller
  for _, c in ipairs(buyers) do
    -- You first: no need to log over.
    if not buyer or (c.you and not buyer.you) then
      for _, s in ipairs(sellers) do
        if s.faction and (c.standings and c.standings[s.faction] or 0) >= HONORED then
          buyer, seller = c, s
          break
        end
      end
    end
  end
  return { list = list, best = buyer and discounted(list) or list, buyer = buyer, seller = seller }
end

-- "1g 5s 26c"
function Prices.Money(copper)
  copper = math.floor(copper + 0.5)
  local parts = {}
  local gold, silver, rest = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  if gold > 0 then parts[#parts + 1] = gold .. "g" end
  if silver > 0 then parts[#parts + 1] = silver .. "s" end
  if rest > 0 or #parts == 0 then parts[#parts + 1] = rest .. "c" end
  return table.concat(parts, " ")
end

local GREEN, GOLD = "|cff40ff40", "|cffffd100"

-- One line comparing the two, or nil when neither price is known.
function Prices.Text(itemID, chars, people)
  local money = Prices.Money
  local auction, age = Prices.Auction(itemID)
  local vendor = Prices.Vendor(itemID, chars, people)
  local ah = auction and ("AH %s%s"):format(money(auction),
    age and age > 0 and (" (%d %s old)"):format(age, age == 1 and "day" or "days") or "")
  if not vendor then return ah end
  local shop = "Vendor " .. money(vendor.best)
  if vendor.buyer then
    shop = shop .. (" if %s from %s"):format(
      vendor.buyer.you and "you buy" or ns.Characters.Coloured(vendor.buyer, true) .. " buys", vendor.seller.name)
  elseif vendor.list >= 1000 then
    shop = shop .. (" (%s if Honored)"):format(money(discounted(vendor.list)))
  end
  if not ah then return shop .. ", no AH price yet" end
  local extra = auction - vendor.best
  local verdict
  if extra <= 0 then
    verdict = GREEN .. (extra == 0 and "same at the AH, skip the trip" or ("AH saves %s"):format(money(-extra))) .. "|r"
  else
    verdict = GOLD .. ("vendor saves %s"):format(money(extra)) .. "|r"
  end
  return ("%s. %s, %s"):format(verdict, ah, shop)
end

-- At a merchant charging this character `paying`: a cheaper way to get it, or nil.
function Prices.Cheaper(itemID, paying, chars, people)
  local auction = Prices.Auction(itemID)
  local vendor = Prices.Vendor(itemID, chars, people)
  local best = vendor and vendor.buyer and not vendor.buyer.you and vendor.best
  if auction and auction < paying and not (best and best < auction) then
    return ("AH had it for %s"):format(Prices.Money(auction))
  elseif best and best < paying then
    return ("%s pays %s from %s"):format(ns.Characters.Coloured(vendor.buyer), Prices.Money(best), vendor.seller.name)
  end
end
