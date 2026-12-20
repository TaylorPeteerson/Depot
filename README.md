# Depot

My personal game project made with the help of Claude.

A top-down pixel-art mail and shipping tycoon set on the 1870s frontier.
See `GAME_DESIGN.md` in the project files for the full design.

## Running it

1. Install **Godot 4.8 (Standard, not .NET)** from https://godotengine.org/download
2. Open Godot, click **Import**, and pick this folder's `project.godot`.
3. Press **F5** (or the play button) to run. The game opens on the title screen.

### Building the Windows .exe

`export_presets.cfg` has a **Windows Desktop** preset that makes one self-contained `Depot.exe` (the game data is embedded, so no other files are needed). In Godot, use **Project > Export > Windows Desktop > Export Project**, or from a command line:

```
godot --headless --path . --export-release "Windows Desktop" build/windows/Depot.exe
```

You need the Godot 4.8 export templates installed (Godot offers to download them the first time you export). The `build/` folder is ignored by git.

## How to play

The goals for the first full playtest are in [PLAYTEST.md](PLAYTEST.md).

- **Drag** with the mouse to pan the map. **Mouse wheel** zooms.
- Menu buttons along the bottom: **Orders** (O), **Couriers** (K), **Contracts** (C),
  **Outskirts/Town** (M), **Roads** (R), **Company** (P), **Paper** (N) and **Game**. The orders list and every menu can be dragged around by its title.
- Click **Orders** to open the orders list. Pick an
  order, then click the building it goes to. The selected courier adds it to its
  route: it walks to the pickup, then to the drop-off. You get paid on delivery.
  **Shift+click** an order to give it straight to the selected courier, so you can
  queue several in a row.
- **Click open ground** on the map to send the selected courier there. This comes first, even
  in the middle of a stop. They carry on with their deliveries afterwards.
- **Night (8 PM to 6 AM):** deliveries stop. Hired couriers head for the nearest hotel within about
  45 tiles if the company can pay ($3 a room, plus $2 to stable and feed a horse or team; it also
  heals them), or make camp out on open ground (walkers too). Your own courier stays put unless you
  move it. Everyone picks up where they left off at 6 AM. No new orders come in, waiting orders don't expire, rivals don't take
  them, and contract and rush deadlines hold. You can still move couriers, make camp, go inside, or
  sleep at a hotel to skip to morning.
- **Couriers' purses:** hired couriers keep the pay from their deliveries in their own purse
  (shown in the Couriers menu). At 8 PM every purse goes into your strongbox (or the bank, if
  it's full and you have an account). The ledger counts the pay when it's earned.
- **Couriers menu** (K): everyone in the company on one page. Pick who rides which
  horse and who drives the wagon, set each courier's mode, and give each contract to
  a courier (its shipments then go straight to them).
- Bags are measured in **letter spaces (LS)**. A letter takes 1 LS. Your courier
  starts with a 3 LS satchel. Tip: pause, queue several letters, then unpause.
- After **12 mail deliveries** the General Store sends you a letter and **parcels**
  unlock (3, 5, 7 or 13 LS). They're collected at the General Store and slow the
  courier down, a lot on rough ground and a little on roads.
  Only orders your company can carry are offered.
- **Buildings:** click one (with no order selected) and your courier walks there.
  Its menu opens when it arrives. The Post Office, General Store, Stable, Bank and
  Blacksmith have menus.
- **Mail bags** (General Store): the store owner gives you a 6 LS canvas bag when
  parcels unlock. Then 9 LS ($30), 12 LS ($60) and a 20 LS letters-only pouch ($120).
- **Hand cart** (Blacksmith, $450): 50 LS and the only way to carry extra large
  parcels. A little slower to push, but heavy loads barely slow it.
- **Leaving town:** after **10 parcel deliveries** a letter arrives from Hollis Ranch
  and the **outskirts** open up: farms, a ranch, a sawmill and a silver mine around
  town, joined by dirt trails. Press **M** (or **Tab**, or the **Outskirts** button)
  to zoom out and see them, and again to go back to town. The mouse wheel also
  zooms all the way out. Out-of-town orders go from the Post Office or General
  Store to those places, or come back in, and pay a lot more. It's a long walk:
  20 to 45 seconds each way on foot, and the west trail fords the creek.
- **Horses** (Stable, $600 each, once the outskirts open): the Stable keeps up to
  **3**. Give one to your courier at the Stable, or to anyone from their **...**
  menu. 20 LS saddlebags, carries extra large parcels, more than twice as fast as
  walking. Riding makes a horse **hungry**: feed it at the Stable (feed $4 a sack,
  up to 10), or **make camp** off the trail from the courier menu (uses a sack, or the
  horse grazes a little without one). A starving horse is slower than walking.
  Riders working on their own camp by themselves.
- **Hiring** (Post Office): $200 signing bonus, then $6 a minute, busy or idle.
  Hired couriers have a 6 LS bag. Up to 3.
- **Couriers bar** (bottom right): click a name to choose who gets the orders you
  pick. Click **...** for the courier menu: Manual, Automatic, Drawn route or
  Pickup area. Your own courier needs a $200 unlock for the last three.
  To draw a route or choose an area, click buildings on the map, then **Done**.
- **Wagon** (Blacksmith, $900, once the outskirts open): pick a **cargo wagon**
  (60 LS: mail, parcels and **freight**, 20 LS crates of lumber, ore and grain) or a
  **stagecoach** (6 seats, **passengers** from the Hotel to the mine, ranch, sawmill
  and Copper Springs). Switch later at the Blacksmith: cargo to stagecoach $250,
  back $400 (the wagon must be empty). Drive it yourself (Blacksmith or your **...**
  menu) or give it to a hired courier from their **...** menu. Taking a horse or the
  wagon from someone puts them back on foot. Wagons are fast on roads and trails
  but crawl over rough ground and fields.
- **Copper Springs:** after **15 out-of-town deliveries** a letter arrives from the
  second town, east past Pruitt Farm along the stage road. It has its own post office
  and store, local orders, and mail and parcels between the two towns.
- **Contracts** (button next to Orders, or **C**; open with the outskirts): standing
  deals that send the same shipment on a schedule. Ongoing ones repeat until you
  cancel; fixed ones run 4 to 6 shipments and pay a bonus at the end. Shipments pay
  30% more than normal orders and show up under "Contract shipments" in the orders list.
  If a shipment hasn't arrived when the next is due, that's a strike; 3 strikes and
  the customer cancels. Up to 3 at once.
- **Cash and the Bank:** pay comes in as **cash**, and you can carry at most **$1,000**.
  Open an account at the Bank ($35 fee, paid in cash) to deposit and withdraw. With
  an account, pay that doesn't fit in your strongbox goes straight to the bank (without
  one, it's turned away), and purchases and wages are paid from cash first, then the bank.
  **Loans** ($250, $500 or $1,000) need an account; a payment is taken every 4
  in-game minutes, and a missed one costs $10.
- **Bandits:** couriers outside of town can be robbed (rolled every in-game minute:
  0.5% for the first 30 minutes after the outskirts open, then 3% and more with the
  wagon or valuable cargo out there; and a sure robbery comes within 30 minutes after
  an hour without one). They take half to all of the cash and cargo, and always at
  least one piece worth $10 or more. Robbing your own courier takes cash from the strongbox;
  robbing a hired courier only takes cash from their purse.
- **Day and night:** a day lasts 12 minutes at 1x (clock at the top). From 8 PM to
  6 AM shops close: couriers wait at the door until morning, and menus won't open.
  Homes, farms, the ranch, the mine, hotels, saloons and the Telegraph Office stay open.
- **Telegrams** (once the outskirts open): urgent messages from anywhere to the
  **Telegraph Office**. They pay well but have a countdown; late ones pay $2, and
  ones nobody picks up in time disappear. Town mail goes to the Telegraph Office more
  often. Parcels never go there.
- **Property** (Bank): a plot of land south of town ($1,000) and an old shack by the
  west trail ($400). Building on them comes later.
- **The territory** (Milestone 5): after **40 out-of-town deliveries** (with Copper Springs
  open) the Territorial Postmaster writes, and the whole map opens: **Juniper Flats** (west,
  past Carver Farm), **Red Mesa** (south, over the mountains) and **Fort Halloway** (far east).
  Press **M** or the **Territory** button for the world map, with each town's name and
  population (towns grow a little as you deliver there). Orders between all five towns show
  under "Across the territory".
- **Fog:** land nobody has seen is covered in fog. It clears around your couriers as they
  travel (click open ground to send someone exploring). Towns and trails you've been told
  about start uncovered.
- **Signposts** at the edge of each town show the nearest towns and how many miles by road.
- **Shortcuts that need gear:** **Granite Pass** is the quick way south to Red Mesa. Walkers and
  riders can climb it slowly, but the wagon needs **brakes** ($350, Blacksmith). The
  **alkali flats** between Copper Springs and Fort Halloway are soft sand: the wagon needs the
  **extra team** of horses ($500, Stable). Without them, wagons take the long way round.
- **Building roads** (**Roads** button or **R**, once the territory is open): click where the
  road starts, then each bend. The preview shows the road in yellow (red where it can't go),
  what it costs and how much faster the trip along it gets on foot and by wagon. Click
  **Build** (or Enter). Backspace removes the last point, Esc stops. Roads can't cross
  mountains, fields, buildings or fog; across the creek you get a bridge ($25 a tile).
- **Timetable** mode (courier menu, once the territory is open): pick the stops (the first is
  where runs start) and the departure times. The courier waits at the first stop, leaves on
  time, runs the stops and comes back. Post offices hand it **mail sacks** for towns further
  along, hotels send passengers if it drives the stagecoach, and it picks up any orders
  going its way, including contract shipments.
- **Fancy stagecoach** (Blacksmith, once the territory is open and the wagon is a stagecoach):
  paint and gold trim, velvet seats, brass lamps, roof seats (+2) and thoroughbrace springs.
  They raise fares, but turning the coach back into a cargo wagon tears them out and costs
  $400 plus 60% of what you spent on them.
- **Letters** (unlocks, robberies) always fit the screen. Long ones scroll, and they close
  with the X, the button at the bottom, Esc or Enter. If several arrive at once they come
  one after another. Every menu also scrolls when it's taller than the screen.
- **Company menu** (**P**, Milestone 6): tabs for everything about the company.
  - **Company:** rename it and pick its colour and logo. The colour is painted on the wagon
    (and the stagecoach body) with the logo, and your own courier wears it.
  - **Reputation:** each town thinks Poor, Fair, Good or Excellent of you (starts at 50 of 100).
    Deliveries raise it (more for out-of-town orders, on-time telegrams and contract work);
    late telegrams, contract strikes, cargo lost to bandits and orders nobody takes for
    10 minutes lower it. Pay in a town is x0.9, x1.0, x1.1 or x1.2 by tier, and territory
    towns that like you send more work. Excellent in Cedar Bend earns a free bag (below).
  - **Property:** build on the plot of land (room for 2): **Company stable** ($800, +3 horse
    stalls, +10 feed), **Company office** ($1,200, +2 hired couriers and +2 orders),
    **Bunkhouse** ($900, wages $1 a minute less). Restore old buildings bought at the Bank
    (the shack, plus an old relay station, an old mission and a burned-out trading post out
    in the territory) into **way stations**: horses riding past are fed for free, and no
    robberies happen near one. Building takes 45 to 90 seconds.
  - **Branches:** open a branch office in Copper Springs ($1,200), Juniper Flats ($1,400),
    Red Mesa ($1,600) or Fort Halloway ($1,800). Each hires up to 2 couriers of its own, who
    work their own town on their own, and posts its own local orders ("Branch offices" in
    the orders list).
  - **Ledger** (**L**): money in and out by category over the last 4 days, and the profit.
  - **Skills:** your own courier earns experience on every delivery (1 in town, 2 out of
    town, 3 to the far towns); 20 experience is a skill point. "Work on your own" (the old
    $200 unlock, still buyable for $200) leads to three branches: On foot (Quick step, Trail
    hardened, Pack mule), In the saddle (Horse sense, Light rider, Wagon master) and Business
    (Sharp eye, Smooth talker, Well connected).
- **Hiring now shows who's looking for work** at the Post Office: 3 people a day, each with a
  name and a trait (Fast walker, Good rider, Careful with parcels, Born teamster, Thrifty,
  Steady nerves, Keen-eyed scout, Strong back, Chatty).
- **Crafting** (General Store, Saddler's bench): leather (ranches, liveries, the Stable), canvas
  (farms, mills, Feed & Seed) and silver fittings (mine, assay office, smelter) come with
  deliveries to or from those places. Craft the **Big letter pouch** (28 LS, letters only) or the
  **Mail carrier's pack** (24 LS, parcels too) from the 20 LS pouch, **Big saddlebags** (horses
  30 LS), **Sturdy bags for hired couriers** (+3 LS) and an **Oiled wagon tarp** (cargo wagon 75 LS).
  The **Postmaster's satchel** (16 LS) is free once Cedar Bend's reputation is Excellent.
- **Hotels** (in every town): your courier can take a room from 6 PM ($3, +$2 to stable and
  feed your horse). Sleeping skips the night to 6 AM for the whole company.
- **Camping** is for horses: only couriers on horseback make camp (it rests and feeds the horse).
  Press **H** or the **Make camp** button next to the bag line (shown while the selected courier
  rides), or use the Camping section of any courier's ... menu. Camps go off roads and trails,
  away from towns and water.
- **Pickup area** mode has a "Deliver only inside this area too" checkbox, so a courier can be
  kept to a set of buildings both ways.
- **Milestone 7, dangers and variety:**
  - **Seasons** change every 4 in-game days: spring mud (slow trails and fields, wagons most),
    summer dust storms and heat waves, autumn harvest (more freight), winter snow (slower, and
    horses get hungry faster). The season and weather show next to the clock.
  - **Weather** changes at 6 AM and 6 PM: clear, cloudy, rain, thunderstorms (fords flood),
    dust storms (can't see far), heat waves, snow (no wagons over Granite Pass) and blizzards
    (the pass is snowed in). Rain, snow and dust are drawn over the map. Closed fords and the pass
    turn to a crawl, and couriers path round them. The **Telegraph Office** has the forecast for
    the next two days and territory news.
  - **Bandit gangs** each work their own stretch of country (marked on the map once you read the
    wanted posters at the **Sheriff**). Robberies are much likelier there, rarer elsewhere, and
    bolder at night. Report robberies to the Sheriff for a reward and a day of patrols. After 2
    reports he finds the gang's **hideout**: pay for a **posse** to break them up for 3 days and
    collect the bounty. Hire a **shotgun rider** for the wagon and up to 2 **escorts** for other
    couriers at the Sheriff's office ($3 a minute each).
  - **Special parcels:** **fragile** (pays 40% more, loses value on rough ground), **rush** (bonus
    if delivered in time) and **cash on delivery** (out of town: the courier collects money at the
    door and carries it back to the sender for a fee; bandits can take it, and then you owe it).
  - **Strongboxes** of gold, silver and payroll (horse or cargo wagon only) pay big and draw bandits.
  - **Insurance** at the Bank: a policy until 6 AM that pays back 75% of stolen cargo and 50% of
    stolen cash.
  - **Territory events:** flash floods, rockslides on Granite Pass, town festivals (more orders,
    25% more pay) and silver strikes (more strongboxes).
  - **Injuries and the Doctor:** robberies and wild animals can hurt couriers, who go slower until
    they heal (about 2 days) or are treated at the Doctor in Cedar Bend (anyone who's in a town).
    Sleeping at a hotel heals you a little.
  - **Night travel:** out of town at night couriers go 20% slower unless you buy **lanterns** at the
    General Store ($40).
  - **Wild animals:** wolf packs (chase walkers up trees at night, make horses bolt), grizzlies in
    the hills (charge walkers and riders, sleep through winter), rattlesnakes on rough ground and
    sand (throw riders), and buffalo herds in the territory (slow anything passing through).
    Guards scare off wolves and bears.
  - **Difficulty** (Game menu): Easy, Normal or Hard robberies and animals, plus **Hardcore**
    (no pausing).
- **Milestone 8, the railroad:**
  - **The railroad** comes after 25 deliveries into Juniper Flats, Red Mesa and Fort Halloway.
    The **Territorial Line** runs from Cedar Bend past Copper Springs, straight over the alkali
    flats to Fort Halloway, then south and west through Red Mesa to Juniper Flats. Each town has a
    **depot**. Trains leave both ends every two hours from 6 AM to 8 PM and take about 2.5 hours
    end to end (with a short stop at each depot). Trains are drawn on the map.
  - **Sending by rail:** select an order, then click the **depot in its town** instead of where it
    goes. Your courier drops it at the depot, it rides the next train, and it waits at the far
    depot (orders list, "Off the train") for any of your couriers to take it the last stretch.
    Fee: 25% of the order's pay (freight 30%), paid at the depot. Telegrams, passengers and cash on
    delivery don't go by train. Couriers in Automatic and Pickup area mode send letters, parcels and
    strongboxes by train on their own when it's clearly quicker (turn it off at any depot).
  - **Depot menu:** the next trains each way and when they reach each depot, the timetable, what's
    waiting there, your orders on the trains, and the **company mail car** ($1,500: halves rail fees,
    and every train carries a car in your colours). Depots also post express orders of their own.
  - **Rival companies:** Halloway Express (Fort Halloway, Copper Springs), Mesa Freight & Mail (Red
    Mesa, Juniper Flats) and Pioneer Post Co. (Cedar Bend, Red Mesa) arrive with the railroad. Orders
    left waiting 2+ minutes in their towns may be taken by them, and they bid on contract offers.
    Each office has a strength: it drops when you deliver into its town, have good reputation or a
    branch there, and slowly recovers otherwise.
  - **Buying out a rival:** an office under strength 35 is struggling and can be bought (Company
    menu, **Rivals** tab, $400 + $20 per point of strength). The town's reputation goes up, and if
    you have no branch there, their office becomes your branch. Buy all of a rival's offices and
    they close for good. Rival offices show under the town names on the territory map.
  - **The newspaper** (N or the Paper button): The Frontier Gazette comes out every morning with
    headlines about your company, the rivals, robberies, posses, territory events, the railroad
    timetable and the weather. The last week of issues is kept.
- **Milestone 9, rivers and the coast:**
  - **Unlock:** once the railroad runs, after 60 deliveries (all told) into Juniper Flats, Red Mesa
    and Fort Halloway, a letter comes from the Muddy Fork Packet Company. The map grows south and
    east: the **Muddy Fork** river, the river town of **Cottonwood** (pop. 150) and **Port Ransome**
    (pop. 820) on the coast.
  - **Steamboats** run the river from **Mesa Landing** (below Red Mesa) past **Cottonwood Landing**
    to the **Port Wharf**, about 2-3 hours end to end. Send orders by boat just like by train:
    select an order and click the **landing** in its town. Fees are lower than the railroad's (18%,
    freight 20%), and a **company cabin** ($1,200, at any landing) halves them. Off-the-boat orders
    wait under "Off the boat". Automatic couriers use boats on their own for long trips too.
  - **The river's seasons:** high water in spring (boats at 6, 9, 12, 3 and 6), normal in summer
    and autumn (four a day), **low water in the last 2 days of summer** (only 8 AM and 2 PM), and
    ice in winter (9 AM and 3 PM). The landing menu shows today's boats.
  - **Crossings:** the road south to Cottonwood crosses on the **Cottonwood Ferry** ($2 a crossing,
    $5 for a wagon, slow). The coast road from Fort Halloway wades the **Long Ford**: free but slow,
    nearly impassable at spring high water, quick at late-summer low water. Pay for a **bridge** at
    either (ferry $1,800, ford $2,400; at any landing or Company menu, Property).
  - **Imported goods:** ships from back East put in at Port Ransome at 7 AM and 3 PM, with 2-3
    crates of imported goods at the Customs House for stores all over the territory. They pay 2.2x.
    Freight if you have a cargo wagon, otherwise big parcels.
  - **Telegraph lines** (home Telegraph Office): string a line to any known town from the nearest
    town already on the wire ($150 + $45 a mile, 2 minutes to build; drawn as poles on the map).
    Towns on the wire send twice as many orders, wait 50% longer before giving up, and wire
    telegrams of their own (run from that town's post office to someone in town).
  - **Government mail contracts** (Contracts menu, top): the Territorial Mail Route (Cedar Bend to
    the Fort), the Southern Mail Route (Juniper Flats to Red Mesa), Army Dispatches (strongboxes,
    the Fort to the port) and the Coast Mail Contract (Cedar Bend to Port Ransome). Each needs a
    telegraph line to both towns and Good reputation (60+) in each. 8-10 shipments at $120-300
    each, then a $2,000-5,000 bonus. One at a time; they don't count toward your contract limit.
  - **Company headquarters** (Company menu, **HQ** tab; the lot north of Main Street in Cedar
    Bend): four levels that need the company to have grown (deliveries, branches, telegraph lines, a
    government contract) and give lasting perks: more orders and a courier slot, 10% cheaper wages,
    25% faster reputation, then 10% more pay on every delivery. The building grows on the map.
  - A new gang, the **Coast Road Wreckers**, works the coast road.
- **Milestone 10, the first full build:**
  - **Title screen:** Continue (your newest save), New game, Load game, Settings, Achievements, Quit.
  - **New game:** pick a save slot, name the company, choose a **challenge** (or free play), the
    difficulty, hardcore, and whether to have the tutorial.
  - **Calendar:** the game starts in spring 1876. A year is four seasons of 4 days (16 days, about
    3 hours at 1x). The clock shows the day and the year.
  - **Challenges** (goal and deadline, shown at the top left): *Strike it rich* ($10,000 in cash and
    the bank by the end of 1877), *Coast to town* (reach the coast and deliver 10 imports by the end
    of 1878), *Talking wires* (every town on your telegraph by the end of 1879), *Territorial Post*
    (all four government contracts by the end of 1880). Miss the deadline and you carry on in free
    play.
  - **Tutorial:** ten steps in a small panel at the top left (open orders, take a letter, deliver
    it, speed, buildings, parcels, naming the company, hiring, saving). Steps you've already done
    are skipped. **Skip tutorial** turns it off; the Game menu can start it again.
  - **Stats** (T, or Game > Stats): deliveries by kind, miles traveled, money earned and spent,
    best day, hold-ups, losses, posses, animals, hires, rail and river shipments, towns on the wire.
  - **Achievements:** 30 of them (first wagon, coast to town, and so on). A toast pops up when you
    earn one. The title screen counts the ones earned in any game.
  - **End of the year:** the first paper of each new year is a *year in review*: deliveries,
    miles, money, hold-ups, new towns and couriers.
  - **Sound:** placeholder sound effects and two little folk tunes, all made in code (button
    clicks, pay, letters, train whistle, steamboat horn, gunshots, wolves, achievements).
- **Saving:** three **save slots**, each with its own autosave. **Ctrl+S** saves to your slot; the
  game autosaves every 3 in-game minutes and when you close the window. The **Game** button has
  Save, Save to slot..., Load..., New game..., Stats, Settings, the tutorial, difficulty, and
  Main menu / Quit (both save first). A save from before Milestone 10 becomes slot 1.
- **Settings** (title screen or Game menu): master, music and effects volume, full screen, vsync,
  tutorial on or off for new games, and **key bindings** for every menu and speed key (Esc, Enter
  and Backspace stay fixed). Kept in `settings.cfg`, apart from the saves.
- Speed: the buttons at the top, or **Space** (pause), **1**, **2**, **3** (keys can be changed in
  Settings). **Esc** closes menus and clears your selected order.

### Testing shortcuts (only when run from the Godot editor)

- **F6**: unlock everything: the whole territory, the railroad, the river and the coast, a bank account with $6,000 and $1,000 cash,
  10 of each material, 6 skill points, and every plot and old building (unbuilt). It also
  finishes any building work in progress, so press it again after you start building.
- **F5**: print the newspaper now and open it
- **F11**: fog on or off
- **F3**: change the weather to the next kind
- **F4**: start a random territory event
- **F7**: unlock parcels, the outskirts and Copper Springs, and get $1,000
- **F8**: unlock parcels and the outskirts right away
- **F9**: unlock parcels right away
- **F10**: get $50

## Project layout

| Path | What it does |
|---|---|
| `scenes/title.tscn` | The title screen (the game starts here) |
| `scenes/main.tscn` | The game scene; wires the pieces below together |
| `scripts/title_screen.gd` | Title screen: menu buttons and the backdrop drawn in code |
| `scripts/settings.gd` | Autoload `Settings`: volumes, screen, key bindings (InputMap actions), achievements from every game |
| `scripts/sound.gd` | Autoload `Sound`: placeholder sound effects and music, made in code |
| `scripts/progress_data.gd` | Milestone 10 data: calendar, challenges, achievements, tutorial steps, stats rows |
| `scripts/progress.gd` | Tutorial panel, challenge goal, achievement checks, the year's marks for the year-end paper |
| `scripts/new_game_menu.gd` | New game: slot, company name, challenge, difficulty, tutorial |
| `scripts/slots_menu.gd` | Load from a slot (save or autosave), delete a slot, save to another slot |
| `scripts/settings_menu.gd` | The Settings window, with key rebinding |
| `scripts/stats_menu.gd` | Stats and achievements |
| `scripts/main.gd` | Game flow: orders, map clicks, couriers, hiring, wages, menus |
| `scripts/game_state.gd` | Autoload `GameState`: cash, bank, loans, clock, deliveries, unlocks, bags, hand cart, horses, feed, property, prices |
| `scripts/town_map.gd` | The whole territory: towns, terrain, trails, mountains, buildings, pathfinding (one for walking, one for wagons), road building, signposts, ground tiles |
| `scripts/building_art.gd` | Pixel-art buildings drawn in code at the size of each building: shops with false fronts and awnings, houses, barns, churches, ruins, and the brick and stone headquarters |
| `scripts/fog.gd` | Fog over land nobody has explored yet |
| `scripts/town_building.gd` | Data for one building |
| `scripts/courier.gd` | A courier or the wagon: bag space, stops, modes (auto, route, area), slowdown, saving, drawing its sprites |
| `art/` | Sprite sheets: courier walking in 4 directions, riders on chestnut, grey and black horses (side, front and back), team horse, cargo wagon, stagecoach, guard, train cars, steamboat, ship, wolves, bear, buffalo, tents and campfire, the title backdrop and train, and `interiors/` (13 rooms). `*_coat.png` and `*_paint.png` are white masks tinted with the courier's coat and the company paint |
| `tools/art/` | The Python scripts that draw the art (`game_sprites.py`, `extra_sprites.py <art folder>`, `interiors.py <art/interiors folder>`; needs Pillow and NumPy) |
| `scripts/order.gd` | One delivery order: letter or parcel, size in LS, pickup and destination |
| `scripts/order_board.gd` | Spawns new orders over time (mail, parcels, out of town, Copper Springs, freight, passengers) |
| `scripts/contract.gd` | One contract: what, where, how often, pay, strikes |
| `scripts/contract_board.gd` | Offers contracts and sends out shipments when they're due |
| `scripts/contracts_menu.gd` | The Contracts menu |
| `scripts/bandits.gd` | Robberies out on the trails, by gang country, guards and difficulty |
| `scripts/danger_data.gd` | Milestone 7 data: seasons, weather, gangs, guards, insurance, difficulty, special parcels, strongboxes, events, injuries, animals |
| `scripts/dangers.gd` | Moves the weather and seasons on, runs territory events, brings posses back |
| `scripts/wildlife.gd` | Wild animals, and the danger marks on the map (gang country, hideouts, floods) |
| `scripts/weather_fx.gd` | Rain, snow and dust drawn over the map |
| `scripts/rail_data.gd` | Milestone 8 data: the track, depots, timetable, rail fees, rivals and the newspaper |
| `scripts/railroad.gd` | The railroad: draws the track and trains, works out the timetable, carries orders between depots |
| `scripts/rivals.gd` | Rival mail companies: their offices, taking orders and contracts, buyouts |
| `scripts/river_data.gd` | Milestone 9 data: the river, landings, boat timetables, crossings, the new towns, imports, telegraph lines, government contracts, headquarters |
| `scripts/steamboats.gd` | Steamboats on the river (built on the railroad code) and ships bringing imported goods to the port |
| `scripts/newspaper.gd` | Puts together the morning paper from the day's news |
| `scripts/newspaper_menu.gd` | The newspaper window, with the last week of issues |
| `scripts/game_menu.gd` | The Game menu: save, slots, load, new game, stats, settings, difficulty, main menu |
| `scripts/map_camera.gd` | Drag to pan, wheel to zoom, town and outskirts views, click detection |
| `scripts/hud.gd` | Minimal UI: money, speed, orders list, couriers bar, hints, letters |
| `scripts/modal_panel.gd` | Shared base for the pop-up menus (they scroll and stay on screen) |
| `scripts/company_data.gd` | Milestone 6 data: colours, traits, skills, recipes, reputation, buildings, branches |
| `scripts/company_menu.gd` | The Company menu: name and colours, reputation, property, branches, rivals, ledger, skills |
| `scripts/courier_menu.gd` | Courier settings: mode, route, pickup area, letting go |
| `scripts/building_menu.gd` | The menu that opens when you click a building (bag shop, Bank, Sheriff, Doctor, Telegraph Office, railroad depots...) |
| `scripts/interior_portrait.gd` | Shows the pixel-art picture of a building's inside (art/interiors) in its menu |

## Notes

- **Art style:** warm, soft-shaded 3/4 top-down pixel art on 16x16 tiles, inspired by cozy farming
  games but all original, in a dusty Western palette with warm dark-brown outlines. Couriers, horses,
  wagons, the stagecoach, town buildings, headquarters, plot buildings, old properties, trains,
  steamboats, the ship, wild animals, camps, 13 building interiors, the title screen and the ground
  all use it.
- Sound is placeholder, made in code. "Depot" is a working title.
- Saves are `depot_slot_1.json` to `depot_slot_3.json` (plus `_auto` copies) and settings are
  `settings.cfg`, in Godot's user data folder (on Windows: `%APPDATA%\Godot\app_userdata\Depot`).
- Terrain affects walking speed: roads are fast, trails nearly as fast, grass is
  normal, crop fields a bit slower, rough scrub and the creek ford are slow.
  Paths prefer roads and trails automatically. The creek can only be crossed at the ford.
