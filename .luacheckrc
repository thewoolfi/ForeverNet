-- luacheck config: ~/.luarocks/bin/luacheck .
-- Addon code runs in the WoW client (Lua 5.1); only the client API it really uses
-- is listed, so a misspelt or accidental global still shows up as a warning.
std = 'lua51'
max_line_length = false -- The code keeps short related statements on one line.
exclude_files = {'.venv/', 'work/', 'outputs/', 'ForeverLink/'}

-- Written by the addon: saved variables, slash command, Escape-closable windows.
globals = {
    'ForeverNetDB', 'SLASH_FOREVERNET1', 'SLASH_FOREVERNET2', 'SlashCmdList', 'UISpecialFrames',
}

read_globals = {
    -- Lua/WoW base
    'date', 'time', 'debugstack', 'hooksecurefunc', 'issecretvalue', 'issecurevariable',
    'CreateFrame', 'CreateFont', 'InCombatLockdown', 'ReloadUI', 'GetTime', 'GetLocale',
    'GetCurrentRegion', 'GetScreenWidth', 'GetCursorPosition', 'IsShiftKeyDown',
    'GetCVar', 'SetCVar', 'SetPortraitTexture', 'GetCoinTextureString', 'PlaySound', 'SOUNDKIT',
    -- C_ namespaces and utility tables
    'C_AuctionHouse', 'C_Bank', 'C_ChatInfo', 'C_Container', 'C_CVar', 'C_Item',
    'C_RestrictedActions', 'C_Timer', 'C_TradeSkillUI',
    'Constants', 'Enum', 'ChatFrameUtil', 'NameUtil', 'ScrollUtil', 'Settings',
    'TooltipComparisonManager', 'InterfaceOptions_AddCategory', 'NineSliceUtil',
    -- Units, groups, realm
    'UnitClass', 'UnitFactionGroup', 'UnitFullName', 'UnitLevel', 'UnitNameUnmodified', 'UnitGUID',
    'GetPlayerInfoByGUID', 'GetNumGuildMembers', 'GetGuildRosterInfo', 'IsModifiedClick', 'EventRegistry',
    'GetRealmName', 'GetNormalizedRealmName', 'IsInGroup', 'IsInGuild', 'IsInRaid',
    'GetNumGroupMembers', 'LE_PARTY_CATEGORY_HOME', 'LE_PARTY_CATEGORY_INSTANCE',
    -- Chat and addon messages
    'DEFAULT_CHAT_FRAME', 'ChatEdit_InsertLink', 'ChatFrame_OpenChat',
    'RegisterAddonMessagePrefix', 'SendAddonMessage',
    -- Items, bags, cursor, loot
    'GetItemCount', 'GetItemIcon', 'GetItemInfo', 'GetItemQualityColor', 'ITEM_QUALITY_COLORS',
    'GetContainerItemInfo', 'GetContainerItemLink', 'GetContainerNumFreeSlots',
    'GetContainerNumSlots', 'PickupContainerItem', 'NUM_BAG_SLOTS', 'NUM_CONTAINER_FRAMES',
    'NUM_TOTAL_BAG_FRAMES', 'ClearCursor', 'CursorHasItem', 'DeleteCursorItem', 'GetCursorInfo',
    'GetNumLootItems', 'LootSlotHasItem', 'ERR_INV_FULL',
    -- Professions (modern and classic trade skill API)
    'Professions', 'IsTradeSkillLinked', 'GetNumTradeSkills', 'GetTradeSkillInfo',
    'GetTradeSkillItemLink', 'GetTradeSkillLine', 'GetTradeSkillNumMade',
    'GetTradeSkillNumReagents', 'GetTradeSkillReagentInfo', 'GetTradeSkillReagentItemLink',
    'GetTradeSkillRecipeLink',
    -- Blizzard frames and fonts (read and hooked only; see TROUBLESHOOTING.md, section 11)
    'UIParent', 'Minimap', 'GameTooltip', 'LootFrame', 'AuctionHouseFrame', 'BankFrame',
    'BankPanel', 'ProfessionsFrame', 'GameFontHighlight', 'GameFontHighlightSmall', 'GameFontNormalSmall',
    'STANDARD_TEXT_FONT',
}

-- The tests build their own WoW mock and client fixtures as globals.
files['tests/'] = {
    allow_defined = true, allow_defined_top = true,
    -- Mock globals, loop counters and stub arguments are expected in fixtures.
    ignore = {'111', '112', '113', '131', '212', '213'},
}
