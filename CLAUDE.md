# Uncle Roger's Cooking

The user's own addon, for WoW Forever only (Interface 16001). Deploy to `_forever_` only. They wanted to know what to buy for alts and who to send recipes to. Cooking and fishing follow Zygor. Levelling materials for other professions are deliberately left to SkillUp Forever; only the recipe tooltip covers every profession.

## Data sources

- **Names.** Zygor (`ZygorGuidesViewerClassicSettings.char`), Syndicator (`details.character`) and SkillUp Forever (`"First Surname-<server id>"`) all use the full name. SkillUp also keeps old keys without a surname (`"First-<realm name>"`). They are stale and must not match.
- **Zygor guides** are read live from `guide.rawdata`. Never copy guide text into this repo: it's a paid product. Titles are changed on registration (`Profession Guides\...` becomes `PROFESSIONS\...`). The guide has typos, such as `only of` and Longjaw Mud Snapper's `Cooking,50`.
- **Sellers come from QuestieDB, never from Zygor's coordinates** (user, 2026-12-30: Zygor had wrong locations, found while making FishingSpots; see its CLAUDE.md). `Item.vendors` gives the NPCs and capitals are listed first. On 2026-12-30 Zygor's sellers for this list did match QuestieDB, but it missed closer ones.
- **Fish spots** come from the user's FishingSpots catch log (`FishingSpotsDB.stats.loot`, account-wide), not Zygor. On 2026-12-30 the log was still empty: the user's earlier casts predate it. Until it fills, only Raw Mithril Head Trout has spots, taken from FishingSpots' Data.lua. GatherMate2's pools (Blackmouth, Firefin, Sagefish, Stonescale, wreckage) hold none of the guide's cooking fish, so they have their own section in the window. The user's patched GatherMate2 records pools on mouse over, account-wide.
- **SkillUp Forever** is used through `SkillUpForever.API` only. `RecipeRequirement` gives a `recipeItem` only for recipes with no trainer. Known recipes are recorded only when a profession window is open, so a character with none on record is "unsure", never "hasn't learned it".
- **Skill books** aren't in SkillUp's API, so the three are listed in Recipes.lua. The level 20 on the fishing book comes from SkillUp's `ns.RankBooks`. Zygor says level 20 for expert cooking as well; SkillUp's data lists none. Not checked in game.
- The user confirmed the books can be mailed (2026-12-30).
- **Reputation discount** is a flat 10%, as in original Classic, not retail's 5/10/15/20%. On 2026-12-30, 103 items priced 10s or more in SkillUp's recorded vendor prices were all at exactly 100% (67) or 90% (36) of list. That it starts at Honored is from the wiki's pre-2.3 rule, not checked in game. Zygor's "default" prices run about 5% above list, so don't use them.
- **List prices** in Prices.lua match SkillUp's `Data/Vendor.lua`, which its API doesn't expose. A merchant visit overrides them. Reputations are recorded per character at login, because no other addon saves them.
- **Seller factions.** QuestieDB's `Npc.factionID` is a faction *template* (12 is Stormwind), not the ID `C_Reputation` takes (72). Prices.lua maps the ones that sell on this list.
- **Auctionator** prices: use its API. On disk each realm is a list of CBOR blocks of up to 750 items with byte-string keys, so a plain lookup by item ID in the saved file finds nothing.

## Checking changes

- `luac -p *.lua`, then lua-language-server as in `E:\VScode\CLAUDE.md`. Expected warnings: undefined global `HandleModifiedItemClick` (it exists in Blizzard_ItemButton) and `redundant-parameter` on Syndicator's `GetInventoryInfoByItemID`.
- Offline test, from the repo root. It uses the installed Zygor and SkillUp data. The optional second argument prints the list for the real saved characters:
  `"C:/Program Files (x86)/Lua/5.1/lua.exe" tests/run.lua "<_forever_ AddOns>" "<_forever_ SavedVariables>"`
- Deploy: `robocopy E:\VScode\UncleRogersCooking "<_forever_ AddOns>\UncleRogersCooking" /E /XD .git tests /XF CLAUDE.md`. Run the newer-file dry run first, as in the workspace CLAUDE.md.
