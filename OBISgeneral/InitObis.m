function [ serialHandle ] = InitObis( portNumber )
    
    % Establish communication for excitation lens
    % (2026-12) serial() errors from R2026b on: LegacySerial (selfmade/) uses
    % serialport() and keeps the old fprintf/fscanf calls.
    serialHandle = LegacySerial(portNumber, 115200, 'CR/LF');
    %Start the controller 
    fprintf(serialHandle,'SOUR:AM:STAT ON');  
    temp = fscanf(serialHandle);
%     fprintf(serialHandle, 'SOUR:AM:STAT?');
%     %Need to read twice to get the position
%     position = fscanf(serialHandle);
%     fprintf(serialHandle, '*IDN?');
%     position = fscanf(serialHandle);        
end

