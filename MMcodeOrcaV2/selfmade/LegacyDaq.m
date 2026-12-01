classdef LegacyDaq < handle
% LEGACYDAQ  daq() analog output that keeps the old Session call outputSingleScan.
%   s1 = LegacyDaq('mcc', 'Board0', {'Ao1','Ao2','Ao3','Ao0'}) adds the voltage
%   output channels in this order. Then, as with the old session,
%       outputSingleScan(s1, [v1 v2 v3 v4])   one value per channel, at once (write)
%   s1.Channels are the channel objects (stored in controlParameters).
%
%   Why (2026-12): daq.createSession (Session interface) warns from R2026a on
%   ("will be removed in a future release"). daq() is the replacement; the app
%   calls outputSingleScan in about 25 places (incl. the 640 nm Analog mode),
%   which now run unchanged. init_hardware.m can still use the old session
%   (useDaqInterface = false) if this does not work on the microscope.
%
%   For tests, s1 = LegacyDaq(dev) wraps any object with a write method.

    properties (SetAccess = private)
        Device      % the daq object
        Channels    % the output channels, in the order given
    end

    methods
        function obj = LegacyDaq(vendor, board, channelIds)
            if ~(ischar(vendor) || isstring(vendor))
                obj.Device = vendor;   % test stand-in
                return;
            end
            obj.Device = daq(vendor);
            for k = 1:numel(channelIds)
                ch = addoutput(obj.Device, board, channelIds{k}, 'Voltage');
                if k == 1
                    obj.Channels = ch;
                else
                    obj.Channels(k) = ch;
                end
            end
        end

        function outputSingleScan(obj, data)
            % One row, one value per channel; written at once (no clocked output).
            write(obj.Device, double(data(:).'));
        end

        function delete(obj)
            if ~isempty(obj.Device) && isvalid(obj.Device)
                delete(obj.Device);
            end
            obj.Device = [];
        end
    end
end
