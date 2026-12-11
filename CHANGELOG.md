# ForeverNet 1.3.1

## English — changes since 1.3.0

- **Fixed "ForeverNet has been blocked from an action only available to the Blizzard UI"** when eating food or using items from your bags after visiting the bank. The cause was the ForeverNet tab at the auction house: it changed the auction window's own data and switched that window from addon code. The game then treated the auction house — and through it every window opened after it, the bank included — as unsafe, and blocked item use until a reload. ForeverNet no longer changes or switches any game window.
  - The ForeverNet button now sits after the auction house tabs and opens ForeverNet's panel on top; clicking any game tab simply hides it.
  - "Search at auction" (tracker, queue, plan) now puts the item name into the auction house search box. Press Enter to search.
  - The Settings button now opens ForeverNet's own settings window. The ForeverNet section in Esc → Options → AddOns is still there.
- **No more "the client has temporarily restricted addon messages" in chat.** During boss fights, keystones, rated PvP and on some maps the game switches addon messages off. ForeverNet now waits quietly and continues afterwards; the status is shown in its window and in `/fn netstatus`.
- **Much less network traffic.** Automatic refresh no longer asks the whole guild to resend everything: your profile is sent when it changes, plus a short refresh every 10 minutes so others keep seeing it. A full exchange happens when you log in, join a group or guild, or press Sync. Loading screens and group changes no longer start a full exchange, and the version check runs once per channel per session.
- **Crafting-material hammers reworked.** The hammer now belongs to the item slot itself: windows and tooltips over your bags cover it, it moves and hides together with the slot, and no hammers stay hanging on screen or on the wrong bank slot after switching tabs. Hammers update together with the game's own bag and bank redraws, which also removes the stutter when opening bags, the bank or the auction house.
- **Loot Discard Advisor is safer.** The Discard button can no longer delete the wrong item: it does nothing while something is on your cursor, checks that the slot still holds the listed item and confirms the item before deleting it.
- Temporary hammer diagnostics are no longer written into your saved data. `/fn badgetest` prints a short summary.

Your recipes, bank snapshots, favourites, queues and settings are kept.

## Русский — изменения после 1.3.0

- **Исправлена ошибка «ForeverNet заблокирован от действия, доступного только интерфейсу Blizzard»** при еде или использовании предметов из сумок после посещения банка. Причиной была вкладка ForeverNet на аукционе: она меняла данные самого окна аукциона и переключала его из кода аддона. После этого игра считала небезопасным окно аукциона, а через него и все окна, открытые следом, включая банк, и блокировала использование предметов до перезагрузки интерфейса. Теперь ForeverNet не изменяет и не переключает окна игры.
  - Кнопка ForeverNet стоит после вкладок аукциона и открывает панель ForeverNet поверх окна; клик по любой игровой вкладке её просто скрывает.
  - «Найти на аукционе» (трекер, очередь, план) теперь вставляет название в поле поиска аукциона — нажмите Enter, чтобы найти.
  - Кнопка «Настройки» открывает собственное окно настроек ForeverNet. Раздел ForeverNet в Esc → Параметры → Модификации остался.
- **В чате больше нет сообщения «клиент временно ограничил сообщения аддонов».** Во время боссов, ключей, рейтингового PvP и на некоторых картах игра сама отключает сообщения аддонов. ForeverNet теперь тихо ждёт и продолжает после снятия ограничения; статус виден в окне аддона и в `/fn netstatus`.
- **Намного меньше сетевого трафика.** Автообновление больше не просит всю гильдию заново прислать всё: ваш профиль отправляется при изменении и раз в 10 минут, чтобы его продолжали видеть. Полный обмен происходит при входе в игру, вступлении в группу или гильдию и по кнопке обновления. Экраны загрузки и смена состава группы больше не запускают полный обмен, а проверка версии выполняется один раз на канал за сессию.
- **Переделаны значки-молоточки материалов.** Молоточек теперь принадлежит самой ячейке: окна и подсказки поверх сумок его закрывают, он двигается и прячется вместе с ячейкой, и молоточки больше не «зависают» на экране и на чужих ячейках банка после смены вкладки. Значки обновляются вместе с перерисовкой сумок и банка самой игрой, поэтому пропали подтормаживания при открытии сумок, банка и аукциона.
- **Помощник сумок стал безопаснее.** Кнопка «Выбросить» больше не может удалить не тот предмет: пока на курсоре что-то есть, она ничего не делает, проверяет, что в ячейке всё ещё тот же предмет, и подтверждает его перед удалением.
- Временная диагностика молоточков больше не пишется в сохранённые данные. `/fn badgetest` выводит краткую сводку.

Рецепты, снимки банка, избранное, очереди и настройки сохраняются.
