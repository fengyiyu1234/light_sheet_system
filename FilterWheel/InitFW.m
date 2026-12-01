function [sFilterWheel] = InitFW(comPort)
    % (2026-12) serial() errors from R2026b on: LegacySerial (selfmade/) uses
    % serialport() and keeps the old fprintf/fscanf calls.
    sFilterWheel = LegacySerial(comPort, 115200, 'CR');
    
    %Move the filter to no filter position
    fprintf(sFilterWheel, 'pos=1');
    position = fscanf(sFilterWheel);
end

