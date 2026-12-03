classdef FakeDevice < handle
% FAKEDEVICE  Stand-in for the hardware objects, so LightSheetControl can be opened
% without the microscope (see openAppOffline.m). Nothing here talks to any port.
%
%   kind = 'mmc'    Micro-Manager core: any method call works (obj.getXPosition(),
%                   obj.setProperty(...), obj.stopSequenceAcquisition, ...).
%                   Positions, exposure and image size are kept; images are noise.
%   kind = 'motor'  Newport lens motor: remembers '1PA<x>' / '1PR<x>', answers '1TP?'.
%   kind = 'laser'  OBIS laser: answers 'OK' (or '0' to a query ending in '?').
%   kind = 'other'  AFG, filter wheel, DAQ, shutter: accepts everything.
%
%   Every command sent is printed if Verbose is true.

    properties
        Kind = 'other'
        Name = ''
        Verbose = false
        BytesAvailable = 0
        Pos = 4.56              % motor position (mm)
        LastCmd = ''
        X = 0; Y = 0; Z = 0     % stage (um)
        Props                   % Micro-Manager properties (containers.Map)
        Width = 512; Height = 512
    end

    methods
        function obj = FakeDevice(kind, name)
            obj.Kind = kind;
            if nargin > 1, obj.Name = name; end
            obj.Props = containers.Map({'Exposure'}, {'100'});
        end

        % ---- serial / VISA style calls (LegacySerial, LegacyVisa) ----
        function fprintf(obj, cmd, varargin)
            if ~isempty(varargin), cmd = sprintf(cmd, varargin{:}); end
            obj.LastCmd = char(cmd);
            obj.log(cmd);
            if strcmp(obj.Kind, 'motor')
                c = obj.LastCmd;
                if startsWith(c, '1PA'), obj.Pos = str2double(c(4:end)); end
                if startsWith(c, '1PR'), obj.Pos = obj.Pos + str2double(c(4:end)); end
            end
        end
        function fwrite(obj, cmd, varargin), obj.fprintf(char(cmd)); end
        function writeline(obj, cmd), obj.fprintf(char(cmd)); end
        function r = fscanf(obj, varargin)
            switch obj.Kind
                case 'motor', r = sprintf('1TP%.6f', obj.Pos);
                case 'laser'
                    if endsWith(strtrim(obj.LastCmd), '?'), r = '0'; else, r = 'OK'; end
                otherwise, r = '0';
            end
        end
        function r = fgetl(obj), r = obj.fscanf(); end
        function r = readline(obj), r = string(obj.fscanf()); end
        function r = query(obj, cmd, varargin), obj.fprintf(char(cmd)); r = '0'; end
        function r = fread(~, varargin), r = []; end
        function flushinput(~), end
        function flushoutput(~), end
        function flush(~, varargin), end
        function fopen(~), end
        function fclose(~), end
        % ---- DAQ (LegacyDaq) ----
        function outputSingleScan(obj, v), obj.log(mat2str(v, 4)); end
        function release(~), end
        function stop(~), end

        % ---- Micro-Manager: obj.anyMethod(args) ----
        function varargout = subsref(obj, s)
            if strcmp(s(1).type, '.') && ~isprop(obj, s(1).subs) && ~ismethod(obj, s(1).subs)
                args = {};
                rest = s(2:end);
                if ~isempty(rest) && strcmp(rest(1).type, '()')
                    args = rest(1).subs; rest = rest(2:end);
                end
                r = obj.mmCall(s(1).subs, args);
                if ~isempty(rest), r = subsref(r, rest); end
                if nargout > 0 || ~isempty(r), varargout{1} = r; end
            else
                [varargout{1:nargout}] = builtin('subsref', obj, s);
            end
        end
        function n = numArgumentsFromSubscript(~, ~, ~), n = 1; end
    end

    methods (Access = private)
        function r = mmCall(obj, name, a)
            r = [];
            switch name
                case 'getXPosition', r = obj.X;
                case 'getYPosition', r = obj.Y;
                case 'getPosition', r = obj.Z;
                case 'setRelativeXYPosition'
                    v = cell2mat(a(end-1:end)); obj.X = obj.X + v(1); obj.Y = obj.Y + v(2);
                case 'setXYPosition'
                    v = cell2mat(a(end-1:end)); obj.X = v(1); obj.Y = v(2);
                case 'setRelativePosition', obj.Z = obj.Z + a{end};
                case 'setPosition', obj.Z = a{end};
                case 'setProperty', obj.Props(char(a{2})) = char(string(a{3}));
                case 'getProperty'
                    k = char(a{2});
                    if isKey(obj.Props, k), r = obj.Props(k); else, r = '0'; end
                case 'getExposure', r = str2double(obj.Props('Exposure'));
                case 'setExposure', obj.Props('Exposure') = num2str(a{end});
                case {'getImageWidth'}, r = obj.Width;
                case {'getImageHeight'}, r = obj.Height;
                case {'getImage', 'getLastImage', 'popNextImage'}
                    r = int16(randi([90 300], obj.Width*obj.Height, 1));
                case 'getRemainingImageCount', r = 0;
                case 'isSequenceRunning', r = false;
                case 'getCameraDevice', r = 'HamamatsuHam_DCAM';
                case {'getBytesPerPixel'}, r = 2;
                otherwise   % stop/start sequence, snapImage, waitForDevice, ...
            end
            obj.log(name);
        end
        function log(obj, txt)
            if obj.Verbose
                fprintf(1, '[offline %s] %s\n', obj.Name, char(txt));
            end
        end
    end
end
