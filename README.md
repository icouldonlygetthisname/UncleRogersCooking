# Uncle Roger's Cooking

A WoW Forever addon that tells you what your alts need for cooking and fishing, and who to send a recipe to.

## What it does

- **Recipe tooltips, every profession.** Hover a recipe to see each character with that profession: "send it to them", "knows it", "has one (bags, bank or mail)", "knows it, has a spare", or the skill they still need. It says so when a recipe is bound and can't be posted.
- **Skill books.** The same for the Expert Cookbook, Expert Fishing and Expert First Aid books.
- **Fish tooltips.** Hover a fish or ingredient from Zygor's Cooking & Fishing guide to see who still needs it.
- **`/roger`** opens the buying list: books, recipes and fish, who each is for, how many to buy after counting what you hold, and where it's sold. Click a line to travel to the closest seller, or the closest place you've caught that fish. Shift-click links the item. Fishing pools recorded by GatherMate2 are listed at the bottom, by kind.
- **Cheaper food.** Hover a food to see if another gives the same stats, or more of them, for less. It counts the price of the ingredients when one of your characters can cook it, and names who can. If you haven't learnt the recipe, it says who sells it, where, the price and the skill you need, or the trainer, quest or monster it comes from. It works in any item tooltip, including Forever Leveling BiS's food list, which is the place to see which food suits your class and spec.
- **Auction house or vendor.** Each line in `/roger` compares the last auction price with the vendor's, so you know if the trip is worth it. Vendors take 10% off for a character who is Honored with them. If one of your characters is, and the item can be posted, it tells you who should buy it and from whom. At a merchant, the chat line says if it's cheaper elsewhere.
- **Reminders.** A chat line at login when an alt is ready for a book, and another when a merchant sells something an alt can use now.

## Dependencies

WoW Forever only (Interface 16001). None of these is required for the addon to load, but each one supplies part of what it shows. Without it, that part is missing.

| Addon | What it supplies | Without it |
|---|---|---|
| [Zygor Guides Viewer (Forever)](https://zygorguides.com/) (paid) | The cooking recipes and fish to get, and your alts' skills before they've logged in with this addon | `/roger` lists only books and pools, and only counts characters that have logged in with this addon |
| [SkillUp Forever](https://github.com/cjber/skillup-forever) | Which item teaches which recipe, and which recipes each character knows | No recipe tooltips, and food is compared by its auction price only |
| [Syndicator](https://github.com/TheMouseNest/Syndicator) | What each character holds in bags, bank and mail | Nothing you hold is counted, and characters on other rulesets or factions aren't filtered out |
| [QuestieDB](https://github.com/Questie/QuestieDB) | Where books and recipes are sold | No sellers |
| [Auctionator](https://www.curseforge.com/wow/addons/auctionator) | Auction prices, from your last scan | Vendor prices only, and few foods can be compared |
| [Shortest Path Forever](https://github.com/cjber/shortest-path-forever) | The journey to the closest seller or fishing spot | A map pin instead |
| [GatherMate2](https://github.com/icouldonlygetthisname/GatherMate2) | The fishing pools you've recorded. The linked version also records a pool on mouse over | No pools section |
| [Fishing Spots](https://github.com/icouldonlygetthisname/FishingSpots) | Where your characters have caught each fish | Only Raw Mithril Head Trout has a fishing spot |

SkillUp Forever and Shortest Path Forever share a library, [ForeverCore](https://github.com/cjber/forever-core). Install it with them.

Open each profession window once per character, so SkillUp Forever can record what they know. Until then the tooltip says so.

Log in to each character once, so their reputations are known. Scan the auction house with Auctionator to keep its prices current.

## Limits

- Foods are compared by their buff, not by how much health they restore.
- The auction price is the single cheapest at your last scan. Buying several can cost more, and postage isn't counted.
- An ingredient's vendor price is known only after you've opened a merchant that sells it.
- Fish amounts are Zygor's totals for the whole skill range, so a character partway through needs fewer.
- A character's level is only known once they've logged in with this addon.

## Credits

Food stats in `FoodData.lua` come from [WoWSims Forever](https://github.com/wowsims/forever) (MIT, Copyright (c) 2022 wowsims team).
