function names = tidyParamWorkbook(file, removeNames, frontNames)
% TIDYPARAMWORKBOOK  Remove and reorder sheets of an xlsx file without Excel.
%   names = tidyParamWorkbook(file, removeNames, frontNames)
%   removeNames : sheet names to delete (missing names are ignored).
%                 Empty default sheets (Sheet1, Sheet2, ... with no cells) are
%                 always deleted too.
%   frontNames  : sheet names to put first, in this order (missing names are
%                 ignored); the other sheets keep their order behind them.
%   names       : sheet names of the file afterwards, in order.
%   The xlsx (a zip of XML files) is edited directly: workbook.xml, its rels,
%   [Content_Types].xml and docProps/app.xml. Sheet contents are not touched.
%   On an error the file is left unchanged.
%   (2026-12-09, for imaging_params_*.xlsx; MATLAB R2019a compatible.)

if nargin < 2, removeNames = {}; end
if nargin < 3, frontNames = {}; end
removeNames = cellstr(removeNames);
frontNames = cellstr(frontNames);

tmp = tempname;
mkdir(tmp);
cleanTmp = onCleanup(@() rmdir(tmp, 's'));
unzip(file, tmp);

wbF  = fullfile(tmp, 'xl', 'workbook.xml');
relF = fullfile(tmp, 'xl', '_rels', 'workbook.xml.rels');
ctF  = fullfile(tmp, '[Content_Types].xml');
appF = fullfile(tmp, 'docProps', 'app.xml');
wb  = readText(wbF);
rel = readText(relF);
ct  = readText(ctF);

sheetsBlock = regexp(wb, '<sheets>.*</sheets>', 'match', 'once');
tags = regexp(sheetsBlock, '<sheet\s[^>]*/>', 'match');
n = numel(tags);
if n == 0
    error('tidyParamWorkbook:noSheets', 'No sheets found in %s.', file);
end
names = cell(1, n);
relTags = cell(1, n);
targets = cell(1, n);
for i = 1:n
    names{i} = xmlUnescape(attr(tags{i}, 'name'));
    rid = attr(tags{i}, 'r:id');
    relTags{i} = regexp(rel, ['<Relationship\s[^>]*Id="', rid, '"[^>]*/>'], 'match', 'once');
    t = attr(relTags{i}, 'Target');
    if startsWith(t, '/')
        t = t(2:end);                 % absolute part name, e.g. /xl/worksheets/sheet1.xml
    else
        t = ['xl/', t]; %#ok<AGROW>   % relative to xl/ (a new string per sheet, not growth)
    end
    targets{i} = t;
end

drop = ismember(names, removeNames);
for i = 1:n
    if ~drop(i) && ~isempty(regexp(names{i}, '^Sheet\d+$', 'once'))
        x = readText(fullfile(tmp, targets{i}));
        drop(i) = isempty(regexp(x, '<c[\s>/]', 'once'));    % no cells
    end
end
keep = find(~drop);
[~, pos] = ismember(frontNames, names(keep));
front = keep(pos(pos > 0));
order = [front, setdiff(keep, front, 'stable')];
if isempty(order)
    error('tidyParamWorkbook:allRemoved', 'This would remove every sheet of %s.', file);
end
if ~any(drop) && isequal(order, 1:n)
    return;                           % nothing to change
end
if any(drop) && contains(wb, 'localSheetId')
    error('tidyParamWorkbook:localNames', ...
        '%s has sheet-local names; sheets were not removed.', file);
end

% removed sheets: relationship, content type, part
for i = find(drop)
    rel = strrep(rel, relTags{i}, '');
    ct = regexprep(ct, ['<Override\s[^>]*PartName="/', regexptranslate('escape', targets{i}), '"[^>]*/>'], '');
    delete(fullfile(tmp, targets{i}));
    [d, f, e] = fileparts(fullfile(tmp, targets{i}));
    sheetRels = fullfile(d, '_rels', [f, e, '.rels']);
    if exist(sheetRels, 'file') == 2
        delete(sheetRels);
    end
end
% calcChain refers to sheets by position: drop it, Excel rebuilds it
if exist(fullfile(tmp, 'xl', 'calcChain.xml'), 'file') == 2
    delete(fullfile(tmp, 'xl', 'calcChain.xml'));
    rel = regexprep(rel, '<Relationship\s[^>]*Target="[^"]*calcChain.xml"[^>]*/>', '');
    ct = regexprep(ct, '<Override\s[^>]*PartName="/xl/calcChain.xml"[^>]*/>', '');
end

% new sheet order; the first sheet is the one shown when the file is opened
wb = strrep(wb, sheetsBlock, ['<sheets>', strjoin(tags(order), ''), '</sheets>']);
wb = regexprep(wb, '\s(activeTab|firstSheet)="\d+"', '');
for k = 1:numel(order)
    sf = fullfile(tmp, targets{order(k)});
    x = readText(sf);
    x2 = regexprep(x, '\stabSelected="(1|true)"', '');
    if k == 1
        x2 = regexprep(x2, '<sheetView(?=[\s/>])', '<sheetView tabSelected="1"', 'once');
    end
    if ~strcmp(x, x2)
        writeText(sf, x2);
    end
end

% docProps/app.xml lists the sheet names (only if it lists exactly the sheets)
if exist(appF, 'file') == 2
    ap = readText(appF);
    lp = regexp(regexp(ap, '<TitlesOfParts>.*</TitlesOfParts>', 'match', 'once'), '<vt:lpstr>(.*?)</vt:lpstr>', 'tokens');
    if numel(lp) == n
        newNames = names(order);
        parts = cellfun(@(s) ['<vt:lpstr>', xmlEscape(s), '</vt:lpstr>'], newNames, 'UniformOutput', false);
        ap = regexprep(ap, '<TitlesOfParts>.*</TitlesOfParts>', ...
            sprintf('<TitlesOfParts><vt:vector size="%d" baseType="lpstr">%s</vt:vector></TitlesOfParts>', ...
            numel(newNames), strjoin(parts, '')));
        ap = regexprep(ap, '(<vt:lpstr>Worksheets</vt:lpstr></vt:variant><vt:variant><vt:i4>)\d+', ...
            sprintf('$1%d', numel(newNames)));
        writeText(appF, ap);
    end
end

writeText(wbF, wb);
writeText(relF, rel);
writeText(ctF, ct);

entries = dir(tmp);
entries = {entries(~ismember({entries.name}, {'.', '..'})).name};
zipF = [tempname, '.zip'];
zip(zipF, entries, tmp);
copyfile(zipF, file, 'f');
delete(zipF);
names = names(order);
end

function v = attr(tag, name)
v = regexp(tag, ['\s', regexptranslate('escape', name), '="([^"]*)"'], 'tokens', 'once');
if isempty(v)
    v = '';
else
    v = v{1};
end
end

function s = xmlUnescape(s)
s = strrep(strrep(strrep(strrep(strrep(s, '&lt;', '<'), '&gt;', '>'), '&quot;', '"'), '&apos;', ''''), '&amp;', '&');
end

function s = xmlEscape(s)
s = strrep(strrep(strrep(s, '&', '&amp;'), '<', '&lt;'), '>', '&gt;');
end

function s = readText(f)
fid = fopen(f, 'r', 'n', 'UTF-8');
if fid < 0
    error('tidyParamWorkbook:read', 'Cannot read %s.', f);
end
s = fread(fid, [1, inf], '*char');
fclose(fid);
end

function writeText(f, s)
fid = fopen(f, 'w', 'n', 'UTF-8');
if fid < 0
    error('tidyParamWorkbook:write', 'Cannot write %s.', f);
end
fwrite(fid, s, 'char');
fclose(fid);
end
