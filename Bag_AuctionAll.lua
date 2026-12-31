-- "Auction all" and "Sell 5" buttons in the title of the Reagents window, while the
-- auction house is open. Each press puts up the next item of that window, all its stacks
-- together or 5 pieces of it: the game lets an addon do that only on a click or key press.
-- KeyboardNavigator selects the buttons like slots, and Enter presses them. While one is
-- selected or under the mouse, a green dot marks the slots its next press sells from.
-- Protected items and trash are never in that window.
--
-- The Auction Magic addon knows the prices and puts the items up (Sell\Post.lua
-- there); without it there are no buttons.
local ADDON, ns = ...
-- from the files loaded before this one
local WINDOW, WindowFor = ns.REAGENTS_WINDOW, ns.WindowFor
local Warn, NewTitleButton, PlaceOnTitle = ns.Warn, ns.NewTitleButton, ns.PlaceOnTitle

local REDRAW = 0.2         -- seconds between updates of the text and dots, as prices come in
local atAuctionHouse = false

-- the window's items, in its order
local function Slots()
    local slots = {}
    for _, slotButton in ipairs(WINDOW.buttons or {}) do
        local bag, slot = slotButton:GetBagID(), slotButton:GetID()
        if C_Container.GetContainerItemInfo(bag, slot) and WindowFor(bag, slot) == WINDOW then
            slots[#slots + 1] = { bag, slot, button = slotButton }
        end
    end
    return slots
end

-- The numbers are their own among the title buttons: "Disenchant all" is 1.
local all = NewTitleButton("BagAuctionAllButton", "Auction all", 2, WINDOW, "UIPanelButtonTemplate")
all.text, all.loading = "Auction all", "Loading..."

local five = NewTitleButton("BagSellFiveButton", "Sell 5", 3, WINDOW, "UIPanelButtonTemplate")
five:SetWidth(60)
five.text, five.loading = "Sell 5", "..."   -- no room for more
five.most = 5

local BUTTONS = { all, five }

-- the one under the mouse, or else the one selected with KeyboardNavigator, if any
local function InUse()
    local used
    for _, button in ipairs(BUTTONS) do
        if button:IsVisible() then
            if button:IsMouseOver() then return button end
            local selected = GetTime() - button.selectedAt < REDRAW
            if selected and (not used or button.selectedAt > used.selectedAt) then used = button end
        end
    end
    return used
end

local dots = {}   -- slot button -> green dot

-- marks these slots and no others; the game hands its slot buttons out anew
local function ShowDots(places)
    for _, dot in pairs(dots) do dot:Hide() end
    for _, place in ipairs(places) do
        local dot = dots[place.button]
        if not dot then
            dot = place.button:CreateTexture(nil, "OVERLAY", nil, 7)
            dot:SetTexture("Interface\\COMMON\\Indicator-Green")
            dot:SetSize(16, 16)
            dot:SetPoint("TOPRIGHT", 1, 1)
            dots[place.button] = dot
        end
        dot:Show()
    end
end

-- While a button is in use other lookups wait, so that the auction house is ready for
-- a press, and its text says when a press would do nothing yet.
local function Update()
    local used, loading, places = InUse(), false, {}
    if used then
        AuctionMagic_PostSoon()
        local list = AuctionMagic_PostList(Slots())
        loading = AuctionMagic_PostLoading(list)
        places = AuctionMagic_PostPreview(list, used.most)
    end
    for _, button in ipairs(BUTTONS) do
        button:SetText(loading and button == used and button.loading or button.text)
    end
    ShowDots(places)
end

local function Press(self)
    if CursorHasItem() then
        Warn("Put down what is on your cursor first.")
        return
    end
    local problem, loading = AuctionMagic_PostNext(Slots(), self.most)
    if loading then self:SetText(self.loading) elseif problem then Warn(problem) end
    if InUse() then Update() end
end

for _, button in ipairs(BUTTONS) do
    -- KeyboardNavigator calls this to show a tooltip, and as there is none, again and
    -- again while the button is selected. That tells when it is.
    button.selectedAt = 0
    function button:OnEnter() self.selectedAt = GetTime() end
    button:SetScript("OnClick", Press)
end

-- for both buttons, which show together
local elapsed = 0
all:SetScript("OnUpdate", function(_, passed)
    elapsed = elapsed + passed
    if elapsed < REDRAW then return end
    elapsed = 0
    Update()
end)

local function Place()
    local show = atAuctionHouse and AuctionMagic_PostPreview ~= nil and WINDOW.frame:IsVisible()
    if show then AuctionMagic_PostList(Slots()) end   -- looks up the prices ahead of the first press
    PlaceOnTitle(all, show)
    PlaceOnTitle(five, show, all:GetWidth() + 4)
    Update()   -- the slots may show other items now
end

WINDOW.frame:HookScript("OnShow", Place)
WINDOW.frame:HookScript("OnHide", Place)
hooksecurefunc("UpdateContainerFrameAnchors", Place)   -- the bags may be scaled

local events = CreateFrame("Frame")
events:RegisterEvent("AUCTION_HOUSE_SHOW")
events:RegisterEvent("AUCTION_HOUSE_CLOSED")
events:SetScript("OnEvent", function(_, event)
    atAuctionHouse = event == "AUCTION_HOUSE_SHOW"
    C_Timer.After(0, Place)   -- once Auction Magic has seen it too
end)

-- shared with the other Bag files
ns.PlaceAuctionAll = Place
