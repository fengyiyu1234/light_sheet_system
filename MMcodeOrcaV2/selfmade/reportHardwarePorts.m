function reportHardwarePorts(laserPorts, enabledLasers, devicePorts, cfgPath)
% Advisory check of the serial port assignments (does not stop initialization).
% laserPorts:    {488, 561, 640, 730 nm} COM ports
% enabledLasers: [1 1 1 1] = avilableLasers
% devicePorts:   {ASI Tiger, detection lens, excitation lens, filter wheel}
% cfgPath:       Micro-Manager .cfg (the ASI port is read from it)
% Prints a table Assigned / Detected / Status and a warning for every
% hardware item that does not match. Run it BEFORE the ports are opened.
% Stage adapters are found by USB ID / FTDI serial number in the registry,
% OBIS lasers by their *IDN? reply.
% Taken from LightSheet_10x_11172026_RunAll3.m (new microscope PC, 2026-11-23).
% Uses the old `serial` object (R2019a); `serial` was removed in R2026b.
% (Branch matlab-r2019a, 2026-12-04: this is the 2026-11-23 version; the main
% branch has the serialport version for R2026b.)
    hardware = {'488 nm laser'; '561 nm laser'; '640 nm laser'; '730 nm laser'; ...
        'ASI Tiger interface'; 'Detection lens'; 'Excitation lens'; 'Filter wheel'};
    assigned = [laserPorts(:); devicePorts(:)];
    detected = repmat({'Not found'}, 8, 1);
    status = repmat({'Unverified'}, 8, 1);
    reasons = repmat({''}, 8, 1);
    configReason = '';

    try
        cfgText = fileread(cfgPath);
        asiPort = regexp(cfgText, ...
            '(?m)^Property,TigerCommHub,Port,([^\r\n]+)', 'tokens', 'once');
        if isempty(asiPort)
            error('LightSheet:AsiConfigPort', 'TigerCommHub port is absent from %s.', cfgPath);
        end
        assigned{5} = strtrim(asiPort{1});
    catch configError
        configReason = sprintf('Cannot verify the ASI port in the Micro-Manager configuration: %s', ...
            configError.message);
    end
    scanTimer = tic;
    fprintf('\nChecking serial hardware assignments...\n');

    inventory = table(cell(0, 1), false(0, 1), ...
        'VariableNames', {'Port', 'KnownNonLaser'});
    try
        [deviceDetections, inventory] = verifySerialDevicePorts();
        detected(5:8) = deviceDetections;
    catch checkError
        reasons(5:8) = repmat({checkError.message}, 4, 1);
    end
    try
        [laserDetections, laserReasons] = verifyObisPorts(laserPorts, inventory);
        detected(1:4) = laserDetections;
        reasons(1:4) = laserReasons;
    catch checkError
        reasons(1:4) = repmat({checkError.message}, 4, 1);
    end

    for index = 1:8
        if index <= 4 && ~enabledLasers(index)
            status{index} = 'Disabled';
        elseif strcmpi(assigned{index}, detected{index})
            status{index} = 'Match';
        elseif ~isempty(regexp(detected{index}, '^COM\d+$', 'once'))
            status{index} = 'Mismatch';
            reasons{index} = sprintf('Identity found on %s instead of assigned %s.', ...
                detected{index}, assigned{index});
        elseif isempty(reasons{index})
            reasons{index} = 'Identity was not found or multiple matching adapters/devices were found.';
        end
    end
    if ~isempty(configReason)
        status{5} = 'Unverified';
        reasons{5} = configReason;
    end
    disp(table(hardware, assigned, detected, status, ...
        'VariableNames', {'Hardware', 'Assigned', 'Detected', 'Status'}));
    fprintf('Hardware check: %.1f s. Continuing initialization.\n', toc(scanTimer));
    for index = 1:8
        if ~strcmp(status{index}, 'Match') && ~strcmp(status{index}, 'Disabled')
            warning('LightSheet:HardwarePortCheck', '%s (assigned %s): %s', ...
                hardware{index}, assigned{index}, regexprep(reasons{index}, '[\r\n]+', ' '));
        end
    end
end

function [detected, inventory] = verifySerialDevicePorts()
% Find the ASI / lens / filter-wheel adapters by USB ID or FTDI serial number.
    ports = cellstr(seriallist);
    ports = ports(:);
    hardware = repmat({'Unidentified serial device'}, size(ports));
    devicePaths = repmat({''}, size(ports));
    knownNonLaser = false(size(ports));
    registryRoots = {'HKLM\SYSTEM\CurrentControlSet\Enum\USB', ...
        'HKLM\SYSTEM\CurrentControlSet\Enum\FTDIBUS'};

    for rootIndex = 1:numel(registryRoots)
        [exitStatus, registryText] = system(sprintf( ...
            'reg.exe query "%s" /s /v PortName', registryRoots{rootIndex}));
        if exitStatus ~= 0
            error('LightSheet:RegistryReadFailed', ...
                'Cannot read serial device metadata from %s: %s', ...
                registryRoots{rootIndex}, strtrim(registryText));
        end
        entries = regexp(registryText, ...
            '(?m)^(HKEY_LOCAL_MACHINE[^\r\n]+)\r?\n[ \t]+PortName[ \t]+REG_SZ[ \t]+(COM\d+)', ...
            'tokens');
        for entryIndex = 1:numel(entries)
            portIndex = find(strcmpi(ports, entries{entryIndex}{2}), 1);
            if ~isempty(portIndex)
                devicePaths{portIndex} = entries{entryIndex}{1};
            end
        end
    end

    roles = {'ASI Tiger USB interface', 'Detection lens adapter', ...
        'Excitation lens adapter', 'Filter-wheel adapter'};
    identifiers = {'VID_10C4&PID_EA60', 'FT2NGGPM', 'FT2S54LQ', 'A907VLKT'};
    detected = repmat({'Not found'}, 4, 1);
    for roleIndex = 1:numel(roles)
        found = find(contains(upper(string(devicePaths)), identifiers{roleIndex}));
        knownNonLaser(found) = true;
        hardware(found) = repmat(roles(roleIndex), numel(found), 1);
        if numel(found) == 1
            detected{roleIndex} = ports{found};
        elseif numel(found) > 1
            detected{roleIndex} = strjoin(ports(found), ', ');
        end
    end

    inventory = table(ports, hardware, devicePaths, knownNonLaser, ...
        'VariableNames', {'Port', 'Hardware', 'DevicePath', 'KnownNonLaser'});
end

function [detected, reasons] = verifyObisPorts(expectedPorts, portInventory)
% Ask every port that is not a known stage/filter adapter for *IDN? and match
% the reply with the recorded identity of each laser.
    expectedIdentities = {
        'Coherent, Inc - 488-50C - V2.3.0 - 20170508'
        'Coherent, Inc - OBIS LS 561-50 - V1.203 - 20130220'
        'Coherent, Inc. - OBIS MINI-CONTROLLER - v2.0.2 - 20120416'
        'Coherent, Inc - 730-30C - V2.3.0 - 20170508'
    };
    detectedPorts = cell(0, 1);
    detectedIdentities = cell(0, 1);
    ports = cellstr(seriallist);
    nonLaserPorts = portInventory.Port(portInventory.KnownNonLaser);
    ports = ports(~ismember(upper(string(ports)), upper(string(nonLaserPorts))));
    probeResults = repmat({'No response'}, size(ports));

    for portIndex = 1:numel(ports)
        probe = serial(ports{portIndex}, 'BaudRate', 115200, ...
            'Terminator', 'CR/LF', 'Timeout', 3);
        closeProbe = onCleanup(@() closeObisProbe(probe));
        try
            fopen(probe);
            identity = readObisReply(probe, '*IDN?');
            probeResults{portIndex} = identity;
            if contains(lower(identity), 'coherent')
                detectedPorts{end + 1, 1} = ports{portIndex}; %#ok<AGROW>
                detectedIdentities{end + 1, 1} = identity; %#ok<AGROW>
            end
        catch probeError
            probeResults{portIndex} = probeError.message;
        end
        clear closeProbe
    end

    detected = repmat({'Not found'}, 4, 1);
    reasons = repmat({''}, 4, 1);
    for laserIndex = 1:4
        found = find(strcmp(detectedIdentities, expectedIdentities{laserIndex}));
        if isempty(found)
            assignedIndex = find(strcmpi(ports, expectedPorts{laserIndex}), 1);
            if isempty(assignedIndex)
                reasons{laserIndex} = 'Assigned port is absent or belongs to a known stage/filter adapter.';
            else
                reasons{laserIndex} = sprintf('Expected identity not found. Assigned port reported: %s', ...
                    probeResults{assignedIndex});
            end
        elseif numel(found) > 1
            detected{laserIndex} = strjoin(detectedPorts(found), ', ');
            reasons{laserIndex} = 'Multiple devices returned the recorded identity.';
        else
            detected{laserIndex} = detectedPorts{found};
        end
    end
end

function reply = readObisReply(probe, command)
% Send a command and return the first reply line that contains "coherent".
    flushinput(probe);
    fprintf(probe, command);
    pending = '';
    received = '';
    replyTimer = tic;
    while toc(replyTimer) < probe.Timeout
        availableBytes = probe.BytesAvailable;
        if availableBytes == 0
            pause(0.01);
            continue
        end
        incoming = char(fread(probe, availableBytes, 'uint8').');
        received = [received incoming]; %#ok<AGROW>
        pending = [pending incoming]; %#ok<AGROW>
        lineEnd = regexp(pending, '\r\n|\r|\n', 'once');
        while ~isempty(lineEnd)
            line = strtrim(pending(1:lineEnd - 1));
            pending = pending(lineEnd + 1:end);
            if contains(lower(line), 'coherent')
                reply = line;
                return
            end
            lineEnd = regexp(pending, '\r\n|\r|\n', 'once');
        end
    end
    error('LightSheet:ObisQueryTimeout', ...
        'No valid reply to %s on %s. Received: %s', ...
        command, probe.Port, strtrim(received));
end

function closeObisProbe(probe)
    if strcmp(probe.Status, 'open')
        fclose(probe);
    end
    delete(probe);
end
