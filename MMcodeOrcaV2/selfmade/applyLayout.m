function applyLayout(app)
% APPLYLAYOUT  Arrange LightSheetControl by workflow (called once from startupFcn).
%
%   (2026-12-02) Layout v3 ("modern" design agreed with Fengyi on the design canvas):
%     top bar  : title, colour theme, Shutter, one Live View button (open / stop)
%     column 1 : Acquisition (save folder, colors + power/exposure, 640 nm mode with the
%                Analog list only in Analog, z step, AF step + method, reset / start)
%                Paint overview (collapsed at start)
%     column 2 : Live channel (wavelength, laser power with arrows, filter, path,
%                exposure, contrast, AFG scan, save image, grid)
%                Beam alignment (galvo X/Y, excitation and detection lens as cards with
%                arrows only, offset table, save offset)
%     column 3 : Tile pattern (V x H, create pattern, tiles drawn where they are on the
%                sample, 3 rows visible, click a tile -> "Move the stage to tile N?")
%                Tile Z & focus (tile, 1 Move: arrows + depth buttons + position, Min Z,
%                depth steps; 2 Fine focus; 3 Save)
%   Every module can be collapsed (click its title); the column widths can be dragged
%   (the bars between the columns; double-click = default width). Theme, collapsed modules
%   and widths are kept with setpref('LightSheetControl', ...).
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

fig = app.UIFigure;
fig.Position = [1 41 960 960];          % left half of the screen, above the taskbar
prefs = loadPrefs();

S = struct();
S.app = app;
S.mods = struct();
S.last = struct();
S.themeKey = prefs.theme;
S.widths = [prefs.w1 prefs.w2];
S.defaultWidths = [250 290];
S.accentButtons = gobjects(0);
S.softButtons = gobjects(0);
S.boxes = gobjects(0);
S.grids = gobjects(0);
S.flatButtons = gobjects(0);
S.mutedLabels = gobjects(0);

% hidden panel for the components that are not shown any more
bin = uipanel(fig, 'Visible', 'off', 'Position', [1 1 20 20]);

root = uigridlayout(fig, [2 1], 'RowHeight', {40, '1x'}, 'ColumnWidth', {'1x'}, ...
    'Padding', [6 6 6 6], 'RowSpacing', 6);
S.root = root;

%% top bar
top = uigridlayout(root, [1 6], 'ColumnWidth', {'fit', '1x', 'fit', 140, 96, 132}, ...
    'RowHeight', {'1x'}, 'Padding', [6 4 6 4], 'ColumnSpacing', 8);
S.top = top;
S.titleLabel = uilabel(top, 'Text', 'LightSheetControl', 'FontSize', 15, 'FontWeight', 'bold');
uilabel(top, 'Text', '');
S.mutedLabels(end+1) = uilabel(top, 'Text', 'Theme', 'HorizontalAlignment', 'right');
themes = themeList();
S.themeDrop = uidropdown(top, 'Items', themes(:, 2)', 'ItemsData', themes(:, 1)', ...
    'Value', prefs.theme, 'ValueChangedFcn', @(src, ~) setTheme(app, src.Value));
put(app.ShutterButton, top, 1, 5);
app.ShutterButton.Text = 'Shutter';
S.liveButton = uibutton(top, 'Text', 'Live View', 'FontWeight', 'bold', ...
    'ButtonPushedFcn', @(~, ~) toggleLiveView(app));
S.liveButton.Tooltip = 'Open the camera Live View (Enable Camera) / stop it (Disable Camera: shutter and lasers stay as they are)';
S.accentButtons(end+1) = S.liveButton;
hide(bin, app.EnableCam, app.DisableCam);

%% body: 3 columns with 2 drag bars
body = uigridlayout(root, [1 5], 'ColumnWidth', {S.widths(1), 10, S.widths(2), 10, '1x'}, ...
    'RowHeight', {'1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 0);
S.body = body;
for k = 1:3
    S.cols(k) = uigridlayout(body, [2 1], 'ColumnWidth', {'1x'}, 'RowHeight', {100, 100}, ...
        'Padding', [2 2 4 2], 'RowSpacing', 8, 'Scrollable', 'on');
    S.cols(k).Layout.Row = 1;
    S.cols(k).Layout.Column = 2*k - 1;
end
for k = 1:2
    bar = uipanel(body, 'BorderType', 'none', 'Tooltip', 'Drag to change the column width (double-click: default)');
    bar.Layout.Row = 1;
    bar.Layout.Column = 2*k;
    bar.ButtonDownFcn = @(~, ~) startDrag(app, k);
    S.bars(k) = bar;
end
body.RowHeight = {'1x'};   % (auto-placement may have added rows)

%% column 1: Acquisition
[S, g] = addModule(S, app, 'acq', 'Acquisition', 1, 1, 520, ...
    {24, 18, 24, 24, 24, 24, 24, 0, 0, 24, 24, 14, 34}, {'1x'});
row = uigridlayout(g, [1 3], 'ColumnWidth', {'fit', '1x', 44}, 'Padding', [0 0 0 0], 'ColumnSpacing', 4);
row.Layout.Row = 1;
S.grids(end+1) = row;
put(app.ImagesavingdirectoryButton, row, 1, 1);
app.ImagesavingdirectoryButton.Text = 'Folder';
put(app.pathEditField, row, 1, 2);
put(app.OpenPathButton, row, 1, 3);
app.OpenPathButton.Text = 'Open';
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
r.Layout.Row = 7;
S.grids(end+1) = r;
put(app.Mode640nmDropDownLabel, r, 1, 1);
app.Mode640nmDropDownLabel.Text = '640 nm mode';
app.Mode640nmDropDownLabel.HorizontalAlignment = 'left';
put(app.Mode640nmDropDown, r, 1, 2);
% 640 nm Analog list and tools: shown only in Analog (CLAUDE.md rule 7: only moved;
% the drop-down had no callback, the new one only shows/hides and greys the 640 exposure)
put(app.HDPRTable, g, 8, 1);
app.HDPRTable.ColumnWidth = {40, 40, 40, 40};
app.HDPRTable.FontSize = 9;
app.HDPRTable.Tooltip = 'Analog 640 nm: column 3 = image powers (mW) and exposures (ms); one image set per power x exposure';
r = uigridlayout(g, [1 2], 'ColumnWidth', {'1x', '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
r.Layout.Row = 9;
S.grids(end+1) = r;
put(app.SvAFG2Button, r, 1, 1);
app.SvAFG2Button.Text = 'Test matrix here';
put(app.StopAnalogButton, r, 1, 2);
app.StopAnalogButton.Text = 'Stop Analog';
S.analogRows = r;
hide(bin, app.ListofLaserPowerstogenerateHDRimageMin1Max20Label);
app.Mode640nmDropDown.ValueChangedFcn = @(~, ~) analogView(app);
r = uigridlayout(g, [1 4], 'ColumnWidth', {'1x', 46, '1x', 50}, 'Padding', [0 0 0 0], 'ColumnSpacing', 4);
r.Layout.Row = 10;
S.grids(end+1) = r;
put(app.z_step_sizeumLabel, r, 1, 1);
app.z_step_sizeumLabel.Text = 'z step um';
app.z_step_sizeumLabel.HorizontalAlignment = 'left';
put(app.zstack_distanceum, r, 1, 2);
put(app.AutoFocusStepSizeumEditFieldLabel, r, 1, 3);
app.AutoFocusStepSizeumEditFieldLabel.Text = 'AF every';
app.AutoFocusStepSizeumEditFieldLabel.HorizontalAlignment = 'right';
app.AutoFocusStepSizeumEditFieldLabel.Tooltip = ['Autofocus every this many um of the z-stack ', ...
    '(every round(AF / z step) layers; less than half a z step: no autofocus)'];
put(app.AutoFocusStepSizeumEditField, r, 1, 4);
r = uigridlayout(g, [1 2], 'ColumnWidth', {'fit', '1x'}, 'Padding', [0 0 0 0]);
r.Layout.Row = 11;
S.grids(end+1) = r;
put(app.AutoFocusDropDownLabel, r, 1, 1);
app.AutoFocusDropDownLabel.Text = 'AF method';
put(app.AutoFocusDropDown, r, 1, 2);
S.afHint = uilabel(g, 'Text', '', 'FontSize', 10, 'FontColor', [0.85 0.2 0.2]);
S.afHint.Layout.Row = 12;
r = uigridlayout(g, [1 2], 'ColumnWidth', {84, '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
r.Layout.Row = 13;
S.grids(end+1) = r;
put(app.ResetImagingButton, r, 1, 1);
app.ResetImagingButton.Text = 'Reset';
put(app.startimagealltilesButton, r, 1, 2);
app.startimagealltilesButton.Text = 'Start imaging all tiles';
app.startimagealltilesButton.FontWeight = 'bold';
S.accentButtons(end+1) = app.startimagealltilesButton;

%% column 1: Paint overview (collapsed at start)
[S, g] = addModule(S, app, 'paint', 'Paint overview', 1, 2, 96, {24, 24}, {'1x', '1x', '1x'});
put(app.PaintButton, g, 1, 1);
put(app.CenterButton, g, 1, 2);
put(app.SavepaintButton, g, 1, 3);
S.paintHint = uilabel(g, 'Text', 'Paint on: arrows move Paint, depth buttons off', 'FontSize', 10);
S.paintHint.Layout.Row = 2;
S.paintHint.Layout.Column = [1 3];
S.mutedLabels(end+1) = S.paintHint;
paintFcn = app.PaintButton.ValueChangedFcn;
app.PaintButton.ValueChangedFcn = @(src, evt) paintToggled(app, paintFcn, src, evt);
hide(bin, app.PaintModePanel, app.UpButton, app.DownButton, app.LeftButton, app.RightButton);

%% column 2: Live channel
[S, g] = addModule(S, app, 'live', 'Live channel', 2, 1, 196, {24, 30, 24, 24, 24}, {'1x', '1x'});
put(app.Lightwavelight, g, 1, 1);
put(app.LightPathDropDown, g, 1, 2);
hide(bin, app.WavelengthLabel, app.LightPathDropDownLabel);
r = uigridlayout(g, [1 3], 'ColumnWidth', {30, '1x', 30}, 'Padding', [0 0 0 0], 'ColumnSpacing', 3);
r.Layout.Row = 2; r.Layout.Column = 1;
S.grids(end+1) = r;
uibutton(r, 'Text', char(9664), 'Tooltip', 'Laser power - 0.5 mW', ...
    'ButtonPushedFcn', @(~, ~) powerStep(app, -0.5));
put(app.LaserPower, r, 1, 2);
app.LaserPower.FontSize = 14;
app.LaserPower.HorizontalAlignment = 'center';
app.LaserPower.Tooltip = 'Laser power (mW): type a number or use the arrows';
uibutton(r, 'Text', char(9654), 'Tooltip', 'Laser power + 0.5 mW', ...
    'ButtonPushedFcn', @(~, ~) powerStep(app, 0.5));
put(app.Filterwheel, g, 2, 2);
hide(bin, app.LaserPowermWEditFieldLabel, app.FilterwheelDropDownLabel);
r = uigridlayout(g, [1 2], 'ColumnWidth', {'fit', '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 4);
r.Layout.Row = 3; r.Layout.Column = 1;
S.grids(end+1) = r;
put(app.Exposure_timeEditFieldLabel, r, 1, 1);
app.Exposure_timeEditFieldLabel.Text = 'Exp. ms';
put(app.Exposure_timeEditField, r, 1, 2);
r = uigridlayout(g, [1 2], 'ColumnWidth', {'fit', '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 4);
r.Layout.Row = 3; r.Layout.Column = 2;
S.grids(end+1) = r;
put(app.ImagecontrastLabel, r, 1, 1);
app.ImagecontrastLabel.Text = 'Contrast';
put(app.Imagecontrast, r, 1, 2);
put(app.AFG_scanButton, g, 4, 1);
put(app.SaveImage, g, 4, 2);
put(app.ShowGridCheckBox, g, 5, 1);
S.mutedLabels(end+1) = uilabel(g, 'Text', '', 'FontSize', 10);   % keeps row 5 col 2

%% column 2: Beam alignment (galvo X/Y and lenses as cards, arrows only)
[S, g] = addModule(S, app, 'beam', 'Beam alignment', 2, 2, 560, ...
    {66, 66, 66, 66, 24, 118, 26}, {'1x'});
stepItems = {'0.1', '0.05', '0.01', '0.005', '0.001'};   % galvo step (V), as in v2
[S, S.galvoX, ddX] = addCard(S, g, 1, 'Galvo X', 'V', stepItems, '0.01');
[S, S.galvoY, ddY] = addCard(S, g, 2, 'Galvo Y', 'V', stepItems, '0.01');
S.galvoX.minus.ButtonPushedFcn = @(~, ~) galvoStep(app, 'X', -str2double(ddX.Value));
S.galvoX.plus.ButtonPushedFcn  = @(~, ~) galvoStep(app, 'X',  str2double(ddX.Value));
S.galvoY.minus.ButtonPushedFcn = @(~, ~) galvoStep(app, 'Y', -str2double(ddY.Value));
S.galvoY.plus.ButtonPushedFcn  = @(~, ~) galvoStep(app, 'Y',  str2double(ddY.Value));
[S, S.ext] = addLensCard(S, g, 3, 'Excitation lens', app.leftButtonExt, app.rightButtonExt, app.ExtStepsizeDropDown);
[S, S.det] = addLensCard(S, g, 4, 'Detection lens', app.leftButtonObj, app.rightButtonObj, app.ObjStepsizeDropDown);
hide(bin, app.galvo_XSlider, app.galvo_XSliderLabel, app.galvo_YSlider, app.galvo_YSliderLabel, ...
    app.ExtStepsizeDropDownLabel, app.ObjStepsizeDropDownLabel, app.ExcitationLensandDetectionLensPanel);
r = uigridlayout(g, [1 1], 'ColumnWidth', {'1x'}, 'Padding', [0 0 0 0]);
r.Layout.Row = 5;
S.grids(end+1) = r;
put(app.Reset_galvo_XYButton, r, 1, 1);
app.Reset_galvo_XYButton.Text = 'Reset galvo X/Y';
% offset table (rows = items, columns = colors); UITable_offset stays hidden with the data
app.OffsetView = uitable(g, 'Data', zeros(4, 4), ...
    'RowName', {'GalvoX'; 'GalvoY'; 'Det'; 'Ext'}, ...
    'ColumnName', {'488'; '561'; '640'; '730'}, 'ColumnEditable', true(1, 4), ...
    'ColumnWidth', {52, 52, 52, 52}, 'FontSize', 10, ...
    'CellEditCallback', @(src, event) offsetViewEdit(app, event));
app.OffsetView.Layout.Row = 6;
put(app.saveoffsetfordifferentcolorButton, g, 7, 1);
app.saveoffsetfordifferentcolorButton.Text = 'Save offset for this color';
hide(bin, app.UITable_path, app.UITable_motor, app.UITable_offset, ...
    app.RollSlider, app.RollSliderLabel, app.RollScanButton);

%% column 3: Tile pattern
[S, g] = addModule(S, app, 'tiles', 'Tile pattern', 3, 1, 300, {24, 24, 188, 26}, {'1x'});
r = uigridlayout(g, [1 6], 'ColumnWidth', {'fit', 34, 'fit', 34, 'fit', 34}, ...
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
r = uigridlayout(g, [1 4], 'ColumnWidth', {'1x', 'fit', 20, 'fit'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
r.Layout.Row = 2;
S.grids(end+1) = r;
put(app.createscanpatterncenterButton, r, 1, 1);
app.createscanpatterncenterButton.Text = 'Create pattern (centre)';
put(app.StatusLampLabel, r, 1, 2);
app.StatusLampLabel.Text = 'Lock';
put(app.StatusLamp, r, 1, 3);
app.StatusLamp.Tooltip = 'Green: only depth moves allowed';
S.axisLabel = uilabel(r, 'Text', 'X down, Z left (as Paint)', 'FontSize', 10);
S.axisLabel.Layout.Column = 4;
S.mutedLabels(end+1) = S.axisLabel;
hide(bin, app.GreensignalwillblockmotionexceptinzaxisLabel);
S.tileGrid = uihtml(g, 'HTMLSource', fullfile(fileparts(mfilename('fullpath')), 'tileGrid.html'), ...
    'HTMLEventReceivedFcn', @(~, evt) tilePicked(app, evt));
S.tileGrid.Layout.Row = 3;
r = uigridlayout(g, [1 2], 'ColumnWidth', {'1x', '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
r.Layout.Row = 4;
S.grids(end+1) = r;
put(app.importtilesButton, r, 1, 1);
put(app.exporttilesButton, r, 1, 2);
% the old row table stays (hidden): refreshTileTable fills it, the grid above shows it
app.TileTable = uitable(bin, 'ColumnName', {'#'; 'Start'; 'End'; '488'; '561'; '640'; '730'}, ...
    'RowName', {}, 'Data', cell(0, 7));
hide(bin, app.TileStatesTextAreaLabel, app.TileStatesTextArea);

%% column 3: Tile Z & focus
[S, g] = addModule(S, app, 'tilez', 'Tile Z & focus', 3, 2, 0, {30, 220, 196, 20}, {'1x'});
% tile header: previous / current / next (the spinner is hidden; same function as before)
r = uigridlayout(g, [1 3], 'ColumnWidth', {32, '1x', 32}, 'Padding', [0 0 0 0]);
r.Layout.Row = 1;
S.grids(end+1) = r;
uibutton(r, 'Text', char(9664), 'Tooltip', 'Previous tile', 'ButtonPushedFcn', @(~, ~) tileStep(app, -1));
S.tileLabel = uilabel(r, 'Text', 'Tile - / -', 'FontSize', 15, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'center');
uibutton(r, 'Text', char(9654), 'Tooltip', 'Next tile', 'ButtonPushedFcn', @(~, ~) tileStep(app, 1));
hide(bin, app.movetotileSpinnerLabel, app.movetotileSpinner);

% 1 Move
[S, mv] = addBox(S, g, 2, '1  Move', {'1x', 24}, {144, '1x'});
pad = uigridlayout(mv, [4 3], 'ColumnWidth', {44, 44, 44}, 'RowHeight', {44, 44, 44, 14}, ...
    'Padding', [0 0 0 0], 'RowSpacing', 3, 'ColumnSpacing', 3);
pad.Layout.Row = 1; pad.Layout.Column = 1;
S.grids(end+1) = pad;
put(app.Button, pad, 1, 2);      % up    (X - step)
put(app.Button_3, pad, 2, 1);    % left  (Z + step)
put(app.GetPositionButton, pad, 2, 2);
put(app.Button_2, pad, 2, 3);    % right (Z - step)
put(app.Button_4, pad, 3, 2);    % down  (X + step)
app.Button.Text = char(9650);
app.Button_4.Text = char(9660);
app.Button_3.Text = char(9664);
app.Button_2.Text = char(9654);
app.GetPositionButton.Text = char(8857);
app.GetPositionButton.Tooltip = 'Get position';
for b = [app.Button, app.Button_2, app.Button_3, app.Button_4]
    b.FontSize = 16;
end
l = uilabel(pad, 'Text', 'XY stage, arrow keys', 'FontSize', 9, 'HorizontalAlignment', 'center');
l.Layout.Row = 4; l.Layout.Column = [1 3];
S.mutedLabels(end+1) = l;
right = uigridlayout(mv, [2 2], 'ColumnWidth', {54, '1x'}, 'RowHeight', {138, 14}, ...
    'Padding', [0 0 0 0], 'ColumnSpacing', 8, 'RowSpacing', 3);
right.Layout.Row = 1; right.Layout.Column = 2;
S.grids(end+1) = right;
dep = uigridlayout(right, [2 1], 'RowHeight', {'1x', '1x'}, 'Padding', [0 0 0 0], 'RowSpacing', 3);
dep.Layout.Row = 1; dep.Layout.Column = 1;
S.grids(end+1) = dep;
% camera side (close, Y - step, Min Z) on top, away below (Fengyi, 2026-12-02)
put(app.Button_5, dep, 1, 1);
put(app.Button_6, dep, 2, 1);
app.Button_5.FontSize = 16;
app.Button_6.FontSize = 16;
app.Button_5.FontWeight = 'bold';
app.Button_6.FontWeight = 'bold';
app.Button_5.IconAlignment = 'top';
l = uilabel(right, 'Text', 'depth', 'FontSize', 9, 'HorizontalAlignment', 'center');
l.Layout.Row = 2; l.Layout.Column = 1;
S.mutedLabels(end+1) = l;
info = uigridlayout(right, [6 1], 'RowHeight', {16, 16, 24, 14, 24, 24}, ...
    'Padding', [0 0 0 0], 'RowSpacing', 3);
info.Layout.Row = [1 2]; info.Layout.Column = 2;
S.grids(end+1) = info;
S.depthLabel = uilabel(info, 'Text', 'Depth  -', 'FontName', 'Consolas', 'FontSize', 11);
S.latLabel = uilabel(info, 'Text', 'Lateral  -', 'FontName', 'Consolas', 'FontSize', 11);
mz = uigridlayout(info, [1 3], 'ColumnWidth', {'fit', 62, '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 4);
S.grids(end+1) = mz;
put(app.MinZEditFieldLabel, mz, 1, 1);
app.MinZEditFieldLabel.Text = 'Min Z';
app.MinZEditFieldLabel.FontColor = [0.9 0.25 0.25];
app.MinZEditFieldLabel.FontWeight = 'bold';
put(app.MinZEditField, mz, 1, 2);
uibutton(mz, 'Text', 'Set', 'FontSize', 10, ...
    'Tooltip', 'Min Z = current stage depth (Y)', 'ButtonPushedFcn', @(~, ~) minZHere(app));
S.minzLabel = uilabel(info, 'Text', '', 'FontName', 'Consolas', 'FontSize', 10);
st = uigridlayout(info, [1 3], 'ColumnWidth', {'1x', '1x', '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 3);
S.grids(end+1) = st;
st2 = uigridlayout(info, [1 3], 'ColumnWidth', {'1x', '1x', '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 3);
S.grids(end+1) = st2;
[~, ~, ~, keyMap] = shortcutKeys('');
isStep = startsWith(keyMap(:, 2), 'step:');
stepVals = strrep(keyMap(isStep, 2), 'step:', '');
stepKeys = upper(keyMap(isStep, 1));
if isempty(stepVals)
    stepVals = app.Inout_stepDropDown.Items(1:min(6, end))';
    stepKeys = repmat({''}, size(stepVals));
end
S.stepButtons = gobjects(1, min(6, numel(stepVals)));
S.stepValues = stepVals(:)';
for i = 1:min(6, numel(stepVals))
    if i <= 3
        parent = st;
        c = i;
    else
        parent = st2;
        c = i - 3;
    end
    txt = strrep(stepVals{i}, 'um', '');
    if ~isempty(stepKeys{i})
        txt = [stepKeys{i} ': ' txt];
    end
    S.stepButtons(i) = uibutton(parent, 'state', 'Text', txt, 'FontSize', 10, ...
        'Tooltip', ['Depth step ' stepVals{i}], ...
        'ValueChangedFcn', @(src, ~) depthStep(app, stepVals{i}, src));
    S.stepButtons(i).Layout.Column = c;
end
xy = uigridlayout(mv, [1 4], 'ColumnWidth', {'fit', '1x', 'fit', '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 4);
xy.Layout.Row = 2; xy.Layout.Column = [1 2];
S.grids(end+1) = xy;
put(app.Updown_stepDropDownLabel, xy, 1, 1);
app.Updown_stepDropDownLabel.Text = 'X step';
put(app.Updown_stepDropDown, xy, 1, 2);
put(app.Leftright_stepDropDownLabel, xy, 1, 3);
app.Leftright_stepDropDownLabel.Text = 'Z step';
put(app.Leftright_stepDropDown, xy, 1, 4);
app.Updown_stepDropDown.Tooltip = 'Step of the up/down arrows (stage X)';
app.Leftright_stepDropDown.Tooltip = 'Step of the left/right arrows (stage Z)';
hide(bin, app.Inout_stepDropDownLabel, app.Inout_stepDropDown, app.StagepositionLabel, ...
    app.XEditFieldLabel, app.YEditFieldLabel, app.ZEditFieldLabel, ...
    app.Stage_HardwareX_EditField, app.Stage_HardwareY_EditField, app.Stage_HardwareZ_EditField);

% 2 Fine focus and 3 Save side by side
two = uigridlayout(g, [1 2], 'ColumnWidth', {'1x', '1x'}, 'RowHeight', {'1x'}, ...
    'Padding', [0 0 0 0], 'ColumnSpacing', 6);
two.Layout.Row = 3;
S.grids(end+1) = two;
[S, ff] = addBox(S, two, 1, '2  Fine focus', {24, 18, 26, 26, 26, '1x'}, {'1x'});
ff.Parent.Parent.Layout.Column = 1;
r = uigridlayout(ff, [1 3], 'ColumnWidth', {30, '1x', 30}, 'Padding', [0 0 0 0], 'ColumnSpacing', 3);
r.Layout.Row = 1;
S.grids(end+1) = r;
uibutton(r, 'Text', char(9664), 'Tooltip', 'Detection lens + step (same as the Beam alignment card)', ...
    'ButtonPushedFcn', @(~, ~) pressButton(app.leftButtonObj));
S.focusValue = uilabel(r, 'Text', '-', 'FontName', 'Consolas', 'FontSize', 13, ...
    'HorizontalAlignment', 'center');
uibutton(r, 'Text', char(9654), 'Tooltip', 'Detection lens - step', ...
    'ButtonPushedFcn', @(~, ~) pressButton(app.rightButtonObj));
S.focusStep = uilabel(ff, 'Text', '', 'FontSize', 10, 'HorizontalAlignment', 'center');
S.focusStep.Layout.Row = 2;
S.mutedLabels(end+1) = S.focusStep;
b = uibutton(ff, 'Text', 'Set tile focus', 'ButtonPushedFcn', @(~, ~) setTileFocus(app));
b.Layout.Row = 3;
b = uibutton(ff, 'Text', 'Focus = default', 'ButtonPushedFcn', @(~, ~) clearTileFocus(app));
b.Layout.Row = 4;
b = uibutton(ff, 'Text', 'Focus editor', 'ButtonPushedFcn', @(~, ~) focusEditor(app));
b.Layout.Row = 5;
app.TileFocusInfo = uilabel(ff, 'Text', 'Focus of this tile and wavelength', 'FontSize', 9, ...
    'WordWrap', 'on', 'VerticalAlignment', 'top');
app.TileFocusInfo.Layout.Row = 6;
[S, sv] = addBox(S, two, 1, '3  Save', {24, 24, 40, 24, '1x'}, {'1x', 56});
sv.Parent.Parent.Layout.Column = 2;
% start = smaller Y = close to the camera, end = larger Y = away (as in v2)
put(app.saveButton_3, sv, 1, 1);
put(app.startofeachtileEditField, sv, 1, 2);
put(app.saveButton_4, sv, 2, 1);
put(app.endofeachtileEditField, sv, 2, 2);
put(app.savecheckpointsButton, sv, 3, [1 2]);
app.savecheckpointsButton.FontWeight = 'bold';
S.accentButtons(end+1) = app.savecheckpointsButton;
put(app.skiptilesButton, sv, 4, [1 2]);
app.skiptilesButton.Text = 'Skip this tile';
hide(bin, app.DeepLabel_2, app.SurfaceLabel, app.startofeachtileEditFieldLabel, app.endofeachtileEditFieldLabel);
% status line of the shortcut keys (showKeyStatus)
[~, keyHint] = shortcutKeys('');
app.KeyStatusLabel = uilabel(g, 'Text', 'Keys: J/K depth, 1-6 step, S/E start/end, N save + next tile', ...
    'FontSize', 10, 'FontWeight', 'bold', 'Tooltip', strjoin(keyHint, newline));
app.KeyStatusLabel.Layout.Row = 4;

%% shortcut keys on the buttons (keys from selfmade/shortcutKeys.m)
keyLabel(app.Button_5, keyMap, 'close', char(9650), 'Close to camera (Y - step, Min Z applies)');
keyLabel(app.Button_6, keyMap, 'away', char(9660), 'Away from camera (Y + step)');
setText(app.saveButton_3, 'Save start', keyOf(keyMap, 'save_start'));
setText(app.saveButton_4, 'Save end', keyOf(keyMap, 'save_end'));
setText(app.savecheckpointsButton, 'Save + next tile', keyOf(keyMap, 'next_tile'));
k = keyOf(keyMap, 'next_tile');
if ~isempty(k)
    app.savecheckpointsButton.Tooltip = ['Key ' k ': save checkpoints, then move to the next tile ', ...
        '(only after start and end were saved on this tile)'];
end

%% the old panels are empty now
hide(bin, app.TakingimagesonMbyNtileswithzstacksPanel, app.imageparametersPanel);

%% store, theme, collapsed modules, timer
setappdata(fig, 'lsLayout', S);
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
hg = uigridlayout(pg, [1 2], 'ColumnWidth', {'1x', 'fit'}, 'RowHeight', {'1x'}, ...
    'Padding', [0 0 0 0], 'ColumnSpacing', 4);
btn = uibutton(hg, 'Text', title, 'HorizontalAlignment', 'left', 'FontWeight', 'bold', ...
    'FontSize', 11, 'ButtonPushedFcn', @(~, ~) toggleModule(app, key));
sumL = uilabel(hg, 'Text', '', 'FontSize', 10, 'HorizontalAlignment', 'right');
g = uigridlayout(pg, [numel(rows) numel(cols)], 'RowHeight', rows, 'ColumnWidth', cols, ...
    'Padding', [0 0 0 0], 'RowSpacing', 5, 'ColumnSpacing', 6);
g.Layout.Row = 2;
S.mods.(key) = struct('panel', panel, 'pg', pg, 'hg', hg, 'btn', btn, 'sum', sumL, ...
    'content', g, 'col', col, 'row', row, 'openH', openH, 'title', title, 'open', true);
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
p.Layout.Row = row;
cg = uigridlayout(p, [2 4], 'RowHeight', {'1x', 26}, 'ColumnWidth', {40, 40, '1x', 64}, ...
    'Padding', [8 4 8 6], 'RowSpacing', 2, 'ColumnSpacing', 4);
l = uilabel(cg, 'Text', title, 'FontSize', 11);
l.Layout.Column = [1 2];
v = uilabel(cg, 'Text', '-', 'FontName', 'Consolas', 'FontSize', 16, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'right');
v.Layout.Column = [3 4];
card.minus = uibutton(cg, 'Text', char(9664));
card.minus.Layout.Row = 2; card.minus.Layout.Column = 1;
card.plus = uibutton(cg, 'Text', char(9654));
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
p.Layout.Row = row;
cg = uigridlayout(p, [2 4], 'RowHeight', {'1x', 26}, 'ColumnWidth', {40, 40, '1x', 64}, ...
    'Padding', [8 4 8 6], 'RowSpacing', 2, 'ColumnSpacing', 4);
l = uilabel(cg, 'Text', title, 'FontSize', 11);
l.Layout.Column = [1 2];
v = uilabel(cg, 'Text', '-', 'FontName', 'Consolas', 'FontSize', 16, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'right');
v.Layout.Column = [3 4];
% (as in v2: left arrow = 1PR +step, right arrow = 1PR -step; callbacks unchanged)
put(minusBtn, cg, 2, 1);
minusBtn.Text = char(9664);
put(plusBtn, cg, 2, 2);
plusBtn.Text = char(9654);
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

function setText(btn, txt, k)
if isempty(k)
    btn.Text = txt;
else
    btn.Text = [txt ' [' k ']'];
end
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
else
    m.content.Visible = 'off';
    m.btn.Text = [char(9656) '  ' upper(m.title)];
    h = 36;
end
rh = S.cols(m.col).RowHeight;
rh{m.row} = h;
S.cols(m.col).RowHeight = rh;
S.mods.(key) = m;
setappdata(app.UIFigure, 'lsLayout', S);
end

function h = moduleHeight(m)
% open height of a module from its content rows (all rows have a height in pixels)
rh = m.content.RowHeight;
num = cellfun(@isnumeric, rh);
h = sum([rh{num}]) + m.content.RowSpacing * (numel(rh) - 1) + nnz(~num) * 40 + ...
    m.pg.RowHeight{1} + m.pg.RowSpacing + m.pg.Padding(2) + m.pg.Padding(4) + 4;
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
lim = [200 420; 240 480];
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
cw{3} = S.widths(2);
S.body.ColumnWidth = cw;
end

function p = loadPrefs()
p.theme = 'light-blue';
p.collapsed = {'paint'};
p.w1 = 250;
p.w2 = 290;
g = 'LightSheetControl';
try
    if ispref(g, 'theme') && any(strcmp(themeList(), getpref(g, 'theme')))
        p.theme = getpref(g, 'theme');
    end
    if ispref(g, 'collapsed')
        p.collapsed = cellstr(getpref(g, 'collapsed'));
    end
    if ispref(g, 'widths')
        w = getpref(g, 'widths');
        p.w1 = min(max(w(1), 200), 420);
        p.w2 = min(max(w(2), 240), 480);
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
    setpref('LightSheetControl', {'theme', 'collapsed', 'widths'}, {S.themeKey, closed, S.widths});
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
% Mode 640 nm: in Analog show the HDR list (powers x exposures) and the Analog tools and
% grey the 640 nm exposure (not used in Analog; the 640 nm power stays: it is the
% reference power). Only display: the Analog imaging code is not touched.
S = getappdata(app.UIFigure, 'lsLayout');
g = S.mods.acq.content;
rh = g.RowHeight;
an = strcmp(app.Mode640nmDropDown.Value, 'Analog');
if an
    rh{8} = 84;
    rh{9} = 24;
    app.Exposure_640EditField.Enable = 'off';
    app.Exposure_640EditField.Tooltip = 'Not used in Analog (exposures come from the list below)';
else
    rh{8} = 0;
    rh{9} = 0;
    app.Exposure_640EditField.Enable = 'on';
    app.Exposure_640EditField.Tooltip = '';
end
app.HDPRTable.Visible = an;
S.analogRows.Visible = an;
g.RowHeight = rh;
setappdata(app.UIFigure, 'lsLayout', S);
setModule(app, 'acq', S.mods.acq.open);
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

function tilePicked(app, evt)
% a tile of the tile grid was clicked: same as a click in the old tile table
% (selectTileFromTable asks "Move the stage to tile N?" and moves after "Move")
if ~strcmp(evt.HTMLEventName, 'pick')
    return;
end
n = double(evt.HTMLEventData);
if isempty(n) || ~isfinite(n)
    return;
end
selectTileFromTable(app, struct('Indices', [n 1]));
end

function depthStep(app, v, src)
% depth step buttons (keys 1-6): set the hidden Depth step drop-down and run its callback
src.Value = true;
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
t = {'dark-blue', 'Dark - blue'; 'dark-teal', 'Dark - teal'; 'graphite-violet', 'Graphite - violet'; ...
    'midnight-amber', 'Midnight - amber'; 'light-blue', 'Light - blue'; 'light-paper', 'Light - paper'};
end

function c = themeColors(key)
hex = @(s) sscanf(s(2:end), '%2x')' / 255;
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
set([S.root, S.top, S.body, S.cols], 'BackgroundColor', c.bg);
set(S.bars, 'BackgroundColor', c.bg);
keys = fieldnames(S.mods);
for i = 1:numel(keys)
    m = S.mods.(keys{i});
    m.panel.BackgroundColor = c.sf;
    setBorder(m.panel, c.bd);
end
g = S.grids(isvalid(S.grids));
set(g, 'BackgroundColor', c.sf);
for i = 1:numel(S.boxes)
    if isvalid(S.boxes(i))
        S.boxes(i).BackgroundColor = c.sf2;
        setBorder(S.boxes(i), c.bd);
        kids = findall(S.boxes(i), 'Type', 'uigridlayout');
        set(kids, 'BackgroundColor', c.sf2);
    end
end
set(S.flatButtons(isvalid(S.flatButtons)), 'BackgroundColor', c.sf, 'FontColor', c.mu);
set(S.mutedLabels(isvalid(S.mutedLabels)), 'FontColor', c.mu);
set(S.accentButtons(isvalid(S.accentButtons)), 'BackgroundColor', c.ac, 'FontColor', c.acTx);
set([app.Button_5, app.Button_6], 'BackgroundColor', c.acSoft, 'FontColor', c.tx);
app.Button_5.Icon = cameraIcon(c.tx, c.acSoft);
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
    % tile header
    nT = size(app.xyzScanArray, 2);
    t = app.movetotileSpinner.Value;
    L = setIf(L, 'tile', S.tileLabel, sprintf('Tile %d / %d', t, nT));

    % positions (the hidden Stage_Hardware fields are updated by the move callbacks)
    x = app.Stage_HardwareX_EditField.Value;
    y = app.Stage_HardwareY_EditField.Value;
    z = app.Stage_HardwareZ_EditField.Value;
    L = setIf(L, 'depth', S.depthLabel, sprintf('Depth  %.1f um', y));
    L = setIf(L, 'lat', S.latLabel, sprintf('X %.1f  Z %.1f', x, z));
    stepUm = umOf(app.Inout_stepDropDown.Value);
    left = y - app.MinZEditField.Value;
    L = setIf(L, 'minz', S.minzLabel, sprintf('%.1f um to Min Z', left));
    near = left <= 2 * stepUm;
    if ~isfield(L, 'near') || L.near ~= near
        if near
            S.minzLabel.FontColor = [0.9 0.25 0.25];
        else
            S.minzLabel.FontColor = c.mu;
        end
        L.near = near;
    end

    % depth step buttons follow the drop-down (also when set by the keys 1-6)
    v = app.Inout_stepDropDown.Value;
    if ~isfield(L, 'step') || ~strcmp(L.step, v)
        for i = 1:numel(S.stepButtons)
            on = strcmp(S.stepValues{i}, v);
            S.stepButtons(i).Value = on;
            if on
                S.stepButtons(i).BackgroundColor = c.acSoft;
            else
                S.stepButtons(i).BackgroundColor = c.sf;
            end
        end
        L.step = v;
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
    L = setIf(L, 'fs', S.focusStep, ['step ' app.ObjStepsizeDropDown.Value ' mm  (' ...
        app.Lightwavelight.Value ')']);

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
    key = {td, t, S.themeKey, nT};
    if ~isfield(L, 'grid') || ~isequal(L.grid, key)
        S.tileGrid.Data = tileGridData(app, td, t, c);
        L.grid = key;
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

function L = setIf(L, f, h, txt)
if ~isfield(L, f) || ~isequal(L.(f), txt)
    h.Text = txt;
    L.(f) = txt;
end
end

function um = umOf(s)
um = NaN;
s = char(s);
if endsWith(s, 'um')
    um = str2double(s(1:end-2));
elseif endsWith(s, 'mm')
    um = 1000 * str2double(s(1:end-2));
elseif endsWith(s, 'cm')
    um = 10000 * str2double(s(1:end-2));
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
