# Progress log

Changes to the light-sheet control code, newest first. Each entry says what changed,
why, and where the backup is. Backups are in `_archive/`, which git does not track,
so they exist only on the disk where the edit was made.

---

## 2026-12-09: Parameter file: all parameters in one sheet `Summary`; empty Sheet1-3 removed

Request (Fengyi): the parameter file of FF_74T10 seemed to have no z step and no AF distance.
They were there (sheet `8_Settings`: Z Stack Step 8 um, AutoFocus Step 2000 um), but last of 16
sheets, behind `Tiles` / `Grid` / `FocusSegments` (the sheets are added in code order) and after
three empty `Sheet1-3`. Fengyi: move it, delete the empty sheets, and put all parameters in one sheet.

- New `selfmade/paramSummary.m`: reads every sheet of an `imaging_params_*.xlsx` back and writes them
  one below the other (title line `>> <what>  [sheet <name>]` each) into sheet `Summary`; order:
  Settings, power/exposure, offset, HDPR, AFG, Grid, Tiles, slices / start / end / skipped grids,
  10_Focus, FocusSegments, 9_TotalTime, then any other sheet. Run again, it rebuilds `Summary`.
  Works on old parameter files too (`paramSummary(file)` with `selfmade` on the path).
  The other sheets stay: Resume imaging and load tiles read them by name.
- New `selfmade/tidyParamWorkbook.m`: deletes / reorders sheets by editing the xlsx XML directly
  (no Excel): empty `SheetN` always removed; sheet order now Summary, 1_Offset, 2_HDPR, 3_AFG,
  4_ImageParams, 8_Settings, then the rest; Summary is the sheet shown on opening.
- `startimagealltilesButtonPushed` (2 inserts, each found once in `document.xml` and `appModel.mat`):
  `paramSummary(param_filename)` after "Parameters saved to", and again after `9_TotalTime` is
  written; each in its own try/catch (only a message on failure, imaging goes on). Resume writes
  no parameter file, so nothing changes there.
- `README.md` file list and `docs/V5_app_guide.md` (start imaging, parameter file) updated. Not a bug,
  so section 6 unchanged.
- Backups: `_archive/MMcodeOrcaV2/LightSheetControl_before_paramsummary.mlapp`,
  `_archive/docs/PROGRESS_LOG_before_paramsummary.md`, `_archive/docs/V5_app_guide_before_paramsummary.md`,
  `_archive/README_before_paramsummary.md`.
- Checks: `appModel.mat` saved with R2026b; all 59 callbacks + editable section verbatim in
  `document.xml`; zip entry order kept. checkcode `.mlapp` 329 warnings, same as before (only 3
  "not aligned" line numbers shifted by +12); both helpers 0 warnings (R2026b and R2019a).
  Copies of the FF_74T10 parameter file: R2026b and R2019a (R2019a writes through Excel) give
  Summary first, Sheet1-3 gone, `readTileList` and `8_Settings` read back fine, rerun after adding
  `9_TotalTime` works; Excel opens the files (Summary active). Found while testing and fixed: in R2019a
  `ismissing` is true for text with a space, and Excel reads text starting with `=` as a formula.
  Synced to branch `matlab-r2019a` (worktree: `.mlapp`, both helpers; checkcode `.mlapp` 305, was 306
  only because of the backup's file name). Not tested on the microscope.

---

## 2026-12-08: Save + next keeps the depth step

Request (Fengyi): after Save + next (button or `N` key) the Z (depth) step must not be reset; keep
the value. Same change as on `main`, synced to this branch at Fengyi's request.

- `selfmade/shortcutKeys.m`: `newTileStep = ''` (was `'1mm'`); file now identical to `main`.
  `saveAndNextTile` in the `.mlapp` already skips the step change when `newTileStep` is empty, so
  the `.mlapp` is unchanged.
- `docs/V5_app_guide.md` key table (`N` row) updated. Not a bug, so section 6 unchanged.
- Backups (this worktree): `_archive/MMcodeOrcaV2/selfmade/shortcutKeys_before_keepstep.m`,
  `_archive/docs/V5_app_guide_before_keepstep.md`, `_archive/docs/PROGRESS_LOG_before_keepstep.md`.
- Checks (R2019a): checkcode 0 warnings; `shortcutKeys('')` returns an empty `newTileStep`.
- User guide (Claude doc, `docs/user_guide/` on `main`) still says "Z step set to 1 mm" for
  Save + next (row 23): not updated yet (Fengyi: leave the guide for now). Not tested on the microscope.

---

## 2026-12-08: Imaging survives a lost connection (retry per color); Resume imaging button

Request (Fengyi, after FW_74T7 stopped on tile 28/32 with `Error in device "ZStage:Z:32": Serial
command failed`): a connection is usually lost only for a moment, so an error must not stop the run
at once: lasers off, try to reconnect for 10 min (every minute), then image the interrupted tile
again, skipping the colors already done on it. A failed snap also triggers this. Plus a Resume
imaging button (left of Start, protected against a wrong click, error if the folder has no
parameter file) that images only what is not done yet, into the same folder; progress in a new
`imaging_progress.csv`. Fengyi approved the changes inside the 640 nm Analog block (rule 7): skip
640 when done, a failed snap is an error, a missing Analog image is an error, and the error
handler resets the 640 nm laser / camera (bug 16).

- `startimagealltilesButtonPushed` (only this callback and the property block changed; 30
  replacements by script, each found once in `document.xml` and `appModel.mat`):
  - the body of each tile is in `while true / try ... catch tile_err` (body not re-indented).
    `colorDone(1..4)` per tile: the four `if app.W...CheckBox.Value == 1` lines get
    `&& ~colorDone(k)`; a color is done after all its layers are taken and zero-filled (not after
    Cancel). On an error: csv `lost` line, `waitForReconnect`, then the tile again (done colors
    skipped, the running color from its first layer, same file names overwritten);
    `images_done_counter` goes back to the value after the last done color. Stops (rethrow -> the
    old error handling) on Cancel, after 10 min without connection, or at the 6th loss on one tile.
  - snap `catch` of 488/561/640/730: `rethrow` after its message (was: message, layer counted,
    blank image written later by the zero-fill).
  - 640 nm Analog read-out: waits up to 2 s for each power x exposure image, else
    `error('LightSheet:analogImageMissing', ...)` (was: skipped silently). Waveform, power mapping,
    AFG and laser set-up of the Analog code unchanged.
  - outer `catch`: also `imagingSafeState` (640 nm laser back to CW and off, AFG2 off, camera
    internal trigger: open bug 16), csv `stopped`; the error alert says Resume imaging images the rest.
  - resume: new public property `app.resumeState` (set by `resumeImaging`), read and cleared at the
    start. With it: no "Folder not empty" question, no new xlsx, done tiles passed over (`[tile] tile
    k/N: done before the resume, not imaged`, no blank images rewritten), done colors skipped,
    progress total = what is left.
  - `imaging_progress.csv`: `start` (with the xlsx name) / `resume`, `done` per color and per tile
    (`all`), `skipped`, `lost`, `stopped`, `cancelled`, `finished`.
- New `selfmade/` files: `waitForReconnect.m` (safe state; device test after 5 s, then every 60 s
  until 10 min after the error; progress window text; `[retry]` log lines; Cancel works),
  `imagingSafeState.m` (shutter closed via DAQ first, all lasers off, 640 Analog: AFG2 off and laser
  CW but off, camera stopped; every step its own try), `probeHardware.m` (stages, camera,
  `SOUR:AM:STAT OFF` answered by each laser, `1TP?` of both lens motors, DAQ; the filter wheel and
  the AFGs do not answer and are not tested), `imagingProgress.m`, `readImagingProgress.m` (csv; no
  csv: the `[tile]` lines of the log after the last "start image all tiles" of this folder, tile
  level only), `resumeImaging.m`.
- `applyLayout.m`: Resume imaging button between Reset and Start (run bar 4 columns, Start
  unchanged), normal (not accent) colour, icon `resume`. On the branch the icon mask is in
  `iconMasks.m` (drawn in MATLAB from the SVG path; the same method reproduces the browser mask of
  `play` within 1.4 %). The button only checks and asks: errors (nothing started) for no save
  folder, no `imaging_params_*.xlsx`, no progress (csv or log), tile counts that do not match,
  nothing left; else `uiconfirm` (Cancel is default and Esc) with run, tiles done / to image, colors
  done on the interrupted tile, and the window parameters that differ from the xlsx. "Resume
  imaging" loads tile list, colors, z step, powers, exposures, autofocus, 640 mode, offset / HDPR /
  AFG tables from the xlsx (AFG offsets are not in the xlsx: current values) and starts imaging.
- README (selfmade list), V5 guide sections 3 (lost connection, Resume, output files) and 6 (three
  new fixed rows; bug 16 moved to fixed).
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_reconnect.mlapp`,
  `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_reconnect.m`, `_archive/README_before_reconnect.md`,
  `_archive/docs/PROGRESS_LOG_before_reconnect.md`, `_archive/docs/V5_app_guide_before_reconnect.md`
  (both repos); branch also `_archive/MMcodeOrcaV2/selfmade/iconMasks_before_reconnect.m`.
- Checks: checkcode app 310 -> 329 (R2026b) / 292 -> 305 (R2019a): new lines only: "'tile_index'
  is also the name of a property" (as the old lines), "value might be unused" for `tile_img_ok` /
  `colorDone(4)` (checkcode does not see the use in the `catch`), "changes size" (`where_lost`);
  in R2026b also 3 "might not be aligned" on old unchanged `try ... catch; end` lines of
  `SvAFG2ButtonPushed`, only when the `.mlapp` is checked (not the same code as `.m`). New files and
  `applyLayout.m` / `iconMasks.m`: 0 (both releases). 61 of 61 code blocks verbatim in
  `document.xml`; zip entry order kept; the `.mlapp` is byte-identical on both branches.
- Offline tests (openAppOffline + a test-only fake Micro-Manager core that loses the ZStage;
  3 x 1 tiles, tile 3 skipped, 4 colors, z grid 4 layers):
  - stage lost 3 s during 561 nm of tile 1 (R2026b and R2019a): lasers off, test 1 after 5 s OK,
    561 imaged again (488 not), run finished; every folder 4 files (3 images + 1 blank), tile 3
    all blank; csv as expected.
  - 640 nm Analog only, an image missing on tile 1 (R2026b): error after 2 s, retry, 640 imaged
    again, run finished; both power folders complete.
  - stage lost for good during 640 nm of tile 2 (R2026b): 11 tests over 10 min, then stopped (csv
    `stopped`); Resume imaging (dialog answered by a test stand-in, `uiconfirm` cannot block in
    `matlab -batch`) on a fresh window: parameters loaded from the xlsx, tile 1 and 488/561 of
    tile 2 untouched (file times), 640/730 of tile 2 imaged, blanks of tile 3 written, no new xlsx.
  - stage lost again on every retry (R2026b and R2019a): stopped at the 6th loss on tile 1 through
    the outer `catch` (with `imagingSafeState`); Resume (R2019a) kept 488 of tile 1 and imaged the rest.
  - Resume messages: no xlsx, xlsx but no progress, no save folder, all done: message only.
  - `readImagingProgress` on `X:\Fengyi\EGFR\GSX\FW_74T7` (no csv, log): tiles 1-27 done (the
    resume run of this morning was still imaging 28-32), parameter file of that run found.
- Same change on branch `matlab-r2019a` (same `.mlapp`, same new files; `applyLayout.m` and
  `iconMasks.m` edited on the branch).
- **Not tested on the microscope.** On the microscope: watch the first `[retry]` lines in the log;
  if the device test fails although the devices work (e.g. a laser that does not answer
  `SOUR:AM:STAT OFF`), the run stops after 10 min as before. Note: the `[tile]` line of a tile
  that was partly done before a resume still says "x 4 colors" (only the line, not the images).

---

## 2026-12-08: After an imaging error the progress window closes; tile log counts the layers really taken

Request (Fengyi): fix the two bugs found when sample FW_74T7 (`X:\Fengyi\EGFR\GSX\FW_74T7`,
branch `matlab-r2019a`) stopped on tile 28/32 with `Error in device "ZStage:Z:32": Serial
command failed` (in `getXYZposition`). The run had stopped correctly (camera stopped, lasers off),
but the progress window stayed open with only Cancel, and the log said "456 layers imaged".

- `startimagealltilesButtonPushed`, outer `catch` (open bug 6): `exist('app.waitbar','var')` is
  always false, so the window was never closed. Now `app.waitbar` is deleted as at the normal end
  (`app.waitbar = []`) and `uialert` on the main window says "Imaging stopped with an error on
  tile N of M. The lasers are off." with the error message (max 400 characters), inside `try`.
- `[tile]` log line on error / Cancel: `tile_log` gets `img0` (= `images_done_counter` at the tile
  start) and `done`; the error and Cancel paths set `done = images_done_counter - img0`, and
  `logTileTime` then writes "tile 28/32: stopped after 26 of 1824 layers x colors (planned 456
  layers x 4 colors (488/561/640/730)), ...". A tile that ends normally logs as before. The counter
  counts one per layer and color (as the progress bar); the 640 nm Analog code is not changed.
- Resuming FW_74T7 (no code change): `X:\Fengyi\resume_from_tile.m` marks tiles 1..27 as skip in
  the running app (start/end kept, the global z grid kept by extending tile 28 by 113 layers) and
  `X:\Fengyi\restore_tiles.m` restores the list. The run went back into the same folder: all 27
  tile folders x 4 colors were checked to hold the 744 grid names, so no blank image is written.
- `appModel.mat` / `document.xml` same text by script (5 replacements, each found once), 60 of 60
  blocks verbatim, `document.xml` identical on both branches, zip entry order kept.
- Same change on both branches (main and `matlab-r2019a`). The two files were byte-identical
  before and are again: the branch gets the file made on main (R2026b). Re-saving
  `appModel.mat` with R2019a in `-batch` warned "Its class cannot be found" and shrank it from
  204 KB to 123 KB (App Designer objects dropped), so that version was not kept.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_errorwindow.mlapp`,
  `_archive/docs/PROGRESS_LOG_before_errorwindow.md`, `_archive/docs/V5_app_guide_before_errorwindow.md`
  (both repos).
- Checks: checkcode 310 -> 310 (R2026b, main), 292 -> 292 (R2019a, branch). The new log line and
  alert text were formatted offline in R2019a.
- V5 guide section 6: bug 6 moved to "Fixed"; the log count bug added there as fixed.
- CLAUDE.md rule 2: save `appModel.mat` only with R2026b (backup `_archive/CLAUDE_before_r2019asave.md`).
- **Not tested on the microscope.**

---

## 2026-12-06: Save offset button in the colour of Start imaging all tiles

Request (Fengyi): give the Save offset button the same colour as Start imaging all tiles.

- `MMcodeOrcaV2/selfmade/applyLayout.m`: `saveoffsetfordifferentcolorButton` is added to
  `S.accentButtons` (accent background, accent text colour, in every theme, like Start imaging /
  Live View / Save + next) and its icon is drawn in the accent text colour (`ico(..., 16, true)`).
  Font weight unchanged.
- Same change on both branches (main and `matlab-r2019a`).
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_saveoffsetcolour.m`,
  `_archive/docs/PROGRESS_LOG_before_saveoffsetcolour.md` (both repos).
- Checks: checkcode `applyLayout.m` 0 (R2026b on main, R2019a on the branch). Offline app in both
  releases: Save offset and Start imaging have the same background / text colour (light-blue
  theme: [0.129 0.376 0.878] / white), icon white.
- **Not tested on the microscope** (UI only).

---

## 2026-12-06: Live View grid: centre cross clearer, other lines fainter

Request (Fengyi): in the grid of the Grid check box, stress the centre lines a little (a bit
thicker), and make the other lines fainter.

- `MMcodeOrcaV2/selfmade/applyLayout.m`, `liveGrid`: the 20 x 20 grid is now two line objects
  (new local function `gridLine`, both tagged `liveGrid20`): the centre cross (line 10 of 19 in
  each direction) width 1.2, colour [0.80 0.82 0.85] alpha 0.55; the other 36 lines width 0.5,
  alpha 0.18 (before: all 38 lines width 0.5, alpha 0.30).
- Same change on both branches (main and `matlab-r2019a`, the function is the same on both).
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_gridcentre.m`,
  `_archive/docs/PROGRESS_LOG_before_gridcentre.md` (both repos).
- Checks: checkcode `applyLayout.m` 0 (R2026b on main, R2019a on the branch). `liveGrid` run on a
  test image in both releases: 2 centre lines width 1.2 + 36 lines width 0.5; picture checked.
- **Not tested on the microscope** (UI only).

---

## 2026-12-06: laser power cap = the laser's own max power (was fixed 30 / 20 mW)

Request (Fengyi): 30 mW is too conservative, 730 nm needs more; use the laser's max power, also
for 640 nm (approves changing the 640 nm block). Made on main (two entries there), copied here.

- New `OBISgeneral/MaxPowerObis.m`: sends `SOUR:POW:LIM:HIGH?` (W), reads the value and the
  `OK`, returns mW; on no number (`ERR-...`, timeout) it warns and returns the fallback.
- `init_hardware.m`: after the four laser structs, `allLasers(k).maxPower = MaxPowerObis(port, 30)`
  for every OBIS laser and prints `<nm> nm laser: max power <x> mW`. The fixed `maxPower = 30`
  lines stay as fallback. (Same block as on main.)
- `LightSheetControl.mlapp` (copied from main, the same file on both): `LaserPowerValueChanged`
  no longer cuts at 30 (only < 0 -> 0); `ChangePowerObis` clamps each laser to its `maxPower`.
  `startimagealltilesButtonPushed`: all four colors clamp to `app.allLasers(k).maxPower` (was
  20 / 20 / 20 / 30 mW for 488 / 561 / 640 / 730) and their `ChangePowerObis(..., reference_power, 50)`
  use `maxPower` instead of 50 (640: also the temporary CW mode for autofocus inside Analog).
  Nothing else in the Analog code changed: the Analog power matrix still maps mW to volts with
  `calib_P/calib_V` (max 5 V); the `0, 50` (power off) calls are unchanged. Contains the bug 17
  edit below.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_maxpower.mlapp`,
  `_archive/MMcodeOrcaV2/init_hardware_before_maxpower.m`,
  `_archive/docs/PROGRESS_LOG_before_maxpower.md`, `_archive/docs/V5_app_guide_before_maxpower.md`.
- Checks (R2019a): checkcode app 292 -> 292, `init_hardware.m` 2 -> 2, `MaxPowerObis.m` 0.
- **Not tested on the microscope.** At start-up, check the printed max power of each laser.

---

## 2026-12-06: "Folder not empty" warning before imaging (bug 17); bug 16 found

Request (Fengyi): can the next sample be imaged right after a run (the very first version got
stuck)? Then: fix bug 17 first, warn when the save folder is not empty (bug 16 not now).

- Code reading (main and this branch, same `.mlapp`): a second run is fine (Live View closed and
  camera stopped at the start, INTERNAL trigger per tile, lasers / camera / AFG off and stage
  back at the normal end and at Cancel, window unfrozen after an error, a new scan pattern
  clears all tile data). Found: bug 16 (error during 640 nm Analog: laser and camera trigger not
  restored; work-around Stop Analog; added to `V5_app_guide.md` 6.1) and bug 17 (same save
  folder: two samples mixed).
- Bug 17 fixed: new `selfmade/existingImagingData.m` (folders `488nm`..`730nm`, `power*_exp*`,
  files `imaging_params_*.xlsx`, top level only); `startimagealltilesButtonPushed`, after the
  "choose at least one color" check: `questdlg` "Folder not empty" lists them, **Cancel**
  (default) stops, **Continue anyway** images as before. 640 nm Analog code not touched.
- Same change on main (`D:\LightSheet\light_sheet_fengyi`): the `.mlapp` is the same file on both
  (it also holds the maxPower edit of another session made on main the same day, see the main log).
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_folderwarn.mlapp`,
  `_archive/docs/{V5_app_guide,PROGRESS_LOG}_before_folderwarn.md`.
- Checks: checkcode app 292 -> 292 (R2019a), `existingImagingData.m` 0. Helper test in R2019a:
  empty / unrelated / missing folder -> nothing; `488nm`, `power5_exp20`, `imaging_params_...xlsx`
  -> all listed. Not run: the app itself (needs the hardware).
- **Not tested on the microscope.**

---

## 2026-12-04: log line per tile (layers imaged, start / end time)

Request (Fengyi): the log should give, for every tile, the number of layers really imaged (not
the zero-filled layers) and the start and end time (to see where the imaging time goes).

- `LightSheetControl.mlapp`, `startimagealltilesButtonPushed`: a struct `tile_log` (tile, start
  time, layers, zero-filled layers, skipped) is set at the top of every tile; `layers` =
  `numel(positions)` (this tile's start..end on the z grid, per color), `pad` =
  `numel(global_positions) - layers`. The line of a tile is written when the next tile starts,
  after the loop (`[cancelled]` if Cancel was pressed) and in `catch` (`[error: ...]`).
  New private method `logTileTime` (after `showKeyStatus`) writes it and flushes the log, e.g.
  `[tile] tile 3/12: 85 layers imaged x 2 colors (488/640), 20 zero-filled not counted, 14:18:31 - 14:22:00 (3 min 29 s)`;
  a skipped tile: `[tile] tile 4/12: skipped (blank images only), ...`. Errors inside it are
  swallowed (a log line never stops the imaging). Nothing else in the run changed; the colour
  blocks and the 640 nm Analog code are not touched.
- `appModel.mat` and `document.xml` edited with the same text; 59 callbacks + editable section
  verbatim in `document.xml`; `appModel.mat` differs only in this callback (+18 lines) and the
  editable section (+27 lines); diff of `document.xml` = only these lines; zip entry order kept.
  (First attempt dropped the empty lines in `appModel.mat`, because `strsplit` collapses
  consecutive newlines by default: use `'CollapseDelimiters', false`. Caught by the verbatim
  check and redone from the backup.)
- Same change on branch `matlab-r2019a` (same `.mlapp` file on both).
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_tilelog.mlapp`,
  `_archive/docs/PROGRESS_LOG_before_tilelog.md` (both repos).
- Checks: checkcode 308 -> 310 (R2026b) and 290 -> 292 (R2019a); the +2 are "'tile_index' is also
  the name of a property" on the two new lines that use the loop variable (56 such messages
  before). `logTileTime` body run with a stand-in app (R2026b): normal, cancelled, skipped and
  error lines as above. Not run: a whole imaging run (needs the camera).
- **Not tested on the microscope.**

---

## 2026-12-04: start / end fields coloured (green = saved on this tile, grey = not)

Request (Fengyi): the key status line shows "start -" / "end -" until start / end are saved on
the current tile, but one has to look for it. Colour it: grey when not saved, green when saved
(or colour the start / end number boxes).

- The boxes were coloured (the status line is one label written by `showKeyStatus` in the
  `.mlapp`; colouring part of it needs an HTML label, which R2019a does not have).
- `MMcodeOrcaV2/selfmade/applyLayout.m`, `syncUi` (timer): `startofeachtileEditField` /
  `endofeachtileEditField` (3 Save) green bold text on a light green box (theme colour `ok`) when
  `startSavedTile` / `endSavedTile` = current tile, grey text (theme `mu`) on the normal box when
  not. Same test as the "-" in the status line; follows the theme; written only on change.
- `LightSheetControl.mlapp`: `startSavedTile` and `endSavedTile` moved from the private to the
  public properties block (applyLayout cannot read private properties); declarations unchanged,
  one comment line added. `appModel.mat` and `document.xml` edited with the same text, editable
  section + 59 callbacks verbatim in `document.xml`, diff = only these lines, zip entry order kept.
  640 nm Analog code not touched.
- Same change on branch `matlab-r2019a` (`D:\LightSheet\light_sheet_fengyi_r2019a`), same day
  (the `.mlapp` was identical on both before, and is identical after).
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_savecolor.m`,
  `_archive/MMcodeOrcaV2/LightSheetControl_before_savecolor.mlapp`,
  `_archive/docs/PROGRESS_LOG_before_savecolor.md` (in both repos).
- Checks: checkcode `applyLayout.m` 0 messages (R2026b and R2019a); `.mlapp` 308 (R2026b) and
  290 (R2019a), same as before. Offline app (`openAppOffline`, R2026b and R2019a): tile 2 nothing
  saved = both grey; start saved = start green, end grey; both saved = both green; tile 3 = both
  grey; back to tile 2 = both green. Screenshot (R2026b, light-blue): green boxes as expected.
- **Not tested on the microscope.**

---

## 2026-12-04: Import / Export offsets; Save offset left, Reset galvo right

Request (Fengyi): below the per-channel offset table, buttons to import and export the offsets
(to load them instead of adjusting every value by hand). Save offset aligned with the left edge
of the table, Reset galvo (rarely used) with the right edge.

- `MMcodeOrcaV2/selfmade/applyLayout.m` only (`.mlapp` not changed):
  - Beam alignment row 3: Save offset at the left, Reset galvo at the right (columns {170, '1x', 130}).
  - New row 5 below the table: **Import offsets**, **Export offsets** (`offsetsImport`,
    `offsetsExport`, start folder = image folder `app.dirname` if set, else the current folder).
    Export writes `app.state_offset` (Offset, Galvo_X, Galvo_Y, Detectionlens, Excitionlens) to
    .xlsx (sheet `1_Offset`, file replaced) or .csv; default name `offsets_yyyyMMdd_HHmm.xlsx`.
    Import reads sheet `1_Offset` (export file or an `imaging_params_*.xlsx` of an earlier run),
    else the first sheet / the csv; rows matched by the color name (`Offset`, e.g. 488nm), else
    in order; only the four value columns are taken (Galvo_Z ignored). A confirmation shows the
    new values of every color; then `state_offset`, the hidden `UITable_offset` and the table are
    updated. Nothing moves at once: the offsets are used the next time a color is selected or
    imaged (as after Save offset). Missing columns / colors or non-numbers: message, nothing changed.
  - Room for row 5: module rows {'1x', '1x', 28, 118, 26} (were {'1x', '1x', 32, 128}); card
    padding [8 3 8 4] (was [8 4 8 6]).
- Same change on main (`D:\LightSheet\light_sheet_fengyi`), same day.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_offsetio.m`,
  `_archive/docs/PROGRESS_LOG_before_offsetio.md`.
- Checks: checkcode 0 messages (R2019a). Offline app in R2019a, file dialogs and confirmation
  answered by test stand-ins: export xlsx equals `state_offset`; csv export; import of an
  imaging_params-like xlsx (rows in reverse order, extra Galvo_Z column, Galvo_X + 0.5) gives the
  right values per color; Cancel changes nothing; csv import restores the values; a file without
  the columns and one with a missing color give a message and change nothing. On main (R2026b)
  the screenshot shows the cards complete and the table without a scroll bar.
- **Not tested on the microscope.** R2019a layout not seen (R2019a cannot capture a uifigure):
  check there that the table shows its 4 rows without a scroll bar.

---

## 2026-12-04: step labels "X step" / "Y step" -> arrows

Request (Fengyi): "X step" should say up/down and "Y step" left/right (or U/D, L/R, or arrows).

- `MMcodeOrcaV2/selfmade/applyLayout.m`, 1 Move box: `Updown_stepDropDownLabel` = "↕ step"
  (`char(8597)`), `Leftright_stepDropDownLabel` = "↔ step" (`char(8596)`); the file stays ASCII.
  Label column unchanged (42 px).
- Same change on main (`D:\LightSheet\light_sheet_fengyi`), same day.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_steplabels.m`,
  `_archive/docs/PROGRESS_LOG_before_steplabels.md`.
- Checks: checkcode 0 messages (R2019a). Offline app in R2019a: the label texts are the two
  arrows (no screenshot: R2019a cannot capture a uifigure); on main (R2026b) the screenshot shows
  them aligned with "Z step".
- **Not tested on the microscope** (UI only).

---

## 2026-12-04: tooltips of the three Paint buttons back

Request (Fengyi): restore the hover tooltips of the three Paint buttons (after "no hover tooltips
at all" below).

- `MMcodeOrcaV2/selfmade/applyLayout.m`: the start-up pass that clears every tooltip now keeps
  those of `PaintButton`, `CenterButton` and `SavepaintButton` (read before, set again after).
  Texts as before: "Paint overview on / off (Paint on: the arrows move the Paint view, the depth
  buttons and J / K are off)", "Move the stage to the centre of the painted area", "Save the Paint image".
- Same change on main (`D:\LightSheet\light_sheet_fengyi`), same day.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_painttips.m`,
  `_archive/docs/PROGRESS_LOG_before_painttips.md`.
- Checks: checkcode 0 messages (R2019a). Offline app in R2019a: exactly 3 non-empty tooltips,
  the three above.
- **Not tested on the microscope** (UI only).

---

## 2026-12-04: Live View grid = faint 20 x 20 grid over the whole image

Request (Fengyi): the Grid check box should show a grid of small squares over the whole Live
View, 20 per row / column, lines with low saturation and transparency (the magenta lines got in
the way of the camera image).

- `MMcodeOrcaV2/selfmade/applyLayout.m` only (`.mlapp` not changed): the Grid check box's
  callback is wrapped by the new `liveGrid`. It first runs the original
  `ShowGridCheckBoxValueChanged` (sets `flag_show_grid`), then in the "Live View" figure hides the
  magenta centre cross and draws (on) / deletes (off) one line object, tag `liveGrid20`: 19 + 19
  lines at every 1/20 of the image width / height, colour [0.80 0.82 0.85] (light grey), alpha 0.30,
  0.5 pt, not clickable. EnableCam still unticks Grid when a new Live View opens, as before.
- Same change on main (`D:\LightSheet\light_sheet_fengyi`), same day.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_livegrid.m`,
  `_archive/docs/PROGRESS_LOG_before_livegrid.md`.
- Checks: checkcode 0 messages (R2019a). Offline app in R2019a + a stand-in "Light Sheet Live
  View" figure with a 2048 x 2048 image and the two magenta lines: Grid on -> 1 grid object with
  38 lines, magenta hidden; Grid off -> grid removed.
- **Not tested on the microscope** (with the real camera Live View).

---

## 2026-12-04: AFG button in its own orange; Min Z field wider

Request (Fengyi): AFG is a very important button, give it a special colour; the Min Z field
wider, so 6 digits fit.

- `MMcodeOrcaV2/selfmade/applyLayout.m`:
  - New `afgStyle`: the AFG scan button is orange in every theme (light themes: off = orange tint
    with text / icon #9A3412, on = solid #EA580C with white text; dark themes: off = orange tint
    with #FDBA74, on = solid #FB923C with dark text). `syncUi` calls it when the button state
    changes (and after a theme change); Shutter / Paint keep the accent tint as before. The icon
    goes through `applyIcons` (PNG on this branch).
  - Min Z: its grid spans columns 2-4 of the Move info grid, field 96 px (was about 56 px) + the
    Set button; `ValueDisplayFormat = '%.7g'` so -123456.7 is shown in full (the default `%11.4g`
    showed -1.235e+05).
- Same change on main (`D:\LightSheet\light_sheet_fengyi`), same day.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_afgcolour.m` (before both),
  `applyLayout_before_minzwide.m` (before the Min Z part), `_archive/docs/PROGRESS_LOG_before_afgcolour.md`.
- Checks: checkcode 0 messages (R2019a). Offline app in R2019a: AFG colours / icon colour as above
  in Light - blue, Dark - blue and Midnight - amber, off and on; Min Z field 96 px.
- **Not tested on the microscope** (UI only).

---

## 2026-12-04: no hover tooltips at all

Request (Fengyi): remove all hover tooltips (after the entry below, which removed only those of
the step / arrow buttons).

- `MMcodeOrcaV2/selfmade/applyLayout.m`: at the end of `applyLayout`,
  `set(findall(fig, '-property', 'Tooltip'), 'Tooltip', '')` clears every tooltip (those set in
  `applyLayout` and any from Design View); the tooltip of the 640 nm exposure field in Analog
  (set by `analogView` at run time) is now `''`. The tooltip texts in `ico` / `keyLabel` calls are
  left in the code but cleared at start-up.
- `MMcodeOrcaV2/selfmade/tileGrid.html`: the hover text of a tile ("Tile n start .. end ..",
  `b.title`) removed; the tile still shows its number, S / E values in the box.
- Same change on main (`D:\LightSheet\light_sheet_fengyi`), same day.
- Backup: `_archive/MMcodeOrcaV2/selfmade/{applyLayout_before_notips_all.m,tileGrid_before_notips_all.html}`,
  `_archive/docs/PROGRESS_LOG_before_notips_all.md`.
- Checks: checkcode 0 messages (R2019a). Offline app in R2019a: 235 objects with a Tooltip
  property, 0 non-empty at start, after 640 nm mode -> Analog and back, and after the UI timer ran.
- **Not tested on the microscope** (UI only).

---

## 2026-12-04: no hover tooltips on the step / arrow buttons

Request (Fengyi): remove the hover tooltips of all buttons that change a value by a step (arrow
pad, depth buttons, the left / right buttons of every parameter, ...): they get in the way.
Same change in the R2019 and R2026 versions, push both.

- `MMcodeOrcaV2/selfmade/applyLayout.m` only (tooltip text set to `''`, nothing else changed),
  16 buttons: arrow pad up / down / left / right (`Button`, `Button_4`, `Button_3`, `Button_2`),
  depth Close to / Away from camera (`Button_5`, `Button_6`), previous / next tile, laser power
  - / +, Fine focus detection lens ◀ / ▶, Beam alignment cards ◀ / ▶ (galvo X, galvo Y,
  excitation lens, detection lens). Other buttons keep their tooltips (icon-only ones such as
  Get position, Set Min Z, Set tile focus still show their name).
- Same change on main (`D:\LightSheet\light_sheet_fengyi`), same day.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_notips.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_notips.md`.
- Checks: checkcode 0 messages (R2019a and R2026b). Offline app (`openAppOffline`) in R2019a:
  all arrow / step buttons have an empty Tooltip; 24 other buttons still have theirs.
- **Not tested on the microscope** (UI only).

---

## 2026-12-04: no range for Min Z

Request (Fengyi): remove the allowed range of Min Z, since the absolute coordinates are not
accurate; then: make the same change in the R2019 and R2026 versions.

- `MMcodeOrcaV2/selfmade/applyLayout.m`: after `MinZEditField` is put in the Tile Z & focus grid,
  `app.MinZEditField.Limits = [-Inf Inf]` (before: `[-9000 0]` from Design View; that line in the
  `.mlapp` is not changed, the `.mlapp` is not edited). Min Z is still used as before: J / Close to
  camera (`Button_5Pushed`) and the depth move of the tile code stop at Min Z; "Set" (pin) puts
  the current depth there without clamping now.
- Same change on main (`D:\LightSheet\light_sheet_fengyi`), same day.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_minzlimits.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_minzlimits.md`.
- Checks: checkcode `applyLayout.m` 0 messages (R2019a and R2026b); in R2019a and R2026b a numeric
  edit field with limits [-9000 0] set to [-Inf Inf] accepts -12000 and 500.
- **Not tested on the microscope.**

---

## 2026-12-04: notes for running this version on another PC (old microscope PC); prefs fix also on main

Request (Fengyi): this version will be cloned to other computers too; where are the COM ports and
the Micro-Manager path, how to find the `.cfg` there; `config\configuration_03132026.cfg` is the one
needed there. Write it into the log. **No code changed** (only this entry and one row in
`V5_app_guide.md` 6.2: the `loadPrefs` fix is now also on main, 2026-12-04, not committed there yet).

- Get this version on another PC: `git clone -b matlab-r2019a https://github.com/fengyiyu1234/light_sheet_system.git`
  (or `git fetch origin` + `git checkout matlab-r2019a` / `git worktree add ../light_sheet_fengyi_r2019a matlab-r2019a`).
  Do not open a pull request into main.
- Settings in `MMcodeOrcaV2/init_hardware.m` (this branch, lines ~113-124; main ~92-103):
  `portObis488nm/561nm/640nm/730nm`, `portASI`, `portDet`, `portExt1`, `portFWDet`,
  `microManagerFolder`, `pathToCfgFile` (`cameraLabel` / `stageLabel` ~141-142, normally unchanged).
- `config/configuration_03132026.cfg` (old PC) vs `configuration_11172026.cfg` (new PC): identical
  except the ASI Tiger port, **COM13** vs COM7. To use it on the old PC, change in `init_hardware.m`:
  1. `pathToCfgFile = fullfile(repoDir, 'config', 'configuration_03132026.cfg');` (the repo copy)
  2. `portASI = 'COM13';`
  3. `microManagerFolder` = the Micro-Manager folder of that PC (old PC: Micro-Manager 1.4).
  4. COM ports from the Device Manager of that PC. Old PC values noted in the script: 730 nm COM17,
     excitation lens COM7, detection lens COM15, filter wheel COM11; 488/561/640 nm COM4/5/6.
  5. Micro-Manager 1.4: `initializeMicroManager` needs `<MM folder>\plugins\Micro-Manager\MMCoreJ.jar`;
     if it is not there, the old loading (`InitiateHardware` + `config/javaclasspath.txt` in `prefdir`)
     is needed: not done yet, ask first.
  Then run `init_hardware`: the port table must show 8 x Match.
- Finding the files on another PC: `which init_hardware -all` (MATLAB); Micro-Manager:
  `Get-ChildItem "C:\Program Files" -Directory -Filter "Micro-Manager*"` (PowerShell); the `.cfg` in
  use is shown in the Micro-Manager start-up dialog, or search `*.cfg` files containing `HamamatsuHam`.
- Not done yet: none of the above is applied to `init_hardware.m` (it still has the new-PC values).
  Not tested on the old PC or the microscope.

---

## 2026-12-04: fix: saved theme / collapsed modules / width not restored (branch matlab-r2019a)

Found while taking screenshots of the R2019a UI (Fengyi: "截图让我看一下ui"; theme colours do not
matter for the 2019 version).

- `selfmade/applyLayout.m`, `loadPrefs`: `any(strcmp(themeList(), pref))` on the 17 x 2 theme list
  gave a 1 x 2 vector, so `&&` raised an error inside the `try`: the saved theme, the collapsed
  modules and the width of column 1 were never restored (always Light - blue, defaults). Now only
  column 1 (the keys) is compared. **The same code is on main (R2026b): still open there.**
- Backup: `D:\LightSheet\light_sheet_fengyi\_archive\MMcodeOrcaV2\selfmade\applyLayout_r2019a_before_prefsfix.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_r2019a_before_prefsfix.md` (same folder).
- Checks (R2019a): pref theme `nord` -> app starts with `nord` (before: `light-blue`); checkcode 0.
  Screenshot of the whole window (Light - blue, 4 x 5 tile pattern): layout as on main v3.5,
  nothing cut off or overlapping. Not tested on the microscope (UI only).

---

## 2026-12-04: branch `matlab-r2019a` (MATLAB R2019a version; main stays R2026b)

Request (Fengyi): a version that runs in MATLAB 2019 is still needed, but the R2026b version must
stay. New branch, downgrade there; UI layout as in the 2026 version (visual style may be simpler);
physical controls (hardware commands) must not change. "重写的时候要新建分支，不要直接覆盖".

- Branch `matlab-r2019a` from main `dc1c7b0`, checked out as a **separate folder (git worktree)**
  `D:\LightSheet\light_sheet_fengyi_r2019a`. `D:\LightSheet\light_sheet_fengyi` stays on `main`
  (R2026b) and was not changed. Target R2019a (installed on the new PC; also covers R2019b).
- **`.mlapp` not changed** (opens and runs in R2019a as it is; 640 nm Analog code not touched).
- Hardware (same ports, baud rates, terminators, commands): `LegacySerial` / `LegacyVisa` /
  `LegacyDaq` keep their names and methods (the app checks `LegacySerial` at start-up) but open
  `serial()` / `visa('ni', ..., buffer sizes)` / `daq.createSession` exactly as the code before
  2026-12-01 did and pass every call (`fprintf`, `fscanf`, `BytesAvailable`, `flushinput`,
  `fwrite`, `query`, `outputSingleScan`) to that object unchanged, so the bytes on the wire are the
  same as with the old code that ran on the microscope. `init_hardware.m`: `useDaqInterface = false`
  (plain Session, as before), header, and the folders of another copy of this repo (e.g. the main
  folder) are removed from the path for the session. `reportHardwarePorts.m` = its 2026-11-23
  `serial`/`seriallist` version (was checked in R2019a then).
- `selfmade/applyLayout.m` (layout v3.5, same components, callbacks and positions); only what
  R2019a cannot do was replaced (marked "R2019a" in the file):
  - `'fit'` grid sizes -> fixed px; uitable `'1x'` columns -> px from the column width (`tableWidths`).
  - grid layouts have no BackgroundColor -> they show the panel / window colour behind them.
  - SVG icons -> PNG icons with transparency in the theme colour. New `selfmade/iconMasks.m`: the
    same SVG icons (iconSvg) drawn once by a browser (Edge, headless) at 16/18/20/22 px, stored as
    text (1 hex digit / pixel). The camera icon is written as PNG too.
  - tile grid: `uihtml` (`tileGrid.html`, unused here) -> one button per tile in a scrollable grid
    (`drawTileGrid`): same placement (rows = stage X, columns = stage Z to the left), texts
    (number, S, E, focus / skip), colours (saved green tint, skip muted, current accent + bold),
    tooltip; click = `selectTileFromTable` ("Move the stage to tile N?") as before. Difference:
    the grid does not scroll to the current tile by itself.
  - column drag bar: uipanel has no ButtonDownFcn -> `WindowButtonDownFcn` of the window
    (`figButtonDown`, starts the drag only on the bar).
  - no uifigure Theme -> labels, check boxes, fields, drop-downs, tables with default colours get
    the theme colours (`plainColors`); table headers and scrollbars stay light on dark themes.
  - no WordWrap -> the tile focus line is wrapped by `syncUi` (`wrapLine`).
  - module title row: summary column 0 px while open, `{'1.3x','1x'}` when collapsed.
- Backup: `D:\LightSheet\light_sheet_fengyi\_archive\` (the main folder; the worktree has no
  `_archive`): `MMcodeOrcaV2/selfmade/{LegacySerial,LegacyVisa,LegacyDaq,reportHardwarePorts,applyLayout}_before_r2019a.m`,
  `MMcodeOrcaV2/init_hardware_before_r2019a.m`, `docs/{PROGRESS_LOG,V5_app_guide}_before_r2019a.md`,
  `{CLAUDE,README}_before_r2019a.md`. Main branch = the R2026b originals.
- Checks (R2019a Update 9 on the new PC, no hardware): checkcode `applyLayout`, `iconMasks`,
  `Legacy*`, `releaseHardware`, `readLensPos`, offline files 0; `reportHardwarePorts` 1 (serial in a
  loop, as on 11-23); `init_hardware` 2 (unreachable daq() branch, old `%#ok`). Offline app
  (`openAppOffline`) opens without error; test script 37/38 (the 1 "fail" was a wrong expectation
  in the test): icons are PNG; all 17 themes switch; 4 x 5 tile pattern -> 20 buttons, texts,
  current tile bold, skip tile; focus line wrapped; channel 561 -> laser drop-down `561nm`, filter
  676 -> `676/37nm`; collapse / open every module; drag on the bar 466 -> 506 px (table columns
  follow), a click elsewhere does not drag. `LegacySerial('COM99')` fails with the hint;
  `serial` / `visa` objects created with the same settings; DAQ vendors `ni, mcc`.
  Screenshot: only a partial one (the screen was then locked), Acquisition / Live channel looked
  right; the full window was **not** checked visually yet.
- **Not tested on the microscope.** To check (R2019a, in `D:\LightSheet\light_sheet_fengyi_r2019a\MMcodeOrcaV2`):
  `init_hardware` (port table 8 x Match), app start, then the same list as the 2026-12-03 hardware
  review (Live View, lens, filter wheel, AFG scan, short multi-tile run, short 640 nm Analog run).
- Future changes on main (R2026b) are not in this branch automatically: merge or copy them, and
  check every new UI call in R2019a.

---

## 2026-12-03: channel / filter buttons two per row; larger AFG button

Request (Fengyi, after looking at the entry below): AFG scan button larger with "AFG" on it;
channel / filter buttons two per row and a bit longer.

- `selfmade/applyLayout.m` only: `addPickRow` puts the buttons in 2 equal columns, 26 px rows
  (Filter: 525/39, 593/40 | 676/37, 785/62 | Notch; Channel: 488 nm, 561 nm | 640 nm, 730 nm),
  all 103 x 26 px at the default width. AFG scan button 92 x 38 px, icon + bold "AFG" (tooltip
  unchanged). To keep Live channel no taller than Acquisition (else the Beam alignment cards are
  squeezed), three of its '1x' gaps are now fixed (6 / 8 / 12 px).
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_pickbuttons2.m`,
  `_archive/docs/PROGRESS_LOG_before_pickbuttons2.md`.
- Checks (R2026b, no hardware): checkcode 0 messages; offline app screenshot: layout as above,
  Beam alignment cards complete; 640 nm / 676/37 clicks select the buttons.
- **Not tested on the microscope.**

---

## 2026-12-03: "Unfinished tiles" message; channel / filter as buttons; light path hidden

Request (Fengyi): 1. Start imaging before every tile has start / end saved should show an
error such as "unfinished tiles". 2. Channel and filter as selectable buttons instead of
drop-downs, channel and filter buttons the same size. 3. The path1 drop-down (only one item)
not shown.

- Only `MMcodeOrcaV2/selfmade/applyLayout.m` changed (the .mlapp is not changed):
  1. The Start button's callback is wrapped (`startChecked`): with no tile pattern, or when a tile
     is not saved (Save + next) or skipped, a `uialert` "Unfinished tiles" lists the tile numbers
     (first 30) and the imaging callback is not run (before, the callback only printed
     "the tile N is not saved." in the command window, after the AFG commands). Otherwise the
     original `startimagealltilesButtonPushed` runs unchanged.
  2. Live channel: "Filter" row (525, 593, 676, 785, Notch; tooltips give the full filter names)
     and "Channel" row (488, 561, 640, 730), state buttons in 5 equal columns (same size, 39 x 32
     px at the default width). A click sets the hidden drop-down and runs its callback
     (`LightwavelightValueChanged` / `FilterwheelValueChanged`, unchanged); a click on the selected
     button chooses None. The selected button is filled with the laser colour of the old drop-down;
     the timer (`syncUi`) keeps the buttons in step when the code sets the drop-down.
  3. `LightPathDropDown` moved to the hidden panel (value stays `path1`).
  640 nm Analog code not touched.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_pickbuttons.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_pickbuttons.md`.
- Checks (R2026b, no hardware): checkcode `applyLayout.m` 0 messages. Offline app
  (`openAppOffline`): buttons drawn as above; 561 -> laser switched ("Switched to 561nm"), 561 again
  -> None; Notch -> `multi_notch`, 676 -> `676/37nm`; value set by code (730) shown after the sync;
  Start with no pattern and with 2 of 4 tiles unsaved: the imaging callback did not run.
- **Not tested on the microscope.**

---

## 2026-12-03: start-up offset defaults changed again

Request (Fengyi): replace the defaults of the entry below with new values.

- `MMcodeOrcaV2/states_record.xlsx`, Sheet5, now (Galvo_X, Galvo_Y, Detectionlens, Excitionlens):
  488 nm -0.12, 0.135, -0.05, 4.29; 561 nm -0.14, 0.165, -0.02, 4.27;
  640 nm -0.19, 0.185, -0.02, 4.29; 730 nm -0.13, 0.195, 0.03, 4.21. Galvo_Z stays 0.
- Backup: `_archive/MMcodeOrcaV2/states_record_before_offsetdefaults2.xlsx`.
- Checks (R2026b, no hardware): Sheet5 reads back these values; Sheets 1-4, 6, 7 identical to the backup.
- Not tested on the microscope.

---

## 2026-12-03: new start-up offset defaults per color

Request (Fengyi): use these values as the default offsets of each color when the app starts.

- `MMcodeOrcaV2/states_record.xlsx`, Sheet5 (read at start-up into `app.state_offset` /
  offset table; the app never writes back to this file). Was -0.19 / 0.195 / 0 / 4.34 for all
  four colors; now (Galvo_X, Galvo_Y, Detectionlens, Excitionlens):
  488 nm -0.115, 0.135, -0.059950371, 4.28998737;
  561 nm -0.15, 0.165, -0.054952178, 4.25999708;
  640 nm -0.18, 0.185, -0.06994299, 4.27999434;
  730 nm -0.16, 0.195, -0.014967238, 4.19999549. Galvo_Z stays 0. App code not changed.
- Backup: `_archive/MMcodeOrcaV2/states_record_before_offsetdefaults.xlsx`,
  `_archive/docs/PROGRESS_LOG_before_offsetdefaults.md`.
- Checks (R2026b, no hardware): `readtable(...,'Sheet',5)` gives the values above; Sheets 1-4, 6, 7
  identical to the backup (`readcell`, `isequaln`).
- Not tested on the microscope.

---

## 2026-12-03: hardware-call review before the microscope test; compare with the old code's M26b initializer

Request (Fengyi): before testing on the microscope, go through the code and make sure the UI calls
the hardware correctly; compare the core code with
`D:\LightSheet\lightsheetsourcecode_twopath_multipower\MMcodeOrcaV2\LightSheet_10x_11242026_RunAll3_M26b.m`
(the other group's R2026b initializer on this PC, 2026-11-24).

- Review (reading the code; nothing sent to the hardware): every hardware call of the app
  (start-up, wavelength / power / shutter / galvo, Live View, lens ◀ ▶, filter wheel, AFG scan,
  stage moves, autofocus, the four imaging blocks incl. 640 nm Analog, Paint, Stop Analog / Test
  matrix) goes through a method the wrappers have (`LegacySerial` fprintf/fscanf/BytesAvailable/
  flushinput, `LegacyVisa` fprintf/fwrite/query, `LegacyDaq` outputSingleScan); no direct
  writeline/readline/write calls on them. Lens tables / offset columns match our `states_record.xlsx`.
- Compared with the M26b initializer (and its app `..._V5_M26b.mlapp` and `HelperFunctions/`):
  same ports (COM4/5/6/11 lasers, COM7 ASI, COM8 det. lens, COM9 ext. lens, COM10 filter wheel),
  baud rates / terminators, init commands (`1OR`, `1VA0.2`, `pos=1`, `SOUR:AM:STAT ON`, `1PA4.56`),
  VISA resources, DAQ channel order (Ao1 shutter, Ao2, Ao3, Ao0), laser parameter structs, cfg
  (`configuration_11172026.cfg` identical), MM 2.0 loading, and the helper functions
  (only `writeline`/`readline` instead of our wrappers). Differences: it opens plain
  serialport (Timeout 3 s) / visadev / daq objects and its app calls `writeline` etc. directly;
  its app checks `controlParameters.initializerRelease`; its `states_record.xlsx` has a 2-row motor
  table and renamed offset columns (`DetectionLens`/`ExcitationLens`); ours keeps 3 rows and the old
  names, consistently in app and xlsx (values identical). It has no `releaseHardware` (cannot be run
  twice) and no `useDaqInterface` fallback. The two initializers / apps must not be mixed.
- Found and fixed:
  1. **Entropy autofocus could not run on the new PC**: `dynamic_focus` called `wentropy` (Wavelet
     Toolbox, not installed here), and "Entropy (Original)" is the default AF method, so an imaging
     run would stop with an error at the first autofocus (lasers off by the `catch`). New
     `selfmade/shannonEntropy.m` = the legacy `wentropy(x,'shannon')` formula
     (`-sum(s.^2 .* log(eps + s.^2))` over nonzero s); one line in `dynamic_focus` calls it.
  2. `startupFcn`: stops with a clear message (`LightSheet:wrongInit`) when `controlParameters` was
     not made by our `init_hardware.m` (e.g. by the M26b script: plain serialport objects, untested
     with this app). `FakeDevice` (offline mode) is accepted.
  3. `selfmade/releaseHardware.m` also closes plain serialport / visadev / daq objects
     (`internal.Serialport`, `visalib.Resource`, `daq.interfaces.DataAcquisition`), so
     `init_hardware.m` can be run after the M26b script in the same MATLAB (same variable names, same ports).
  640 nm Analog code not touched.
- Checked and left as is: filter wheel item "reject 488/561/640" (its `ItemsData` is `multi_notch`,
  so pos=6 is sent); path-2 code (`sExtLens2`, `state_afg.Offset_mv_`) is unreachable (only
  `path1`); `readLensPos` `isa(s,'serialport')` is never true for a plain serialport (class
  `internal.Serialport`), harmless since the app uses `LegacySerial`; camera property
  `TriggerPolarity` (Analog / Test matrix) could not be checked without the camera (M26b app uses it too).
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_hwreview.mlapp`,
  `_archive/MMcodeOrcaV2/selfmade/releaseHardware_before_hwreview.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_hwreview.md`, `_archive/README_before_hwreview.md`
  (README: file list).
- Checks (R2026b on the new PC, no hardware): `appModel.mat` and `document.xml` edited with the same
  text, 61/61 blocks verbatim in `document.xml`, diff of `document.xml` = only the planned lines
  (1 changed, 9 added), zip entry order kept; checkcode 308 in place (same as before);
  `shannonEntropy.m`, `releaseHardware.m` 0 messages. `shannonEntropy` = formula; `wentropy` does not
  exist here (confirmed). Offline app (`openAppOffline`): starts; filter wheel items send pos=1..6;
  a non-wrapper `sDetLens` gives the `LightSheet:wrongInit` message; `releaseHardware` leaves other
  objects alone. Not run: `dynamic_focus` end to end (the fake camera gives no sequence frames).
- **Not tested on the microscope.** To check there: start-up with `init_hardware.m` (port table 8 x
  Match), Live View, lens ◀ ▶, filter wheel, AFG scan, a short multi-tile run with the default
  Entropy autofocus (and AF step >= z step / 2, see bug 15), then a short 640 nm Analog run.

---

## 2026-12-03: move to tile keeps the depth (stage Y)

Request (Fengyi): when saving start/end tile by tile, moving to the next tile put the depth
back to the middle of the tissue (the depth of create scan pattern), so one had to go to one
side and then to the other. The depth should stay unchanged when moving to the next tile.

- `LightSheetControl.mlapp`, `movetotileSpinnerValueChanged` only: `dy = 0` (X / Z still move
  to the tile). Applies to every path that calls it: spinner / ◀ ▶, N (save + next tile),
  tile table / grid click. `xyzScanArray(2,:)` and `tile_ypos` are unchanged; imaging uses the
  start / end saved per tile, so it is not affected. 640 nm Analog code not touched.
- `appModel.mat` and `document.xml` edited with the same text; every callback and the editable
  section checked verbatim in `document.xml`; zip entry order kept.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_keepdepth.mlapp`.
- Checks (R2026b): checkcode 308 messages in place, same as before (309 when checked under
  another file name, both old and new: + "class name does not match the file name").
- **Not tested on the microscope.**

---

## 2026-12-03: layout v3.5 approved

Fengyi: the current layout (artboard "v3.5" = `selfmade/applyLayout.m` as of commit 21d29db plus
the entries below) is the official UI. `applyLayout(app)` runs at app start, so it is used as
soon as LightSheetControl is restarted on this PC. Still to check on the microscope: the
points listed in the v3.5 entries below (Live channel power -/+, Analog HDR view, tile grid
with more than 3 rows, Lock lamp, X / Y / Z position values).

---

## 2026-12-03: Fine focus vertical layout from the canvas

Request (Fengyi): Fine focus rearranged vertically on the artboard "v3.5"; keep it as edited.

- `selfmade/applyLayout.m` only (**`.mlapp` not changed**). Fine focus rows
  {26, '1x', 26, '1x', 36, 3, 26} with row spacing 0: lens row, step row and icons evenly
  spaced (~12 px gaps), the caption 3 px under the icons. Artboard left as Fengyi edited it.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_ffcanvas.m`.
- Checks (R2026b, offline mode): checkcode 0 messages; screenshot matches the artboard.
- **Not tested on the microscope.**

---

## 2026-12-03: bottom right from the canvas; Reset / Start aligned with the boxes above

Request (Fengyi): bottom right adjusted on the artboard "v3.5"; the left / right edges of
Reset and Start imaging must line up with the light grey boxes above.

- `selfmade/applyLayout.m` only (**`.mlapp` not changed**, 640 nm Analog code not touched).
  - Reset / Start row: padding 7 px left and right, so Reset starts at the left edge and
    Start ends at the right edge of the 1 Move / Fine focus / Save boxes.
  - Tile pattern: tile grid 246 -> 260 px; Lock + lamp right after Export (not at the far right).
  - Fine focus and Save: rows {26, '1x', 26, '1x', 36, '1x', 26}, so they fill the boxes;
    Fine focus step row centred; Save buttons 104 px, fields 84 px at the right edge.
  - Artboard "v3.5" updated with the same positions.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_bottomright.m`.
- Checks (R2026b, offline mode): checkcode 0 messages; screenshot: Reset left = box left
  (491 px), Start right = box right (943 px), column 2 ends at ~937 px of 960, nothing cut off.
- **Not tested on the microscope.**

---

## 2026-12-03: Fine focus / Save rows aligned; Save fields wider; 1 Move rows spread evenly

Request (Fengyi): Fine focus not evenly spread vertically; Save panel buttons narrower and
number fields wider; X / Y / Z step and Min Z evenly spread vertically and a bit larger.

- `selfmade/applyLayout.m` only (**`.mlapp` not changed**, 640 nm Analog code not touched).
  - 2 Fine focus: rows {26, 26, 36, 26} = the rows of 3 Save, so both boxes line up row by
    row; the "Focus of this tile..." caption is centred in its row.
  - 3 Save: Start / End fields 56 -> 84 px (buttons narrower).
  - 1 Move: X / Y / Z step and Min Z on 4 rows of 28 px with equal '1x' gaps (top row level
    with the arrow pad, Min Z at the bottom); labels, drop-downs and Min Z field font 13;
    step drop-downs 92 px (so "10um  [6]" fits at font 13), label column 42 px, padding /
    column spacing smaller so the position column keeps its width.
  - Artboard "v3.5" updated the same way.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_ffrows.m` (Fine focus / Save),
  `applyLayout_before_movespread.m` (1 Move rows).
- Checks (R2026b, offline mode): checkcode 0 messages; screenshot with X = -12345.6,
  Y = 9876.5, Z = -23456.7: positions and "10um  [6]" fully visible, nothing cut off.
- **Not tested on the microscope.**

---

## 2026-12-03: larger X / Y / Z positions in 1 Move; "Z step" not bold

Request (Fengyi): the current X Y Z positions can be larger; the word "Z step" not bold.

- `selfmade/applyLayout.m` only (**`.mlapp` not changed**, 640 nm Analog code not touched).
  Positions: Consolas 14 bold, right aligned, number only (`%.1f`), unit "um" in its own small
  column (tooltips name the stage axis); step drop-downs 100 -> 84 px to make room. "Z step"
  label normal weight. Artboard "v3.5" updated the same way.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_bigpos.m`.
- Checks (R2026b, offline mode): checkcode 0 messages; screenshot with X = -12345.6,
  Y = 9876.5, Z = -23456.7: all fully visible, "10um [6]" still fits in the Z step drop-down.
- **Not tested on the microscope.**

---

## 2026-12-03: Tile pattern rows from the canvas (v3.5 artboard), aligned

Request (Fengyi): right column adjusted on the canvas artboard "v3.5"; apply it.

- `selfmade/applyLayout.m` only (**`.mlapp` not changed**, 640 nm Analog code not touched).
  Tile pattern row 1: Vert. x Horiz., Checkpts, Create pattern (140 px); row 2: Import /
  Export tiles (110 px each), Lock at the right; tile grid 246 px (was 188), so the module is
  30 px taller and Tile Z & focus / Reset / Start move down 30 px. (A '1x' grid row would
  collapse: `moduleHeight` counts '1x' as 40 px, so the grid height is fixed.)
  The artboard got the same positions.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_tilerows.m`.
- Checks (R2026b, offline mode): checkcode 0 messages; screenshot Light - blue: column 2 fits
  (Start imaging bottom at ~924 px of 960), nothing cut off.
- **Not tested on the microscope.** To check there: a pattern with more than 3 rows of tiles
  (grid scrolls), Lock lamp turns green.

---

## 2026-12-03: Live channel order from the canvas (v3.5 artboard), aligned

Request (Fengyi): Live channel rearranged on the canvas artboard "v3.5"; align and refine.

- `selfmade/applyLayout.m` only (**`.mlapp` not changed**, 640 nm Analog code not touched).
  Live channel top to bottom: path | filter (84 px each); heading "Channel" + wavelength
  drop-down (full width); heading "Power level" + - [mW] + "mW"; Exp. ms above Contrast (labels
  left aligned, fields 56 px); AFG scan / Save image / Grid; line; Paint. Groups evenly spaced.
  The artboard "v3.5" got the same alignment (left edge 7 px, headings 12 px bold muted).
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_livealign.m`.
- Checks (R2026b, offline mode): checkcode 0 messages; screenshot Light - blue matches the
  artboard, nothing cut off.
- **Not tested on the microscope.**

---

## 2026-12-03: layout v3.5 (short buttons; channel drop-down long)

Request (Fengyi): what is the -/+ control in Live channel? (Answer: Live laser power,
-/+ 0.5 mW; it had no unit.) In Live channel the channel switch should be long and the other
controls short; Tile pattern buttons short too, not filling the whole width.

- `selfmade/applyLayout.m` only (**`.mlapp` not changed**, 640 nm Analog code not touched).
  - Live channel: wavelength drop-down alone on the first row, full width, font 15 bold;
    path and filter below it (84 px each). Laser power: field 70 px between -/+, "mW" label
    added. Exp. ms / Contrast fields 50 px. All left aligned.
  - Tile pattern: Create pattern 150 px (Lock lamp stays at the right), Import / Export tiles
    130 px each, left aligned.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_shortbtn.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_shortbtn.md`.
- Checks (R2026b on the new microscope PC, offline mode `openAppOffline`, no hardware):
  checkcode 0 messages; screenshot Light - blue: nothing cut off or overlapping.
- **Not tested on the microscope.**

---

## 2026-12-02: layout v3.4 (HDR table always visible, column 1 spread evenly)

Request (Fengyi): show the HDR table, make the Acquisition panel longer, spread the Live
channel buttons evenly; overall a better vertical distribution of column 1.

- `selfmade/applyLayout.m` only (**`.mlapp` not changed**, 640 nm Analog code not touched).
  - HDR table always shown in Acquisition as a **4 x 2 view** (rows 488/561/640/730, columns
    mW / ms; `S.hdrView`). `HDPRTable` itself is unchanged (hidden, still read by the imaging
    code); edits in the view are written back to it (`hdrViewEdit`), and `syncUi` copies
    `HDPRTable` into the view. Test matrix / Stop Analog always visible. In Analog only the
    640 nm exposure field is greyed.
  - Acquisition taller (spacer rows); Live channel rows spread evenly; pair height = the
    taller open module; Beam alignment fills the rest of column 1 (taller cards, value font
    18, offset table columns fill the width).
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_vspread.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_vspread.md`.
- Checks (R2026b, offline mode): checkcode 0 messages; screenshots Light - blue / Nord: HDR
  table without scrollbar, nothing cut off, column bottoms aligned; edit of the 640 row in
  the view -> `HDPRTable{1,3} = '2, 4, 8'`, `{2,3}` unchanged. New artboard "v3.4" on the canvas.
- **Not tested on the microscope.** To check there: edit HDR values in the view, then run
  an Analog acquisition and confirm the powers / exposures used.

---

## 2026-12-02: layout v3.3 (Acquisition | Live channel side by side)

Request (Fengyi): layout changed again on the canvas (artboard "v3.2"); align and refine.
Edits read from the artboard: Acquisition and Live channel side by side in column 1 (Live
narrow: 3 drop-downs in one row, Paint at the bottom), Beam alignment below; "AF every" ->
"AF step"; "X down, Y left" hint removed.

- `selfmade/applyLayout.m` only (**`.mlapp` not changed**, 640 nm Analog code not touched).
  Details: `V5_app_guide.md` section 2, row "Window layout v3.3". Refinement: both side-by-side
  modules get the same height (bottoms aligned, also when Analog opens the HDR table).
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_pair.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_pair.md`.
- Checks (R2026b, offline mode): checkcode 0 messages; screenshots Light - blue / VS Code Dark+:
  nothing overlaps or is cut off; column 1 = 321 (pair) + 329 (Beam); Paint toggle tint works.
  New artboard "v3.3" on the design canvas.
- **Not tested on the microscope.** To check there: Analog mode (HDR table in the narrow
  Acquisition), collapse Acquisition / Live channel (the other keeps its height).

---

## 2026-12-02: layout v3.2 (icons, button colours, Paint in Live channel, more themes)

Request (Fengyi): Paint overview open did not fit -> put Paint into Live channel (option 1),
hint text removed; keep the edits made on the canvas artboard "v3.1: 2 columns" and refine the
alignment; "too ugly, all buttons are text": icons where possible, names as tooltips, buttons
in a colour different from the background; themes after VS Code, macOS Terminal etc.

- `selfmade/applyLayout.m` only (**`.mlapp` not changed**, 640 nm Analog code not touched; the
  Analog buttons only got icons). Details: `V5_app_guide.md` section 2, row "Window layout v3.2".
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_icons.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_icons.md`.
- Checks (R2026b, offline mode): SVG icons on `uibutton` tested first (sharp, fixed size);
  checkcode 0 messages; screenshots Light - blue and VS Code Dark+: nothing overlaps, column 1
  825 px (fits, Paint included), column 2 838 px; Paint on -> Paint button accent tint. The
  layout is on the design canvas as artboard "v3.2: icons + button colours" (icons inlined).
- **Not tested on the microscope.** To check there: every icon button does what its tooltip
  says (hover each); Shutter / AFG scan / Paint tint while on; all 17 themes readable.

---

## 2026-12-02: layout v3.1 (2 columns, step drop-downs)

Request (Fengyi): 3 columns -> 2; Z step had both a drop-down and buttons: make every step a
drop-down + shortcut keys; Fine focus step as a drop-down. Edits made by Fengyi on the 1:1 drag
artboard of the design canvas ("LightSheetControl UI 示意图", artboard "App 1:1"): "X .. Z .." ->
"X .. Y ..", "um to Min Z" line removed, Reset / Start moved to the bottom right.

- `selfmade/applyLayout.m` only (**`.mlapp` not changed**, 640 nm Analog code not touched).
  Layout: see `V5_app_guide.md` section 2, row "Window layout v3.1". New Z step drop-down and
  Fine focus step drop-down only set the existing drop-downs and run their callbacks
  (`depthStep`, new `focusStepPicked`); `syncUi` keeps them in step with the keys 1-6.
  Removed: depth step buttons, Min Z distance label, `umOf`. Width pref is now `width2col`.
- Naming (Fengyi's edit): X / Y = lateral, Z = depth. Only labels changed; Y shows stage Z.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_2col.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_2col.md`.
- Checks (R2026b, offline mode `openAppOffline`): checkcode 0 messages; screenshot: everything
  fits 960 x 960 (column 1: 900 px with Paint collapsed, column 2: 888 px); Z step drop-down
  "1mm" -> `Inout_stepDropDown` = 1mm; `Inout_stepDropDown` set to 50um -> Z step follows;
  Fine focus step -> `ObjStepsizeDropDown` follows. The new layout is also on the design canvas
  (artboard "v3.1: 2 columns") for more dragging.
- **Not tested on the microscope.** To check there: keys 1-6 -> Z step drop-down shows the
  step, J/K move by it; Z step drop-down -> J/K step; Fine focus step -> detection lens arrows
  move by it; Reset / Start imaging; column bar drag; all themes (Reset / Start background).

---

## 2026-12-02: open the app without hardware (offline mode)

Request (Fengyi): open the UI in local MATLAB without the hardware connected.

- New `MMcodeOrcaV2/offline/FakeDevice.m` (stand-in for MMC, lens motors, OBIS lasers, AFG,
  filter wheel, DAQ: accepts every call, sends nothing; stage/motor/exposure remember values,
  camera images are noise) and `MMcodeOrcaV2/offline/openAppOffline.m` (puts a fake
  `controlParameters` / `allLasers` into the base workspace instead of `init_hardware.m`, opens
  `LightSheetControl`, window name gets "[OFFLINE - no hardware]"; refuses to run if the base
  workspace holds real hardware). Usage: `cd MMcodeOrcaV2\offline; openAppOffline` (or
  `openAppOffline(true)` to print every command). **`.mlapp` and `init_hardware.m` not changed.**
- Backup: `_archive/docs/PROGRESS_LOG_before_offline.md` (new files, nothing else to back up).
- Checks (R2026b, new PC, no hardware): checkcode 0 messages for both files; app opens, startupFcn
  runs to the end (filter wheel / AFG / lens reads go to the fakes), screenshot = layout v3.
  Leftover after `delete(app)`: the `LightSheetLogTimer` (as with the real app).
- Not for imaging, only to look at / try the UI. Not tested on the microscope (not needed).

---

## 2026-12-02: J/K keys do not move the depth while Paint is on

Request (Fengyi): with Paint on the depth buttons are greyed (layout v3); "快捷键也一起禁用".

- `.mlapp` (`appModel.mat` + `document.xml`), `runShortcut` only: before `switch action`, new
  `if any(strcmp(action, {'close', 'away'})) && app.PaintButton.Value == 1` -> `beep`,
  `showKeyStatus(app, 'NOT moved: Paint is on')`, `return` (5 lines). Same condition as the greyed
  buttons (`paintToggled` in `applyLayout.m`). Covers the keys in the control window, the Live
  View and the Painting View (all go through `stageKeyPress` -> `runShortcut`). Depth step keys
  1-6, S, E, N and the arrow keys unchanged. 640 nm Analog code not touched.
- Docs: `V5_app_guide.md` shortcut-key table (J, K).
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_paint_jk.mlapp`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_paint_jk.md`.
- Edited with R2026b (`D:\MATLAB`) by script: `document.xml` byte diff = only the 5 inserted lines;
  `code` element spliced into the original `appModel.mat` (all other bytes identical, only the
  subsystem offset in the header changed, 112182 -> 112059); full `load` works; 61/61 code blocks
  verbatim in `document.xml`; re-zipped with .NET in the original entry order, only
  `document.xml` and `appModel.mat` differ. checkcode 309 -> 309.
  Test (`runShortcut` copied from the new `document.xml`, moves and status line replaced by
  logging stand-ins): Paint on -> J/K: no move, "NOT moved: Paint is on"; 1mm step key still
  works; Paint off -> J/K move as before.
- **Not tested on the microscope.** To check there: Paint on -> J/K beep, depth does not change,
  status line "NOT moved: Paint is on"; Paint off -> J/K move again.

---

## 2026-12-02: layout v3 ("modern" design: themes, collapsible modules, spatial tile grid)

Request (Fengyi): a more modern UI. Designed together on a design canvas (dark/light mockups,
several rounds); Fengyi: "现在的设计我很满意，可以执行". Decisions: window stays 960 wide (left half,
Live View on the right); everything in one go.

- `selfmade/applyLayout.m` rewritten (v3), new `selfmade/tileGrid.html`. **`.mlapp` not changed**
  (no callback, no 640 nm Analog code touched). Layout and controls: see `V5_app_guide.md`
  section 2, row "Window layout v3". In short:
  - Grid layout; top bar with 6 colour themes (dark/light `uifigure` Theme + colours), Shutter and
    one Live View button (runs EnableCam / DisableCam).
  - 3 columns with drag bars (double-click = default), collapsible modules: Acquisition, Paint
    overview | Live channel, Beam alignment | Tile pattern, Tile Z & focus.
  - Galvo X/Y: cards with value + arrows only (sliders hidden; `galvoStep` as before); laser
    power arrows (+-0.5 mW) and typed value.
  - Analog 640: HDR table + Test matrix / Stop Analog only shown in Analog; 640 exposure greyed
    there (not used in Analog), 640 power stays editable (reference power). The 640 mode
    drop-down had no callback; the new one only changes the display.
  - Paint on greys the two depth buttons (the Paint callback runs first, unchanged).
  - Tile grid (`uihtml`): tiles placed as on the sample (rows = stage X down, columns = stage Z to
    the left, as in Paint; from `xyzScanArray`), 3 rows visible, scrolls; click = the old table
    click (`selectTileFromTable`: "Move the stage to tile N?").
  - Tile Z & focus: prev/next tile, arrow pad + depth buttons (camera icon on the close [J] side,
    on top; away [K] below), depth and X/Z position, Min Z + "Set" (= current Y) + distance to
    Min Z, depth step buttons 1-6, X/Z step; Fine focus; Save.
  - Values shown by new elements are refreshed by a 0.4 s timer (`LightSheetUiSync`, UI only,
    deleted when the window closes). Prefs: `getpref/setpref('LightSheetControl')`.
  - Found while doing it (V5 guide 6.1 #15): AF step < z step / 2 gives `focus_count = 0`, so no
    autofocus at all; v3 shows a red hint, imaging code unchanged.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_v3_modern.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide,UI_redesign_plan}_before_v3_modern.md`.
  To go back: copy the backup over `applyLayout.m` (tileGrid.html is then unused).
- Checks (R2026b on the new PC, no hardware): checkcode `applyLayout.m` 0 messages, ASCII.
  Stand-in app built from `createComponents` (callbacks replaced by prints) + fake data
  (4 x 5 pattern, tile 7): screenshots light / dark / Analog + collapsed modules (nothing
  overlaps, all modules fit 960 x 960); step button -> Depth step 1mm; power + -> 5.5 and the
  callback runs; next tile -> spinner 8 + callback; Paint on/off -> depth buttons off/on;
  Live View button -> EnableCam callback; Analog -> 640 exposure off, power on, table shown;
  timer deleted on close. Not tested: the tile-grid click event, column dragging, the real
  callbacks (hardware).
- **Not tested on the microscope.** TODO (Fengyi): start the app; check the layout and all
  themes; Live View button open/stop (and after closing the Live View window with X);
  tile grid orientation against Paint, click a tile -> confirm dialog -> stage moves;
  J/K/S/E/N keys and the depth step buttons; Min Z "Set"; Analog switch; drag the column bars;
  restart: theme / collapsed modules / widths kept. (The J/K keys with Paint on: blocked too,
  see the entry above.)

---

## 2026-12-01: merge of the new-PC work (2026-11-23, local) with the R2026b port (65590c6, remote)

Request: review the local (new microscope PC, uncommitted) and remote changes and merge them;
Fengyi: keep the remote version decision, use **R2026b** (the 11-23 "use R2019a" decision is replaced).

- Merged with `git stash` / `git pull --ff-only` / `git stash pop` (stash entry kept as a fallback).
  `init_hardware.m` and the `.mlapp` merged without conflict: the port / Micro-Manager 2.0 block
  (local) and `releaseHardware` + `LegacyDaq` (remote) are in different places; `releaseHardware`
  runs before `reportHardwarePorts`, so the ports of an earlier run are closed before the check.
- Conflicts resolved: `CLAUDE.md` (remote R2026b section + new-PC facts; local "Copies of the code"
  kept), `README.md` (R2026b note instead of R2019a, both file lists, toolbox/Java paragraph,
  `s1` row from remote with the new-PC ports), `PROGRESS_LOG.md` and `V5_app_guide.md` (both entries kept).
- `selfmade/reportHardwarePorts.m` (local, 11-23) still used `serial`/`seriallist`, which error / are
  deprecated in R2026b, so the laser check would always have warned: ported to `serialportlist("all")`,
  `serialport(port, 115200, 'Timeout', 3)` + `configureTerminator('CR/LF')`, `writeline`,
  `NumBytesAvailable`, `read(...,'uint8')`, `delete` to close. Same query and matching as before.
- `init_hardware.m` header: "needs R2019a" -> R2026b + DAQ/MCC + Instrument Control + Java 8 `jenv`.
- New PC, R2026b (`D:\MATLAB`), checked 2026-12-01 (answers TODO 1-2 of the entry below): Data
  Acquisition + MCC support package, Instrument Control, Image Processing installed; **no Wavelet
  Toolbox** (Entropy autofocus `wentropy` missing, as in R2019a); `jenv` = OpenJDK 1.8.0_442 (Instrument
  Control support package), so nothing to set. `javaclasspath.txt` is **not** needed on this PC:
  `initializeMicroManager` adds `MMCoreJ.jar` itself.
- Backup: `_archive/{CLAUDE,README}_before_merge_r2026.md`, `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_merge_r2026.md`,
  `_archive/MMcodeOrcaV2/{init_hardware_before_merge_r2026.m,LightSheetControl_before_merge_r2026.mlapp}`,
  `_archive/MMcodeOrcaV2/selfmade/{reportHardwarePorts,initializeMicroManager}_before_merge_r2026.m`.
- Checks (R2026b on the new PC): checkcode `init_hardware` 1 (UNRCH of the unused Session branch, as
  on the remote), `reportHardwarePorts` 5 -> 1 (SERIAL/SERLL gone; ISCL as before),
  `initializeMicroManager` 0. `initializeMicroManager` with `MMConfig_demo.cfg` in R2026b: Java
  1.8.0_442 loaded, 13 devices, snap 512x512, folder restored. `reportHardwarePorts` not run (it
  opens the laser ports).
- **Not tested on the microscope.** TODO: the remote list below (from step 3) in R2026b; the port
  table should show 8 x Match.

---

## 2026-12-01: MATLAB R2026 (R2019 dropped): serial / visa / DAQ session replaced

Request: review the earlier changes and make sure the code runs on MATLAB 2026 (the microscope PC
was updated); R2019 support can be dropped.

- Review (R2026b Update 1 on the workstation, `checkcode` of every used `.m` file and of the app
  code): the only removed or failing functions are in the hardware init, not in the app:
  - `serial()` **errors** in R2026b ("serial has been removed. Use serialport instead.", tested;
    only a warning in R2026a). Used by `InitObis`, `InitFW`, `InitTheMotor`: nothing could open.
  - `visa()`: checkcode "'visa' has been removed" (`EstablishComAfg`, `EstablishComAfg2`).
  - `daq.createSession`: "will be removed", warns from R2026a, still works.
  - App and `selfmade/` (incl. all 2026-11 changes): no removed function; only "not recommended"
    for `datestr`/`now` (works, left as is). `figure(app.f)` for the focus, `WindowKeyPressFcn`,
    `uiprogressdlg`, `uitable` in uifigure: fine in R2026.
  - Java: MATLAB R2025a+ loads Java only when first used and R2026b ships no JRE (on the
    workstation `jenv` points to `F:\Java\jre1.8.0_311`). Micro-Manager (`mmcorej`) needs this.
- New `selfmade/LegacySerial.m` (serialport; `fprintf` -> `writeline`, `fscanf` -> `readline`,
  `BytesAvailable`, `flushinput`, `fclose`), `LegacyVisa.m` (visadev; `fprintf` -> `writeline`,
  `fwrite` -> `write` uint8 without LF, `query` -> `writeread`, `OutputBufferSize` kept for the log),
  `LegacyDaq.m` (daq; `outputSingleScan` -> `write` of one row), `releaseHardware.m` (deletes these
  objects from the variables of an earlier run).
- `InitObis`, `InitFW`, `InitTheMotor`: `LegacySerial(port, baud, terminator)` with the same baud
  rates and terminators. `EstablishComAfg/2`: `LegacyVisa(resource, bufferSize)` with the same
  resource names. `init_hardware.m`: closes the devices of an earlier run first (no `instrreset`
  for serialport); `useDaqInterface = true` uses `LegacyDaq('mcc','Board0',{Ao1,Ao2,Ao3,Ao0})`
  (same channel order), `false` = the old session code. `readLensPos`: flush branch for the wrapper.
- **`.mlapp` not changed** (all its `fprintf`/`fscanf`/`fwrite`/`outputSingleScan` calls work on the
  wrappers). The 640 nm Analog mode code is unchanged too, but its laser, AFG2 and DAQ commands now
  go through the new objects (unavoidable: the old ones do not open in R2026b): check it on the microscope.
- Docs: CLAUDE.md (R2019 section replaced by R2026), README (start, file list, toolboxes, Java),
  `V5_app_guide.md` 6.2 and 7.
- Backup: `_archive/OBISgeneral/InitObis_before_r2026_io.m`, `_archive/FilterWheel/InitFW_before_r2026_io.m`,
  `_archive/UsefullFunctions/CalibrationFunctions/InitTheMotor_before_r2026_io.m`,
  `_archive/AfgCode/EstablishComAfg{,2}_before_r2026_io.m`,
  `_archive/MMcodeOrcaV2/init_hardware_before_r2026_io.m`, `_archive/MMcodeOrcaV2/selfmade/readLensPos_before_r2026_io.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_r2026_io.md`, `_archive/{README,CLAUDE}_before_r2026_io.md`.
- Checks (R2026b): test with stand-in devices 30/30: OBIS on/off/set/check power and disconnect,
  the `while BytesAvailable > 0; fscanf; end` loop of the 640 nm block, empty char on read timeout,
  `readLensPos` (stale reply flushed, 4.56 read), filter wheel, AFG `fwrite` bytes (text and the
  640 nm waveform header + int16 data identical, no LF), `query`, `SetAfgDCValue`, `SetAfg2DCValue`,
  `SetAfgRamp` both paths, `DisconComAfg`, `outputSingleScan` order, `releaseHardware` (structs,
  twice); a real `LegacySerial('COM99')` fails with the hint, `LegacyVisa` without the toolbox says
  so. checkcode: new files 0 messages; `init_hardware` 1 -> 1 (SESSION -> UNRCH of the unused
  `else` branch); InitObis/InitFW 1 NASGU as before. No hardware or Instrument Control / DAQ
  Toolbox on the workstation, so `serialport`/`visadev`/`daq` on real devices were not run.
- **Not tested on the microscope.**
- **TODO (Fengyi, on the microscope PC):**
  1. (Version: R2026b, Fengyi 2026-12-01, so `serial()` really errors there.) Check the toolboxes (`ver`): Instrument Control,
     Data Acquisition + "Measurement Computing Hardware" support package, Image Processing, Wavelet.
  2. Java for Micro-Manager: `jenv` must show a 64-bit JRE (e.g. the `jre` folder of Micro-Manager 1.4,
     or Java 8 as on the workstation); copy `config/javaclasspath.txt` into the new `prefdir`
     (and `librarypath.txt` if the DLLs are not found). Then `init_hardware` must load the config.
  3. Run `init_hardware`: all ports open, no error. Run it a second time (app closed): no "port in use".
  4. In the app: wavelength change (laser on/off), lens ◀ ▶ (position read), filter wheel, galvo
     sliders + shutter (DAQ), AFG scan, Enable Camera, a short 488 nm imaging run.
  5. A short **640 nm Analog** run: waveform upload to the Siglent, laser to analog and back to CW.
  6. If the DAQ fails: set `useDaqInterface = false` in `init_hardware.m` and report the error.

---

## 2026-11-23: fix: Save paint wrote to the placeholder folder D:\Data; R2019a on the new PC

Request: use R2019a for now (R2026b later if needed) and fix the Save paint bug found today.

- `.mlapp`, `SavepaintButtonPushed`: `if app.dirname == ""` ->
  `if app.dirname == "" || app.dirname == "D:\Data" || ~exist(char(app.dirname), 'dir')` (+ 1
  comment line); same message box as before. Nothing else changed; 640 nm Analog mode untouched.
- Docs: `V5_app_guide.md` 6.1 #15 moved to 6.2; `CLAUDE.md` "Copies of the code" / MATLAB section
  updated for the new PC (R2019a in `C:\Program Files\MATLAB\R2019a`, R2026b in `D:\MATLAB` not used yet).
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_paint_dirname.mlapp`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_paint_dirname.md`, `_archive/CLAUDE_before_newpc.md`.
- Checks (R2026b in `D:\MATLAB` for the edit, as before): 61/61 blocks (editable section, 59
  callbacks, startup) verbatim in `document.xml`; `appData`, editable section, startup unchanged;
  only `SavepaintButtonPushed` changed; diff of `document.xml` = only the planned lines; zip entry
  order kept; checkcode 308 -> 308 (the backup file shows 309 only because of MCFIL, file name !=
  class name); `minimumSupportedMATLABRelease` R2018a. R2019a loads the new `appModel.mat` and
  shows the new line.
- **Not tested on the microscope.** To check there: start the app, do not choose a folder, Paint,
  Save paint -> "Please set the save directory."; choose a folder, Save paint -> the tiff is written.

---

## 2026-11-23: init_hardware for the new microscope PC (Micro-Manager 2.0, new COM ports, port check)

Request: compare `D:\LightSheet\lightsheetsourcecode_twopath_multipower\MMcodeOrcaV2\LightSheet_10x_11172026_RunAll3.m`
(the old code's init script, already adapted to the new PC) with `init_hardware.m`, add what is
missing, and look for absolute paths that break on the new PC.

- Differences found (everything else, incl. laser parameters, AFG, DAQ, OBIS set-up, is identical):
  Micro-Manager 2.0 + `configuration_11172026.cfg` instead of 1.4 + `03132026`; new COM ports;
  a new port check (`reportHardwarePorts`) before any port is opened. Its extra `addpath` folders
  (`DCMotor`, `PickTiles`, `wholezstackfiles`) are not needed (removed in the 2026-11 cleanup).
- `init_hardware.m`:
  - Ports: 730 nm COM17 -> COM11, excitation lens COM7 -> COM9, detection lens COM15 -> COM8,
    filter wheel COM11 -> COM10 (488/561/640 unchanged COM4/5/6); `portASI = 'COM7'` (only checked,
    the cfg opens it).
  - Micro-Manager: `initializeMicroManager('C:\Program Files\Micro-Manager-2.0', ...configuration_11172026.cfg)`
    instead of `InitiateHardware` (which stays in the repo, no longer called).
  - `reportHardwarePorts(...)` called before Micro-Manager and the ports are opened: prints
    Assigned / Detected / Status, only warns.
  - Old-code folders removed from the session path now also on the new PC: prefixes
    `D:\lightSheetsourcecode_twopath` and `D:\LightSheet\lightsheetsourcecode_twopath` (was only
    `D:\lightSheetsourcecode_twopath_multipower`).
- New `selfmade/initializeMicroManager.m`, `selfmade/reportHardwarePorts.m`: local functions of
  the reference script moved to files, code unchanged except: error if the MM folder / cfg is
  missing, the variable `matches` renamed `found` (is a function name since R2019b), comments.
- `config/configuration_11172026.cfg`: copy of the new PC's Micro-Manager config.
- Absolute paths in the repo: `.m` files: only the ones above. `.mlapp`: none that would stop the
  app (code folders are relative since 2026-11). `'D:\Data'` is the "no folder chosen" placeholder;
  `D:\Data` does not exist on the new PC. Save paint does not check for it -> new bug 6.1 #15
  (not fixed yet, needs a `.mlapp` edit). `uigetdir('Z:/')`: Z: exists on the new PC.
- Old app on the new PC (`app_for_lightsheet_V2_..._V5.mlapp`, changed today by someone else):
  compared with the first imported version (`aa7b95d`): only start-up `addpath` to the new folder,
  autofocus debug images saved again, a `drawnow` removed, 640 nm default power/exposure
  15 -> 10 / 100 -> 50. No Micro-Manager 2.0 change was needed in the app.
- MATLAB on the new PC: `C:\Program Files\MATLAB\R2019a` (DAQ + Instrument Control + IPT, MCC
  vendor operational, no Wavelet Toolbox -> `wentropy` missing) and `D:\MATLAB` = R2026b
  (only base MATLAB; `serial` "has been removed", `daq.createSession` absent). The code runs only
  in R2019a as it is; R2026b needs the toolboxes and a port of every `serial`/`visa`/DAQ call.
- Backup: `_archive/MMcodeOrcaV2/init_hardware_before_mm2_newpc.m`, `_archive/README_before_mm2_newpc.md`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_mm2_newpc.md`; reference script copied to
  `_archive/MMcodeOrcaV2/LightSheet_10x_11172026_RunAll3_reference.m` (`_archive/` created on this PC).
- Checks (R2019a on the new PC): checkcode `init_hardware.m` 0 -> 0, `initializeMicroManager.m` 0,
  `reportHardwarePorts.m` 1 (`serial` in a loop, as intended). All 27 `mmc.` methods used by the
  app and helpers exist in the MM 2.0 `MMCoreJ.jar` (class version 52 = Java 8, R2019a has Java
  1.8.0_181). `initializeMicroManager` with `MMConfig_demo.cfg`: loads, snaps a 512x512 image,
  current folder restored. Device labels in `configuration_11172026.cfg` = the ones the app uses.
  `reportHardwarePorts` was not run (it opens the laser ports).
- **Not tested on the microscope.** To check there (R2019a): run `init_hardware.m`, the port table
  should show 8 x Match; then start the app, Enable Camera, move stage and lenses.

---

## 2026-11-21: Live View keeps the keyboard focus while it is open

Request: while the Live View is open, it should be the current window by default (keys go there).

- `.mlapp`:
  - `EnableCamButtonPushed`: `focusLiveView(app)` after `magnify()` (the new Live View gets the focus).
  - `focusLiveView(app)` added as the first line of `ButtonPushed`, `Button_2/3/4Pushed` (stage
    arrows), `Button_5Pushed`, `Button_6Pushed` (close / away), `Updown/Inout/Leftright_stepDropDownValueChanged`,
    `saveButton_3Pushed`, `saveButton_4Pushed`, `savecheckpointsButtonPushed`. First line, so a
    warning box opened by the callback comes on top of the Live View. These callbacks are called
    elsewhere only by the key handlers (`stageKeyPress`, `runShortcut`, `saveAndNextTile`), not by imaging.
  - `focusLiveView`: returns at once while Paint is on and the Painting View is open (same place on
    the screen; the arrows then do Paint moves).
  - Not added to edit fields, tables, sliders, galvo / lens / other buttons (typing in a field must
    keep the focus). Imaging code and the 640 nm Analog mode untouched.
- Docs: `V5_app_guide.md` section 2.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_focus_default.mlapp`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_focus_default.md`.
- Checks (R2026b): 60/60 blocks + startup verbatim; only `code` spliced (`appData` identical);
  changed: the 13 callbacks above + editable section (`focusLiveView`); diff of `document.xml` =
  only the planned lines; checkcode 308 -> 308 (3 ALIGN moved); `minimumSupportedMATLABRelease`
  R2018a. Test of the new `focusLiveView` (code taken from the edited app, stand-in figures) 5/5:
  Live View open -> current figure; Paint on + Painting View open -> unchanged; Paint on but its
  window closed -> Live View; Live View closed / never opened -> nothing.
- **Not tested on the microscope.** To check there: Enable Camera, then press keys without
  clicking (Live View should have them); click Close to camera / save / a step drop-down in the
  main window, then press `J` at once: the stage moves. A warning box (e.g. save end below
  start) must still be visible on top.

---

## 2026-11-21: fix: keys did nothing in the Live View (magnify overwrote KeyPressFcn)

Request: tested on the microscope, the shortcut keys do not work.

- Cause: `EnableCamButtonPushed` set `app.f.KeyPressFcn = @(src, evt) stageKeyPress(app, evt)`
  and a few lines later called `magnify()`, which sets the figure's `KeyPressFcn` to its own
  `KeyPressCallback` (zoom keys). So no key (shortcut keys, and since 2026-11-09 also the arrow
  keys) reached `stageKeyPress` in the Live View, the window `focusLiveView` brings to the front.
  Checked in R2026b: after `magnify` the `KeyPressFcn` is `KeyPressCallback`.
- `.mlapp`: that one line in `EnableCamButtonPushed` now sets `app.f.WindowKeyPressFcn`
  (+ 2 comment lines). `magnify` does not touch `WindowKeyPressFcn`; its `KeyPressCallback`
  still runs (only acts while the mouse button is held, keys + - < >). Painting View unchanged
  (no magnify there). `stageKeyPress`, imaging code and the 640 nm Analog mode untouched.
- Docs: `V5_app_guide.md` section 2 (keyboard shortcuts), 6.2.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_liveview_keys.mlapp`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_liveview_keys.md`.
- Checks (R2026b): 60/60 blocks + startup verbatim; only `code` spliced (`appData` identical);
  only `EnableCamButtonPushed` changed; diff of `document.xml` = only the planned lines; checkcode
  308 -> 308 (3 ALIGN moved); `minimumSupportedMATLABRelease` R2018a; zip entry order kept.
  Property test: `WindowKeyPressFcn` set before `magnify(f)` is still the app handler after it.
  `WindowKeyPressFcn` exists for figures since R2007b (OK for R2019a).
- **Not tested on the microscope.** To check there: Enable Camera, click into the Live View, press
  `3`, `J`, `K`, `S`, `E` and an arrow key: the title shows the result and the stage moves. With the
  zoom/pan tool of the toolbar on the keys do nothing (MATLAB mode); switch it off.

---

## 2026-11-21: cleanup steps 1-2 (dead code removed; colorIndex / setLasers)

Request: do steps 1 and 2 of the restructuring plan; do not touch 640 nm.

- `.mlapp` (code 6276 -> 5843 lines):
  - Removed: 11 callbacks no control is bound to (`MoveandStitch_3DButtonPushed`,
    `movetileButtonPushed`, `save_checkpointButtonPushed`, `SaveImagetwopathButtonPushed`,
    `zstack_distanceumValueChanged`, `Rotation_stepDropDownValueChanged`, `Button_7Pushed`,
    `Button_8Pushed`, `UITable_afgCellEdit`, `save_DButtonPushed`, `SnapHistogramButtonPushed`;
    none is called anywhere), the four `move*` helpers (not called), commented-out code in
    `dynamic_focus`, `startupFcn`, wavelength, Enable Camera, stage buttons, AFG scan, Roll,
    Get Position, save offset (explanatory comments kept).
  - New private method `setLasers(app, idx)` (laser idx on, others off; 0 = all off; same
    commands and order as the 4 lines it replaces) and new `selfmade/colorIndex.m`
    ('488nm'..'730nm' -> 1..4, else 0). Used in `startupFcn`, `ShutterButtonValueChanged`,
    `LightwavelightValueChanged`, `EnableCamButtonPushed`, `saveoffsetfordifferentcolorButtonPushed`
    (4 copies -> 1) and the two all-off blocks at the end of `startimagealltilesButtonPushed`
    (after the tile loop, in the catch). Nothing else in imaging changed.
  - Untouched: the whole 640 nm block (identical, checked), SvAFG2, StopAnalog, the
    488/561/730 blocks.
- Docs: README (colorIndex.m), `V5_app_guide.md` sections 2, 5, 6.2, 7.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_cleanup.mlapp`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_cleanup.md`, `_archive/README_before_cleanup.md`.
- Checks (R2026b): 60/60 blocks + startup verbatim (59 callbacks); only `code` spliced (`appData`
  identical); every deleted comment range checked to contain only comments/blank lines; diff of
  `document.xml` = only the planned hunks; checkcode 376 -> 308 (the removed dead code; no new
  kind of message, 3 ALIGN moved); colorIndex 0 messages, ASCII; `minimumSupportedMATLABRelease`
  R2018a. Old-vs-new tests 18/18 (mock `SwitchOnOffObis` log): colorIndex = old mapping (char,
  string, None, ''), setLasers = old 4 lines for idx 0..4, save offset same result for all 5
  wavelengths.
- **Not tested on the microscope.** To check there: open the app once in App Designer (it
  opens, Code View has no red errors); change the wavelength (laser switches, None = all off);
  Enable Camera; save offset for one color; a short imaging run ends with all lasers off.

---

## 2026-11-21: review of the main app for redundancy (no code change)

Request: the main script is very long; look for redundancy and a restructuring plan.

- Read only; the plan was given in the chat (to be decided by Fengyi). Findings: 488/561/730
  blocks in `startimagealltilesButtonPushed` are copies (differ only in color index, filter
  position, power cap, name); Paint Up/Down/Left/Right are copies; four dead `move*` helpers;
  about 350 lines of commented-out code.
- New bug 14 in `V5_app_guide.md` 6.1 (only Paint Up sets the exposure to 40 ms).
- Backup: `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_refactor_review.md`.

---

## 2026-11-21: keyboard focus to the Live View after move to tile

Request: after a click in the tile table or the move-to-tile spinner the keys did nothing (the
control kept the focus); move the focus to the Live View automatically.

- `.mlapp`: new public method `focusLiveView` (`figure(app.f)` if the Live View is open; `focus()`
  is R2022a, not used). Called at the end of `movetotileSpinnerValueChanged` (only after the
  stage was moved, not on the warning-box paths), so also after a tile-table row (Move) and the
  `N` key; `selectTileFromTable` also calls it for Cancel and for a click on the current tile.
  Imaging code and the 640 nm Analog mode untouched.
- Docs: `V5_app_guide.md` section 2.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_focus_liveview.mlapp`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_focus_liveview.md`.
- Checks (R2026b): 71/71 blocks + startup verbatim; only `code` spliced in `appModel.mat`
  (`appData` identical); changed: `movetotileSpinnerValueChanged` + editable section; diff of
  `document.xml` = only the planned lines; checkcode 376 -> 376 (3 ALIGN moved);
  `minimumSupportedMATLABRelease` R2018a; zip entry order kept. Guard test: `app.f` = [] /
  closed figure -> nothing, open figure -> becomes the current figure.
- **Not tested on the microscope.** To check there: after choosing a tile in the table / spinner,
  press J/K at once without clicking: the stage moves.

---

## 2026-11-21: shortcut keys shown on the buttons; review of the 2026-11-20 shortcut change

Request: review yesterday's shortcut keys; show the key on the matching button (otherwise
forgotten).

- `selfmade/shortcutKeys.m`: 4th output `map` (the key table); keys unchanged.
- `selfmade/applyLayout.m`: new section at the end of the layout writes the key from the table on
  the buttons: `Button_5` "Close to camera / [J]", `Button_6` "Away from camera / [K]" (two lines),
  `saveButton_3` / `saveButton_4` "save [S]" / "save [E]" (55 -> 72 px wide),
  `savecheckpointsButton` "save checkpoints [N]" (130 -> 160 px, tooltip: then next tile;
  skip tiles moved 30 px right), depth step label "Depth 1-6" (label and drop-down tooltip
  "1=1mm 2=500um ..."). Local function `keyOf`. A key removed from the table leaves the
  button text as before. Tooltip: R2018b, OK for R2019a.
- `.mlapp` not changed. Review of the 2026-11-20 code: no bug found in `stageKeyPress` /
  `runShortcut` / `saveAndNextTile` / `showKeyStatus`; usage notes: after a click in the tile
  table or the move-to-tile spinner the keyboard focus stays there and the keys do nothing until
  an empty spot (or the Live View) is clicked; a warning msgbox (e.g. E below start) takes the
  focus too; numpad digits are not mapped.
- Docs: `V5_app_guide.md` section 2.
- Backup: `_archive/MMcodeOrcaV2/selfmade/{applyLayout,shortcutKeys}_before_key_labels.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_key_labels.md`.
- Checks (R2026b): checkcode applyLayout / shortcutKeys 0 messages; files ASCII. Layout demo
  (createComponents of the app on a stand-in object, no hardware, then applyLayout): texts as
  above, screenshot: all labels fit, nothing overlaps.
- **Not tested on the microscope.**

---

## 2026-11-20: shortcut keys for tile start/end (J/K depth, 1-6 step, S/E save, N save + next tile)

Request: samples often have 30+ tiles with different z lengths; finding start/end of every tile
by clicking is very tiring. Bind depth move, depth step, save start/end and save checkpoints to
keys, left and right hand together, and save + move to the next tile with one key. Workflow:
new tile -> step 1 mm -> towards camera -> 50-200 um near the edge -> save start -> 1 mm ->
away -> fine search -> save end -> save checkpoints.

- New `selfmade/shortcutKeys.m`: key table (left hand `1`..`6` = depth step 1 mm, 500, 200, 100,
  50, 10 um, `S` save start, `E` save end; right hand `J` close to camera, `K` away from camera,
  `N` save checkpoints + next tile), hint lines for panel 2, depth step after `N` (1 mm).
  Keys can be changed there without editing the app.
- `.mlapp`:
  - `stageKeyPress`: plain keys from `shortcutKeys` go to the new `runShortcut` (same busy flag:
    keys pressed during an action are dropped; same focus / modifier / imaging checks as the
    arrows). Arrow keys unchanged.
  - New public methods `runShortcut` (calls `Inout_stepDropDownValueChanged`, `Button_5Pushed`
    (with the Min Z check first, to report it), `Button_6Pushed`, `saveButton_3Pushed`,
    `saveButton_4Pushed`), `saveAndNextTile` (refuses unless start and end were saved on this
    tile; `savecheckpointsButtonPushed`; then spinner + 1 and `movetotileSpinnerValueChanged`;
    depth step 1 mm), `showKeyStatus` (Live View title, status label, command window).
  - Properties: private `startSavedTile`, `endSavedTile`, `checkpointSavedTile`; public
    `KeyStatusLabel`.
  - One line added at the end of `saveButton_3Pushed`, `saveButton_4Pushed` (tile of the last
    save) and `savecheckpointsButtonPushed` (the save worked); `createscanpatterncenterButtonPushed`
    and `importTiles` reset `startSavedTile` / `endSavedTile`; `UIFigureKeyPress` comment only.
    Imaging code and the 640 nm Analog mode untouched.
- `selfmade/applyLayout.m`: key list (3 lines) at the bottom of panel 2; status line
  `app.KeyStatusLabel` under save checkpoints in panel 3; focus buttons, info label and tile table
  moved down 26 px (table 26 px shorter).
- Docs: `V5_app_guide.md` section 2 (shortcut table), README file list.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_shortcut_keys.mlapp`,
  `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_shortcut_keys.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_shortcut_keys.md`,
  `_archive/README_before_shortcut_keys.md`.
- Checks (R2026b): 71/71 blocks + startup verbatim; only `code` replaced in `appModel.mat`
  (`appData` identical); diff of `document.xml` = only the planned lines; checkcode 376 -> 376
  (3 ALIGN moved); applyLayout / shortcutKeys 0 messages; `minimumSupportedMATLABRelease` R2018a.
  Mock test (stage mock, 3 tiles, key events) 26/26: steps 1/4/5/3/6, J/K move Y by the step,
  S/E save, N refused without S/E (also on the next tile, where the old values are still in the
  fields) and with only S, N saves the tile and moves to the next one with step 1 mm, E below
  start not saved, Min Z blocks J, Shift/edit-field focus/unmapped key/imaging ignored, N on the
  last tile saves and stays, up arrow still X - step. Screenshot: both labels fit.
- **Not tested on the microscope.** To check there: the keys work in the Live View while it runs
  (the title shows the result); `J` really moves towards the camera; `N` moves to the next tile;
  number keys on the number row (not the numpad) change the step.

---

## 2026-11-20: Focus editor follows tile / wavelength; click a tile-table row to go to that tile

Request: the Focus editor works on the current tile (move to tile) and wavelength, but did not
redraw when they changed (actions then refused with "moved to tile N"); make it follow, and let a
click on a row of the tile table select that tile.

- `.mlapp`: `movetotileSpinnerValueChanged` and `LightwavelightValueChanged`: first line
  `editorRefresh = onCleanup(@() focusEditor(app, 'refresh'))`, so the editor (if open) redraws after
  every return path; the rest of both callbacks unchanged. New public method
  `selectTileFromTable(app, event)`: ignores clicks on the current tile and during imaging; asks
  "Move the stage to tile N?" (`uiconfirm`, R2017b+); on Move sets the spinner and calls
  `movetotileSpinnerValueChanged` (same checks and stage move as the spinner).
- `selfmade/applyLayout.m`: tile table `CellSelectionCallback` -> `selectTileFromTable`.
- Docs: `V5_app_guide.md` section 2.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_tile_pick.mlapp`,
  `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_tile_pick.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_tile_pick.md`.
- Checks (R2026b): 71/71 blocks + startup verbatim; only `code` spliced; only the 2 callbacks and the
  editable section changed; checkcode 376 -> 376; applyLayout 0 messages. Mock test 9/9: row click +
  Move -> spinner, stage at the tile, editor shows it; Cancel / current tile / imaging -> nothing;
  spinner change and wavelength change (488, None) -> editor title follows.
- **Not tested on the microscope.** To check there: clicking a row asks and moves the stage like
  move to tile; the open Focus editor switches tile / highlighted color at once.

---

## 2026-11-20: layout v2 (settings panel on top, panel 3 full height, transposed tables)

Request: merge the top bar and panel 4 into one larger settings panel, as wide as panels 1 and 2
only; panel 1 narrower: transpose the two tables (taller), narrower lens buttons, galvo X/Y buttons
and step below each slider; panel 2: the three steps together below the arrows and depth buttons,
more prominent depth buttons, Paint buttons in a column; panel 3 full height and as wide as possible
(many tiles).

- `selfmade/applyLayout.m` rewritten (same components, only Parent/Position/display properties):
  settings panel [5 610 515 345] (directory; wavelength/power/filter, exposure/contrast/AFG, Enable /
  Disable Camera; path/shutter/save image/autofocus; colors (check boxes now "488".."730") with power
  and exposure, z step, AF step, Mode 640; HDR powers table, SvAFG2, StopAnalog, Reset, start);
  panel 1 [5 5 255 600]; panel 2 [265 5 255 600]; panel 3 [525 5 430 950] with the tile table
  412 px wide. Panel 2: arrow cross, depth buttons 118x44 bold, orange (close) / purple (away), the
  three step drop-downs stacked, Paint / Center / Save paint in a column, stage position, Min Z,
  tile grid; green-lamp text shortened. Some labels shortened (Ext step, Obj step, Path, z step (um),
  AF step (um), Mode 640, HDR label).
- Tables: `UITable_path` 4x1 (rows GalvoX/GalvoY/Excitation/Detection). Offset table: new
  `OffsetView` (rows GalvoX/GalvoY/Det/Ext, columns 488..730, editable); `UITable_offset` hidden but
  unchanged as the data source (40 reads in the code untouched).
- `.mlapp`: property `OffsetView`; `refreshPathMotorTable` fills a 4x1 column; new public methods
  `refreshOffsetView`, `offsetViewEdit` (writes `app.state_offset.(item)(color)` and
  `UITable_offset.Data`, invalid input ignored); `UITable_pathCellEdit` uses `event.Indices(1)`;
  `startupFcn`: path table ColumnName {'Path 1'} + RowName, ColumnEditable true, and
  `refreshOffsetView` after the offset data is set; `saveoffsetfordifferentcolorButtonPushed`:
  `refreshOffsetView` at the end. Imaging code unchanged.
- `selfmade/focusEditor.m`: window 420 x 280 over the lower part of panel 3 (was 950 x 200 over
  panel 4), buttons in 4 rows, info text 2 lines.
- Docs: `V5_app_guide.md` sections 2 (layout, save offset).
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_layout_v2.mlapp`,
  `_archive/MMcodeOrcaV2/selfmade/{applyLayout,focusEditor}_before_layout_v2.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_layout_v2.md`.
- Checks (R2026b): 71/71 blocks + startup verbatim; only `code` spliced; checkcode 376 -> 376 (3
  ALIGN moved); applyLayout / focusEditor 0 messages. Screenshots of the window and the Focus editor
  (layout demo without hardware): nothing overlaps or is cut off. Mock tests: offset view =
  transposed data; editing Det/561 and GalvoX/730 updates state_offset, the hidden table and the
  view, and `tileFocus` uses the new default; invalid input ignored; path table 4x1, rows 1/3/4 set
  galvo X / move the excitation / detection lens. Step 2 test re-run (Focus editor, 3 imaging runs):
  29/29 passed.
- **Not tested on the microscope.** To check there: the window fits the screen; editing the offset
  table and "save offset for different color" update the values; editing the path table moves the
  right lens / galvo.

---

## 2026-11-20: one set of stage arrows (Paint merged); depth buttons "Close to / Away from camera"

Request: Paint Up/Down/Left/Right and the stage arrows do the same moves; keep one set. Paint on +
step < 40 um: message, no move (as before). Hide the Paint direction buttons. Arrows in the middle of
panel 2 and larger. Depth buttons below the arrows, labelled by the sample's movement relative to
the camera; in panel 3 replace "Deep"/"Surface" accordingly.

- Read from the code: Paint Up/Down/Left/Right = the same axis, direction and step as the stage
  ⏫ (`ButtonPushed`, X -), ⏬ (`Button_4Pushed`, X +), ⏪ (`Button_3Pushed`, Z +), ⏩
  (`Button_2Pushed`, Z -), plus snap + add to the Paint canvas, and they need step >= 40 um. The arrow
  keys already used the Paint versions when Paint is on (2026-11-09). Depth: ⍟ (`Button_5Pushed`)
  = Y - step, limited by Min Z "to prevent hitting lens" = towards the camera; ⌾ (`Button_6Pushed`)
  = Y + step = away. Tile start = smaller Y = close to the camera (was labelled "Deep").
- `.mlapp`: new method `paintMoveInstead(app, paintFcn, event)` (after `stageKeyPress`): if Paint
  is on and its window is valid, make it the current figure and run the Paint move; the 4 stage
  arrow callbacks call it first and return if it ran. Otherwise unchanged (green lamp check etc.).
- `selfmade/applyLayout.m`: panel 2: arrow cross centred, buttons 60x46 (font 18); step drop-downs
  in the corners ("Up/Down step", "Left/Right step", "Depth step"); depth buttons below, 138x34,
  text "Close to camera" / "Away from camera"; Paint panel one row (Paint, Center, Save paint), its
  Up/Down/Left/Right `Visible = 'off'`; rows below moved up. Panel 3: red labels "Close to camera"
  (start) and "Away from camera" (end), field labels "start" / "end".
- `selfmade/focusEditor.m`: comments only (start = close to camera).
- Docs: `V5_app_guide.md` section 2.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_paint_merge.mlapp`,
  `_archive/MMcodeOrcaV2/selfmade/{applyLayout,focusEditor}_before_paint_merge.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_paint_merge.md`.
- Checks (R2026b): 71/71 blocks verbatim; only `code` spliced; only the 4 callbacks and the editable
  section changed; checkcode 380 -> 376 (INUSD -4: `event` now used; 3 ALIGN moved);
  applyLayout/focusEditor 0 messages. Mock test (stage mock): Paint off -> X-10, X+10, Z+20, Z-20;
  Paint on, step < 40 -> 4x "choose a bigger step size", no move, Paint window current figure; Paint
  on but window closed -> normal move; green lamp blocks; Paint direction buttons hidden. Screenshot:
  panels 2 and 3 fit. Not tested: a full Paint move (needs the camera; the Paint code is unchanged).
- **Not tested on the microscope.** To check there: with Paint off the arrows move the stage as
  before; with Paint on they add images to the Paint view in the same directions as the old Paint
  buttons; "Close to camera" really moves the sample towards the detection objective.

---

## 2026-11-20: Tile States box hidden; unsaved tiles show "none" in the tile table

Request: with the tile (focus) table, the Tile States box is not needed; unsaved tiles should show
"none" as start/end, saved ones their numbers.

- `selfmade/applyLayout.m`: `TileStatesTextArea` and its label `Visible = 'off'` (not removed: start
  image all tiles still checks that its first line ends with "Yes"); panel 3 rows moved up: Set tile
  focus / Tile focus = default, then Focus editor, the info label, and a taller tile table.
- `selfmade/tileTableData.m`: Start/End of an unsaved tile = `none` (was `---`).
- `.mlapp` unchanged. Docs: `V5_app_guide.md` section 2.
- Lost from view: the "min start / max end" line and the list of unsaved tiles (the table shows
  unsaved tiles as `none`).
- Backup: `_archive/MMcodeOrcaV2/selfmade/{applyLayout,tileTableData}_before_hide_tilestates.m`,
  `_archive/docs/{PROGRESS_LOG,V5_app_guide}_before_hide_tilestates.md`.
- Checks: checkcode 0 messages for both files; layout demo (app class from the installed .mlapp,
  startup replaced by applyLayout, R2026b): Tile States hidden, buttons and table fit in panel 3,
  unsaved tile shows none/none.
- **Not tested on the microscope.**

---

## 2026-11-20: per-tile focus (step 2): depth segments, Focus editor window

Request: step 2 of the per-tile focus (see "per-tile focus (step 1)" below): inside one tile, set
"start -> point" or "point -> end" to a new focus; the stage may wait while the lens moves; a bar
view in a separate small window. Fengyi (2026-11-20): "Whole tile" (and Set tile focus) removes
that color's segments; the window may cover panel 4. Later settings overwrite earlier ones (agreed).

- New `selfmade/focusEditor.m`: classic figure (R2019a-safe clicks), Tag `LightSheetFocusEditor`,
  `HandleVisibility` callback, at `[6 47 950 200]` over panel 4. Shows the current tile of the main
  window (start/end must be saved; skipped / unsaved / no scan pattern -> reason in the title).
  One bar per color, start (left) .. end: grey default, blue tile focus, orange segment, value
  labels; blue line = point, dashed = stage depth (read when redrawn); current wavelength row
  highlighted. Point: click a bar, type it (outside -> nearest end), or Use stage depth (rounded to
  1 um). Buttons: start -> point / point -> end with the current lens (read with `readLensPos`, motor
  table updated) or with Default; Whole tile (= `setTileFocus`); Move stage here (Y only); Lens to
  focus here; Undo last (snapshots of this window, lost when it closes); Refresh. Every action first
  checks: not imaging (`isImaging`), the main window still on the same tile (else redraw + message),
  wavelength chosen, point picked. Messages in an info line and in the log.
- New `selfmade/tileFocusOps.m` (field `focus_ops`, rows `[k from to focus]`, half-open
  `from <= y < to`, `-Inf`/`Inf` = start/end side, focus NaN = default), `focusAtDepth.m` (last
  segment containing y > tile focus > default), `focusSegments.m` (merged parts over start..end).
- `tileTableData.m`: `N seg` when a color has more than one part. `focusSheetRows.m`: 10_Focus has one
  row per part, Source = segment / tile / default. `writeTileList.m` / `readTileList.m`: sheet
  `FocusSegments` (Tile, Color_nm, From_um, To_um, DetLens_mm; empty = start / end / default),
  optional when reading. `applyLayout.m`: "Focus editor" button right of the Tile States label.
- `.mlapp` (`appModel.mat` + `document.xml`; re-unzipped from the current file, which has the
  imaging-freeze edit of the other session):
  - `tileFocus(app, ti, k, y)`: optional depth -> `focusAtDepth`. `setTileFocus` / `clearTileFocus`:
    also remove color k's segments. `refreshTileTable` also redraws the Focus editor if open. New
    public `isImaging` (returns `imagingBusy`).
  - `createscanpatterncenterButtonPushed`: `focus_ops = zeros(0,4)` per tile.
  - `startimagealltilesButtonPushed`, each color: `det_current = tileFocus(app, tile_index, k,
    positions(1))` at the start of the tile; new step "3b" in the layer loop (after the file name,
    before the autofocus / Serial-Analog branch): `det_target = tileFocus(..., positions(i))`; if it
    differs from `det_current` by > 1e-6 mm: `1PA`, `readLensPos`, `det_current = det_target`, log
    line. The periodic autofocus uses `det_current` (centre and reset position). The 640 nm Analog
    code itself is unchanged; step 3b runs before its branch, so Analog uses the segments too.
- Docs: README file list; `V5_app_guide.md` sections 2 and 3.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_focus_segments.mlapp`,
  `_archive/MMcodeOrcaV2/selfmade/{applyLayout,writeTileList,readTileList,tileTableData,focusSheetRows}_before_focus_segments.m`,
  `_archive/docs/PROGRESS_LOG_before_focus_segments.md`, `_archive/docs/V5_app_guide_before_focus_segments.md`,
  `_archive/README_before_focus_segments.md`.
- Checks (R2026b, F:\MATLAB; no R2019a on this PC): 71/71 code blocks + startup verbatim in
  `document.xml`; full `load` of `appModel.mat`; only `code` spliced (other elements byte-identical);
  only `document.xml` and `appModel.mat` changed in the zip, entry order kept;
  `minimumSupportedMATLABRelease` R2018a. checkcode 386 -> 380 (ADPROP -6, 3 ALIGN moved, nothing
  new); new/changed `selfmade` files 0 messages (writeTileList: the 2 old datestr/now notes).
  Mock test (real class from `document.xml`; lens, stage, camera, lasers, DAQ, AFG and `imwrite`
  replaced by logging mocks), 29/29 passed:
  - Focus editor: title for skipped tile; one window only; Whole tile; point -> end / start -> point
    with lens and default; undo; other color unaffected; Lens to focus here (default and segment);
    Move stage here; Use stage depth; typed point outside; tile changed -> nothing set; locked while
    imaging; Set tile focus removes the color's segments; 10_Focus rows per part; export/load keeps
    segments, file without FocusSegments loads.
  - `startimagealltilesButtonPushed` run end to end (3 tiles + 1 skipped, z step 50 um): 488 + 640
    Serial without autofocus, with Tenengrad autofocus every 5 layers, and 640 Analog: no imaging
    error; at every saved image / Analog sequence the detection lens was at the focus of that depth
    (68/68 each; with autofocus every camera frame within +-0.06 mm of it); lens moves without
    autofocus = 1 per tile/color plus 1 per segment change; imaging_params has 10_Focus and
    FocusSegments. Not tested: a real mouse click on a bar (MATLAB does not allow setting the click
    position in a script; the same code path as a typed point is tested), the Entropy autofocus
    (needs more camera mocks; unchanged code).
- **Not tested on the microscope.** To check there: Focus editor opens over panel 4 and shows the
  current tile; clicking a bar sets the point; start -> point / point -> end store the Obj position
  and the bars and tile table update; imaging moves the detection lens at segment borders (log line
  "Focus segment: detection lens -> ...") and waits; 640 nm Analog images use the segment focus;
  10_Focus lists the segments.

---

## 2026-11-20: main window frozen during "start image all tiles"

Request: once imaging starts, freeze the GUI so that nobody can click something and spoil the run.
Fengyi: the lens arrows only need to work for manual adjustment outside imaging; during imaging the
focus is set by the program (per-color offsets, autofocus, per-tile focus).

- `.mlapp` (`appModel.mat` + `document.xml`), applied on top of the per-tile focus version below
  (11:47; that session finished first, then this edit was re-applied to its file):
  - Property `imagingBusy = false` (after `keyMoveBusy`).
  - New public methods `freezeGui(app)` and `unfreezeGui(app, frozen)` (after `lensButtonsOn`).
    `freezeGui`: `findall(app.UIFigure)`, every object with an `Enable` property that is `'on'` is
    set to `'off'` and remembered; `UIFigure.CloseRequestFcn` replaced by a `uialert`
    ("Imaging is running. Press Cancel in the progress window first."); `imagingBusy = true`.
    `unfreezeGui`: `drawnow` (queued arrow keys are dropped while `imagingBusy` is still true), the
    remembered controls back to `'on'`, the old `CloseRequestFcn` back, `imagingBusy = false`.
  - `startimagealltilesButtonPushed`: 4 lines right after the "All tiles are skipped" check
    (all early `return`s are before it): `frozenGui = freezeGui(app);
    guiCleanup = onCleanup(@() unfreezeGui(app, frozenGui));`, so the window is restored at the
    normal end, after Cancel and after an error. Nothing else in the function changed; the 640 nm
    Analog code is untouched.
  - `stageKeyPress`: returns at once while `imagingBusy` (arrow keys also from Live View / Paint).
  - The progress window (`app.waitbar`, `uiprogressdlg` with Cancel) is a separate `uifigure`
    created after the freeze, so Cancel still works. The tile focus buttons and tile table are
    greyed out too (agreed with the tile-focus session).
- Edited with R2026b by script; `code` element spliced into the original `appModel.mat`
  (`components`, `appData`, subsystem byte-identical); re-zipped with .NET in the original order.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_imaging_freeze.mlapp` (= the per-tile
  focus version, 324167 bytes), `_archive/docs/PROGRESS_LOG_before_imaging_freeze.md`,
  `_archive/docs/V5_app_guide_before_imaging_freeze.md`.
- Checks: 71/71 code blocks and the startup block verbatim in `document.xml`; full `load` of
  `appModel.mat` works; unzipped `.mlapp` identical to the edited files; checkcode R2026b 386 -> 386
  (only 3 ALIGN notices moved); `minimumSupportedMATLABRelease` R2018a. Functions used (`findall`,
  `isprop`, `arrayfun`, `uialert`, `onCleanup`) exist in R2019a; checkcode R2019a not run (no R2019a
  on this PC). Mock test in R2026b (the same two methods in a class with a visible `uifigure` of
  304 controls, one already disabled): all off during the run, × does not close the window, all
  restored after a normal end and after an error, the disabled one stays off.
- **Not tested on the microscope.** To check there: after pressing start image all tiles the whole
  main window is grey; arrow keys do nothing; × shows the message; Cancel in the progress window
  stops the run and the window becomes usable again; after a normal end (and after an imaging
  error) every control works again (lens ◀ ▶, stage arrows, tables, Set tile focus).

---

## 2026-11-20: per-tile focus (step 1): Set tile focus, tile table, 10_Focus sheet

Request: each color has one fixed focus (offset table); on cracked samples it fails on some tiles.
Fengyi wants: a default per color (as now); after create scan pattern, a focus per tile and color;
later (step 2) depth segments inside a tile ("start -> point" or "point -> end" gets a new focus,
no interpolation; the stage may wait while the lens moves), with a bar view in a separate small
window. Only the detection (Obj) lens is set per tile (Fengyi: Obj alone is enough to rescue a
tile). The focus must show in the window (not only the command window) and be written to the
parameter xlsx. 640 nm: allowed to change the lens target, Analog logic unchanged, and Analog must
use the tile focus (Fengyi, 2026-11-20). Controls may be created in code (Fengyi, 2026-11-20).
Later segments overwrite earlier ones (agreed for step 2). The three empty first sheets of the xlsx
on the microscope PC: caused by MATLAB R2019 when writing a new xlsx (R2026b does not do it);
Fengyi: leave it.

- `.mlapp` (`appModel.mat` + `document.xml`):
  - Editable section: public properties `TileTable`, `TileFocusInfo`; new public methods after
    `skippedTiles`: `tileFocus(app, ti, k)` (tile focus if set, else `Detectionlens(k)`),
    `tileFocusTarget`, `setTileFocus` (reads the detection lens with `readLensPos`, updates the
    motor table, stores `checkpoints_multipletile(t).tile_focus(k)`), `clearTileFocus` (NaN = default,
    lens not moved), `showTileFocusInfo` (label + log), `refreshTileTable`. Messages if there is no
    scan pattern, no current tile, no wavelength, or the tile is skipped.
  - `updateTileStatus`: with the table present, Tile States shows only its 3 status lines (line 1
    still ends with "Yes" for the imaging check); then `refreshTileTable`. Without the table (no
    `applyLayout`) the old text list is kept.
  - `dynamic_focus(app, channel, center)`: optional 3rd argument = search centre (and fall-back).
  - `importTiles`: `refreshTileTable` before the final message.
  - `createscanpatterncenterButtonPushed`: `tile_focus = NaN(1,4)` for every tile; table refresh.
    `ResetImagingButtonPushed`: table refresh after the tiles are cleared.
  - `startimagealltilesButtonPushed`: all 9 `UITable_offset.Data.Detectionlens(k)` -> `tileFocus(app,
    tile_index, k)` (start of tile, before each periodic autofocus; 640 nm: start of tile and both
    autofocus branches, Serial and Analog's temporary Serial); the 5 `dynamic_focus` calls get
    `tileFocus(...)` as centre; after each of the 4 start-of-tile lens moves `readLensPos(sDetLens)`
    waits until the detection lens has stopped. New sheet `10_Focus` (after `9_Skipped_Grid`). The
    640 nm Analog code itself (laser AM switching, AFG sequence, power x exposure loop) is unchanged.
- `selfmade/applyLayout.m`: panel 3: Tile States 100 px high; buttons "Set tile focus" and "Tile
  focus = default", a label with the last action, and the table (#, Start, End, 488, 561, 640, 730).
- New `selfmade/tileFocusOf.m`, `tileTableData.m`, `focusSheetRows.m` (R2019a functions only).
- `selfmade/writeTileList.m` / `readTileList.m`: columns Focus488_mm .. Focus730_mm (written for all
  tiles, also unsaved ones); old files without them load with every tile on default.
- Docs: README file list; `V5_app_guide.md` sections 2, 3, 4.
- Edited with R2026b (F:\MATLAB) by script; `code` spliced into the original `appModel.mat` (as in
  the entry below): `components`, `appData` and the subsystem are byte-identical, only `code` and the
  header offset changed. Re-zipped in the original entry order; only `document.xml` and
  `appModel.mat` differ from before.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_tile_focus.mlapp`,
  `_archive/MMcodeOrcaV2/selfmade/{applyLayout,writeTileList,readTileList}_before_tile_focus.m`,
  `_archive/docs/PROGRESS_LOG_before_tile_focus.md`, `_archive/docs/V5_app_guide_before_tile_focus.md`.
- Checks: 71/71 code blocks and the startup block verbatim in `document.xml`; full `load` of
  `appModel.mat` works; only the 3 callbacks above and the editable section changed. checkcode R2026b
  363 -> 386: +23 ADPROP (the imaging loop's local `tile_index` has the name of a property, as in the
  existing code), 3 ALIGN notices moved, nothing else. New and changed `selfmade` files: 0 messages
  (writeTileList: the 2 old `datestr`/`now` notes). `minimumSupportedMATLABRelease` R2018a.
  No R2019a on this PC: checkcode R2019a not run; only R2019a functions used (`uitable`/`uilabel`/
  `uibutton` in a uifigure, `writecell`, `readcell`, `isvalid`, `sprintf`).
  Mock test in R2026b (the real class from `document.xml`, startup replaced by `applyLayout`;
  lens, stage and dialogs mocked), 29/29 passed: messages without scan pattern / tile / wavelength /
  on a skipped tile; set and clear per tile and color; table, label and motor table update;
  `tileFocus` returns tile value or default; focus kept after save checkpoints; Tile States 3 lines
  ending in "Yes"; `scanpattern.mat` has `tile_focus`; 10_Focus rows (skipped tile absent) written
  and read back; export/load tiles keeps the focus, an old file loads as default; `dynamic_focus`
  with centre 1.2345 moves only within 1.2345 +- 0.06 mm (Tenengrad), without centre around the
  default; Reset Imaging empties the table. Screenshot: table and buttons fit in panel 3.
  Found and fixed during the test: Set tile focus before any tile was saved errored in
  `updateTileStatus` (no `saved` field yet); now only the table is refreshed in that case.
  The imaging loop itself was not run (needs the hardware).
- **Not tested on the microscope.** To check there: start-up shows the new buttons and table in
  panel 3; after create scan pattern the table lists all tiles as `default`; Set tile focus on a
  tile after adjusting Obj shows the value in the table and label; imaging (incl. 640 nm Serial and
  Analog) moves the detection lens to the tile's value (command window / log) and 10_Focus lists it;
  autofocus searches around it.
- **TODO (step 2) done 2026-11-20 (entry above):** depth segments inside a tile ("start -> point" / "point -> end", later
  ones overwrite earlier ones), a separate small Focus editor window with one bar per color, and the
  lens move per segment during imaging.

---

## 2026-11-20: lens buttons disabled during the move; left/right shown as arrows

Request: Fengyi saw the excitation/detection lens left/right buttons sometimes go the other way
(right making the value smaller, left larger). Investigation: the code has always sent
left = `1PR+step`, right = `1PR-step` (same in the first commit `c2b7c76`), so the motor direction
does not change in the code. Likely causes: on the old code (D:, not yet updated) the position read
after a click could be a stale serial reply, one or more steps behind, which looks reversed after a
change of direction (fixed in this copy on 2026-11-03 by `readLensPos`); and clicks during a move ran
inside the running callback, so moves overlapped (also with wavelength change / autofocus moving the
same lens). Asked for: disable the buttons during the move, and show arrows instead of left/right.

- `.mlapp` (`appModel.mat` + `document.xml`):
  - `leftButtonExtPushed`, `rightButtonExtPushed`, `leftButtonObjPushed`, `rightButtonObjPushed`:
    at the start, return at once if the lens's buttons are already off (a click queued before
    they went off); otherwise set both buttons of that lens to `Enable = 'off'`, `drawnow`, and
    `onCleanup(@() lensButtonsOn(app, btns))`. The move and position read are unchanged.
  - New public method `lensButtonsOn(app, btns)` (editable section, before
    `refreshPathMotorTable`): `drawnow; pause(0.1); drawnow` (queued clicks run while the buttons
    are still off and return), then `Enable = 'on'`. Runs also after an error; does nothing if
    the window was closed during the move.
  - Ext and Obj are separate motors: Ext buttons stay usable while the detection lens moves and
    vice versa. Wavelength change, autofocus and the path table do not disable these buttons
    (Fengyi, 2026-11-20: keep it so; the arrows only need to work for manual adjustment outside
    imaging; during imaging the lenses must follow the per-color offsets / autofocus, and later
    per-tile focus). Note for that future code: move the lenses with `1PA` + `readLensPos`, not
    by calling the button callbacks (they return at once while the buttons are disabled).
- `selfmade/applyLayout.m`: `leftButtonExt/Obj.Text = char(9664)` (◀), `rightButtonExt/Obj.Text =
  char(9654)` (▶), like the galvo buttons. Direction unchanged: ◀ = position up, ▶ = position down
  (note: for the galvo buttons ◀ is minus). Design View still shows left/right. Fengyi
  (2026-11-20): keep this direction, do not swap the lens arrows to match the galvo buttons.
- `startimagealltilesButtonPushed` and the 640 nm Analog code are unchanged.
- Edited with R2026b (F:\MATLAB) by script (`load(...,'code')`, `save -append`). R2026b `-append`
  re-encodes the subsystem (object data) even for unchanged code, so the new `code` element was
  spliced into the original `appModel.mat`: `components`, `appData` and subsystem bytes are
  identical to before, only `code` and the subsystem offset in the header changed. Re-zipped with
  .NET in the original entry order.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_lens_arrows.mlapp`,
  `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_lens_arrows.m`,
  `_archive/docs/PROGRESS_LOG_before_lens_arrows.md`, `_archive/docs/V5_app_guide_before_lens_arrows.md`.
- Checks: 71/71 code blocks (editable section + callbacks) and the startup block verbatim in
  `document.xml`; full `load` of the new `appModel.mat` works; unzipped `.mlapp` identical to the
  edited files; checkcode R2026b 363 -> 363 (only 3 ALIGN notices moved); `applyLayout.m` 0
  messages, ASCII; `minimumSupportedMATLABRelease` R2018a. No R2019a on this PC, so checkcode
  R2019a was not run (functions used: `onCleanup`, `isvalid`, `strcmp(char(...))`, all R2019a).
  Mock test in R2026b (same code in a class with a uifigure, 1 s "move"): both buttons off during
  the move and on afterwards; a call while off does not move; a call interrupting the move
  (timer during the `pause`) does not move; after an error in the move both buttons are on again.
  Real mouse clicks on a disabled button were not tested here.
- **Not tested on the microscope.** To check there: the lens buttons show ◀ ▶; ◀ makes the
  Excitation/Detection value larger, ▶ smaller, as before; during a move both buttons of that lens
  are grey and clicking them does nothing; after the move they work again; with a large Ext step
  (0.1 mm) the buttons stay grey until the motor has stopped.

---

## 2026-11-09: arrow keys move the stage; keys pressed during a move are dropped

Request: move the stage with the keyboard instead of clicking the arrow buttons. No auto-repeat:
a key pressed while the stage is moving must do nothing (not be queued).

- `.mlapp` (`appModel.mat` + `document.xml`):
  - Editable section: property `keyMoveBusy = false`; public methods `stageKeyPress(app, event)`
    and `keyMoveDone(app)` (after `galvoStep`). `↑`/`↓`/`←`/`→` call `ButtonPushed`,
    `Button_4Pushed`, `Button_3Pushed`, `Button_2Pushed` (⏫⏬⏪⏩); if `PaintButton` is on and
    `app.paint` is valid, `Up/Down/Left/RightButtonPushed` instead (with
    `set(groot,'CurrentFigure',app.paint)` first, so the Paint image goes into the Paint
    window). Ignored: other keys, Shift/Ctrl/Alt, and focus (`event.Source`) on an edit field,
    numeric field, drop-down, spinner, slider, list box, text area, table, check box, radio /
    toggle button or knob. While a move runs `keyMoveBusy` is true; `keyMoveDone` (via
    `onCleanup`, so also after an error) runs `drawnow; pause(0.1); drawnow` before clearing
    it, so the keys queued during the move are run and dropped. Depth (Y) has no key.
  - `UIFigureKeyPress`: the commented-out old shortcuts (off since 2026-11-03) replaced by
    `stageKeyPress(app, event)`. The old keys stay off.
  - `PaintButtonValueChanged` and `EnableCamButtonPushed`: the Painting View and the Live View
    get `KeyPressFcn = @(src, evt) stageKeyPress(app, evt)`, so the keys also work there.
  - The move callbacks themselves, `startimagealltilesButtonPushed` and the 640 nm Analog code
    are unchanged. Mouse clicks are unchanged (a click during a key move is not blocked).
- Docs: `V5_app_guide.md` section 2 shortcut list rewritten (it still listed the old keys,
  which have not worked since 2026-11-03); section 6.2 row for `UIFigureKeyPress` updated.
- Edited with R2019a by script (`load(...,'code')`, `save -append`); re-zipped with .NET in the
  original entry order.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_arrow_keys.mlapp`,
  `_archive/docs/PROGRESS_LOG_before_arrow_keys.md`, `_archive/docs/V5_app_guide_before_arrow_keys.md`.
- Checks: 71/71 code blocks (editable section + callbacks) and the startup block verbatim in
  `document.xml`; unzipped `.mlapp` identical to the edited files; checkcode R2019a 346 -> 344
  (the two INUSD messages of the empty `UIFigureKeyPress` gone; 3 ALIGN notices moved; nothing
  new); class loads in R2019a, `stageKeyPress`/`keyMoveDone` public; `minimumSupportedMATLABRelease`
  R2018a. Mock test in R2019a (same busy flag + `onCleanup` + drain, a "move" that blocks
  MATLAB 1.5 s like `waitForDevice`, keys sent by Windows `SendKeys`): 1 key, 4 keys during
  the move, 1 key after -> 2 moves, 4 dropped, both on a `uifigure` and on a classic `figure`.
- **Not tested on the microscope.** To check there: each arrow key moves one step in the same
  direction as its button (control window, Live View, Painting View); holding a key or pressing
  it several times during a move gives one step only; with Paint on, the arrows add images to the
  Paint view (Live View off); arrows in a drop-down or edit field do not move the stage;
  status lamp green blocks the keys like the buttons.

---

## 2026-11-07: top bar reordered; Galvo_Z column removed from the offset table (0 V sent)

Request: Light Path and Shutter are hardly used, move them to the right; Laser Power and Filter
wheel are used often. Remove the Galvo_Z column of the offset table. Fengyi: Galvo_Z (light-sheet
roll) has always been 0 (a rotated sheet is no longer parallel to the focal plane), so all
colors use 0; agreed to write 0 in the imaging code instead of reading the table.

- `selfmade/applyLayout.m`: top bar row 2 left = Wavelength, "Power(mW)", "Filter" (labels
  shortened); Light Path + Shutter on the right of row 2. Enable/Disable Camera moved 20 px right
  (x 400-610); Save Image / AutoFocus in row 3 right narrowed slightly. Offset table: `ColumnName`
  set to `Offset, Galvo_X, Galvo_Y, Detection, Excitation` (Design View has 6 fixed names, which
  would otherwise be shown over the wrong columns), `ColumnWidth` 5 values.
- `.mlapp` (`appModel.mat` + `document.xml`):
  - `startupFcn`: after reading sheet 5, `app.state_offset.Galvo_Z = []` (if present), so
    `UITable_offset.Data` has 5 columns and `UITable_offsetCellEdit` indices still match
    `app.state_offset`. `ColumnEditable` = `[false true true true true]`. `states_record.xlsx`
    is unchanged (still has the column; it is not written back).
  - `startimagealltilesButtonPushed`: all 13 `app.UITable_offset.Data.Galvo_Z(k)` -> `0`
    (DAQ roll channel; the values were all 0 in `states_record.xlsx`, so the output is the same).
    This includes one shared line of the 640 nm block (line ~3147, before the imaging loop) and the
    error handler; the 640 nm Analog logic itself is not changed (approved by Fengyi, 2026-11-07).
    The imaging parameter file sheet `1_Offset` now has 5 columns.
- `appModel.mat` edited with R2019a by loading only `code` and `save -append` (R2019a cannot load
  the `StylesMetaData` objects in `components`); raw MAT elements compared: `components`,
  `appData` and the header element byte-identical, only `code` changed. Re-zipped with .NET in
  the original entry order. R2026b on this PC has no `matlab.exe` (incomplete install).
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_galvoz_topbar.mlapp`,
  `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_galvoz_topbar.m`,
  `_archive/docs/PROGRESS_LOG_before_galvoz_topbar.md`, `_archive/docs/V5_app_guide_before_galvoz_topbar.md`.
- Checks: 72/72 code blocks verbatim in `document.xml`; no `UITable_offset.Data.Galvo_Z(k)` left;
  unzipped `.mlapp` matches the edited files; checkcode R2019a 346 -> 346 (only the 3 ALIGN
  notices moved); `applyLayout.m` 0 messages, ASCII; `minimumSupportedMATLABRelease` R2018a.
  Screenshot of a fake window (`createComponents` + `applyLayout`, R2019a): top bar does not
  overlap, labels not cut off; offset table shows 5 correct headers. Filter shows
  "reject 4..." for the multi-notch item (the dropdown is 88 px wide); the other filters fit.
  The offset table's horizontal scrollbar was there before this change too.
- **Not tested on the microscope.** To check there: layout as described; offset table shows 5
  columns with the right values; editing Galvo_X/Y, Detection, Excitation in the table still
  works; an imaging run works for every color (incl. 640 nm Serial and Analog).

---

## 2026-11-06: shutter stays open after Disable Camera and Paint off

Request: the shutter is hardly ever closed while using the UI, so Disable Camera should leave it
open; Paint may also leave it open; the shutter handling during imaging must not change.

- `.mlapp` (`appModel.mat` + `document.xml`):
  - `DisableCamButtonPushed`: the shutter-close block (`Shutterstate1 = 0`, `outputSingleScan`,
    `ShutterButton.Value = 0`) removed; it now only stops the live loop, closes the window and
    stops the camera. Lasers and shutter are left as they are.
  - `PaintButtonValueChanged`: Paint on sets `app.Shutterstate1 = 4` and `ShutterButton.Value = 1`
    and sends that (before: literal `4`, state not updated); Paint off no longer sends `0`
    (shutter stays open). Fixes the Paint part of bug 13.
  - `startimagealltilesButtonPushed` unchanged (640 nm Analog untouched).
- Edited by MATLAB script (whole old callback text found once in `document.xml`); re-zipped with
  .NET in the original entry order.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_shutter_open.mlapp`,
  `_archive/docs/PROGRESS_LOG_before_shutter_open.md`, `_archive/docs/V5_app_guide_before_shutter_open.md`.
- Checks: 72/72 blocks of `appModel.mat` verbatim in `document.xml`; unzipped `.mlapp` matches the
  edited files; checkcode R2026b and R2019a: no new message (only ALIGN line shifts);
  `minimumSupportedMATLABRelease` R2018a.
- **Not tested on the microscope.** To check there: after Disable Camera and after Paint off the
  shutter is still open and the laser on; the Shutter button shows pressed after Enable / Paint on.

---

## 2026-11-06: where the shutter opens/closes (question only); bug 13 found

Question from Fengyi: is the shutter always open except for the Shutter button? Does wavelength
"None" close it?

- Read the code: shutter = DAQ `Board0/Ao1`, 4 V open / 0 V closed, sent as the first value of
  every `outputSingleScan` on `s1`; state in `app.Shutterstate1` (0 at startup).
  Opens: Shutter button, Enable Camera, Light Path = path1, Paint on, imaging (per channel).
  Closes: Shutter button, Disable Camera, Paint off, imaging (between channels, at the end, on error).
  Wavelength (incl. "None"), galvo sliders/buttons, Reset galvo and the path table only resend
  the current `app.Shutterstate1`; "None" switches the lasers off but does not touch the shutter.
- Found bug 13 (added to `V5_app_guide.md` 6.1): Paint and imaging set the shutter directly
  without updating `app.Shutterstate1`, so a later galvo move / wavelength change can reopen it.
- Backup: `_archive/docs/*_before_cam_top.md` (taken before the previous entry; only this entry
  and one table row added since). No code changed; nothing to test on the microscope.

---

## 2026-11-06: saving directory at the top, Enable/Disable Camera large in the centre; Disable Camera leaves lasers on

Request: put the data output path setting at the very top; put Enable/Disable Camera at the top,
near the centre (used very often); Disable Camera switched the lasers off, which is inconvenient:
decouple the two.

- `selfmade/applyLayout.m`: top bar 75 -> 107 px high. Row 1: "Image saving directory" +
  path field + "Open Path" (moved from panel 4). Rows 2-3: Enable / Disable Camera as two
  large buttons (103 x 58, bold 12 pt) in the centre (x 380-590); left of them light path,
  wavelength, Shutter / exposure, contrast, AFG_scan; right of them laser power, filter wheel /
  Save Image, AutoFocus. Panels 1-3 moved down 32 px (contents unchanged); panel 4 32 px lower
  (`T4` 210 -> 178), HDR table moved down into the freed row.
- `.mlapp` (`appModel.mat` + `document.xml`):
  - `DisableCamButtonPushed`: the loop that switched all 4 lasers off is removed. It still stops
    the live loop, closes the window, stops the camera and closes the shutter (so no light on
    the sample). Lasers are switched off with wavelength "None" (unchanged), and the imaging
    run still switches them off at the end. New: `ShutterButton.Value = 0`.
  - `EnableCamButtonPushed` (path 1): new `ShutterButton.Value = 1` after the shutter state is
    set (the button now shows the real shutter state). Laser switching in Enable unchanged.
  - No change to `startimagealltilesButtonPushed` or other 640 nm Analog code.
- Edited by MATLAB script (whole old callback text found once in `document.xml`, replaced in both
  files); re-zipped with .NET in the original entry order.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_cam_decouple.mlapp`,
  `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_cam_top.m`,
  `_archive/docs/PROGRESS_LOG_before_cam_top.md`, `_archive/docs/V5_app_guide_before_cam_top.md`.
- Checks: editable section, startup and all 70 callbacks of `appModel.mat` appear verbatim in
  `document.xml` (72/72 blocks); unzipped new `.mlapp` matches the edited files; checkcode
  R2026b and R2019a: no new message (only the 3 ALIGN line shifts); `applyLayout.m` 0 messages,
  still ASCII; `minimumSupportedMATLABRelease` R2018a. Screenshot of a fake window built from
  `createComponents` + `applyLayout` (R2026b): nothing overlaps, "Disable Camera" not cut off.
- **Not tested on the microscope.** To check there: layout as described; Disable Camera closes
  the live window and the shutter but the laser stays on (OBIS LED); Enable Camera again shows
  an image at once; the Shutter button shows pressed after Enable and released after Disable.

---

## 2026-11-05: Show Grid and AFG scan swap places

Request: swap the positions of the "Show Grid" check box and the "AFG scan" button in the UI.

- `selfmade/applyLayout.m` only (the layout is set at startup, the `.mlapp` is unchanged):
  `AFG_scanButton` now in the top bar at `[325 8 85 22]` (where Show Grid was);
  `ShowGridCheckBox` now in panel 1 next to "Reset galvo XY" at `[126 T-121 85 22]`.
  Callbacks unchanged.
- Backup: `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_swap_grid_afg.m`,
  `_archive/docs/PROGRESS_LOG_before_swap_grid_afg.md`.
- Checks: checkcode R2026b 0 messages; file still ASCII.
- **Not tested on the microscope.** To check there: the two controls appear in the swapped
  places, the text is not cut off, and both still work.

---

## 2026-11-05: path and motor tables merged into one 1x4 table

Request: the path table (Path / Galvo_X / Galvo_Y) and the lens table (Lens / Position(mm))
were too redundant; replace them with one table with columns GalvoX, GalvoY, Excitation,
Detection (header + one row).

- New public method `refreshPathMotorTable(app)`: `UITable_path.Data` =
  `[state_path.Galvo_X(1), state_path.Galvo_Y(1), state_motor.MotorPosition_mm_(1), state_motor.MotorPosition_mm_(3)]`
  (path 1, ExtLens1, detection lens). All 4 `UITable_path.Data = app.state_path` and 6
  `UITable_motor.Data = app.state_motor` lines now call it (the two in `startupFcn` became one
  call). `app.state_path` / `app.state_motor` themselves are unchanged (DAQ output, offsets,
  autofocus still use them).
- `startupFcn`: `UITable_path.ColumnName = {'GalvoX'; 'GalvoY'; 'Excitation'; 'Detection'}`,
  all 4 columns editable (set in code, so the Design View table was not changed).
- `UITable_pathCellEdit` rewritten: columns 1-2 set galvo X/Y of path 1 (same checks and DAQ
  output as before; the path-2 branch is gone since path 2 is not shown); columns 3-4 send
  `1PA` to ExtLens1 / the detection lens (same 0.00001-10 mm check as the old
  `UITable_motorCellEdit`) and then **read the real position with `readLensPos`** into
  `state_motor` (the old motor table never updated `state_motor` after an edit). On a rejected
  value the table is refreshed back to the stored value before the error.
- `selfmade/applyLayout.m`: `UITable_path` at `[6 T-284 300 56]`, column widths 70/70/76/76;
  `UITable_motor` hidden (`Visible off`; its callback is now unused); the offset table and
  "save offset" button moved up 37 px into the freed space.
- Edited by script (`appModel.mat` editable section + startup + callbacks, and `document.xml`;
  every replacement found the same number of times in both); re-zipped with .NET in the
  original entry order. Note for scripts: `strsplit(..., newline)` must use
  `'CollapseDelimiters', false`, otherwise blank lines are dropped and the check fails.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_merge_tables.mlapp`,
  `_archive/MMcodeOrcaV2/selfmade/applyLayout_before_merge_tables.m`,
  `_archive/docs/*_before_merge_tables.md`.
- Checks: editable section, startup and all 70 callbacks of `appModel.mat` appear verbatim in
  `document.xml`; the unzipped new `.mlapp` matches the edited files; checkcode R2026b
  366 -> 366 and R2019a 347 -> 347 (only line shifts of the 3 ALIGN notices); applyLayout 0
  messages; `minimumSupportedMATLABRelease` R2018a. A test uitable with the same settings shows
  header + one row without a scroll bar (R2026b).
- **Not tested on the microscope.** To check there: the table shows the four values at
  startup; moving the galvo sliders/◀▶, the lens ◀/▶ buttons and choosing a colour update it;
  typing a value in each of the four cells moves the galvo / lens and the cell then shows the
  read-back position.

---

## 2026-11-05: Tenengrad autofocus waits for the lens after its last move (bug 4)

Request: fix "Tenengrad autofocus has no wait after its final lens move".

- `dynamic_focus`, Tenengrad branch: after each of the three `1PA` moves at the end (final
  move to the fitted peak; move back when the peak is at the edge of the scan; move back in
  the `catch`) it now calls `readLensPos(app.controlParameters.sDetLens)`, which waits until
  two position reads in a row agree (motor stopped; 10 s timeout with a warning). Chosen
  instead of a fixed `pause`, because the move back from the edge of the scan can be up to
  120 um (about 0.6 s at `1VA0.2`). The scan loop (`pause(0.15)` per 5 um step) and the
  Entropy branch are unchanged.
- `dynamic_focus` is also called in the 640 nm Analog imaging, so that mode now waits the same
  way after autofocus; no line of `startimagealltilesButtonPushed` was changed.
- Small side effect: if `readLensPos` fails (unreadable motor reply, `getpos` error) after the
  final move, the `catch` moves the lens back to the offset, as for any other error there.
- Edited by script (`appModel.mat` editable section + `document.xml`, each text found once);
  re-zipped with .NET in the original entry order (MATLAB R2026b on the workstation has no Java).
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_tenengrad_wait.mlapp`;
  `_archive/docs/*_before_tenengrad_wait.md`.
- Checks: editable section, startup and all 70 callbacks of `appModel.mat` appear verbatim in
  `document.xml`; the unzipped new `.mlapp` matches the edited files byte for byte; checkcode
  365 -> 365; `minimumSupportedMATLABRelease` R2018a.
- **Not tested on the microscope.** To check there: after a Tenengrad autofocus during imaging,
  the command window shows "Autofocus complete. Moved to: ..." and imaging goes on without a
  `readLensPos:notSettled` warning; the first slices of the tile are not blurred.

---

## 2026-11-05: microscope test of skip tile (commit cc5a716): data checked, no problems

Request: Fengyi ran a test on the microscope with the code before the UI change; check the data
in `W:\Fengyi\test_tscff6` for problems.

- Code version: the run started 2026-11-04 15:47, so it used commit `cc5a716` (skip button
  added). That version has no tile export/import or log file, so the missing `Tiles`/`Grid`
  sheets and `matlab_log_*.txt` are expected. **`bb6395f` (export/import tiles, Paint grid,
  log) and the new layout (`applyLayout`) are still not tested on the microscope.**
- Run: 2 x 2 tiles, 488 / 561 / 640 Analog (power5 and power15) / 730, z step 20 um, one tile
  skipped (`9_Skipped_Grid`); 72 min (4306 s).
- Checked (MATLAB script, all 4420 images): every tile folder has 221 images,
  2048x2048 uint16, z 272000-316000 in steps of 200; blank frames are all zero and are
  exactly where the xlsx start/end say (196 slices -> 10 at the start + 15 at the end; 216 ->
  5 at the end; 221 -> none; skipped tile -> all 221 blank, written in about 1 min with no
  imaging, then the run went on to the next tile). No two consecutive identical frames
  (centre 256x256), so no repeated camera frames. 640 Analog: both power folders complete
  and written together; median brightness ratio about 2.6-2.7 for power 15/5.
- Not a code problem: some 561 / 640 / 730 frames have saturated pixels (65535) in the
  centre region. `Total Duration String` is read back by Excel as a time (0.0498 day).
- Bug 9 (xlsx grid orientation) cannot be judged from a 2 x 2 grid; the grid values do match
  the images tile by tile. Check with a non-square grid (e.g. 2 x 3).
- Result: skip tile (fill blank) and the multi-tile run of `cc5a716` **tested on the
  microscope, OK**.
- Backup: `_archive/docs/PROGRESS_LOG_before_skip_test_record.md`. No code changed.

---

## 2026-11-04: new window layout (applyLayout), galvo ◀/▶ + step, larger Tile States

Request: implement the UI plan with method A (automatic layout at startup). The window should
take half of the 24" screen (to watch the camera while adjusting); Live View / Paint stay
separate windows but open on the right half; galvo X/Y keep the sliders plus ◀/▶ and a step
dropdown (default 0.01 V); Roll is not used (hide); Galvo_Z is not needed; Tile States should be
bigger (40-50 tiles), with the rest scrolling.

- New `MMcodeOrcaV2/selfmade/applyLayout.m` (ASCII only, for R2019a): sets the window to
  `[1 41 960 960]`, creates 5 panels (top bar, 1 channel tuning, 2 stage + Paint, 3 z per tile,
  4 acquisition) and moves the existing components into them (`Parent`/`Position`, plus a few
  display properties: slider ticks, table font size and column widths, three step labels
  shortened to Up/Down, Left/Right, In/Out, one Power/Exposure label per row, green bold
  start button, Courier New in Tile States). Creates the galvo ◀/▶ buttons and step dropdowns
  (0.1/0.05/0.01/0.005/0.001 V). Hides `RollSlider`(+Label), `RollScanButton`, the two
  emptied panels, and the Galvo_Z columns (`ColumnWidth` 0; the data is still sent to the
  DAQ). Prints any component it did not place.
- `.mlapp` (both `document.xml` and `appModel.mat`):
  - `startupFcn`: `applyLayout(app)` after the export/import bindings.
  - New public method `galvoStep(app, axisName, delta)`: moves the slider by delta (rounded to
    1e-4, clamped to `Limits`), then calls `galvo_X/YSliderValueChanged`.
  - `updateTileStatus`: line 3 is now "Saved n/N, not saved: ..."; then every tile, two per
    line (`start -- end`, `skip`, or `---` if not saved). Line 1 is unchanged (the imaging
    button checks its last letter).
  - `EnableCamButtonPushed` / `PaintButtonValueChanged`: figure position
    `[100 100 800 800]` / `[100 100 1024 1024]` -> `[965 45 945 945]`.
  - No change to `startimagealltilesButtonPushed` or other 640 nm Analog code.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_applyLayout.mlapp`;
  `_archive/docs/*_before_applyLayout.md`.
- Checks: fake window built from `createComponents` in R2026a on the workstation and
  screenshotted (all components placed, nothing overlapping). Every block of `appModel.mat`
  (70 callbacks, startup, editable section) appears verbatim in `document.xml`; only
  `EnableCamButtonPushed`, `PaintButtonValueChanged`, `startupFcn` and the editable section
  changed; `startimagealltilesButtonPushed` is identical. Class loads (`meta.class`),
  `galvoStep` is public. checkcode 366 -> 365 (only line-number shifts in 3 ALIGN notices);
  `applyLayout.m` 0 messages; `minimumSupportedMATLABRelease` R2018a.
- Not checked: R2019a behaviour of `ColumnWidth` 0 and of reparenting into new panels;
  appearance with Windows display scaling other than 100 %.
- **Not tested on the microscope.** To check there: window fits the left half; galvo ◀/▶
  move the galvo and update the path table; the keyboard shortcuts (k/l/space...) still work
  when the focus is in a panel; Tile States with many tiles; Live View / Paint open on the right.

---

## 2026-11-04: UI plan: method A chosen, Roll hidden, Live View / Paint window position (plan only)

Answers from Fengyi: (1) method A (automatic layout at startup); (2) default galvo step 0.01 V;
(3) Roll is not used, can be hidden; (4) asked whether Live View / Paint would be separate or
embedded, and how Paint would handle samples of different size.

- `docs/UI_redesign_plan.md`: method A marked as chosen; `RollSlider`(+Label) and `RollScanButton`
  go to a "hidden" row (callbacks unchanged); new section 6.1: Live View (`[100 100 800 800]`)
  and Paint (`[100 100 1024 1024]`, taller than a 1080 screen) are separate `figure` windows
  that open over the control window. Proposal: keep them separate, only change the initial
  position to the right half of the screen; they stay movable/resizable, and Paint scales the
  stitched image to the window (`imshow`), so sample size is not limited by the window.
- Backup: `_archive/docs/UI_redesign_plan_before_answers_1_3.md`,
  `_archive/docs/PROGRESS_LOG_before_answers_1_3.md`.
- No code changed; nothing to test on the microscope.

---

## 2026-11-04: UI plan: galvo X/Y keep the sliders, add ◀/▶ + step dropdown (plan only)

Request: keep the galvo X/Y sliders, add left/right buttons next to them, with an adjustable step
size chosen from a dropdown.

- `docs/UI_redesign_plan.md` section 3.1 rewritten: sliders stay visible; ◀/▶ add/subtract the
  step (clamped to the slider `Limits`), write `galvo_X/YSlider.Value` and call the existing
  `galvo_X/YSliderValueChanged`; one step dropdown each for X and Y (0.1 / 0.05 / 0.01 / 0.005 /
  0.001 V, default 0.01, to be confirmed). The planned value field and `syncGalvoFields` are
  dropped; `UITable_path` stays visible to show the exact value. Open questions renumbered.
- Backup: `_archive/docs/UI_redesign_plan_before_keep_slider.md`,
  `_archive/docs/PROGRESS_LOG_before_keep_slider.md`.
- No code changed; nothing to test on the microscope.

---

## 2026-11-04: UI plan updated: galvo X/Y step buttons, Galvo_Z hidden (plan only)

Request: the screen is an ordinary 24" monitor; Galvo_Z is not needed; galvo X/Y sliders are hard
to set precisely and take space, use arrow buttons + step size like the lenses instead.

- `docs/UI_redesign_plan.md`: new sections 3.1 (galvo X/Y as value field + ◀/▶ + step dropdown;
  sliders kept but hidden, because several callbacks read/write their `.Value`; new buttons write
  the slider value and call the existing `galvo_X/YSliderValueChanged`, plus a `syncGalvoFields`
  helper) and 3.2 (Galvo_Z column hidden in the tables only; its data is still sent to the DAQ by
  every `outputSingleScan`, so it cannot be deleted). Screen size noted; open questions updated.
- Found: `save_checkpointButtonPushed` references nonexistent `galvo_ZSlider` / `galvo_Xview`;
  it is not bound to any control (dead code).
- Backup: `_archive/docs/UI_redesign_plan_before_galvo_steps.md`,
  `_archive/docs/PROGRESS_LOG_before_galvo_steps_plan.md`.
- No code changed; nothing to test on the microscope.

---

## 2026-11-04: colleague's test controls removed; export/import tiles buttons bound

Request: remove the controls Fengyi does not use (all except Show Grid); keep the 640 nm Analog
mode (two light intensities for the 640 nm channel, for poor antibody penetration) unchanged.

- Fengyi in Design View (R2026b, Mac): deleted `SaveImAFG2Button`, `SaveImCamButton`,
  `TestTriggerButton`, `AFG_Manual_mWEditField` (+ label), `RunAutoFocusButton` and the
  "Live View Buttons" panel (`ShowGridCheckBox` moved onto the main window, callback still bound);
  added `importtilesButton` ("import tiles") and `exporttilesButton` ("export tiles") in the
  M-by-N tiles panel, without callbacks.
- By script: deleted the 5 callbacks left unassociated (`RunAutoFocusButtonPushed`,
  `SaveImAFG2ButtonPushed`, `SaveImCamButtonPushed` with its nested helpers,
  `TestTriggerButtonPushed`, `AFG_Manual_mWEditFieldValueChanged`; 558 lines) from both
  `document.xml` and `appModel.mat`. `startupFcn` now sets
  `exporttilesButton.ButtonPushedFcn = @(src, event) exportTiles(app)` and the same for
  `importtilesButton` / `importTiles`, so no Design View callback is needed. (If callbacks are
  added in Design View later, remove these two lines.)
- Not done, on purpose: `isAnalogMode` is kept, because removing it means editing
  `StopAnalogButtonPushed` (part of the 640 nm analog tools). No change to the 640 nm Analog code.
- Backup (the Design View save, before the script): 
  `_archive/MMcodeOrcaV2/LightSheetControl_before_remove_test_callbacks.mlapp`; docs:
  `_archive/docs/*_before_remove_test_callbacks.md`.
- Checks: every remaining block verified verbatim in `document.xml` (70 callbacks, startup,
  editable section); `startimagealltilesButtonPushed`, `SvAFG2ButtonPushed`,
  `StopAnalogButtonPushed`, `ShowGridCheckBoxValueChanged` and the editable section are byte-for-byte
  unchanged, and no other callback changed; checkcode 378 -> 365, no new messages (3 ALIGN notices
  moved); `minimumSupportedMATLABRelease` R2018a.
- **Not tested on the microscope.**

---

## 2026-11-04: UI redesign plan (plan only, no code changed)

Request: redesign the UI to follow the workflow (tune galvo/detection per channel -> Paint for
the xy bounds -> z bounds tile by tile -> acquire); the controls left on the UI are the ones in use.

- New `docs/UI_redesign_plan.md`: layout mockup (top bar + 4 numbered sections), which component
  goes to which section, three ways to implement it (recommended: `selfmade/applyLayout.m`
  called from `startupFcn`, which moves the existing components into new panels at run time),
  and open questions (method, screen resolution of the microscope PC, layout changes).
  Written in Chinese, so the discussion can continue on another PC.
- Noted: `SaveImAFG2Button`, `SaveImCamButton`, `TestTriggerButton` were removed from the UI,
  but their callbacks still reference them (dead code).
- Backup: `_archive/docs/PROGRESS_LOG_before_ui_plan.md`.
- No code changed; nothing to test on the microscope.

---

## 2026-11-04: export/load tile list (xlsx), tile grid in Paint, command-window log file

Requests: (1) a button that writes the saved tiles' start/end to an xlsx file, and a button that
reads such a file back as the imaging parameters of the current sample; (2) in Paint, show the
tile grid for a given Vertical x Horizontal tile count, with the tile overlap and correct
odd/even centring; (3) save everything printed in the command window (errors, warnings) as a
log in the output folder, because MATLAB sometimes crashes and closes; (4) what are the
colleague's test controls next to "Live View Buttons".

- **Tile list xlsx** (new `selfmade/writeTileList.m`, `selfmade/readTileList.m`; app methods
  `exportTiles`, `importTiles`). Sheet `Tiles`: one row per tile in scan-pattern order (Z
  fastest): `Tile, Saved, Skip, Start_um, End_um, X_um, Y_um, Z_um, LightPath, PlanX_um,
  PlanY_um, PlanZ_um`. Sheet `Grid`: `VerticalTiles, HorizontalTiles, ZStep_um, NumTiles,
  Written`. Loading replaces `xyzScanArray` and `checkpoints_multipletile`, sets the
  Vertical/Horizontal fields, turns the lamp green and updates the Tile States box, so
  "start image all tiles" can run directly. Coordinates are absolute (the sample must not
  have moved). The z step in the file is shown but not applied. `start image all tiles` also
  writes the two sheets into `imaging_params_*.xlsx`, so that file can be loaded too.
  **The two buttons do not exist yet** (see TODO).
- **Paint tile grid** (new `selfmade/paintTileGrid.m`, app method `drawPaintTileGrid`): after
  Paint, Up/Down/Left/Right and Center, and when the Vertical/Horizontal tile field changes
  (`ValueChangedFcn` set in `startupFcn`), the Paint view shows the V x H tiles that create scan
  pattern would make at the current stage position: orange 2048 px boxes with tile numbers,
  15 % overlap visible as bands, title line with the grid size in mm. Positions come from
  `createScanpattern`, so odd/even centring and numbering match the real scan pattern. 0 tiles =
  no grid. Not related to the Live View "Show Grid" checkbox (that is only a centre crosshair).
- **Log**: app method `startLog` uses `diary`. At start-up the log goes to `<repo>\logs\`
  (added to `.gitignore`); choosing "Image saving directory" (and start image all tiles, if
  needed) moves it to `<output folder>\matlab_log_<date>.txt`, copying the session so far into
  it. `selfmade/flushDiary.m` (diary off/on) writes it to disk every 30 s (timer
  `LightSheetLogTimer`) and after every tile; on an imaging error the full `getReport` stack is
  printed into the log.
- Bug 5 fixed on the way: cancelling "Image saving directory" no longer sets `app.dirname = 0`.
- Colleague's controls explained (answer only, nothing removed): see TODO.
- Edited by script (16 edits: editable section, `startupFcn`, `ImagesavingdirectoryButtonPushed`,
  `startimagealltilesButtonPushed`, Paint/Up/Down/Left/Right/Center), both `document.xml` and
  `appModel.mat`; every block verified verbatim in `document.xml`; only these 8 callbacks +
  startup + editable section changed. Zip entry order kept.
- Backups: `_archive/MMcodeOrcaV2/LightSheetControl_before_tilelist_grid_log.mlapp`,
  `_archive/docs/PROGRESS_LOG_before_tilelist_grid_log.md`,
  `_archive/docs/V5_app_guide_before_tilelist_grid_log.md`, `_archive/gitignore_before_logs.txt`.
- Checks: checkcode 378 (was 370): the 8 new ones are `datestr`/`now` "not recommended" (used the
  same way elsewhere; fine on R2019a); 3 ALIGN notices only moved. New `.m` files: 0 messages
  except `datestr`/`now`. `minimumSupportedMATLABRelease` still R2018a. Tested on the Mac (R2026b):
  xlsx write -> read round trip (saved, skipped, unsaved tiles; adding the sheets to an existing
  file keeps its other sheets; V x H mismatch gives an error); `paintTileGrid` for 1-4 x 1-4 tiles
  (grid centred on the current position, centres 0.85 x 2048 px apart); the grid drawing code on
  a fake Paint figure (3 x 4 and 2 x 2, redraw replaces the old grid); `flushDiary` puts the text
  on disk while the diary stays on.
- **Not tested on the microscope**, and not opened in App Designer yet.

---

## 2026-11-04: Tile States box shows each saved tile's z range; no command-window print

Request: when saving tile z start/end, show each tile's range in the "Saved Tiles List" line,
e.g. `Saved Tiles List: 1(-200 -- 1000)`; do not print to the terminal.

- `updateTileStatus`: line 3 of `TileStatesTextArea` is now
  `Saved Tiles List: 1(-200 -- 1000)  2(skip)  3(... -- ...)` (start_pos -- end_pos per saved
  tile; skipped tiles still show `(skip)`). The `fprintf` block that printed the tiles to the
  command window was removed. Lines 1-2 unchanged (line 1 still ends with "Yes"/"No", which the
  imaging button checks).
- Edited by script (both `document.xml` and `appModel.mat`; note: `strsplit` needs
  `'CollapseDelimiters', false`, otherwise blank lines are lost). Editable section 685 -> 667 lines,
  verified verbatim in `document.xml`, all callbacks match.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_tile_range_list.mlapp`.
- Checks: checkcode 370 warnings, same messages as before; `minimumSupportedMATLABRelease` R2018a.
- Not tested on the microscope.

---

## 2026-11-04: "skip tile (fill blank)" button added in Design View

Request: add the skip-tile button (TODO from 2026-11-03).

- Fengyi added the button in App Designer Design View (Mac, R2026b) next to "save checkpoints":
  component `skiptilesButton`, callback `skiptilesButtonPushed` = `skipCurrentTile(app);`.
  The 2026-11-03 TODO is done. The unused controls (TODO list) are not deleted yet.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_add_skip_button.mlapp` (taken from
  git HEAD after the edit, since the edit was made before the backup).
- Checks: callback present in both `document.xml` and `appModel.mat`; checkcode 370 warnings
  before and after (HEAD also had 370; the 367 in older entries was before later edits), no new
  ones; `minimumSupportedMATLABRelease` still R2018a.
- Not tested on the microscope.

---

## 2026-11-04: code cloned to the microscope PC; config files checked

Request: clone the repo to `D:\Fengyi\light_sheet_system` on the microscope PC and add the
missing config files.

- Cloned `main` to `D:\Fengyi\light_sheet_system` on the microscope PC (fine-grained token,
  this repo only). The old copy `D:\lightSheetsourcecode_twopath_multipower` is unchanged.
- `config/configuration_03132026.cfg`: copied the PC's
  `C:\Program Files\Micro-Manager-1.4\configuration_03132026.cfg` over it; git showed no change,
  so the repo copy was already the real file. It is the only cfg on that PC. The earlier warning
  (identical to the 2019 `configuration_05302019.cfg`) only means the hardware config was not
  changed since 2019; it was not a wrong copy.
- `config/javaclasspath.txt` added from the PC's MATLAB `prefdir` (committed from the PC).
  There is no `librarypath.txt` on that PC.
- README `config/` section and TODO list updated.
- No code changed; nothing to test on the microscope.

---

## 2026-11-04: plan for splitting the app code (TODO only, no code changed)

Request: the control code feels too long; is splitting it worth it?

Size now (code in `matlab/document.xml`): 6153 lines, 99 functions. `createComponents`
(943 lines) is generated by App Designer and is left alone. The long hand-written ones:
`startimagealltilesButtonPushed` 1186 lines (488/561/640/730 each have a near-copy of
laser setup -> calibration -> imaging loop -> waitbar -> zero filling; 640 Analog also has
the waveform/AFG part), `SvAFG2ButtonPushed` 329, `SaveImCamButtonPushed` 213,
`EnableCamButtonPushed` 170. `Up/Down/Left/Right` (about 63 lines each) are copies that
differ mainly in the step sign.

Decision: test the current code on the microscope first, so there is a known-good version.
Then split one piece at a time, testing each step. The main reason to split is that logic in
`selfmade/*.m` can be edited without syncing `document.xml` and `appModel.mat` and can be
tested on the Mac with a fake app; a fix in the colour blocks also has to be made only once.

Found while reading: `UpButtonPushed` sets the camera exposure to 40 ms
(`setProperty('HamamatsuHam_DCAM','Exposure',40)`); Down/Left/Right do not. Not yet known
whether this is intended (see TODO).

- Backup: `_archive/docs/PROGRESS_LOG_before_refactor_todo.md`.
- No code changed; nothing to test on the microscope.

---

## 2026-11-04: fixed high-priority bugs 1-3 (applied by script)

Request: fix the three High bugs in `docs/V5_app_guide.md` 6.1, without manual copy-paste.

- Bug 1: `StopAnalogButtonPushed` / `SvAFG2ButtonPushed`: `ChangePowerObis(port, target_mW, maxPower)`
  (4 lines; the arguments were in the wrong order, so the 640 nm laser went to 1 mW).
- Bug 2: `ResetImagingButtonPushed` also sets `app.dirname = 'D:\Data'` (start-up value), so imaging
  asks for a new folder after Reset.
- Bug 3: new method `checkCameraTimeout(app, t0)` (error after 5 s + exposure); called in the 7
  frame-wait loops: `requestoneimagefromcamera`, Paint, Up/Down/Left/Right, Center.
  (`EnableCamButtonPushed` already had a 5 s timeout.)
- How: MATLAB R2026b (Mac) script edited `code` in `appdesigner/appModel.mat` (9 callbacks + editable
  section; each edit had to match exactly); `matlab/document.xml` got the same text; the other zip
  entries were copied unchanged. The steps are kept in `docs/patches/2026-11-04_high_priority_bugs.md`.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_high_bugs.mlapp`.
- Checks: all 76 code blocks in `appModel.mat` (editable section, startup, 74 callbacks) appear
  verbatim in `document.xml`; only the 9 intended callbacks + editable section changed;
  `checkcode`: 369 messages, as before (3 existing ALIGN notices moved by the inserted lines),
  no syntax errors; `minimumSupportedMATLABRelease` still R2018a. **Not yet opened in App Designer;
  not tested on the microscope.**

---

## 2026-11-04: known-bugs table re-checked; local CLAUDE.md

- `docs/V5_app_guide.md` section 6 rewritten: every row was re-checked against the current
  app code. Split into "Open" (12 rows, with a priority) and "Fixed or disabled". New open rows:
  Reset keeps the old `app.dirname` (next run saves into the old folder), no camera timeout in
  `requestoneimagefromcamera`, Tenengrad autofocus has no wait after its final lens move,
  cancelling `uigetdir` sets `app.dirname = 0`, Paint canvas ~14.8 GB; the xlsx orientation
  bug also affects the new `9_Skipped_Grid` sheet.
- Added `CLAUDE.md` (notes for Claude Code: read this log first, backup/log rules). It is
  tracked in git so claude.ai/code can read it; `.gitignore` only excludes
  `.claude/settings.local.json`.
- No code changed. Backup of the old guide: not needed (git has it).

---

## 2026-11-03: Paint tile count with overlap; centred scan pattern

Request: the tile count in the Painting View title ignored the 15% tile overlap, so it
under-counted the tiles that "create scan pattern" needs.

- New public methods in the app:
  - `scanOverlapPercent(app)`: returns 15. `createscanpatterncenterButtonPushed` now uses it
    instead of its own `overlap = 15`, so Paint and the scan pattern always use the same value.
  - `tilesNeeded(app, extent_px)`: tiles needed to cover `extent_px` pixels; n tiles cover
    2048 + (n-1)*2048*0.85 px.
- Paint, Up/Down/Left/Right and Center: the title (and the command-window print) shows the old
  value and the needed tile count in brackets, e.g. `vertical tile: 3 (4)  horizontal tile: 2.1 (3)`.
  The `V…_H…` numbers in the Save paint file name are unchanged (old value).
- `selfmade/createScanpattern.m`: tile offsets are now `(0:N-1) - (N-1)/2` steps, so the grid is
  centred on the current position for even tile counts too (before, an even grid was shifted
  half a step towards negative X/Z). Odd counts give the same positions as before; tile order
  is unchanged.
- Backups: `_archive/MMcodeOrcaV2/LightSheetControl_before_paint_tilecount.mlapp`,
  `_archive/MMcodeOrcaV2/createScanpattern_before_center.m`.
- Checks: `appModel.mat` rebuilt from `document.xml` (7 callbacks + editable section changed,
  as intended; a re-check finds no differences). `checkcode`: 0 syntax errors, 369 messages before
  and after. `tilesNeeded` (the app's own code) was checked for extents from 1 to 12 tiles: n tiles
  cover the extent and n-1 do not. `createScanpattern` was checked for 1-4 x 1-3 grids: the mean
  position is the current position. **Not tested on the microscope yet.**

---

## 2026-11-03: skip empty tiles (fill blank)

Request: after Paint, some tiles are empty, but each tile still needed a start/end at least
100 um apart, so empty tiles were imaged anyway. Now a tile can be marked as skipped.

- New public methods in the app:
  - `skipCurrentTile(app)`: marks the tile in `movetotileSpinner` as saved + skipped
    (`skip = true`, `start_pos`/`end_pos` = NaN, X/Y/Z from the stage now).
  - `skippedTiles(app)`: logical column, true for skipped tiles.
  - `updateTileStatus(app, tile_index)`: the status/text/print code that used to be at the end
    of `savecheckpointsButtonPushed`, now shared; shows skipped tiles as `n(skip)` / `n: skipped`.
    "min start / max end" now uses all saved imaged tiles (it used only tiles 1..current).
  - `fillSkippedTile(app, tile_index, zero_image)`: writes all-zero images for every layer of
    the global z grid (min start .. max end of the imaged tiles), for every selected color
    (640 nm Analog: every power/exposure folder). Folder and file names follow the imaging
    code; X/Z come from the saved position, the stage is not moved.
- `createscanpatterncenterButtonPushed`: every tile starts with `skip = false`.
- `savecheckpointsButtonPushed`: sets `skip = false` (re-saving un-skips a tile), then calls
  `updateTileStatus`.
- `startimagealltilesButtonPushed`: global `start_min`/`end_max` and the time estimate use the
  imaged tiles only; skipped tiles call `fillSkippedTile` and `continue` (no lasers, filter
  wheel, stage or autofocus); stops if every tile is skipped; Excel log gets sheet
  `9_Skipped_Grid` (1 = skipped).
- **TODO (Fengyi):** (done 2026-11-04) add the button "skip tile (fill blank)" next to "save checkpoints" in
  Design View; its callback is one line: `skipCurrentTile(app);`. Until then, the feature can
  only be reached from code.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_skip_tile.mlapp`.
- Checks: `appModel.mat` rebuilt from `document.xml` (3 callbacks + editable section changed,
  as intended). `checkcode`: no errors; 368 warnings (was 360), the new ones are the same
  "tile_index is also a property name" notice as the old code. The four methods were run with a
  fake app on a 2x2 grid with tile 3 skipped: status text and prints correct, the imaging
  "all saved" check passes, 33 layers x 3 folders (488 + two 640 Analog folders) = 99 blank
  2048x2048 uint16 images with the expected names; re-saving tile 3 un-skipped it.
  **Not tested on the microscope yet.**

---

## 2026-11-03: reliable lens position reads (Ryan's "obj buttons don't update the table" bug)

Report (Ryan Garry, Oct 8-9): moving the objective with the left/right buttons moved the
focus, but the detection lens position in the table was not updated, so later samples were
blurry. It happened after imaging, and restarting the GUI did not fix it.

Cause:
1. Before the 2026-11 fix, `dynamic_focus` (Entropy) sent a `1TP?` and never read the reply.
   Each autofocus during imaging left one old position in the serial input buffer, so the
   buttons (send `1TP?`, read one line) showed an old position. The serial object lives in
   `controlParameters` in the base workspace, so restarting the GUI kept the buffer.
   Removing that query (see the 2026-11-03 cleanup entry) fixes the source.
2. (Possible, probably minor.) The buttons wait a fixed `pause(0.5)` (`pause(1)` for the
   excitation lens) before reading. `InitTheMotor` sends `1VA0.2` (0.2 units/s, assumed mm/s;
   not verified on the controller: it is sent right after `1OR`, check with `1VA?`). At that
   speed the largest steps (objective 0.01 mm, excitation 0.1 mm) finish within the pause,
   so this only matters if the real velocity is much lower. Cause 1 explains the report.

Change:
- New `MMcodeOrcaV2/selfmade/readLensPos.m`: discards the serial input buffer before every
  `1TP?` and reads until two reads in a row agree (motor stopped; 10 s timeout with a warning).
- Uses it in the app: `left/rightButtonObj`, `left/rightButtonExt`, `startupFcn`, and the
  position sync after `RunAutoFocusButtonPushed`.
- `saveoffsetfordifferentcolorButtonPushed` now reads both lens positions from the motors
  before saving, instead of trusting the motor table.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_readLensPos.mlapp`.
- Checks: `appModel.mat` was rebuilt from `document.xml` (75 callbacks, 7 changed, as
  intended). `checkcode`: no errors, 360 warnings (was 369). `readLensPos` was tested with a
  simulated motor (stale replies in the buffer, motor still moving): it returned the final
  position. **Not tested on the real motors yet.**

---

## 2026-11-03: relative code paths (repo can be cloned into any folder)

- `init_hardware.m` and the app's `startupFcn` no longer `addpath` the hard-coded
  `D:\lightSheetsourcecode_twopath_multipower\...` folders. They find the folders from their
  own location instead (`mfilename('fullpath')` in the script, `which(class(app))` in the app).
- The app reads `states_record.xlsx` from its own folder, not from the current folder.
- Removed from the app's `addpath`: `DCMotor`, `UsefullFunctions\PickTiles`,
  `MMcodeOrcaV2\wholezstackfiles` (unused, already in `_archive/`).
- Still in the current folder: the outputs `scanpattern.mat` and `allpoints.mat`.
- The old copy `D:\lightSheetsourcecode_twopath_multipower` must stay on the saved MATLAB path
  because other people still use it. `init_hardware.m` therefore removes its folders with
  `rmpath` for the current session only (no `savepath`), and stops with an error if the
  current folder is inside the old copy. Restarting MATLAB restores the old path.
- Backups: `_archive/MMcodeOrcaV2/LightSheetControl_before_relative_paths.mlapp`,
  `_archive/MMcodeOrcaV2/init_hardware_before_relative_paths.m`.
- Checks: `appModel.mat` and `document.xml` match; `checkcode` shows the same warning count
  (369). The path logic was tested from a different current folder. Not tested on the microscope yet.

---

## 2026-11-03: print tile start/end depth when saving checkpoints

- `savecheckpointsButtonPushed`: the command window used to show only the list of saved
  tile numbers (`text_saved_list = 'Saved Tiles List: 1 2 3'`). It now prints the tile just
  saved with its start/end depth and stage X/Y/Z, then every saved tile as `n: start ~ end`.
  The Tile States text box in the app is unchanged.
- Backup: `_archive/MMcodeOrcaV2/LightSheetControl_before_tile_zprint.mlapp`.
- Checks: the code in `appModel.mat` and `document.xml` matches; `checkcode` reports no
  syntax errors. Not tested on the microscope yet.

---

## 2026-11-03: repo cleanup, renames, first bug fixes

Maintainer: Fengyi Yu. Edits were made on the analysis workstation copy
(`Y:\Fengyi\lightsheet_system`). The microscope PC copy
(`D:\lightSheetsourcecode_twopath_multipower`) has **not** been updated yet.

### Repository cleanup
- Moved 261 unused files (old app versions, test scripts, models, sample data) into
  `_archive/`, keeping their relative paths. Nothing was deleted. The full list is in
  `_archive/MANIFEST_moved_files.txt`.
- Checked with `matlab.codetools.requiredFilesAndProducts` that the remaining 21 files
  are everything the init script and the app need.
- Added `README.md`, `docs/V5_app_guide.md` and `.gitignore`. The `.gitignore` excludes
  `_archive/`, images, `.mat` files and runtime outputs.
- Added `config/configuration_03132026.cfg` as a backup of the Micro-Manager config.
  (Update 2026-11-04: checked on the microscope PC, it is the real file; see the newer entry.)
  **Warning (old):** this copy is byte-identical to the 2019 `configuration_05302019.cfg`, so
  it is probably not the file the microscope really uses. Replace it with the copy from
  the microscope PC (see TODO).

### Renames
| Old name | New name |
|---|---|
| `MMcodeOrcaV2/app_for_lightsheet_V2_main_autofocus_autopower_V5.mlapp` | `MMcodeOrcaV2/LightSheetControl.mlapp` |
| `MMcodeOrcaV2/LightSheet_10x_02032026_RunAll2.m` | `MMcodeOrcaV2/init_hardware.m` |

`init_hardware.m` was also trimmed to about 310 lines. Its `addpath` now lists only the
folders that are used. Unused hardware blocks were removed, and the laser analog-mode
recovery code is kept as an optional section. The untrimmed original is
`_archive/MMcodeOrcaV2/LightSheet_10x_02032026_RunAll2_ORIGINAL_full.m`.

### Bug fixes
| Where | Problem | Fix |
|---|---|---|
| `LightSheetControl.mlapp`, `dynamic_focus` (Entropy autofocus) | Sent an extra `1TP?` query to the detection-lens motor and never read the reply. Each Entropy autofocus left one stale reply in the serial buffer, so every later lens-position read returned an old value, and the lag grew with each call. | Removed that query. |
| `selfmade/getpos.m` | Parsed motor replies in scientific notation wrongly: `1TP1.5e-04` was read as 1.5 mm. | Parses the whole number, and raises an error on an unreadable reply instead of returning a wrong value. Normal replies give the same result as before. |
| `createscanpatterncenterButtonPushed` | Creating a new scan pattern kept the tile start/end data from the previous pattern. | Clears `app.checkpoints_multipletile` and resets the tile-status text. |

### Features disabled (not used any more)
The code was commented out, not deleted, so it can be restored.

- **save_D** (`save_DButtonPushed`)
- **Rotation / T stage**: `Button_7Pushed`, `Button_8Pushed` and
  `Rotation_stepDropDownValueChanged`, plus the T-position reads in `startupFcn` and
  `GetPositionButtonPushed`
- **AFG table** (`UITable_afgCellEdit`). Offsets edited in the table were never applied
  anyway. The AFG parameters still load from `states_record.xlsx` sheet 4 into
  `app.state_afg` and are used as before. The imaging log
  (`imaging_params_*.xlsx`, sheet `3_AFG`) is now written from `app.state_afg`.
- **Histogram** (`SnapHistogramButtonPushed`). It always failed because
  `TargetIntensityEditField` does not exist.
- **Keyboard shortcuts** (`UIFigureKeyPress`). Keys `a`/`d`/`w`/`s` failed because
  `movecheckpoints1x6Spinner` does not exist.
- **Galvo_Z column** of the path and offset tables. The column is locked, and the edit
  branch that used the missing `galvo_ZSlider` is commented out.

The code no longer refers to the UI controls of these features, so they can now be
deleted in App Designer (see TODO).

### Backups made today (`_archive/MMcodeOrcaV2/`)
- `LightSheetControl_before_1TP_fix.mlapp`
- `LightSheetControl_before_hide_saveD_rotation.mlapp`
- `LightSheetControl_before_afg_hist_keys_galvoZ_scanpattern.mlapp`
- `LightSheetControl_before_remove_refs.mlapp`
- `selfmade/getpos_before_fix.m`

### Checks
After each `.mlapp` edit, the code in `appModel.mat` and in `document.xml` was compared:
75 callbacks, no differences. `checkcode` reported no syntax errors and the same
number of warnings as before (367). None of the changes have been tested on the
microscope yet.

### TODO
- [x] (done 2026-11-04) (added 2026-11-04) In App Designer Design View, add two buttons (e.g. in the M-by-N tiles
      panel, next to "save checkpoints"), add a ButtonPushed callback to each and type one line:
      "export tiles" -> `exportTiles(app);`, "load tiles" -> `importTiles(app);`. Save, then check
      `minimumSupportedMATLABRelease` is still R2018a.
- [x] (done 2026-11-04) (added 2026-11-04, decided by Fengyi) Delete the colleague's test controls next to "Live
      View Buttons" in Design View: `SaveImAFG2Button`, `SaveImCamButton`, `TestTriggerButton`,
      `AFG_Manual_mWEditField` (+ label), `RunAutoFocusButton`. Keep `ShowGridCheckBox`, `SvAFG2`
      and `StopAnalog`. Then (Claude, by script) delete the callbacks left behind and the
      property `isAnalogMode` (only those callbacks use it). Checked: none of these controls
      is used by the 640 nm Analog imaging.
      **Do not change the 640 nm Analog mode** (Mode 640nm = Analog in "start image all tiles":
      the 640 nm channel is imaged at two light intensities, for samples with poor antibody
      penetration; very important to Fengyi). No auto-restore in the imaging `catch` either.
- [ ] In App Designer Design View, delete the unused controls and save:
      `UITable_afg`, `SnapHistogramButton`, `save_DButton`, `nm_D488`, `nm_D561`,
      `nm_D640`, `nm_DEditFieldLabel`, `nm_DEditField_2Label`, `nm_DEditFieldLabel_2`,
      `Button_7`, `Button_8`, `Rotation_stepDropDown`, `Rotation_stepDropDownLabel`,
      `Stage_HardwareT_EditField`, `TEditFieldLabel`. Then delete any callbacks they
      leave behind.
- [x] Check `config/configuration_03132026.cfg` against the microscope PC (done 2026-11-04:
      identical, it is the only cfg there).
- [x] Copy `javaclasspath.txt` from the microscope PC's MATLAB `prefdir` into `config/`
      (done 2026-11-04; that PC has no `librarypath.txt`).
- [ ] Delete the old `app_for_lightsheet_V2_main_autofocus_autopower_V5.mlapp` if it is still there.
- [ ] Make the first git commit and push to `github.com/fengyiyu1234/light_sheet_system` (private).
- [ ] Copy the updated files to the microscope PC and test: start-up, Live View, autofocus
      (both methods), create scan pattern, and a short multi-tile run.
      (2026-11-05: multi-tile run with skip tile OK on commit `cc5a716`. Still to test:
      `bb6395f` export/import tiles, Paint grid, log file; the `applyLayout` window;
      bug 9 with a non-square grid.)
- [x] Update the known-bugs table in `docs/V5_app_guide.md` (done 2026-11-04).
- [ ] Check on the microscope whether pressing Up changes the exposure to 40 ms (only
      `UpButtonPushed` sets it), and decide whether to keep that line.
- [ ] Split the app code (added 2026-11-04). **Start only after the microscope test above
      passes** and that version is committed. One step at a time; test each step before the next:
  1. [ ] Merge `Up/Down/Left/Right` into one method `moveTile(app, dx, dz)`; each callback
         becomes one line. Small and low-risk, so it is a good first try of the workflow.
  2. [ ] In `startimagealltilesButtonPushed`, move the imaging of one tile for one colour into
         one function (488/561/730 share it; 640 Analog keeps its own extra part). Biggest gain:
         a fix is then made once, not four times.
  3. [ ] Split the other long callbacks (`SvAFG2ButtonPushed`, `SaveImCamButtonPushed`,
         `EnableCamButtonPushed`) only when they next need a change.
  - Prefer plain `.m` files in `selfmade/` for the moved logic, so they can be edited without
    syncing `appModel.mat` and tested on the Mac with a fake app.

### Known bugs still open
- `StopAnalogButtonPushed` and the end of `SvAFG2ButtonPushed` call
  `ChangePowerObis(lz, 1, target_mW)` with the arguments in the wrong order, so the
  640 nm laser goes back to 1 mW.
- `RollScanButtonValueChanged` writes to `controlParameters.afg` without `app.`, so
  Roll Scan errors out.
- (fixed 2026-11-05) Tenengrad autofocus does not pause after its final lens move.
- The `catch` block of `startimagealltilesButtonPushed` checks
  `exist('app.waitbar','var')`, which is always false, so the progress window stays
  open after an error.
- In the imaging log xlsx, the start/end/slice grids are reshaped in the wrong
  orientation. This affects the log only, not the images.
- Paint Mode allocates a very large canvas (about 14.8 GB), and `imshow` is called
  without `Parent`.
- Others are listed in `docs/V5_app_guide.md`, section 6. (Reset save folder, camera
  timeout and cancelling `uigetdir` were fixed on 2026-11-04.)
