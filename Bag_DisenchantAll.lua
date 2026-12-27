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

local DISENCHANT = 13262   -- the spell

-- profession spells are not always in the spellbook's list
local function KnowsDisenchant()
    return (IsPlayerSpell and IsPlayerSpell(DISENCHANT)) or C_SpellBook.IsSpellKnown(DISENCHANT)
end

local function Warn(text)
    UIErrorsFrame:AddMessage(text, 1, 0.1, 0.1)
end

-- with one of these open, the item would be sold, put up for sale, mailed, banked
-- or traded instead
local TRADING = { "MerchantFrame", "AuctionHouseFrame", "MailFrame", "BankFrame",
                  "TradeFrame", "GuildBankFrame" }
local function TradingOpen()
    for _, name in ipairs(TRADING) do
        local frame = _G[name]
        if frame and frame:IsVisible() then return true end
    end
    return false
end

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

local button = CreateFrame("Button", "BagDisenchantAllButton", UIParent,
    "SecureActionButtonTemplate, UIPanelButtonTemplate")
button:Hide()
button:SetSize(100, 20)
button:SetText("Disenchant all")
-- on the press, as KeyboardNavigator's keys are; the game ignores a release here
button:RegisterForClicks("AnyDown")
button:SetAttribute("useOnKeyDown", true)

-- what KeyboardNavigator needs to treat it as one of the slots
button.bagAction = true            -- not an item: KeyboardNavigator only presses it
button.bagWindow = WINDOW.frame    -- the window it is shown in
button:SetID(1)
function button:GetBagID() return -100 end   -- no bag has this number
function button:HasItem() return true end    -- so KeyboardNavigator shows its tooltip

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
function button:OnLeave()
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end
button:SetScript("OnEnter", button.OnEnter)
button:SetScript("OnLeave", button.OnLeave)

-- picks the item just before the game's secure handler casts
button:SetScript("PreClick", function(self)
    if InCombatLockdown() then return end
    local item
    if not KnowsDisenchant() then
        Warn("You don't know how to disenchant.")
    elseif TradingOpen() then
        Warn("Close the vendor, auction house, mailbox, bank or trade to disenchant.")
    elseif CursorHasItem() or SpellIsTargeting() then
        Warn("Put down what is on your cursor first.")
    elseif UnitCastingInfo("player") then
        -- a queued Disenchant would stay on the cursor without its item
        Warn("Wait until this disenchant is done.")
    else
        item = Items()[1]
        if not item then Warn("Nothing left to disenchant.") end
    end
    self:SetAttribute("type", item and "spell" or nil)
    self:SetAttribute("spell", item and DISENCHANT or nil)
    self:SetAttribute("target-bag", item and item.bag)
    self:SetAttribute("target-slot", item and item.slot)
end)

button:SetScript("PostClick", function(self)
    if self:GetAttribute("type") and SpellIsTargeting() then
        Warn("Disenchant is still on your cursor. Escape puts it away.")
    end
    if GameTooltip:IsOwned(self) then self:OnEnter() end   -- one item less
end)

local ABOVE = { BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG",
                DIALOG = "FULLSCREEN", FULLSCREEN = "FULLSCREEN_DIALOG" }

-- over the right end of the window's title, while the window shows
local function Place()
    if InCombatLockdown() then return end
    local frame = WINDOW.frame
    local show = frame:IsVisible()   -- a press says so when you can't disenchant
    button:ClearAllPoints()
    if show then
        button:SetScale(frame:GetEffectiveScale() / UIParent:GetEffectiveScale())
        button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -3)
        -- The bags raise themselves above any frame level when shown or clicked, and
        -- the button is not theirs: so it is one layer above them.
        button:SetFrameStrata(ABOVE[frame:GetFrameStrata()] or "HIGH")
    end
    button:SetShown(show)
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

-- KeyboardNavigator adds these to the slots it selects with the arrow keys
local actionButtons = { button }
function BagTrash_ActionButtons()
    return actionButtons
end

-- shared with the other Bag files
ns.PlaceDisenchantAll = Place
ns.ACTION_BUTTONS     = actionButtons
ns.LAYER_ABOVE        = ABOVE
