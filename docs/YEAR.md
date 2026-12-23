# A Year on the Block (M2, first stage)

Status: built 2026-12-22, not yet played by Derek. Authorized as D-099; his four answers are D-100 to D-103. The choices made while building are proposals P-054 to P-060 in [DECISIONS.md](../DECISIONS.md).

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
- Afterwards a page, **While time went by**, tells what happened in the family, on the street and in the news (`sim/reports/while_away.gd`, from the event log alone).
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

- Couples in the game are a man and a woman, both adults, and everyone keeps their own surname. The second is a simplification, not a claim about 1950. Whether and how same-sex couples appear is left to Derek (Q-022).
- People who move away stay in the state, marked as gone (`life.gone_people`), so that every past event can still be told (P-056).
- New households are invented and come from `data/fiction/life/newcomers.json`: six of them. When they have all come, nobody else moves away.
- The five months from the news of a baby to its birth is the time from when the family tells people.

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

A routine detail level; retirement; deaths; buying homes; businesses that change; community events; news after 1950. Life events in the day-by-day abstract level run, but only the minute-by-minute level is what the game plays.

Money: a family with two wages saves steadily, about $1,900 by December in an unattended year, because wages exceed the only two bills there are, rent and food. Other household bills would be a new design choice (Q-023).
