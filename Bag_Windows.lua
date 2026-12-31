-- The combined bag shows protected items, quest items, recipes, items to disenchant
-- and profession reagents in windows of their own. Trash, marked or grey, stays
-- in the combined bag, whatever else it is.
--
-- The slot buttons stay the game's own and stay children of the combined bag, so
-- using and dragging work as always. They are only put elsewhere: some
-- kinds of items in windows of their own, all other slots close together in the
-- first one.
--
-- The reagent bag is part of the combined bag here. The game shows it in a window
-- of its own; while the combined bag is open, that window is put out of sight and
-- its slots are shown with the others: its items go where any item goes, and its
-- free slots, which only take reagents, to the reagents.
--
-- Each window shows its items sorted, always: only the slot buttons are put in
-- order, no item is moved to another slot.
--
-- The combined bag has no search box and no sort button, and no space for them.
local ADDON, ns = ...
-- from the files loaded before this one
local BAG_FRAMES, PROTECTED = ns.BAG_FRAMES, ns.PROTECTED
local ItemGUID, IsTrash = ns.ItemGUID, ns.IsTrash

local BAGS = ContainerFrameCombinedBags
local SLOT, GAP = 37, 5        -- the game's slot size, and space between slots
local STEP = SLOT + GAP
-- from the edge of an extra window to its slots; the same space shows on both sides
local BOTTOM, TOP = 9, 29      -- the top one includes the title
local TOP_FULL_ROW = 41        -- the round icon would cover the slot at the far left
local GAME_TOP = 75            -- the game's own in the combined bag, with the search box

local function IsProtected(_, _, info)
    return BagTrashMarks[info.guid] == PROTECTED
end

local function IsQuestItem(bag, slot, info)
    local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
    return quest and (quest.isQuestItem or quest.questID) or info.class == Enum.ItemClass.Questitem
end

-- plans, formulas, patterns, schematics, cooking recipes and so on
local function IsRecipe(_, _, info)
    return info.class == Enum.ItemClass.Recipe
end

-- The Auction Magic addon knows; without it this window stays empty. Nothing is known
-- until the item is loaded; the game redraws its slots then, and the item is looked
-- at again.
local function IsForDisenchanting(_, _, info)
    return AuctionMagic_CanDisenchant ~= nil and AuctionMagic_CanDisenchant(info.link)
end

-- Trade goods such as cloth, ore, herbs and dust, and gems. Bombs and gadgets are
-- trade goods for the game too, but they are there to be used.
local EXPLOSIVES, DEVICES = 2, 3   -- kinds of trade goods
local function IsReagent(_, _, info)
    if info.class == Enum.ItemClass.Gem then return true end
    return info.class == Enum.ItemClass.Tradegoods
        and info.subclass ~= EXPLOSIVES and info.subclass ~= DEVICES
end

-- From the main bag upwards. An item goes into the first window that takes it, so
-- a protected one is never among those to disenchant.
local WINDOWS = {
    { title = "Locked",     icon = "INV_Misc_Key_03",        takes = IsProtected },
    { title = BAG_FILTER_QUEST_ITEMS or "Quest Items",
                            icon = "INV_Misc_Note_01",       takes = IsQuestItem },
    { title = "Recipes",    icon = "INV_Scroll_03",          takes = IsRecipe },
    { title = "Disenchant", icon = "INV_Enchant_Disenchant", takes = IsForDisenchanting },
    { title = "Reagents",   icon = "INV_Fabric_Linen_01",    takes = IsReagent },
}

-- the game's bag window, without the close button: it closes with the main one
for _, window in ipairs(WINDOWS) do
    local frame = CreateFrame("Frame", nil, BAGS, "PortraitFrameFlatBaseTemplate")
    frame:Hide()
    frame:EnableMouse(true)     -- an item dropped here must not land in the world
    frame.layoutType = "HeldBagLayout"
    frame:SetBorder(frame.layoutType)
    frame:SetPortraitTextureSizeAndOffset(36, -4, 1)
    frame:SetPortraitToAsset("Interface\\Icons\\" .. window.icon)
    frame:SetTitleOffsets(35, -8)
    frame:SetTitle(window.title)
    ContainerFrame_UpdatePortraitPosition(frame)
    -- The bags raise themselves when shown or clicked. The windows stay where they
    -- are put, so they never cover the slots.
    if frame.SetFixedFrameLevel then frame:SetFixedFrameLevel(true) end
    window.frame = frame
end

-- Cuts a corner of the border to the given height. The lower part of an upper
-- corner goes, and the upper part of a lower one: there it is only a straight edge.
local function CutCorner(piece, info, height, isTop)
    local keep = height / info.height * (info.bottomTexCoord - info.topTexCoord)
    local top = isTop and info.topTexCoord or info.bottomTexCoord - keep
    piece:SetTexture(info.file or info.filename)
    piece:SetTexCoord(info.leftTexCoord, info.rightTexCoord, top, top + keep)
    piece:SetSize(info.width, height)
end

-- A window with one row of slots is lower than the upper corners of the border.
-- The game only cuts the lower corners, and here nothing would be left of them:
-- the bottom edge would end halfway. So the upper ones are cut as well.
local LOWER_CORNER = 20   -- the least height the lower corners keep
local function FitBorder(frame, height)
    local layout, border = NineSliceUtil.GetLayout(frame.layoutType), frame.NineSlice
    for _, side in ipairs({ "Left", "Right" }) do
        local topName, bottomName = "Top" .. side .. "Corner", "Bottom" .. side .. "Corner"
        local top, bottom = layout[topName], layout[bottomName]
        local topInfo, bottomInfo = C_Texture.GetAtlasInfo(top.atlas), C_Texture.GetAtlasInfo(bottom.atlas)
        if topInfo and bottomInfo then
            local space = height + top.y - bottom.y   -- the border stands out a little
            local topHeight = math.min(topInfo.height, space - LOWER_CORNER)
            CutCorner(border[topName], topInfo, topHeight, true)
            CutCorner(border[bottomName], bottomInfo, math.min(bottomInfo.height, space - topHeight), false)
        end
    end
end

-- the window an item belongs in; nil for the main bag: free slots, trash, all else
local function WindowFor(bag, slot)
    local item = C_Container.GetContainerItemInfo(bag, slot)
    if not item then return nil end
    local guid = ItemGUID(bag, slot)
    if guid and IsTrash(bag, slot, guid) then return nil end
    local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(item.itemID)
    local info = {
        link = item.hyperlink, class = class, subclass = subclass, guid = guid,
    }
    for _, window in ipairs(WINDOWS) do
        if window.takes(bag, slot, info) then return window end
    end
    return nil
end

local REAGENT_BAG = Enum.BagIndex.ReagentBag
local REAGENTS = WINDOWS[5]

-- the game's window of the reagent bag, when it is open
local function ReagentFrame()
    if not REAGENT_BAG then return nil end
    for _, frame in ipairs(BAG_FRAMES) do
        if frame ~= BAGS and frame:IsShown() and frame:GetID() == REAGENT_BAG then return frame end
    end
    return nil
end

-- Out of sight, but open: its slot buttons are its children and show only then.
-- They are scaled as it is, so it is scaled as the combined bag. The bags raise
-- themselves above any frame level when shown or clicked, and the windows here with
-- them. This one is not theirs, and its slots would be covered: so it is one layer
-- above them.
local ABOVE = { BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG",
                DIALOG = "FULLSCREEN", FULLSCREEN = "FULLSCREEN_DIALOG" }
local function HideReagentFrame(frame)
    frame:SetClampedToScreen(false)
    frame:ClearAllPoints()
    frame:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -2000, 0)
    frame:SetScale(BAGS:GetScale())
    frame:SetFrameStrata(ABOVE[BAGS:GetFrameStrata()] or "HIGH")
end

-- What an item is sorted by, the most important first: kind, quality, name, and the
-- fullest stack before the others. The slot comes last, so no two are ever equal.
local function SortKeys(button)
    local bag, slot = button:GetBagID(), button:GetID()
    local item = C_Container.GetContainerItemInfo(bag, slot)
    if not item then return nil end
    local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(item.itemID)
    local name = item.hyperlink and item.hyperlink:match("%[(.-)%]") or ""
    return { class or 0, subclass or 0, -(item.quality or 0), name, item.itemID,
             -(item.stackCount or 1), bag, slot }
end

-- Sorts the slots of a window. Windows are filled from the lower right corner, so the
-- first item, at the top left, is last in the list. Free slots stay below the items.
local function SortSlots(buttons)
    local keys, items, count = {}, {}, 0
    for _, button in ipairs(buttons) do
        keys[button] = SortKeys(button)
        if keys[button] then
            items[#items + 1] = button
        else
            count = count + 1
            buttons[count] = button
        end
    end
    table.sort(items, function(a, b)
        local first, second = keys[a], keys[b]
        for i = 1, #first do
            if first[i] ~= second[i] then return first[i] > second[i] end
        end
        return false
    end)
    for i, button in ipairs(items) do buttons[count + i] = button end
end

-- fills a window from its lower right corner, as the game does
local function PlaceSlots(buttons, columns, corner, point, x, y)
    for i, button in ipairs(buttons) do
        local column, row = (i - 1) % columns, math.floor((i - 1) / columns)
        button:ClearAllPoints()
        button:SetPoint("BOTTOMRIGHT", corner, point, x - column * STEP, y + row * STEP)
    end
end

-- One above the other, starting on the main bag. When the screen is not high
-- enough, the next column starts to the left, past the keyring if that is open.
local function PlaceWindows()
    local top, bottom = BAGS:GetTop(), BAGS:GetBottom()
    if not BAGS:IsShown() or not top then return end
    local screenTop = UIParent:GetTop() * UIParent:GetEffectiveScale() / BAGS:GetEffectiveScale()
    local reagentFrame = ReagentFrame()
    if reagentFrame then HideReagentFrame(reagentFrame) end
    local below, columnFoot = BAGS, BAGS
    for _, frame in ipairs(BAG_FRAMES) do
        if frame ~= BAGS and frame ~= reagentFrame and frame:IsShown() then
            columnFoot = frame
            break
        end
    end
    for _, window in ipairs(WINDOWS) do
        local frame = window.frame
        if frame:IsShown() then
            local height = frame:GetHeight()
            frame:ClearAllPoints()
            if top + 8 + height <= screenTop then
                frame:SetPoint("BOTTOMRIGHT", below, "TOPRIGHT", 0, 8)
                top = top + 8 + height
            else
                frame:SetPoint("BOTTOMRIGHT", columnFoot, "BOTTOMLEFT", -11, 0)
                columnFoot = frame
                top = bottom + height
            end
            below = frame
        end
    end
end

local function SplitBags()
    local other, padlocked, total = {}, {}, 0
    for _, window in ipairs(WINDOWS) do window.buttons = {} end
    for _, button in BAGS:EnumerateValidItems() do
        if button then
            local list = padlocked
            if not button:IsExtended() then
                local window = WindowFor(button:GetBagID(), button:GetID())
                list = window and window.buttons or other
            end
            list[#list + 1] = button
            total = total + 1
        end
    end
    if total == 0 then return end
    -- The reagent bag's items go where any item goes. Its free slots come after the
    -- reagents.
    local reagentFrame, free = ReagentFrame(), {}
    if reagentFrame then
        for _, button in reagentFrame:EnumerateValidItems() do
            if button and not button:IsExtended() then
                local bag, slot = button:GetBagID(), button:GetID()
                local window = WindowFor(bag, slot)
                local list = window and window.buttons or other
                if not C_Container.GetContainerItemInfo(bag, slot) then list = free end
                list[#list + 1] = button
            end
        end
    end
    SortSlots(other)
    for _, window in ipairs(WINDOWS) do SortSlots(window.buttons) end
    for _, button in ipairs(free) do REAGENTS.buttons[#REAGENTS.buttons + 1] = button end
    for _, button in ipairs(padlocked) do other[#other + 1] = button end   -- last, as in the game

    local columns = BAGS:GetColumns()
    PlaceSlots(other, columns, BAGS.MoneyFrame, "TOPRIGHT", 0, 4)
    local otherFull = #other > 0 and #other % columns == 0
    local height = BAGS:CalculateHeight()   -- for all of the combined bag's own slots
        - (math.ceil(total / columns) - math.max(1, math.ceil(#other / columns))) * STEP
        - GAME_TOP + (otherFull and TOP_FULL_ROW or TOP)
    BAGS:SetHeight(height)
    FitBorder(BAGS, height)

    local level = BAGS:GetFrameLevel()
    for _, window in ipairs(WINDOWS) do
        local frame, buttons = window.frame, window.buttons
        frame:SetShown(#buttons > 0)
        if #buttons > 0 then
            local fullRow = #buttons % columns == 0
            height = math.ceil(#buttons / columns) * STEP - GAP + BOTTOM + (fullRow and TOP_FULL_ROW or TOP)
            frame:SetSize(BAGS:GetWidth(), height)
            FitBorder(frame, height)
            PlaceSlots(buttons, columns, frame, "BOTTOMRIGHT", -8, BOTTOM)
            -- behind the slots, which are children of the main bag
            frame:SetFrameLevel(level)
            frame.Bg:SetFrameLevel(level)
            frame:SetFrameLevelsFromBaseLevel(level)
        end
    end
    if reagentFrame and reagentFrame:GetFrameLevel() < level then reagentFrame:SetFrameLevel(level) end
    PlaceWindows()
    if ns.PlaceDisenchantAll then ns.PlaceDisenchantAll() end
    if ns.PlaceAuctionAll then ns.PlaceAuctionAll() end
end

-- The game shows these each time it updates the combined bag. With separate bags it
-- puts them on the backpack, where they stay.
hooksecurefunc(BAGS, "UpdateSearchBox", function()
    BagItemSearchBox:Hide()
    BagItemAutoSortButton:Hide()
end)

-- the game puts all slots in one window here, and then places and scales the window
hooksecurefunc(BAGS, "UpdateItemLayout", SplitBags)
hooksecurefunc("UpdateContainerFrameAnchors", PlaceWindows)

-- the same for the reagent bag's window, which places its slots in a grid of its own
for _, frame in ipairs(BAG_FRAMES) do
    if frame ~= BAGS and frame.UpdateItemLayout then
        hooksecurefunc(frame, "UpdateItemLayout", function(self)
            if self:GetID() == REAGENT_BAG and BAGS:IsShown() then SplitBags() end
        end)
    end
end

-- The game opens and closes the reagent bag with the others. When only the
-- combined bag was closed, its X, the reagent bag goes too: out of sight, its
-- slots would still show where the windows were. A moment later, so the game has
-- finished closing the bags it closes itself.
BAGS:HookScript("OnHide", function()
    C_Timer.After(0, function()
        if not BAGS:IsShown() and ReagentFrame() then CloseBag(REAGENT_BAG) end
    end)
end)

-- for when items came or went, or changed their mark
local function UpdateWindows()
    if BAGS:IsVisible() then SplitBags() end
end

-- The window a slot button is shown in. KeyboardNavigator asks this, to keep its selection
-- in the same window when the selected slot goes to another one.
function BagTrash_WindowOf(button)
    if button.bagWindow then return button.bagWindow end   -- a button such as "Disenchant all"
    local parent, bag = button:GetParent(), button:GetBagID()
    local reagents = bag == REAGENT_BAG and BAGS:IsShown()
    -- separate bags and the keyring are not split
    if parent ~= BAGS and not reagents then return parent end
    local window = WindowFor(bag, button:GetID())
    if not window and reagents and not C_Container.GetContainerItemInfo(bag, button:GetID()) then
        window = REAGENTS   -- a free slot of the reagent bag
    end
    return window and window.frame or BAGS
end

-- shared with the other Bag files
ns.UpdateWindows     = UpdateWindows
ns.WindowFor         = WindowFor
ns.DISENCHANT_WINDOW = WINDOWS[4]
ns.REAGENTS_WINDOW   = REAGENTS
ns.LAYER_ABOVE       = ABOVE
