# BuildETA (constant size)

Shows an ETA label above every unit under construction that you can see (your allies' units, or all units when spectating with full view). It is a modified copy of the base game's `luaui/Widgets/gui_build_eta.lua`, originally by trepan, modified by jK and then by eeems.

## Changes from the base widget

- The label is drawn at a constant size on screen. Zooming in does not make it larger and zooming out does not make it smaller.
- The label size is a setting.

## Settings

In **Settings > Custom > BuildETA (constant size)**:

- **ETA text size**: label height in screen pixels, from 8 to 48. The default is 16. The setting is saved between games.

## Install

Install through the BAR Workshop or copy `gui_build_eta_scaled.lua` directly into `data/LuaUI/Widgets/`. Enable **BuildETA (constant size)** in the F11 widget list. The slider appears while this widget is enabled. The built-in **BuildETA** runs independently, so both can show labels. A new build shows `???` until enough progress has been measured.
