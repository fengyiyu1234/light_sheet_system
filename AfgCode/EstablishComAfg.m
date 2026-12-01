%This function establish com with the AFG3022B using Visa
%The output is the afg device object for visa com
%Default buffer size 5120, should be X*1024

function [afg] = EstablishComAfg(sizeOfBuffer)
    if (nargin == 0)
        sizeOfBuffer = 1024;
    end
    
    % (2026-12) visa() is removed in recent MATLAB: LegacyVisa (MMcodeOrcaV2/selfmade/)
    % uses visadev() and keeps the old fprintf/fwrite/query calls.
    afg = LegacyVisa('USB0::0x0699::0x0356::C010263::INSTR', sizeOfBuffer);


end

