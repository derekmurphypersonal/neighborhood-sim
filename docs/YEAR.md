# A Year on the Block (M2, first stage)

Status: built 2026-12-22, accepted in parts by Derek on 2026-12-23, 28 and 29; the whole is judged at the M2 release ([RELEASE_M2.md](RELEASE_M2.md)). Authorized as D-099; his four answers are D-100 to D-103. P-054 to P-060 in the text were confirmed as D-104 to D-110 (2026-12-23), when bills (D-111) and same-sex couples (D-112) were added; their details, P-061 and P-062, are confirmed as D-117 and D-118, and P-064 to P-069 as D-120 to D-125 ([DECISIONS.md](../DECISIONS.md)).

## 1. What was asked

Time skips, life events, more happenings from "real life", and real history from the Malden and Boston area. Derek's answers:

| Question | Answer |
|---|---|
| Big moments in the player's own family | The game pauses and asks first. Neighbors' lives unfold by themselves (D-100). |
| Sad events | Gentle: lost jobs, illnesses that pass, neighbors who move away. Nobody dies during 1950 (D-101). |
| How history shows | News of the day, neighbors talking about it, and effects on daily life. No scrapbook (D-102). |
| Time skips | Tomorrow, next week, or the next event; always stopping for the family (D-103). |

## 2. Passing over time

Under the clock: **Skip to: Tomorrow, Next week, Next event.** While time passes the screen shows the date and **Stop here** (also Esc or Space).

- **Every minute is simulated** (`sim/systems/skip.gd`, P-054), exactly as at any other speed. Nothing is estimated, so there is no hand-off between detail levels. A day on Maynard Street takes about a second in the cloud.
- **The main character lives on** as a resident does (`WorldState.living_on`): they work, eat, shop and see people. The player's hand is off them only for that time.
- A skip ends in the morning as the main character gets up. "Next event" looks at most four weeks ahead (`skip_event_days`).
- **Any skip ends early** for a choice in the family, a birthday, birth, engagement, wedding or illness at home, or someone in the family finding work or finishing or starting school. "Next event" also stops for real news and for weddings, courtships, babies, arrivals and departures on the street.
- **Friendships wait for the player** (D-114, P-064): people met meanwhile stay acquaintances, and friends stay friends.
- Afterwards a page, **While time went by**, tells up to three moments (who came by, whom you met, whom you saw most of), the money gained or spent, turns in the family's and the neighbors' lives, and the news (`sim/reports/while_away.gd`, from the event log alone).
- A game saved while time was passing loads and hands the main character back to the player.

## 3. Life events

`sim/systems/life.gd` (P-055 to P-057). They run where the scenario says `"life_events": true` (Maynard St.), begin after a quiet first week, and all rates are in `data/tuning/life.json`, labelled `gameplay_tuned`. **None is a historical rate.**

**Neighbors, by themselves:** falling ill and recovering; losing a job and finding another; a better job; courting, an engagement and a wedding; expecting and having a baby; moving away with a week's notice, the home standing empty a while, and new neighbors moving in; children starting school in September and leaving it in June.

**The family, asked first** (the choice waits until midnight, then settles itself with the answer that changes least):

| Choice | Answers |
|---|---|
| Someone wakes with a fever | Stay home and rest (shorter, no pay), or carry on (longer) |
| Better-paid work offered | Take it, or stay put |
| Work is slow | Stay for less pay, or leave and look for work |
| Having a baby | Yes, or not now |
| A neighbor would like to go courting | Yes, or no |
| A proposal | Bless it and share the home, wish them a home of their own, or wait |
| A baby is born | One of three names |
| Twelve everyday happenings | A lost dog, a neighbor borrowing money, a leaking sink, a school play and so on (`data/fiction/life/happenings.json`) |

Rules worth knowing:

- **Couples are any two adults** (D-112, P-062). A quarter of the courtships that begin are between two women or two men (`same_sex_percent`, a design choice, not a statistic); engagement, wedding, home and children follow the same rules for all. Two women or two men who want a baby adopt one, after the same wait. In the player's family it is chosen: on the creation screen by making the partner a woman or a man, or by answering when a neighbor asks. **This departs from history on purpose** (D-004): the game does not show how such couples lived in 1950, and that has not been researched.
- Everyone keeps their own surname on marrying: a simplification, not a claim about 1950.
- People who move away stay in the state, marked as gone (`life.gone_people`), so that every past event can still be told (P-056).
- New households are invented and come from `data/fiction/life/newcomers.json`: eight of them, two of them same-sex couples. Two single adults, Evelyn Hollinby and Martin Lorrow, were added to existing households so that more neighbors are free to court; the street starts with 55 residents. When they have all come, nobody else moves away.
- The five months from the news of a baby to its birth is the time from when the family tells people.

### Bills (D-111, P-061)

Where the scenario says `"household_bills": true` (Maynard St.; `sim/systems/economy.gd`). Every amount is invented.

- **Heating,** each Monday with the rent: $9 from November to March, $5 in April, May, September and October, $2 in summer. A household that cannot pay it all has a chilly home and everyone in it loses some fun; the rest is not carried forward.
- **Clothes and things for the house,** the first Monday of a month: $8 a person, plus 30% of what the household has beyond a cushion of $60. They wait when paying would leave less than a week's rent and food.
- The week's paper has a bar for bills, and the Family panel says what the heating is now.

### Seasons and gatherings (D-115, P-068)

- **The seasons are seen:** blossom in April and May, leaves turning from mid-September and down by mid-November, bare trees and faded grass until April, snow on roofs, trees and lawns while it lies.
- **Six gatherings a year** (`sim/systems/street_events.gd`, `data/fiction/life/street_events.json`), all invented: about 70 in 100 residents come out in front of the house next to the player's. The player hears of it the day before, and can join in from the menu, with E, or by the story card. "Next event" stops on the day. Joining warms everyone there who knows you; skipped through, it is only a pleasant day (P-064).

### Weather (D-116, P-070)

`sim/systems/weather.gd`; rates in `data/tuning/life.json`. **It is the game's own: worked out from the seed and the date, invented, and no statement about the weather of 1950.** The words under the date say so when pointed at. Real weather enters only as a real event with its source, and on such a day nothing invented falls.

- **Rain** falls on about one day in four or five, for one and a half to eight and a half hours; in summer as short showers. Three strengths.
- **Winter** (December to 12 March) goes in four-day spells, cold or mild: what falls is snow in the one and rain in the other. The first snow always comes in the night, so that the digging-out can follow at nine.
- **Snow has a depth,** in tenths of an inch. It grows minute by minute while snow falls, loses half an inch a day in the cold and over two in the mild, more with rain, and is gone by April. It never lies deeper than 18 inches.
- **People** do not sit out, call on neighbors or play outdoors in rain or heavy snow, and go in when it starts. They still work, shop, and come to the player's door. Children play in lighter snow.
- **Gatherings** with a date stay dry; snow may fall on them.
- **On screen:** a grey sky, wet streets, puddles that dry in three hours, umbrellas, streaks on the windows at home; snow on lawns, roofs, cars and trees, whiter as it deepens, and banks along the curbs. Rain is heard, more softly indoors.
- **Nothing is stored,** so saves are unchanged. Fixture Street has no weather.

### What goes on from day to day (D-128, P-074)

`sim/systems/goings_on.gd` and `pastimes.gd`; everything is invented, in `data/fiction/life/`; rates in `data/tuning/life.json`. Only where the scenario has life events.

- **Incidents** (`incidents.json`, 37). Two to four are planned for each day by season and weather, none again within twelve days. At its hour an incident takes the people it needs from whoever is out or idle nearby, and others come to look; if the right people are not to be had within the hour, it does not happen. It is drawn on the street with a "!" over it, or is in the store. Left alone it ends by itself, which moves how the two people regard each other and is told in the News. If the main character goes over (click it, or E when near) the player is asked what to do, and the answer settles it.
- **One thing leads to another:** a quarrel may end in a pie, or in a missing plaster duck, with the same two people.
- **Little stories** (`arcs.json`, 8), told in steps some days apart. Each step is a choice; the answer decides which comes next and when. They begin only with people the main character has met.
- **Surprises:** the everyday choices no longer come only in the morning. Some keep to their hours (`from`, `until`).
- **Pastimes** (`pastimes.json`, 53): what people are doing outside, at play and in which room at home, by age, season, hour and snow. It is seen and said, and changes nothing else.
- **While time is passed over** nothing of this asks anything; the page afterwards tells the last three incidents.

### Going in (D-126, P-072)

`sim/systems/house_calls.gd`, `view/home_view.gd`. Going into the store or a neighbor's home opens the same view as home does, with the people who are in it and what they are doing. Who asks one in, the hours, the rooms and the cup at the kitchen table are as in P-072. Things to notice in the rooms are in `room_notes.json`.

## 4. Real events

`data/historical/timeline/1950.json`: 24 dated records of type `timeline_event`, found and logged on 2026-12-22 (findings F-071 to F-094). `sim/systems/history.gd` looks them up; it never changes them.

**On screen** (`view/news_page.gd`) each carries the stamp **REAL HISTORY**, its date as well as it is known, its source and its status. Where the game shows an event on another day, or assumes something, the page says so under **For the game**. The wording is the game's own; no newspaper is quoted.

- **News of the day:** a page on the day. A result or an evening's event is told from 18:00, not in the morning before it happened.
- **Neighbors talk about it:** adults and older children may bring up a recent event, never one that has not happened. The line about how the talk went says so.
- **It affects daily life** (`effects`): five holidays without work or school; the dim sky of 24 September; the evening without light on 19 November; the great storm of 25 November, when neighbors stay in. **What an event does in play is a reading, so each is marked a hypothesis** with its reasoning (P-060).

**Limits, plainly:**

- Claude read the sources through automated page summaries and search excerpts, not the pages in full. Every record is `probable`; none is `verified` until a person has read its source.
- Only two of the 24 are about Malden itself: the council president for 1950, and the Thanksgiving football game with Medford. The rest are about Boston, the region or the country. No dated 1950 event in Linden was found.
- The school holidays are invented (`school_out_mmdd`, `school_back_mmdd`); Malden's calendar for 1950 has not been found.
- The timeline stops at the end of 1950. Life events go on after that; the news does not.

## 5. Not done

A routine detail level; retirement; deaths; buying homes; businesses that change; news after 1950. Life events in the day-by-day abstract level run, but only the minute-by-minute level is what the game plays.

Money: before there were bills, a family with two wages saved about $1,900 by December in an unattended year. With them the same family's savings move between about $250 and $500 from summer on (measured with seed 1950, April to early November).
