function paramSummary(file)
% PARAMSUMMARY  Put all parameters of an imaging_params_*.xlsx into one sheet.
%   paramSummary(file) writes sheet 'Summary' (first sheet of the file): the
%   contents of every other sheet, one below the other, each under a title line.
%   Also deletes the empty sheets Sheet1..Sheet3 that a new xlsx file has and puts
%   the sheets in this order: Summary, 1_Offset, 2_HDPR, 3_AFG, 4_ImageParams,
%   8_Settings, then the others. The other sheets stay: Resume imaging and
%   "load tiles" read them by name. Running it again rebuilds 'Summary'
%   (e.g. after 9_TotalTime was added). Works on older parameter files too.
%   (2026-12-09, MATLAB R2019a compatible.)

sections = {
    '8_Settings',       'Settings'
    '4_ImageParams',    'Laser power and exposure'
    '1_Offset',         'Offset table (galvo, detection / excitation lens)'
    '2_HDPR',           'HDPR'
    '3_AFG',            'AFG'
    'Grid',             'Tile grid'
    'Tiles',            'Tiles (one row per tile, scan-pattern order)'
    '7_Slices_Grid',    'Slices per tile (grid)'
    '5_Start_Pos_Grid', 'Start position per tile (um, grid)'
    '6_End_Pos_Grid',   'End position per tile (um, grid)'
    '9_Skipped_Grid',   'Skipped tiles (grid, 1 = skipped)'
    '10_Focus',         'Detection lens focus used (per tile and color)'
    'FocusSegments',    'Focus editor segments'
    '9_TotalTime',      'Total imaging time'
    };
front = {'Summary', '1_Offset', '2_HDPR', '3_AFG', '4_ImageParams', '8_Settings'};

% old Summary and empty default sheets out; gives the sheet names
names = tidyParamWorkbook(file, {'Summary'}, front);
known = ismember(sections(:, 1)', names);
others = setdiff(names, sections(:, 1)', 'stable');
list = [sections(known, :); [others(:), others(:)]];

[~, f, e] = fileparts(file);
blocks = {{'Imaging parameters: all sheets of this file in one place'; ...
           ['File: ', f, e]; ...
           'The sheets after this one hold the same values (read by Resume imaging and load tiles).'}};
for i = 1:size(list, 1)
    try
        R = readcell(file, 'Sheet', list{i, 1});
    catch err
        R = {['(could not read: ', err.message, ')']};
    end
    blocks{end+1} = [{''}; {['>> ', list{i, 2}, '  [sheet ', list{i, 1}, ']']}]; %#ok<AGROW>
    blocks{end+1} = R; %#ok<AGROW>
end

w = max(cellfun(@(b) size(b, 2), blocks));
h = sum(cellfun(@(b) size(b, 1), blocks));
C = cell(h, w);
r = 0;
for i = 1:numel(blocks)
    b = blocks{i};
    C(r+1:r+size(b, 1), 1:size(b, 2)) = b;
    r = r + size(b, 1);
end
for i = 1:numel(C)
    if isa(C{i}, 'missing')   % empty cells read back as missing (not ismissing: in R2019a it is true for text with a space)
        C{i} = [];
    end
end
ws = warning('off', 'MATLAB:xlswrite:AddSheet');   % "Added specified worksheet"
restoreWarn = onCleanup(@() warning(ws));
writecell(C, file, 'Sheet', 'Summary');
tidyParamWorkbook(file, {}, front);   % Summary was added last: move it first
end
