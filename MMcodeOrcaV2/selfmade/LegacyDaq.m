classdef LegacyDaq < handle
% LEGACYDAQ  DAQ Session analog output with the class name of the main branch (R2019a branch).
%   s1 = LegacyDaq('mcc', 'Board0', {'Ao1','Ao2','Ao3','Ao0'}) makes the old
%   Session (daq.createSession + addAnalogOutputChannel, in this order), as the
%   code did before 2026-12. Then
%       outputSingleScan(s1, [v1 v2 v3 v4])   is passed to the session unchanged.
%   s1.Channels are the channel objects (stored in controlParameters).
%
%   Branch matlab-r2019a (2026-12-04): R2019a has no daq() interface (R2020a+).
%   init_hardware.m on this branch uses the plain Session (useDaqInterface = false),
%   which is the same; this class is only kept so that useDaqInterface = true works too.
%
%   For tests, s1 = LegacyDaq(dev) wraps any object with an outputSingleScan method.

    properties (SetAccess = private)
        Device      % the session object
        Channels    % the output channels, in the order given
    end

    methods
        function obj = LegacyDaq(vendor, board, channelIds)
            if ~(ischar(vendor) || isstring(vendor))
                obj.Device = vendor;   % test stand-in
                return;
            end
            obj.Device = daq.createSession(char(vendor));
            for k = 1:numel(channelIds)
                ch = addAnalogOutputChannel(obj.Device, board, channelIds{k}, 'Voltage');
                if k == 1
                    obj.Channels = ch;
                else
                    obj.Channels(k) = ch;
                end
            end
        end

        function outputSingleScan(obj, data)
            outputSingleScan(obj.Device, data);
        end

        function delete(obj)
            if ~isempty(obj.Device) && isobject(obj.Device) && isvalid(obj.Device)
                release(obj.Device);
                delete(obj.Device);
            end
            obj.Device = [];
        end
    end
end
