local _, ns = ...

-- Russian overrides for enUS.lua. Only applied on a ruRU client.
if GetLocale() ~= "ruRU" then
    return
end

local L = ns.L
L.CAT_QUEST = "Предметы заданий"
L.CAT_EQUIPMENT = "Экипировка"
L.CAT_CONSUMABLE = "Расходуемые"
L.CAT_CRAFTING = "Ремесло"
L.CAT_MISC = "Разное"
L.CAT_JUNK = "Хлам"
L.EMPTY = "Пусто"
L.FREE_SLOTS = "%d/%d"
L.LEGEND = "Легенда"
L.SPECIALTY_SLOT = "Слот для специальной сумки"
