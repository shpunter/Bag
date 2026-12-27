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

local REDRAW = 0.3         -- seconds between updates of the tooltip, as prices come in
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
local button = NewTitleButton("BagAuctionAllButton", "Auction all", 2, WINDOW, "UIPanelButtonTemplate")

local WHY = {
    wait    = "looking up...",
    failed  = "no price found",
    none    = "skipped: nobody sells it",
    vendor  = "skipped: vendor pays more",
    refused = "refused by the game",
}

function button:OnEnter()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Auction all")
    GameTooltip:AddLine("Each click, or Enter with KeyboardNavigator, puts up the next item in this window at the lowest price now, for the time last chosen in the Sell tab.",
        1, 1, 1, true)
    local total = 0
    for _, entry in ipairs(AuctionMagic_PostList(Slots())) do
        local name = ("%s x%d"):format(entry.link, entry.quantity)
        if entry.state == "ready" then
            total = total + entry.price * entry.quantity
            GameTooltip:AddDoubleLine(name, GetMoneyString(entry.price, true) .. " each", 1, 1, 1, 1, 1, 1)
        else
            GameTooltip:AddDoubleLine(name, WHY[entry.state], 1, 1, 1, 0.6, 0.6, 0.6)
        end
    end
    GameTooltip:AddDoubleLine("Total", GetMoneyString(total, true), 1, 0.82, 0, 1, 1, 1)
    GameTooltip:Show()
end
button:SetScript("OnEnter", function(self)
    AuctionMagic_PostSoon()
    self:OnEnter()
end)

button:SetScript("OnClick", function(self)
    if CursorHasItem() then
        Warn("Put down what is on your cursor first.")
        return
    end
    local problem = AuctionMagic_PostNext(Slots())
    if problem then Warn(problem) end
    if GameTooltip:IsOwned(self) then self:OnEnter() end
end)

local elapsed = 0
button:SetScript("OnUpdate", function(self, passed)
    elapsed = elapsed + passed
    if elapsed < REDRAW then return end
    elapsed = 0
    if GameTooltip:IsOwned(self) then self:OnEnter() end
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
