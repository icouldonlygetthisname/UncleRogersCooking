-- Window.lua
--
-- /roger: the buying list. Books, recipes and fish, each with who needs it and where it's sold.

local _, ns = ...

local WIDTH, HEIGHT = 560, 460
local ROW, PRICED_ROW, HEAD = 36, 50, 26
local POOL_ICON = "Interface\\Icons\\Trade_Fishing"

local frame = CreateFrame("Frame", "UncleRogersCookingFrame", UIParent, "BasicFrameTemplateWithInset")
frame:SetSize(WIDTH, HEIGHT)
frame:SetPoint("CENTER")
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", frame.StartMoving)
frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
frame:SetClampedToScreen(true)
frame:Hide()
tinsert(UISpecialFrames, "UncleRogersCookingFrame") -- Escape closes it

frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
frame.title:SetPoint("TOP", 0, -5)
frame.title:SetText("Uncle Roger's Cooking")

local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 12, -30)
scroll:SetPoint("BOTTOMRIGHT", -34, 12)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(WIDTH - 50, 1)
scroll:SetScrollChild(content)

local rows = {}

local function newRow()
  local row = CreateFrame("Button", nil, content)
  row:SetWidth(WIDTH - 50)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(28, 28)
  row.icon:SetPoint("TOPLEFT", 2, -4)
  row.top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.top:SetJustifyH("LEFT")
  row.top:SetWordWrap(false)
  row.bottom = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  row.bottom:SetPoint("TOPLEFT", 36, -19)
  row.bottom:SetPoint("RIGHT", -2, 0)
  row.bottom:SetJustifyH("LEFT")
  row.bottom:SetWordWrap(false)
  row.price = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.price:SetPoint("TOPLEFT", 36, -33)
  row.price:SetPoint("RIGHT", -2, 0)
  row.price:SetJustifyH("LEFT")
  row.price:SetWordWrap(false)
  row:SetScript("OnEnter", function(self)
    if not self.places then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.itemID then GameTooltip:SetItemByID(self.itemID) else GameTooltip:SetText(self.itemName) end
    -- The row's own lines in full, when the window cuts them short.
    if self.bottom:IsTruncated() then GameTooltip:AddLine(self.bottom:GetText(), 1, 1, 1, true) end
    if self.price:IsTruncated() then GameTooltip:AddLine(self.price:GetText(), 1, 1, 1, true) end
    if #self.places > 0 then
      GameTooltip:AddLine(self.fishing and "Click to go to the closest spot" or "Click to go to the closest seller", 0.4, 0.8, 1)
    end
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", GameTooltip_Hide)
  -- Click travels. Shift-click puts a link in chat, or the name in the auction house search.
  row:SetScript("OnClick", function(self)
    if not self.places then return end
    if IsModifiedClick() then
      local _, link = C_Item.GetItemInfo(self.itemID or 0)
      if link then HandleModifiedItemClick(link) end
    else
      ns.Travel.Go(self.itemName, self.places, self.fishing)
    end
  end)
  return row
end

local used, y = 0, 0

local function addRow(height)
  used = used + 1
  local row = rows[used] or newRow()
  rows[used] = row
  row:SetHeight(height)
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", 0, -y)
  row.top:ClearAllPoints()
  row:Show()
  y = y + height
  return row
end

local function addText(text, font)
  local row = addRow(HEAD)
  row.itemID, row.places = nil, nil
  row.icon:Hide()
  row.top:SetFontObject(font)
  row.top:SetPoint("LEFT", 2, -2)
  row.top:SetPoint("RIGHT", -2, -2)
  row.top:SetText(text)
  row.bottom:SetText("")
  row.price:SetText("")
end

local function addItem(entry, amount, people, extra, price)
  local row = addRow(price and PRICED_ROW or ROW)
  row.itemID, row.itemName = entry.itemID, entry.name
  if entry.places then
    row.places, row.fishing = entry.places, true
  else
    row.places, row.fishing = ns.Travel.Places(entry.itemID)
  end
  row.icon:SetTexture(entry.itemID and C_Item.GetItemIconByID(entry.itemID) or POOL_ICON)
  row.icon:Show()
  row.top:SetFontObject("GameFontHighlight")
  row.top:SetPoint("TOPLEFT", 36, -4)
  row.top:SetPoint("RIGHT", -2, 0)
  row.top:SetText(("%s  |cffffd100%s|r"):format(entry.name, amount))
  row.bottom:SetText(people .. (extra and ("  |cff9d9d9d- " .. extra .. "|r") or ""))
  row.price:SetText(price or "")
end

local function teachingPeople(entry)
  local names = {}
  for _, p in ipairs(entry.people) do
    local text = ns.Characters.Coloured(p.c, true)
    if entry.holding[p.c.name] then
      text = text .. " (has it)"
    elseif p.underLevel then
      text = text .. (" (at level %d)"):format(entry.teaches.level)
    elseif p.ready and entry.teaches.level and not p.c.level then
      text = text .. (" (if level %d)"):format(entry.teaches.level)
    elseif not p.ready then
      text = text .. (" (at %d)"):format(entry.teaches.skill)
    end
    names[#names + 1] = text
  end
  return table.concat(names, ", ")
end

local function spareText(entry)
  local parts = {}
  for _, s in ipairs(entry.spares) do
    parts[#parts + 1] = ("%s has %s (%s)"):format(ns.Characters.Coloured(s.c, true),
      s.count > 1 and ("%d spares"):format(s.count) or "a spare", ns.Characters.Where(s.held))
  end
  return #parts > 0 and "|cffffd100" .. table.concat(parts, ", ") .. "|r" or nil
end

local function buyText(entry)
  if entry.buy == 0 then return #entry.spares > 0 and "post the spare" or "got enough" end
  if entry.buyNow == entry.buy then return ("buy %d"):format(entry.buy) end
  if entry.buyNow == 0 then return ("%d for later"):format(entry.buy) end
  return ("buy %d, %d for later"):format(entry.buyNow, entry.buy - entry.buyNow)
end

local function addTeaching(title, entries, chars)
  if #entries == 0 then return end
  addText(title, "GameFontNormalLarge")
  for _, entry in ipairs(entries) do
    -- Who has a spare matters more than who sells it.
    addItem(entry, buyText(entry), teachingPeople(entry), spareText(entry) or ns.Sellers.Text(entry.itemID),
      entry.buy > 0 and ns.Prices.Text(entry.itemID, chars, entry.people) or nil)
  end
end

local function addMaterials(entries, chars)
  if #entries == 0 then return end
  addText("Fish and food to save", "GameFontNormalLarge")
  for _, entry in ipairs(entries) do
    local names, held = {}, 0
    for _, p in ipairs(entry.people) do names[#names + 1] = ns.Characters.Coloured(p.c, true) end
    for _, h in pairs(entry.holding) do held = held + h.total end
    local use = entry.quest and "Artisan Cooking quest" or ("cooking to %d"):format(entry.untilSkill)
    local seller = ns.Sellers.Text(entry.itemID)
    addItem(entry, ("%s%d each, you have %d"):format(entry.quest and "" or "up to ", entry.count, held),
      table.concat(names, ", "),
      seller and (use .. ", " .. seller) or use, ns.Prices.Text(entry.itemID, chars, entry.people))
  end
end

local function addPools(pools)
  if #pools == 0 then return end
  addText("Fishing pools you've found", "GameFontNormalLarge")
  for _, pool in ipairs(pools) do
    local zones, seen = {}, {}
    for _, place in ipairs(pool.places) do
      local zone = C_Map.GetMapInfo(place.map).name
      if not seen[zone] then
        seen[zone] = true
        zones[#zones + 1] = zone
      end
    end
    table.sort(zones)
    addItem(pool, ("%d recorded"):format(#pool.places), table.concat(zones, ", "))
  end
end

ns.Window = {}

function ns.Window.Refresh()
  if not frame:IsShown() then return end
  used, y = 0, 0
  local chars = ns.Characters.List()
  local books, recipes, materials = ns.Needs.Books(chars), ns.Needs.Recipes(chars), ns.Needs.Materials(chars)
  if not ns.Guide.Get().found then
    addText("Haiyaa, no Zygor cooking guide! Only books are listed.", "GameFontRedSmall")
  elseif #books + #recipes + #materials == 0 then
    addText("Fuiyoh! Nobody needs anything.", "GameFontNormal")
  end
  addTeaching("Books", books, chars)
  addTeaching("Recipes", recipes, chars)
  addMaterials(materials, chars)
  addPools(ns.Travel.Pools())
  for i = used + 1, #rows do rows[i]:Hide() end
  content:SetHeight(math.max(1, y))
end

frame:SetScript("OnShow", ns.Window.Refresh)

function ns.Window.Toggle()
  frame:SetShown(not frame:IsShown())
end

function UncleRogersCooking_OnAddonCompartmentClick()
  ns.Window.Toggle()
end
