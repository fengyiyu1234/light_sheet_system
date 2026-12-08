function [action, hint, newTileStep, map] = shortcutKeys(key)
% Shortcut keys for finding the start/end of each tile (2026-11-20).
% Used by stageKeyPress / runShortcut in LightSheetControl.mlapp. The keys work in the
% control window (click an empty spot first: not a field, drop-down or the tile table),
% in the Live View and in the Painting View.
% To change a key, edit the table below (the app does not need to be edited) and the hint
% lines; restart the app so that the key list in panel 2 and the key letters on the
% buttons (applyLayout, 2026-11-21) show the new keys.
%
% key         : event.Key of the key press (lower-case letter, '1'..'9', ...)
% action      : '' if the key is not a shortcut, else one of
%               'close' / 'away'  depth move by one depth step, the same as the buttons
%                                 "Close to camera" / "Away from camera" (Min Z applies)
%               'step:<item>'     set the Depth step drop-down to <item>; <item> must be one of
%                                 its items: 1um 5um 10um 50um 100um 200um 500um 1mm 2mm 1cm
%               'save_start'      the "save" button next to start (stage depth -> start)
%               'save_end'        the "save" button next to end
%               'next_tile'       "save checkpoints" for this tile, then move to the next tile;
%                                 only if start and end were both saved on this tile
% hint        : lines of the key list shown at the bottom of panel 2 (applyLayout)
% newTileStep : depth step set after 'next_tile' ('' = keep the current step)
% map         : the key table {key, action} (applyLayout writes the keys on the buttons)
%
% Only plain keys (Shift/Ctrl/Alt + key does nothing). The arrow keys stay the stage
% X/Z moves (stageKeyPress).

map = { ...
    % left hand: depth step (number row), save start / end
    '1', 'step:1mm'; ...
    '2', 'step:500um'; ...
    '3', 'step:200um'; ...
    '4', 'step:100um'; ...
    '5', 'step:50um'; ...
    '6', 'step:10um'; ...
    's', 'save_start'; ...
    'e', 'save_end'; ...
    % right hand: depth move, save checkpoints + next tile
    'j', 'close'; ...
    'k', 'away'; ...
    'n', 'next_tile'};

hint = { ...
    'Keys:  J close to camera    K away from camera'; ...
    'Depth step:  1=1mm 2=500 3=200 4=100 5=50 6=10um'; ...
    'S save start   E save end   N save tile + next tile'};

newTileStep = '';   % (2026-12-08) keep the depth step after Save + next (was '1mm')

action = '';
i = find(strcmp(map(:, 1), key), 1);
if ~isempty(i)
    action = map{i, 2};
end
end
