-- A "Disenchant all" button in the title of the Disenchant window. Each press
-- disenchants the next item in that window: the game lets an addon cast a spell
-- only on a click or key press, one spell per press. KeyboardNavigator selects the button with
-- the arrow keys like a slot, and Enter presses it.
--
-- Casting needs the game's secure button. One anchored to the window would lock the
-- window in combat, where items still come and go, so the button belongs to UIParent,
-- sits over the window only out of combat and is hidden in combat.
local ADDON, ns = ...
-- from the files loaded before this one
local WINDOW, WindowFor = ns.DISENCHANT_WINDOW, ns.WindowFor
local Warn, NewTitleButton, PlaceOnTitle = ns.Warn, ns.NewTitleButton, ns.PlaceOnTitle

-- the items in the window that can be disenchanted now, the next one first
local function Items()
    local items = {}
    for _, slotButton in ipairs(WINDOW.buttons or {}) do
        local bag, slot = slotButton:GetBagID(), slotButton:GetID()
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info and not info.isLocked and WindowFor(bag, slot) == WINDOW then
            items[#items + 1] = { bag = bag, slot = slot, link = info.hyperlink }
        end
    end
    return items
end

local button = NewTitleButton("BagDisenchantAllButton", "Disenchant all", 1, WINDOW,
    "SecureActionButtonTemplate, UIPanelButtonTemplate")
-- it acts on the press; the game ignores a release here
button:SetAttribute("useOnKeyDown", true)

function button:OnEnter()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Disenchant all")
    GameTooltip:AddLine("Each click, or Enter with KeyboardNavigator, disenchants the next item in this window.",
        1, 1, 1, true)
    local links = {}
    for i, item in ipairs(Items()) do links[i] = item.link end
    GameTooltip:AddLine(("Items left: %d"):format(#links), 1, 0.82, 0)
    -- the Auction Magic addon knows what they give
    if AuctionMagic_AddDisenchantTooltip then AuctionMagic_AddDisenchantTooltip(GameTooltip, links) end
    GameTooltip:Show()
end
button:SetScript("OnEnter", button.OnEnter)

-- Picks the item just before the game's secure handler casts. The Auction Magic addon
-- knows whether Disenchant can be cast now, and the spell. It is asked at the press:
-- it may load after this addon, or not at all.
button:SetScript("PreClick", function(self)
    if InCombatLockdown() then return end
    local item, problem
    if AuctionMagic_DisenchantProblem then
        problem = AuctionMagic_DisenchantProblem()
    else
        problem = "Turn on the Auction Magic addon to disenchant."
    end
    if not problem then
        item = Items()[1]
        if not item then problem = "Nothing left to disenchant." end
    end
    if problem then Warn(problem) end
    self:SetAttribute("type", item and "spell" or nil)
    self:SetAttribute("spell", item and AuctionMagic_DISENCHANT_SPELL or nil)
    self:SetAttribute("target-bag", item and item.bag)
    self:SetAttribute("target-slot", item and item.slot)
end)

button:SetScript("PostClick", function(self)
    if self:GetAttribute("type") and SpellIsTargeting() then
        Warn("Disenchant is still on your cursor. Escape puts it away.")
    end
    if GameTooltip:IsOwned(self) then self:OnEnter() end   -- one item less
end)

-- over the window's title, while the window shows
local function Place()
    if InCombatLockdown() then return end
    local show = WINDOW.frame:IsVisible()   -- a press says so when you can't disenchant
    PlaceOnTitle(button, show)
    if show and GameTooltip:IsOwned(button) then button:OnEnter() end   -- items came or went
end

WINDOW.frame:HookScript("OnShow", Place)
WINDOW.frame:HookScript("OnHide", Place)
hooksecurefunc("UpdateContainerFrameAnchors", Place)   -- the bags may be scaled

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")   -- fires just before the lock
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        button:ClearAllPoints()   -- free the window for combat
        button:Hide()
    else
        Place()
    end
end)

-- shared with the other Bag files
ns.PlaceDisenchantAll = Place
