# Play together (#209)

Two to six players run one factory. One computer keeps the factory; everybody plays in a web browser on the same home or office network. Nobody needs an account, and nothing leaves your network.

## Start

1. In the game, open **Play → Play together** and choose the number of players. Windows may ask to allow the app on your network: allow private networks only.
2. The window shows an address and one code per player. Give each player their own code. There is also a code for people who only want to watch.
3. Each player opens the address and enters their code. The host can play too: press **Play on this computer**.

From the command line: `UnderNewManagement.exe -- --coop-host players=3` (also `difficulty=0` to `2`, `lang=es`, `port`, `folder` and `bind`).

## Who does what

| Duty | Can do |
| --- | --- |
| Floor and machines | Build, move and sell machines |
| Material and repairs | Buy material and spare parts, have machines serviced |
| Crew and order limit | Hire, teach, and set how many orders are on the floor at once |

Two players share the three duties. With more than three, two people hold the same duty. If both want the same tile, the first gets it, the second reads why not, and it is paid for once.

**Decided together:** starting the clock, the next shift, the expansion, the emergency funding and the answer to tomorrow's problem. One player asks, another agrees or says no. Anybody can stop the clock. It also stops when nobody is looking.

## Go on another day

Every change is saved on the host's computer. Open **Play together** again: the same codes open the same factory, with the clock stopped. If you start a new one, the old factory is kept beside it: its folder in the game's user data folder is renamed to `shared_factory-` and a number.

## Limits

- The browser page shows a plain floor plan, not the 3D floor. It has the core of a campaign: machines, material, crew, orders and chapters. Everything else in the full game, such as finance or lessons, is not on it.
- Traffic is plain HTTP. Somebody who watches the network can read the codes and act with them. The game says so before it starts. Use a network you trust, never public Wi-Fi, and do not forward the port to the internet. The other limits are those of the [class market host](CLASSROOM.md#what-is-exposed), whose network code it shares.
- An administrator can [switch shared play off](DEPLOY.md#switch-off-every-network-feature) for every user of a computer.
- There is no matchmaking, no ranking and no hosted service.
- No independent security review has been done, and no group of players has tried it yet.
