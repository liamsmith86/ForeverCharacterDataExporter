local _, ns = ...

-- Learned spells, read from the spellbook: one group per tab, as the player
-- has them set up (one class tab or one per talent tree), each spell with
-- its tooltip. Lower ranks, spells to learn at a later level and hidden
-- tabs are left out.

local Call, Num, Plain, Text = ns.Call, ns.Num, ns.Plain, ns.Text

-- Writes the spells; returns how many have not loaded yet.
local function Learned(out)
    local book, first, loading = C_SpellBook, #out, 0
    local bank, spell = Enum.SpellBookSpellBank.Player, Enum.SpellBookItemType.Spell
    for line = 1, Num(Call(book.GetNumSpellBookSkillLines)) or 0 do
        local tab = Call(book.GetSpellBookSkillLineInfo, line)
        if type(tab) == "table" and not Plain(tab.shouldHide) then
            local offset, header = Num(tab.itemIndexOffset) or 0, false
            for slot = offset + 1, offset + (Num(tab.numSpellBookItems) or 0) do
                local item = Call(book.GetSpellBookItemInfo, slot, bank)
                local name = type(item) == "table" and Text(item.name)
                if name and Plain(item.itemType) == spell and not Call(book.IsSpellBookItemLowRank, slot, bank) then
                    if not header then
                        header = true
                        out[#out + 1] = "[" .. (Text(tab.name) or ("Tab " .. line)) .. "]"
                    end
                    local spellID, facts = Num(item.spellID), {}
                    facts[#facts + 1] = Text(item.subName) -- "Rank 3", "Passive", "Racial"...
                    facts[#facts + 1] = spellID and ("spell " .. spellID)
                    out[#out + 1] = "- " .. name .. (#facts > 0 and (" [" .. table.concat(facts, ", ") .. "]") or "")
                    if spellID and not Call(C_Spell.IsSpellDataCached, spellID) then
                        Call(C_Spell.RequestLoadSpellData, spellID)
                        out[#out + 1] = "    (details still loading - press Refresh)"
                        loading = loading + 1
                    else
                        local tooltip = ns.TooltipLines(C_TooltipInfo.GetSpellBookItem, slot, bank)
                        if tooltip and #tooltip > 0 then
                            out[#out + 1] = "    " .. table.concat(tooltip, " | ")
                        end
                    end
                end
            end
        end
    end
    if #out == first then
        out[#out + 1] = "(spells not readable)"
    end
    return loading
end

-- The spell export: the text and how many spells are still loading.
function ns.ExportSpells()
    return ns.Compose({
        { "CHARACTER", function(out)
            out[#out + 1] = ns.Who()
        end },
        { "LEARNED SPELLS", Learned },
    })
end
