# Forever One Button - Pad

## 2.0.0

- Integrates One Button Pad with the Forever Pixels dashboard and its Account and Character profiles.
- Uses Polestar styling for the binding editor, grid hint strip, and native action-bar cues.
- Adds an optional migration addon to carry forward settings from the old folder.

## 1.9.3 - unreleased

- Brighten button-shaped highlights and increase the size of suggestion numbers.

## 1.9.2 - unreleased

- Match the action-bar highlight to the native button shape. Face buttons get
  circular rings and the D-pad gets rounded outlines.

## 1.9.1 - unreleased

- Highlight matching spells and items directly on the native gamepad bars.
- Hide the separate Forever One Button grid on first load using its own grid
  command. The recommendation engine stays active.
- Keep saved paddle mappings available in the optional grid mode.

## 1.9.0 - unreleased

Cells 21-30 can now take a pad button, matching Forever One Button's 30-cell
grid. Eighteen pad buttons exist, so eighteen cells can be mapped at once.

- `ns.MAX_SLOTS` follows the upstream grid (30) instead of stopping at 20.
- The addon reports its version from the TOC; there is one place to bump.
- The TOC names a real publisher, and carries the licence, category and
  website.
- Fix startup under the WoW addon loader and keep pad overrides paused while
  options are open.
- Add opt-in native gamepad action-bar cues for matching spells and items.
- Preserve valid saved mappings in cell order during settings cleanup.
- Package the addon icon, TOC-listed files and license in the same archive.

Not published: nothing in this version has been proved in the client yet. The
`Verified` section of the README is where that gets recorded.

## 1.8.1 - unreleased - reconstructed from the README, needs owner confirmation

This folder has no history before this file: no git, no changelog, no earlier
copies. The entry below is rebuilt from the README and from the code as it
stands; it is **not** a record of what 1.8.1 actually changed.

- Pad buttons reach Forever One Button's cells on a release edge, through this
  addon's own press button; `/fobpad press direct` binds the cells themselves.
- `/fobpad check`, `/fobpad status`, `/fobpad env` and `/fobpad doctor` report
  the mapping, delivery and the chain up to the cast, naming the link that
  broke.
- Hint strip under the reminder row, with Xbox and PlayStation glyphs.
- Options window navigable with the pad: rows, Left/Right, A, B, click-to-arm.
- Presets: dpad4, face8, paddles4, triggers4.
- `FOBPad` API for other addons.

> The TOC carried version 1.8.2 before this work started, and no entry explains
> it. Confirm what 1.8.1 and 1.8.2 changed before either is published.
