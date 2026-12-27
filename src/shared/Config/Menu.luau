--!strict
-- 0.7.2 Menu choice: players pick which learned drinks are on their menu. Customers only order drinks
-- on the menu. The trade-off, kept simple for 9-12 year olds:
--   * A FOCUSED menu (few drinks) is easier to get perfect and earns bonus XP (practice).
--   * A BIG menu means more guests find their favourite: they're delighted and tip extra.
local Menu = {}

Menu.Min = 3 -- drinks that must stay on the menu (or every drink you know, if you know fewer)
Menu.FocusMax = 4 -- a menu this small (with more drinks known) counts as "Focused"
Menu.FocusXpBonus = 0.2 -- +20% XP per drink on a Focused menu
Menu.FavoriteTip = 2 -- extra coins when a guest gets their favourite (2-3 star drinks)
Menu.FavoriteLines = { "Yay, my favourite is on the menu!", "Ooh, you have my favourite!", "My favourite! Best café ever!" }

return Menu
