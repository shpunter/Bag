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
local ABOVE = ns.LAYER_ABOVE

local REDRAW = 0.3         -- seconds between updates of the tooltip, as prices come in
local atAuctionHouse = false

local function Warn(text)
    UIErrorsFrame:AddMessage(text, 1, 0.1, 0.1)
end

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

local button = CreateFrame("Button", "BagAuctionAllButton", UIParent, "UIPanelButtonTemplate")
button:Hide()
button:SetSize(100, 20)
button:SetText("Auction all")
button:RegisterForClicks("AnyDown")   -- on the press, as KeyboardNavigator's keys are

-- what KeyboardNavigator needs to treat it as one of the slots
button.bagAction = true            -- not an item: KeyboardNavigator only presses it
button.bagWindow = WINDOW.frame    -- the window it is shown in
button:SetID(2)                    -- "Disenchant all" is 1
function button:GetBagID() return -100 end   -- no bag has this number
function button:HasItem() return true end    -- so KeyboardNavigator shows its tooltip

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
function button:OnLeave()
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end
button:SetScript("OnEnter", function(self)
    AuctionMagic_PostSoon()
    self:OnEnter()
end)
button:SetScript("OnLeave", button.OnLeave)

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

-- over the right end of the window's title, one layer above the bags, as
-- "Disenchant all" is
local function Place()
    local frame = WINDOW.frame
    local show = atAuctionHouse and AuctionMagic_PostNext ~= nil and frame:IsVisible()
    button:ClearAllPoints()
    if show then
        button:SetScale(frame:GetEffectiveScale() / UIParent:GetEffectiveScale())
        button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -3)
        button:SetFrameStrata(ABOVE[frame:GetFrameStrata()] or "HIGH")
        AuctionMagic_PostList(Slots())   -- looks up the prices ahead of the first press
    end
    button:SetShown(show)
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

ns.ACTION_BUTTONS[#ns.ACTION_BUTTONS + 1] = button

-- shared with the other Bag files
ns.PlaceAuctionAll = Place
