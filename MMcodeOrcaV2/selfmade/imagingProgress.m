function imagingProgress(folder, tile, color, status, layers, note)
% IMAGINGPROGRESS  Add one line to <folder>\imaging_progress.csv (2026-12-08).
%   imagingProgress(folder, tile, color, status, layers, note)
%   Written by startimagealltilesButtonPushed while it images, read by
%   readImagingProgress.m (Resume imaging button, resumeImaging.m).
%
%   Columns: time,tile,color,status,layers,note
%     tile    tile number (0 = the whole run)
%     color   '488' / '561' / '640' / '730', 'all' (the whole tile) or ''
%     status  start   new run; note = name of its imaging_params_*.xlsx
%             resume  Resume imaging; note = the parameter file used
%             done    color (or with 'all': tile) finished, all layers taken + zero-filled
%             skipped skipped tile (blank images written)
%             lost    an error on this tile; note = the error (reconnecting)
%             stopped imaging stopped by an error; cancelled: by Cancel
%             finished the run ended normally
%     layers  layers imaged (per color) or empty
%   A color is written as done only after all its layers were taken, so a resume never
%   skips a color that was interrupted. Never throws: a failed write only prints a
%   message (imaging goes on; a missing 'done' line only means that color is imaged
%   again by a resume).
try
    f = fullfile(char(folder), 'imaging_progress.csv');
    isNew = exist(f, 'file') ~= 2;
    fid = fopen(f, 'a');
    if fid < 0
        error('cannot open %s', f);
    end
    closer = onCleanup(@() fclose(fid));
    if isNew
        fprintf(fid, 'time,tile,color,status,layers,note\n');
    end
    if isempty(layers)
        lay = '';
    else
        lay = sprintf('%d', round(layers));
    end
    note = strtrim(regexprep(char(note), '[\r\n,"]+', ' '));
    if numel(note) > 300
        note = [note(1:300) ' ...'];
    end
    fprintf(fid, '%s,%d,%s,%s,%s,%s\n', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')), ...
        round(tile), char(color), char(status), lay, note);
catch err
    fprintf(2, 'imaging_progress.csv: could not write (%s)\n', err.message);
end
end
