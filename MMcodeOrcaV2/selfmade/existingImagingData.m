function found = existingImagingData(folder)
% (2026-12-06) Output of an earlier imaging run in FOLDER (bug 17 in docs/V5_app_guide.md):
% the colour folders 488nm / 561nm / 640nm / 730nm, the 640 nm Analog folders power*_exp*
% and the parameter files imaging_params_*.xlsx. Only the top level of FOLDER is read (fast,
% also on a network drive). Returns a cell array of the names found ({} if none, or if the
% folder does not exist). Used by startimagealltilesButtonPushed before imaging starts.
found = {};
folder = char(folder);
if isempty(folder) || ~isfolder(folder)
    return;
end
d = dir(folder);
d = d(~ismember({d.name}, {'.', '..'}));
for k = 1:numel(d)
    name = d(k).name;
    if d(k).isdir
        isOutput = any(strcmpi(name, {'488nm', '561nm', '640nm', '730nm'})) || ...
            ~isempty(regexpi(name, '^power.*_exp.*$', 'once'));
    else
        isOutput = ~isempty(regexpi(name, '^imaging_params_.*\.xlsx$', 'once'));
    end
    if isOutput
        found{end+1} = name; %#ok<AGROW>
    end
end
end
