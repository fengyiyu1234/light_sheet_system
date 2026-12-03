function app = openAppOffline(verbose)
% OPENAPPOFFLINE  Open LightSheetControl without the microscope (look at / try the UI).
%   openAppOffline          open the app with fake hardware (FakeDevice.m)
%   openAppOffline(true)    same, and print every command the app "sends"
%
% Instead of init_hardware.m, this puts a fake controlParameters and allLasers into
% the base workspace; the app is not changed. Stage, lens motors and exposure remember
% their values; camera images are noise. Nothing is sent to any port, so it is safe to
% run on the microscope PC too, but do NOT run it while the real app / init_hardware
% is in use (it overwrites controlParameters and allLasers in the base workspace).

    if nargin < 1, verbose = false; end
    here   = fileparts(mfilename('fullpath'));   % ...\MMcodeOrcaV2\offline
    appDir = fileparts(here);                    % ...\MMcodeOrcaV2
    addpath(here, appDir);

    if evalin('base', 'exist(''controlParameters'', ''var'')')
        cp = evalin('base', 'controlParameters');
        if isstruct(cp) && isfield(cp, 'MMC') && ~isa(cp.MMC, 'FakeDevice')
            error('openAppOffline:realHardware', ...
                ['controlParameters in the base workspace holds real hardware. ' ...
                 'Close the app and run releaseHardware / clear it first.']);
        end
    end

    mk = @(kind, name) setVerbose(FakeDevice(kind, name), verbose);
    controlParameters = struct('MMC', mk('mmc', 'MMC'), 'cameraLabel', 'HamamatsuHam_DCAM', ...
        'stageLabel', 'ZStage:Z:32', 'sFWDet', mk('other', 'FW det'), 'sFWExt', mk('other', 'FW ext'), ...
        'sExtLens1', mk('motor', 'ExtLens1'), 'sExtLens2', mk('motor', 'ExtLens2'), ...
        'sDetLens', mk('motor', 'DetLens'), 'afg', mk('other', 'AFG'), 'afg2', mk('other', 'AFG2'), ...
        'shutter1', mk('other', 'shutter'), 'galvoX1', mk('other', 'galvoX'), ...
        'galvoY1', mk('other', 'galvoY'), 's1', mk('other', 'DAQ'));

    wl = [488 561 640 730];
    for k = 1:4
        L = struct('wavelength', wl(k), 'maxPower', 30, 'available', true, 'filterEmission', k, ...
            'filterAF', 1, 'filterExcitation', 2, 'posExtLens', [0; 0], 'posDetLens', [0; 0], ...
            'symmetry', [97; 97], 'Delay', zeros(2, 6), 'OptimalDelay', [0; 0], ...
            'FrameRates', [50 25 15 10 7 5], 'serialPort', mk('laser', sprintf('%d nm', wl(k))), ...
            'ControlType', 'OBIS', 'minVoltage', -600, 'maxVoltage', 600, ...
            'chromaticAberrationDetLens', 0.01, 'newFreq', 0);
        allLasers(k) = L; %#ok<AGROW>
    end
    assignin('base', 'controlParameters', controlParameters);
    assignin('base', 'allLasers', allLasers);

    app = LightSheetControl;
    app.UIFigure.Name = [app.UIFigure.Name ' [OFFLINE - no hardware]'];
    disp('LightSheetControl opened OFFLINE (fake hardware, nothing is sent to the microscope).');
end

function d = setVerbose(d, v)
    d.Verbose = v;
end
