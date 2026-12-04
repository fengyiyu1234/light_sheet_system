classdef LegacySerial < handle
% LEGACYSERIAL  serial() port with the class name the app expects (R2019a branch).
%   s = LegacySerial('COM7', 921600, 'CR/LF') opens the port exactly as the
%   code did before 2026-12 (InitObis / InitFW / InitTheMotor):
%       p = serial(port); set(p,'BaudRate',baud); set(p,'Terminator',term); fopen(p);
%   Every call is passed to that serial object unchanged:
%       fprintf(s, cmd), txt = fscanf(s), s.BytesAvailable, flushinput(s),
%       fclose(s) / delete(s)
%   so the bytes sent and the replies read are the same as with the old code.
%
%   Branch matlab-r2019a (2026-12-04): MATLAB R2019a has no serialport(); the
%   main branch (R2026b) has a serialport() version of this class with the same
%   methods. The app checks for this class name at start-up (LightSheet:wrongInit).
%
%   For tests, s = LegacySerial(dev) wraps any object with these methods.

    properties (SetAccess = private)
        Port        % the serial object
        Name = ''   % port name, for messages
    end
    properties (Dependent)
        BytesAvailable
    end

    methods
        function obj = LegacySerial(port, baudRate, terminator)
            if ~(ischar(port) || isstring(port))
                obj.Port = port;   % test stand-in
                obj.Name = 'test';
                return;
            end
            obj.Name = char(port);
            p = serial(obj.Name);
            set(p, 'BaudRate', baudRate);
            set(p, 'Terminator', terminator);
            try
                fopen(p);
            catch err
                delete(p);
                error('LegacySerial:open', ['Cannot open %s (%s).\nIf init_hardware ran before in ' ...
                    'this MATLAB, close the app and run it again (it closes the old ports first), ' ...
                    'or restart MATLAB.'], obj.Name, err.message);
            end
            obj.Port = p;
        end

        function n = get.BytesAvailable(obj)
            n = obj.Port.BytesAvailable;
        end

        function fprintf(obj, varargin)
            fprintf(obj.Port, varargin{:});
        end

        function varargout = fscanf(obj, varargin)
            [varargout{1:max(nargout, 1)}] = fscanf(obj.Port, varargin{:});
        end

        function flushinput(obj)
            flushinput(obj.Port);
        end

        function flushoutput(obj)
            flushoutput(obj.Port);
        end

        function fopen(~)
            % The port is already open (opened on creation).
        end

        function fclose(obj)
            % close and delete the serial object (as fclose + delete in the old code)
            if isa(obj.Port, 'serial') && isvalid(obj.Port)
                if strcmp(get(obj.Port, 'Status'), 'open')
                    fclose(obj.Port);
                end
                delete(obj.Port);
            end
            obj.Port = [];
        end

        function delete(obj)
            fclose(obj);
        end
    end
end
