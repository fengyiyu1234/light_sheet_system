function P = readImagingProgress(folder)
% READIMAGINGPROGRESS  Which tiles / colors of the last run in FOLDER are done (2026-12-08).
%   P = readImagingProgress(folder), used by resumeImaging.m (Resume imaging button).
%   P.source     'csv'  from imaging_progress.csv (imagingProgress.m), tile and color level
%                'log'  no csv (runs before 2026-12-08): from the [tile] lines of the
%                       matlab_log_*.txt in the folder, tile level only
%                ''     nothing found
%   P.paramFile  name of the run's imaging_params_*.xlsx ('' if not known)
%   P.started    start time of the run (text)
%   P.tileDone   logical row, true = tile done (imaged or skipped): not imaged again
%   P.colorDone  logical (tiles x 4: 488/561/640/730), colors done on tiles that are not done
%   P.nTiles     number of tiles of the run as written in the log ([tile] k/N), 0 if unknown
%   P.lastEvent  last line of the csv / log that is not "done" (e.g. 'stopped tile 28: ...')
%   Only the last run in the folder counts: the last 'start' line of the csv (a resume
%   adds 'resume' lines to the same run), or the last "start image all tiles" line of the
%   log for this folder. The arrays are as long as the highest tile number found.
P = struct('source', '', 'paramFile', '', 'started', '', 'tileDone', false(1, 0), ...
    'colorDone', false(0, 4), 'nTiles', 0, 'lastEvent', '');
folder = char(folder);
csv = fullfile(folder, 'imaging_progress.csv');
if exist(csv, 'file') == 2
    P = fromCsv(P, csv);
end
if isempty(P.source)
    P = fromLog(P, folder);
end
end

function P = fromCsv(P, file)
lines = splitLines(fileread(file));
rows = cell(0, 6);
for i = 1:numel(lines)
    f = strsplit(lines{i}, ',', 'CollapseDelimiters', false);
    if numel(f) < 4 || strcmp(f{1}, 'time')
        continue;
    end
    f(end+1:6) = {''};
    rows(end+1, :) = [f(1:5), {strjoin(f(6:end), ',')}]; %#ok<AGROW>
end
first = find(strcmp(rows(:, 4), 'start'), 1, 'last');
if isempty(first)
    return;   % no run started: no progress
end
P.source = 'csv';
P.paramFile = rows{first, 6};
P.started = rows{first, 1};
names = {'488', '561', '640', '730'};
for i = first:size(rows, 1)
    t = str2double(rows{i, 2});
    st = rows{i, 4};
    if ~isfinite(t) || t < 0
        continue;
    end
    if t >= 1
        P = grow(P, t);
    end
    if strcmp(st, 'done') || strcmp(st, 'skipped')
        if strcmp(rows{i, 3}, 'all')
            P.tileDone(t) = true;
        else
            k = find(strcmp(rows{i, 3}, names), 1);
            if ~isempty(k) && t >= 1
                P.colorDone(t, k) = true;
            end
        end
    elseif ~any(strcmp(st, {'start', 'resume'}))
        P.lastEvent = strtrim(sprintf('%s tile %s %s: %s', st, rows{i, 2}, rows{i, 3}, rows{i, 6}));
    end
end
end

function P = fromLog(P, folder)
d = dir(fullfile(folder, 'matlab_log_*.txt'));
if isempty(d)
    return;
end
[~, order] = sort({d.name});   % names carry the date: oldest first
lines = {};
for i = order
    try
        lines = [lines, splitLines(fileread(fullfile(folder, d(i).name)))]; %#ok<AGROW>
    catch
    end
end
key = normFolder(folder);
first = 0;
for i = 1:numel(lines)
    tok = regexp(lines{i}, '^==== start image all tiles: (.*), folder (.*) ====$', 'tokens', 'once');
    if ~isempty(tok) && strcmp(normFolder(tok{2}), key)
        first = i;
        P.started = tok{1};
    end
end
if first == 0
    return;
end
P.source = 'log';
for i = first+1:numel(lines)
    L = lines{i};
    if startsWith(L, '==== start image all tiles:')
        break;   % next run (another folder, the same folder was handled above)
    end
    tok = regexp(L, '^Parameters saved to: (.*)$', 'tokens', 'once');
    if ~isempty(tok) && isempty(P.paramFile)
        [~, n, e] = fileparts(strtrim(tok{1}));
        P.paramFile = [n e];
        continue;
    end
    tok = regexp(L, '^\[tile\] tile (\d+)/(\d+): (.*)$', 'tokens', 'once');
    if isempty(tok)
        continue;
    end
    t = str2double(tok{1});
    P.nTiles = str2double(tok{2});
    P = grow(P, t);
    rest = tok{3};
    bad = contains(rest, '[error') || contains(rest, '[cancelled') || startsWith(rest, 'stopped after');
    good = ~isempty(regexp(rest, '^\d+ layers imaged', 'once')) || startsWith(rest, 'skipped') || ...
        contains(rest, 'done before the resume');
    if good && ~bad
        P.tileDone(t) = true;
    elseif bad
        P.lastEvent = sprintf('tile %d: %s', t, rest);
    end
end
end

function P = grow(P, t)
if t > numel(P.tileDone)
    P.tileDone(end+1:t) = false;
end
if t > size(P.colorDone, 1)
    P.colorDone(end+1:t, :) = false;
end
end

function c = splitLines(txt)
c = regexp(txt, '\r?\n', 'split');
c = c(~cellfun(@isempty, strtrim(c)));
end

function k = normFolder(f)
k = lower(strrep(strtrim(char(f)), '/', '\'));
while numel(k) > 3 && k(end) == '\'
    k = k(1:end-1);
end
end
