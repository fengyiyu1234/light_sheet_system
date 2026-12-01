function mmc = initializeMicroManager(folder, cfgPath)
% Load the Micro-Manager 2.0 core and its hardware configuration.
% folder:  Micro-Manager install folder, e.g. 'C:\Program Files\Micro-Manager-2.0'
% cfgPath: full path of the .cfg file
% Taken from LightSheet_10x_11172026_RunAll3.m (new microscope PC, 2026-11-23).
% Unlike InitiateHardware (Micro-Manager 1.4), it adds MMCoreJ.jar to the Java
% path itself and tells the core where the device adapter DLLs are, so no
% javaclasspath.txt / librarypath.txt is needed.
    if ~exist(folder, 'dir')
        error('Micro-Manager folder not found: %s', folder);
    end
    if ~exist(cfgPath, 'file')
        error('Micro-Manager configuration not found: %s', cfgPath);
    end
    previousFolder = pwd;
    restoreFolder = onCleanup(@() cd(previousFolder));   % back to the old folder at the end
    cd(folder);   % MMCoreJ_wrap.dll and the adapter DLLs are in this folder
    coreJar = fullfile(folder, 'plugins', 'Micro-Manager', 'MMCoreJ.jar');
    if ~any(strcmp(javaclasspath('-all'), coreJar))
        javaaddpath(coreJar);
    end
    mmc = javaObject('mmcorej.CMMCore');
    adapterPaths = javaObject('mmcorej.StrVector');
    adapterPaths.add(folder);
    mmc.setDeviceAdapterSearchPaths(adapterPaths);
    mmc.loadSystemConfiguration(cfgPath);
    ShowAllRunningDevices(mmc);
end
