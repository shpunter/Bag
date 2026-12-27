-- On the bag slot selected with KeyboardNavigator, Alt+Enter marks the item as trash and
-- Backspace as protected; the same key again removes the mark. With a mouse,
-- Alt+Shift+click changes the mark to trash, then protected, then none. Grey items
-- are trash without a mark, so they can only be protected or not. The vendor's
-- own "sell all junk" button sells the trash together with the grey items, after
-- the game's usual question. Nothing here or in KeyboardNavigator sells, destroys or
-- disenchants a protected item; what you do with the mouse is not stopped.
local ADDON, ns = ...
-- from the files loaded before this one
local BAG_FRAMES, TRASH, PROTECTED = ns.BAG_FRAMES, ns.TRASH, ns.PROTECTED
local ItemGUID, IsTrash, ForgetGone = ns.ItemGUID, ns.IsTrash, ns.ForgetGone
local UpdateSellButton, StopSelling = ns.UpdateSellButton, ns.StopSelling
local UpdateWindows = ns.UpdateWindows
local BANK_PANEL, RefreshMaterials = ns.BANK_PANEL, ns.RefreshMaterials

local coins, locks = {}, {}   -- [slot button] = texture
local hooked = {}

local function Paint(button)
    local bag, slot = button:GetBagID(), button:GetID()
    local guid = ItemGUID(bag, slot)
    local trash = guid ~= nil and IsTrash(bag, slot, guid)
    local protected = guid ~= nil and BagTrashMarks[guid] == PROTECTED
    local coin, lock = coins[button], locks[button]
    if trash and not coin then
        -- the coin the game puts on grey items at a vendor, in the same place
        coin = button:CreateTexture(nil, "OVERLAY", nil, 6)
        coin:SetAtlas("bags-junkcoin", true)
        coin:SetPoint("TOPLEFT", 1, 0)
        coins[button] = coin
    end
    if protected and not lock then
        lock = button:CreateTexture(nil, "OVERLAY", nil, 7)
        lock:SetTexture("Interface\\PetBattles\\PetBattle-LockIcon")
        lock:SetSize(20, 20)
        lock:SetPoint("TOPLEFT", 0, 0)
        locks[button] = lock
    end
    if coin then coin:SetShown(trash) end
    if lock then lock:SetShown(protected) end
end

-- "mark" is TRASH, PROTECTED or nil
local function SetMark(button, guid, mark)
    BagTrashMarks[guid] = mark
    Paint(button)
    UpdateWindows()   -- trash goes to the main bag, protected items to their window
    UpdateSellButton()
end

-- no mark, trash, protected, no mark; what vendors don't buy is never trash
local function NextMark(button)
    local bag, slot = button:GetBagID(), button:GetID()
    local guid = ItemGUID(bag, slot)
    if not guid then return end
    if BagTrashMarks[guid] == PROTECTED then
        SetMark(button, guid, nil)   -- a grey item is trash again
    elseif IsTrash(bag, slot, guid) then
        SetMark(button, guid, PROTECTED)
    else
        local info = C_Container.GetContainerItemInfo(bag, slot)
        SetMark(button, guid, info and info.hasNoValue and PROTECTED or TRASH)
    end
end

-- KeyboardNavigator calls these two with the selected slot's button. When nothing can be
-- changed, they return the reason.
function BagTrash_ToggleTrash(button)
    local bag, slot = button:GetBagID(), button:GetID()
    local guid = ItemGUID(bag, slot)
    if not guid then return "This slot is empty." end
    local mark = BagTrashMarks[guid]
    if mark == PROTECTED then return "This item is protected. Backspace removes the protection." end
    if mark == TRASH then
        SetMark(button, guid, nil)
        return
    end
    if IsTrash(bag, slot, guid) then return "Grey items are always trash. Backspace protects this one." end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if info and info.hasNoValue then return "Vendors don't buy this item." end
    SetMark(button, guid, TRASH)
end

function BagTrash_ToggleProtected(button)
    local guid = ItemGUID(button:GetBagID(), button:GetID())
    if not guid then return "This slot is empty." end
    local mark = PROTECTED
    if BagTrashMarks[guid] == PROTECTED then mark = nil end
    SetMark(button, guid, mark)
end

-- runs after the game's own click handler
local function SlotClicked(button, mouseButton)
    if mouseButton ~= "LeftButton" or not IsAltKeyDown() or not IsShiftKeyDown()
        or IsControlKeyDown() or CursorHasItem() then
        return
    end
    -- for the game this was a Shift+click, which asks how to split a stack
    if StackSplitFrame:IsShown() and StackSplitFrame.owner == button then
        StackSplitFrame:Hide()
    end
    NextMark(button)
end

-- The game hands its slot buttons out anew, so all of them are painted each time.
local function Refresh()
    UpdateWindows()   -- items may have come or gone
    for _, frame in ipairs(BAG_FRAMES) do
        if frame:IsVisible() then
            for _, button in frame:EnumerateValidItems() do
                if not hooked[button] then
                    hooked[button] = true
                    button:HookScript("OnClick", SlotClicked)
                end
                Paint(button)
            end
        end
    end
    UpdateSellButton()
end

-- Once per frame at most, after the game has finished updating its buttons. The
-- materials on the slots (Bag_Materials.lua) are redrawn each time, the marks and
-- windows only when Queue asked for it.
local waiting, marksToo = false, false
local function QueueMaterials()
    if waiting then return end
    waiting = true
    C_Timer.After(0, function()
        local marks = marksToo
        waiting, marksToo = false, false
        if marks then Refresh() end
        RefreshMaterials()
    end)
end

local function Queue()
    marksToo = true
    QueueMaterials()
end

for _, frame in ipairs(BAG_FRAMES) do frame:HookScript("OnShow", Queue) end
-- the bank has no marks, only materials
if BANK_PANEL then
    BANK_PANEL:HookScript("OnShow", QueueMaterials)
    EventRegistry:RegisterCallback("BankPanelMixin.PageSelected", QueueMaterials, ADDON)
end

-- the game calls this for every slot it redraws
hooksecurefunc("SetItemButtonQuality", function(button)
    if not button then return end
    if button.GetBagID then
        Queue()
    elseif button.GetBankTabID then
        QueueMaterials()
    end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("MERCHANT_CLOSED")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")   -- an item the materials had to ask for
events:SetScript("OnEvent", function(_, event)
    if event == "MERCHANT_CLOSED" then
        StopSelling()
        return
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        QueueMaterials()
        return
    end
    if MerchantFrame:IsShown() then ForgetGone() end
    Queue()
end)
