--!strict
-- Player-facing texts in Czech. Pure (no Roblox services), so it is tested under Lune.
-- Shop wording stays neutral (ADR-001: no pressure, no fake urgency).
local Text = {}

local RARITY: { [string]: string } = {
	Common = "Běžné",
	Uncommon = "Neobvyklé",
	Rare = "Vzácné",
	Epic = "Epické",
	Legendary = "Legendární",
}

function Text.rarity(rarity: string): string
	return RARITY[rarity] or rarity
end

-- 75 -> "1:15", 5 -> "0:05"
function Text.duration(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- 0.25 -> "25 %", 0.055 -> "5,5 %", 0.004 -> "0,4 %" (Czech decimal comma)
function Text.percent(fraction: number): string
	local p = fraction * 100
	local rounded = math.floor(p * 10 + 0.5) / 10
	if rounded % 1 == 0 then
		return string.format("%d %%", rounded)
	end
	return (string.gsub(string.format("%.1f %%", rounded), "%.", ","))
end

-- Czech plural of "mince": 1 mince, 2-4 mince, 5+ mincí
function Text.coins(n: number): string
	local abs = math.abs(n)
	local word = if abs == 1 or (abs >= 2 and abs <= 4) then "mince" else "mincí"
	return `{n} {word}`
end

function Text.notEnoughCoins(missing: number): string
	return `Ještě ti chybí {Text.coins(missing)}. Mince vydělávají monstra na základně a souboje v aréně.`
end

return Text
