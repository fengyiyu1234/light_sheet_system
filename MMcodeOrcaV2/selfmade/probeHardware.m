function [ok, msg] = probeHardware(cp, lasers, galvoXY)
% PROBEHARDWARE  Do the devices of the imaging run answer? (2026-12-08)
%   [ok, msg] = probeHardware(controlParameters, allLasers, [galvoX galvoY])
%   Used by waitForReconnect after an imaging error. Asks every device that answers
%   and stops at the first that does not (msg says which). Sends nothing that moves
%   anything or makes light:
%     stages     getXYZposition (Micro-Manager ZStage + XYStage: the error of 2026-12-08)
%     camera     Exposure property
%     lasers     SOUR:AM:STAT OFF on each OBIS (keeps them off); needs an answer
%     lenses     1TP? on the detection and excitation lens motors
%     DAQ        shutter closed again, galvos at galvoXY
%   The filter wheel and the AFGs do not answer and are not asked; if they are the
%   problem, the next imaging attempt fails again and the wait starts again.
ok = false;
msg = '';
try
    getXYZposition(cp.MMC);
catch err
    msg = ['stage: ' firstLine(err.message)];
    return;
end
try
    cam = char(cp.MMC.getCameraDevice());
    cp.MMC.getProperty(cam, 'Exposure');
catch err
    msg = ['camera: ' firstLine(err.message)];
    return;
end
wl = [488 561 640 730];
for k = 1:numel(lasers)
    name = sprintf('%d nm laser', wl(min(k, 4)));
    try
        port = lasers(k).serialPort;
        flushinput(port);
        fprintf(port, 'SOUR:AM:STAT OFF');
        reply = strtrim(char(fscanf(port)));
        if isempty(reply)
            msg = [name ': no answer'];
            return;
        end
    catch err
        msg = [name ': ' firstLine(err.message)];
        return;
    end
end
lens = {'sDetLens', 'detection lens'; 'sExtLens1', 'excitation lens'};
for k = 1:size(lens, 1)
    if ~isfield(cp, lens{k, 1})
        continue;
    end
    try
        s = cp.(lens{k, 1});
        flushinput(s);
        fprintf(s, '1TP?');
        getpos(fscanf(s));   % error if the reply is not a position
    catch err
        msg = [lens{k, 2} ': ' firstLine(err.message)];
        return;
    end
end
try
    outputSingleScan(cp.s1, [0, galvoXY(1), galvoXY(2), 0]);
catch err
    msg = ['DAQ: ' firstLine(err.message)];
    return;
end
ok = true;
end

function s = firstLine(s)
% the message on one line, without the "Java exception occurred:" header and the Java
% stack lines ("at mmcorej...."), at most 200 characters
s = regexprep(char(s), '^\s*Java exception occurred:\s*', '');
s = regexprep(s, '\s+at \S+\(.*$', '');
s = strtrim(regexprep(s, '\s+', ' '));
if numel(s) > 200
    s = [s(1:200) ' ...'];
end
end
