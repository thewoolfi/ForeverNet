# ForeverNet 1.3.2

## English — changes since 1.3.1

- **Profession links in chat open through ForeverNet when the game does not open them.** On WoW Forever a linked profession opens only for players on the same layer; for everyone else the click does nothing. This is a server bug (the "Profession Linking" thread in the WoW Forever Bug Report forum), not an addon problem. When the game's window does not open within a moment, ForeverNet shows the player's professions on its Network page with the linked one expanded. If ForeverNet does not know that player yet, it asks the player who posted the link and shows the answer.
  - Both players need ForeverNet with sharing on. Guild and group members are shown right away; asking anyone else (for example from Trade chat) needs version 1.3.2 on both sides.
  - Your ForeverNet answers only for a profession you posted in chat within the last hour (or for your guild and group), sends only that profession and limits how often it answers.
  - When nothing can be shown, a line in chat says why. `/fn netstatus` counts clicks, requests and answers.
- **The ForeverNet tab at the auction house looks and works like the game's own tabs**, in every ForeverNet style.
  - It sits in the row of tabs after other addons' tabs, such as ForeverTrading's, instead of on top of them, and is labelled **FN**. The full name is in its tooltip and in the window title.
  - Clicking it selects it and deselects the game's tab; any game tab switches back.
  - The panel uses the game's background, buttons and fonts and covers the auction pages down to your gold. Close and the scan progress sit in a bar to the right of the gold, so nothing from the pages underneath shows through or can be clicked. The title is no longer cut off by the window portrait.
- **Fixed: Scan queue materials on the Market page did not scan.** It tried to switch the auction house window to a ForeverNet mode that no longer exists: the panel closed, and the game's window was switched from addon code — the kind of change behind the blocked bag items fixed in 1.3.1. It now opens the ForeverNet panel and starts the scan.
- Code cleanup without changes in behaviour.

After updating, restart the game: 1.3.2 adds a file that `/reload` does not load. Your recipes, bank snapshots, favourites, queues and settings are kept.

## Русский — изменения после 1.3.1

- **Ссылки на профессию в чате открываются через ForeverNet, если их не открывает игра.** В WoW Forever профессия по ссылке открывается только игрокам на одном слое, у остальных клик ничего не делает. Это ошибка сервера (тема «Profession Linking» в разделе WoW Forever Bug Report на форуме Blizzard), а не аддонов. Если окно игры не открылось за секунду-две, ForeverNet показывает профессии игрока на странице «Сеть» и раскрывает профессию из ссылки. Если этого игрока в ForeverNet ещё нет, аддон спрашивает автора ссылки и показывает ответ.
  - У обоих игроков должен стоять ForeverNet с включённым обменом. Согильдийцы и участники группы показываются сразу; чтобы спросить любого другого игрока (например, из канала «Торговля»), версия 1.3.2 нужна у обоих.
  - Ваш ForeverNet отвечает только по профессии, которую вы выкладывали в чат за последний час (или своим по гильдии и группе), отправляет только её и ограничивает частоту ответов.
  - Если показать нечего, в чате появится строка с причиной. `/fn netstatus` считает клики, запросы и ответы.
- **Вкладка ForeverNet на аукционе выглядит и работает как вкладки самой игры** — в любом стиле ForeverNet.
  - Она стоит в ряду вкладок после вкладок других аддонов, например ForeverTrading, а не поверх них, и подписана **FN**. Полное имя — в подсказке и в заголовке окна.
  - По клику она становится выбранной, а вкладка игры — невыбранной; любая вкладка игры переключает обратно.
  - Панель использует фон, кнопки и шрифты игры и закрывает страницы аукциона до строки с золотом. «Закрыть» и ход сканирования стоят в строке справа от золота, поэтому страницы под панелью не просвечивают и не нажимаются. Заголовок больше не обрезается портретом окна.
- **Исправлено: кнопка «Сканировать материалы» на странице «Рынок» не сканировала.** Она пыталась переключить окно аукциона в режим ForeverNet, которого больше нет: панель закрывалась, а окно игры переключалось из кода аддона — именно такие изменения приводили к блокировке предметов в сумках, исправленной в 1.3.1. Теперь кнопка открывает панель ForeverNet и запускает сканирование.
- Чистка кода без изменений в поведении.

После обновления перезапустите игру: в 1.3.2 появился новый файл, который `/reload` не подгружает. Рецепты, снимки банка, избранное, очереди и настройки сохраняются.
