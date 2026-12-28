-- An "Auction all" button in the title of the Reagents window, while the auction
-- house is open. Each press puts up the next item of that window, all its stacks
-- together: the game lets an addon do that only on a click or key press. KeyboardNavigator
-- selects the button like a slot, and Enter presses it. Protected items and trash
-- are never in that window.
--
-- The Auction Magic addon knows the prices and puts the items up (Sell\Post.lua
-- there); without it there is no button.
local ADDON, ns = ...
-- from the files loaded before this one
local WINDOW, WindowFor = ns.REAGENTS_WINDOW, ns.WindowFor
local Warn, NewTitleButton, PlaceOnTitle = ns.Warn, ns.NewTitleButton, ns.PlaceOnTitle

local REDRAW = 0.3         -- seconds between updates of the text, as prices come in
local TEXT, LOADING = "Auction all", "Loading..."
local atAuctionHouse = false

-- the window's items, in its order
local function Slots()
    local slots = {}
    for _, slotButton in ipairs(WINDOW.buttons or {}) do
        local bag, slot = slotButton:GetBagID(), slotButton:GetID()
        if C_Container.GetContainerItemInfo(bag, slot) and WindowFor(bag, slot) == WINDOW then
            slots[#slots + 1] = { bag, slot }
        end
    end
    return slots
end

-- number 2: "Disenchant all" is 1
local button = NewTitleButton("BagAuctionAllButton", TEXT, 2, WINDOW, "UIPanelButtonTemplate")

-- KeyboardNavigator calls this to show a tooltip, and as there is none, again and again
-- while the button is selected. That tells when it is.
local selectedAt = 0
function button:OnEnter() selectedAt = GetTime() end

-- under the mouse, or selected with KeyboardNavigator?
local function InUse()
    return button:IsMouseOver() or GetTime() - selectedAt < REDRAW
end

-- While the button is in use other lookups wait, so that the auction house is ready for
-- a press, and the text says when a press would do nothing yet.
local function Update()
    local loading = false
    if InUse() then
        AuctionMagic_PostSoon()
        loading = AuctionMagic_PostLoading(AuctionMagic_PostList(Slots()))
    end
    button:SetText(loading and LOADING or TEXT)
end

button:SetScript("OnClick", function(self)
    if CursorHasItem() then
        Warn("Put down what is on your cursor first.")
        return
    end
    local problem, loading = AuctionMagic_PostNext(Slots())
    if loading then self:SetText(LOADING) elseif problem then Warn(problem) end
    if InUse() then Update() end
end)

local elapsed = 0
button:SetScript("OnUpdate", function(_, passed)
    elapsed = elapsed + passed
    if elapsed < REDRAW then return end
    elapsed = 0
    Update()
end)

local function Place()
    local show = atAuctionHouse and AuctionMagic_PostNext ~= nil and WINDOW.frame:IsVisible()
    if show then AuctionMagic_PostList(Slots()) end   -- looks up the prices ahead of the first press
    PlaceOnTitle(button, show)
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
