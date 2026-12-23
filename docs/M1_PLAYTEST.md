# M1 Playtest: the first week

Status: 2026-11-15, with an M1-C section added 2026-12-17 (§5 and §6) and an M1-D section added 2026-12-18 (§7 and §8). **Pacing observations only. Nobody has played M1-B or M1-C by hand.** Everything below comes from unattended runs of the simulation and from screenshots taken under a virtual display. This is M1-B step 11 as far as it can go without a person; the final M1 judgment is Derek's and is left blank at the end of this file.

All of it is on the fictional Fixture Street. Every household, resident, wage, rent and price is invented for play and says nothing about Linden or the 1950s.

## 1. How the week was measured

Run on Linux with Godot 4.7.2 stable, on the code as of M1-B step 10, from the repository root:

| Command | What it does | Result |
|---|---|---|
| `godot --headless --path game --script res://tools/playtest_week.gd` | Runs the scenario's first week, Monday 3 April 1950 06:00 to Monday 10 April 06:00, minute by minute, with seed 1950 and nobody giving orders, and prints where the time went, how low needs fell, conversations and money | State hash `109ad66bc899bdf3db4356d62c3913b40abf64999e34050c683832868f176911` |
| The same week, through a one-off script (not in the repository) that prints the player's household's week summary and the strongest neighbor relationships | Gives the player-household figures in §2 | The same state hash, so it is the same week |
| Four weeks from the same start and seed, through a one-off script (not in the repository) that sums each household's week summaries | Gives the four-week money figures in §2 | Ran to Monday 1 May 1950 06:00 |
| `godot --path game -- --screenshot <file> --minutes 600`, under a virtual display | A picture of the screen at Monday 16:00 | Used to check the panel with seventeen residents |

What these runs cannot show: whether the week is enjoyable, whether what happens is visible and readable at playing speed, whether the controls feel right, and whether the music and chimes suit it.

## 2. What the unattended week showed

**Needs.** Nobody's needs bottomed out. The lowest any need fell for anyone was 15 (hunger). Over the week there were 4 person-hours with hunger below 20 out of 100, and none for rest, company or fun.

**Where the time went** (all seventeen residents together, 2,856 person-hours): sleep 1,141 h (39%), at home 651 h (22%), sitting out front 257 h (9%), work 251 h (8%), school 174 h (6%), eating 166 h (5%), talking 115 h (4%), pastimes 34 h, choosing what to do next 30 h, inside the store 19 h, children playing outdoors 7 h, shopping 2 h, visiting 2 h.

**Conversation.** 209 conversations in the week: Monday 26, Tuesday 28, Wednesday 26, Thursday 19, Friday 25, Saturday 49, Sunday 36. By the end, 52 pairs of neighbors had met. Regard between them ranged from -11 to 62, with a middle value of 5.

**The player's household** (the Oneworths) had 87 conversations with people outside it, 1,391 minutes in all, and 22 first meetings. Testa Oneworth and Dummy Twoson talked 14 times and ended the week at +40 and +62 regard for each other. The next strongest pair, Proxy Threeley and Draft Fivesmith, reached +29 and +40, also after 14 talks.

**Quiet stretches.** For 42% of the daytime (07:00 to 22:00) none of the player's household was out on the street, talking or shopping.

**Money in the first week** (invented amounts, in cents):

| Household | Wages | Other income | Rent | Groceries | Net | At the end |
|---|---|---|---|---|---|---|
| Oneworth (player) | 4,400 | 0 | 0 | 1,298 (2 trips) | +3,102 | 2,902; 15 meals in the pantry |
| Twoson | 0 | 1,700 | 0 | 880 (3 trips) | +820 | 820; 4 meals |
| Threeley | 4,800 | 0 | 0 | 1,782 (3 trips) | +3,018 | 4,218; 27 meals |
| Fourman | 7,600 | 0 | 0 | 374 (1 trip) | +7,226 | 7,526; 2 meals |
| Fivesmith | 4,000 | 0 | 0 | 1,562 (2 trips) | +2,438 | 2,338; 17 meals |

No household paid rent in the first week. That is not because rent is free: the game starts on Monday at 06:00, after that Monday's rent has fallen due at midnight, and the start of a game does not run the day-level work for its first day. The first rent is collected on Monday 10 April, which belongs to the second week. Every household ending the first week ahead is partly a result of that. Nobody missed work, and no household ran short.

**Money over four weeks** (to Monday 1 May): the Twoson household, whose only income is other income, had six days with an empty pantry and twice could not afford all the groceries it wanted; it ended with 272 cents. The Fourman household, with two earners, ended with 35,970 cents and had one day with an empty pantry, because its only member free to shop on weekdays gets home at 17:30, half an hour before the store shuts at 18:00. The other three households had no empty-pantry days and were never short.

**The screen.** With seventeen residents the neighbor list in the panel scrolls, and the money panel shows only the player's household. The screenshot at Monday 16:00 shows the cutaway of the home labelled as an invented layout, the store marked open, and the banner saying the street is not a real place.

## 3. Open pacing questions for Derek

These are questions, not findings. They need someone playing the week to answer.

1. **Relationships may grow too fast for a decade.** A pair reached +62 in seven days. At that rate most neighbors who meet often would be close friends within a month or two of a ten-year game. Should regard change more slowly, or should frequent talk matter less after the first few times?
2. **Is there too much talk, or the right amount?** 209 conversations a week, 87 of them involving the player's household, is lively to watch but may be noise at higher speeds.
3. **Children's play is rare.** Seven hours of outdoor play across the week against 257 hours of sitting out front. Play may be too rare to notice.
4. **The player's household is off the street much of the day.** For 42% of the daytime there is nothing of theirs to watch outdoors. Is that a natural rhythm or dead time?
5. **Money is loose for most households.** Wages comfortably exceed rent and groceries for four of the five; the two-earner household piles up money quickly. Only the household on other income feels any pressure, and only after several weeks. Is that the intended feel for M1, or should money be tighter?
6. **The first week has no rent** because the game starts after Monday's rent time (see §2). Should the scenario start earlier, or should the first day's day-level work run at the start of a game? Changing either would change behavior and the hashes, so it waits for Derek.
7. **Shopping can be squeezed by timetables.** The Fourmans' one free shopper reaches home half an hour before the store closes. Should store hours or timetables give more room?

How long a whole playthrough should be (Q-004) cannot be judged from one unattended week; it needs fast-forward, which is M2 work.

## 4. M1 judgment

Given by Derek on 2026-11-15 and recorded as D-048 and D-056.

Judgment: **accepted.** "The M1 playability is good for now." The loop is worth extending, first through a polish pass on playability, graphics and look and feel (M1-P, D-057).

Pacing notes:

- Question 1: relationships grow at a fine pace. No change.
- Question 6: the first week without rent is fine as it is. No change.
- Questions 2, 3, 4, 5 and 7 were not answered and stay open as observations.

## 5. M1-C: the same week after "Neighbors who matter"

Measured 2026-12-17 on the code at M1-C step 8 (D-060 to D-064 built, with the readings in proposals P-030 to P-033), Linux, Godot 4.7.2 stable, seed 1950, the scenario's first week (Monday 3 April 06:00 to Monday 10 April 06:00) with nobody giving orders. Still unattended runs and screenshots, not a person playing. All of it is on the fictional Fixture Street; every number is invented gameplay tuning.

| Command | Result |
|---|---|
| `godot --headless --path game --script res://tools/playtest_week.gd` | State hash `bda19f04070b93124cf311c5a7fb4b3c51662bc7fbac83393e288c5701306ab4` |
| `godot --headless --path game --script res://tools/playtest_week.gd -- --scripted` | The same unattended week, then the scripted run below (its own hash `714f16b5be6ffb0fa57178985d18d06b8d8b6e02cf0d7ac2080f49da02475d52`) |
| A one-off script (not in the repository) run on the M1-B code (commit `6a9a13e`, hash `109ad66b…`), counting calls at a neighbor's by whether the caller then counted the household Friendly or better | The M1-B call figures below |

### The unattended week, M1-B against M1-C

| Measure | M1-B (§2) | M1-C |
|---|---|---|
| Conversations in the week | 209 | 215 (Mon 26, Tue 28, Wed 31, Thu 21, Fri 28, Sat 46, Sun 35) |
| The player's household: talks with neighbors, minutes | 87, 1,391 | 89, 1,482 |
| Pairs of neighbors who have met | 52 | 52 |
| Regard between them: lowest, middle, highest | -11, 5, 62 | -28, 6, 80 |
| Calls at a neighbor's door: to a household the caller counted Friendly or better / to others | 6 / 30 (17%) | 8 / 16 (33%) |
| Someone went to sit out beside a Friend | (not possible) | 13 times |
| Person-hours sitting out front | 257 | 271 |
| Person-hours of children playing outdoors | 7 | 4 |
| Children playing together (D-061) | (not possible) | 0 |
| Person-hours calling at a door | 2 | 1 |
| Daytime with none of the player's household out, talking or shopping | 42% | 38% |
| Lowest need for anyone; person-hours with hunger below 20 | 15; 4 | 8 (Blank Fivesmith, hunger); 6 |
| Things to try done in the first week (of 7 shown) | 7 (the old thresholds) | 4: An evening chat, Make friends, A full week's work, Nobody goes hungry. Not done: Meet the whole street (10 of 11), Get around the street (one child talked with 2 households), Have a neighbor over |
| Money | as §2 | unchanged in the first week for every household |

What the comparison shows:

- **Friends do seek each other** (done-when 1), in a modest way: a third of calls now go to a household the caller is on Friendly terms with, against a sixth before, and people go to sit beside a sitting-out Friend about twice a day across the street. Because friends meet more, the warmest pairs warm faster (highest regard 80 against 62) and the coolest pairs cool further (-28 against -11). Pacing question 1 (D-056 said the pace was fine) may want another look once Derek has played it.
- **Children of friendly households did not play together** in this week. Children play outdoors only when bored and it is light, and in all they spent 4 person-hours at it in the week; two such children are rarely out at the same moment. The tests set the moment up and show it works (60% join, company for both, regard settled as a talk). This is pacing question 3 again; D-061 does not change how often children choose to play.
- **"Bring meals" is seldom on offer.** Households restock when below two days' meals, so they rarely fall below one day's; and a family of four needs 18 meals in its pantry (a day's 12 plus the 6 carried) to spare them. On this seed, unattended, the order could have been given only from Sunday 17:54 to 18:10 (to the Twosons) and on the second Monday from 08:58 to 09:15. Whether that is the right scarcity is a question for Derek.
- **The goals are no longer all done unattended.** Over seeds 1950 to 1955 an unattended first week does 3 to 6 of the 7 shown, 62 of the 96 pool goals; on the default seed 4 of 7.

### A scripted run: helping a neighbor and having one over

`playtest_week.gd -- --scripted` runs the week and one more day twice from the same start: once unattended, once with Testa Oneworth giving two orders. On Tuesday at 09:00 she invites the neighbor she knows best (Stub Threeley); from 07:00 to 21:00 each day she offers meals to the first household that needs them, which first happens on the second Monday at 08:17 (the Twosons; the Oneworth pantry then held 48 meals).

- **The visit.** Stub accepted at 19:00, came in at 19:01, was given a meal (the Oneworth pantry ended the eight days one meal lower than it otherwise would), and stayed until 20:00 with Testa, Sample and Leapling at home (Testo was not in). Mutual regard with Stub, before the visit and after: Testa 5 to 10, Sample 0 to 1, Leapling 0 to -2, Testo 0 (absent). So an hour's talk, settled as one conversation per host, can lower regard as well as raise it (P-032).
- **The meals.** Testa carried six meals to the Twosons, who had less than a day's food. Their regard for the Oneworths, just before and just after: Dummy toward Testa 55 to 63 and toward the others +4 each; Mock toward Testa 7 to 15 and toward the others +4 each. The Oneworth pantry ended 6 meals lower (36 against 42).
- **What changed afterwards.** From Tuesday evening on the two runs diverge (different conversations, different moods), so later differences are not caused by the orders alone. By the end of the first week the scripted household had done 6 of its 7 things to try, against 4 unattended ("Get around the street" and "Have a neighbor over" were added; "Meet the whole street" was still 10 of 11). Done-when 3 (a small story that unfolds differently with what the player does) is met in this sense; whether it reads as a story on screen needs a person playing.

### Screenshots

Taken under a virtual display (`xvfb-run -a -s "-screen 0 1600x900x24" godot --path game -- --screenshot <file> ...`) and looked at; not kept in the repository.

- `--minutes 300 --show visit`: at 19:04 on Monday, "Dummy (guest)" in the living room of the cutaway beside Testa; "Guest: Dummy is visiting until 8:00 pm" in the household panel; the feed line "Dummy came over to the Oneworth household and was given a meal."; the story card "A GUEST AT HOME / Dummy comes over" (its first wording was cut off and was shortened).
- `--minutes 2100 --show person_menu`: the person menu over Draft Fivesmith with "Bring 6 meals to the Fivesmith household" greyed and "Invite Draft over" available.
- `--minutes 9360 --show person_menu`: on Sunday at 18:00, the menu over Dummy Twoson with both new rows available.
- `--minutes 2100 --show person`: the person page's buttons, "Bring 6 meals" greyed (its tooltip gives the reason) and "Invite Example over".

### Questions for Derek

1. Does the week now feel like neighbors matter? Friends' calls rose from a sixth to a third; is that visible enough at playing speed, or should the weighting be stronger?
2. Children's play together never happened unattended. Should children play more often (pacing question 3), or is it enough that it can happen?
3. "Bring meals" is rarely available on this street. Should households run lower before shopping, or should the condition be looser (for example, the pantry below two days' meals)?
4. Regard now reaches 80 in a week between the closest pair. Revisit pacing question 1?
5. Are the new goal thresholds about right: roughly half done if you leave the household alone?

## 6. M1-C judgment

Given by Derek on 2026-12-17 and recorded as D-068.

Judgment: **accepted.** "I think it looks good. I gave it a good test."

Notes: none given. The observations in §5 (children rarely play together unattended; "Bring meals" is rarely offered; regard now reaches 80 in a week) remain open for tuning.

## 7. M1-D: the same week on Maynard Street

Measured 2026-12-18 on the code at M1-D part 2 step 6 (P-038 to P-047), Linux, Godot 4.7.2 stable, seed 1950, the first week of `maynard_street_spring_1950` (Monday 3 April 06:00 to Monday 10 April 06:00) with nobody giving orders. Unattended runs and screenshots only; nobody has played it by hand. The street, lots and building exteriors are the Maynard St. area's historical records (Sanborn sheet 62, corrected to March 1951); **every household, resident, job, wage, rent, price, interior and opening hour is invented**, and so is everything the runs below describe.

| Command | Result |
|---|---|
| `godot --headless --path game --script res://tools/playtest_week.gd -- --scenario maynard_street_spring_1950` | State hash `e05d32359880fb8e60506492d822a516c41a79dbc11320d8bc708516ca29851c` (same on a second run) |
| `godot --headless --path game --script res://tools/run_days.gd -- --days 3 --seed 1950 --scenario maynard_street_spring_1950` | 383 conversations, 18 shopping trips; hash `c0ebd4c8754c1d23a22a5f40e656e5df9bfa4a2bde9e0690144c8deeb904fa7d` |
| `godot --headless --path game --script res://tools/run_decade.gd -- --seed 1950 --scenario maynard_street_spring_1950` | `Events logged: 19313`; hash `2e8d4e66d6c8e2f286fc1e4981ce582027b21a705db5bda0fbe2b03403fd0b3e` |
| A one-off script (not in the repository) printing the player's household's week summary and tracing one resident minute by minute | The player-household figures and the note on Alice Juneberry below |
| The same three tools on Fixture Street | Hashes unchanged from the README (`61f098b6…`, `02223baa…`, `bda19f04…`): the corner routing (P-046) never applies to a one-street area |

### The unattended week, Fixture Street against Maynard Street

| Measure | Fixture Street (M1-C, §5) | Maynard Street (M1-D) |
|---|---|---|
| Households, residents | 5, 17 | 18, 53 |
| Conversations in the week | 215 | 998 (Mon 143, Tue 116, Wed 124, Thu 121, Fri 110, Sat 242, Sun 142) |
| The player's household: talks with neighbors, minutes, first meetings | 89, 1,482, 24 | 126, 1,981, 51 |
| Pairs of neighbors who have met | 52 | 416 |
| Regard between them: lowest, middle, highest | -28, 6, 80 | -22, 4, 50 |
| Calls at a neighbor's door: to a household the caller counted Friendly or better / to others | 8 / 16 (33%) | 4 / 47 (8%) |
| Someone went to sit out beside a Friend | 13 times | 11 times |
| Person-hours sitting out front | 271 | 558 (about 10.5 a resident, against 16) |
| Person-hours of children playing outdoors; children playing together | 4; 0 | 12; 0 |
| Person-hours dropping in at the store (be_inside; the only institution on either street) | 19 | 57 |
| Daytime with none of the player's household out, talking or shopping | 38% | 45% |
| Lowest need for anyone; person-hours with hunger below 20 | 8 (hunger); 6 | 0 (Alice Juneberry, hunger, Monday 17:13); 23 |
| Things to try done in the first week (of 7 shown) | 4 | 5: An evening chat, Get around the street, Make friends, A full week's work, Nobody goes hungry. Not done: Meet the whole street (33 of 44 by the week's end), Have a neighbor over |
| The player's money (invented) | Oneworths: wages $44.00, groceries $12.98, up $31.02 | Dellows: wages $44.00, groceries $12.76 (2 trips), up $31.24, ending with $29.24 and 13 meals |
| Other households | all up | all 18 up over the week; 2 short of money once (Ivesdale, Quillon), 1 missed day of work (Ambery) |

What looks different from the fixture:

- **A street of strangers.** With three times the people, the household meets 51 neighbors for the first time in a week, and 416 pairs have met, but few become close: the warmest pair reaches 50, not 80, and only 8% of calls at a door go to a household the caller counts Friendly, against a third on the fixture. "Meet the whole street" (44 people) is not done unattended. Friendship may need longer than a week here, or the weighting of D-060 may want another look (pacing question 1).
- **The store is the street's meeting place.** The store at 178 Oliver St. is the one enterable building other than homes, so idle visits gather there: 57 person-hours in the week and often ten or more people inside in the afternoon, talking one after another. One resident, Alice Juneberry (invented, 54, at home all day), went there on Monday at 14:19 with her hunger at 45, was held in eight back-to-back conversations (D-043, D-051: a talk is never interrupted), left at 17:12 with her hunger at 0, and was stopped by one more talk on the way home before eating at 17:37. It is the only time any need reached 0; it is a consequence of the confirmed rules on a busier street, not a bug in M1-D, but a person who is starving should perhaps end a talk. A question for Derek below.
- **Saturdays are busy:** 242 conversations against 110 to 143 on other days (the fixture's Saturday was also its busiest).
- **The player's household is out less** (45% of daytime with nobody out, against 38%): the Dellows live in the middle of the street, and more of their talk happens at the doors and fronts of others.
- **Walks change streets at the corner** (P-046), so shoppers walk along Maynard St. to Oliver St. and down its west side to the store, instead of across the lots; the walk takes a little longer than the straight line did (the unattended week's hash before this change was `cd4b598f…`).
- **Children still did not play together.** Children played outdoors for 12 person-hours, three times the fixture's, but never next to a child of a friendly household at the same moment.

### Screenshots

Taken under a virtual display (`xvfb-run -a -s "-screen 0 1600x900x24" godot --path game -- --screenshot <file> ...`) and looked at; kept in the cloud workspace's `/tmp/shots/`, not in the repository. All default to Maynard Street.

- `--minutes 90`, `600` and `900` at zoom 1: the whole area in the map frame, morning mist, afternoon and night; the teal badge at the top right ("Maynard St., Malden · as on the 1951 Sanborn map / Street and buildings from the map; residents and interiors invented").
- `--minutes 600 --zoom 2.4`, and `--zoom 3 --look bd_maynard_n01_dwelling`: the T where Maynard St. meets Oliver St., sidewalks and cut curbs, garages as flat-roofed outbuildings, 1½-story houses with dormers.
- `--minutes 600 --show postcard`: the whole street filling the screen, the store across Oliver St. on the left.
- `--minutes 600 --show building` (No. 60, the Dellows' house) and `--show store` (178 Oliver St.): the record panel with each reading's status, how each uncertain part is known, sources and the Library of Congress credit line; interior and residents marked fictional.
- `--minutes 10200 --show week`: "The Maynard Street Weekly", with "The game's own paper; everyone in it is invented".
- `--show title` and `--minutes 0 --show welcome`: "A week on Maynard Street, spring 1950" and the honest note; the welcome card's paragraph on what is from the map and what is invented.
- `--minutes 600 --scenario fixture_street_spring_1950`: the fixture, unchanged, with its red "FICTIONAL TEST STREET" badge.

Draw time, measured with a temporary harness outside the repository (the street view alone under a virtual display, still camera, zoom 1, 200 frames after 20 to settle): about 1.8–2.8 ms a frame by day (16:00) and 2.9–3.6 ms at night (21:00) with 53 residents; Fixture Street 1.5 and 1.9 ms on the same harness. These are cloud-VM figures with software rendering; the Mac may differ.

### Questions for Derek

1. Does Maynard Street read as the real place, and is it clear on every screen what is from the map and what is invented? Is the badge wording right?
2. The building page now shows the record (statuses, how each part is known, sources, credit). Is it the right amount, or too much for a game page?
3. Should a resident whose hunger is very low end a conversation (a change to D-043/D-051), or is the store's crowd acceptable as it is?
4. Friendship is slower on a street of 53: is a week enough, or should the D-060 weighting or the goals ("Meet the whole street" of 44) be adjusted for Maynard Street?
5. At zoom 1 the whole area is small in the map frame and neighbors' bubbles are thinned out when crowded. Should a new game start closer in, on the household's house?

## 8. M1-D judgment

Derek played it and on 2026-12-22 asked for the play itself to be redesigned: "It's confusing as it is right now." That became M1-E (D-070). He gave no separate judgment of the street, the building pages or the questions in §7; questions 3 and 5 are answered by M1-E's design (P-051, P-053).

## 9. M1-E judgment

Derek played it on 2026-12-22: "This is excellent progress. The playability is much better. All fine." M1-E is accepted (D-074), and P-030 to P-053 are confirmed as D-075 to D-098.
