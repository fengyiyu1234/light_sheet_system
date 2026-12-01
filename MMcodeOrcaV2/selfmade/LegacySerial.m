classdef LegacySerial < handle
% LEGACYSERIAL  serialport() connection that keeps the old serial() calls.
%   s = LegacySerial('COM7', 921600, 'CR/LF') opens the port. The rest of the
%   code keeps using the old calls on s:
%       fprintf(s, cmd)        send cmd + terminator          (writeline)
%       txt = fscanf(s)        read one line, terminator cut  (readline)
%       s.BytesAvailable       bytes waiting                  (NumBytesAvailable)
%       flushinput(s)          discard waiting input          (flush 'input')
%       fclose(s) / delete(s)  close the port
%
%   Why (2026-12): serial() errors from MATLAB R2026b on ("serial has been
%   removed"). serialport() is the replacement but has other function names,
%   and the app (incl. the 640 nm Analog mode) uses the old names in many
%   places. This class lets all that code run unchanged.
%
%   Differences from serial(): fscanf returns the line without the terminator
%   ('' on timeout, with a warning, like before); the timeout is 10 s as before.
%
%   For tests, s = LegacySerial(dev) wraps any object that has the serialport
%   methods (writeline, readline, flush, NumBytesAvailable).

    properties (SetAccess = private)
        Port        % the serialport object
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
            try
                obj.Port = serialport(obj.Name, baudRate);
            catch err
                error('LegacySerial:open', ['Cannot open %s (%s).\nIf init_hardware ran before in ' ...
                    'this MATLAB, close the app and run it again (it closes the old ports first), ' ...
                    'or restart MATLAB.'], obj.Name, err.message);
            end
            configureTerminator(obj.Port, terminator);
        end

        function n = get.BytesAvailable(obj)
            n = obj.Port.NumBytesAvailable;
        end

        function fprintf(obj, fmt, varargin)
            % fprintf(s, cmd): cmd is sent as it is, then the terminator.
            % fprintf(s, fmt, args...): formatted; a trailing \n is the terminator.
            if isempty(varargin)
                writeline(obj.Port, char(fmt));
                return;
            end
            txt = sprintf(fmt, varargin{:});
            if ~isempty(txt) && txt(end) == newline
                writeline(obj.Port, txt(1:end-1));
            else
                write(obj.Port, uint8(txt), 'uint8');
            end
        end

        function txt = fscanf(obj, varargin)
            % Reads one line. Format arguments of the old fscanf are not supported.
            if ~isempty(varargin)
                error('LegacySerial:fscanf', 'fscanf(s) only: format arguments are not supported.');
            end
            line = readline(obj.Port);
            if isempty(line)
                txt = '';
            else
                txt = char(line);
            end
        end

        function flushinput(obj)
            flush(obj.Port, 'input');
        end

        function flushoutput(obj)
            flush(obj.Port, 'output');
        end

        function flush(obj, which)
            if nargin < 2
                flush(obj.Port);
            else
                flush(obj.Port, which);
            end
        end

        function fopen(~)
            % The port is already open (serialport opens on creation).
        end

        function fclose(obj)
            % Deleting the serialport object closes the port.
            if ~isempty(obj.Port) && isvalid(obj.Port)
                delete(obj.Port);
            end
            obj.Port = [];
        end

        function delete(obj)
            fclose(obj);
        end
    end
end
