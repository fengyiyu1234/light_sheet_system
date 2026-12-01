function [serialHandle] = InitTheMotor(portNumber)
    
    % Establish communication for excitation lens
    % (2026-12) serial() errors from R2026b on: LegacySerial (MMcodeOrcaV2/selfmade/)
    % uses serialport() and keeps the old fprintf/fscanf calls.
    serialHandle = LegacySerial(portNumber, 921600, 'CR/LF');

    %Start the controller 
    fprintf(serialHandle,'1OR');  
    %Reduce the speed
    fprintf(serialHandle,'1VA0.2');
    
    
    
end
