function imagingSafeState(cp, lasers, galvoXY, analog640)
% IMAGINGSAFESTATE  No light on the sample after an imaging error (2026-12-08).
%   imagingSafeState(controlParameters, allLasers, [galvoX galvoY], isAnalog640)
%   Used by waitForReconnect while "start image all tiles" waits for a lost connection.
%   Every step has its own try, so a dead device does not stop the next step:
%     1. shutter closed (DAQ, not a serial port: works even if a laser port is dead),
%        galvos at galvoXY (as the error handler of the imaging run)
%     2. all OBIS lasers off (SOUR:AM:STAT OFF)
%     3. 640 nm Analog: AFG2 outputs off, and the 640 nm laser back to internal CW mode
%        but left OFF (the commands of the end of the 640 nm block without STAT ON;
%        imaging this color again sets Analog mode up from the start)
%     4. camera: sequence stopped, buffer cleared, internal trigger
%   Returns nothing; failed steps are printed.
step(@() outputSingleScan(cp.s1, [0, galvoXY(1), galvoXY(2), 0]), 'close the shutter (DAQ)');
wl = [488 561 640 730];
for k = 1:numel(lasers)
    step(@() SwitchOnOffObis(lasers(k).serialPort, 0), sprintf('turn the %d nm laser off', wl(min(k, 4))));
end
if analog640
    step(@() afgOff(cp.afg2), 'turn the AFG2 outputs off');
    if numel(lasers) >= 3
        step(@() cwOff(lasers(3).serialPort), 'set the 640 nm laser back to CW (off)');
    end
end
step(@() cameraStop(cp.MMC), 'stop the camera');
end

function step(fn, what)
try
    fn();
catch err
    fprintf(2, '[retry] could not %s: %s\n', what, firstLine(err.message));
end
end

function afgOff(afg2)
fprintf(afg2, 'C1:OUTP OFF');
fprintf(afg2, 'C2:OUTP OFF');
end

function cwOff(port)
fprintf(port, 'SYST:COMM:PROM OFF');
fprintf(port, 'SOURce:AM:STATe OFF');
fprintf(port, 'SOURce:AM:INTernal CWP');
fprintf(port, 'SYST:COMM:PROM ON');
pause(0.2);
flushinput(port);   % replies of these commands are not read
end

function cameraStop(mmc)
mmc.stopSequenceAcquisition();
mmc.clearCircularBuffer();
cam = char(mmc.getCameraDevice());
mmc.setProperty(cam, 'TRIGGER SOURCE', 'INTERNAL');
mmc.setProperty(cam, 'TRIGGER ACTIVE', 'EDGE');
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
