function releaseHardware(varargin)
% RELEASEHARDWARE  Close the devices opened by an earlier run of init_hardware.
%   releaseHardware(controlParameters, allLasers, ...) deletes every
%   LegacySerial / LegacyVisa / LegacyDaq object found in the arguments (also
%   inside structs and struct arrays), which closes its port. Other values
%   (numbers, the Micro-Manager core) are left alone.
%
%   Why (2026-12): serialport/visadev have no instrreset, and a port that is
%   still open (e.g. held by controlParameters of the last run or by the open
%   app) cannot be opened again. init_hardware.m calls this first, so it can
%   be run a second time in the same MATLAB. Objects deleted here stop working
%   in an app that is still open: close the app and start it again.
%   (2026-12-03) Also plain serialport / visadev / daq objects: the old code's
%   LightSheet_10x_11242026_RunAll3_M26b.m (same PC) uses the same variable
%   names and holds the same ports, so init_hardware.m can now be run after it
%   in the same MATLAB.

for k = 1:numel(varargin)
    closeIn(varargin{k});
end
end

function closeIn(v)
if isstruct(v)
    f = fieldnames(v);
    for i = 1:numel(v)
        for j = 1:numel(f)
            closeIn(v(i).(f{j}));
        end
    end
elseif isa(v, 'LegacySerial') || isa(v, 'LegacyVisa') || isa(v, 'LegacyDaq') || isRawDevice(v)
    for i = 1:numel(v)
        if isvalid(v(i))
            delete(v(i));
        end
    end
end
end

function tf = isRawDevice(v)
% serialport (class internal.Serialport), visadev (visalib.*) and daq objects,
% class names as in R2026b.
tf = isa(v, 'internal.Serialport') || isa(v, 'visalib.Resource') || ...
     isa(v, 'daq.interfaces.DataAcquisition');
end
