function resumeImaging(app)
% RESUMEIMAGING  "Resume imaging" button (applyLayout, left of Start imaging all tiles), 2026-12-08.
%   Images the tiles of an interrupted run that are not done yet, into the same folder,
%   with the parameters of that run. The images already taken are not touched.
%     1. Checks (a message and nothing else if one fails): save folder set; an
%        imaging_params_*.xlsx in it (error if none); the progress of the run from
%        imaging_progress.csv (readImagingProgress; runs before 2026-12-08: the log).
%     2. A dialog (Cancel is the default, Enter / Esc do not start anything) shows the
%        run, the tiles done and to image, and every parameter of the window that differs
%        from the parameter file.
%     3. "Resume imaging": the parameters of the file are put into the window (tile list,
%        colors, z step, powers, exposures, autofocus, 640 nm mode, offset / HDPR / AFG
%        tables), and "start image all tiles" runs with app.resumeState: done tiles are
%        skipped (no blank images written again), done colors of a tile are skipped, the
%        interrupted color is imaged from its first layer. The global z grid is that of
%        the full tile list, so file names are the same as in the first part of the run.
%   The AFG offsets (afg1 / afg2 offset) are not in the parameter file: the current
%   values are used. Stage coordinates are absolute: the sample must not have been moved.
fig = app.UIFigure;
ttl = 'Resume imaging';
folder = char(app.dirname);
if isempty(folder) || strcmpi(folder, 'D:\Data') || exist(folder, 'dir') ~= 7
    uialert(fig, ['Set the save directory (Image saving directory) to the folder of the ', ...
        'interrupted run first.'], ttl, 'Icon', 'error');
    return;
end
xl = dir(fullfile(folder, 'imaging_params_*.xlsx'));
xl = xl(~startsWith({xl.name}, '~$'));
if isempty(xl)
    uialert(fig, sprintf(['No imaging_params_*.xlsx in\n%s\n\nResume needs the parameter file ', ...
        'that "Start imaging all tiles" wrote into this folder. Nothing was started.'], folder), ...
        ttl, 'Icon', 'error');
    return;
end
P = readImagingProgress(folder);
if isempty(P.source)
    uialert(fig, sprintf(['Neither imaging_progress.csv nor an imaging log of this folder was ', ...
        'found in\n%s\n\nIt is not known which tiles are done. Nothing was started.'], folder), ...
        ttl, 'Icon', 'error');
    return;
end
% parameter file of the run (named in the progress), else the newest
if ~isempty(P.paramFile) && any(strcmpi({xl.name}, P.paramFile))
    paramFile = P.paramFile;
    paramNote = '';
else
    [~, k] = max([xl.datenum]);
    paramFile = xl(k).name;
    paramNote = sprintf(' (the newest; the progress names "%s")', P.paramFile);
    if isempty(P.paramFile)
        paramNote = ' (the newest)';
    end
end
try
    F = readParams(fullfile(folder, paramFile));
catch err
    uialert(fig, sprintf('Could not read %s:\n%s\n\nNothing was started.', paramFile, err.message), ...
        ttl, 'Icon', 'error');
    return;
end
n = numel(F.cp);
if numel(P.tileDone) > n || (P.nTiles > 0 && P.nTiles ~= n)
    uialert(fig, sprintf(['The progress of the run has %d tiles, the parameter file %s has %d. ', ...
        'They do not belong together. Nothing was started.'], max(numel(P.tileDone), P.nTiles), ...
        paramFile, n), ttl, 'Icon', 'error');
    return;
end
tileDone = false(1, n);
tileDone(1:numel(P.tileDone)) = P.tileDone;
colorDone = false(n, 4);
colorDone(1:size(P.colorDone, 1), :) = P.colorDone;
skip = arrayfun(@(c) isequal(c.skip, true), F.cp(:))';
todo = find(~tileDone);
if isempty(todo)
    uialert(fig, sprintf('All %d tiles of this run are done (%s). Nothing to image.', n, paramFile), ttl);
    return;
end
if all(skip(todo))
    uialert(fig, 'Only skipped tiles are left: nothing to image.', ttl);
    return;
end

% ---- dialog ----
names = {'488', '561', '640', '730'};
todoTxt = rangeText(todo(~skip(todo)));
if any(skip(todo))
    todoTxt = [todoTxt, sprintf('; blank images for skipped tile(s) %s', rangeText(todo(skip(todo))))];
end
part = todo(any(colorDone(todo, :) & F.colorOn, 2)');
partTxt = '';
for t = part
    partTxt = [partTxt, sprintf('\nTile %d: %s already done, not imaged again.', t, ...
        strjoin(names(colorDone(t, :) & F.colorOn), '/'))]; %#ok<AGROW>
end
if strcmp(P.source, 'csv')
    srcTxt = 'imaging_progress.csv';
else
    srcTxt = 'the imaging log (tile level only: an interrupted tile is imaged again with all colors)';
end
diffs = paramDiffs(app, F);
if isempty(diffs)
    diffTxt = 'The window has the same parameters as the file.';
else
    shown = diffs(1:min(end, 12));
    if numel(diffs) > 12
        shown{end+1} = sprintf('... and %d more', numel(diffs) - 12);
    end
    diffTxt = sprintf('These parameters of the window differ from the file and will be set as in the file:\n  %s', ...
        strjoin(shown, sprintf('\n  ')));
end
msg = sprintf(['Run started %s, folder\n%s\nParameter file: %s%s\nProgress from %s.\n\n', ...
    'Done: %d of %d tiles. To image: %s.%s\n\n%s\n\n', ...
    'AFG offsets are not in the parameter file: the current values are used.\n', ...
    'The sample and the stage must not have been moved or re-homed since the run ', ...
    '(stage positions are absolute).'], P.started, folder, paramFile, paramNote, srcTxt, ...
    nnz(tileDone), n, todoTxt, partTxt, diffTxt);
answer = uiconfirm(fig, msg, ttl, 'Options', {'Resume imaging', 'Cancel'}, ...
    'DefaultOption', 2, 'CancelOption', 2, 'Icon', 'warning');
if ~strcmp(answer, 'Resume imaging')
    return;
end

% ---- parameters of the file into the window, then start ----
applyParams(app, F);
app.resumeState = struct('tileDone', tileDone, 'colorDone', colorDone, 'paramFile', paramFile, ...
    'source', P.source);
clearAtEnd = onCleanup(@() clearResume(app));   % also if the start stops at a check
fprintf('==== resume imaging: %s, folder %s, parameter file %s, progress from %s; to image: %s ====\n', ...
    char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')), folder, paramFile, P.source, todoTxt);
startFcn = app.startimagealltilesButton.ButtonPushedFcn;
startFcn(app.startimagealltilesButton, []);
end

function clearResume(app)
if isvalid(app)
    app.resumeState = [];
end
end

function F = readParams(file)
% everything resume needs from an imaging_params_*.xlsx (MATLAB R2019a: readtable / readcell)
[F.cp, F.xyz, F.V, F.H, F.zStepTiles] = readTileList(file);
ip = readcell(file, 'Sheet', '4_ImageParams');
F.power = nan(1, 4);
F.exposure = nan(1, 4);
rows = {'488nm', '561nm', '640nm', '730nm'};
for k = 1:4
    r = find(strcmp(ip(:, 1), rows{k}), 1);
    if isempty(r)
        error('sheet 4_ImageParams has no row %s', rows{k});
    end
    F.power(k) = toNum(ip{r, 2});
    F.exposure(k) = toNum(ip{r, 3});
end
st = readcell(file, 'Sheet', '8_Settings');
wl = char(string(setting(st, 'Selected Wavelengths')));
F.colorOn = [contains(wl, '488'), contains(wl, '561'), contains(wl, '640'), contains(wl, '730')];
F.zStep = toNum(setting(st, 'Z Stack Step (um)'));
F.afStep = toNum(setting(st, 'AutoFocus Step (um)'));
F.afMethod = char(string(setting(st, 'AutoFocus Method')));
F.mode640 = char(string(setting(st, 'Mode 640nm')));
F.offset = readtable(file, 'Sheet', '1_Offset');
hd = readcell(file, 'Sheet', '2_HDPR');
for i = 1:numel(hd)   % as at start-up: every cell as text
    if any(ismissing(hd{i}))
        hd{i} = '';
    elseif isnumeric(hd{i})
        hd{i} = num2str(hd{i});
    end
end
F.hdpr = hd;
F.afg = readtable(file, 'Sheet', '3_AFG');
end

function v = setting(st, name)
r = find(strcmp(st(:, 1), name), 1);
if isempty(r)
    error('sheet 8_Settings has no "%s"', name);
end
v = st{r, 2};
end

function v = toNum(x)
if isnumeric(x)
    v = double(x);
else
    v = str2double(string(x));
end
end

function d = paramDiffs(app, F)
% text list of the window values that differ from the file
d = {};
names = {'488', '561', '640', '730'};
on = [app.W488nmCheckBox.Value, app.W561nmCheckBox.Value, app.W640nmCheckBox.Value, app.W730nmCheckBox.Value] == 1;
if ~isequal(on, F.colorOn)
    d{end+1} = sprintf('colors: %s (file: %s)', colorList(names(on)), colorList(names(F.colorOn)));
end
d = num1(d, 'z step (um)', app.zstack_distanceum.Value, F.zStep);
d = num1(d, 'autofocus step (um)', app.AutoFocusStepSizeumEditField.Value, F.afStep);
if ~strcmp(app.AutoFocusDropDown.Value, F.afMethod)
    d{end+1} = sprintf('autofocus method: %s (file: %s)', app.AutoFocusDropDown.Value, F.afMethod);
end
if ~strcmp(app.Mode640nmDropDown.Value, F.mode640)
    d{end+1} = sprintf('Mode 640nm: %s (file: %s)', app.Mode640nmDropDown.Value, F.mode640);
end
for k = 1:4
    d = num1(d, [names{k} ' nm power (mW)'], app.(['Power_' names{k} 'EditField']).Value, F.power(k));
    d = num1(d, [names{k} ' nm exposure (ms)'], app.(['Exposure_' names{k} 'EditField']).Value, F.exposure(k));
end
if tilesDiffer(app, F)
    d{end+1} = sprintf('tile list (file: %d x %d tiles with their positions, start / end, skip and focus)', F.V, F.H);
end
if tableDiffers(app.UITable_offset.Data, F.offset)
    d{end+1} = 'offset table (galvo / lens offsets per color)';
end
if ~isequal(cellText(app.HDPRTable.Data), cellText(F.hdpr))
    d{end+1} = 'HDPR table (640 nm Analog powers / exposures)';
end
if tableDiffers(app.state_afg, F.afg)
    d{end+1} = 'AFG table (top / bottom of the light-sheet scan)';
end
end

function s = colorList(c)
if isempty(c)
    s = 'none';
else
    s = strjoin(c, '/');
end
end

function d = num1(d, name, a, b)
if ~(isequal(a, b) || (isnumeric(a) && isnumeric(b) && abs(double(a) - double(b)) < 1e-9))
    d{end+1} = sprintf('%s: %g (file: %g)', name, a, b);
end
end

function tf = tilesDiffer(app, F)
tf = true;
try
    cp = app.checkpoints_multipletile;
    if numel(cp) ~= numel(F.cp) || app.VerticaltileEditField.Value ~= F.V || app.HorizontaltileEditField.Value ~= F.H
        return;
    end
    for i = 1:numel(cp)
        for f = {'xPos', 'zPos', 'start_pos', 'end_pos'}
            if abs(double(cp(i).(f{1})) - double(F.cp(i).(f{1}))) > 1e-3
                return;
            end
        end
        if isequal(cp(i).skip, true) ~= isequal(F.cp(i).skip, true)
            return;
        end
        if isfield(F.cp, 'tile_focus') && isfield(cp, 'tile_focus') && ...
                ~isequaln(round(double(cp(i).tile_focus) * 1e6), round(double(F.cp(i).tile_focus) * 1e6))
            return;
        end
    end
    tf = false;
catch
end
end

function tf = tableDiffers(a, b)
% numeric columns that both tables have (names of the file as read back)
tf = false;
try
    if ~istable(a) || ~istable(b) || height(a) ~= height(b)
        tf = true;
        return;
    end
    for v = intersect(a.Properties.VariableNames, b.Properties.VariableNames)
        x = a.(v{1});
        y = b.(v{1});
        if isnumeric(x) && isnumeric(y) && ~isequaln(round(double(x) * 1e9), round(double(y) * 1e9))
            tf = true;
            return;
        end
    end
catch
    tf = true;
end
end

function c = cellText(c)
if istable(c)
    c = table2cell(c);
end
for i = 1:numel(c)
    if isnumeric(c{i})
        c{i} = num2str(c{i});
    end
    c{i} = strtrim(char(string(c{i})));
end
end

function applyParams(app, F)
names = {'488', '561', '640', '730'};
for k = 1:4
    app.(['W' names{k} 'nmCheckBox']).Value = F.colorOn(k);
    setNum(app.(['Power_' names{k} 'EditField']), F.power(k));
    setNum(app.(['Exposure_' names{k} 'EditField']), F.exposure(k));
end
setNum(app.zstack_distanceum, F.zStep);
setNum(app.AutoFocusStepSizeumEditField, F.afStep);
if any(strcmp(app.AutoFocusDropDown.Items, F.afMethod))
    app.AutoFocusDropDown.Value = F.afMethod;
end
if any(strcmp(app.Mode640nmDropDown.Items, F.mode640))
    app.Mode640nmDropDown.Value = F.mode640;
end
if tilesDiffer(app, F)
    % as "load tiles" (importTiles): the tile list of the file becomes the scan pattern
    app.xyzScanArray = F.xyz;
    app.checkpoints_multipletile = F.cp;
    app.startSavedTile = 0;
    app.endSavedTile = 0;
    app.VerticaltileEditField.Value = F.V;
    app.HorizontaltileEditField.Value = F.H;
    app.xinitPos = mean(F.xyz(1, :)); app.yinitPos = mean(F.xyz(2, :)); app.zinitPos = mean(F.xyz(3, :));
    app.movetotileSpinner.Value = 0;
    app.StatusLamp.Color = [0 1 0];
    app.xyzScanArray_status = true;
    saved = arrayfun(@(c) isequal(c.saved, true), F.cp(:));
    skipped = arrayfun(@(c) isequal(c.skip, true), F.cp(:));
    first = find(saved & ~skipped, 1);
    if ~isempty(first)
        app.startofeachtileEditField.Value = F.cp(first).start_pos;
        app.endofeachtileEditField.Value = F.cp(first).end_pos;
    end
    if any(saved)
        updateTileStatus(app, find(saved, 1));
    end
    refreshTileTable(app);
end
if tableDiffers(app.UITable_offset.Data, F.offset)
    T = app.UITable_offset.Data;   % keep the table of the window, take the numbers of the file
    for v = intersect(T.Properties.VariableNames, F.offset.Properties.VariableNames)
        if isnumeric(T.(v{1})) && isnumeric(F.offset.(v{1}))
            T.(v{1}) = F.offset.(v{1});
        end
    end
    app.UITable_offset.Data = T;
    refreshOffsetView(app);
end
if ~isequal(cellText(app.HDPRTable.Data), cellText(F.hdpr)) && iscell(app.HDPRTable.Data) && ...
        isequal(size(app.HDPRTable.Data), size(F.hdpr))
    app.HDPRTable.Data = F.hdpr;
end
if tableDiffers(app.state_afg, F.afg)
    A = app.state_afg;
    for v = intersect(A.Properties.VariableNames, F.afg.Properties.VariableNames)
        if isnumeric(A.(v{1})) && isnumeric(F.afg.(v{1}))
            A.(v{1}) = F.afg.(v{1});
        end
    end
    app.state_afg = A;
end
end

function setNum(h, v)
% a number of the file into an edit field (not an empty / unreadable cell)
if isfinite(v)
    h.Value = v;
end
end

function s = rangeText(v)
% [1 2 3 5 7 8] -> '1-3, 5, 7-8'
if isempty(v)
    s = 'none';
    return;
end
v = reshape(sort(v(:)), 1, []);
parts = {};
a = v(1);
b = v(1);
for x = [v(2:end), NaN]
    if x == b + 1
        b = x;
    else
        if a == b
            parts{end+1} = sprintf('%d', a); %#ok<AGROW>
        else
            parts{end+1} = sprintf('%d-%d', a, b); %#ok<AGROW>
        end
        a = x;
        b = x;
    end
end
s = strjoin(parts, ', ');
end
