function maxMW = MaxPowerObis(serialHandle, fallbackMW)
% MAXPOWEROBIS  Highest power (mW) the OBIS laser accepts, read from the laser.
%   maxMW = MaxPowerObis(serialHandle, fallbackMW)
%   Sends SOUR:POW:LIM:HIGH? (answer in W, then "OK"). If the laser does not answer
%   with a positive number (error, timeout, "ERR-..."), returns fallbackMW and warns.
%   (2026-12-06) Replaces the fixed 30 mW cap in init_hardware.m.

    maxMW = fallbackMW;
    try
        flushinput(serialHandle);
        fprintf(serialHandle, 'SOUR:POW:LIM:HIGH?');
        reply = strtrim(fscanf(serialHandle));
        v = str2double(reply);
        if isfinite(v) && v > 0
            fscanf(serialHandle);   % the "OK" after the value
            maxMW = v * 1000;
        else
            % an "ERR-..." reply comes without "OK": nothing more to read
            warning('MaxPowerObis:noValue', ...
                'Laser did not give its max power (reply "%s"); using %g mW.', reply, fallbackMW);
        end
    catch err
        warning('MaxPowerObis:failed', ...
            'Reading the laser max power failed (%s); using %g mW.', err.message, fallbackMW);
    end
end
