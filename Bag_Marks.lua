-- The marks on bag items, trash or protected, and finding items in the bags.
local ADDON, ns = ...

-- every window that can hold bag slots; the game shows one set or the other
local BAG_FRAMES = { ContainerFrameCombinedBags }
for i = 1, NUM_CONTAINER_FRAMES or 13 do
    BAG_FRAMES[#BAG_FRAMES + 1] = _G["ContainerFrame" .. i]
end

-- Marks belong to one very item (its GUID), not to its kind: a second copy, or
-- the same green with other stats, is never sold by accident.
local TRASH, PROTECTED = true, "protected"
BagTrashMarks = BagTrashMarks or {}   -- [GUID] = one of these; replaced by the saved one

local function ItemGUID(bag, slot)
    local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
    return C_Item.DoesItemExist(location) and C_Item.GetItemGUID(location) or nil
end

-- calls visit(bag, slot, guid) for every item in the bags until it returns true
local function FindItem(visit)
    for bag = Enum.BagIndex.Backpack, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local guid = ItemGUID(bag, slot)
            if guid and visit(bag, slot, guid) then return true end
        end
    end
    return false
end

-- KeyboardNavigator asks this before it sells, destroys or disenchants
function BagTrash_IsProtected(bag, slot)
    local guid = ItemGUID(bag, slot)
    return guid ~= nil and BagTrashMarks[guid] == PROTECTED
end

-- Forgets trash that left the bags, so something you buy back is not trash any
-- more. Only at a vendor: right after login the bags can look empty. Protected
-- items stay protected, also after you wore them or put them in the bank.
local function ForgetGone()
    local here = {}
    FindItem(function(_, _, guid) here[guid] = true end)
    for guid, mark in pairs(BagTrashMarks) do
        if mark == TRASH and not here[guid] then BagTrashMarks[guid] = nil end
    end
end

-- shared with the other Bag files
ns.BAG_FRAMES = BAG_FRAMES
ns.TRASH      = TRASH
ns.PROTECTED  = PROTECTED
ns.ItemGUID   = ItemGUID
ns.FindItem   = FindItem
ns.ForgetGone = ForgetGone
