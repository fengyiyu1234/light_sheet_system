# App guide (`LightSheetControl.mlapp`)

This app was renamed in Nov 2026 from `app_for_lightsheet_V2_main_autofocus_autopower_V5.mlapp`;
the code is the same, and "V5" below refers to this app.

The app is a single App Designer class of about 6000 lines. About 1000 of those lines
are auto-generated UI layout (`createComponents`). The callbacks below are listed by name;
find them in App Designer's Code View or with Ctrl+F.

> `.mlapp` is a zip file, so `git diff` can't show changes to it. To read or diff the
> code outside App Designer, unzip it and read `matlab/document.xml`: the whole class
> is inside one `<![CDATA[ ... ]]>` block.

## 1. Start-up (`startupFcn`)

1. Runs `addpath` on the code folders, found relative to the app file (`fileparts(which(class(app)))`).
2. `controlParameters` and `allLasers` are taken from the base workspace (created by the init script).
3. Turns all 4 lasers off and moves the filter wheel to position 1.
4. Reads `states_record.xlsx` (from the app folder) into the GUI tables:

| Sheet | Property / UI table | Contents |
|---|---|---|
| 1 | `state_stage` | X Y Z T (overwritten with live stage values right away) |
| 2 | `state_path` | Galvo X/Y/Z voltage per path. Galvo X/Y of path 1 are shown in `UITable_path` (since 2026-11-05 one 1x4 table GalvoX / GalvoY / Excitation / Detection, filled by `refreshPathMotorTable`) |
| 3 | `state_motor` | Excitation (row 1, ExtLens1) / ExtLens2 (row 2) / detection (row 3) lens positions (mm). Rows 1 and 3 are shown in `UITable_path`; `UITable_motor` is hidden by `applyLayout` (2026-11-05) |
| 4 | `state_afg` / `UITable_afg` | AFG offset 1/2, ramp top/bottom (mV) per color |
| 5 | `state_offset` / `UITable_offset` | **Per-color calibration**: Galvo_X/Y/Z, Detectionlens, Excitionlens. Rows 1–4 = 488/561/640/730 |
| 7 | `HDPRTable` | 640 nm analog mode: power list (row 2) and exposure list (row 3) |

   **The app never writes this file back.** Values saved with "save offset for different color"
   or edited in the tables only last until the app closes. Each imaging run does save a
   snapshot (`imaging_params_<time>.xlsx` in the data folder); to keep a calibration,
   copy it into `states_record.xlsx` by hand.
5. Puts the AFG into DC at the stored offsets, reads both lens positions, and sets the camera exposure to 100 ms.

Sign convention: `Shutterstate1 = 4` (V) means the shutter is open, `0` means closed. Every hardware
write is `outputSingleScan(s1, [shutter, galvoX, galvoY, galvoZ])`.

## 2. UI panels and their callbacks

| Panel / control | Callback(s) | What it does |
|---|---|---|
| Wavelength dropdown (since 2026-12-03 shown as the Channel buttons 488 / 561 / 640 / 730 made in `applyLayout`; a click on the selected one = None; the drop-down is hidden and keeps the value) | `LightwavelightValueChanged` | Turns on one laser and the others off, sets power, then applies that color's row of `UITable_offset` to the galvos and both lens motors |
| Laser Power | `LaserPowerValueChanged` | Sets the power of **all** lasers (clamped to 0 – each laser's `maxPower`; since 2026-12-06 `maxPower` is read from the laser at start-up, `SOUR:POW:LIM:HIGH?` in `OBISgeneral/MaxPowerObis.m`, fallback 30 mW; before: fixed 30 mW). The imaging run clamps all four colors to `maxPower` too (was 20 / 20 / 20 / 30 mW for 488 / 561 / 640 / 730; 640 since the same day, approved by Fengyi; the Analog power matrix itself still goes through the voltage calibration, max 5 V) |
| Shutter | `ShutterButtonValueChanged` | Opens/closes the shutter using the current color's galvo offset |
| galvo_X / galvo_Y sliders, Reset | `galvo_*SliderValueChanged`, `Reset_galvo_XYButtonPushed` | Writes galvo voltages directly. Since 2026-11-04 each slider also has ◀/▶ buttons and a step dropdown (0.1–0.001 V, default 0.01), created in `applyLayout`; they call `galvoStep(app, axis, delta)`, which moves the slider (clamped to its Limits) and runs the slider callback |
| Filter wheel (since 2026-12-03 shown as the Filter buttons 525 / 593 / 676 / 785 / Notch, same size as the Channel buttons; a click on the selected one = None; the drop-down is hidden). The Light path drop-down is hidden since 2026-12-03 (only `path1`) | `FilterwheelValueChanged` | `pos=1..6` |
| Enable / Disable Camera | `EnableCamButtonPushed`, `DisableCamButtonPushed` | Live View: a blocking `while` loop in `EnableCam` that runs until `myhandles.continue = false`. Enable turns on the laser of the selected wavelength and opens the shutter (and sets the Shutter button). Since 2026-11-06 Disable **only stops the camera**: lasers and shutter stay as they are (lasers off with wavelength "None", shutter with the Shutter button). Since 2026-11-06 the two buttons are large, in the centre of the top bar |
| Live View tools | `ShowGridCheckBoxValueChanged`, `ImagecontrastValueChanged`, `Exposure_timeEditFieldValueChanged` | Tools that work while Live View is open. **Show Grid** shows a centre crosshair (since 2026-11-04 directly on the main window; the "Live View Buttons" panel and Run AutoFocus were removed) |
| Stage arrows ⏫⏬⍟⌾⏪⏩↺↻, step dropdowns, Get Position | `Button*_Pushed`, `*_stepDropDownValueChanged`, `GetPositionButtonPushed` | Relative stage moves. Moves are blocked while the status lamp is green (a scan pattern is active), except depth (Y) moves. Since 2026-11-09 also with the arrow keys (see keyboard shortcuts below). Since 2026-11-20 (`applyLayout`): ⏫⏬⏪⏩ larger in the middle of panel 2, step drop-downs in the corners (Up/Down step, Left/Right step, Depth step); the depth buttons are labelled **Close to camera** (⍟ `Button_5`, Y − step, limited by Min Z) and **Away from camera** (⌾ `Button_6`, Y + step). With Paint on (and its window open) the four arrow buttons do the Paint moves (`paintMoveInstead`), like the arrow keys |
| Excitation / Detection lens ◀ ▶ | `left/rightButtonExt/Obj`, `Ext/ObjStepsizeDropDown`, `lensButtonsOn` | Newport relative moves (`1PR`), then reads the position back with `readLensPos` (discards stale replies, waits until the motor stops). ◀ (`leftButton…`) = `+step` (position up), ▶ (`rightButton…`) = `-step` (position down); the arrows are set in `applyLayout` (Design View still says left/right). Since 2026-11-20 both buttons of a lens are disabled during its move; clicks made meanwhile do nothing |
| save offset for different color | `saveoffsetfordifferentcolorButtonPushed` | Reads both lens positions from the motors, then copies the galvo and lens values into the selected color's row of `UITable_offset` (in memory only). Since 2026-11-20 the offsets are shown and edited in the transposed table `OffsetView` |
| Paint Mode (Paint, Center, Save paint; Up/Down/Left/Right hidden since 2026-11-20) | `PaintButtonValueChanged`, `Up/Down/Left/RightButtonPushed` (called by the stage arrows / arrow keys when Paint is on), `CenterButtonPushed`, `SavepaintButtonPushed` | Builds a stitched overview on a 21x21-tile canvas (0.65 µm/px) to find the sample and center it. Paint moves need a step ≥ 40 µm (else a message and no move) |
| AFG_scan, Roll Scan / Roll slider | `AFG_scanButtonValueChanged`, `RollScan*`, `RollSlider*` | Turns the light-sheet ramp on AFG ch1 on or off; roll uses ch2 |
| **M-by-N tiles panel** | see section 3 | Multi-tile z-stack acquisition |
| 640 nm analog tools: StopAnalog, SvAFG2 | `StopAnalogButtonPushed`, `SvAFG2ButtonPushed` | **StopAnalog** returns the 640 nm laser to CW, sets `afg2` ch1/ch2 to 0 V DC and the camera to internal trigger (use it if 640 nm Analog imaging stops with an error). **SvAFG2** runs a full exposure x power matrix from `HDPRTable` column 3 at the current position. The colleague's test controls SaveImAFG2, SaveImCam, TestTrigger and AFG_Manual_mW were removed on 2026-11-04 (code in `_archive/MMcodeOrcaV2/LightSheetControl_before_remove_test_callbacks.mlapp`). `isAnalogMode` is still set by StopAnalog but never read. The 640 nm Analog *imaging* mode (Mode 640nm = Analog: two light intensities for the 640 nm channel) is in `startimagealltilesButtonPushed` and does not use these buttons; **do not change it** |
| Paint tile grid (2026-11-04) | `drawPaintTileGrid`, `selfmade/paintTileGrid.m` | In the Paint view, orange boxes show the Vertical x Horizontal tiles that create scan pattern would make at the current position (15 % overlap, numbered); redrawn after every Paint move and when the tile fields change |
| Tile focus + tile table (2026-11-20) | `setTileFocus`, `clearTileFocus`, `tileFocus`, `refreshTileTable` (buttons, label `TileFocusInfo` and table `TileTable` made in `applyLayout`, panel 3), `selfmade/tileFocusOf.m`, `tileTableData.m`, `focusSheetRows.m` | Per-tile focus of the detection (Obj) lens. **Set tile focus** reads the detection lens position and stores it for the current tile (move to tile) and the current wavelength, in `checkpoints_multipletile(t).tile_focus` (1x4, mm, NaN = default). **Tile focus = default** clears it. Works after create scan pattern, also before the tile's start/end are saved; not on skipped tiles. The table lists every tile: #, Start, End, and the focus of 488/561/640/730 (`default` = the color's Detection value in the offset table). Since 2026-11-20 the Tile States box is hidden (the table replaces it; unsaved tiles show `none` as Start/End). The hidden box still holds the status text that start image all tiles checks (line 1 ends with "Yes" when all tiles are saved) Clicking a row of the table asks "Move the stage to tile N?" and then does the same as move to tile (`selectTileFromTable`; nothing for the current tile or during imaging) |
| Focus editor (2026-11-20) | `selfmade/focusEditor.m` (button "Focus editor" in panel 3, made in `applyLayout`), `tileFocus(app, t, k, y)`, `isImaging`, `selfmade/tileFocusOps.m`, `focusAtDepth.m`, `focusSegments.m` | Separate window (classic figure, over panel 4) for the current tile (start/end must be saved): one bar per color from start (left) to end; grey = default, blue = tile focus, orange = depth segment; blue line = point, dashed = stage depth; the current wavelength's row is highlighted. Pick the point (click a bar, type it, or Use stage depth), adjust Obj, then **start -> point** / **point -> end** with the current lens or with Default. Later settings overwrite earlier ones; the point belongs to "point -> end". **Whole tile** = Set tile focus; Set tile focus and Tile focus = default remove that color's segments. Also Move stage here, Lens to focus here, Undo last (this window only), Refresh. Data: `checkpoints_multipletile(t).focus_ops` (rows `[k from to focus]`, NaN = default). Locked while imaging. The tile table shows `N seg` when a color has more than one part It always shows the current tile (move to tile) and wavelength; since 2026-11-20 it redraws by itself when either changes (`onCleanup` refresh in `movetotileSpinnerValueChanged` / `LightwavelightValueChanged`) |
| export tiles / import tiles (2026-11-04) | `exportTiles`, `importTiles` (bound to `exporttilesButton` / `importtilesButton` in `startupFcn`), `selfmade/writeTileList.m`, `readTileList.m` | xlsx with sheets `Tiles` (one row per tile: saved, skip, start/end, stage X/Y/Z, path, planned X/Y/Z, and since 2026-11-20 Focus488_mm..Focus730_mm, empty = default), `Grid` and (since 2026-11-20) `FocusSegments` (Tile, Color_nm, From_um, To_um, DetLens_mm per Focus editor operation); importing makes it the current scan pattern. `imaging_params_*.xlsx` also gets these sheets |
| command-window log (2026-11-04) | `startLog`, `selfmade/flushDiary.m` | `diary` to `<repo>\logs\` at start-up, moved to `<output folder>\matlab_log_<date>.txt` when the saving directory is chosen; written to disk every 30 s and after every tile |
| Window layout (2026-11-04) | `selfmade/applyLayout.m`, called in `startupFcn` | At start-up, moves the components into 5 panels by workflow (top bar, 1 channel tuning, 2 stage + Paint, 3 z per tile, 4 acquisition), window 960 x 960 on the left half of the screen; Live View and Paint open on the right half (`[965 45 945 945]`). Roll slider / Roll Scan are hidden. Top bar (2026-11-07): wavelength, laser power, filter wheel on the left; light path and shutter on the right. The offset table has no Galvo_Z column since 2026-11-07 (removed from `app.state_offset` at start-up; imaging sends 0 V on the roll channel). Design View still shows the old layout; components not placed by `applyLayout` are listed in the command window. Remove the `applyLayout(app)` line to go back **Layout v2 (2026-11-20):** 4 panels: a settings panel on top left (old top bar + panel 4: directory, laser/camera, light path, autofocus method, colors with power/exposure, z step, AF step, 640 nm mode and tools, HDR powers, reset/start), as wide as panels 1 (channel tuning) and 2 (stage + Paint) below it; panel 3 (z bounds and focus per tile) full height on the right, 430 px wide. Galvo buttons/step below each slider; lens buttons narrower; `UITable_path` is 4x1 (rows GalvoX, GalvoY, Excitation, Detection; `UITable_pathCellEdit` uses the row index); the offset table is shown transposed as `OffsetView` (rows GalvoX, GalvoY, Det, Ext; columns 488..730; edits go through `offsetViewEdit` into `app.state_offset` and the hidden `UITable_offset`, which the rest of the code still reads; `refreshOffsetView` after start-up and save offset). The Focus editor window now opens over the lower part of panel 3 |
| Window layout v3 (2026-12-02) | `selfmade/applyLayout.m` (rewritten), `selfmade/tileGrid.html` | Replaces v2 (backup `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_v3_modern.m`). Grid layout, window still 960 x 960 on the left half. Top bar: theme drop-down (6 colour themes, `uifigure` Theme dark/light + colours), Shutter, one **Live View** button (runs the EnableCam / DisableCam callbacks; shows "Stop Live View" while a figure named "Live View" is open). Three columns, widths dragged with the bars between them (double-click = default); every module collapses by clicking its title (one-line summary when collapsed). Column 1: **Acquisition** (folder; colors with power/exposure; 640 nm mode: in Analog the HDR table + Test matrix (SvAFG2) / Stop Analog appear and the 640 exposure is greyed, the 640 power stays (reference power); z step, "AF every" + hint when AF step < z step/2 (no autofocus); AF method; Reset / Start), **Paint overview** (collapsed at start; Paint on greys the two depth buttons). Column 2: **Live channel** (wavelength, path, laser power with ◀/▶ ±0.5 mW and typed value, filter, exposure, contrast, AFG scan, save image, grid), **Beam alignment** (cards Galvo X/Y, excitation and detection lens: value + ◀/▶ + step; galvo sliders hidden, `galvoStep` as before; offset table, save offset). Column 3: **Tile pattern** (V x H, checkpoints, create pattern, lock lamp; tiles drawn where they are on the sample in a `uihtml` grid, rows = stage X downwards, columns = stage Z to the left as in Paint, from `xyzScanArray`; 3 rows visible, more scroll; a click runs `selectTileFromTable` = "Move the stage to tile N?"), **Tile Z & focus** (◀ Tile n / N ▶ via the hidden spinner; 1 Move: arrow pad + depth buttons (camera side `Button_5` close [J] on top, `Button_6` away [K] below), depth / X Z position (from the hidden Stage_Hardware fields), Min Z + "Set" (Min Z = current Y) + distance to Min Z (red within 2 steps), depth step buttons 1-6 (set the hidden Depth step drop-down), X / Z step; 2 Fine focus (detection lens ◀/▶ = the lens buttons, Set tile focus, Focus = default, Focus editor); 3 Save (save start [S] / end [E], Save + next tile [N], skip tile); key status line). Values are refreshed by a 0.4 s timer `LightSheetUiSync` (UI properties only, stopped when the window closes). Theme, collapsed modules and widths: `getpref/setpref('LightSheetControl')`. `TileTable`, `UITable_path`, `UITable_offset`, the spinner, sliders and Stage_Hardware fields are kept in a hidden panel (the code still reads them). Needs R2023a+ (uihtml events, Theme) |
| Window layout v3.1, 2 columns (2026-12-02) | `selfmade/applyLayout.m` | Changes v3 above (backup `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_2col.m`). **Column 1**: Acquisition, Live channel (AFG scan / Save image / Show grid in one row), Beam alignment (the 4 cards in 2 x 2), Paint overview. **Column 2**: Tile pattern, Tile Z & focus, then **Reset / Start imaging all tiles** (moved out of Acquisition). One drag bar (width of column 1, pref `width2col`, default 466; the 3-column pref `widths` is not used). Tile Z & focus: names as on the sample, **X / Y = lateral, Z = depth** (lateral line "X .. Y ..", where Y is stage Z; drop-downs "X step", "Y step"; Tile pattern hint "X down, Y left"). The 6 depth step buttons are replaced by a **Z step** drop-down (new; items show their key, e.g. "1mm [1]"; it sets the hidden `Inout_stepDropDown` and runs its callback; the keys 1-6 still set `Inout_stepDropDown` and the drop-down follows). The "um to Min Z" line is removed. Fine focus: the step is a drop-down (new; sets `ObjStepsizeDropDown` of the detection lens card and runs its callback). `.mlapp` not changed |
| Window layout v3.2, icons (2026-12-02) | `selfmade/applyLayout.m` | Changes v3.1 above (backup `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_icons.m`). **Icons**: most buttons show a line icon (SVG, written per theme colour to `tempdir/LightSheetIcons`; functions `ico`, `applyIcons`, `iconSvg`); icon-only buttons show their name as tooltip; main actions keep a short text (Shutter, Live View, Create pattern, Import / Export tiles, Reset galvo, Save offset, Start [S], End [E], Save + next [N], Skip tile, Reset, Start imaging all tiles). **Button colour** `c.btn` (light themes: accent tint, dark themes: lighter grey), toggles (Shutter, AFG scan, Paint) accent tint while on. **Paint**: no module any more; Paint / centre / save Paint are in the Live channel tool row (after AFG scan, save image, Grid); hint text removed. **Fengyi's canvas layout**: Beam alignment: Reset galvo + Save offset in one row above the offset table; 1 Move: arrow pad, J / K, then X / Y / Z step drop-downs each with its position, Min Z + set (icon) below; Fine focus: set tile focus / focus = default / focus editor as 3 icon buttons; AF method drop-down 150 px. **Themes**: 11 more after VS Code Light+ / Dark+, GitHub Light / Dark, One Dark, Dracula, Nord, Monokai, Solarized Light / Dark, macOS Terminal Pro. `.mlapp` not changed |
| Window layout v3.3 (2026-12-02) | `selfmade/applyLayout.m` | Changes v3.2 above (backup `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_pair.m`), from Fengyi's canvas edit. Column 1: **Acquisition and Live channel side by side** (sub-columns `S.cols(3)` / `S.cols(4)` in `S.pair`; `setModule` gives both open modules the height of the taller one, so the bottoms line up; collapsed = 36 px), Beam alignment below. Live channel narrow: wavelength / path / filter in one row, laser power - / + , Exp. ms + Contrast, AFG scan / save image / Grid, Paint / centre / save Paint at the bottom after a thin line. Acquisition: "AF every" renamed **"AF step"**, HDR table columns 36 px. Tile pattern: "X down, Y left" hint removed. `.mlapp` not changed |
| Window layout v3.4 (2026-12-02) | `selfmade/applyLayout.m` | Changes v3.3 above (backup `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_vspread.m`). HDR list always visible in Acquisition as a transposed 4 x 2 view `S.hdrView` (rows = wavelengths, mW / ms); `HDPRTable` stays hidden and unchanged, edits are written back by `hdrViewEdit`, `syncUi` copies it into the view. Test matrix / Stop Analog always shown; Analog only greys the 640 nm exposure. Acquisition taller, Live channel rows spread evenly, Beam alignment fills the rest of column 1 (`fill` flag in `setModule`). `.mlapp` not changed |
| Window layout v3.5 (2026-12-03) | `selfmade/applyLayout.m` | Changes v3.4 above (backup `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_shortbtn.m`). Live channel: wavelength drop-down full width on its own row (font 15 bold), path / filter 84 px below; laser power field 70 px with "mW" label; Exp. ms / Contrast 50 px. Tile pattern: Create pattern 150 px, Import / Export 130 px, left aligned. Then (canvas edit, same day; backup `applyLayout_before_livealign.m`) Live channel order: path / filter, "Channel" + wavelength, "Power level" + -/+ mW, Exp. ms above Contrast, tools, Paint. Tile pattern (backup `applyLayout_before_tilerows.m`): row 1 V x H, Checkpts, Create pattern; row 2 Import / Export, Lock; tile grid 246 px (fixed: a '1x' row collapses, `moduleHeight` counts it as 40 px). 1 Move positions Consolas 14 bold with a separate "um" column, step drop-downs 84 px, "Z step" not bold (backup `applyLayout_before_bigpos.m`). Fine focus rows = Save rows {26, 26, 36, 26}; Save fields 84 px; 1 Move X / Y / Z step + Min Z on 4 evenly spread 28 px rows, font 13, drop-downs 92 px (backups `applyLayout_before_ffrows.m`, `_before_movespread.m`). Reset / Start row padded 7 px to line up with the boxes above; tile grid 260 px, Lock next to Export; Fine focus / Save rows fill the boxes (backup `applyLayout_before_bottomright.m`); Fine focus then as Fengyi's canvas edit: rows {26, '1x', 26, '1x', 36, 3, 26}, spacing 0 (backup `applyLayout_before_ffcanvas.m`). `.mlapp` not changed |
| Tile States box (hidden since 2026-11-20) | `updateTileStatus` | Not visible any more (the tile table replaces it), but still filled: line 1: current tile and "save all checkpoints? Yes/No" (the imaging button checks the "s" at the end); line 2: min start / max end; line 3: saved count and tiles not saved; then every tile, two per line (`start -- end`, `skip` or `---`), fixed-width font |

Keyboard shortcuts (2026-11-09; `UIFigureKeyPress` → `stageKeyPress`, `keyMoveDone`):
- `↑`/`↓`/`←`/`→` move the stage like ⏫/⏬/⏪/⏩ (`ButtonPushed`, `Button_4Pushed`,
  `Button_3Pushed`, `Button_2Pushed`). While Paint is on and the Painting View is open they
  run the Paint Up/Down/Left/Right buttons instead (move + new image in the Paint view).
- They work in the control window, the Live View and the Painting View (both get the same
  handler when they are created: the Painting View as `KeyPressFcn`, the Live View since
  2026-11-21 as `WindowKeyPressFcn`, because `magnify()` (called after it in `EnableCamButtonPushed`)
  replaces the Live View's `KeyPressFcn` with its own; before that no key worked in the Live View).
  While the zoom / pan / data-tip tool of the Live View toolbar is on, MATLAB takes over the key
  handlers and the keys do nothing; switch the tool off.
- A key pressed while a key move is running is **dropped** (not queued; `app.keyMoveBusy`),
  so holding a key down moves only one step. Keys are also ignored during imaging
  (`app.imagingBusy`, since 2026-11-20).
- Nothing happens while the focus is in an edit field, drop-down, table, check box etc.
  (the key belongs to that control), or with Shift/Ctrl/Alt. Click on an empty part of the
  window first. (Since 2026-11-20 depth has keys, see below.)
- The same checks as the buttons apply (status lamp green: no move; Paint step < 40 µm: warning).
- The old shortcuts (`a`/`d` tile, `w`/`s` checkpoint, `i`/`o` depth, `k`/`l` save start/end,
  `space` save checkpoints, `←`/`→` detection lens) were switched off on 2026-11-03 and are
  still off; this list was not updated then.

Shortcut keys for the start/end of each tile (2026-11-20; keys in `selfmade/shortcutKeys.m`,
`stageKeyPress` → `runShortcut`, `saveAndNextTile`, `showKeyStatus`). Same windows, same rules
as the arrow keys (dropped while a key action runs, ignored during imaging, with
Shift/Ctrl/Alt or with the focus in a field / drop-down / the tile table):

| Key | Hand | Action |
|---|---|---|
| `1` `2` `3` `4` `5` `6` | left | Depth step 1 mm / 500 / 200 / 100 / 50 / 10 µm (sets the Depth drop-down) |
| `S` | left | **save** next to start (stage depth → start), = `saveButton_3Pushed` |
| `E` | left | **save** next to end, = `saveButton_4Pushed` (end must be > start + 5 µm, else the old message) |
| `J` | right | Close to camera (`Button_5Pushed`, Y − step; at the Min Z limit: beep, no move). Since 2026-12-02: with Paint on, beep and "NOT moved: Paint is on" (the depth buttons are greyed then too) |
| `K` | right | Away from camera (`Button_6Pushed`, Y + step). Since 2026-12-02: blocked with Paint on, as `J` |
| `N` | right | **save checkpoints** for this tile, then move to the next tile (as move to tile + 1). The depth step stays as it is (until 2026-12-08 it was set to 1 mm; `newTileStep` in `shortcutKeys.m`, '' = keep). Refused (beep) unless both start and end were saved on this tile (`startSavedTile` / `endSavedTile`, set by the save buttons and S/E; reset by create scan pattern and import tiles), so the previous tile's values left in the fields are not saved by mistake. On the last tile: saves and stays |

- Result of every shortcut: in the **Live View title** (`Live View | tile 5/32 | step 200um | Y … |
  start … | end … | <result>`; start/end show `-` until saved on this tile), in the bold status line
  under save checkpoints in panel 3 (`app.KeyStatusLabel`), and as `[key] …` in the command window.
- The key list is at the bottom of panel 2 (since layout v3, 2026-12-02: tooltip of the key status line in Tile Z & focus). Since 2026-11-21 the key is also written on the
  button it replaces (`applyLayout`, from the table in `shortcutKeys.m`): **Close to camera [J]**,
  **Away from camera [K]**, start/end **save [S]** / **save [E]**, **save checkpoints [N]**
  (tooltip: + next tile), depth step label **Depth 1-6** (tooltip with the steps).
  To change keys, edit the table and the hint lines in `shortcutKeys.m` (no `.mlapp` edit) and
  restart the app; the button labels follow.
- Since 2026-11-21, after move to tile (spinner, click on a tile-table row incl. Cancel / the
  current tile, `N` key) the **Live View comes to the front with the keyboard focus**
  (`focusLiveView`, only if it is open), so the keys work at once. Not after a failed move
  (warning box).
- Since 2026-11-21 (later the same day) the Live View is the window with the keys **while it is
  open**: it gets the focus when it opens (Enable Camera, after `magnify`) and again at the start
  of the stage arrow (⏫⏬⏪⏩), Close to / Away from camera, the three step drop-downs, save start,
  save end and save checkpoints callbacks (first, so a warning box of the callback still comes on
  top). Not while Paint is on with the Painting View open (same place on the screen). Edit fields,
  tables, sliders and the other buttons keep the focus as before (so typing in a field works).
- The Focus editor window has no key handler (click the Live View or the main window first).

## 3. Multi-tile imaging workflow

1. Set **Vertical tile / Horizontal tile** and press **create scan pattern(center)**.
   `createScanpattern` builds a V x H grid centered on the current position. The tile
   step is 0.65 µm/px x 2048 px x 85 % (15 % overlap), and the status lamp turns green.
2. For each tile, use **move to tile** (or `a`/`d`). Set **start** (`k`) and **end** (`l`)
   depth (stage Y; the start must be the smaller value), then press **save checkpoints** (`space`).
   Since 2026-12-03 move to tile (also N, the tile table / grid click) moves only X and Z: the
   depth (stage Y) stays where it is, so the search on the next tile starts at the depth where
   the previous tile ended (before: back to the depth of create scan pattern).
   For an **empty tile**, press **skip tile (fill blank)** instead (`skiptilesButton`, calls
   `skipCurrentTile`; added 2026-11-04). No start/end is needed. During imaging
   the tile is not imaged: `fillSkippedTile` writes an all-zero image for every layer of the
   global z grid, for every selected color, in the usual folders (X/Z from the position saved
   with the tile; the stage is not moved). Saving checkpoints on the tile later un-skips it.
   When every tile is saved, the struct is also written to `scanpattern.mat`.
   **Tile focus (2026-11-20):** where a color's default focus is wrong on a tile (e.g. a
   crack), move to the tile, choose the wavelength, adjust with Obj ◀ ▶ and press
   **Set tile focus**; the tile table shows the value. **Tile focus = default** undoes it.
   For different focus at different depths of one tile (after its start/end are saved), use
   the **Focus editor** window (see section 2).
3. Choose the colors (W488/W561/W640/W730), their Power_* / Exposure_* values, the z step,
   the AutoFocus step and method, and the 640 nm mode (Serial/Analog). Set the **Image saving directory**.
4. Press **start image all tiles**. This runs `startimagealltilesButtonPushed`, which:
   - (2026-12-06) if the save folder already holds an earlier run (colour folders, `power*_exp*`
     folders or `imaging_params_*.xlsx`; `existingImagingData`), asks "Folder not empty":
     Cancel (default) stops, Continue anyway goes on. Use a new folder for every sample
   - (2026-11-20) after its checks, freezes the main window until it ends (normal end, Cancel or
     error): `freezeGui` greys out every enabled control (incl. the `applyLayout` panels/buttons and
     the tile table), arrow keys are ignored (`app.imagingBusy`) and the window's × only shows a
     message; `unfreezeGui` (via `onCleanup`) puts everything back, controls that were already off
     stay off. **Cancel** in the progress window still works (it is a separate window)
   - writes `imaging_params_<timestamp>.xlsx` (offsets, HDPR, AFG, powers, start/end/slice grids, settings,
     and since 2026-11-20 sheet `10_Focus`: Tile, Color, From_um, To_um, DetLens_mm, Source = tile/default
     for every imaged tile and selected color)
     Since 2026-12-09 the first sheet is `Summary` (all other sheets one below the other; `paramSummary`,
     rebuilt after `9_TotalTime`), empty Sheet1-3 are removed and `8_Settings` follows `4_ImageParams`.
   - for each tile, then each selected color:
     1. switches lasers off, sets the galvo offset and filter wheel, waits 6 s
     2. moves the stage to the tile and its first depth
     3. turns the laser on at the set power, moves both lenses to the color's offsets, and opens the shutter
        (since 2026-11-20 the detection lens goes to `tileFocus(app, tile, color)`, i.e. the tile's
        focus if set, else the color's offset, and imaging waits with `readLensPos` until it has
        stopped; same for 640 nm Serial and Analog). Since 2026-11-20 (depth segments) this is the
        focus at the first depth, and before every layer the code checks `tileFocus(app, tile,
        color, depth)`: if the layer is in another Focus editor segment, the detection lens moves
        there and imaging waits with `readLensPos` (the lens does not move within a segment).
        The periodic autofocus is centred on the focus of the current segment.
     4. for every depth in a **global** z grid (`start_min : step : end_max`, cut to this tile's
        start..end): moves the stage, runs `dynamic_focus` every `focus_count` slices, snaps
        the image, and writes a TIFF
     5. fills the rest of the global z range with zero images so every tile's stack has the same length
   - (2026-12-08) writes `imaging_progress.csv` in the save folder (`imagingProgress.m`): a `start`
     line with the name of the xlsx, one `done` line per color of a tile when all its layers are
     taken and zero-filled, `all,done` / `all,skipped` per tile, `lost` / `stopped` / `cancelled`
     / `finished` events
   - (2026-12-08) **lost connection**: an error of any device on a tile (e.g. `Error in device
     "ZStage:Z:32": Serial command failed`), a failed snap or (640 nm Analog) an image that does not
     arrive within 2 s no longer stops the run at once. `waitForReconnect` closes the shutter (DAQ),
     turns all lasers off (640 nm Analog: AFG2 off, laser back to CW but off; camera internal
     trigger) and tests the devices (`probeHardware`: stages, camera, lasers, lens motors, DAQ) after
     5 s, then every minute, for 10 min. When they answer, the tile is imaged again: the colors already
     done on it are skipped (`colorDone`), the color that was running is imaged again from its first
     layer (same file names, overwritten). No answer in 10 min, Cancel, or a 6th loss on the same
     tile: the run stops as before. `[retry]` lines in the log
   - at the end, turns the lasers off, returns the stage to the start position, and appends the total time to the xlsx
5. (2026-12-08) **Resume imaging** (button left of Start imaging all tiles, `resumeImaging.m`): for a
   run that stopped anyway. Set the Image saving directory to the folder of that run and press it.
   It errors if the folder has no `imaging_params_*.xlsx`; it reads which tiles / colors are done from
   `imaging_progress.csv` (runs before 2026-12-08: from the `[tile]` lines of the log, tile level
   only) and shows a dialog (Cancel is the default) with the tiles to image and every window
   parameter that differs from the xlsx. **Resume imaging** puts the parameters of the xlsx into the
   window (tile list, colors, z step, powers, exposures, autofocus, 640 nm mode, offset / HDPR / AFG
   tables; not the AFG offsets, which the xlsx does not hold) and runs Start imaging all tiles with
   `app.resumeState`: done tiles are not touched (no blank images written again), done colors of the
   interrupted tile are skipped, no "Folder not empty" question, no new xlsx (`resume` line in the
   csv). The global z grid is that of the whole tile list, so the file names match the first part.
   The sample and the stage must not have been moved or re-homed in between.

Output layout:

```
<dir>/<color>/<X>/<X>_<Z>/<X>_<Z>_<Y>.tiff        X,Z,Y = round(pos+30000)*10, zero-padded to 6 digits
<dir>/power<P>_exp<E>/640nm/...                   (640 nm analog mode: one tree per power x exposure)
<dir>/imaging_params_<timestamp>.xlsx             parameters of each run (not written by a resume)
<dir>/imaging_progress.csv                        progress of the runs (2026-12-08; Resume imaging reads it)
<dir>/matlab_log_<timestamp>.txt                  command-window log
```

## 4. Autofocus (`dynamic_focus`)

The search starts from the color's `Detectionlens` value in `UITable_offset`, not from the
current position. Since 2026-11-20 imaging passes a third argument, `dynamic_focus(app, channel,
center)`, with `tileFocus(...)`: the search (and the fall-back position) is centred on the tile's
focus if one is set. Without the third argument it uses the offset value as before. The two methods:
- **Entropy (Original)**: scan ±20 µm in 4 µm steps and take the Shannon entropy of the
  central 1000x1000 crop. The lens moves to the maximum only if the curve has a single peak;
  otherwise it returns to the offset.
- **Tenengrad (default)**: scan ±60 µm in 5 µm steps on a 4x-downsampled image, refine the peak
  with a parabolic fit, and return to the offset if the peak is at the edge of the range.
  After the final move (or the move back) it waits with `readLensPos` until the lens has stopped.

`DCTS` / `abslog2` / `calculate_sharpness` are helper metrics; `DCTS` is not used.

## 5. Dead code still inside the app

Removed 2026-11-21: the 11 callbacks that no UI component was bound to
(`MoveandStitch_3DButtonPushed`, `movetileButtonPushed`, `save_checkpointButtonPushed`,
`SaveImagetwopathButtonPushed`, `zstack_distanceumValueChanged`, `Rotation_stepDropDownValueChanged`,
`Button_7Pushed`, `Button_8Pushed`, `UITable_afgCellEdit`, `save_DButtonPushed`,
`SnapHistogramButtonPushed`), the four `move*` helpers and the commented-out code outside the
imaging callback (old code: git history before 2026-11-21, or
`_archive/MMcodeOrcaV2/LightSheetControl_before_cleanup.mlapp`).
Still there: commented-out code inside `startimagealltilesButtonPushed` (to be cleaned with
the color-block merge) and in the 640 nm / AFG2 parts (left unchanged on purpose).
Several properties are unused, for example `AFG_voltage1/2`, `ExtLens2_pos`,
`checkpoints_onetile`, `xinitPos1`, `scanrow`, `exposure_time`, `flag_request_af`, `flag_request_hist`.
All the `current_path == 2` branches are placeholders (`a=1;`), so only path 1 works.

## 6. Known bugs

Last checked against the code on 2026-11-04 (by reading the code; nothing was run on the
microscope). Priority: **High** = wrong hardware state or lost/misplaced data,
**Med** = a feature fails or the user can be misled, **Low** = cosmetic or log only.

### 6.1 Open

| # | Priority | Where | Problem | Effect |
|---|---|---|---|---|
| 7 | Med | `RollScanButtonValueChanged` | `fwrite(controlParameters.afg, …)` is missing `app.` | Turning Roll Scan on errors before `output2 on` |
| 8 | Med | `PaintButtonValueChanged` | `zeros(2048*21, 2048*21)` (double, about 14.8 GB); `imshow` without `Parent` | Paint can run out of memory; the image can be drawn into the wrong figure |
| 9 | Low | `startimagealltilesButtonPushed`, Excel log | `reshape(x, V, H)`, but `createScanpattern` orders tiles z-fastest (H first); should be `reshape(x, H, V)'`. Same for the new `9_Skipped_Grid` sheet | The start/end/slice/skip grids in the xlsx are arranged wrong (the log only, not the images) |
| 10 | Low | zero-fill loops and `fillSkippedTile` | real file names use the *measured* Y; zero-fill uses the *nominal* grid Y | If the stage lands ±1 µm off, a zero image can be added next to the real slice |
| 12 | ? | `startimagealltilesButtonPushed` | AFG ramp always uses row 2 (561 nm) Top/Bottom for every color | Per-color ramp settings are ignored (may be intentional; ask before changing) |
| 13 | Low | `startimagealltilesButtonPushed` | imaging writes the shutter voltage directly (`[4,…]` / `[0,…]`) without updating `app.Shutterstate1` / `ShutterButton.Value`; galvo sliders/◀▶, Reset galvo, path table edit, wavelength change and Light Path resend `app.Shutterstate1` (found 2026-11-06). The Paint part was fixed 2026-11-06. Imaging is left unchanged on purpose (Fengyi, 2026-11-06) | After an imaging run the shutter is closed while the Shutter button may still show open; the next galvo move / wavelength change / Enable Camera opens it again (which is what Fengyi wants: the shutter is normally open) |
| 14 | Low / ? | `UpButtonPushed` (Paint up) | only Up sets the camera exposure to 40 ms before the new image; Down/Left/Right keep the current exposure (found 2026-11-21) | After a Paint move up the exposure is 40 ms, not the value in the window; the Paint tiles may differ in brightness (may be intentional; ask before changing) |
| 15 | Low | `startimagealltilesButtonPushed` (autofocus count) | `focus_count = round(AF step / z step)`; if the AF step is less than half the z step it is 0 and `mod(i, 0) == 0` is never true (found 2026-12-02) | No autofocus at all, without a message. Layout v3 shows a red hint under "AF every" in that case; the imaging code is unchanged |

### 6.2 Fixed or disabled

| Where | Problem | Status |
|---|---|---|
| `startimagealltilesButtonPushed`, outer `catch` (640 nm Analog mode; was open bug 16) | an error during the Analog 640 block jumped to `catch`, which only turned the lasers off: the 640 nm laser stayed in external analog modulation and the camera on `TRIGGER SOURCE = EXTERNAL` (found 2026-12-06) | Fixed 2026-12-08 (approved by Fengyi): the `catch` also runs `imagingSafeState` (640 nm laser back to internal CW and left off, AFG2 outputs off, camera internal trigger); the retry after a lost connection does the same (also on branch `matlab-r2019a`; not tested on the microscope) |
| `startimagealltilesButtonPushed` (lost connection; 2026-12-08, sample FW_74T7, `ZStage:Z:32` serial error on tile 28 of 32) | one `try` around the whole run: any device error (even a momentary serial glitch) stopped all remaining tiles; the rest had to be imaged with a hand-made script | Fixed 2026-12-08: retry per tile (lasers off, device test after 5 s then every minute for 10 min, the interrupted color again, done colors skipped; `waitForReconnect.m`) and the **Resume imaging** button (`resumeImaging.m`, `imaging_progress.csv`) (not tested on the microscope) |
| `startimagealltilesButtonPushed`, snap `catch` of all four colors (found 2026-12-08) | a failed `snapImage` / `imwrite` only printed "Error capturing ... image" and counted the layer; the zero-fill then wrote a blank image in its place, so the data were lost without notice | Fixed 2026-12-08: the error is passed on (lasers off, wait for the connection, the color is imaged again) (not tested on the microscope) |
| `startimagealltilesButtonPushed`, 640 nm Analog read-out (found 2026-12-08) | `if getRemainingImageCount() > 0` skipped a power x exposure image that had not arrived, without a message; the zero-fill wrote a blank instead | Fixed 2026-12-08 (approved by Fengyi): waits up to 2 s for the image, then raises an error (lasers off, the 640 nm color is imaged again) (not tested on the microscope) |
| `startimagealltilesButtonPushed`, outer `catch` (was open bug 6) | `exist('app.waitbar','var')` and `exist('app.wait_status','var')` are always false, so after an imaging error the progress window stayed open with only Cancel (which does nothing then), and it was not clear that imaging had stopped (2026-12-08, sample FW_74T7, ZStage serial error on tile 28) | Fixed 2026-12-08: the `catch` deletes `app.waitbar` as at the normal end and shows `uialert` "Imaging stopped with an error on tile N of M. The lasers are off." with the error message (also on branch `matlab-r2019a`; not tested on the microscope) |
| `logTileTime` / `startimagealltilesButtonPushed` (found 2026-12-08) | after an error or Cancel the `[tile]` log line showed the *planned* layer count ("456 layers imaged") although only a few layers were taken | Fixed 2026-12-08: `tile_log.img0` = image counter at the tile start; on error / Cancel the line reads "stopped after N of M layers x colors (planned ...)" with N from `images_done_counter` (also on branch `matlab-r2019a`; not tested on the microscope) |
| `startimagealltilesButtonPushed` (save folder; found 2026-12-06 as open bug 17) | the run did not check whether the folder already held images of an earlier run; the zero-fill writes a blank only `if ~exist(file)`, and the folder only changes with Image saving directory or Reset Imaging. Next sample in the same folder: same-name images overwritten, the others stay, old images stay where blanks belong, so two samples were mixed | Fixed 2026-12-06 (also on branch `matlab-r2019a`): before imaging, `selfmade/existingImagingData.m` looks at the top level of the folder (`488nm`/`561nm`/`640nm`/`730nm`, `power*_exp*`, `imaging_params_*.xlsx`); if any is there, a "Folder not empty" question lists them, **Cancel** (default) stops, **Continue anyway** images into it as before (not tested on the microscope) |
| `MinZEditField` (Min Z) | the Design View limits `[-9000 0]` rejected Min Z values outside that range, but the absolute stage coordinates are not reliable | Removed 2026-12-04: `applyLayout` sets `Limits = [-Inf Inf]` (also on branch `matlab-r2019a`); Min Z still stops J / Close to camera and the tile-depth moves |
| `selfmade/applyLayout.m`, `loadPrefs` | `any(strcmp(themeList(), ...))` on the 2-column theme list gave a 1 x 2 vector; `&&` raised an error inside `try`, so the saved theme, collapsed modules and column width were never restored at start-up | Fixed 2026-12-04 (column 1 only), also on branch `matlab-r2019a` |
| `ImagesavingdirectoryButtonPushed` (was open bug 5) | cancelling `uigetdir` wrote `0` to `app.dirname` and `pathEditField` | Fixed 2026-11-04: cancel keeps the old folder (not tested on the microscope) |
| `RunAutoFocusButtonPushed` (was open bug 11) | wavelength "None" gave a dimension error in `dynamic_focus` | Gone 2026-11-04: the Run AutoFocus button and callback were removed (imaging always passes a real colour) |
| `StopAnalogButtonPushed`, `SvAFG2ButtonPushed` | `ChangePowerObis` arguments in the wrong order; 640 nm went to 1 mW | Fixed 2026-11-04 (not tested on the microscope) |
| `ResetImagingButtonPushed` | kept the old `app.dirname`, so the next run saved into the old folder | Fixed 2026-11-04 (not tested on the microscope) |
| camera frame-wait loops (`requestoneimagefromcamera`, Paint, Up/Down/Left/Right, Center) | no timeout; app hung if the camera sent no frame | Fixed 2026-11-04: `checkCameraTimeout` (not tested on the microscope) |
| `dynamic_focus`, Tenengrad branch (was open bug 4) | the final `1PA` move and the two revert moves had no wait, so the first images could be taken while the lens was moving | Fixed 2026-11-05: `readLensPos` after each of the three moves (not tested on the microscope) |
| `dynamic_focus` (Entropy) | extra `1TP?` left a stale reply in the serial buffer; lens position reads lagged | Fixed 2026-11-03 (query removed; `readLensPos.m` added) |
| `dynamic_focus` (Entropy, the default AF method) | called `wentropy` (Wavelet Toolbox), which the new microscope PC does not have: an imaging run stopped with an error at the first autofocus (found 2026-12-03) | Fixed 2026-12-03: `selfmade/shannonEntropy.m` (the legacy `wentropy(x,'shannon')` formula, no toolbox) (not tested on the microscope) |
| `startupFcn` | accepted a `controlParameters` made by another init script (e.g. the old code's `LightSheet_10x_11242026_RunAll3_M26b.m`, plain serialport objects); the app then failed later with unclear errors | Fixed 2026-12-03: stops at start-up with `LightSheet:wrongInit` ("run init_hardware.m of this repo"); `releaseHardware` also closes that script's ports (not tested on the microscope) |
| `startimagealltilesButtonPushed` (tile check) | a tile without start / end saved only printed "the tile N is not saved." in the command window (no message on the screen), after the AFG commands were already sent; with no tile pattern there was no check (found 2026-12-03) | Fixed 2026-12-03: `applyLayout` wraps the Start button (`startChecked`): an "Unfinished tiles" message lists the tiles and nothing else runs (not tested on the microscope) |
| `selfmade/getpos.m` | scientific-notation replies parsed wrongly | Fixed 2026-11-03 |
| lens ◀ ▶ buttons (`left/rightButtonExt/Obj`) | a click during a move ran inside the running callback (during the `pause` in `readLensPos`), so moves overlapped; reported 2026-11-20 as "the left/right direction sometimes reverses" (the code direction never changed: left = +, right = -; the old code on D: also showed stale positions, one or more steps behind) | Fixed 2026-11-20: both buttons of the lens are disabled until the move has finished; clicks queued meanwhile are dropped (not tested on the microscope). Not covered: wavelength change / autofocus moving the same lens at the same time |
| `EnableCamButtonPushed`, Live View keys | `app.f.KeyPressFcn = stageKeyPress` was set, then `magnify()` replaced it with its own `KeyPressFcn` (zoom keys); arrow and shortcut keys did nothing in the Live View (reported on the microscope 2026-11-21) | Fixed 2026-11-21: the Live View uses `WindowKeyPressFcn` (magnify does not touch it; its +/− keys still work) (not tested on the microscope) |
| init functions (`InitObis`, `InitFW`, `InitTheMotor`, `EstablishComAfg`/`2`), `init_hardware` DAQ | `serial()` errors from MATLAB R2026b on ("serial has been removed"), `visa()` is removed, `daq.createSession` warns (R2026a+): nothing could be opened on the updated microscope PC | Fixed 2026-12-01: `LegacySerial` / `LegacyVisa` / `LegacyDaq` (serialport / visadev / daq) keep the old calls; app code unchanged (not tested on the microscope) |
| `SavepaintButtonPushed` (found 2026-11-23 as open bug 15) | only checked `app.dirname == ""`, not the start-up placeholder `'D:\Data'`; with no folder chosen Save paint wrote to `D:\Data` (does not exist on the new PC, so `imwrite` errored; on the old PC the image went silently there) | Fixed 2026-11-23: also stops (same message) for `'D:\Data'` and for a folder that does not exist (not tested on the microscope) |
| `createscanpatterncenterButtonPushed` | kept tile data from the previous pattern | Fixed 2026-11-03 |
| `SnapHistogramButtonPushed` | used the missing `app.TargetIntensityEditField` | Disabled 2026-11-03 (code commented out); removed 2026-11-21 (no control used it) |
| `UIFigureKeyPress` → `movenexttile` / `moveprevioustile` / `movenextcheck` / `moveprevcheck` | used the missing `app.movecheckpoints1x6Spinner` | Disabled 2026-11-03 (key handler commented out; the four helpers were dead code, removed 2026-11-21). Since 2026-11-09 the handler only runs the arrow-key stage moves (`stageKeyPress`); the old keys stay off. The shortcut list in section 2 still showed the old keys until 2026-11-09 |
| `UITable_pathCellEdit` | used the missing `app.galvo_ZSlider` | Disabled 2026-11-03 (Galvo_Z column locked, branch commented out); rewritten 2026-11-05 for the merged table (no Galvo_Z column) |

Note: `save_checkpointButtonPushed` (used `app.galvo_ZSlider`, no button called it) was
removed 2026-11-21.

## 7. Refactoring ideas for future updates

- The four color blocks in `startimagealltilesButtonPushed` (about 900 lines) are almost
  identical. They could become one `acquireChannel(app, idx, tile_index, positions)` function.
- Done 2026-11-21 (steps 1-2 of the plan): `selfmade/colorIndex.m` ('488nm'..'730nm' -> 1..4,
  0 = None) and the app method `setLasers(app, idx)` (laser idx on, the others off; 0 = all off)
  replace the copies in startup, wavelength, shutter, Enable Camera, save offset and the two
  all-off blocks at the end of imaging. Not used inside the color blocks of imaging yet.
- Plan, next steps: (3) one function for the 488/561/730 imaging blocks (they differ only in
  color index, filter position, power cap and name; 640 nm block left as it is, ask Fengyi
  first); check with a recorder test (mock hardware logs every command, old and new code must
  give the same log) and then one short run on the microscope. (4) Paint Up/Down/Left/Right in
  one function (bug 14 first). (5) New helpers as `.m` files in `selfmade/`.
- Hard-coded constants (0.65 µm/px, 2048 px, 15 % overlap, 6 s filter-wheel wait, the 640 nm
  analog calibration `calib_V/calib_P`, power caps 20/30/50 mW) could live in one config struct
  or in `states_record.xlsx`.
- Add a "save calibration" button that writes `UITable_offset`/`UITable_afg` back to `states_record.xlsx`.
- Replace `evalin('base', …)` with a hardware-init function that returns `controlParameters`.
- Done 2026-12-01: `serial()` / `visa()` / `daq.createSession` replaced by `serialport` / `visadev` / `daq("mcc")`
  through the wrapper classes in `selfmade/` (`Legacy*.m`). Later the app could call the new functions
  (`writeline`, `write`, ...) directly and the wrappers be removed.
