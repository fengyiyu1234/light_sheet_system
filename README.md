# Light-sheet microscope control (Greenbaum Lab, NCSU)

MATLAB control software for the lab's light-sheet microscope: Hamamatsu ORCA camera
through Micro-Manager 2.0 (1.4 on the old PC), ASI Tiger stage, Newport lens motors, 4 Coherent OBIS
lasers, a filter wheel, an MCC DAQ (shutter + galvos) and two function generators.

The current production GUI is
`MMcodeOrcaV2/LightSheetControl.mlapp` (renamed in Nov 2026 from
`app_for_lightsheet_V2_main_autofocus_autopower_V5.mlapp`; the code is the same).
For a walkthrough of what the app does internally, see [docs/V5_app_guide.md](docs/V5_app_guide.md).
For a record of the changes made and the open TODOs, see [docs/PROGRESS_LOG.md](docs/PROGRESS_LOG.md).

> **Branch `matlab-r2019a` (2026-12-04):** this copy runs in **MATLAB R2019a**
> (`C:\Program Files\MATLAB\R2019a`; on the new PC in `D:\LightSheet\light_sheet_fengyi_r2019a`).
> Same app, layout and hardware commands as main; serial / VISA / DAQ through `serial()` /
> `visa()` / DAQ Session as before 2026-12. The R2026b version is the `main` branch
> (`D:\LightSheet\light_sheet_fengyi`). Where the text below says R2026b, use R2019a here.
> Details: docs/PROGRESS_LOG.md, entry 2026-12-04.

## How to start the microscope

1. In MATLAB R2026b (since 2026-12; R2019 is no longer supported), `cd` into `MMcodeOrcaV2`.
   The app finds `states_record.xlsx` next to itself, but `scanpattern.mat` and
   `allpoints.mat` are saved to the current folder.
2. Run `init_hardware.m` (formerly `LightSheet_10x_02032026_RunAll2.m`). It opens every hardware connection and
   puts two variables in the base workspace:
   - `controlParameters`: a struct of hardware handles (see below)
   - `allLasers`: a 1x4 struct array, 488 / 561 / 640 / 730 nm, with `.serialPort` and `.maxPower`
3. Open and run `LightSheetControl.mlapp`.
   Its `startupFcn` gets both variables with `evalin('base', ...)`, so step 2 has to come first.

> Both the init script and the app's `startupFcn` find the code folders relative to
> their own location (`MMcodeOrcaV2\`), so the repo can be cloned into any folder.
> `init_hardware.m` removes the old copy (`D:\lightSheetsourcecode_twopath_multipower` on the old
> PC, `D:\LightSheet\lightsheetsourcecode_twopath*` on the new PC; still used by others) from the
> path for the current session only; the saved path is not changed.
>
> **MATLAB version (since 2026-12-01):** use **R2026b** (new PC: `D:\MATLAB`, with Data
> Acquisition + MCC support package, Instrument Control, Image Processing). R2019a
> (`C:\Program Files\MATLAB\R2019a`) is no longer supported: the serial / VISA / DAQ code now uses
> `serialport` / `visadev` / `daq` (R2019b+). Neither install has the Wavelet Toolbox, which the
> Entropy autofocus (`wentropy`) needs.
> Restart MATLAB before switching between the old and the new version.

## Repository layout (only files that are actually used)

```
MMcodeOrcaV2/
  LightSheetControl.mlapp             main GUI (App Designer)
  init_hardware.m                     hardware init script (run first)
  states_record.xlsx                  start-up calibration tables read by the app (see guide)
  magnify.m                           3rd-party magnifier used by the Live View window
  selfmade/
    getXYZposition.m                  read X/Y/Z from the ASI stage
    SetRelativePos.m                  relative X/Y/Z move + wait
    getpos.m                          parse Newport "1TP?" reply
    readLensPos.m                     read a lens motor position reliably (flush + wait until stopped)
    createScanpattern.m               build the M x N tile grid
    tileFocusOf.m                     per-tile detection lens focus of one tile (NaN = default)
    tileTableData.m                   rows of the tile table in panel 3 (start/end + focus per color)
    focusSheetRows.m                  sheet 10_Focus of imaging_params_*.xlsx
    paramSummary.m                    sheet Summary of imaging_params_*.xlsx (all parameters in one sheet)
    tidyParamWorkbook.m               remove / reorder sheets of an xlsx without Excel
    tileFocusOps.m                    depth-segment focus operations of one tile (Focus editor)
    focusAtDepth.m                    focus used at one depth (segment > tile > default)
    focusSegments.m                   focus of one tile/color over start..end, as segments
    focusEditor.m                     Focus editor window (one bar per color, set focus by depth)
    shortcutKeys.m                    shortcut keys for tile start/end (J/K depth, 1-6 step, S/E, N); edit to change keys
    colorIndex.m                      '488nm'..'730nm' -> 1..4 (0 = None): index into lasers / offset table
    LegacySerial.m                    serialport() with the old serial calls (fprintf/fscanf/BytesAvailable)
    LegacyVisa.m                      visadev() with the old visa calls (fprintf/fwrite/query)
    LegacyDaq.m                       daq("mcc") with the old outputSingleScan
    releaseHardware.m                 close the devices of an earlier init_hardware run (or of the old code's M26b script)
    shannonEntropy.m                  legacy wentropy(x,'shannon') for the Entropy autofocus (no Wavelet Toolbox needed)
    initializeMicroManager.m          load the Micro-Manager 2.0 core + config -> mmc
    reportHardwarePorts.m             check which COM port each laser / motor / filter wheel is on (warns only)
    existingImagingData.m             output of an earlier run in the save folder ("Folder not empty" question)
    waitForReconnect.m                imaging error: lasers off, test the devices every minute for 10 min
    imagingSafeState.m                shutter closed, lasers off, 640 nm Analog off, camera stopped (used by the above)
    probeHardware.m                   do stage, camera, lasers, lens motors and DAQ answer? (used by the above)
    imagingProgress.m                 one line per color / tile done in <folder>\imaging_progress.csv
    readImagingProgress.m             tiles / colors done in a folder (imaging_progress.csv, else the log)
    resumeImaging.m                   Resume imaging button: image the tiles of an interrupted run not done yet
AfgCode/          Tektronix AFG3022 (afg) + Siglent SDG1022X (afg2): connect, DC, ramp
OBISgeneral/      OBIS laser: init, on/off, set/check power, disconnect
FilterWheel/      detection filter wheel: init, get/set position
UsefullFunctions/CalibrationFunctions/
  InitiateHardware.m                  load Micro-Manager 1.4 config -> mmc (old PC; no longer called)
  InitTheMotor.m                      open a Newport lens-motor serial port
  ShowAllRunningDevices.m             print loaded MM devices
config/
  configuration_03132026.cfg          backup copy of the Micro-Manager hardware config
  javaclasspath.txt                   copy of the microscope PC's MATLAB prefdir file (mmcorej)
```

MATLAB's `requiredFilesAndProducts` confirmed that the files above are all the init
script and the app need.
Required toolboxes: Image Processing, Wavelet (`wentropy` autofocus), Data Acquisition
(+ MCC support package), and Instrument Control (`visadev`; `serialport` is in base MATLAB).
`initializeMicroManager` adds the Micro-Manager 2.0 Java API (`MMCoreJ.jar`, built for Java 8)
to the Java path itself. MATLAB R2025a+ does not load Java at start-up and R2026b ships no JRE:
`jenv` must point to a Java 8 JRE (on the new PC it already does: OpenJDK 1.8.0_442).

## Hardware map (from the init script)

| Handle (`controlParameters.`) | Device | Connection |
|---|---|---|
| `MMC` | Micro-Manager core: camera `HamamatsuHam_DCAM`, stage `XYStage:XY:31`, `ZStage:Z:32`, `ZStage:T:32` (ASI Tiger on COM7) | `C:\Program Files\Micro-Manager-2.0\configuration_11172026.cfg` |
| `sExtLens1` | Excitation-lens motor (Newport, FTDI FT2S54LQ) | COM9 |
| `sDetLens` | Detection-lens motor (Newport, FTDI FT2NGGPM) | COM8 |
| `sFWDet` | Detection filter wheel (FTDI A907VLKT) | COM10 |
| `afg` | Tektronix AFG3022: ch1 = light-sheet galvo ramp, ch2 = DC offset | VISA USB |
| `afg2` | Siglent SDG1022X Plus: 640 nm analog-power / camera-trigger waveforms | VISA USB |
| `s1` | MCC DAQ (`LegacyDaq`, or the old session if `useDaqInterface = false`): Ao1 shutter, Ao2 galvo X, Ao3 galvo Y, Ao0 galvo Z | `outputSingleScan(s1,[shutter gx gy gz])` |
| `allLasers(1..4).serialPort` | OBIS 488 / 561 / 640 / 730 nm | COM4 / COM5 / COM6 / COM11 |

Ports are for the new PC (2026-11-23). Old PC: excitation lens COM7, detection lens COM15,
filter wheel COM11, 730 nm COM17, ASI COM13. If Windows renumbers a port, the table that
`reportHardwarePorts` prints at the start of `init_hardware.m` shows where each device was found.

Filter wheel positions: 1 empty, 2 = 525/39, 3 = 593/40, 4 = 676/37, 5 = 785/62,
6 = Semrock multi-notch NF03-405/488/561/635E.

The init script loads the Micro-Manager config from `C:\Program Files\Micro-Manager-2.0\`;
`config/` holds backup copies (`configuration_03132026.cfg` = old PC, Micro-Manager 1.4;
`configuration_11172026.cfg` = new PC). If you change the hardware setup, update both.

`config/javaclasspath.txt` is a copy of the old PC's MATLAB `prefdir` file (Micro-Manager 1.4).
On the new PC it is not needed: `initializeMicroManager` adds `MMCoreJ.jar` with `javaaddpath`
and sets the device adapter folder.

## `_archive/` (not tracked by git)

The November 2026 cleanup moved 261 unused files into `_archive/`, keeping their
original relative paths. `_archive/MANIFEST_moved_files.txt` lists every file. Main contents:

- ~30 older `.mlapp` versions. Features that the current app does **not** have:
  - V1–V3: auto laser power (`auto_laser_power_*`, HDPR acquisition)
  - M1: CMS4 multispectral-camera buttons
  - `autofocus_RTA_dev`: real-time tile alignment
- Older init/acquisition scripts (2017–2025), laser/camera test scripts, and Silios CMS4V experiments
- Deep-learning models (`*.pt`, about 200 MB), Python predictors, and the deformable-mirror wrapper
- Old calibration and DC-motor/joystick code, plus sample images and `.mat` data
- The full original init script: `MMcodeOrcaV2/LightSheet_10x_02032026_RunAll2_ORIGINAL_full.m`

To restore a file, move it back to the same relative path.
