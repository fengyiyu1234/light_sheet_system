function applyLayout(app)
% APPLYLAYOUT  Arrange LightSheetControl by workflow (called once from startupFcn).
%
%   (2026-12-02) Layout v3 ("modern" design agreed with Fengyi on the design canvas),
%   2 columns since v3.1 (same day; the 3-column v3: _archive/.../applyLayout_before_2col.m);
%   v3.2 (same day): line icons on the buttons (SVG written per theme, see ico / applyIcons /
%   iconSvg; the full name is the tooltip), buttons in their own colour (c.btn), Paint in
%   the Live channel tool row, Fengyi's canvas layout of 1 Move / Save / Beam, more themes
%   (after VS Code, GitHub, One Dark, Dracula, Nord, Monokai, Solarized, macOS Terminal);
%   v3.3/v3.4 (same day): Acquisition | Live channel side by side, Beam alignment below
%   filling the rest of column 1; the HDR list is always visible as a 4 x 2 table:
%     top bar  : title, colour theme, Shutter, one Live View button (open / stop)
%     column 1 : Acquisition (save folder, colors + power/exposure, 640 nm mode, HDR table
%                (rows = wavelengths, mW / ms; edits written back to HDPRTable), Test
%                matrix / Stop Analog, z step, AF step + method)
%                | Live channel (filter and channel as button rows; laser power with arrows; exposure,
%                contrast; AFG scan, save image, grid; Paint, centre, save Paint)
%                Beam alignment (galvo X/Y, excitation and detection lens as 2 x 2 cards
%                with arrows only, reset galvo + save offset, offset table)
%     column 2 : Tile pattern (V x H, create pattern, tiles drawn where they are on the
%                sample, 3 rows visible, click a tile -> "Move the stage to tile N?")
%                Tile Z & focus (tile, 1 Move: arrows + depth buttons + position, Min Z,
%                X / Y / Z step drop-downs (Z = depth, keys 1-6); 2 Fine focus with a step
%                drop-down; 3 Save)
%                Reset / Start imaging all tiles
%   Every module can be collapsed (click its title); the width of column 1 can be dragged
%   (the bar between the columns; double-click = default width). Theme, collapsed modules
%   and width are kept with setpref('LightSheetControl', ...).
%   As before (v1 2026-11-04, v2 2026-11-20) the Design View layout and the callbacks are
%   not changed: existing components only get a new Parent / Layout and a few display
%   properties. New buttons call the existing callbacks (or app methods). Components not
%   used any more are moved into a hidden panel (they still exist and keep their values:
%   the code reads e.g. galvo_XSlider, movetotileSpinner, TileTable, UITable_path).
%   Values shown by the new layout (positions, galvo, lens, tile, Live View state) are
%   refreshed by a small timer (UI only, no hardware access), stopped when the window closes.
%   The window stays the left half of a 1920 x 1080 screen; Live View / Paint on the right.
%   To go back to the Design View layout, remove the applyLayout(app) line in startupFcn.
%   The previous version: _archive/MMcodeOrcaV2/selfmade/applyLayout_before_v3_modern.m.
%   Needs MATLAB R2023a or newer (uihtml events, uifigure Theme); this file stays ASCII.
%
%   BRANCH matlab-r2019a (2026-12-04): this copy runs in MATLAB R2019a. Same layout, same
%   components and callbacks as v3.5 on the main branch; only what R2019a cannot do is
%   replaced (search for "R2019a" below):
%     - 'fit' grid sizes -> fixed pixel widths; uitable '1x' columns -> pixel widths
%       (recomputed when column 1 is dragged, see tableWidths)
%     - grid layouts have no BackgroundColor (they show the panel / window behind them)
%     - SVG icons -> PNG icons in the theme colour (masks in iconMasks.m, drawn from the
%       same SVG icons); the camera icon is written as PNG too
%     - tile grid: uihtml (tileGrid.html) -> one button per tile in a scrollable grid
%       (same placement, colours, texts; click = "Move the stage to tile N?")
%     - column drag bar: uipanel has no ButtonDownFcn -> window WindowButtonDownFcn
%     - no uifigure Theme: fields, drop-downs, tables, labels get the theme colours here
%     - no WordWrap: the tile focus line is wrapped by syncUi

fig = app.UIFigure;
fig.Position = [1 41 960 960];          % left half of the screen, above the taskbar
prefs = loadPrefs();

S = struct();
S.app = app;
S.mods = struct();
S.last = struct();
S.themeKey = prefs.theme;
S.widths = prefs.w1;            % width of column 1 (column 2 takes the rest)
S.defaultWidths = 466;
S.accentButtons = gobjects(0);
S.softButtons = gobjects(0);
S.boxes = gobjects(0);
S.grids = gobjects(0);
S.flatButtons = gobjects(0);
S.mutedLabels = gobjects(0);
S.icons = struct('h', {}, 'name', {}, 'size', {}, 'onAccent', {});   % see ico / applyIcons

% hidden panel for the components that are not shown any more
bin = uipanel(fig, 'Visible', 'off', 'Position', [1 1 20 20]);

root = uigridlayout(fig, [2 1], 'RowHeight', {40, '1x'}, 'ColumnWidth', {'1x'}, ...
    'Padding', [6 6 6 6], 'RowSpacing', 6);
S.root = root;

%% top bar
top = uigridlayout(root, [1 6], 'ColumnWidth', {150, '1x', 46, 170, 104, 132}, ...   % (R2019a: no 'fit')
    'RowHeight', {'1x'}, 'Padding', [6 4 6 4], 'ColumnSpacing', 8);
S.top = top;
S.titleLabel = uilabel(top, 'Text', 'LightSheetControl', 'FontSize', 15, 'FontWeight', 'bold');
uilabel(top, 'Text', '');
S.mutedLabels(end+1) = uilabel(top, 'Text', 'Theme', 'HorizontalAlignment', 'right');
themes = themeList();
S.themeDrop = uidropdown(top, 'Items', themes(:, 2)', 'ItemsData', themes(:, 1)', ...
    'Value', prefs.theme, 'ValueChangedFcn', @(src, ~) setTheme(app, src.Value));
put(app.ShutterButton, top, 1, 5);
S = ico(S, app.ShutterButton, 'aperture', 'Shutter open / close', 'Shutter');
S.liveButton = uibutton(top, 'Text', 'Live View', 'FontWeight', 'bold', ...
    'ButtonPushedFcn', @(~, ~) toggleLiveView(app));
S.accentButtons(end+1) = S.liveButton;
S = ico(S, S.liveButton, 'video', ['Open the camera Live View (Enable Camera) / stop it ', ...
    '(Disable Camera: shutter and lasers stay as they are)'], 'Live View', 16, true);
hide(bin, app.EnableCam, app.DisableCam);

%% body: 2 columns with 1 drag bar (2026-12-02: was 3 columns)
body = uigridlayout(root, [1 3], 'ColumnWidth', {S.widths(1), 10, '1x'}, ...
    'RowHeight', {'1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 0);
S.body = body;
nRows = [2 3];   % column 1: [Acquisition | Live channel (+ Paint)] side by side, Beam alignment;
                 % column 2: Tile pattern, Tile Z & focus, Reset / Start
for k = 1:2
    S.cols(k) = uigridlayout(body, [nRows(k) 1], 'ColumnWidth', {'1x'}, ...
        'RowHeight', num2cell(100 * ones(1, nRows(k))), ...
        'Padding', [2 2 4 2], 'RowSpacing', 8, 'Scrollable', 'on');
    S.cols(k).Layout.Row = 1;
    S.cols(k).Layout.Column = 2*k - 1;
end
% (Fengyi's canvas layout, 2026-12-02) Acquisition and Live channel side by side in column 1:
% two sub-columns S.cols(3) and S.cols(4); setModule gives both modules the same height
S.pair = uigridlayout(S.cols(1), [1 2], 'ColumnWidth', {'1x', '1x'}, 'RowHeight', {'1x'}, ...
    'Padding', [0 0 0 0], 'ColumnSpacing', 8);
S.pair.Layout.Row = 1;
for k = 3:4
    S.cols(k) = uigridlayout(S.pair, [2 1], 'ColumnWidth', {'1x'}, 'RowHeight', {100, '1x'}, ...
        'Padding', [0 0 0 0], 'RowSpacing', 0);
    S.cols(k).Layout.Row = 1;
    S.cols(k).Layout.Column = k - 2;
end
bar = uipanel(body, 'BorderType', 'none', 'Tooltip', 'Drag to change the column width (double-click: default)');
bar.Layout.Row = 1;
bar.Layout.Column = 2;
% (R2019a: a uipanel in a uifigure has no ButtonDownFcn; the window's button-down callback
% starts the drag when the click is on the bar, see figButtonDown)
fig.WindowButtonDownFcn = @(~, ~) figButtonDown(app);
S.bars = bar;
body.RowHeight = {'1x'};   % (auto-placement may have added rows)

%% column 1: Acquisition (Reset / Start are at the bottom of column 2)
[S, g] = addModule(S, app, 'acq', 'Acquisition', 3, 1, 520, ...
    {24, 18, 24, 24, 24, 24, '1x', 24, 118, 24, '1x', 24, 24, 14}, {'1x'});
row = uigridlayout(g, [1 3], 'ColumnWidth', {32, '1x', 32}, 'Padding', [0 0 0 0], 'ColumnSpacing', 4);
row.Layout.Row = 1;
S.grids(end+1) = row;
put(app.ImagesavingdirectoryButton, row, 1, 1);
S = ico(S, app.ImagesavingdirectoryButton, 'folder', 'Choose the folder for the images');
put(app.pathEditField, row, 1, 2);
put(app.OpenPathButton, row, 1, 3);
S = ico(S, app.OpenPathButton, 'open', 'Open this folder in Explorer');
hdr = uigridlayout(g, [1 3], 'ColumnWidth', {'1x', 58, 58}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
hdr.Layout.Row = 2;
S.grids(end+1) = hdr;
S.mutedLabels(end+1) = uilabel(hdr, 'Text', 'Channel', 'FontSize', 11);
S.mutedLabels(end+1) = uilabel(hdr, 'Text', 'Power mW', 'FontSize', 11);
S.mutedLabels(end+1) = uilabel(hdr, 'Text', 'Exp. ms', 'FontSize', 11);
colors = {'488', '561', '640', '730'};
for i = 1:4
    r = uigridlayout(g, [1 3], 'ColumnWidth', {'1x', 58, 58}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
    r.Layout.Row = 2 + i;
    S.grids(end+1) = r;
    put(app.(['W' colors{i} 'nmCheckBox']), r, 1, 1);
    app.(['W' colors{i} 'nmCheckBox']).Text = [colors{i} ' nm'];
    put(app.(['Power_' colors{i} 'EditField']), r, 1, 2);
    put(app.(['Exposure_' colors{i} 'EditField']), r, 1, 3);
    hide(bin, app.(['Power_' colors{i} 'EditFieldLabel']), app.(['Exposure_' colors{i} 'EditFieldLabel']));
end
hide(bin, app.ChoosewhichcolortoimageLabel);
r = uigridlayout(g, [1 2], 'ColumnWidth', {'1x', 96}, 'Padding', [0 0 0 0]);
r.Layout.Row = 8;
S.grids(end+1) = r;
put(app.Mode640nmDropDownLabel, r, 1, 1);
app.Mode640nmDropDownLabel.Text = '640 nm mode';
app.Mode640nmDropDownLabel.HorizontalAlignment = 'left';
put(app.Mode640nmDropDown, r, 1, 2);
% 640 nm Analog list and tools: always shown (2026-12-02; CLAUDE.md rule 7: the Analog code
% is not touched; the 640 mode drop-down had no callback, the new one only changes the display)
% HDR list shown transposed (2026-12-02): rows = colors, columns = mW / ms, so the lists fit
% the narrow column. HDPRTable stays (hidden) and keeps the data: the Analog code reads it
% as before; syncUi copies it into this view, an edit here is written back (hdrViewEdit).
S.hdrView = uitable(g, 'Data', cell(4, 2), 'ColumnName', {'mW'; 'ms'}, ...
    'RowName', {'488'; '561'; '640'; '730'}, 'ColumnEditable', [true true], ...
    'ColumnWidth', {70, 70}, 'FontSize', 10, ...   % (R2019a: no '1x' columns; see tableWidths)
    'Tooltip', ['Analog 640 nm: image powers (mW) and exposures (ms), e.g. "1, 5, 20"; ', ...
    'one image set per power x exposure (the 640 nm row is used)'], ...
    'CellEditCallback', @(~, evt) hdrViewEdit(app, evt));
S.hdrView.Layout.Row = 9;
hide(bin, app.HDPRTable);
r = uigridlayout(g, [1 2], 'ColumnWidth', {'1x', '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
r.Layout.Row = 10;
S.grids(end+1) = r;
put(app.SvAFG2Button, r, 1, 1);
S = ico(S, app.SvAFG2Button, 'play', 'Analog 640 nm: image the power x exposure matrix here', 'Test matrix');
put(app.StopAnalogButton, r, 1, 2);
S = ico(S, app.StopAnalogButton, 'stop', 'Stop the Analog 640 nm run', 'Stop Analog');
hide(bin, app.ListofLaserPowerstogenerateHDRimageMin1Max20Label);
app.Mode640nmDropDown.ValueChangedFcn = @(~, ~) analogView(app);
r = uigridlayout(g, [1 4], 'ColumnWidth', {62, 46, '1x', 50}, 'Padding', [0 0 0 0], 'ColumnSpacing', 4);   % (R2019a: no 'fit')
r.Layout.Row = 12;
S.grids(end+1) = r;
put(app.z_step_sizeumLabel, r, 1, 1);
app.z_step_sizeumLabel.Text = 'z step um';
app.z_step_sizeumLabel.HorizontalAlignment = 'left';
put(app.zstack_distanceum, r, 1, 2);
put(app.AutoFocusStepSizeumEditFieldLabel, r, 1, 3);
app.AutoFocusStepSizeumEditFieldLabel.Text = 'AF step';
app.AutoFocusStepSizeumEditFieldLabel.HorizontalAlignment = 'right';
app.AutoFocusStepSizeumEditFieldLabel.Tooltip = ['Autofocus every this many um of the z-stack ', ...
    '(every round(AF / z step) layers; less than half a z step: no autofocus)'];
put(app.AutoFocusStepSizeumEditField, r, 1, 4);
r = uigridlayout(g, [1 2], 'ColumnWidth', {70, '1x'}, 'Padding', [0 0 0 0]);   % (R2019a: no 'fit')
r.Layout.Row = 13;
S.grids(end+1) = r;
put(app.AutoFocusDropDownLabel, r, 1, 1);
app.AutoFocusDropDownLabel.Text = 'AF method';
put(app.AutoFocusDropDown, r, 1, 2);
S.afHint = uilabel(g, 'Text', '', 'FontSize', 10, 'FontColor', [0.85 0.2 0.2]);
S.afHint.Layout.Row = 14;

%% column 1, right of Acquisition: Live channel (with Paint at the bottom; no Paint module)
% (2026-12-03, Fengyi's canvas edit, artboard "v3.5") top to bottom: filter buttons,
% "Channel" + wavelength buttons, "Power level" + - [mW] +,
% Exp. ms / Contrast on two rows, tools, Paint; groups evenly spaced ('1x' gaps)
% (2026-12-03, Fengyi) channel and filter are buttons of the same size, two per row (click = select,
% click on the selected one = None) instead of drop-downs; the light path drop-down is hidden
% (only 'path1'). The drop-downs stay (hidden) and keep the value: a click sets the value and
% runs the drop-down's callback, as choosing it in the drop-down did (see pickItem / paintPicks).
[S, g] = addModule(S, app, 'live', 'Live channel', 4, 1, 196, ...
    {109, 6, 78, 8, 54, '1x', 62, '1x', 38, 12, 34}, {'1x'});
chan = {'488nm', '488 nm'; '561nm', '561 nm'; '640nm', '640 nm'; '730nm', '730 nm'};
filt = {'525/39nm', '525/39', 'Filter 525/39 nm'; '593/40nm', '593/40', 'Filter 593/40 nm'; ...
    '676/37nm', '676/37', 'Filter 676/37 nm'; '785/62nm', '785/62', 'Filter 785/62 nm'; ...
    'multi_notch', 'Notch', 'Filter: reject 488/561/640 nm (multi-notch)'};
[S, S.chanBtns] = addPickRow(S, app, g, 3, 'Channel', app.Lightwavelight, chan(:, 1), chan(:, 2), ...
    strcat({'Channel '}, chan(:, 2), {' (click again: None, lasers off)'}));
[S, S.filtBtns] = addPickRow(S, app, g, 1, 'Filter', app.Filterwheel, filt(:, 1), filt(:, 2), ...
    strcat(filt(:, 3), {' (click again: None)'}));
hide(bin, app.WavelengthLabel, app.LightPathDropDownLabel, app.LaserPowermWEditFieldLabel, ...
    app.FilterwheelDropDownLabel, app.Lightwavelight, app.Filterwheel, app.LightPathDropDown);
% "Power level", then  - [ value ] +  mW   (short, left aligned)
pg = uigridlayout(g, [2 1], 'RowHeight', {16, 32}, 'Padding', [0 0 0 0], 'RowSpacing', 6);
pg.Layout.Row = 5;
S.grids(end+1) = pg;
S.mutedLabels(end+1) = uilabel(pg, 'Text', 'Power level', 'FontSize', 12, 'FontWeight', 'bold');
r = uigridlayout(pg, [1 5], 'ColumnWidth', {30, 70, 30, 26, '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 4);   % (R2019a: no 'fit')
r.Layout.Row = 2;
S.grids(end+1) = r;
b = uibutton(r, 'ButtonPushedFcn', @(~, ~) powerStep(app, -0.5));
S = ico(S, b, 'minus', '');
put(app.LaserPower, r, 1, 2);
app.LaserPower.FontSize = 14;
app.LaserPower.HorizontalAlignment = 'center';
app.LaserPower.Tooltip = 'Laser power (mW): type a number or use - / +';
b = uibutton(r, 'ButtonPushedFcn', @(~, ~) powerStep(app, 0.5));
S = ico(S, b, 'plus', '');
S.mutedLabels(end+1) = uilabel(r, 'Text', 'mW', 'Tooltip', 'Laser power of the Live channel (mW)');
% exposure above contrast (labels and fields in one column each)
r = uigridlayout(g, [2 3], 'ColumnWidth', {56, 56, '1x'}, 'RowHeight', {28, 28}, ...
    'Padding', [0 0 0 0], 'ColumnSpacing', 4, 'RowSpacing', 6);
r.Layout.Row = 7;
S.grids(end+1) = r;
put(app.Exposure_timeEditFieldLabel, r, 1, 1);
app.Exposure_timeEditFieldLabel.Text = 'Exp. ms';
app.Exposure_timeEditFieldLabel.HorizontalAlignment = 'left';
put(app.Exposure_timeEditField, r, 1, 2);
put(app.ImagecontrastLabel, r, 2, 1);
app.ImagecontrastLabel.Text = 'Contrast';
app.ImagecontrastLabel.HorizontalAlignment = 'left';
put(app.Imagecontrast, r, 2, 2);
% tools: AFG scan, save image, grid
% (2026-12-03, Fengyi) AFG scan button larger, with "AFG" on it
r = uigridlayout(g, [1 4], 'ColumnWidth', {92, 38, 56, '1x'}, 'RowHeight', {'1x'}, ...   % (R2019a: no 'fit')
    'Padding', [0 0 0 0], 'ColumnSpacing', 6);
r.Layout.Row = 9;
S.grids(end+1) = r;
put(app.AFG_scanButton, r, 1, 1);
S = ico(S, app.AFG_scanButton, 'activity', 'AFG scan on / off', 'AFG', 18);
app.AFG_scanButton.FontSize = 13;
app.AFG_scanButton.FontWeight = 'bold';
put(app.SaveImage, r, 1, 2);
S = ico(S, app.SaveImage, 'image', 'Save image (one path)');
put(app.ShowGridCheckBox, r, 1, 3);
app.ShowGridCheckBox.Text = 'Grid';
app.ShowGridCheckBox.Tooltip = 'Show a grid on the Live View';
% (2026-12-04, Fengyi) Grid = a faint 20 x 20 grid over the whole Live View image (liveGrid);
% the original callback still runs (flag_show_grid), its magenta centre cross stays hidden
gridFcn = app.ShowGridCheckBox.ValueChangedFcn;
app.ShowGridCheckBox.ValueChangedFcn = @(src, evt) liveGrid(app, gridFcn, src, evt);
% rows evenly spaced ('1x' gaps); Paint at the bottom, a thin line in the gap above it
r = uigridlayout(g, [1 4], 'ColumnWidth', {80, 36, 36, '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
r.Layout.Row = 11;
S.grids(end+1) = r;
sg = uigridlayout(g, [3 1], 'RowHeight', {'1x', 1, '1x'}, 'Padding', [0 0 0 0], 'RowSpacing', 0);
sg.Layout.Row = 10;
S.grids(end+1) = sg;
sep = uipanel(sg, 'BorderType', 'none');
sep.Layout.Row = 2;
S.separators = sep;
put(app.PaintButton, r, 1, 1);
S = ico(S, app.PaintButton, 'brush', ['Paint overview on / off (Paint on: the arrows move ', ...
    'the Paint view, the depth buttons and J / K are off)'], 'Paint');
put(app.CenterButton, r, 1, 2);
S = ico(S, app.CenterButton, 'center', 'Move the stage to the centre of the painted area');
put(app.SavepaintButton, r, 1, 3);
S = ico(S, app.SavepaintButton, 'save', 'Save the Paint image');
paintFcn = app.PaintButton.ValueChangedFcn;
app.PaintButton.ValueChangedFcn = @(src, evt) paintToggled(app, paintFcn, src, evt);
hide(bin, app.PaintModePanel, app.UpButton, app.DownButton, app.LeftButton, app.RightButton);

%% column 1: Beam alignment (galvo X/Y and lenses as cards in 2 x 2, arrows only)
[S, g] = addModule(S, app, 'beam', 'Beam alignment', 1, 2, 560, ...
    {'1x', '1x', 28, 118, 26}, {'1x', '1x'});   % fills column 1 below the pair (row 5: import / export offsets; 2026-12-04: rows 3-4 were 32, 128)
S.mods.beam.fill = true;   % open: takes the rest of column 1 ('1x')
stepItems = {'0.1', '0.05', '0.01', '0.005', '0.001'};   % galvo step (V), as in v2
[S, S.galvoX, ddX] = addCard(S, g, [1 1], 'Galvo X', 'V', stepItems, '0.01');
[S, S.galvoY, ddY] = addCard(S, g, [1 2], 'Galvo Y', 'V', stepItems, '0.01');
S.galvoX.minus.ButtonPushedFcn = @(~, ~) galvoStep(app, 'X', -str2double(ddX.Value));
S.galvoX.plus.ButtonPushedFcn  = @(~, ~) galvoStep(app, 'X',  str2double(ddX.Value));
S.galvoY.minus.ButtonPushedFcn = @(~, ~) galvoStep(app, 'Y', -str2double(ddY.Value));
S.galvoY.plus.ButtonPushedFcn  = @(~, ~) galvoStep(app, 'Y',  str2double(ddY.Value));
[S, S.ext] = addLensCard(S, g, [2 1], 'Excitation lens', app.leftButtonExt, app.rightButtonExt, app.ExtStepsizeDropDown);
[S, S.det] = addLensCard(S, g, [2 2], 'Detection lens', app.leftButtonObj, app.rightButtonObj, app.ObjStepsizeDropDown);
hide(bin, app.galvo_XSlider, app.galvo_XSliderLabel, app.galvo_YSlider, app.galvo_YSliderLabel, ...
    app.ExtStepsizeDropDownLabel, app.ObjStepsizeDropDownLabel, app.ExcitationLensandDetectionLensPanel);
% (Fengyi's canvas edit) reset galvo and save offset in one row above the offset table;
% (2026-12-04, Fengyi) Save offset at the left edge of the table, Reset galvo (rarely used) at the right
r = uigridlayout(g, [1 3], 'ColumnWidth', {170, '1x', 130}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
r.Layout.Row = 3; r.Layout.Column = [1 2];
S.grids(end+1) = r;
put(app.Reset_galvo_XYButton, r, 1, 3);
S = ico(S, app.Reset_galvo_XYButton, 'reset', 'Galvo X and Y back to 0 V', 'Reset galvo');
put(app.saveoffsetfordifferentcolorButton, r, 1, 1);
% (2026-12-06, Fengyi) same colour as Start imaging all tiles (accent button, icon in the accent text colour)
S.accentButtons(end+1) = app.saveoffsetfordifferentcolorButton;
S = ico(S, app.saveoffsetfordifferentcolorButton, 'save', ...
    'Save the galvo and lens values as the offset of this color', 'Save offset', 16, true);
% offset table (rows = items, columns = colors); UITable_offset stays hidden with the data
app.OffsetView = uitable(g, 'Data', zeros(4, 4), ...
    'RowName', {'GalvoX'; 'GalvoY'; 'Det'; 'Ext'}, ...
    'ColumnName', {'488'; '561'; '640'; '730'}, 'ColumnEditable', true(1, 4), ...
    'ColumnWidth', {90, 90, 90, 90}, 'FontSize', 11, ...   % (R2019a: no '1x' columns; see tableWidths)
    'CellEditCallback', @(src, event) offsetViewEdit(app, event));
app.OffsetView.Layout.Row = 4;
app.OffsetView.Layout.Column = [1 2];
% (2026-12-04, Fengyi) import / export the offsets of all colors (offsetsImport / offsetsExport)
r = uigridlayout(g, [1 3], 'ColumnWidth', {150, 150, '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
r.Layout.Row = 5; r.Layout.Column = [1 2];
S.grids(end+1) = r;
b = uibutton(r, 'ButtonPushedFcn', @(~, ~) offsetsImport(app));
S = ico(S, b, 'import', '', 'Import offsets');
b = uibutton(r, 'ButtonPushedFcn', @(~, ~) offsetsExport(app));
S = ico(S, b, 'export', '', 'Export offsets');
hide(bin, app.UITable_path, app.UITable_motor, app.UITable_offset, ...
    app.RollSlider, app.RollSliderLabel, app.RollScanButton);

%% column 2: Tile pattern
% (2026-12-03, Fengyi's canvas edit, artboard "v3.5") row 1: V x H, checkpoints, Create
% pattern; row 2: Import / Export tiles, Lock at the right; tile grid 246 px (the module is
% 30 px taller than before; moduleHeight sums the fixed rows)
[S, g] = addModule(S, app, 'tiles', 'Tile pattern', 2, 1, 300, {24, 26, 260}, {'1x'});
r = uigridlayout(g, [1 9], 'ColumnWidth', {32, 34, 56, 34, 58, 34, 8, 140, '1x'}, ...   % (R2019a: no 'fit')
    'Padding', [0 0 0 0], 'ColumnSpacing', 4);
r.Layout.Row = 1;
S.grids(end+1) = r;
put(app.VerticaltileEditFieldLabel, r, 1, 1);
app.VerticaltileEditFieldLabel.Text = 'Vert.';
put(app.VerticaltileEditField, r, 1, 2);
put(app.HorizontaltileEditFieldLabel, r, 1, 3);
app.HorizontaltileEditFieldLabel.Text = 'x  Horiz.';
put(app.HorizontaltileEditField, r, 1, 4);
put(app.CheckPointsEditFieldLabel, r, 1, 5);
app.CheckPointsEditFieldLabel.Text = 'Checkpts';
put(app.CheckPointsEditField, r, 1, 6);
put(app.createscanpatterncenterButton, r, 1, 8);
S = ico(S, app.createscanpatterncenterButton, 'gridplus', ...
    'Create the V x H tile pattern around the current position', 'Create pattern');
r = uigridlayout(g, [1 6], 'ColumnWidth', {110, 110, 8, 34, 20, '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);   % (R2019a: no 'fit')
r.Layout.Row = 2;
S.grids(end+1) = r;
put(app.importtilesButton, r, 1, 1);
S = ico(S, app.importtilesButton, 'import', 'Import a tile list (file)', 'Import tiles');
put(app.exporttilesButton, r, 1, 2);
S = ico(S, app.exporttilesButton, 'export', 'Export the tile list (file)', 'Export tiles');
put(app.StatusLampLabel, r, 1, 4);
app.StatusLampLabel.Text = 'Lock';
put(app.StatusLamp, r, 1, 5);
app.StatusLamp.Tooltip = 'Green: only depth moves allowed';
hide(bin, app.GreensignalwillblockmotionexceptinzaxisLabel);
% (R2019a: no uihtml) the tile grid is a scrollable grid of buttons, one per tile, in a
% panel with the colour of the HTML page (drawTileGrid; tileGrid.html is not used here)
S.tilePanel = uipanel(g, 'BorderType', 'none');
S.tilePanel.Layout.Row = 3;
S.tileGrid = uigridlayout(S.tilePanel, [1 1], 'RowHeight', {56}, 'ColumnWidth', {'1x'}, ...
    'Padding', [4 4 4 4], 'RowSpacing', 4, 'ColumnSpacing', 4, 'Scrollable', 'on');
S.tileBtns = gobjects(0);
S.tileShape = [];
S.tileEmpty = uilabel(S.tileGrid, 'Text', 'No scan pattern yet: Create pattern or Import tiles.', ...
    'FontSize', 12);
S.mutedLabels(end+1) = S.tileEmpty;
% the old row table stays (hidden): refreshTileTable fills it, the grid above shows it
app.TileTable = uitable(bin, 'ColumnName', {'#'; 'Start'; 'End'; '488'; '561'; '640'; '730'}, ...
    'RowName', {}, 'Data', cell(0, 7));
hide(bin, app.TileStatesTextAreaLabel, app.TileStatesTextArea);

%% column 2: Tile Z & focus
% (2026-12-02, Fengyi) names as on the sample: X / Y = lateral (stage X / stage Z),
% Z = depth (stage Y), as Min Z and the z step of the acquisition
[S, g] = addModule(S, app, 'tilez', 'Tile Z & focus', 2, 2, 0, {30, 196, 168, 20}, {'1x'});
% tile header: previous / current / next (the spinner is hidden; same function as before)
r = uigridlayout(g, [1 3], 'ColumnWidth', {36, '1x', 36}, 'Padding', [0 0 0 0]);
r.Layout.Row = 1;
S.grids(end+1) = r;
b = uibutton(r, 'ButtonPushedFcn', @(~, ~) tileStep(app, -1));
S = ico(S, b, 'left', '', '', 18);
S.tileLabel = uilabel(r, 'Text', 'Tile - / -', 'FontSize', 15, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'center');
b = uibutton(r, 'ButtonPushedFcn', @(~, ~) tileStep(app, 1));
S = ico(S, b, 'right', '', '', 18);
hide(bin, app.movetotileSpinnerLabel, app.movetotileSpinner);

% 1 Move (Fengyi's canvas layout): arrow pad | depth J / K | X, Y, Z step + position, Min Z
[S, mv] = addBox(S, g, 2, '1  Move', {'1x'}, {144, 54, '1x'});
pad = uigridlayout(mv, [4 3], 'ColumnWidth', {44, 44, 44}, 'RowHeight', {44, 44, 44, 14}, ...
    'Padding', [0 0 0 0], 'RowSpacing', 3, 'ColumnSpacing', 3);
pad.Layout.Row = 1; pad.Layout.Column = 1;
S.grids(end+1) = pad;
put(app.Button, pad, 1, 2);      % up    (X - step)
put(app.Button_3, pad, 2, 1);    % left  (Z + step)
put(app.GetPositionButton, pad, 2, 2);
put(app.Button_2, pad, 2, 3);    % right (Z - step)
put(app.Button_4, pad, 3, 2);    % down  (X + step)
S = ico(S, app.Button, 'up', '', '', 22);
S = ico(S, app.Button_4, 'down', '', '', 22);
S = ico(S, app.Button_3, 'left', '', '', 22);
S = ico(S, app.Button_2, 'right', '', '', 22);
S = ico(S, app.GetPositionButton, 'crosshair', 'Read the stage position', '', 20);
l = uilabel(pad, 'Text', 'XY stage, arrow keys', 'FontSize', 9, 'HorizontalAlignment', 'center');
l.Layout.Row = 4; l.Layout.Column = [1 3];
S.mutedLabels(end+1) = l;
dep = uigridlayout(mv, [3 1], 'RowHeight', {'1x', '1x', 14}, 'Padding', [0 0 0 0], 'RowSpacing', 3);
dep.Layout.Row = 1; dep.Layout.Column = 2;
S.grids(end+1) = dep;
% camera side (close, Z - step, Min Z) on top, away below (Fengyi, 2026-12-02)
put(app.Button_5, dep, 1, 1);
put(app.Button_6, dep, 2, 1);
app.Button_5.FontSize = 16;
app.Button_6.FontSize = 16;
app.Button_5.FontWeight = 'bold';
app.Button_6.FontWeight = 'bold';
app.Button_5.IconAlignment = 'top';
l = uilabel(dep, 'Text', 'depth', 'FontSize', 9, 'HorizontalAlignment', 'center');
l.Layout.Row = 3;
S.mutedLabels(end+1) = l;
% X / Y / Z step drop-downs, each with its position. The Z one is new: it shows the keys
% and sets the hidden Depth step drop-down (Inout_stepDropDown, whose Items the key code
% checks) and runs its callback, as the keys 1-6 do.
[~, ~, ~, keyMap] = shortcutKeys('');
zItems = app.Inout_stepDropDown.Items;
zText = zItems;
for i = 1:numel(zItems)
    j = find(strcmp(keyMap(:, 2), ['step:' zItems{i}]), 1);
    if ~isempty(j)
        zText{i} = sprintf('%s  [%s]', zItems{i}, upper(keyMap{j, 1}));
    end
end
% (2026-12-03) X / Y / Z step and Min Z: 4 rows spread evenly over the box height, 28 px, font 13
info = uigridlayout(mv, [7 4], 'ColumnWidth', {42, 92, '1x', 22}, ...   % (R2019a: no 'fit')
    'RowHeight', {28, '1x', 28, '1x', 28, '1x', 28}, 'Padding', [2 0 0 0], 'RowSpacing', 0, 'ColumnSpacing', 4);
info.Layout.Row = 1; info.Layout.Column = 3;
S.grids(end+1) = info;
put(app.Updown_stepDropDownLabel, info, 1, 1);
app.Updown_stepDropDownLabel.Text = [char(8597) ' step'];   % (2026-12-04, Fengyi) up / down arrow; was 'X step'
put(app.Updown_stepDropDown, info, 1, 2);
S.xVal = uilabel(info, 'Text', '-', 'FontName', 'Consolas', 'FontSize', 14, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'right', 'Tooltip', 'Stage X position (um)');
S.xVal.Layout.Row = 1; S.xVal.Layout.Column = 3;
put(app.Leftright_stepDropDownLabel, info, 3, 1);
app.Leftright_stepDropDownLabel.Text = [char(8596) ' step'];   % (2026-12-04, Fengyi) left / right arrow; was 'Y step'
put(app.Leftright_stepDropDown, info, 3, 2);
S.yVal = uilabel(info, 'Text', '-', 'FontName', 'Consolas', 'FontSize', 14, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'right', 'Tooltip', 'Y position (stage Z motor, um)');
S.yVal.Layout.Row = 3; S.yVal.Layout.Column = 3;
app.Updown_stepDropDown.Tooltip = 'Step of the up/down arrows (stage X)';
app.Leftright_stepDropDown.Tooltip = 'Step of the left/right arrows (stage Z motor)';
l = uilabel(info, 'Text', 'Z step');   % not bold (Fengyi, 2026-12-03)
l.Layout.Row = 5; l.Layout.Column = 1;
S.zStep = uidropdown(info, 'Items', zText, 'ItemsData', zItems, ...
    'Value', app.Inout_stepDropDown.Value, ...
    'Tooltip', 'Depth step of J / K (stage Y); keys 1-6 choose it too', ...
    'ValueChangedFcn', @(src, ~) depthStep(app, src.Value));
S.zStep.Layout.Row = 5; S.zStep.Layout.Column = 2;
S.zVal = uilabel(info, 'Text', '-', 'FontName', 'Consolas', 'FontSize', 14, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'right', 'Tooltip', 'Z position = depth (stage Y, um)');
S.zVal.Layout.Row = 5; S.zVal.Layout.Column = 3;
for k = 1:3   % unit in its own column, so the values can be large
    u = uilabel(info, 'Text', 'um', 'FontSize', 10);
    u.Layout.Row = 2 * k - 1; u.Layout.Column = 4;
    S.mutedLabels(end+1) = u;
end
for h = [app.Updown_stepDropDownLabel, app.Leftright_stepDropDownLabel, l]
    h.HorizontalAlignment = 'left';
end
for h = [app.Updown_stepDropDownLabel, app.Leftright_stepDropDownLabel, l, app.MinZEditFieldLabel, ...
        app.Updown_stepDropDown, app.Leftright_stepDropDown, S.zStep, app.MinZEditField]
    h.FontSize = 13;
end
put(app.MinZEditFieldLabel, info, 7, 1);
app.MinZEditFieldLabel.Text = 'Min Z';
app.MinZEditFieldLabel.HorizontalAlignment = 'left';
app.MinZEditFieldLabel.FontColor = [0.9 0.25 0.25];
app.MinZEditFieldLabel.FontWeight = 'bold';
% (2026-12-04, Fengyi) Min Z field wide enough for 6 digits: 96 px, over columns 2-4
mz = uigridlayout(info, [1 3], 'ColumnWidth', {96, 32, '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 4);
mz.Layout.Row = 7; mz.Layout.Column = [2 4];
S.grids(end+1) = mz;
put(app.MinZEditField, mz, 1, 1);
% (2026-12-04) no range for Min Z: the absolute stage coordinates are not reliable, so the
% Design View limits [-9000 0] could block a valid value
app.MinZEditField.Limits = [-Inf Inf];
app.MinZEditField.ValueDisplayFormat = '%.7g';   % 6 digits shown in full (not -1.235e+05)
b = uibutton(mz, 'ButtonPushedFcn', @(~, ~) minZHere(app));
S = ico(S, b, 'pin', 'Set Min Z = the current depth');
hide(bin, app.Inout_stepDropDownLabel, app.Inout_stepDropDown, app.StagepositionLabel, ...
    app.XEditFieldLabel, app.YEditFieldLabel, app.ZEditFieldLabel, ...
    app.Stage_HardwareX_EditField, app.Stage_HardwareY_EditField, app.Stage_HardwareZ_EditField);

% 2 Fine focus and 3 Save side by side
two = uigridlayout(g, [1 2], 'ColumnWidth', {'1x', '1x'}, 'RowHeight', {'1x'}, ...
    'Padding', [0 0 0 0], 'ColumnSpacing', 6);
two.Layout.Row = 3;
S.grids(end+1) = two;
% (2026-12-03) same row heights as 3 Save, so the rows of both boxes line up and fill them
% (Fengyi's canvas edit, 2026-12-03) lens row, step row and icons evenly spaced; the caption
% right under the icons (3 px)
[S, ff] = addBox(S, two, 1, '2  Fine focus', {26, '1x', 26, '1x', 36, 3, 26}, {'1x'});
ff.RowSpacing = 0;
ff.Parent.Parent.Layout.Column = 1;
r = uigridlayout(ff, [1 3], 'ColumnWidth', {36, '1x', 36}, 'Padding', [0 0 0 0], 'ColumnSpacing', 3);
r.Layout.Row = 1;
S.grids(end+1) = r;
b = uibutton(r, 'ButtonPushedFcn', @(~, ~) pressButton(app.leftButtonObj));
S = ico(S, b, 'left', '', '', 18);
S.focusValue = uilabel(r, 'Text', '-', 'FontName', 'Consolas', 'FontSize', 14, ...
    'FontWeight', 'bold', 'HorizontalAlignment', 'center');
b = uibutton(r, 'ButtonPushedFcn', @(~, ~) pressButton(app.rightButtonObj));
S = ico(S, b, 'right', '', '', 18);
% step drop-down (new): sets the detection lens step drop-down of the Beam alignment card
% (ObjStepsizeDropDown) and runs its callback
r = uigridlayout(ff, [1 5], 'ColumnWidth', {'1x', 26, 90, 70, '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 4);   % (R2019a: no 'fit')
r.Layout.Row = 3;
S.grids(end+1) = r;
S.mutedLabels(end+1) = uilabel(r, 'Text', 'step', 'FontSize', 10);
S.focusStepDrop = uidropdown(r, 'Items', app.ObjStepsizeDropDown.Items, ...
    'Value', app.ObjStepsizeDropDown.Value, 'Tooltip', 'Detection lens step (mm)', ...
    'ValueChangedFcn', @(src, ~) focusStepPicked(app, src.Value));
S.focusStep = uilabel(r, 'Text', '', 'FontSize', 10);
S.mutedLabels(end+1) = S.focusStep;
S.mutedLabels(end).Layout.Column = 4;   % step | drop-down | mm (value) centred (2026-12-03)
S.focusStepDrop.Layout.Column = 3;
S.mutedLabels(end-1).Layout.Column = 2;
% tile focus tools as icons (centred)
r = uigridlayout(ff, [1 5], 'ColumnWidth', {'1x', 40, 40, 40, '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 8);
r.Layout.Row = 5;
S.grids(end+1) = r;
b = uibutton(r, 'ButtonPushedFcn', @(~, ~) setTileFocus(app));
b.Layout.Column = 2;
S = ico(S, b, 'target', 'Set tile focus: this lens position for this tile and wavelength', '', 18);
b = uibutton(r, 'ButtonPushedFcn', @(~, ~) clearTileFocus(app));
b.Layout.Column = 3;
S = ico(S, b, 'reset', 'Focus = default (clear the focus of this tile and wavelength)', '', 18);
b = uibutton(r, 'ButtonPushedFcn', @(~, ~) focusEditor(app));
b.Layout.Column = 4;
S = ico(S, b, 'edit', 'Focus editor (all tiles)', '', 18);
app.TileFocusInfo = uilabel(ff, 'Text', 'Focus of this tile and wavelength', 'FontSize', 9, ...
    'VerticalAlignment', 'center', 'HorizontalAlignment', 'center');   % (R2019a: no WordWrap; syncUi wraps it)
app.TileFocusInfo.Layout.Row = 7;
[S, sv] = addBox(S, two, 1, '3  Save', {26, '1x', 26, '1x', 36, '1x', 26}, {104, '1x', 84});   % (2026-12-03) fields wider, rows fill the box
sv.Parent.Parent.Layout.Column = 2;
% start = smaller Y = close to the camera, end = larger Y = away (as in v2)
put(app.saveButton_3, sv, 1, 1);
put(app.startofeachtileEditField, sv, 1, 3);
put(app.saveButton_4, sv, 3, 1);
put(app.endofeachtileEditField, sv, 3, 3);
put(app.savecheckpointsButton, sv, 5, [1 3]);
app.savecheckpointsButton.FontWeight = 'bold';
S.accentButtons(end+1) = app.savecheckpointsButton;
put(app.skiptilesButton, sv, 7, [1 3]);
hide(bin, app.DeepLabel_2, app.SurfaceLabel, app.startofeachtileEditFieldLabel, app.endofeachtileEditFieldLabel);
% status line of the shortcut keys (showKeyStatus)
[~, keyHint] = shortcutKeys('');
app.KeyStatusLabel = uilabel(g, 'Text', 'Keys: J/K depth, 1-6 Z step, S/E start/end, N save + next tile', ...
    'FontSize', 10, 'FontWeight', 'bold', 'Tooltip', strjoin(keyHint, newline));
app.KeyStatusLabel.Layout.Row = 4;

%% column 2, bottom: Reset / Start imaging (moved out of Acquisition, 2026-12-02)
r = uigridlayout(S.cols(2), [1 4], 'ColumnWidth', {100, '1x', 150, 200}, 'RowHeight', {34}, ...
    'Padding', [7 0 7 0], 'ColumnSpacing', 6);
r.Layout.Row = 3;
S.grids(end+1) = r;
S.runBar = r;
put(app.ResetImagingButton, r, 1, 1);
S = ico(S, app.ResetImagingButton, 'reset', 'Reset the imaging run', 'Reset');
% (2026-12-08) Resume imaging (selfmade/resumeImaging.m): the tiles of an interrupted run
% that are not done yet. Not an accent button (not mistaken for Start); it only opens a
% dialog with Cancel as default, and errors if the folder has no imaging_params_*.xlsx.
b = uibutton(r, 'ButtonPushedFcn', @(~, ~) resumeImaging(app));
b.Layout.Row = 1;
b.Layout.Column = 3;
S = ico(S, b, 'resume', ['Resume an interrupted run in the save folder: images only the tiles ', ...
    '(and colors) not done yet, with the parameters of its imaging_params file. Asks first.'], ...
    'Resume imaging', 16);
put(app.startimagealltilesButton, r, 1, 4);
app.startimagealltilesButton.FontWeight = 'bold';
S.accentButtons(end+1) = app.startimagealltilesButton;
S = ico(S, app.startimagealltilesButton, 'play', 'Image all tiles (z-stacks, all checked colors)', ...
    'Start imaging all tiles', 16, true);
% (2026-12-03) a message before anything else when a tile has no start / end saved yet
startFcn = app.startimagealltilesButton.ButtonPushedFcn;
app.startimagealltilesButton.ButtonPushedFcn = @(src, evt) startChecked(app, startFcn, src, evt);
rh = S.cols(2).RowHeight;
rh{3} = 34;
S.cols(2).RowHeight = rh;

%% shortcut keys on the buttons (keys from selfmade/shortcutKeys.m)
keyLabel(app.Button_5, keyMap, 'close', char(9650), '');
keyLabel(app.Button_6, keyMap, 'away', char(9660), '');
S = ico(S, app.saveButton_3, 'tostart', 'Save the start (close to the camera) of this tile', ...
    withKey('Start', keyOf(keyMap, 'save_start')));
S = ico(S, app.saveButton_4, 'toend', 'Save the end (away from the camera) of this tile', ...
    withKey('End', keyOf(keyMap, 'save_end')));
k = keyOf(keyMap, 'next_tile');
S = ico(S, app.savecheckpointsButton, 'check', ['Key ' k ': save checkpoints, then move to ', ...
    'the next tile (only after start and end were saved on this tile)'], ...
    withKey('Save + next', k), 16, true);
S = ico(S, app.skiptilesButton, 'skip', ['Skip this tile: not imaged, blank images are written ', ...
    '(Save + next on it later makes it a normal tile again)'], 'Skip tile');

%% the old panels are empty now
hide(bin, app.TakingimagesonMbyNtileswithzstacksPanel, app.imageparametersPanel);

%% store, theme, collapsed modules, timer
setappdata(fig, 'lsLayout', S);
tableWidths(app);   % (R2019a)
keys = fieldnames(S.mods);
for i = 1:numel(keys)
    open = ~any(strcmp(prefs.collapsed, keys{i}));
    setModule(app, keys{i}, open);
end
analogView(app);
setTheme(app, S.themeKey);
delete(timerfindall('Tag', 'LightSheetUiSync'));
t = timer('Tag', 'LightSheetUiSync', 'ExecutionMode', 'fixedSpacing', 'Period', 0.4, ...
    'BusyMode', 'drop', 'TimerFcn', @(~, ~) syncUi(app));
addlistener(fig, 'ObjectBeingDestroyed', @(~, ~) stopTimer(t));
start(t);

%% (2026-12-04) no hover tooltips at all (Fengyi): clear every Tooltip, also those of Design View
% (2026-12-04, Fengyi) except the three Paint buttons (Paint, centre, save Paint): theirs are kept
keepTip = [app.PaintButton, app.CenterButton, app.SavepaintButton];
keepText = get(keepTip, 'Tooltip');
set(findall(fig, '-property', 'Tooltip'), 'Tooltip', '');
set(keepTip, {'Tooltip'}, keepText);

%% report components that are still on the window (not placed above)
names = properties(app);
left = {};
for i = 1:numel(names)
    try
        h = app.(names{i});
    catch
        continue;
    end
    if ~isa(h, 'matlab.graphics.Graphics') || ~isscalar(h) || ~isvalid(h) || isequal(h, fig)
        continue;
    end
    if isprop(h, 'Parent') && isequal(h.Parent, fig) && isprop(h, 'Visible') && strcmp(h.Visible, 'on')
        left{end+1} = names{i}; %#ok<AGROW>
    end
end
if ~isempty(left)
    fprintf('applyLayout: not placed (still at the Design View position): %s\n', strjoin(left, ', '));
end
end

%% ---------------------------------------------------------------- building blocks

function put(h, parent, r, c)
h.Parent = parent;
h.Layout.Row = r;
h.Layout.Column = c;
end

function hide(bin, varargin)
for i = 1:numel(varargin)
    h = varargin{i};
    if ~isempty(h) && isvalid(h)
        h.Parent = bin;
    end
end
end

function [S, g] = addModule(S, app, key, title, col, row, openH, rows, cols)
% a collapsible module: title button (+ one-line summary when collapsed) and a content grid
panel = uipanel(S.cols(col), 'BorderType', 'line');
panel.Layout.Row = row;
pg = uigridlayout(panel, [2 1], 'RowHeight', {24, '1x'}, 'ColumnWidth', {'1x'}, ...
    'Padding', [6 4 6 6], 'RowSpacing', 4);
hg = uigridlayout(pg, [1 2], 'ColumnWidth', {'1x', 0}, 'RowHeight', {'1x'}, ...   % (R2019a: no 'fit'; setModule sizes it)
    'Padding', [0 0 0 0], 'ColumnSpacing', 4);
btn = uibutton(hg, 'Text', title, 'HorizontalAlignment', 'left', 'FontWeight', 'bold', ...
    'FontSize', 11, 'ButtonPushedFcn', @(~, ~) toggleModule(app, key));
sumL = uilabel(hg, 'Text', '', 'FontSize', 10, 'HorizontalAlignment', 'right');
g = uigridlayout(pg, [numel(rows) numel(cols)], 'RowHeight', rows, 'ColumnWidth', cols, ...
    'Padding', [0 0 0 0], 'RowSpacing', 5, 'ColumnSpacing', 6);
g.Layout.Row = 2;
S.mods.(key) = struct('panel', panel, 'pg', pg, 'hg', hg, 'btn', btn, 'sum', sumL, ...
    'content', g, 'col', col, 'row', row, 'openH', openH, 'title', title, 'open', true, 'h', 0, 'fill', false);
S.flatButtons(end+1) = btn;
S.mutedLabels(end+1) = sumL;
S.grids(end+1) = g;
S.grids(end+1) = hg;
S.grids(end+1) = pg;
end

function [S, g] = addBox(S, parent, row, title, rows, cols)
% a framed sub-box (1 Move, 2 Fine focus, 3 Save) inside a module
p = uipanel(parent, 'BorderType', 'line');
p.Layout.Row = row;
pg = uigridlayout(p, [2 1], 'RowHeight', {14, '1x'}, 'ColumnWidth', {'1x'}, ...
    'Padding', [6 4 6 6], 'RowSpacing', 4);
l = uilabel(pg, 'Text', title, 'FontSize', 10, 'FontWeight', 'bold');
g = uigridlayout(pg, [numel(rows) numel(cols)], 'RowHeight', rows, 'ColumnWidth', cols, ...
    'Padding', [0 0 0 0], 'RowSpacing', 4, 'ColumnSpacing', 6);
g.Layout.Row = 2;
S.boxes(end+1) = p;
S.mutedLabels(end+1) = l;
S.grids(end+1) = pg;
S.grids(end+1) = g;
end

function [S, card, dd] = addCard(S, g, row, title, unit, items, value)
% a card with the value and two arrow buttons (galvo X / Y)
p = uipanel(g, 'BorderType', 'line');
p.Layout.Row = row(1);   % row = [row column] in a 2-column grid
p.Layout.Column = row(end);
cg = uigridlayout(p, [2 4], 'RowHeight', {'1x', 28}, 'ColumnWidth', {40, 40, '1x', 64}, ...
    'Padding', [8 3 8 4], 'RowSpacing', 2, 'ColumnSpacing', 4);   % (2026-12-04: was [8 4 8 6])
l = uilabel(cg, 'Text', title, 'FontSize', 11);
l.Layout.Column = [1 2];
v = uilabel(cg, 'Text', '-', 'FontName', 'Consolas', 'FontSize', 18, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'right');
v.Layout.Column = [3 4];
card.minus = uibutton(cg);
S = ico(S, card.minus, 'left', '');
card.minus.Layout.Row = 2; card.minus.Layout.Column = 1;
card.plus = uibutton(cg);
S = ico(S, card.plus, 'right', '');
card.plus.Layout.Row = 2; card.plus.Layout.Column = 2;
s = uilabel(cg, 'Text', ['step ' unit], 'FontSize', 10, 'HorizontalAlignment', 'right');
s.Layout.Row = 2; s.Layout.Column = 3;
dd = uidropdown(cg, 'Items', items, 'Value', value);
dd.Layout.Row = 2; dd.Layout.Column = 4;
card.value = v;
card.unit = unit;
S.boxes(end+1) = p;
S.mutedLabels(end+1) = l;
S.mutedLabels(end+1) = s;
S.grids(end+1) = cg;
end

function [S, card] = addLensCard(S, g, row, title, minusBtn, plusBtn, dd)
% a card for a lens: the existing left/right buttons and step drop-down are moved into it
p = uipanel(g, 'BorderType', 'line');
p.Layout.Row = row(1);
p.Layout.Column = row(end);
cg = uigridlayout(p, [2 4], 'RowHeight', {'1x', 28}, 'ColumnWidth', {40, 40, '1x', 64}, ...
    'Padding', [8 3 8 4], 'RowSpacing', 2, 'ColumnSpacing', 4);   % (2026-12-04: was [8 4 8 6])
l = uilabel(cg, 'Text', title, 'FontSize', 11);
l.Layout.Column = [1 2];
v = uilabel(cg, 'Text', '-', 'FontName', 'Consolas', 'FontSize', 18, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'right');
v.Layout.Column = [3 4];
% (as in v2: left arrow = 1PR +step, right arrow = 1PR -step; callbacks unchanged)
put(minusBtn, cg, 2, 1);
S = ico(S, minusBtn, 'left', '');
put(plusBtn, cg, 2, 2);
S = ico(S, plusBtn, 'right', '');
s = uilabel(cg, 'Text', 'step mm', 'FontSize', 10, 'HorizontalAlignment', 'right');
s.Layout.Row = 2; s.Layout.Column = 3;
put(dd, cg, 2, 4);
card.value = v;
card.unit = 'mm';
S.boxes(end+1) = p;
S.mutedLabels(end+1) = l;
S.mutedLabels(end+1) = s;
S.grids(end+1) = cg;
end

function keyLabel(btn, keyMap, action, arrow, tip)
k = keyOf(keyMap, action);
if isempty(k)
    btn.Text = arrow;
else
    btn.Text = [arrow ' ' k];
end
btn.Tooltip = tip;
end

function s = withKey(txt, k)
% button text with its shortcut key, e.g. 'Start [S]'
if isempty(k)
    s = txt;
else
    s = [txt ' [' k ']'];
end
end

function S = ico(S, h, name, tip, txt, sz, onAccent)
% give button h an icon (drawn in applyIcons in the theme colours), a tooltip and a text
% ('' = icon only). sz = icon size in px (default 16); onAccent = icon in the accent text colour
if nargin < 5, txt = ''; end
if nargin < 6 || isempty(sz), sz = 16; end
if nargin < 7, onAccent = false; end
h.Text = txt;
h.Tooltip = tip;
S.icons(end+1) = struct('h', h, 'name', name, 'size', sz, 'onAccent', onAccent);
end

function afgStyle(b, c, on)
% (2026-12-04, Fengyi) AFG scan is an important button: the same orange in every theme.
% Off = orange tint with dark orange text, on = solid orange. Icon in the text colour.
hex = @(s) sscanf(s(2:end), '%2x')' / 255;
if c.dark
    org = '#FB923C'; onTx = '#1C0F05'; offTx = '#FDBA74';
else
    org = '#EA580C'; onTx = '#FFFFFF'; offTx = '#9A3412';
end
if on
    b.BackgroundColor = hex(org);
    tx = onTx;
else
    b.BackgroundColor = 0.72 * c.sf2 + 0.28 * hex(org);
    tx = offTx;
end
b.FontColor = hex(tx);
T.icons = struct('h', b, 'name', 'activity', 'size', 18, 'onAccent', false);
c.txHex = tx;
applyIcons(T, c);
end

function applyIcons(S, c)
% (R2019a: buttons cannot show SVG) write the icons as PNG files with transparency in the
% theme colour (tempdir, once per colour) and set them. The masks (iconMasks.m) are the
% SVG icons of iconSvg below, drawn at 16 / 18 / 20 / 22 px.
persistent masks
if isempty(masks)
    masks = iconMasks();
end
sizes = [16 18 20 22];
d = fullfile(tempdir, 'LightSheetIcons');
if ~exist(d, 'dir')
    mkdir(d);
end
for i = 1:numel(S.icons)
    e = S.icons(i);
    if ~isvalid(e.h)
        continue;
    end
    if e.onAccent
        col = c.acTxHex;
    else
        col = c.txHex;
    end
    name = e.name;
    if ~isfield(masks, name)
        name = 'stop';
    end
    [~, k] = min(abs(sizes - e.size));
    f = fullfile(d, sprintf('%s_%d_%s.png', name, sizes(k), col(2:end)));
    if ~exist(f, 'file')
        writeIconPng(f, masks.(name){k}, sscanf(col(2:end), '%2x')');
    end
    e.h.Icon = f;
end
end

function writeIconPng(f, alpha, rgb)
% one colour, the shape in the alpha channel
img = zeros([size(alpha) 3], 'uint8');
for k = 1:3
    img(:, :, k) = rgb(k);
end
imwrite(img, f, 'Alpha', alpha);
end

function s = iconSvg(name, sz, col) %#ok<DEFNU>
% line icons on a 24 x 24 grid (2 px strokes, round ends), drawn for this app
% (R2019a branch: not called; kept as the source of the masks in iconMasks.m)
switch name
    case 'folder',    p = '<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>';
    case 'open',      p = '<path d="M14 3h7v7"/><path d="M10 14L21 3"/><path d="M21 14v5a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h5"/>';
    case 'left',      p = '<path d="M15 18l-6-6 6-6"/>';
    case 'right',     p = '<path d="M9 18l6-6-6-6"/>';
    case 'up',        p = '<path d="M18 15l-6-6-6 6"/>';
    case 'down',      p = '<path d="M6 9l6 6 6-6"/>';
    case 'minus',     p = '<path d="M5 12h14"/>';
    case 'plus',      p = '<path d="M12 5v14"/><path d="M5 12h14"/>';
    case 'crosshair', p = '<circle cx="12" cy="12" r="8"/><path d="M12 2v5M12 17v5M2 12h5M17 12h5"/>';
    case 'activity',  p = '<path d="M22 12h-4l-3 9L9 3l-3 9H2"/>';
    case 'image',     p = '<rect x="3" y="3" width="18" height="18" rx="2"/><circle cx="8.5" cy="8.5" r="1.5"/><path d="M21 15l-5-5L5 21"/>';
    case 'save',      p = '<path d="M19 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11l5 5v11a2 2 0 0 1-2 2z"/><path d="M17 21v-8H7v8"/><path d="M7 3v5h8"/>';
    case 'reset',     p = '<path d="M3 12a9 9 0 1 0 3-6.7"/><path d="M3 3v6h6"/>';
    case 'gridplus',  p = '<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><path d="M17.5 14v7M14 17.5h7"/>';
    case 'import',    p = '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><path d="M7 10l5 5 5-5"/><path d="M12 15V3"/>';
    case 'export',    p = '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><path d="M17 8l-5-5-5 5"/><path d="M12 3v12"/>';
    case 'target',    p = '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5"/><circle cx="12" cy="12" r="1"/>';
    case 'edit',      p = '<path d="M12 20h9"/><path d="M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z"/>';
    case 'pin',       p = '<path d="M12 3v12"/><path d="M7 10l5 5 5-5"/><path d="M5 21h14"/>';
    case 'skip',      p = '<path d="M5 4l10 8-10 8z"/><path d="M19 5v14"/>';
    case 'play',      p = '<path d="M6 4l14 8-14 8z"/>';
    case 'resume',    p = '<path d="M5 4v16"/><path d="M9 4l12 8-12 8z"/>';
    case 'stop',      p = '<rect x="5" y="5" width="14" height="14" rx="2"/>';
    case 'check',     p = '<path d="M20 6L9 17l-5-5"/>';
    case 'tostart',   p = '<path d="M5 3h14"/><path d="M12 21V7"/><path d="M7 12l5-5 5 5"/>';
    case 'toend',     p = '<path d="M5 21h14"/><path d="M12 3v14"/><path d="M7 12l5 5 5-5"/>';
    case 'brush',     p = '<path d="M9.06 11.9l8.07-8.06a2.85 2.85 0 1 1 4.03 4.03l-8.06 8.08"/><path d="M7.07 14.94c-1.66 0-3 1.35-3 3.02 0 1.33-2.5 1.52-2 2.02 1.08 1.1 2.49 2.02 4 2.02 2.2 0 4-1.8 4-4.04a3.01 3.01 0 0 0-3-3.02z"/>';
    case 'center',    p = '<circle cx="12" cy="12" r="3"/><path d="M3 7V5a2 2 0 0 1 2-2h2M17 3h2a2 2 0 0 1 2 2v2M21 17v2a2 2 0 0 1-2 2h-2M7 21H5a2 2 0 0 1-2-2v-2"/>';
    case 'aperture',  p = '<circle cx="12" cy="12" r="9"/><path d="M14.31 8l5.74 9.94M9.69 8h11.48M7.38 12l5.74-9.94M9.69 16L3.95 6.06M14.31 16H2.83M16.62 12l-5.74 9.94"/>';
    case 'video',     p = '<path d="M23 7l-7 5 7 5V7z"/><rect x="1" y="5" width="15" height="14" rx="2"/>';
    otherwise,        p = '<circle cx="12" cy="12" r="9"/>';
end
s = sprintf(['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 24 24" ', ...
    'fill="none" stroke="%s" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">%s</svg>'], ...
    sz, sz, col, p);
end

function k = keyOf(keyMap, action)
% upper-case key of a shortcut action in the shortcutKeys table, '' if none
k = '';
i = find(strcmp(keyMap(:, 2), action), 1);
if ~isempty(i)
    k = upper(keyMap{i, 1});
end
end

%% ---------------------------------------------------------------- modules, widths, prefs

function toggleModule(app, key)
S = getappdata(app.UIFigure, 'lsLayout');
setModule(app, key, ~S.mods.(key).open);
savePrefs(app);
end

function setModule(app, key, open)
S = getappdata(app.UIFigure, 'lsLayout');
m = S.mods.(key);
m.open = open;
if open
    m.content.Visible = 'on';
    m.btn.Text = [char(9662) '  ' upper(m.title)];
    h = moduleHeight(m);
    m.sum.Text = '';
    m.hg.ColumnWidth = {'1x', 0};          % (R2019a: no 'fit') no summary while open
else
    m.content.Visible = 'off';
    m.btn.Text = [char(9656) '  ' upper(m.title)];
    h = 36;
    m.hg.ColumnWidth = {'1.3x', '1x'};     % title | one-line summary
end
m.h = h;
rh = S.cols(m.col).RowHeight;
if open && m.fill
    rh{m.row} = '1x';      % Beam alignment: the rest of column 1 (its cards share it)
else
    rh{m.row} = h;
end
S.cols(m.col).RowHeight = rh;
S.mods.(key) = m;
% Acquisition | Live channel side by side (sub-columns 3 and 4): the pair row gets the
% height of the taller content (its '1x' gaps counted as 24 px); an open module fills it,
% so both have the same height, their bottoms line up and the '1x' gaps spread the rows
% evenly; both collapsed: 36 px
if m.col >= 3
    hp = 36;
    keys = fieldnames(S.mods);
    for i = 1:numel(keys)
        p = S.mods.(keys{i});
        if p.col < 3
            continue;
        end
        if p.open                                   % (row 2 of a sub-column = empty filler)
            S.cols(p.col).RowHeight = {'1x', 0};
            hp = max(hp, moduleHeight(p, 24));
        else
            S.cols(p.col).RowHeight = {36, '1x'};
        end
    end
    r1 = S.cols(1).RowHeight;
    r1{1} = hp;
    S.cols(1).RowHeight = r1;
end
setappdata(app.UIFigure, 'lsLayout', S);
end

function h = moduleHeight(m, gap)
% open height of a module from its content rows; a '1x' row counts as gap px (default 40)
if nargin < 2
    gap = 40;
end
rh = m.content.RowHeight;
num = cellfun(@isnumeric, rh);
h = sum([rh{num}]) + m.content.RowSpacing * (numel(rh) - 1) + nnz(~num) * gap + ...
    m.pg.RowHeight{1} + m.pg.RowSpacing + m.pg.Padding(2) + m.pg.Padding(4) + 4;
end

function figButtonDown(app)
% (R2019a) a click in the window: start the column drag when it is on the bar between the
% columns (x = padding + width of column 1 ... + 10 px, below the top bar)
fig = app.UIFigure;
S = getappdata(fig, 'lsLayout');
if isempty(S)
    return;
end
p = fig.CurrentPoint;
x0 = S.root.Padding(1) + S.widths(1);
yTop = fig.Position(4) - S.root.Padding(4) - S.root.RowHeight{1} - S.root.RowSpacing;
if p(1) >= x0 - 1 && p(1) <= x0 + 11 && p(2) >= S.root.Padding(2) && p(2) <= yTop
    startDrag(app, 1);
end
end

function startDrag(app, k)
fig = app.UIFigure;
S = getappdata(fig, 'lsLayout');
if strcmp(fig.SelectionType, 'open')        % double-click: default width
    S.widths(k) = S.defaultWidths(k);
    setappdata(fig, 'lsLayout', S);
    applyWidths(app);
    savePrefs(app);
    return;
end
x0 = fig.CurrentPoint(1);
w0 = S.widths(k);
fig.WindowButtonMotionFcn = @(~, ~) dragMove(app, k, x0, w0);
fig.WindowButtonUpFcn = @(~, ~) dragEnd(app);
end

function dragMove(app, k, x0, w0)
fig = app.UIFigure;
S = getappdata(fig, 'lsLayout');
w = round(w0 + fig.CurrentPoint(1) - x0);
lim = [360 600];
S.widths(k) = min(max(w, lim(k, 1)), lim(k, 2));
setappdata(fig, 'lsLayout', S);
applyWidths(app);
end

function dragEnd(app)
fig = app.UIFigure;
fig.WindowButtonMotionFcn = '';
fig.WindowButtonUpFcn = '';
savePrefs(app);
end

function applyWidths(app)
S = getappdata(app.UIFigure, 'lsLayout');
cw = S.body.ColumnWidth;
cw{1} = S.widths(1);
S.body.ColumnWidth = cw;
tableWidths(app);
S = getappdata(app.UIFigure, 'lsLayout');
S.tileShape = [];   % tile grid columns follow the width of column 2
setappdata(app.UIFigure, 'lsLayout', S);
end

function tableWidths(app)
% (R2019a: uitable has no '1x' columns) column widths of the HDR view and the offset
% table from the width of column 1, so they fill the table as '1x' did
S = getappdata(app.UIFigure, 'lsLayout');
w1 = S.widths(1);
half = floor((w1 - 6 - 8) / 2) - 12;            % one module of the Acquisition | Live pair
S.hdrView.ColumnWidth = num2cell(max(40, floor((half - 60) / 2)) * [1 1]);   % row names ~45 px
full = w1 - 6 - 12;                              % Beam alignment
app.OffsetView.ColumnWidth = num2cell(max(50, floor((full - 80) / 4)) * [1 1 1 1]);   % row names ~62 px
end

function p = loadPrefs()
p.theme = 'light-blue';
p.collapsed = {'paint'};
p.w1 = 466;
g = 'LightSheetControl';
try
    % (2026-12-04 fix) column 1 of themeList only: any() of the whole list gave a 1 x 2
    % vector, && raised an error, so theme, collapsed modules and width were never restored
    t = themeList();
    if ispref(g, 'theme') && any(strcmp(t(:, 1), getpref(g, 'theme')))
        p.theme = getpref(g, 'theme');
    end
    if ispref(g, 'collapsed')
        p.collapsed = cellstr(getpref(g, 'collapsed'));
    end
    if ispref(g, 'width2col')   % (the 3-column widths, pref 'widths', are not used)
        w = getpref(g, 'width2col');
        p.w1 = min(max(w(1), 360), 600);
    end
catch
end
end

function savePrefs(app)
S = getappdata(app.UIFigure, 'lsLayout');
keys = fieldnames(S.mods);
closed = {};
for i = 1:numel(keys)
    if ~S.mods.(keys{i}).open
        closed{end+1} = keys{i}; %#ok<AGROW>
    end
end
try
    setpref('LightSheetControl', {'theme', 'collapsed', 'width2col'}, {S.themeKey, closed, S.widths});
catch err
    fprintf('applyLayout: preferences not saved (%s)\n', err.message);
end
end

%% ---------------------------------------------------------------- actions of new buttons

function toggleLiveView(app)
% one button for Enable / Disable Camera (both callbacks unchanged)
if liveViewOpen()
    pressButton(app.DisableCam);
else
    pressButton(app.EnableCam);
end
end

function liveGrid(app, gridFcn, src, evt)
% (2026-12-04, Fengyi) the Grid check box: a 20 x 20 grid of thin, faint lines over the
% whole Live View image (instead of the magenta centre cross), so it does not hide the sample
if isa(gridFcn, 'function_handle')
    gridFcn(src, evt);   % original callback (sets flag_show_grid, shows the cross)
end
f = findall(groot, 'Type', 'figure');
for i = 1:numel(f)
    if ~isvalid(f(i)) || ~contains(char(f(i).Name), 'Live View')
        continue;
    end
    set(findobj(f(i), 'Type', 'Line', 'Color', 'm'), 'Visible', 'off');
    delete(findobj(f(i), 'Tag', 'liveGrid20'));
    im = findobj(f(i), 'Type', 'image');
    if ~app.ShowGridCheckBox.Value || isempty(im)
        continue;
    end
    im = im(1);
    ax = ancestor(im, 'axes');
    [h, w] = size(im.CData(:, :, 1));
    n = 20;
    % (2026-12-06, Fengyi) the centre cross a bit thicker and clearer, the other lines fainter
    c = n / 2;   % index of the centre line
    xs = 0.5 + (1:n-1) * w / n;
    ys = 0.5 + (1:n-1) * h / n;
    gridLine(ax, xs([1:c-1, c+1:end]), ys([1:c-1, c+1:end]), w, h, [0.80 0.82 0.85 0.18], 0.5);
    gridLine(ax, xs(c), ys(c), w, h, [0.80 0.82 0.85 0.55], 1.2);
end
end

function gridLine(ax, xs, ys, w, h, col, lw)
% vertical lines at xs and horizontal lines at ys over the whole image, as one line object
k = numel(xs);
m = numel(ys);
x = [reshape([xs; xs; nan(1, k)], 1, []), reshape([repmat([0.5; w + 0.5], 1, m); nan(1, m)], 1, [])];
y = [reshape([repmat([0.5; h + 0.5], 1, k); nan(1, k)], 1, []), reshape([ys; ys; nan(1, m)], 1, [])];
line(ax, x, y, 'Color', col, 'LineWidth', lw, 'Tag', 'liveGrid20', ...
    'HitTest', 'off', 'PickableParts', 'none');
end

function d = offsetFolder(app)
% start folder of the offset import / export dialogs: the image folder if set, else the current one
d = pwd;
try
    if ~isempty(app.dirname) && isfolder(char(app.dirname))
        d = char(app.dirname);
    end
catch
end
end

function offsetsExport(app)
% (2026-12-04, Fengyi) write the offsets of all colors (app.state_offset) to a file: the same
% table as sheet 1_Offset of the imaging_params_*.xlsx files, so both can be imported again
stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmm'));
[f, p] = uiputfile({'*.xlsx', 'Excel (*.xlsx)'; '*.csv', 'CSV (*.csv)'}, 'Export offsets', ...
    fullfile(offsetFolder(app), ['offsets_' stamp '.xlsx']));
if isequal(f, 0)
    return;
end
file = fullfile(p, f);
try
    if endsWith(lower(file), '.csv')
        writetable(app.state_offset, file);
    else
        if exist(file, 'file')
            delete(file);   % replace it (the dialog asked); writetable would keep other sheets
        end
        writetable(app.state_offset, file, 'Sheet', '1_Offset');
    end
    fprintf('Offsets exported: %s\n', file);
catch err
    uialert(app.UIFigure, err.message, 'Export offsets');
end
end

function offsetsImport(app)
% (2026-12-04, Fengyi) read the offsets of all colors from a file written by Export offsets,
% or from sheet 1_Offset of an imaging_params_*.xlsx; after a confirmation they replace
% app.state_offset (and the tables). Nothing moves now: the offsets are used the next time
% a color is selected or imaged, as after Save offset.
[f, p] = uigetfile({'*.xlsx;*.xls;*.csv', 'Offsets (*.xlsx, *.xls, *.csv)'}, 'Import offsets', ...
    offsetFolder(app));
if isequal(f, 0)
    return;
end
file = fullfile(p, f);
t = [];
try
    if ~endsWith(lower(file), '.csv')
        try
            t = readtable(file, 'Sheet', '1_Offset');
        catch
            t = [];
        end
    end
    if ~istable(t) || isempty(t)
        t = readtable(file);
    end
catch err
    uialert(app.UIFigure, err.message, 'Import offsets');
    return;
end
names = {'Galvo_X', 'Galvo_Y', 'Detectionlens', 'Excitionlens'};
cur = app.state_offset;
n = height(cur);
if ~all(ismember(names, t.Properties.VariableNames))
    uialert(app.UIFigure, sprintf('%s has no offset table (columns %s).', f, strjoin(names, ', ')), ...
        'Import offsets');
    return;
end
% rows matched by the color name (column Offset, e.g. 488nm), else in order
hasName = ismember('Offset', t.Properties.VariableNames) && ismember('Offset', cur.Properties.VariableNames);
if hasName
    [ok, idx] = ismember(strtrim(string(cur.Offset)), strtrim(string(t.Offset)));
    if ~all(ok)
        uialert(app.UIFigure, sprintf('%s has no row for: %s', f, strjoin(string(cur.Offset(~ok)), ', ')), ...
            'Import offsets');
        return;
    end
elseif height(t) >= n
    idx = (1:n)';
else
    uialert(app.UIFigure, sprintf('%s has %d rows, %d colors are needed.', f, height(t), n), 'Import offsets');
    return;
end
new = cur;
for i = 1:numel(names)
    v = t.(names{i});
    v = v(idx);
    if ~isnumeric(v) || any(~isfinite(v))
        uialert(app.UIFigure, sprintf('%s: column %s is not a number in every row.', f, names{i}), ...
            'Import offsets');
        return;
    end
    new.(names{i}) = double(v(:));
end
lines = strings(n, 1);
for k = 1:n
    if hasName
        lbl = string(cur.Offset(k));
    else
        lbl = "row " + k;
    end
    lines(k) = sprintf('%s:  GalvoX %.4f   GalvoY %.4f   Det %.4f   Ext %.4f', lbl, ...
        new.Galvo_X(k), new.Galvo_Y(k), new.Detectionlens(k), new.Excitionlens(k));
end
sel = uiconfirm(app.UIFigure, sprintf('Replace the offsets of all colors with these values from %s?\n\n%s', ...
    f, strjoin(lines, newline)), 'Import offsets', 'Options', {'Import', 'Cancel'}, ...
    'DefaultOption', 2, 'CancelOption', 2);
if ~strcmp(sel, 'Import')
    return;
end
app.state_offset = new;
app.UITable_offset.Data = new;
refreshOffsetView(app);
fprintf('Offsets imported from %s (used the next time a color is selected).\n', file);
end

function tf = liveViewOpen()
f = findall(groot, 'Type', 'figure');
tf = false;
for i = 1:numel(f)
    if isvalid(f(i)) && contains(char(f(i).Name), 'Live View')
        tf = true;
        return;
    end
end
end

function pressButton(b)
% run the ButtonPushedFcn of an existing button, as a click would
if strcmp(char(b.Enable), 'off')
    return;
end
fcn = b.ButtonPushedFcn;
if isa(fcn, 'function_handle')
    fcn(b, []);
end
end

function powerStep(app, d)
f = app.LaserPower;
v = round((f.Value + d) * 10) / 10;
v = min(max(v, max(0, f.Limits(1))), f.Limits(2));
if v == f.Value
    return;
end
f.Value = v;
fcn = f.ValueChangedFcn;
if isa(fcn, 'function_handle')
    fcn(f, []);
end
end

function analogView(app)
% Mode 640 nm: in Analog the 640 nm exposure is greyed (not used; the 640 nm power stays:
% it is the reference power). The HDR list and the Analog tools are always shown and
% editable (2026-12-02). Only display: the Analog imaging code is not touched.
an = strcmp(app.Mode640nmDropDown.Value, 'Analog');
if an
    app.Exposure_640EditField.Enable = 'off';
    app.Exposure_640EditField.Tooltip = '';   % (2026-12-04) no tooltips
else
    app.Exposure_640EditField.Enable = 'on';
    app.Exposure_640EditField.Tooltip = '';
end
end

function hdrViewEdit(app, evt)
% an edit in the transposed HDR view goes into HDPRTable (row 1 = mW, row 2 = ms; column =
% color), as text like a typed entry there; the Analog code reads HDPRTable as before
d = app.HDPRTable.Data;
r = evt.Indices(1);
c = evt.Indices(2);
if ~iscell(d) || size(d, 1) < c || size(d, 2) < r
    syncUi(app);   % unexpected format: show HDPRTable again, change nothing
    return;
end
v = evt.NewData;
if isnumeric(v)
    v = num2str(v);
end
d{c, r} = char(v);
app.HDPRTable.Data = d;
syncUi(app);
end

function paintToggled(app, paintFcn, src, evt)
% Paint on: the depth buttons are off (the arrows move Paint); the Paint callback unchanged
if isa(paintFcn, 'function_handle')
    paintFcn(src, evt);
end
if ~isvalid(app)
    return;
end
if app.PaintButton.Value
    set([app.Button_5, app.Button_6], 'Enable', 'off');
else
    set([app.Button_5, app.Button_6], 'Enable', 'on');
end
end

function [S, btns] = addPickRow(S, app, g, row, title, dd, values, texts, tips)
% (2026-12-03) a title and state buttons for the values of a (hidden) drop-down, two per row
% (2 equal columns, 26 px rows), so the channel and the filter buttons have the same size
nR = ceil(numel(values) / 2);
r = uigridlayout(g, [1 + nR, 2], 'RowHeight', [{16}, repmat({26}, 1, nR)], ...
    'ColumnWidth', {'1x', '1x'}, 'Padding', [0 0 0 0], 'RowSpacing', 5, 'ColumnSpacing', 6);
r.Layout.Row = row;
S.grids(end+1) = r;
l = uilabel(r, 'Text', title, 'FontSize', 12, 'FontWeight', 'bold');
l.Layout.Row = 1;
l.Layout.Column = [1 2];
S.mutedLabels(end+1) = l;
btns = gobjects(1, numel(values));
for i = 1:numel(values)
    b = uibutton(r, 'state', 'Text', texts{i}, 'Tooltip', tips{i}, 'UserData', values{i}, ...
        'FontSize', 12, 'FontWeight', 'bold');
    b.Layout.Row = 1 + ceil(i / 2);
    b.Layout.Column = 2 - mod(i, 2);
    b.ValueChangedFcn = @(~, ~) pickItem(app, dd, values{i});
    btns(i) = b;
end
end

function pickItem(app, dd, value)
% channel / filter button clicked: set the hidden drop-down and run its callback (as choosing
% the item in the drop-down did); a click on the selected button chooses 'None'
if strcmp(char(dd.Value), value)
    value = 'None';
end
dd.Value = value;
cleanup = onCleanup(@() repaintPicks(app));   % buttons show the drop-down value, also after an error
fcn = dd.ValueChangedFcn;
if isa(fcn, 'function_handle')
    fcn(dd, []);
end
end

function repaintPicks(app)
if ~isvalid(app) || ~isvalid(app.UIFigure)
    return;
end
S = getappdata(app.UIFigure, 'lsLayout');
if ~isempty(S)
    paintPicks(app, S, themeColors(S.themeKey));
end
end

function paintPicks(app, S, c)
% the selected channel / filter button is on and filled with its laser colour
% (same colours as LightwavelightValueChanged / FilterwheelValueChanged), the others are off
col = struct('v', {'488nm', '561nm', '640nm', '730nm', '525/39nm', '593/40nm', '676/37nm', ...
    '785/62nm', 'multi_notch'}, 'rgb', {[0 0.45 0.74], [0.47 0.67 0.19], [0.85 0.33 0.10], ...
    [0.5 0 0], [0 0.45 0.74], [0.47 0.67 0.19], [0.85 0.33 0.10], [0.5 0 0], [0.49 0.18 0.56]});
sets = {S.chanBtns, char(app.Lightwavelight.Value); S.filtBtns, char(app.Filterwheel.Value)};
for k = 1:2
    btns = sets{k, 1};
    for i = 1:numel(btns)
        b = btns(i);
        if ~isvalid(b)
            continue;
        end
        on = strcmp(b.UserData, sets{k, 2});
        b.Value = on;
        j = find(strcmp({col.v}, b.UserData), 1);
        if on && ~isempty(j)
            set(b, 'BackgroundColor', col(j).rgb, 'FontColor', [1 1 1]);
        else
            set(b, 'BackgroundColor', c.btn, 'FontColor', c.tx);
        end
    end
end
end

function startChecked(app, startFcn, src, evt)
% (2026-12-03) Start imaging all tiles: stop with a message when there is no tile pattern or
% a tile has no start / end saved (and is not skipped); otherwise run the original callback
n = size(app.xyzScanArray, 2);
if n == 0
    uialert(app.UIFigure, ['No tile pattern: create the scan pattern, then save Start and End ', ...
        'on every tile.'], 'Unfinished tiles');
    return;
end
cp = app.checkpoints_multipletile;
done = false(1, n);
if isfield(cp, 'saved')
    for i = 1:min(n, numel(cp))
        done(i) = isequal(cp(i).saved, true);
    end
end
if ~all(done)
    bad = find(~done);
    list = strjoin(arrayfun(@num2str, bad(1:min(end, 30)), 'UniformOutput', false), ', ');
    if numel(bad) > 30
        list = [list ', ...'];
    end
    uialert(app.UIFigure, sprintf(['Unfinished tiles: %d of %d tiles have no start / end saved.\n', ...
        'Tile %s.\n\nSave Start and End (then Save + next) on each of them, or skip the tile.'], ...
        numel(bad), n, list), 'Unfinished tiles');
    return;
end
if isa(startFcn, 'function_handle')
    startFcn(src, evt);
end
end

function tileStep(app, d)
% previous / next tile: the hidden move-to-tile spinner and its callback, as before
s = app.movetotileSpinner;
n = size(app.xyzScanArray, 2);
v = s.Value + d;
if v < 1 || (n > 0 && v > n)
    return;
end
s.Value = v;
fcn = s.ValueChangedFcn;
if isa(fcn, 'function_handle')
    fcn(s, []);
end
end

% (R2019a: tilePicked, the uihtml event handler, is replaced by tileClicked)

function depthStep(app, v)
% Z step drop-down (depth; keys 1-6 do the same): set the hidden Depth step drop-down
% and run its callback
dd = app.Inout_stepDropDown;
if any(strcmp(dd.Items, v))
    dd.Value = v;
    fcn = dd.ValueChangedFcn;
    if isa(fcn, 'function_handle')
        fcn(dd, []);
    end
end
syncUi(app);
end

function focusStepPicked(app, v)
% Fine focus step drop-down: set the detection lens step drop-down and run its callback
dd = app.ObjStepsizeDropDown;
if any(strcmp(dd.Items, v))
    dd.Value = v;
    fcn = dd.ValueChangedFcn;
    if isa(fcn, 'function_handle')
        fcn(dd, []);
    end
end
syncUi(app);
end

function minZHere(app)
% Min Z = the current stage depth (Y); the field limits apply
y = NaN;
try
    y = app.controlParameters.MMC.getYPosition();
catch
end
if ~isfinite(y)
    y = app.Stage_HardwareY_EditField.Value;
end
f = app.MinZEditField;
f.Value = min(max(round(y, 1), f.Limits(1)), f.Limits(2));
fcn = f.ValueChangedFcn;
if isa(fcn, 'function_handle')
    fcn(f, []);
end
end

%% ---------------------------------------------------------------- theme

function t = themeList()
% (2026-12-02) besides the first six: palettes after well-known editor / terminal themes
% (their published colours, mapped to background / panel / box / border / text / muted /
% accent / text on accent / ok)
t = {'light-blue', 'Light - blue'; 'light-paper', 'Light - paper'; ...
    'dark-blue', 'Dark - blue'; 'dark-teal', 'Dark - teal'; 'graphite-violet', 'Graphite - violet'; ...
    'midnight-amber', 'Midnight - amber'; ...
    'vscode-light', 'VS Code Light+'; 'vscode-dark', 'VS Code Dark+'; ...
    'github-light', 'GitHub Light'; 'github-dark', 'GitHub Dark'; ...
    'one-dark', 'One Dark'; 'dracula', 'Dracula'; 'nord', 'Nord'; 'monokai', 'Monokai'; ...
    'solarized-light', 'Solarized Light'; 'solarized-dark', 'Solarized Dark'; ...
    'terminal-pro', 'macOS Terminal Pro'};
end

function c = themeColors(key)
hex = @(s) sscanf(s(2:end), '%2x')' / 255;
%        bg         sf         sf2        bd         tx         mu         ac         acTx       ok     dark
switch key
    case 'dark-blue'
        v = {'#0E1014', '#161920', '#1D2129', '#2C323D', '#E7E9EE', '#A0A8B6', '#5B9BFF', '#0B1220', '#3DD68C', true};
    case 'dark-teal'
        v = {'#0D1112', '#151B1C', '#1B2324', '#2A3536', '#E5ECEC', '#9DAEAE', '#2DD4BF', '#04201C', '#7DD87A', true};
    case 'graphite-violet'
        v = {'#121117', '#1A1921', '#221F2B', '#34303F', '#ECEAF2', '#A9A4B8', '#A78BFA', '#160F2B', '#4ADE80', true};
    case 'midnight-amber'
        v = {'#0B0E14', '#121722', '#18202D', '#28324A', '#E8ECF4', '#A1ABC0', '#F5B13D', '#1F1503', '#3DD68C', true};
    case 'light-paper'
        v = {'#F3F0EA', '#FFFDF9', '#F8F4EE', '#E2DBCF', '#1D1A16', '#615A4F', '#0F766E', '#FFFFFF', '#3F7F1F', false};
    case 'vscode-light'
        v = {'#F3F3F3', '#FFFFFF', '#F8F8F8', '#E5E5E5', '#1F1F1F', '#616161', '#005FB8', '#FFFFFF', '#388A34', false};
    case 'vscode-dark'
        v = {'#181818', '#1F1F1F', '#252526', '#3C3C3C', '#CCCCCC', '#9D9D9D', '#0078D4', '#FFFFFF', '#89D185', true};
    case 'github-light'
        v = {'#F6F8FA', '#FFFFFF', '#F6F8FA', '#D0D7DE', '#1F2328', '#59636E', '#0969DA', '#FFFFFF', '#1A7F37', false};
    case 'github-dark'
        v = {'#010409', '#0D1117', '#151B23', '#30363D', '#E6EDF3', '#9198A1', '#2F81F7', '#FFFFFF', '#3FB950', true};
    case 'one-dark'
        v = {'#21252B', '#282C34', '#2C313A', '#3E4451', '#ABB2BF', '#8B929E', '#61AFEF', '#1E2127', '#98C379', true};
    case 'dracula'
        v = {'#191A21', '#282A36', '#303241', '#44475A', '#F8F8F2', '#A7ABBE', '#BD93F9', '#191A21', '#50FA7B', true};
    case 'nord'
        v = {'#2E3440', '#3B4252', '#434C5E', '#4C566A', '#ECEFF4', '#B8C0CE', '#88C0D0', '#2E3440', '#A3BE8C', true};
    case 'monokai'
        v = {'#1E1F1C', '#272822', '#2F3029', '#49483E', '#F8F8F2', '#A8A38A', '#A6E22E', '#1E1F1C', '#A6E22E', true};
    case 'solarized-light'
        v = {'#EEE8D5', '#FDF6E3', '#F5EEDA', '#D8D0B8', '#073642', '#586E75', '#1E6FA8', '#FDF6E3', '#6F7F00', false};
    case 'solarized-dark'
        v = {'#00212B', '#002B36', '#073642', '#1D4B57', '#EEE8D5', '#93A1A1', '#268BD2', '#FDF6E3', '#859900', true};
    case 'terminal-pro'
        v = {'#000000', '#111111', '#1A1A1A', '#333333', '#F2F2F2', '#A6A6A6', '#0A84FF', '#FFFFFF', '#32D74B', true};
    otherwise   % light-blue
        v = {'#EEF0F4', '#FFFFFF', '#F6F7F9', '#DCE0E6', '#14181F', '#566070', '#2160E0', '#FFFFFF', '#13985A', false};
end
names = {'bg', 'sf', 'sf2', 'bd', 'tx', 'mu', 'ac', 'acTx', 'ok'};
for i = 1:numel(names)
    c.(names{i}) = hex(v{i});
    c.([names{i} 'Hex']) = v{i};
end
c.dark = v{end};
c.acSoft = 0.72 * c.sf + 0.28 * c.ac;
% buttons: a tint of the accent on light themes, a lighter grey on dark themes
if c.dark
    c.btn = 0.82 * c.sf2 + 0.18 * c.tx;
else
    c.btn = 0.86 * c.sf2 + 0.14 * c.ac;
end
end

function setTheme(app, key)
fig = app.UIFigure;
S = getappdata(fig, 'lsLayout');
S.themeKey = key;
c = themeColors(key);
try
    if c.dark
        fig.Theme = 'dark';
    else
        fig.Theme = 'light';
    end
catch
end
fig.Color = c.bg;
% (R2019a: grid layouts have no BackgroundColor; they show the window / panel behind them,
% so the root, columns, Reset / Start row get c.bg, module contents c.sf, boxes c.sf2)
set(S.bars, 'BackgroundColor', c.bg);
keys = fieldnames(S.mods);
for i = 1:numel(keys)
    m = S.mods.(keys{i});
    m.panel.BackgroundColor = c.sf;
    setBorder(m.panel, c.bd);
end
for i = 1:numel(S.boxes)
    if isvalid(S.boxes(i))
        S.boxes(i).BackgroundColor = c.sf2;
        setBorder(S.boxes(i), c.bd);
    end
end
S.tilePanel.BackgroundColor = c.sf2;
S = plainColors(S, c);   % (R2019a: no uifigure Theme) fields, labels, tables
% buttons: their own colour, so they stand out from the panels (2026-12-02)
btns = [findall(fig, 'Type', 'uibutton'); findall(fig, 'Type', 'uistatebutton')];
special = [S.flatButtons(:); S.accentButtons(:); app.Button_5; app.Button_6];
btns = btns(~ismember(btns, special));
set(btns, 'BackgroundColor', c.btn, 'FontColor', c.tx);
set(S.flatButtons(isvalid(S.flatButtons)), 'BackgroundColor', c.sf, 'FontColor', c.mu);
set(S.mutedLabels(isvalid(S.mutedLabels)), 'FontColor', c.mu);
set(S.accentButtons(isvalid(S.accentButtons)), 'BackgroundColor', c.ac, 'FontColor', c.acTx);
set([app.Button_5, app.Button_6], 'BackgroundColor', c.acSoft, 'FontColor', c.tx);
app.Button_5.Icon = cameraIconFile(c.tx, c.acSoft);   % (R2019a: Icon must be a file)
S.separators.BackgroundColor = c.bd;
applyIcons(S, c);
set([app.TakingimagesonMbyNtileswithzstacksPanel, app.ExcitationLensandDetectionLensPanel, ...
    app.PaintModePanel], 'BackgroundColor', c.sf);
S.titleLabel.FontColor = c.tx;
S.last = struct();   % redraw everything in the next sync
setappdata(fig, 'lsLayout', S);
syncUi(app);
savePrefs(app);
end

function setBorder(p, col)
try
    p.BorderColor = col;
catch
    try
        p.HighlightColor = col;   % (R2019a: the line of a panel border)
    catch
    end
end
end

function S = plainColors(S, c)
% (R2019a: no uifigure Theme, so components keep black text / white fields on the dark
% themes) Labels, check boxes, edit fields, drop-downs, spinners and tables that still had
% the default colours when the layout was made (listed once) get the theme colours. Colours
% set on purpose (red Min Z, AF hint, laser colours, ...) are not in the list.
fig = S.app.UIFigure;
if ~isfield(S, 'plain')
    isCol = @(h, p, v) isprop(h, p) && isequal(round(h.(p) * 100), round(v * 100));
    txt = [findall(fig, 'Type', 'uilabel'); findall(fig, 'Type', 'uicheckbox')];
    txt = txt(arrayfun(@(h) isCol(h, 'FontColor', [0 0 0]), txt));
    fld = [findall(fig, 'Type', 'uieditfield'); findall(fig, 'Type', 'uinumericeditfield'); ...
        findall(fig, 'Type', 'uidropdown'); findall(fig, 'Type', 'uispinner'); ...
        findall(fig, 'Type', 'uitextarea')];
    fld = fld(arrayfun(@(h) isCol(h, 'FontColor', [0 0 0]) && (isCol(h, 'BackgroundColor', [1 1 1]) || ...
        isCol(h, 'BackgroundColor', [0.96 0.96 0.96])), fld));
    S.plain.txt = txt;
    S.plain.fld = fld;
    S.plain.fldBg = arrayfun(@(h) h.BackgroundColor, fld, 'UniformOutput', false);
    S.plain.tbl = findall(fig, 'Type', 'uitable');
end
P = S.plain;
set(P.txt(isvalid(P.txt)), 'FontColor', c.tx);
for i = 1:numel(P.fld)
    h = P.fld(i);
    if ~isvalid(h)
        continue;
    end
    if c.dark
        set(h, 'BackgroundColor', 0.7 * c.sf2 + 0.3 * c.bd, 'FontColor', c.tx);
    else
        set(h, 'BackgroundColor', P.fldBg{i}, 'FontColor', c.tx);
    end
end
tb = P.tbl(isvalid(P.tbl));
if c.dark
    set(tb, 'BackgroundColor', [c.sf2; 0.85 * c.sf2 + 0.15 * c.bd], 'ForegroundColor', c.tx);
else
    set(tb, 'BackgroundColor', [1 1 1; 0.94 0.94 0.94], 'ForegroundColor', c.tx);
end
end

function f = cameraIconFile(fg, bg)
% (R2019a) the camera picture of cameraIcon as a PNG file (Icon cannot be an RGB array)
d = fullfile(tempdir, 'LightSheetIcons');
if ~exist(d, 'dir')
    mkdir(d);
end
f = fullfile(d, sprintf('camera_%s_%s.png', sprintf('%02X', round(fg * 255)), sprintf('%02X', round(bg * 255))));
if ~exist(f, 'file')
    imwrite(cameraIcon(fg, bg), f);
end
end

function img = cameraIcon(fg, bg)
% 20 x 20 camera picture for the "close to camera" button (RGB, drawn here: no image file)
n = 20;
[x, y] = meshgrid(1:n, 1:n);
body = x >= 2 & x <= 19 & y >= 6 & y <= 17;
bump = x >= 7 & x <= 13 & y >= 3 & y <= 6;
d = hypot(x - 10.5, y - 11.5);
lens = d <= 4.2 & d >= 2.6;
hole = d < 2.6;
inside = body & ~(x == 2 | x == 19 | y == 6 | y == 17) & ~lens;
m = (body | bump) & ~inside;
m = m | lens;
m(hole) = false;
img = zeros(n, n, 3);
for k = 1:3
    ch = bg(k) * ones(n);
    ch(m) = fg(k);
    img(:, :, k) = ch;
end
end

%% ---------------------------------------------------------------- refresh (timer)

function stopTimer(t)
try
    stop(t);
    delete(t);
catch
end
end

function syncUi(app)
% Refresh the values shown by the new layout. UI properties only (no hardware), and a
% property is only written when its text changed.
persistent lastMsg
try
    if ~isvalid(app) || ~isvalid(app.UIFigure)
        return;
    end
    fig = app.UIFigure;
    S = getappdata(fig, 'lsLayout');
    if isempty(S)
        return;
    end
    c = themeColors(S.themeKey);
    L = S.last;

    % Live View button
    lv = liveViewOpen();
    if ~isfield(L, 'lv') || L.lv ~= lv
        if lv
            S.liveButton.Text = 'Stop Live View';
            S.liveButton.BackgroundColor = c.sf2;
            S.liveButton.FontColor = c.tx;
        else
            S.liveButton.Text = 'Live View';
            S.liveButton.BackgroundColor = c.ac;
            S.liveButton.FontColor = c.acTx;
        end
        L.lv = lv;
    end


    % wavelength drop-down: coloured by the app per laser; "None" gets the theme colours
    wl = char(app.Lightwavelight.Value);
    if ~isfield(L, 'wl') || ~strcmp(L.wl, wl)
        if strcmpi(wl, 'None')
            app.Lightwavelight.BackgroundColor = c.sf;
            app.Lightwavelight.FontColor = c.tx;
        end
        L.wl = wl;
    end
    % channel / filter buttons follow the (hidden) drop-downs, also when the code sets them
    pick = {wl, char(app.Filterwheel.Value)};
    if ~isfield(L, 'pick') || ~isequal(L.pick, pick)
        paintPicks(app, S, c);
        L.pick = pick;
    end
    % tile header
    nT = size(app.xyzScanArray, 2);
    t = app.movetotileSpinner.Value;
    L = setIf(L, 'tile', S.tileLabel, sprintf('Tile %d / %d', t, nT));
    % (2026-12-04, Fengyi) start / end fields of 3 Save: green when saved on this tile, grey
    % when not (same test as "start - | end -" in the key status line, showKeyStatus)
    se = [t >= 1 && app.startSavedTile == t, t >= 1 && app.endSavedTile == t];
    key = {se, S.themeKey};
    if ~isfield(L, 'se') || ~isequal(L.se, key)
        flds = [app.startofeachtileEditField, app.endofeachtileEditField];
        for i = 1:2
            if se(i)
                flds(i).FontColor = c.ok;
                flds(i).FontWeight = 'bold';
                flds(i).BackgroundColor = 0.78 * c.sf + 0.22 * c.ok;
            else
                flds(i).FontColor = c.mu;
                flds(i).FontWeight = 'normal';
                flds(i).BackgroundColor = c.sf;
            end
        end
        L.se = key;
    end

    % positions (the hidden Stage_Hardware fields are updated by the move callbacks)
    x = app.Stage_HardwareX_EditField.Value;
    y = app.Stage_HardwareY_EditField.Value;
    z = app.Stage_HardwareZ_EditField.Value;
    % (2026-12-02) names as on the sample: X = stage X, Y = stage Z, Z = depth (stage Y)
    L = setIf(L, 'px', S.xVal, sprintf('%.1f', x));
    L = setIf(L, 'py', S.yVal, sprintf('%.1f', z));
    L = setIf(L, 'pz', S.zVal, sprintf('%.1f', y));

    % HDR view (transposed copy of HDPRTable, which keeps the data)
    hd = app.HDPRTable.Data;
    if ~isfield(L, 'hdr') || ~isequal(L.hdr, hd)
        if iscell(hd) && size(hd, 1) >= 2 && size(hd, 2) >= 4
            S.hdrView.Data = hd(1:2, 1:4)';
        end
        L.hdr = hd;
    end

    % toggle buttons (Shutter, Paint): accent tint while on
    tg = [app.ShutterButton, app.PaintButton];
    on = logical([tg.Value]);
    if ~isfield(L, 'tg') || ~isequal(L.tg, on)
        set(tg(on), 'BackgroundColor', c.acSoft);
        set(tg(~on), 'BackgroundColor', c.btn);
        L.tg = on;
    end
    % AFG scan: its own orange (afgStyle), solid while on
    on = logical(app.AFG_scanButton.Value);
    if ~isfield(L, 'afg') || ~isequal(L.afg, on)
        afgStyle(app.AFG_scanButton, c, on);
        L.afg = on;
    end

    % the Z step drop-down follows the Depth step drop-down (also when set by the keys 1-6)
    v = app.Inout_stepDropDown.Value;
    if ~isfield(L, 'step') || ~strcmp(L.step, v)
        S.zStep.Value = v;
        L.step = v;
    end
    v = app.ObjStepsizeDropDown.Value;
    if ~isfield(L, 'fstep') || ~strcmp(L.fstep, v)
        S.focusStepDrop.Value = v;
        L.fstep = v;
    end

    % galvo and lens values (UITable_path: GalvoX, GalvoY, Excitation, Detection)
    d = app.UITable_path.Data;
    if isnumeric(d) && numel(d) >= 4
        L = setIf(L, 'gx', S.galvoX.value, sprintf('%.4f V', d(1)));
        L = setIf(L, 'gy', S.galvoY.value, sprintf('%.4f V', d(2)));
        L = setIf(L, 'ex', S.ext.value, sprintf('%.4f mm', d(3)));
        L = setIf(L, 'dt', S.det.value, sprintf('%.4f mm', d(4)));
        L = setIf(L, 'ff', S.focusValue, sprintf('%.4f', d(4)));
    end
    L = setIf(L, 'fs', S.focusStep, ['mm  (' app.Lightwavelight.Value ')']);

    % autofocus step hint
    zs = app.zstack_distanceum.Value;
    af = app.AutoFocusStepSizeumEditField.Value;
    hint = '';
    if zs > 0 && round(af / zs) == 0
        hint = 'AF step < z step / 2: no autofocus';
    end
    L = setIf(L, 'af', S.afHint, hint);

    % tile grid
    td = app.TileTable.Data;
    key = {td, t, S.themeKey, nT, S.tilePanel.Position(3)};
    if ~isfield(L, 'grid') || ~isequal(L.grid, key) || isempty(S.tileShape)
        S = drawTileGrid(app, S, tileGridData(app, td, t, c), c);   % (R2019a: buttons, not uihtml)
        L.grid = key;
    end

    % (R2019a: no WordWrap) the tile focus line (set by the app) on two lines when long
    tf = app.TileFocusInfo.Text;
    if ischar(tf) && numel(tf) > 34 && ~any(tf == newline)
        app.TileFocusInfo.Text = wrapLine(tf, 34);
    end

    % summaries of collapsed modules
    keys = fieldnames(S.mods);
    for i = 1:numel(keys)
        m = S.mods.(keys{i});
        if m.open
            continue;
        end
        L = setIf(L, ['sum_' keys{i}], m.sum, moduleSummary(app, keys{i}, t, nT, y));
    end

    S.last = L;
    setappdata(fig, 'lsLayout', S);
catch err
    if ~isequal(lastMsg, err.message)
        fprintf('applyLayout sync: %s\n', err.message);
        lastMsg = err.message;
    end
end
end

function s = wrapLine(s, n)
% (R2019a) break a line at the last space before n characters (repeatedly)
out = '';
while numel(s) > n
    k = find(s(1:n + 1) == ' ', 1, 'last');
    if isempty(k)
        k = n;
    end
    out = [out strtrim(s(1:k)) newline]; %#ok<AGROW>
    s = strtrim(s(k + 1:end));
end
s = [out s];
end

function S = drawTileGrid(app, S, d, c)
% (R2019a: no uihtml) the tile grid of tileGrid.html as buttons: tiles placed as on the
% sample (rows = stage X down, columns = stage Z to the left), 56 px high, at least 62 px
% wide (wider when they fit), saved = green tint, skipped = muted, current = accent tint +
% bold; a click asks "Move the stage to tile N?" (selectTileFromTable, as the table click)
gl = S.tileGrid;
n = numel(d.tiles);
availW = S.tilePanel.Position(3) - 8;
if d.cols > 0 && d.cols * 66 <= availW
    cw = repmat({'1x'}, 1, d.cols);
else
    cw = repmat({62}, 1, max(d.cols, 1));
end
shape = [d.rows, d.cols, n, availW];
if ~isequal(S.tileShape, shape)
    delete(S.tileBtns(isvalid(S.tileBtns)));
    S.tileBtns = gobjects(0);
    if n == 0
        gl.RowHeight = {56};
        gl.ColumnWidth = {'1x'};
        S.tileEmpty.Visible = 'on';
    else
        S.tileEmpty.Visible = 'off';
        gl.RowHeight = repmat({56}, 1, d.rows);
        gl.ColumnWidth = cw;
        S.tileBtns = gobjects(1, n);
        for k = 1:n
            t = d.tiles(k);
            b = uibutton(gl, 'Text', '', 'FontSize', 10, 'FontName', 'Consolas', ...
                'HorizontalAlignment', 'left', 'ButtonPushedFcn', @(~, ~) tileClicked(app, t.n));
            b.Layout.Row = t.r;
            b.Layout.Column = t.c;
            S.tileBtns(k) = b;
        end
    end
    S.tileShape = shape;
end
for k = 1:min(n, numel(S.tileBtns))
    t = d.tiles(k);
    b = S.tileBtns(k);
    if strcmp(t.state, 'skip')
        txt = {sprintf('%d', t.n), 'skip'};
    else
        txt = {sprintf('%d', t.n), ['S ' t.s], ['E ' t.e], t.f};
    end
    bg = c.sf;
    fc = c.tx;
    fw = 'normal';
    if strcmp(t.state, 'saved')
        bg = 0.82 * c.sf + 0.18 * c.ok;
    elseif strcmp(t.state, 'skip')
        bg = c.sf2;
        fc = c.mu;
    end
    if t.n == d.cur
        bg = 0.78 * c.sf + 0.22 * c.ac;
        fw = 'bold';
    end
    set(b, 'Text', txt, 'BackgroundColor', bg, 'FontColor', fc, 'FontWeight', fw, ...
        'Tooltip', sprintf('Tile %d  start %s  end %s  %s', t.n, t.s, t.e, t.f));
end
end

function tileClicked(app, n)
% a tile button was clicked: same as a click in the old tile table
selectTileFromTable(app, struct('Indices', [n 1]));
end

function L = setIf(L, f, h, txt)
if ~isfield(L, f) || ~isequal(L.(f), txt)
    h.Text = txt;
    L.(f) = txt;
end
end

function s = moduleSummary(app, key, t, nT, y)
switch key
    case 'acq'
        cols = {'488', '561', '640', '730'};
        on = cellfun(@(cc) app.(['W' cc 'nmCheckBox']).Value, cols);
        s = sprintf('%d colors, 640 %s', nnz(on), app.Mode640nmDropDown.Value);
    case 'paint'
        if app.PaintButton.Value
            s = 'on';
        else
            s = 'off';
        end
    case 'live'
        s = sprintf('%s, %.1f mW', app.Lightwavelight.Value, app.LaserPower.Value);
    case 'beam'
        d = app.UITable_path.Data;
        if isnumeric(d) && numel(d) >= 4
            s = sprintf('GX %.3f  GY %.3f', d(1), d(2));
        else
            s = '';
        end
    case 'tiles'
        s = sprintf('%d tiles', nT);
    case 'tilez'
        s = sprintf('tile %d, depth %.0f', t, y);
    otherwise
        s = '';
end
end

function d = tileGridData(app, td, cur, c)
% tiles placed as on the sample: rows = stage X (down), columns = stage Z (to the left),
% from the tile positions themselves (also for imported tile lists)
d.cur = cur;
d.colors = struct('bg', c.bgHex, 'sf', c.sfHex, 'sf2', c.sf2Hex, 'bd', c.bdHex, 'tx', c.txHex, ...
    'mu', c.muHex, 'ac', c.acHex, 'ok', c.okHex);
xyz = app.xyzScanArray;
n = size(xyz, 2);
if n == 0 || size(td, 1) < n
    d.rows = 0;
    d.cols = 0;
    d.tiles = [];
    return;
end
xs = unique(round(xyz(1, :)));
zs = unique(round(xyz(3, :)));
d.rows = numel(xs);
d.cols = numel(zs);
tiles = repmat(struct('n', 0, 'r', 0, 'c', 0, 's', '', 'e', '', 'f', '', 'state', ''), 1, n);
for k = 1:n
    r = find(xs == round(xyz(1, k)), 1);
    cz = numel(zs) - find(zs == round(xyz(3, k)), 1) + 1;
    st = td{k, 2};
    if strcmp(st, 'skip')
        state = 'skip';
    elseif strcmp(st, 'none')
        state = 'todo';
    else
        state = 'saved';
    end
    foc = td(k, 4:7);
    nSet = nnz(~cellfun(@isempty, foc) & ~strcmp(foc, 'default'));
    if nSet == 0
        f = 'default';
    else
        f = sprintf('%d focus', nSet);
    end
    s = st;
    e = td{k, 3};
    if strcmp(state, 'todo')
        s = '-';
        e = '-';
    end
    tiles(k) = struct('n', k, 'r', r, 'c', cz, 's', s, 'e', e, 'f', f, 'state', state);
end
d.tiles = tiles;
end
