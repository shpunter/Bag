-- The vendor's own "sell all junk" button sells the trash together with the grey
-- items, after the game's usual question. It never sells a protected item.
local ADDON, ns = ...
-- from the file loaded before this one
local TRASH, PROTECTED, FindItem = ns.TRASH, ns.PROTECTED, ns.FindItem

local SELL_DELAY = 0.15   -- seconds between two items, to not flood the server
local SELL_JUNK = MerchantSellAllJunkButton

local function VendorOpen()
    return MerchantFrame:IsShown() and MerchantFrame.selectedTab == 1
end

-- a bag can be left out of selling junk in its menu
local function SellsJunk(bag)
    if bag == Enum.BagIndex.Backpack then return not C_Container.GetBackpackSellJunkDisabled() end
    return not C_Container.GetBagSlotFlag(bag, Enum.BagSlotFlags.ExcludeJunkSell)
end

-- what the game itself counts as junk
local function IsGrey(bag, slot)
    local info = C_Container.GetContainerItemInfo(bag, slot)
    return info ~= nil and info.quality == Enum.ItemQuality.Poor and not info.hasNoValue
        and SellsJunk(bag)
end

-- marked as trash, or junk for the game and not protected
local function IsTrash(bag, slot, guid)
    local mark = BagTrashMarks[guid]
    return mark == TRASH or (mark ~= PROTECTED and IsGrey(bag, slot))
end

-- the game only looks for grey items, also protected ones
local function UpdateSellButton()
    if not MerchantFrame:IsShown() then return end
    local any = FindItem(IsTrash)
    SELL_JUNK.Icon:SetDesaturated(not any)
    SELL_JUNK:SetEnabled(any)
end
hooksecurefunc("MerchantFrame_Update", UpdateSellButton)

local ticker
local function StopSelling()
    if ticker then ticker:Cancel() end
    ticker = nil
end

-- One item at a time, each tried once per click. The bags are searched anew for
-- every item, so one that moved or changed its mark meanwhile is handled right.
local function SellTrash(withGrey)
    StopSelling()
    local tried = {}
    local function SellNext()
        -- without a vendor the same call would use or equip the item
        if not VendorOpen() or SpellIsTargeting() then
            StopSelling()
            return
        end
        local found = FindItem(function(bag, slot, guid)
            if tried[guid] then return false end
            if withGrey then
                if not IsTrash(bag, slot, guid) then return false end
            elseif BagTrashMarks[guid] ~= TRASH then
                return false
            end
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if not info or info.isLocked or info.hasNoValue then return false end
            tried[guid] = true
            C_Container.UseContainerItem(bag, slot)
            return true
        end)
        if not found then StopSelling() end
    end
    ticker = C_Timer.NewTicker(SELL_DELAY, SellNext)
    SellNext()
end

-- The game sells all grey items at once and can't leave one out. When one of them
-- is protected, the others are sold one by one instead.
local function SellConfirmed()
    local protectedGrey = FindItem(function(bag, slot, guid)
        return BagTrashMarks[guid] == PROTECTED and IsGrey(bag, slot)
    end)
    if not protectedGrey and C_MerchantFrame.GetNumJunkItems() > 0 then
        MerchantFrame_OnSellAllJunkButtonConfirmed()
    end
    SellTrash(protectedGrey)
end

-- the game's own question, only with our answer to Yes
local question = { text = SELL_ALL_JUNK_ITEMS_POPUP, callback = SellConfirmed }
SELL_JUNK:SetScript("OnClick", function()
    GameTooltip:Hide()
    StaticPopup_ShowCustomGenericConfirmation(question)
end)

-- shared with the other Bag files
ns.IsTrash          = IsTrash
ns.UpdateSellButton = UpdateSellButton
ns.StopSelling      = StopSelling
