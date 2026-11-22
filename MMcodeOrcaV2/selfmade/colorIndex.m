function k = colorIndex(value)
% COLORINDEX  Index of a wavelength in the color tables (2026-11-21).
%   k = colorIndex(app.Lightwavelight.Value)
%   '488nm' -> 1, '561nm' -> 2, '640nm' -> 3, '730nm' -> 4; 'None' or anything else -> 0.
%   value can be a char vector or a string. The index is the row/column used everywhere
%   for the colors: app.allLasers(k), UITable_offset.Data.*(k), tileFocus(app, t, k, ...).
%   Used by LightSheetControl.mlapp (wavelength, shutter, Enable Camera, save offset).

names = {'488nm', '561nm', '640nm', '730nm'};
k = find(strcmp(char(value), names), 1);
if isempty(k)
    k = 0;
end
end
