std = "lua51"
max_line_length = false
ignore = {
    "432/self", -- script handlers take their own self
    "542",      -- empty branches mark cases that are skipped on purpose
}

globals = {
    "ForeverCharacterDataExporterDB",
    "SLASH_FOREVERCHARACTERDATAEXPORTER1",
    "SlashCmdList",
}

-- WoW API the addon reads. Add new ones here as the code starts using them.
read_globals = {
    "C_AddOns", "C_ClassTalents", "C_Container", "C_Item", "C_SkillInfo", "C_Spell",
    "C_Timer", "C_TooltipInfo", "C_TradeSkillUI", "C_Traits",
    "CreateFrame", "DEFAULT_CHAT_FRAME", "Enum", "NUM_BAG_SLOTS", "STANDARD_TEXT_FONT",
    "UIParent", "UISpecialFrames", "WorldFrame", "date", "strlenutf8", "tinsert",
    "GetBlockChance", "GetBuildInfo", "GetCritChance", "GetDodgeChance", "GetExpertise",
    "GetGuildInfo", "GetHaste", "GetHitModifier", "GetInventoryItemCount", "GetInventoryItemLink",
    "GetManaRegen", "GetMeleeHaste", "GetMoney", "GetNormalizedRealmName", "GetParryChance",
    "GetProfessionInfo", "GetProfessions", "GetRangedCritChance", "GetRealmName", "GetRealZoneText",
    "GetSpellBonusDamage", "GetSpellBonusHealing", "GetSpellCritChance", "GetSpellHitModifier",
    "GetSpellInfo", "GetSubZoneText", "GetXPExhaustion", "IsMacClient",
    "UnitArmor", "UnitAttackBothHands", "UnitAttackPower", "UnitAttackSpeed", "UnitClass",
    "UnitDamage", "UnitDefense", "UnitFactionGroup", "UnitHealthMax", "UnitLevel", "UnitName",
    "UnitPowerMax", "UnitPowerType", "UnitRace", "UnitRangedAttackPower", "UnitRangedDamage",
    "UnitResistance", "UnitStat", "UnitXP", "UnitXPMax",
}
