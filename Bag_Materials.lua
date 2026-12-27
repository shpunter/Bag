-- Bag and bank slots: every material an item may disenchant into, one below the other
-- on the slot, likeliest first, each a small icon and its chance. The item's tooltip
-- has their names and how many as well. That comes from the Auction Magic addon: its
-- table, corrected by what your own disenchants gave. Without it nothing is shown.
-- Bag.lua says when to redraw.
local ADDON, ns = ...
-- from the files loaded before this one
local BAG_FRAMES = ns.BAG_FRAMES

local ROOM = 34        -- height of a slot, inside its border
local MAX_LINE = 14    -- height of a line; less if there are more than fit

local BANK_PANEL = BankFrame and BankFrame.BankPanel

local marks = {}   -- slot button -> list of lines { icon, text }

local function Line(button, i)
    local lines = marks[button]
    if not lines then
        lines = {}
        marks[button] = lines
    end
    local line = lines[i]
    if not line then
        line = {
            icon = button:CreateTexture(nil, "OVERLAY", nil, 1),   -- over the quality border
            text = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall"),
        }
        line.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        line.text:SetDrawLayer("OVERLAY", 2)
        line.text:SetPoint("LEFT", line.icon, "RIGHT", 1, 0)
        lines[i] = line
    end
    return line
end

local FONT = NumberFontNormalSmall:GetFont()

local function ChanceText(chance)
    return chance < 1 and "<1%" or math.floor(chance + 0.5) .. "%"
end

-- The game hands its slot buttons out anew, so lines not needed now are hidden.
local function Paint(button, bag, slot)
    local info = bag and slot and C_Container.GetContainerItemInfo(bag, slot)
    -- not a .toc dependency: the game splits those at spaces, and that folder has one
    local outcomes = info and AuctionMagic_Disenchant and AuctionMagic_Disenchant(info.hyperlink) or {}
    local count = #outcomes
    local height = math.min(MAX_LINE, math.floor(ROOM / math.max(count, 1)))
    for i, outcome in ipairs(outcomes) do
        local line = Line(button, i)
        line.icon:SetTexture(C_Item.GetItemIconByID(outcome[1]))
        line.icon:SetSize(height - 1, height - 1)
        line.icon:SetPoint("BOTTOMLEFT", 2, 2 + (count - i) * height)
        line.text:SetFont(FONT, math.min(height, 11), "OUTLINE")
        line.text:SetText(ChanceText(outcome[4]))
        line.icon:Show()
        line.text:Show()
    end
    local lines = marks[button] or {}
    for i = count + 1, #lines do
        lines[i].icon:Hide()
        lines[i].text:Hide()
    end
end

local function Refresh()
    for _, frame in ipairs(BAG_FRAMES) do
        if frame:IsVisible() then
            for _, button in frame:EnumerateValidItems() do
                Paint(button, button:GetBagID(), button:GetID())
            end
        end
    end
    if BANK_PANEL and BANK_PANEL:IsVisible() then
        for button in BANK_PANEL:EnumerateValidItems() do
            Paint(button, button:GetBankTabID(), button:GetContainerSlotID())
        end
    end
end

-- the tooltip of an item in a bag or bank slot
TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
    if tooltip ~= GameTooltip or not AuctionMagic_AddDisenchantTooltip then return end
    local owner = tooltip:GetOwner()
    if not owner then return end
    local bag, slot
    if owner.GetBankTabID then
        bag, slot = owner:GetBankTabID(), owner:GetContainerSlotID()
    elseif owner.GetBagID then
        bag, slot = owner:GetBagID(), owner:GetID()
    end
    local info = bag and slot and C_Container.GetContainerItemInfo(bag, slot)
    -- the buttons of the bags themselves have a bag too, but show another item
    local shown = data and data.id
    if info and not (issecretvalue and issecretvalue(shown)) and info.itemID == shown then
        AuctionMagic_AddDisenchantTooltip(tooltip, { info.hyperlink })
    end
end)

-- shared with the other Bag files
ns.BANK_PANEL       = BANK_PANEL
ns.RefreshMaterials = Refresh
