-- Core.lua
--
-- Events: keep this character's record current, a reminder at login, and a shout when a merchant
-- sells something an alt needs.

local ADDON_NAME, ns = ...

local LOGIN_DELAY = 8 -- seconds: Syndicator and the skill lines need a moment

function ns.Say(text)
  print("|cffff8019Uncle Roger:|r " .. text)
end

local function readyNames(entry)
  local names = {}
  for _, p in ipairs(entry.people) do
    if p.ready and not entry.holding[p.c.name] then
      local level = not p.c.level and entry.teaches.level
      names[#names + 1] = ns.Characters.Coloured(p.c) .. (level and (" (if level %d)"):format(level) or "")
    end
  end
  return table.concat(names, ", ")
end

local function remindBooks()
  local parts = {}
  for _, entry in ipairs(ns.Needs.Books(ns.Characters.List())) do
    if entry.buyNow > 0 then
      parts[#parts + 1] = ("%s for %s"):format(entry.name, readyNames(entry))
    end
  end
  if #parts > 0 then ns.Say("Haiyaa, buy " .. table.concat(parts, "; ") .. ". See /roger") end
end

local function checkMerchant()
  local paying = ns.Prices.SeeMerchant()
  local chars = ns.Characters.List()
  for _, entry in ipairs(ns.Needs.ReadyToBuy(chars)) do
    local price = paying[entry.itemID]
    if price then
      local _, link = C_Item.GetItemInfo(entry.itemID)
      local cheaper = ns.Prices.Cheaper(entry.itemID, price, chars, entry.people)
      ns.Say(("Fuiyoh! Sold here: %s for %s, %s%s"):format(link or entry.name, readyNames(entry),
        ns.Prices.Money(price), cheaper and (". Haiyaa, " .. cheaper) or ""))
    end
  end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 ~= ADDON_NAME then return end
    UncleRogersCookingDB = UncleRogersCookingDB or {}
    ns.db = UncleRogersCookingDB
    ns.db.chars = ns.db.chars or {}
    ns.db.listPrices = ns.db.listPrices or {}
    events:UnregisterEvent("ADDON_LOADED")
    for _, name in ipairs({ "PLAYER_LOGIN", "SKILL_LINES_CHANGED", "PLAYER_LEVEL_UP", "NEW_RECIPE_LEARNED",
      "MERCHANT_SHOW", "BAG_UPDATE_DELAYED", "AUCTION_HOUSE_CLOSED" }) do
      events:RegisterEvent(name)
    end
  elseif event == "PLAYER_LOGIN" then
    ns.Prices.Preload()
    ns.Characters.Record()
    C_Timer.After(LOGIN_DELAY, function()
      ns.Characters.Record()
      remindBooks()
    end)
  elseif event == "MERCHANT_SHOW" then
    checkMerchant()
  elseif event == "BAG_UPDATE_DELAYED" or event == "AUCTION_HOUSE_CLOSED" then
    ns.Window.Refresh()
  else
    if event == "NEW_RECIPE_LEARNED" then ns.Recipes.NoteLearned(arg1) end
    ns.Characters.Record()
    ns.Window.Refresh()
  end
end)

SLASH_UNCLEROGERSCOOKING1 = "/roger"
SLASH_UNCLEROGERSCOOKING2 = "/uncleroger"
SlashCmdList.UNCLEROGERSCOOKING = ns.Window.Toggle
