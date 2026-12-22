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
L.FREE_SLOTS = "%d/%d"
L.LEGEND = "Легенда"
L.SPECIALTY_SLOT = "Специальный слот (не учитывается)"
L.GROUPS_BUTTON = "Г"
L.GROUPS = "Раздельные группы"
L.GROUPS_ON = "вкл"
L.GROUPS_OFF = "выкл"
L.KEYRING_SECTION = "Связка ключей"
L.SORT = "Сортировать сумки"
L.SORT_BUTTON = "С"
L.SORT_CANCEL = "Идёт сортировка... Нажмите, чтобы остановить."
L.SORT_STOP_COMBAT = "Сортировка невозможна в бою."
L.SORT_STOP_COMBAT_STARTED = "Сортировка остановлена: начался бой."
L.SORT_STOP_CURSOR = "Сортировка остановлена: предмет на курсоре."
L.SORT_STOP_PLAYER = "Сортировка остановлена: вы переместили предмет."
L.SORT_STOP_CHANGED = "Сортировка остановлена: содержимое сумок изменилось."
L.SORT_STOP_WINDOW = "Сортировка остановлена: окно сумок закрыто."
L.SORT_STOP_INTERACTION = "Сортировка остановлена: открыто или закрыто окно торговца, банка, почты или обмена."
L.SORT_STOP_NOT_READY = "Сортировка остановлена: данные предметов ещё загружаются. Повторите попытку."
L.SORT_STOP_TIMEOUT = "Сортировка остановлена: игра не ответила вовремя."
L.SORT_STOP_STUCK = "Сортировка остановлена: предмет не удалось переместить."
L.SORT_STOP_UNAVAILABLE = "Сортировка недоступна в этом клиенте."
L.BAG_KIND_REAGENT = "Сумка с реагентами"
L.BAG_KIND_QUIVER = "Колчан"
L.BAG_KIND_AMMO = "Подсумок"
L.BAG_KIND_SOUL = "Сумка душ"
L.BAG_KIND_ENCHANTING = "Сумка зачаровывателя"
L.BAG_KIND_GENERIC = "Специальная сумка"
