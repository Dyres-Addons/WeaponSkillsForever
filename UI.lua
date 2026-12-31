local _, WSK = ...

local TRACKER_NAME = "WeaponSkillsForeverTracker"
local CONFIG_NAME = "WeaponSkillsForeverConfig"
local SETTINGS_NAME = "WeaponSkillsForeverSettings"
local TITLE = "Weapon Skills Forever"
local LOCK_LABEL = "Lock the skill box position"
-- The gear panel's lock checkbox row, between the list and the pager.
local LOCK_ROW_HEIGHT = 28
local CONFIG_WIDTH = 300
local PAD = 10
local HEADER_HEIGHT = 28
-- The skill box header is taller than the panels' so its icon buttons have room.
local TRACKER_HEADER_HEIGHT = 32
local ROW_HEIGHT = 34
local BAR_HEIGHT = 14
-- Compact rows: the name and value sit inside the bar.
local COMPACT_ROW_HEIGHT = 18
local COMPACT_BAR_HEIGHT = 16
local COMPACT_TEXT_PAD = 4
local LIST_ROW_HEIGHT = 24
local LIST_ROWS = 12
local SETTINGS_ROWS = 10
local SETTINGS_LIST_WIDTH = 280
local OPACITY_SLIDER_WIDTH = 200
local SWATCH_SIZE = 18
-- The empty hint's least height (one line), and the gap between the title
-- and the view icon, where a long title is cut.
local EMPTY_MIN_HEIGHT = 14
local TITLE_GAP = 4
-- Settings page list border: the rounded tooltip edge at size 8 draws a line
-- about 2 pixels wide at UI scale 1.
local LIST_BORDER_PAD = 8
local LIST_BORDER = {
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 8,
}
-- Atlases from Blizzard's Skills tab headers (pinned SkillsFrame.xml/.lua).
local HEADER_ATLAS = "common-button-list-collapseExpand"
local PLUS_ATLAS = "common-button-list-plus"
local MINUS_ATLAS = "common-button-list-minus"
-- Clients without those atlases (Classic Era and Anniversary) get the
-- textures of their own Skills frame, and a faint plain header background.
local PLUS_TEXTURE = "Interface\\Buttons\\UI-PlusButton-Up"
local MINUS_TEXTURE = "Interface\\Buttons\\UI-MinusButton-Up"
local STATE_ICON_SIZE = 16
local HEADER_FALLBACK_COLOR = {1, 1, 1, 0.08}
-- Header icon buttons: a little larger than the title text.
local ICON_SIZE = 20
-- 4, so the title still fits beside three icons at the default width.
local ICON_GAP = 4
local FOLD_HITBOX = 16
local GEAR_ICON = "Interface\\Icons\\INV_Misc_Gear_01"
-- Built-in icons, author-selected: a sword for weapons, a book for other skills.
local VIEW_ICONS = {
    weapons = "Interface\\Icons\\INV_Sword_04",
    other = "Interface\\Icons\\INV_Misc_Book_09",
}
local EMPTY_TEXT = {
    weapons = "No weapon skills tracked. Click the gear to choose some.",
    other = "No other skills tracked. Click the gear to choose some.",
}
local HIDDEN_TEXT = "The game hides skill values right now. They show again when it allows."
local HIGHLIGHT = "Interface\\Buttons\\ButtonHilight-Square"
local BUTTON_TEMPLATE = "SharedButtonSmallTemplate"
local GOLD = {1, 0.82, 0}
local BROWN = {0.28, 0.16, 0.07}
local CONFIG_ALPHA = 0.95
local BAR_BACKGROUND = {0, 0, 0, 0.5}
-- White: it shows on all three bar colors.
local GOAL_LINE_COLOR, GOAL_LINE_WIDTH = {1, 1, 1, 1}, 2
local BONUS_COLOR = "|cff20ff20"
-- Rounded tooltip border tinted gold; both textures are built into the client.
local BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = {left = 4, right = 4, top = 4, bottom = 4},
}
-- Without a saved place: the top edge, or the bottom edge when growing upward.
local DEFAULT_TOP = {point = "TOPRIGHT", relativePoint = "RIGHT", x = -60, y = 200}
local DEFAULT_BOTTOM = {point = "BOTTOMRIGHT", relativePoint = "RIGHT", x = -60, y = 40}

local tracker
local config
local settings
local settingsCategory
local rows = {}
local selectors = {}

local function HasAtlas(name)
    return type(C_Texture) == "table" and type(C_Texture.GetAtlasInfo) == "function"
        and C_Texture.GetAtlasInfo(name) ~= nil
end

local function SetHeaderBackground(texture)
    if HasAtlas(HEADER_ATLAS) then
        texture:SetAtlas(HEADER_ATLAS)
    else
        texture:SetColorTexture(unpack(HEADER_FALLBACK_COLOR))
    end
end

local function SetStateIcon(texture, collapsed)
    local atlas = collapsed and PLUS_ATLAS or MINUS_ATLAS
    if HasAtlas(atlas) then
        texture:SetAtlas(atlas, true)
    else
        texture:SetTexture(collapsed and PLUS_TEXTURE or MINUS_TEXTURE)
        texture:SetSize(STATE_ICON_SIZE, STATE_ICON_SIZE)
    end
end

local function StyleBox(frame, alpha)
    frame:SetBackdrop(BACKDROP)
    frame:SetBackdropColor(BROWN[1], BROWN[2], BROWN[3], alpha)
    frame:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
end

local function Title(frame)
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    title:SetText(TITLE)
    title:SetPoint("TOPLEFT", PAD, -PAD)
    return title
end

local function SetTooltip(widget, title, text)
    widget:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(title)
        GameTooltip:AddLine(text, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

-- Tracker box ----------------------------------------------------------------

local function ApplyPosition()
    local position, ratio = WSK.db.position, 1
    if not position then
        -- Offsets are in the box's own units; the default is in screen units.
        position, ratio = WSK.db.growUp and DEFAULT_BOTTOM or DEFAULT_TOP, 1 / WSK.db.scale
    end
    tracker:ClearAllPoints()
    tracker:SetPoint(position.point, UIParent, position.relativePoint, position.x * ratio, position.y * ratio)
end

-- Keeps one edge of the box in place when its height changes: the saved
-- place is rewritten to hang from the top edge, or to stand on the bottom edge
-- when growing upward. Dyre's Toolkit saves the center, which moved the box
-- whenever the number of rows changed. Uses the box's current height, and
-- does nothing when the saved place already has the right edge.
local function PinEdge()
    local position = WSK.db.position
    local edge = WSK.db.growUp and "BOTTOM" or "TOP"
    if not position or position.point:find(edge, 1, true) then
        return
    end
    local height = tracker:GetHeight()
    -- From the point's height on the box (0 bottom, 1 top) to the edge's.
    local from = position.point:find("TOP", 1, true) and 1 or position.point:find("BOTTOM", 1, true) and 0 or 0.5
    local to = WSK.db.growUp and 0 or 1
    local side = position.point:match("LEFT") or position.point:match("RIGHT") or ""
    WSK.db.position = {point = edge .. side, relativePoint = position.relativePoint,
        x = position.x, y = position.y + (to - from) * height}
    ApplyPosition()
end

local function SavePosition()
    local point, _, relativePoint, x, y = tracker:GetPoint(1)
    WSK.db.position = {point = point, relativePoint = relativePoint, x = x, y = y}
    PinEdge()
end

-- The width inside the box's padding, from the saved box width.
local function InnerWidth()
    return WSK.db.boxWidth - 2 * PAD
end

-- The line on the bar at the goal, when that is below the cap. Placed again
-- when the bar's width changes; no polling.
local function PlaceGoalLine(row)
    local goal, level
    if row.skill then
        goal, level = WSK.SkillGoal(row.skill)
    end
    row.goalLine:SetShown(level ~= nil)
    if level then
        row.goalLine:SetHeight(row.bar:GetHeight())
        row.goalLine:ClearAllPoints()
        row.goalLine:SetPoint("CENTER", row.bar, "LEFT", row.bar:GetWidth() * goal / row.skill.maxRank, 0)
    end
end

-- Pointing at a bar with a goal line tells both numbers.
local function ShowGoalTooltip(row)
    local skill = row.skill
    if not skill then
        return
    end
    local goal, level = WSK.SkillGoal(skill)
    if not level then
        return
    end
    GameTooltip:SetOwner(row.bar, "ANCHOR_LEFT")
    GameTooltip:SetText(skill.name)
    GameTooltip:AddLine(string.format("Goal at level %d: %d", level, goal), 1, 1, 1)
    GameTooltip:AddLine(string.format("Your training goes up to %d.", skill.maxRank), 1, 1, 1)
    GameTooltip:Show()
end

local function NewRow()
    local row = {}
    row.name = tracker:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetJustifyH("LEFT")
    -- One line, cut with "..." at the box's edge rather than spilling out.
    row.name:SetWordWrap(false)
    row.name:SetWidth(InnerWidth())
    row.bar = CreateFrame("StatusBar", nil, tracker)
    -- A plain color texture as the fill, tinted by status: no texture file needed.
    local fill = row.bar:CreateTexture(nil, "ARTWORK")
    fill:SetColorTexture(1, 1, 1, 1)
    row.bar:SetStatusBarTexture(fill)
    local background = row.bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(unpack(BAR_BACKGROUND))
    -- The compact row's name: on the bar, because the bar covers the box's text.
    row.barName = row.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.barName:SetJustifyH("LEFT")
    row.barName:SetWordWrap(false)
    row.text = row.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetWordWrap(false)
    -- Over the fill, under the text.
    row.goalLine = row.bar:CreateTexture(nil, "ARTWORK", nil, 1)
    row.goalLine:SetColorTexture(unpack(GOAL_LINE_COLOR))
    row.goalLine:SetWidth(GOAL_LINE_WIDTH)
    row.goalLine:Hide()
    row.bar:SetScript("OnSizeChanged", function() PlaceGoalLine(row) end)
    -- The bar's alpha also covers its fill, background, and text.
    row.name:SetAlpha(WSK.db.contentAlpha)
    row.bar:SetAlpha(WSK.db.contentAlpha)
    row.bar:SetScript("OnEnter", function() ShowGoalTooltip(row) end)
    row.bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Hover only: a click or drag on the bar still reaches the box. After the
    -- scripts, because setting them turns the mouse on.
    row.bar:SetMouseClickEnabled(false)
    row.bar:SetMouseMotionEnabled(true)
    return row
end

local function CreateRow(index)
    rows[index] = NewRow()
    return rows[index]
end

-- The name and value inside the bar; the value keeps its room.
local function PlaceTextInBar(row)
    -- Width 0: as wide as the value; the name takes the rest.
    row.text:SetWidth(0)
    row.text:SetPoint("RIGHT", -COMPACT_TEXT_PAD, 0)
    row.barName:SetPoint("LEFT", COMPACT_TEXT_PAD, 0)
    row.barName:SetPoint("RIGHT", row.text, "LEFT", -COMPACT_TEXT_PAD, 0)
end

-- Places a row's parts for the row style: the name above the bar with the
-- value centered on it, or (compact) both inside the bar.
local function LayOutRow(row, index)
    local inner, compact = InnerWidth(), WSK.db.compact
    local top = -(TRACKER_HEADER_HEIGHT + (index - 1) * (compact and COMPACT_ROW_HEIGHT or ROW_HEIGHT))
    row.name:ClearAllPoints()
    row.bar:ClearAllPoints()
    row.text:ClearAllPoints()
    row.barName:ClearAllPoints()
    row.name:SetPoint("TOPLEFT", PAD, top)
    row.name:SetWidth(inner)
    if compact then
        row.bar:SetPoint("TOPLEFT", PAD, top)
        row.bar:SetSize(inner, COMPACT_BAR_HEIGHT)
        PlaceTextInBar(row)
    else
        row.bar:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
        row.bar:SetSize(inner, BAR_HEIGHT)
        row.text:SetWidth(inner)
        row.text:SetPoint("CENTER")
        row.barName:SetPoint("LEFT", COMPACT_TEXT_PAD, 0)
    end
end

local function ShowRow(row, shown)
    row.name:SetShown(shown and not WSK.db.compact)
    row.barName:SetShown(shown and WSK.db.compact)
    row.bar:SetShown(shown)
end

local function BarText(skill)
    if skill.modifier > 0 then
        return string.format("%d %s(+%d)|r / %d", skill.rank, BONUS_COLOR, skill.modifier, skill.maxRank)
    end
    return string.format("%d / %d", skill.rank, skill.maxRank)
end

local function FillRow(row, skill)
    row.name:SetText(skill.name)
    row.barName:SetText(skill.name)
    row.skill = skill
    row.bar:SetMinMaxValues(0, skill.maxRank)
    row.bar:SetValue(math.min(skill.rank, skill.maxRank))
    row.bar:SetStatusBarColor(unpack(WSK.db.colors[WSK.GoalStatus(skill)]))
    PlaceGoalLine(row)
    row.text:SetText(BarText(skill))
end

-- Applies the saved opacities: the box background, and the skill rows
-- (names, bars, and empty hint). The title and header icons stay opaque.
local function ApplyOpacity()
    tracker:SetBackdropColor(BROWN[1], BROWN[2], BROWN[3], WSK.db.backgroundAlpha)
    for _, row in ipairs(rows) do
        row.name:SetAlpha(WSK.db.contentAlpha)
        row.bar:SetAlpha(WSK.db.contentAlpha)
    end
    tracker.foldRow.bar:SetAlpha(WSK.db.contentAlpha)
    tracker.empty:SetAlpha(WSK.db.contentAlpha)
end

-- The saved size, box width, and row style, live.
local function ApplySize()
    tracker:SetScale(WSK.db.scale)
    tracker:SetWidth(WSK.db.boxWidth)
    for index, row in ipairs(rows) do
        LayOutRow(row, index)
    end
    tracker.empty:SetWidth(InnerWidth())
end

-- The skill being leveled -------------------------------------------------------
-- The one skill that the folded box and the data bar entry show, of both types.

-- Each tracked skill's last rank, and the one that went up last: the skill
-- the player is leveling now. Called once each refresh, folded or not, so the
-- answer is right when the box folds.
local lastRanks, leveling = {}, nil

local function CurrentSkill(skills)
    for _, skill in ipairs(skills) do
        if lastRanks[skill.id] and skill.rank > lastRanks[skill.id] then
            leveling = skill.id
        end
        lastRanks[skill.id] = skill.rank
    end
    local uncapped
    for _, skill in ipairs(skills) do
        if skill.id == leveling then
            return skill
        end
        if not uncapped and WSK.SkillStatus(skill.rank, skill.maxRank) ~= "capped" then
            uncapped = skill
        end
    end
    return uncapped or skills[1]
end

-- The data bar entry -----------------------------------------------------------
-- A LibDataBroker data source, for data bar AddOns. WSK ships no library: it
-- uses the one Dyre's Toolkit, or any other AddOn, has loaded by login.

local dataBar

local function RefreshDataBar(skill)
    if not dataBar then
        return
    end
    dataBar.text = skill and (skill.name .. " " .. BarText(skill)) or "No skills tracked"
end

local function ShowDataBarTooltip(tooltip)
    tooltip:AddLine(TITLE)
    for _, skill in ipairs(WSK.OrderSkills(WSK.GetTracked())) do
        local color = WSK.db.colors[WSK.GoalStatus(skill)]
        tooltip:AddDoubleLine(skill.name, BarText(skill), 1, 1, 1, color[1], color[2], color[3])
    end
    tooltip:AddLine(WSK.db.shown and "Left-click: hide the skill box" or "Left-click: show the skill box", 1, 1, 1)
    tooltip:AddLine("Right-click: settings", 1, 1, 1)
end

local function CreateDataBar()
    if type(LibStub) ~= "table" and type(LibStub) ~= "function" then
        return
    end
    local broker = LibStub("LibDataBroker-1.1", true)
    if not broker then
        return
    end
    dataBar = broker:NewDataObject("WeaponSkillsForever", {
        type = "data source",
        label = TITLE,
        text = "",
        icon = VIEW_ICONS.weapons,
        OnClick = function(_, button)
            if button == "RightButton" then
                WSK.OpenSettings()
            elseif WSK.db.shown then
                WSK.HideTracker(true)
            else
                WSK.ShowTracker()
            end
        end,
        OnTooltipShow = ShowDataBarTooltip,
    })
end

-- The box shows one type at a time, in Skills tab order. Folded, its one line
-- shows the skill being leveled in place of the title.
local function RefreshTracker()
    ApplyOpacity()
    ApplySize()
    local folded = WSK.db.folded
    local rowHeight = WSK.db.compact and COMPACT_ROW_HEIGHT or ROW_HEIGHT
    local view = WSK.GetView()
    local shown = 0
    local tracked = WSK.GetTracked()
    local skills = WSK.OrderSkills(tracked)
    local current = CurrentSkill(skills)
    for _, skill in ipairs(skills) do
        if not folded and WSK.SkillType(skill) == view then
            shown = shown + 1
            local row = rows[shown] or CreateRow(shown)
            LayOutRow(row, shown)
            FillRow(row, skill)
            row.skillID = skill.id
            ShowRow(row, true)
        end
    end
    for index = shown + 1, #rows do
        rows[index].skillID = nil
        ShowRow(rows[index], false)
    end
    tracker.view:SetNormalTexture(VIEW_ICONS[view])
    SetStateIcon(tracker.fold.icon, folded)
    local foldedSkill = folded and current
    if foldedSkill then
        FillRow(tracker.foldRow, foldedSkill)
    end
    tracker.foldRow.bar:SetShown(foldedSkill and true or false)
    tracker.title:SetShown(not foldedSkill)
    if folded then
        tracker.empty:Hide()
        tracker:SetHeight(TRACKER_HEADER_HEIGHT)
    elseif shown == 0 then
        -- Tracked skills the client hides (secret values, none seen plain
        -- this session) are kept, and the hint says so.
        local hidden = false
        if #skills < #tracked then
            for _, id in ipairs(tracked) do
                if not WSK.GetSkill(id) and not WSK.IsUnlearned(id) then
                    hidden = true
                end
            end
        end
        tracker.empty:SetText(hidden and HIDDEN_TEXT or EMPTY_TEXT[view])
        tracker.empty:Show()
        -- The hint wraps in a narrow box; the box grows to hold every line.
        local hintHeight = tracker.empty:GetStringHeight() or 0
        tracker:SetHeight(TRACKER_HEADER_HEIGHT + 2 * PAD + math.max(EMPTY_MIN_HEIGHT, hintHeight))
    else
        tracker.empty:Hide()
        tracker:SetHeight(TRACKER_HEADER_HEIGHT + shown * rowHeight + PAD)
    end
    -- Not before the client lists skills: an older saved place is the center
    -- of the box with its rows, so its edge needs their height.
    if #skills > 0 or WSK.CountSkillLines() > 0 then
        PinEdge()
    end
    RefreshDataBar(current)
end

local function CreateTracker()
    tracker = CreateFrame("Frame", TRACKER_NAME, UIParent, "BackdropTemplate")
    tracker:SetSize(WSK.db.boxWidth, TRACKER_HEADER_HEIGHT + PAD)
    tracker:SetFrameStrata("MEDIUM")
    tracker:SetClampedToScreen(true)
    tracker:SetMovable(true)
    tracker:EnableMouse(true)
    tracker:RegisterForDrag("LeftButton")
    -- With Dyre's Toolkit, the toolkit drags, snaps (to other Dyre's frames
    -- and the grid), and saves the box; without it, the box moves on its own.
    local toolkit = WSK.toolkit
    if toolkit then
        toolkit.RegisterMovable(tracker, function(position)
            WSK.db.position = position
            PinEdge()
        end)
    end
    tracker:SetScript("OnDragStart", function(self)
        if toolkit then
            toolkit.BeginDrag(self)
        elseif not WSK.db.locked then
            self:StartMoving()
        end
    end)
    tracker:SetScript("OnDragStop", function(self)
        if toolkit then
            toolkit.EndDrag(self)
            return
        end
        self:StopMovingOrSizing()
        SavePosition()
    end)
    StyleBox(tracker, WSK.db.backgroundAlpha)
    tracker.title = Title(tracker)
    tracker.title:SetWordWrap(false)

    tracker.gear = CreateFrame("Button", nil, tracker)
    tracker.gear:SetSize(ICON_SIZE, ICON_SIZE)
    tracker.gear:SetPoint("TOPRIGHT", -PAD + 2, -6)
    tracker.gear:SetNormalTexture(GEAR_ICON)
    tracker.gear:SetHighlightTexture(HIGHLIGHT, "ADD")
    tracker.gear:SetScript("OnClick", function()
        WSK.ToggleConfig()
    end)
    SetTooltip(tracker.gear, "WSK: Choose skills",
        string.format("Choose up to %d weapon skills and %d other skills to track. Drag the box to move it.",
            WSK.MAX_TRACKED, WSK.MAX_TRACKED))

    -- Icon toggle between weapon skills and other skills, left of the gear.
    tracker.view = CreateFrame("Button", nil, tracker)
    tracker.view:SetSize(ICON_SIZE, ICON_SIZE)
    tracker.view:SetPoint("RIGHT", tracker.gear, "LEFT", -ICON_GAP, 0)
    tracker.view:SetHighlightTexture(HIGHLIGHT, "ADD")
    -- Folds the box to its header, and opens it again, left of the view icon.
    tracker.fold = CreateFrame("Button", nil, tracker)
    tracker.fold:SetSize(FOLD_HITBOX, ICON_SIZE)
    tracker.fold:SetPoint("RIGHT", tracker.view, "LEFT", -ICON_GAP, 0)
    tracker.fold:SetHighlightTexture(HIGHLIGHT, "ADD")
    tracker.fold.icon = tracker.fold:CreateTexture(nil, "ARTWORK")
    tracker.fold.icon:SetPoint("CENTER")
    tracker.fold:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(WSK.db.folded and "WSK: Open the box" or "WSK: Fold the box")
        GameTooltip:AddLine(WSK.db.folded and "Click to show your skills again."
            or "Click to shrink the box to the skill you're leveling.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    tracker.fold:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    tracker.fold:SetScript("OnClick", function(self)
        WSK.SetFolded(not WSK.db.folded)
        if GameTooltip:IsOwned(self) then
            self:GetScript("OnEnter")(self)
        end
    end)
    -- The title stops before the icons, cut with "..." if the box is narrow.
    tracker.title:SetPoint("RIGHT", tracker.fold, "LEFT", -TITLE_GAP, 0)
    tracker.title:SetJustifyH("LEFT")
    -- The folded box's bar, in the title's place.
    tracker.foldRow = NewRow()
    tracker.foldRow.name:Hide()
    tracker.foldRow.bar:SetHeight(COMPACT_BAR_HEIGHT)
    tracker.foldRow.bar:SetPoint("LEFT", tracker, "TOPLEFT", PAD, -TRACKER_HEADER_HEIGHT / 2)
    tracker.foldRow.bar:SetPoint("RIGHT", tracker.fold, "LEFT", -TITLE_GAP, 0)
    PlaceTextInBar(tracker.foldRow)
    tracker.foldRow.bar:Hide()
    tracker.view:SetScript("OnClick", function(self)
        -- A folded box opens too, so the click shows something.
        WSK.db.folded = false
        WSK.ToggleView()
        local onEnter = self:GetScript("OnEnter")
        if GameTooltip:IsOwned(self) and onEnter then
            onEnter(self)
        end
    end)
    tracker.view:SetScript("OnEnter", function(self)
        local weapons = WSK.GetView() == WSK.WEAPONS
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(weapons and "WSK: Showing weapon skills" or "WSK: Showing other skills")
        GameTooltip:AddLine(weapons and "Click to show other skills, such as professions."
            or "Click to show weapon skills.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    tracker.view:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    tracker.empty = tracker:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tracker.empty:SetPoint("TOPLEFT", PAD, -TRACKER_HEADER_HEIGHT)
    tracker.empty:SetWidth(InnerWidth())
    tracker.empty:SetJustifyH("LEFT")
    tracker.empty:SetAlpha(WSK.db.contentAlpha)

    ApplyPosition()
    if WSK.db.shown then
        tracker:Show()
    else
        tracker:Hide()
    end
end

-- Skill selector -------------------------------------------------------------
-- One implementation serves both the gear panel and the AddOn settings page.
-- Each selector pages its own rows; all of them re-render on skill changes.

local function RenderSelector(selector)
    local entries = selector.entries
    local pageCount = math.max(1, math.ceil(#entries / selector.rowCount))
    selector.page = math.min(selector.page, pageCount)
    local counts = {[WSK.WEAPONS] = WSK.CountTracked(WSK.WEAPONS), [WSK.OTHER] = WSK.CountTracked(WSK.OTHER)}
    for index, row in ipairs(selector.rows) do
        local entry = entries[(selector.page - 1) * selector.rowCount + index]
        row.skillID = nil
        row.header.index = nil
        row.header.collapsed = nil
        row.header:Hide()
        if entry and entry.kind == "header" then
            row.check:Hide()
            row.label:Hide()
            row.header.name:SetText(entry.name)
            -- The same +/- atlases Blizzard's Skills tab uses for its headers.
            if WSK.CanToggleHeaders() then
                row.header.index = entry.index
                row.header.collapsed = entry.collapsed
                SetStateIcon(row.header.stateIcon, entry.collapsed)
                row.header.stateIcon:Show()
                row.header:Enable()
            else
                row.header.stateIcon:Hide()
                row.header:Disable()
            end
            row.header:Show()
        elseif entry then
            local tracked = WSK.IsTracked(entry.skill.id)
            row.skillID = entry.skill.id
            row.check:SetChecked(tracked)
            row.check:SetEnabled(tracked or counts[WSK.SkillType(entry.skill)] < WSK.MAX_TRACKED)
            row.check:Show()
            row.label:SetTextColor(1, 1, 1)
            row.label:SetText(string.format("%s  (%d / %d)", entry.skill.name,
                entry.skill.rank, entry.skill.maxRank))
            row.label:Show()
        else
            row.check:Hide()
            row.label:Hide()
        end
    end
    selector.count:SetText(string.format("Weapons %d of %d, other skills %d of %d", counts[WSK.WEAPONS],
        WSK.MAX_TRACKED, counts[WSK.OTHER], WSK.MAX_TRACKED))
    selector.pageText:SetText(selector.page .. " / " .. pageCount)
    selector.previous:SetEnabled(selector.page > 1)
    selector.next:SetEnabled(selector.page < pageCount)
end

local function RebuildSelector(selector)
    selector.entries = WSK.ListSetupEntries()
    RenderSelector(selector)
end

local function CreateSelectorRow(selector, index)
    local parent, left = selector.parent, selector.left
    local row = {}
    local offset = selector.top - (index - 1) * LIST_ROW_HEIGHT
    row.check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    row.check:SetSize(22, 22)
    row.check:SetPoint("TOPLEFT", left, offset)
    row.check:SetScript("OnClick", function(self)
        local ok, message = WSK.SetTracked(row.skillID, self:GetChecked())
        if not ok then
            WSK.Report(message)
        end
        RenderSelector(selector)
    end)
    row.label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.label:SetPoint("TOPLEFT", left + 26, offset - 5)
    row.label:SetJustifyH("LEFT")

    -- A group header mirrors the Skills tab: the whole row is the button, with
    -- the list background, a hover highlight, and a +/- state icon on the right.
    local header = CreateFrame("Button", nil, parent)
    header:SetSize(selector.width, LIST_ROW_HEIGHT - 2)
    header:SetPoint("TOPLEFT", left, offset)
    local background = header:CreateTexture(nil, "BACKGROUND")
    SetHeaderBackground(background)
    background:SetAllPoints()
    local highlight = header:CreateTexture(nil, "HIGHLIGHT")
    SetHeaderBackground(highlight)
    highlight:SetAllPoints()
    highlight:SetBlendMode("ADD")
    highlight:SetAlpha(0.3)
    header.stateIcon = header:CreateTexture(nil, "BORDER")
    header.stateIcon:SetPoint("RIGHT", -8, -1)
    header.name = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLeft")
    header.name:SetPoint("LEFT", 10, 0)
    header:SetScript("OnClick", function(self)
        if not self.index then
            return
        end
        if self.collapsed then
            WSK.ExpandHeader(self.index)
        else
            WSK.CollapseHeader(self.index)
        end
        RebuildSelector(selector)
    end)
    header:SetScript("OnEnter", function(self)
        if not self.index then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(self.collapsed and "WSK: Expand group" or "WSK: Collapse group")
        GameTooltip:AddLine("Same as clicking this group on the Skills tab.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    header:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    header:Hide()
    row.header = header
    selector.rows[index] = row
end

-- Builds a selector in parent: a count line at countTop, rowCount rows below
-- it, and paging controls at pagerTop. Offsets are from the parent's top left.
local function CreateSelector(parent, left, countTop, width, rowCount, pagerTop)
    local selector = {parent = parent, left = left, width = width, rowCount = rowCount,
        top = countTop - 20, page = 1, entries = {}, rows = {}}
    selector.count = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    selector.count:SetPoint("TOPLEFT", left, countTop)
    for index = 1, rowCount do
        CreateSelectorRow(selector, index)
    end
    selector.previous = CreateFrame("Button", nil, parent, BUTTON_TEMPLATE)
    selector.previous:SetSize(36, 22)
    selector.previous:SetText("<")
    selector.previous:SetPoint("TOPLEFT", left, pagerTop)
    selector.previous:SetScript("OnClick", function()
        selector.page = math.max(1, selector.page - 1)
        RenderSelector(selector)
    end)
    selector.next = CreateFrame("Button", nil, parent, BUTTON_TEMPLATE)
    selector.next:SetSize(36, 22)
    selector.next:SetText(">")
    selector.next:SetPoint("TOPLEFT", left + width - 36, pagerTop)
    selector.next:SetScript("OnClick", function()
        selector.page = selector.page + 1
        RenderSelector(selector)
    end)
    selector.pageText = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    selector.pageText:SetPoint("TOP", parent, "TOPLEFT", left + width / 2, pagerTop - 4)
    selectors[#selectors + 1] = selector
    return selector
end

-- Gear panel -----------------------------------------------------------------

local function CreateConfig()
    local listTop = -(HEADER_HEIGHT + 22)
    -- With Dyre's Toolkit, the toolkit's own switch locks every Dyre's
    -- AddOn, so the panel has no lock checkbox and no row for it.
    local lockRow = WSK.toolkit and 0 or LOCK_ROW_HEIGHT
    local pagerTop = listTop - LIST_ROWS * LIST_ROW_HEIGHT - 6 - lockRow
    config = CreateFrame("Frame", CONFIG_NAME, UIParent, "BackdropTemplate")
    config:SetSize(CONFIG_WIDTH, -pagerTop + 22 + PAD)
    config:SetPoint("CENTER")
    config:SetFrameStrata("DIALOG")
    config:SetClampedToScreen(true)
    config:EnableMouse(true)
    config:Hide()
    StyleBox(config, CONFIG_ALPHA)
    Title(config)
    table.insert(UISpecialFrames, CONFIG_NAME)

    local close = CreateFrame("Button", nil, config, BUTTON_TEMPLATE)
    close:SetSize(28, 22)
    close:SetText("X")
    close:SetPoint("TOPRIGHT", -6, -6)
    close:SetScript("OnClick", function() config:Hide() end)

    config.selector = CreateSelector(config, PAD, -HEADER_HEIGHT, CONFIG_WIDTH - 2 * PAD,
        LIST_ROWS, pagerTop)
    config.count = config.selector.count
    config.pageText = config.selector.pageText
    config.previous = config.selector.previous
    config.next = config.selector.next

    if not WSK.toolkit then
        config.lock = CreateFrame("CheckButton", nil, config, "UICheckButtonTemplate")
        config.lock:SetSize(22, 22)
        config.lock:SetPoint("TOPLEFT", PAD, pagerTop + LOCK_ROW_HEIGHT)
        config.lock:SetScript("OnClick", function(self)
            WSK.SetLocked(self:GetChecked() and true or false)
        end)
        local lockLabel = config:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lockLabel:SetPoint("LEFT", config.lock, "RIGHT", 4, 0)
        lockLabel:SetText(LOCK_LABEL)
    end

    config:SetScript("OnShow", function()
        config.selector.page = 1
        if config.lock then
            config.lock:SetChecked(WSK.db.locked)
        end
        RebuildSelector(config.selector)
    end)
    config:SetScript("OnHide", function()
        GameTooltip:Hide()
    end)
end

-- AddOn settings page ----------------------------------------------------------
-- A canvas category in Blizzard's Settings panel (Options > AddOns). Layout and
-- theme are shown disabled until those features exist; nothing is saved for them.

local function SettingsCheck(parent, x, y, text)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(24, 24)
    check:SetPoint("TOPLEFT", x, y)
    check.text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    check.text:SetPoint("LEFT", check, "RIGHT", 4, 0)
    check.text:SetText(text)
    return check
end

local function SettingsHeading(parent, x, y, text)
    local heading = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", x, y)
    heading:SetText(text)
    return heading
end

local function DisabledChoice(parent, x, y, text, checked)
    local check = SettingsCheck(parent, x, y, text)
    check:SetChecked(checked)
    check:Disable()
    check.text:SetTextColor(0.5, 0.5, 0.5)
    return check
end

local function OpacityLabel(slider)
    return string.format("%s opacity: %d%%", slider.labelText, math.floor(WSK.db[slider.key] * 100 + 0.5))
end

-- Sets each slider and label from saved values. The updating flag stops the
-- programmatic SetValue from being treated as a user change.
local function WidthLabel()
    return string.format("Box width: %d", WSK.db.boxWidth)
end

local function ScaleLabel()
    return string.format("Size: %d%%", math.floor(WSK.db.scale * 100 + 0.5))
end

local function UpdateOpacitySliders()
    for _, slider in ipairs(settings.opacity) do
        slider.updating = true
        slider:SetValue(WSK.db[slider.key])
        slider.updating = false
        slider.label:SetText(OpacityLabel(slider))
    end
    local width = settings.width
    if width then
        width.updating = true
        width:SetValue(WSK.db.boxWidth)
        width.updating = false
        width.label:SetText(WidthLabel())
    end
    local scale = settings.scale
    if scale then
        scale.updating = true
        scale:SetValue(WSK.db.scale)
        scale.updating = false
        scale.label:SetText(ScaleLabel())
    end
end

-- The checkboxes and color swatches of the box's look, from saved values.
local function UpdateLookControls()
    settings.compact:SetChecked(WSK.db.compact)
    settings.growUp:SetChecked(WSK.db.growUp)
    settings.levelGoal:SetChecked(WSK.db.levelGoal)
    for key, swatch in pairs(settings.colors) do
        swatch.color:SetColorTexture(unpack(WSK.db.colors[key]))
    end
end

-- A gold mark at the slider's default, as Dyre's Toolkit draws on its own
-- sliders (Widgets.lua PlaceTick): the thumb's center sits there at the
-- default. Placed again when the slider's size changes; no polling.
local TICK_WIDTH, TICK_HEIGHT = 2, 12

local function PlaceTick(slider)
    local tick = slider.defaultTick
    local thumb = slider:GetThumbTexture()
    local half = thumb and thumb:GetWidth() / 2 or 0
    local fraction = (tick.default - tick.min) / (tick.max - tick.min)
    tick:ClearAllPoints()
    tick:SetPoint("CENTER", slider, "LEFT", half + fraction * (slider:GetWidth() - 2 * half), 0)
end

local function AddDefaultTick(slider, min, max, default)
    local tick = slider:CreateTexture(nil, "BORDER")
    tick:SetSize(TICK_WIDTH, TICK_HEIGHT)
    tick:SetColorTexture(GOLD[1], GOLD[2], GOLD[3])
    tick.min, tick.max, tick.default = min, max, default
    slider.defaultTick = tick
    slider:HookScript("OnSizeChanged", PlaceTick)
    PlaceTick(slider)
end

-- The box width slider, in pixels, as the opacity sliders.
local function WidthSlider(parent, x, y)
    local limits = WSK.BOX_WIDTH
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", x, y)
    local slider = CreateFrame("Slider", nil, parent, "MinimalSliderTemplate")
    slider:SetPoint("TOPLEFT", x, y - 20)
    slider:SetWidth(OPACITY_SLIDER_WIDTH)
    slider:SetMinMaxValues(limits.min, limits.max)
    slider:SetValueStep(limits.step)
    slider:SetObeyStepOnDrag(true)
    slider.label = label
    slider:SetScript("OnValueChanged", function(self, value)
        if not self.updating then
            WSK.SetBoxWidth(value)
        end
    end)
    AddDefaultTick(slider, limits.min, limits.max, limits.default)
    return slider
end

-- The size slider: the whole box's scale, as the opacity sliders.
local function ScaleSlider(parent, x, y)
    local limits = WSK.BOX_SCALE
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", x, y)
    local slider = CreateFrame("Slider", nil, parent, "MinimalSliderTemplate")
    slider:SetPoint("TOPLEFT", x, y - 20)
    slider:SetWidth(OPACITY_SLIDER_WIDTH)
    slider:SetMinMaxValues(limits.min, limits.max)
    slider:SetValueStep(limits.step)
    slider:SetObeyStepOnDrag(true)
    slider.label = label
    slider:SetScript("OnValueChanged", function(self, value)
        if not self.updating then
            WSK.SetBoxScale(value)
        end
    end)
    AddDefaultTick(slider, limits.min, limits.max, limits.default)
    return slider
end

-- Opens the game's color picker for one bar color. Changes show at once, and
-- the picker's Cancel button restores the color it opened with.
local function PickColor(key)
    local before = WSK.db.colors[key]
    ColorPickerFrame:SetupColorPickerAndShow({
        r = before[1], g = before[2], b = before[3],
        hasOpacity = false,
        swatchFunc = function()
            WSK.SetColor(key, ColorPickerFrame:GetColorRGB())
        end,
        cancelFunc = function()
            WSK.SetColor(key, before[1], before[2], before[3])
        end,
    })
end

local function ColorSwatch(parent, x, y, key, text)
    local swatch = CreateFrame("Button", nil, parent)
    swatch:SetSize(SWATCH_SIZE, SWATCH_SIZE)
    swatch:SetPoint("TOPLEFT", x, y)
    local edge = swatch:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints()
    edge:SetColorTexture(GOLD[1], GOLD[2], GOLD[3])
    swatch.color = swatch:CreateTexture(nil, "ARTWORK")
    swatch.color:SetPoint("CENTER")
    swatch.color:SetSize(SWATCH_SIZE - 2, SWATCH_SIZE - 2)
    swatch.text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    swatch.text:SetPoint("LEFT", swatch, "RIGHT", 4, 0)
    swatch.text:SetText(text)
    swatch:SetScript("OnClick", function() PickColor(key) end)
    if type(ColorPickerFrame) ~= "table" or type(ColorPickerFrame.SetupColorPickerAndShow) ~= "function" then
        swatch:Disable()
        swatch.text:SetTextColor(0.5, 0.5, 0.5)
    end
    return swatch
end

-- A labelled MinimalSliderTemplate slider (Blizzard's settings slider) for one
-- opacity setting.
local function OpacitySlider(parent, x, y, key, labelText)
    local limits = WSK.OPACITY[key]
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", x, y)
    local slider = CreateFrame("Slider", nil, parent, "MinimalSliderTemplate")
    slider:SetPoint("TOPLEFT", x, y - 20)
    slider:SetWidth(OPACITY_SLIDER_WIDTH)
    slider:SetMinMaxValues(limits.min, limits.max)
    slider:SetValueStep(WSK.OPACITY_STEP)
    slider:SetObeyStepOnDrag(true)
    slider.key, slider.label, slider.labelText = key, label, labelText
    slider:SetScript("OnValueChanged", function(self, value)
        if not self.updating then
            WSK.SetOpacity(key, value)
        end
    end)
    AddDefaultTick(slider, limits.min, limits.max, limits.default)
    return slider
end

local function RefreshSettings()
    if not settings then
        return
    end
    settings.shown:SetChecked(WSK.db.shown)
    if settings.locked then
        settings.locked:SetChecked(WSK.db.locked)
    end
    UpdateOpacitySliders()
    UpdateLookControls()
    RebuildSelector(settings.selector)
end

local function CreateSettings()
    if type(Settings) ~= "table" or type(Settings.RegisterCanvasLayoutCategory) ~= "function"
        or type(Settings.RegisterAddOnCategory) ~= "function" then
        return
    end
    settings = CreateFrame("Frame", SETTINGS_NAME)
    local left, column = 16, 330
    local title = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlightHuge")
    title:SetPoint("TOPLEFT", left, -16)
    title:SetText(TITLE)

    SettingsHeading(settings, left, -56, "Display")
    settings.shown = SettingsCheck(settings, left, -80, "Show the skill box")
    settings.shown:SetScript("OnClick", function(self)
        if self:GetChecked() then
            WSK.ShowTracker()
        else
            WSK.HideTracker(true)
        end
    end)
    settings.levelGoal = SettingsCheck(settings, left, -104, "Trade skill goal: your level x5")
    settings.levelGoal:SetScript("OnClick", function(self)
        WSK.SetLevelGoal(self:GetChecked() and true or false)
    end)
    SetTooltip(settings.levelGoal, "Trade skill goal: your level x5",
        "Profession bars get a line at your level x5 and turn green when you reach it.")
    -- With Dyre's Toolkit, its "Unlock frames" switch locks every Dyre's
    -- AddOn, so this page has no lock checkbox and the reset button moves up.
    local resetTop = -136
    if not WSK.toolkit then
        settings.locked = SettingsCheck(settings, left, -128, LOCK_LABEL)
        settings.locked:SetScript("OnClick", function(self)
            WSK.SetLocked(self:GetChecked() and true or false)
        end)
        resetTop = -156
    end
    settings.reset = CreateFrame("Button", nil, settings, BUTTON_TEMPLATE)
    settings.reset:SetSize(140, 22)
    settings.reset:SetText("Reset position")
    settings.reset:SetPoint("TOPLEFT", left + 4, resetTop)
    settings.reset:SetScript("OnClick", function()
        WSK.ResetTrackerPosition()
    end)

    SettingsHeading(settings, left, -184, "Tracked skills")
    local listTop = -210
    local pagerTop = listTop - 20 - SETTINGS_ROWS * LIST_ROW_HEIGHT - 8
    local listBottom = pagerTop - 22
    -- A thin rounded gold border around the list; drawn first, with no fill,
    -- so it sits behind the selector's controls.
    settings.skillsBorder = CreateFrame("Frame", nil, settings, "BackdropTemplate")
    settings.skillsBorder:SetPoint("TOPLEFT", left - LIST_BORDER_PAD, listTop + LIST_BORDER_PAD)
    settings.skillsBorder:SetSize(SETTINGS_LIST_WIDTH + 2 * LIST_BORDER_PAD,
        listTop - listBottom + 2 * LIST_BORDER_PAD)
    settings.skillsBorder:SetBackdrop(LIST_BORDER)
    settings.skillsBorder:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
    settings.selector = CreateSelector(settings, left, listTop, SETTINGS_LIST_WIDTH, SETTINGS_ROWS, pagerTop)

    SettingsHeading(settings, column, -56, "Layout")
    settings.compact = SettingsCheck(settings, column, -78, "Compact rows")
    settings.compact:SetScript("OnClick", function(self)
        WSK.SetCompact(self:GetChecked() and true or false)
    end)
    settings.growUp = SettingsCheck(settings, column, -102, "Grow upward")
    settings.growUp:SetScript("OnClick", function(self)
        WSK.SetGrowUp(self:GetChecked() and true or false)
    end)
    settings.vertical = DisabledChoice(settings, column, -126, "Vertical", true)
    settings.horizontal = DisabledChoice(settings, column + 100, -126, "Horizontal (later)", false)

    SettingsHeading(settings, column, -160, "Bar colors")
    settings.colors = {
        low = ColorSwatch(settings, column + 4, -184, "low", "Low"),
        near = ColorSwatch(settings, column + 74, -184, "near", "Near cap"),
        capped = ColorSwatch(settings, column + 174, -184, "capped", "Capped"),
    }
    settings.resetColors = CreateFrame("Button", nil, settings, BUTTON_TEMPLATE)
    settings.resetColors:SetSize(140, 22)
    settings.resetColors:SetText("Reset colors")
    settings.resetColors:SetPoint("TOPLEFT", column + 4, -210)
    settings.resetColors:SetScript("OnClick", function()
        WSK.ResetColors()
    end)

    SettingsHeading(settings, column, -244, "Size and opacity")
    settings.scale = ScaleSlider(settings, column, -268)
    settings.width = WidthSlider(settings, column, -314)
    settings.opacity = {
        OpacitySlider(settings, column, -360, "backgroundAlpha", "Background"),
        OpacitySlider(settings, column, -406, "contentAlpha", "Skill rows"),
    }

    SettingsHeading(settings, column, -454, "Theme")
    settings.theme = DisabledChoice(settings, column, -476, "Classic gold (more later)", true)
    UpdateLookControls()
    UpdateOpacitySliders()

    -- Called by the Settings panel each time this category is shown.
    settings.OnRefresh = RefreshSettings
    -- Called by the Settings panel's Defaults button: the box's look only, so
    -- tracked skills and the box position are kept.
    settings.OnDefault = WSK.ResetAppearance
    settings:SetScript("OnShow", RefreshSettings)
    -- Under Dyre's Toolkit's "Dyre's AddOns" home when it is there.
    local home = WSK.toolkit and WSK.toolkit.SettingsCategory()
    if home and type(Settings.RegisterCanvasLayoutSubcategory) == "function" then
        settingsCategory = Settings.RegisterCanvasLayoutSubcategory(home, settings, TITLE)
    else
        settingsCategory = Settings.RegisterCanvasLayoutCategory(settings, TITLE)
        Settings.RegisterAddOnCategory(settingsCategory)
    end
end

-- Namespace API used by Core and Commands -----------------------------------

function WSK.InitializeUI()
    if tracker then
        return
    end
    CreateTracker()
    CreateDataBar()
    CreateConfig()
    CreateSettings()
    RefreshTracker()
end

function WSK.RefreshUI()
    if not tracker then
        return
    end
    RefreshTracker()
    if config:IsShown() and config.lock then
        config.lock:SetChecked(WSK.db.locked)
    end
    if settings then
        settings.shown:SetChecked(WSK.db.shown)
        if settings.locked then
            settings.locked:SetChecked(WSK.db.locked)
        end
        UpdateOpacitySliders()
        UpdateLookControls()
    end
    for _, selector in ipairs(selectors) do
        if selector.parent:IsVisible() then
            RebuildSelector(selector)
        end
    end
end

-- Which edge stays in place. The box does not move: a box at its default place
-- gets that place saved first, then the edge changes from there.
function WSK.SetGrowUp(enabled)
    enabled = enabled == true
    if enabled ~= WSK.db.growUp and not WSK.db.position then
        local default = WSK.db.growUp and DEFAULT_BOTTOM or DEFAULT_TOP
        WSK.db.position = {point = default.point, relativePoint = default.relativePoint,
            x = default.x / WSK.db.scale, y = default.y / WSK.db.scale}
    end
    WSK.db.growUp = enabled
    PinEdge()
    WSK.RefreshUI()
end

-- Changes the box's size with its saved edge in place: the saved offsets are
-- in the box's own units, so they change the other way.
function WSK.SetBoxScale(value)
    local before = WSK.db.scale
    WSK.db.scale = WSK.ClampScale(value)
    PinEdge()
    local position = WSK.db.position
    if position then
        local ratio = before / WSK.db.scale
        WSK.db.position = {point = position.point, relativePoint = position.relativePoint,
            x = position.x * ratio, y = position.y * ratio}
    end
    tracker:SetScale(WSK.db.scale)
    ApplyPosition()
    WSK.RefreshUI()
end

function WSK.ToggleConfig()
    if config:IsShown() then
        config:Hide()
    else
        config:Show()
    end
end

-- Opens Options > AddOns > Weapon Skills Forever, when the client supports it.
function WSK.OpenSettings()
    if not settingsCategory or type(Settings.OpenToCategory) ~= "function" then
        WSK.Report("The AddOn settings page is unavailable on this client. Use /wsk config.")
        return
    end
    -- No panels in combat (the toolkit refuses too; this says it once, as WSK).
    if type(InCombatLockdown) == "function" and InCombatLockdown() then
        WSK.Report("The settings open out of combat. /wsk config opens the skill list now.")
        return
    end
    if WSK.toolkit then
        WSK.toolkit.OpenSettings(settingsCategory)
        return
    end
    Settings.OpenToCategory(settingsCategory:GetID())
end

function WSK.ShowTracker()
    WSK.db.shown = true
    tracker:Show()
    WSK.RefreshUI()
end

-- quiet: from the settings checkbox, where the hint about /wsk is not needed.
function WSK.HideTracker(quiet)
    WSK.db.shown = false
    tracker:Hide()
    WSK.RefreshUI()
    if not quiet then
        WSK.Report("Skill box hidden. Type /wsk show to show it again.")
    end
end


-- The toolkit's lock callback: quiet, the toolkit says one line for all.
function WSK.ApplyLocked(locked)
    WSK.db.locked = locked == true
    WSK.RefreshUI()
end

-- From the settings and config checkboxes: with the toolkit, every Dyre's
-- AddOn's frames lock or unlock together.
function WSK.SetLocked(locked)
    if WSK.toolkit then
        WSK.toolkit.SetLocked(locked)
        return
    end
    WSK.ApplyLocked(locked)
end

function WSK.LockTracker()
    if WSK.toolkit then
        WSK.toolkit.Lock()
        return
    end
    WSK.ApplyLocked(true)
    WSK.Report("Skill box locked.")
end

function WSK.UnlockTracker()
    if WSK.toolkit then
        WSK.toolkit.Unlock()
        return
    end
    WSK.ApplyLocked(false)
    WSK.Report("Skill box unlocked. Drag it to move it.")
end

-- After Dyre's Toolkit wrote a copied or imported profile into WSK.db (in
-- place): the box's place, shown state, view, opacities, tracked skills, and
-- the open panels read the settings again. No reload.
function WSK.ApplyProfile()
    if not tracker then
        return
    end
    ApplyPosition()
    if WSK.db.shown then
        tracker:Show()
    else
        tracker:Hide()
    end
    WSK.RefreshUI()
end

function WSK.ResetTrackerPosition()
    WSK.db.position = nil
    ApplyPosition()
    WSK.Report("Skill box moved back to its default position.")
end
