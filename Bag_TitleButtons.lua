-- What the "Disenchant all", "Auction all" and "Sell 5" buttons have in common: a button over
-- the title of one of the windows, which KeyboardNavigator selects like a slot.
local ADDON, ns = ...
-- from the files loaded before this one
local ABOVE = ns.LAYER_ABOVE

local function Warn(text)
    UIErrorsFrame:AddMessage(text, 1, 0.1, 0.1)
end

local function OnLeave(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

-- KeyboardNavigator adds these to the slots it selects with the arrow keys
local actionButtons = {}
function BagTrash_ActionButtons()
    return actionButtons
end

-- A hidden button for the given window; "id" is its own among these buttons. The
-- caller adds OnEnter, which KeyboardNavigator calls too, and what a press does. The
-- button belongs to UIParent, not to the window: see Bag_DisenchantAll.lua.
local function NewTitleButton(name, text, id, window, template)
    local button = CreateFrame("Button", name, UIParent, template)
    button:Hide()
    button:SetSize(100, 20)
    button:SetText(text)
    button:RegisterForClicks("AnyDown")   -- on the press, as KeyboardNavigator's keys are

    -- what KeyboardNavigator needs to treat it as one of the slots
    button.bagAction = true            -- not an item: KeyboardNavigator only presses it
    button.bagWindow = window.frame    -- the window it is shown in
    button:SetID(id)
    function button:GetBagID() return -100 end   -- no bag has this number
    function button:HasItem() return true end    -- so KeyboardNavigator shows its tooltip

    button.OnLeave = OnLeave
    button:SetScript("OnLeave", OnLeave)
    actionButtons[#actionButtons + 1] = button
    return button
end

-- Shows the button over the right end of its window's title, or hides it. "right" is the
-- space to leave for other buttons there. Never call this in combat for a secure button.
local function PlaceOnTitle(button, show, right)
    local frame = button.bagWindow
    button:ClearAllPoints()
    if show then
        button:SetScale(frame:GetEffectiveScale() / UIParent:GetEffectiveScale())
        button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6 - (right or 0), -3)
        -- The bags raise themselves above any frame level when shown or clicked, and
        -- the button is not theirs: so it is one layer above them.
        button:SetFrameStrata(ABOVE[frame:GetFrameStrata()] or "HIGH")
    end
    button:SetShown(show)
end

-- shared with the other Bag files
ns.Warn           = Warn
ns.NewTitleButton = NewTitleButton
ns.PlaceOnTitle   = PlaceOnTitle
