# M2 release: "A Year on the Block" (version 1.0)

Status: **released 2026-12-31 as version 1.0** (D-134), as a tag, `v1.0.0`, and as an app. What it contains is D-130. What came after is in [CHANGELOG.md](../CHANGELOG.md).

## 1. What the player gets

Create a family, move in at No. 62 Maynard St. on 3 April 1950, and live there as long as you like.

| Part | Decisions |
|---|---|
| One main character and their family, on the real Oliver St. end of Maynard St. with invented residents | D-069 to D-074 |
| The year goes by: skip to tomorrow, by a week or to the next event; a page tells what happened | D-099, D-104 |
| Life events: courting, marriage, babies, work lost and found, illness, people moving away and in | D-100, D-101, D-105, D-112 |
| 24 real events of 1950 as news, marked as history with their sources | D-102, D-110 |
| Friendships the player makes; friends who drop in, help and ask favors | D-114, D-120 |
| Neighbors with interests, a hope and a worry | D-121 |
| Evenings with the family; bills; things to save up for | D-117, D-122, D-123 |
| Seasons, six gatherings a year, rain and snow | D-124, P-070 |
| Every house and the store seen from inside | D-126, P-072 |
| Something always going on: incidents, stories in steps, pastimes; no two games alike | D-128, P-074 |
| Saved games that keep working as the game changes | D-127, P-073 |
| Arrow keys, one key for what is in front of you, the whole screen used | D-119, D-120, D-125 |

## 2. The checklist

| # | Item | Who | State |
|---|---|---|---|
| 1 | Everything built and committed; tests, data validation, story playthrough and self-check pass in the cloud | Claude | Done: [HANDOFF.md](HANDOFF.md) §3 |
| 2 | The title screen's fence and full screen look right on the 16-inch MacBook | Derek | Fence: done ("finally fixed"). Full screen: not reported on again |
| 3 | Play and judge it: is it worth calling done? | Derek | Done: "I think this is great." Whether he has played through a winter is not recorded |
| 4 | Run the tests and the hashes once on the Mac ([README](../README.md)); last done there at M1 | Derek | Not done; released without it |
| 5 | A saved game from the version before opens and plays on | Claude | Done, and tested from now on: eleven saves, from M1-B to today, open and play on (`test_old_saves.gd`) |
| 6 | Confirm P-070 to P-074; answer Q-025 | Derek | Done: D-129 to D-134 |
| 7 | Add a save made by the released version to `game/tests/saves/` | Claude | Done: `2026-12-31_goings_on`; what a save holds has not changed since |
| 8 | Title screen says the version; tag `v1.0.0` | Claude | Done |
| 9 | The app: builds, and plays through the self-check with nothing of the repository beside it | Claude | Done on Linux, with the very game data that is in the Mac app. **The Mac app itself has not been started by Claude** |

Not needed for a release that only Derek plays, but **needed before anyone else is given it:** a person reads the sources of the 24 events (Q-024), a title (Q-009), music (Q-019), the engine's license notices shown somewhere in the game, and an Apple developer signature so that it opens without a warning (P-075).

## 3. Known limits

- The news stops at the end of 1950; life goes on after it.
- Nobody dies, retires or buys a home; businesses do not change.
- The weather, prices, gatherings, jobs, interiors and people are invented. The screen says so.
- All verification since M1 has been on Linux. Smoothness and sound have been judged only by Derek's play on the Mac.

## 4. After it

M3, "The Decade on the Block": researched events and building changes for 1951 to 1959, the remaining life events, and what P-071 moves there. The research takes longest and can begin at any time.
