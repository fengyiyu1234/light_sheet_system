classdef LegacyVisa < handle
% LEGACYVISA  visa() connection with the class name of the main branch (R2019a branch).
%   afg = LegacyVisa('USB0::0x0699::0x0356::C010263::INSTR', 1024) opens the
%   instrument exactly as the code did before 2026-12 (EstablishComAfg / 2):
%       v = visa('ni', resource, 'InputBufferSize', n, 'OutputBufferSize', n); fopen(v);
%   Every call is passed to that visa object unchanged:
%       fprintf(afg, cmd), fwrite(afg, data), reply = query(afg, cmd),
%       txt = fscanf(afg), afg.OutputBufferSize, fclose(afg) / delete(afg)
%   so the bytes sent to the AFGs (incl. the 640 nm Analog waveform upload) are
%   the same as with the old code.
%
%   Branch matlab-r2019a (2026-12-04): MATLAB R2019a has no visadev(); the main
%   branch (R2026b) has a visadev() version of this class with the same methods.
%
%   For tests, afg = LegacyVisa(dev) wraps any object with these methods.

    properties (SetAccess = private)
        Device                  % the visa object
        Resource = ''           % VISA resource name
    end
    properties (Dependent)
        InputBufferSize
        OutputBufferSize
    end

    methods
        function obj = LegacyVisa(resource, bufferSize)
            if ~(ischar(resource) || isstring(resource))
                obj.Device = resource;   % test stand-in
                obj.Resource = 'test';
                return;
            end
            if nargin < 2 || isempty(bufferSize)
                bufferSize = 1024;
            end
            obj.Resource = char(resource);
            v = visa('ni', obj.Resource, 'InputBufferSize', bufferSize, 'OutputBufferSize', bufferSize);
            try
                fopen(v);
            catch err
                delete(v);
                error('LegacyVisa:open', ['Cannot open %s (%s).\nCheck that the instrument is on ' ...
                    'and connected (NI MAX), and that init_hardware did not open it already in this ' ...
                    'MATLAB (close the app and run it again, or restart MATLAB).'], obj.Resource, err.message);
            end
            obj.Device = v;
        end

        function n = get.InputBufferSize(obj)
            n = obj.Device.InputBufferSize;
        end

        function n = get.OutputBufferSize(obj)
            n = obj.Device.OutputBufferSize;
        end

        function fprintf(obj, varargin)
            fprintf(obj.Device, varargin{:});
        end

        function fwrite(obj, varargin)
            fwrite(obj.Device, varargin{:});
        end

        function varargout = query(obj, varargin)
            [varargout{1:max(nargout, 1)}] = query(obj.Device, varargin{:});
        end

        function varargout = fscanf(obj, varargin)
            [varargout{1:max(nargout, 1)}] = fscanf(obj.Device, varargin{:});
        end

        function flushinput(obj)
            flushinput(obj.Device);
        end

        function fopen(~)
            % Already open (opened on creation).
        end

        function fclose(obj)
            if isa(obj.Device, 'instrument') && isvalid(obj.Device)
                if strcmp(get(obj.Device, 'Status'), 'open')
                    fclose(obj.Device);
                end
                delete(obj.Device);
            end
            obj.Device = [];
        end

        function delete(obj)
            fclose(obj);
        end
    end
end
