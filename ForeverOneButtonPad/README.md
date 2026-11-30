# Forever Pixels: One Button Pad

Install the `ForeverPixels_OneButtonPad` folder in the Forever client with
Forever Pixels, Polestar, Polestar Settings, and Forever One Button. Open the
shared minimap launcher or run `/fp`, then select **Open** beside **Forever Pixels:
One Button Pad**. The module loads at login so saved paddle overrides and HUD
cues are ready for play. `/fobpad` opens the same settings.

### Upgrade from Forever One Button - Pad

Exit the client so it saves your current controller preferences. Back up the old
`Interface/AddOns/ForeverOneButtonPad` folder outside `AddOns`. Replace that folder
with the identically named folder from the companion **Migration** archive, and
install the new module beside it. Keep your `WTF` SavedVariables files in place.
Enable both addons and sign in. Select the **Account** profile under
**Forever Pixels → Profiles** to import the old account preferences once.
An existing Character profile remains independent. After confirming the
import, the migration addon can be disabled. Keep the old SavedVariables as
a backup. Fresh installs only need the main archive.

Use **Edit bindings** for controller presets, explicit cell assignments, and
physical-button capture. The editor pauses the addon's overrides until it
closes. Use Tab or Up/Down to move, Left/Right to cycle values, Enter to activate
or start capture, and Escape to cancel or close. Settings entered in the hub
use the current suite profile. To apply a preset to the mapping, select it in
the binding editor. The advanced configuration contains the label style, press path, queue limit,
and preset followed by one cell number per button in controller order. A zero
means unassigned. The editor shows button names and checks for duplicates.

## Controller reference


A gamepad display for [Forever One Button](https://github.com/DoctorB/forever-one-button)
on WoW Forever. It highlights suggested spells and items on the native
controller action bars you already use. Press your usual controller button
to cast the highlighted action.

On the first 1.9.1 load, Pad hides the separate Forever One Button grid using
its built-in command. Forever One Button continues to supply recommendations.
Use `/fobpad grid show` to bring the grid back and `/fobpad paddles on` if you
also want your saved paddle-to-cell bindings.

The TOC lists only Forever's interface (`16001`), so the addon does not load on
retail: there is no Forever One Button there to connect to.

## What it does

* **Highlights your native action buttons.** Queue numbers and colored borders
  follow the spells and items on the current controller bar page.
* **Optionally binds pad buttons to Forever One Button cells.** The overrides live on this
  addon's own frames, so Forever One Button keeps clearing and re-applying its
  own keys without disturbing them. Each mapped button has its own secure press button that
  forwards one click to the cell on the release edge; `/fobpad press direct`
  binds the cells themselves instead.
* **Shows the button, not the key.** A strip under Forever One Button's
  reminder row repeats the current suggestions with your pad glyph (`A`, `X`,
  `D-pad up`, `LB` ...) and the cell each one is on. It follows that row if
  Forever One Button builds it late or moves it. Gold for the first
  suggestion, cyan for the rest, purple for a burst cue, red `!` for an
  interrupt, orange `D` for a defensive.
* **Never takes a button silently.** A pad button already used by a client
  binding, or by Forever One Button's own key for a cell, is reported by
  `/fobpad check`, and the pad binding steps aside for that owner.
* **Can prove it works.** `/fobpad check` watches a real button press and the
  cast it should cause, and says which link broke when nothing happens.

## Install

1. Copy the `ForeverOneButtonPad` folder into
   `World of Warcraft\_forever_\Interface\AddOns\`.
2. Restart the client or `/reload`.
3. Leave your spells on your normal controller bars and run `/fobpad doctor`
   to see how many visible action buttons and highlights Pad detects.

## Presets

| Preset | Cells | Buttons |
| --- | --- | --- |
| `dpad4` (default) | 1-4 | D-pad up, right, down, left |
| `face8` | 1-8 | A, B, X, Y then D-pad up, right, down, left |
| `paddles4` | 1-4 | Paddles 1-4 (pads that have them) |
| `triggers4` | 1-4 | LB, RB, LT, RT |
| `none` | - | nothing bound |

Pick one with `/fobpad preset face8`, or with the *Preset* row in the options.
A preset only fills the mapping once; after that every cell is edited on its
own, by clicking its row and pressing a pad button, with Left/Right on its row,
or with `/fobpad bind <cell> <button>`.

### A note on the native gamepad UI

The native gamepad beta binds its own fixed functions (A jump, B back,
X interact, Y inspect, LB/RB targeting, LT/RT action-bar switching) and puts
four ability slots on the D-pad. The default preset reuses the D-pad, which is
the one place Blizzard already expects abilities: your pad presses cells 1-4
there, and the hint strip tells you which of them Forever One Button is
pointing at. The face-button preset takes A/B/X/Y away from their native
functions while this addon is loaded, which is why it is not the default.

Only single buttons are used. Triggers are not used as modifiers, because on
the native gamepad they switch action bars rather than act as Ctrl/Shift.

## Native gamepad action-bar cues

Native action-bar cues are on by default. Use `/fobpad native off` or the
**Native action-bar cues** option to toggle the
suggestion numbers and interrupt or defensive marks on visible native gamepad
buttons holding the matching spell or item. The setting persists
across reloads, and follows the addon-wide on/off switch. The addon reads the
current bar page, so a cue goes away when its button changes to a different
action. The optional grid hint strip shows which buttons are mapped to FOB
cells when grid paddles are enabled and the grid is visible.

## Options window

`/fobpad` opens a short window with a status block, display settings, and one row for
each cell that has a pad button. Cells without one are not listed; bind them
with `/fobpad bind <cell> <button>`.

* **Up / Down** move between rows
* **Left / Right** or **A** change the selected row
* **B** closes it
* **left-click a cell row, then press a pad button** to bind that button to it
* **right-click** counts the row down

Left/Right on a cell row cycles through the pad buttons, wrapping through
`none` (which clears the cell's button). While the window is open the cell
bindings are cleared, so pressing A to change a row cannot cast anything; they
are re-applied when it closes.

A click on a cell row arms it: the row turns blue and reads *press a pad button*,
and the next button the client reports goes to that cell. It is the same path as
`/fobpad bind`, refusals included - a button another cell already holds is
refused and the row keeps what it had, and nothing is captured in combat. The
window's pad navigation waits for that one press, which is why A binds instead
of counting up while a cell is armed; clicking the armed row again, closing the
window, applying a preset, or changing a row's button by hand cancels it, and
the row list is rebuilt after a capture, a bind or a preset so it matches the
cells that have a button. The setting is
saved at once and the overrides follow when the window closes.

## One command: `/fobpad check`

There is no manual test list and no separate conflict report. `/fobpad check`,
out of combat, re-applies the bindings, prints the mapping and how many bound
cells took an override, checks for buttons the client or Forever One Button
already uses, and then listens for 12 seconds. `/fobpad status` prints the same report and stops
there: no listening, no waiting.

`/fobpad doctor` is the one command to run when you just want an answer: it runs
`env`, `status` and a forced self-test in one pass, out of combat, and ends with
a single verdict line - `doctor: ready - 4 pad button(s) on the cell path, press
path forwards.` or `doctor: ready - 4 pad button(s) bound directly to the cells.`
If a probe cannot settle the press path, that first line says so in the same
sentence (`press path unproved (self-test: could not run), so /fobpad check is
the one to run`); the rest is `doctor: not ready - the lines above name the
reason.` It probes before the report, so the bindings are applied along the path
the probe settled on, and it adds nothing of its own to the diagnosis.

Press a mapped button during those 12 seconds. The window runs to the end and
then reports, so pressing each button once gives a count as well as a proof.
The lines to read are:

| Line | Meaning |
| --- | --- |
| `bindings applied: 4 of 4 bound cell(s)` | the overrides went into the client |
| `pad delivered: PADDUP (D-pad up) -> cell 1` | the client handed the button to addons |
| `bindings fire: PADDUP pressed cell 1, and Fireball was cast` | end to end: button, press button, cell, cast |
| `check: 4 of 4 pressed button(s) fired their cell` | how much of the mapping proved itself |

And the lines that name a break:

| Line | Meaning |
| --- | --- |
| `no pad button reached the addon` | delivery, not bindings: GamePadEnable, or the gamepad UI consuming the button |
| `PADDUP (D-pad up) reached the addon but its cell never fired` | delivery works, so the press button did not forward, or that cell had nothing usable. On the cell path the line names `/fobpad press direct` itself |
| `press path: direct (the press button did not forward a test click)` in `/fobpad env` | the self-test ran and the click never arrived: the addon already switched to the cell path |
| `PADDUP (D-pad up): 1 pad press(es), 3 fire(s) - the client repeated it while held` | the cell ran more than once for one press: you held it, or the client did |

Cells whose action is an item only prove that a cast followed, not which item;
the check says so.

### Who presses the cell

Each mapped pad button gets its own secure button in this addon. The override
lands there rather than on Forever One Button's cell: it takes the click, acts
on the release edge, and forwards exactly one click to the cell, which still
does the executing. One press is one forward, whichever edge the client's own
*cast on key press / key release* action-bar setting would have picked for
Forever One Button's keys, and a held button adds nothing of our own.

The addon does not assume that path works. Once per load, out of combat, it
builds a throwaway press button that forwards one click to a button of its own
whose `OnClick` only sets a flag: no cell is touched and nothing is cast. If the
flag stays clear, this client does not honour the click case and the override
goes to the cell directly instead, so a client that cannot do it still has a
working pad. `/fobpad env` says which happened - `press path: cell (self-test:
forwards)` or `press path: direct (the press button did not forward a test
click)` - and `/fobpad selftest` runs the probe again and prints the verdict
rather than trusting the first answer forever.

What owning the press cannot do is stop the client from re-delivering a *held*
button. If the client repeats the press, each delivery is one forward, and the
check counts that rather than claiming it away.

`/fobpad env` answers the setup questions without pressing anything: the addon
and Forever One Button versions, whether the native gamepad is on, whether this
client has `Frame:EnableGamePadButton` and the override binding functions,
whether the reminder row and queue strip exist, what the hint is anchored to,
the mapped cells plus any button the client or Forever One Button already uses,
and how many overrides are live. It only reads, so it is safe in combat, and it is the first thing to run
when `/fobpad check` reports something unexpected.

## Commands

| Command | Effect |
| --- | --- |
| `/fobpad` | options |
| `/fobpad check` | the diagnostic above: report, then a 12 second watch |
| `/fobpad status` | the same report only: applied mapping and conflicts |
| `/fobpad env` | what the client exposes: pad events, override bindings, frames, mapped keys, applied count (read-only) |
| `/fobpad doctor` | `env`, `status` and a forced self-test in one pass, then one verdict line |
| `/fobpad press cell|direct` | our own press button forwards the click, or bind the cells directly |
| `/fobpad selftest` | forward a test click to our own button and report the verdict |
| `/fobpad preset [name]` | list presets, or apply one |
| `/fobpad bind <cell> <button>` | e.g. `/fobpad bind 3 PAD1`, `none` to clear |
| `/fobpad labels xbox|playstation` | button glyphs on the hint strip |
| `/fobpad on` / `off` | the whole connection on or off (a change refused in combat is reported, not claimed) |
| `/fobpad apply` / `clear` | apply or drop the pad overrides (a clear in combat happens when combat ends) |

## How it connects, without patching Forever One Button

Forever One Button creates one named secure button per cell
(`ForeverOneButtonCell1..30`), plus `ForeverOneButtonGrid`,
`ForeverOneButtonQueueStrip` and `ForeverOneButtonReminders` below the strip. The grid shows up to 30 cells; a pad has 18 buttons, so at most
18 cells can hold one.

On every queue change it stores the position of
each suggestion on the cell frame itself (`queuePosition`, `queueReady`,
`burst`, and `positionText` with `1`, `!` or `D`).

This addon reads those published fields, never its private tables, and binds
`SetOverrideBindingClick(owner, false, "PAD1", "ForeverOneButtonPadPress3",
"LeftButton")` on its own owner frame. That target is the addon's own secure
button, set up once per mapped cell: `useOnKeyDown` off, so it acts on the
release edge, and `type1 = "click"` with `clickbutton =
"ForeverOneButtonCell3"`, so acting is a click on Forever One Button's cell.
The cell still executes in secure code, so "you press every key" is untouched;
the addon only decides that one press is one click.

With `/fobpad press direct` the override names `ForeverOneButtonCell3` itself
instead, which is what every earlier version did.

* Empty cells, and cells whose action cannot be read yet (a `/reload` in combat
  defers Forever One Button's attributes), are left unbound so the pad button
  stays available.
* If Forever One Button changes a cell, the bindings are re-applied out of
  combat only, once per change.
* If Forever One Button is missing, the addon reports "not found" and stays
  idle.

## Verified

Nothing here has been run in the client yet. The lines below are the ones to
fill in from a real session; until they name a build, treat the addon as
untested, however much of the code looks settled.

- client build: `(fill from GetBuildInfo())` — needs a run in the client
- Forever One Button version: `(fill from /fobpad env)` — needs a run in the client
- `/fobpad doctor` -> `(fill: ready - n pad button(s) ...)` — needs a run in the client
- `/fobpad check` -> `(fill: n of n pressed button(s) fired their cell)` — needs a run in the client

Three things the checks cannot settle on their own:

* the options' pad rows, and capture, need `Frame:EnableGamePadButton` to exist
  on Forever;
* the hint strip follows `ForeverOneButtonReminders`, the row Forever One
  Button anchors 4px below its strip; it re-points on show, on resize and on
  every redraw, so a row built late or renamed is followed instead of leaving
  the strip behind, and without that row it sits under the strip (on the
  screen when neither exists);
* the self-test itself: it assumes a click from Lua on our own secure button
  reaches the target's `OnClick` on Forever, which is what makes the press path
  provable at all. If the test cannot run it says nothing rather than guessing,
  and the pad keeps the cell path.

## Files

```
ForeverOneButtonPad/
  ForeverOneButtonPad.toc
  Core/Init.lua       namespace, print, secrets helpers, shared OnUpdate driver
  Core/Pad.lua        pad button IDs, glyphs per device family, cycling
  Core/Settings.lua   saved variables, presets, cell -> button mapping
  Core/Bridge.lua     reads Forever One Button's published cell state
  Core/Bindings.lua   plan, apply and clear the overrides; press button; conflicts
  Core/Check.lua      /fobpad check, status and doctor: mapping, delivery, one verdict
  UI/Hint.lua         the pad strip under Forever One Button's reminder row
  UI/Options.lua      status, preset and the mapped cells; pad-navigable
  Core/Commands.lua   /fobpad
  Core/Events.lua     lifecycle, deferred apply, FOBPad API
```

## API for other addons

`FOBPad` is a small read-mostly global:

```lua
FOBPad.version                    -- the TOC version, filled when the addon loads
FOBPad.GetMapping()               -- [cell] = "PAD1" | nil
FOBPad.GetSuggestions(limit)      -- { {slot=, position=, ready=, burst=, mark=}, ... }
FOBPad.IsForeverOneButtonLoaded() -- boolean
FOBPad.Apply() / FOBPad.Clear()   -- re-apply or drop the pad overrides
FOBPad.ShowOptions()
```

No code from Forever One Button is copied here; it is used only through the
frame names it creates.
