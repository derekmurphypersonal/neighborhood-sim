# Game Design Document

Working title: **The Neighborhood**. Status: systems table brought up to date 2026-12-29 (M2 release candidate, [RELEASE_M2.md](RELEASE_M2.md)); first updated 2026-11-13 after the second design review; the systems table's "Built so far" column describes M1 as accepted (D-048); checked 2026-12-17 after the M1-P polish pass, which changed presentation only. P-numbers in the table were confirmed as D-049 to D-055. M1-C "Neighbors who matter" ([ROADMAP.md](ROADMAP.md), D-060 to D-064) is accepted (D-068), as are M1-D and M1-E (D-074); its additions are marked "Since M1-C" in the table, with one new row, Hosting a neighbor.

Items marked *(confirmed)* trace to a confirmed decision in [DECISIONS.md](../DECISIONS.md). Items marked *(proposed)* are recommendations not yet confirmed. Everything else is design intent that will be tested by the prototype.

## 1. Vision

The player lives through the 1950s in one real American neighborhood: Linden, in Malden, Massachusetts *(confirmed, D-001)*. The streets, buildings and institutions come from the historical record. The people are fictional, and their lives are the game *(confirmed, D-006)*.

The appeal is the pleasure of an ordinary street observed closely over a long time: who moved in upstairs, whose son came back from the service, which shop changed hands, who married whom. The decade is the arc. A player who starts in January 1950 and finishes in December 1959 should be able to stand on the same corner and feel how much has changed, and know which changes were theirs.

## 2. Design pillars

1. **Everyday life is the content.** Work, meals, errands, school, church suppers, front-stoop conversation. No combat, no disasters for spectacle.
2. **The neighborhood is the main character.** Households are connected; what happens in one is felt in others.
3. **Time leaves marks.** People age, children grow up, businesses change, buildings change. Nothing resets *(confirmed, D-002, D-013)*.
4. **The place is real; the people are invented.** The map can be checked against the record. The residents cannot be found in it *(confirmed, D-005, D-006)*.
5. **Small and alive beats large and empty.** A dozen residents who remember each other are worth more than a thousand who do not *(confirmed, D-007)*.
6. **Decisions have consequences that last.** The player's choices should still be visible years later.

## 3. Player role *(confirmed, D-014, changed by D-071)*

**Since M1-E the player plays one person,** whom they create with a family (D-073), and decides what that person does. The rest of the household lead their own lives and can be asked for things. Detail: [MAIN_CHARACTER.md](MAIN_CHARACTER.md). Where the points below speak of directing individual members, this replaces them. On screen this holds on Fixture Street too: the first adult of its household is the one played.

- The player adopts and controls **one household**.
- The player can direct **individual members** of that household: where they go, what they do, whom they talk to, how they spend money and time.
- **Other households operate autonomously.** Their residents have their own routines, goals, finances, relationships and life events, which proceed whether or not the player is watching.
- **Household switching is deferred** until after the first playable milestone (Q-007).

The player's influence on the wider neighborhood is indirect and social: friendships, favors, feuds, patronage of a shop, turning up (or not) to a community event. The player is a neighbor, not a mayor or a god.

## 4. Core loop

Time is continuous *(confirmed, D-013)*. There are no chapters or turns; the player moves between watching closely and letting time run.

**Watching closely** (paused or at watching speeds):

1. Members of the player's household have needs, obligations (work, school) and wants.
2. The player directs them, or lets them act on their own.
3. They move through the neighborhood, meet people and interact. Interactions change relationships, mood, money and knowledge.
4. The day ends; the household's situation has shifted slightly.

**Letting time run** (fast-forward):

5. The same calendar advances quickly. Routines continue, and important events across the neighborhood still resolve: births, jobs gained and lost, courtships, moves, openings and closings.
6. Fast-forward stops when something important happens to the player's household.
7. The player can read a summary of what happened while they were not watching, framed as neighborhood news.

**Across the decade:**

8. Goals are pursued and met or abandoned. Children grow up. The built environment and local economy follow the documented history, and the player sees their household's place in it change.

How time works in detail is in [TIME_AND_LIFECYCLE.md](TIME_AND_LIFECYCLE.md).

## 5. Simulation systems

Listed in the order they are expected to be built. Each must justify itself by what the player experiences *(confirmed, D-007)*. The last column says what exists in code. Since M1-D it runs on the Maynard St. area (Oliver St. end) as drawn on the 1951 Sanborn map, with invented residents; the fictional Fixture Street stays for development. Where something rests on a proposal not yet confirmed, the proposal is named.

| System | What the player experiences | First needed | Built so far |
|---|---|---|---|
| Clock and calendar | Continuous days, weekdays versus Sundays, seasons, years; pause, speeds, fast-forward | M0 (core), M1 (controls) | Calendar and clock; pause and three speeds; "Skip ahead" through sleep and work; "Skip to" passes over days and weeks (P-054). |
| Needs | Residents get hungry, tired, lonely, bored, and act to fix it | M1 | Hunger, rest, company and fun, each met by particular actions in particular places |
| Schedules | People go to work and school; shops keep hours | M1 | Weekday, Saturday and Sunday timetables with Sunday dinner (P-016); the store keeps hours (P-017) |
| Movement and places | Walking the block, entering buildings | M1 | Walking the street; going into the store; rooms in the player's home (P-017). On Maynard St. walks between Maynard St. and Oliver St. turn at the corner (P-046) |
| Social interaction and relationships | Conversations that build or damage ties; people remember; friends seek each other out and people who dislike each other drift apart | M1 | Conversations outdoors, at the door and inside the store; regard each way; a history of conversation events per pair; a talk holds up what it interrupts (P-018). Since M1-C (D-060): calls at a neighbor's favour the households one likes best, friends fall into talk in the street more readily and people who dislike each other less, and someone with spare time sometimes goes to sit out beside a Friend who is sitting out at home. Children of Friendly households (or children who count each other as Friends) often go to play beside one another when one is already out playing at home; playing side by side is company for both and changes regard as a talk does (D-061). The words Friend, Friendly and Unfriendly use the same thresholds as the simulation (`data/tuning/daily_life.json`) |
| Household economy | Wages, rent, groceries, running short before payday; sharing food with a neighbor who has run short, at a cost to your own pantry | M1 (simple) | Wages for days worked, paid Friday; rent on Monday with shortfall carried forward; a pantry restocked at the store; thin meals when it is empty (P-019). On Maynard St. also heating each Monday and clothes once a month (D-111, D-117). All amounts invented. Since M1-C, "Bring meals to a neighbor" (D-062): an adult of the player's household carries 6 meals from the pantry to a household with less than a day's meals or a thin meal this week, if your own pantry keeps a day's meals; the helped household's members think better of the helper (+8) and the rest of the household (+4). Offered from the person menu and the person page, greyed with the reason when it cannot be given; a feed line and a story card when the meals arrive. |
| Building information | What is documented about a building and where it comes from, kept apart from invented interiors and residents | M1 (simple view) | "About this house" in any building's menu (P-021). Since M1-D a mapped building's page shows the record: address, use, stories (including 1½), construction, roof, porches and measured size as printed, each with its status (verified, probable, hypothesis), how each uncertain part is known, when the record holds, sources and the Library of Congress credit line (P-045); interior and residents stay marked fictional. A badge always on screen says what comes from the map and that residents and interiors are invented (P-043) |
| Personality and goals | Residents differ, and want different lives; I learn what someone loves, hopes and worries about, and see it through with them | M1 (traits), M2 (goals) | Traits; two interests, a hope and a worry each (D-121). They do not yet act on them by themselves |
| Things to try this week | Up to seven suggestions for the player's household each week, chosen from a pool of sixteen by the week's first day alone (meeting the whole street, long or evening chats, good company for everyone in the household, making friends, catching up at the store, helping a neighbor in need, having a neighbor over, stocking the pantry, a full week's work, nobody going hungry, never running short, and more), always with at least one about keeping the house going, ticked off as they happen, with a toast when one is done and a line in the week summary | M1-P (D-059) | Worked out read-only from the event log and current relationships; no state, rewards or resident goals (those are M2). Suggestions and thresholds are invented gameplay prompts. Since M1-C step 7 the thresholds are raised (several goals now ask it of every member of the household) and two goals use the new orders, so a household left alone does about half of what is shown in its first week |
| One person to play | "This is me": I walk where I click, and what I choose happens at once; work is my decision each morning; how I talk to someone matters, and I learn what each person likes | M1-E (D-071, P-049 to P-051) | Built in the simulation: walking to any point, eating, sleeping, pastimes, shopping, going to work or taking the day off, three ways to talk, asking the family for groceries, to come home or to go out. Left alone they see only to what is pressing. The screen is being redesigned around them (P-053) |
| Your own family | The people at No. 62 are mine: I named them and chose how they look | M1-E (D-073, P-048) | `family.gd`, with twelve invented occupations to choose from; any adult job is open to anyone. The creation screen (`view/create_family.gd`): you, your family, moving in |
| The settling-in story | I always know one thing to do next, why, and how | M1-E (P-052) | A week's steps from the first breakfast to a Sunday meal, fitted to the family, then daily suggestions; nothing is failed. Worked out read-only from the log |
| Life-event log and summaries | "While you were away" news; residents' memories | M1 (log), M2 (summaries) | The log; the end-of-week summary for the player's household (P-021); a page about skipped time (`while_away.gd`). |
| Lifecycle | Birthdays, growing up, births, marriage, moving, illness that passes; choices when it is my family | M2 | Built except growing old and death (P-055, P-056, [YEAR.md](YEAR.md) §3); nobody dies in 1950 (D-101). Couples of any kind, by the same rules (D-112) |
| Friends who do things | Greetings; a friend at the door with meals, a favor or only a hello; news passed on | M2 (D-120) | Your own friends treat you as one, and only because of what you did |
| Everyday happenings | Small things to decide: a lost dog, a leaking sink, a school play | M2 (P-057, P-074) | Thirty-six, each with two or three answers, at any hour |
| Goings-on | There is always something happening on the street that I can watch, walk past or get mixed up in; and what I do about it is remembered | M2 (D-128, P-074) | 37 incidents, some leading to others; eight stories told in steps |
| Pastimes | People are busy with something: sweeping, skipping rope, taking a clock to pieces | M2 (P-074) | 53, by age, season, hour and weather |
| Going in | I know what it is like inside my neighbors' houses, and am asked in once they know me | M2 (D-126, P-072) | Every house and the store; a cup at the kitchen table |
| Passing over time | "Skip to tomorrow, next week or the next event", and a page about what happened meanwhile | M2 (D-103, P-054) | Built; every minute is simulated |
| Detail levels | A neighborhood that carries on out of sight without slowing the game | M2 | Close and abstract levels; money agrees between them only roughly (P-020). No routine level or hand-off. |
| Employment | Getting, losing and changing jobs; commuting | M2 | Lost jobs, better jobs, shorter hours, looking for work, a first job after school (P-055). No employers |
| Businesses | Shops with owners, staff, customers and fortunes | M2 | One store with a storekeeper and customers; no fortunes. On Maynard St. it is the store mapped at 178 Oliver St., named only by that description, with invented kind and hours (P-039) |
| Hosting a neighbor | Invite a neighbor you know over for an evening hour: they may send regrets, or come in, eat a meal from your pantry, and leave everyone at home in better company and on warmer terms | M1-C (D-063) | "Invite over" from their menu (greyed with the reason when not allowed): 19:00 today if asked before 17:00, otherwise tomorrow; one invitation at a time, saved; regrets if away, asleep by timetable or no longer on speaking terms; one hour in the player's living room, shown in the home cutaway as "(guest)"; one meal from the pantry; company and fun for the household at home; an hour's conversation settled with each host present. A note in the household panel, feed lines, a story card when the guest arrives |
| Community events | Recurring traditions and one-off gatherings | M2 | Six invented gatherings a year (D-124) |
| Evenings at home | Supper talk, the radio, a child who wants one more chapter | M2 (D-122) | Built |
| Things to save for | A television, a porch swing: I chose it, saved for it, and there it is | M2 (D-123) | Eight |
| Seasons | The street changes colour | M2 (D-124) | Leaves, bare trees |
| Weather | It rains and the street empties; snow piles up and melts, and winter looks like winter | M2 (P-070) | Rain, snow with a depth, puddles, umbrellas; the game's own, not a record |
| Historical timeline | Documented changes arrive on their dates; real news of the day, talked about by neighbors, sometimes felt in daily life | M3, part in M2 (D-099) | 24 real events of 1950, all `probable` (P-058 to P-060, [YEAR.md](YEAR.md) §4); no changes to buildings yet |
| Neighborhood memory | Reputation, gossip, shared history | M4 | Not started |

### Residents

Each resident has a date of birth (from which age and life stage follow; *confirmed, D-030*), a few personality traits, needs, skills, goals, relationships, a role in a household, and usually an occupation or school. Residents are generated, not hand-copied from records. The patterns that guide generation must come from sources or be labeled as design choices; see [HISTORICAL_RESEARCH_PLAN.md §5](HISTORICAL_RESEARCH_PLAN.md). Rules that depend on the era's social realities wait on research (Q-006).

### Near and far *(confirmed, D-026 to D-028)*

Residents close to the player's household, or interacting with it, are simulated moment by moment. Residents elsewhere are simulated at a coarser level that keeps their routines, money, relationships and life events moving without tracking each step or conversation. When the player turns their attention to someone, that person is brought into full detail in a state consistent with what they have been doing.

### Relationships

A relationship is a directed, remembered tie between two residents with a type (kin, spouse, friend, neighbor, coworker, rival) and a history of notable events. The history matters more than a single score: "lent us money in '52" should be something the simulation can recall.

### Economy

Household-scale, not macro. Income from jobs; fixed and variable expenses; savings and debt; the possibility of moving up or down. Prices and wages must be sourced or labeled as tuning.

### Businesses and institutions

Shops, workplaces, schools, churches and transit are places with hours, staff and a role in residents' routines. Their existence, location, dates and documented names come from the record *(confirmed, D-010)*. Their proprietors, staff and day-to-day fortunes are fictional and simulated.

### Community events

Two kinds: recurring neighborhood traditions and documented one-off events. Both need sources before they are presented as historical. Invented events are allowed if marked fictional.

## 6. World and presentation

**Open neighborhood.** The playable area is one continuous outdoor space. The first prototype is a single block; the footprint grows by milestone ([ROADMAP.md](ROADMAP.md)).

**View** *(confirmed, D-016)*. Isometric 2D. World geometry is stored in real-world measurements, independent of how it is drawn.

**Exteriors and interiors** *(confirmed, D-032)*. The two are treated differently and kept visibly distinct:

- **Exteriors are historical.** A building's position, footprint, height, construction and type come from the record and carry provenance.
- **Interiors are fictional.** Historical maps do not record floor plans. Interiors are assembled from **modular fictional floor plans**, each designed for a documented exterior building type (for example, one set of plans for a given type of multi-family house, another for a small shop). A plan is chosen to fit the verified footprint and number of stories of the particular building.
- The data never mixes them: a historical building record holds no interior information, and an interior is always marked fictional ([WORLD_DATA_MODEL.md §7](WORLD_DATA_MODEL.md)). Any in-game view of a building's documented facts shows the exterior facts with sources and labels the interior as invented.

Buildings the player cannot enter in early milestones are shown from outside only; residents who go in are simply "inside".

**Interface** *(P-053; [MAIN_CHARACTER.md §6](MAIN_CHARACTER.md))*. The street fills the screen and follows the one person played. Always there: the clock, you, the story's next step, six buttons and the place badge. Everything else is one click away and one at a time: a single menu for whatever is clicked, the home, the family, the people you know, the news, the week's paper. Period flavor in the UI is welcome but must not reduce legibility.

**Tone.** Warm, observant, unsentimental. The 1950s are not presented as a golden age or as a cautionary tale. See Q-006.

## 7. Historical authenticity in play

- Places the player sees were there, where and when the record says *(confirmed, D-005, D-019)*.
- Where the record is silent, the game either leaves a gap or fills it with content labeled fictional.
- History comes in three categories *(confirmed, D-018)*: fixed (always happens), anchored (the record is the default) and free (fictional). The player's actions can change anchored outcomes *(confirmed, D-033)*.
- When play departs from the record, the record itself is untouched and the departure is recorded with its date, causes and the original sources, and shown alongside what the record says *(confirmed, D-024, D-033)*.
- A curious player should be able to see what is documented about a place and where it comes from. Not needed for M1 beyond a simple info view, but supported by the data from the start.
- When authenticity and play conflict, play wins, and the divergence is recorded *(confirmed, D-004)*.

## 8. Replayability

Different starting household; different generated residents from a new seed *(confirmed, D-025)*; different choices; different use of time; anchored history that the player can bend (D-033). The built environment and fixed history stay the same, which gives returning players a familiar stage for a different story.

## 9. Out of scope (for now)

Multiplayer; build/buy mode beyond simple furnishing; character creator beyond choosing a household; household switching (Q-007); modding tools; areas outside Linden as playable space (other places exist as off-map destinations such as "work in Boston"); voice acting; detailed biological or medical simulation.

## 10. Risks

| Risk | Mitigation |
|---|---|
| A continuous decade has long stretches where little happens | Fast-forward with interruptions for important events; summaries; a small, eventful population |
| Players fast-forward past everything and feel no attachment | Interruptions tied to the player's household; goals that need attention; playtest pacing (Q-004) |
| Residents feel inconsistent when they move between near and far simulation | One record per resident; hand-off rules and agreement tests ([TIME_AND_LIFECYCLE.md §3](TIME_AND_LIFECYCLE.md)) |
| Research takes longer than code | Fictional dev fixture (D-022); research one block first; online sources only for now (D-012) |
| Life-sim scope creep | Every system must appear in the "player experiences" column above before it is built |
| History constrains fun | D-004; history categories (D-018) |
| Sensitive subject matter handled carelessly | Q-006 resolved with research before resident-generation rules are implemented |
