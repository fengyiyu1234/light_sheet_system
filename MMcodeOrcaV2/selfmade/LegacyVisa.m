classdef LegacyVisa < handle
% LEGACYVISA  visadev() connection that keeps the old visa() calls.
%   afg = LegacyVisa('USB0::0x0699::0x0356::C010263::INSTR', 1024) opens the
%   instrument. The rest of the code keeps using the old calls on afg:
%       fprintf(afg, cmd)       send cmd + LF                   (writeline)
%       fwrite(afg, data)       send text or uint8 bytes as is,
%                               no LF (waveform upload, Tektronix commands)
%       reply = query(afg, cmd) send cmd, read one line          (writeread)
%       txt = fscanf(afg)       read one line                    (readline)
%       afg.OutputBufferSize    the size given at creation (only shown in the log)
%       fclose(afg) / delete(afg)
%
%   Why (2026-12): visa() is removed in recent MATLAB (checkcode in R2026b:
%   "'visa' has been removed"). visadev() (Instrument Control Toolbox, R2021a)
%   is the replacement; it has no buffer size limit. The two AFGs are used
%   with the old names in the AfgCode functions and in the app (incl. the
%   640 nm Analog mode), which now run unchanged.
%
%   For tests, afg = LegacyVisa(dev) wraps any object that has the visadev
%   methods (writeline, write, writeread, readline, flush).

    properties (SetAccess = private)
        Device                  % the visadev object
        Resource = ''           % VISA resource name
        InputBufferSize = NaN   % kept for old code that prints it
        OutputBufferSize = NaN
    end

    methods
        function obj = LegacyVisa(resource, bufferSize)
            if nargin >= 2
                obj.InputBufferSize = bufferSize;
                obj.OutputBufferSize = bufferSize;
            end
            if ~(ischar(resource) || isstring(resource))
                obj.Device = resource;   % test stand-in
                obj.Resource = 'test';
                return;
            end
            obj.Resource = char(resource);
            if ~exist('visadev', 'file')
                error('LegacyVisa:noToolbox', ['visadev not found: install the Instrument Control ' ...
                    'Toolbox for this MATLAB (needed for the AFGs).']);
            end
            try
                obj.Device = visadev(obj.Resource);
            catch err
                error('LegacyVisa:open', ['Cannot open %s (%s).\nCheck that the instrument is on ' ...
                    'and connected (NI MAX), and that init_hardware did not open it already in this ' ...
                    'MATLAB (close the app and run it again, or restart MATLAB).'], obj.Resource, err.message);
            end
        end

        function fprintf(obj, fmt, varargin)
            % fprintf(afg, cmd): cmd is sent as it is, then LF.
            if isempty(varargin)
                writeline(obj.Device, char(fmt));
                return;
            end
            txt = sprintf(fmt, varargin{:});
            if ~isempty(txt) && txt(end) == newline
                writeline(obj.Device, txt(1:end-1));
            else
                write(obj.Device, uint8(txt), 'uint8');
            end
        end

        function fwrite(obj, data, precision)
            % Old visa fwrite: bytes as they are, no terminator (END is sent
            % with the last byte). Only uchar/uint8 data is used in this code.
            if nargin >= 3 && ~any(strcmpi(precision, {'uchar', 'uint8', 'char'}))
                error('LegacyVisa:fwrite', 'fwrite precision ''%s'' is not supported.', precision);
            end
            if ischar(data) || isstring(data)
                data = uint8(char(data));
            elseif ~isa(data, 'uint8')
                data = uint8(data);
            end
            write(obj.Device, data, 'uint8');
        end

        function reply = query(obj, cmd)
            reply = char(writeread(obj.Device, char(cmd)));
        end

        function txt = fscanf(obj, varargin)
            if ~isempty(varargin)
                error('LegacyVisa:fscanf', 'fscanf(afg) only: format arguments are not supported.');
            end
            line = readline(obj.Device);
            if isempty(line)
                txt = '';
            else
                txt = char(line);
            end
        end

        function flushinput(obj)
            flush(obj.Device, 'input');
        end

        function fopen(~)
            % Already open (visadev connects on creation).
        end

        function fclose(obj)
            if ~isempty(obj.Device) && isvalid(obj.Device)
                delete(obj.Device);
            end
            obj.Device = [];
        end

        function delete(obj)
            fclose(obj);
        end
    end
end
