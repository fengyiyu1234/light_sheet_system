# CLAUDE.md

Notes for Claude Code (local CLI and claude.ai/code). Tracked in git, so every machine and
the web version see the same file.

## Project
MATLAB control code for a light-sheet microscope (Micro-Manager + OBIS lasers + AFG + motors).
Maintainer: Fengyi Yu. The user writes in Chinese; reply in Chinese.

- Main app: `MMcodeOrcaV2/LightSheetControl.mlapp` (App Designer, zipped).
- Hardware init script: `MMcodeOrcaV2/init_hardware.m`.
- Helpers: `MMcodeOrcaV2/selfmade/`, `OBISgeneral/`, `AfgCode/`, `FilterWheel/`, `UsefullFunctions/`.
- `_archive/`: unused old code and backups; not in git, exists only on this drive.
- Docs: `README.md`, `docs/V5_app_guide.md` (app structure, known bugs in section 6),
  `docs/PROGRESS_LOG.md` (history of every change, newest first).

## Start of every session
Read `docs/PROGRESS_LOG.md` first (at least the newest entries and the TODO list). It is the
project memory; Claude Code's own memory is per machine and per path and is usually empty here.

## Copies of the code
- Research drive (this folder; was `Y:\Fengyi\lightsheet_system` on the workstation,
  `/Volumes/DeepDesign/Fengyi/lightsheet_system` on the Mac). Edits are made here.
- Old microscope PC: `D:\lightSheetsourcecode_twopath_multipower` (old copy, other people still use it;
  do not change its MATLAB path permanently). It has NOT been updated with the new code.
- New microscope PC (since 2026-11-23): this repo is cloned to `D:\LightSheet\light_sheet_fengyi`;
  the old code is in `D:\LightSheet\lightsheetsourcecode_twopath_multipower` (others use it, do not
  edit it). Micro-Manager 2.0 in `C:\Program Files\Micro-Manager-2.0`. `_archive/` on this PC was
  created on 2026-11-23 and holds only backups made here.
- claude.ai/code works on a GitHub clone: `_archive/` and the ignored files (images, `.mat`)
  are not there, so backups cannot be made in `_archive/` from the web; rely on git history.
- Claude does not run anything that talks to the hardware (also not on the new microscope PC, where
  the lasers/stages are connected): changes are "not tested on the microscope" until the user says so.
  Tests without hardware are fine (checkcode, Micro-Manager `MMConfig_demo.cfg`).

## Rules for editing
1. Before changing a file (local copy only), copy it to `_archive/<same relative path>/<name>_before_<what>.<ext>`.
2. `.mlapp` edits: the code is stored twice, in `matlab/document.xml` and in
   `appdesigner/appModel.mat`. Both must match after an edit (previous entries rebuilt
   `appModel.mat` from `document.xml` and compared callbacks). Run `checkcode` and compare the
   warning count with the previous one.
   Scripted edit (done 2026-11-04, worked): `s = load('appModel.mat')`; code is in
   `s.code.EditableSectionCode` (cell of lines) and `s.code.Callbacks(i).Code` (by `.Name`),
   lines keep full indentation; `save(..., '-struct', 's', '-v7')`. Put the same text into the
   single CDATA block of `document.xml` (LF line endings), re-zip keeping the entry order.
   Verify every block appears verbatim in `document.xml`; read the XML as UTF-8
   (`fopen(...,'r','n','UTF-8')`), since `fileread` mis-decodes `µ` and gives false mismatches.
   Save `appModel.mat` only with R2026b, also for branch `matlab-r2019a` (the `.mlapp` is the
   same on both branches: make the change on main, then copy the file to the branch and run
   checkcode there in R2019a). R2019a `-batch` cannot load the App Designer objects in it
   ("Its class cannot be found") and a re-save drops them (204 KB -> 123 KB, 2026-12-08).
3. UI controls (adding/removing buttons) must be done by the user in App Designer Design View;
   write the needed steps as a TODO instead.
4. After every change, add an entry at the top of `docs/PROGRESS_LOG.md` in the same format:
   request, what changed, backup path, checks, and whether it was tested on the microscope.
5. If a bug is fixed or found, update the table in `docs/V5_app_guide.md` section 6.
6. Do not commit or push unless the user asks.
7. Do not change the **640 nm Analog mode** (Mode 640nm = Analog in `startimagealltilesButtonPushed`:
   the 640 nm channel is imaged at two light intensities, for samples with poor antibody
   penetration). Fengyi says it is very important. If another change must touch that code, ask first.

## THIS IS BRANCH `matlab-r2019a` (MATLAB R2019a version, since 2026-12-04)
Fengyi still needs a version for MATLAB 2019, with the R2026b version kept: this branch is
that version, checked out on the new PC as a separate folder (git worktree)
`D:\LightSheet\light_sheet_fengyi_r2019a`; `D:\LightSheet\light_sheet_fengyi` stays on `main`
(R2026b). Never overwrite main with this branch (Fengyi: "重写的时候要新建分支，不要直接覆盖").
- Test with R2019a: `C:\Program Files\MATLAB\R2019a\bin\matlab.exe -batch ...` (has `-batch`).
- What differs from main: see the 2026-12-04 entry of `docs/PROGRESS_LOG.md` (serial()/visa()/
  Session inside the `Legacy*` classes, `applyLayout.m` without R2019b+ UI features,
  `iconMasks.m`, `reportHardwarePorts.m` with `serial`). The `.mlapp` is the same as on main.
- Not in R2019a (do not use here): `serialport`, `visadev`, `daq()`, `uihtml`, `uistyle`,
  `'fit'` grid sizes, grid `BackgroundColor`, SVG / RGB-array icons, `WordWrap`, uitable `'1x'`,
  uipanel `ButtonDownFcn` / `BorderColor`, uifigure `Theme`, `focus`, `exportapp`,
  `arguments`, `tiledlayout`. Check every new UI call in R2019a (a probe script) before using it.
- Changes made on main later must be brought here by hand (or merge) and checked in R2019a.
- Backups for this branch go to `D:\LightSheet\light_sheet_fengyi\_archive\` (the worktree has none).
- The section below describes main (R2026b); on this branch the serial / VISA / DAQ lines of it
  do not apply.

## MATLAB version (R2026b; R2019 dropped 2026-12-01)
The microscope PC was updated to **MATLAB R2026b** (Fengyi, 2026-12-01: R2019 support is dropped),
the same release as the workstation, so tests there match the microscope.
New microscope PC: R2026b at `D:\MATLAB\bin\matlab.exe` (checked 2026-12-01: Data Acquisition +
MCC support package, Instrument Control, Image Processing; **no Wavelet Toolbox**; `jenv` =
OpenJDK 1.8.0_442 of the Instrument Control support package). R2019a in
`C:\Program Files\MATLAB\R2019a` is still installed but no longer supported.
Workstation: R2026b at `F:\MATLAB\bin\matlab` (`-batch "..."` for checkcode and tests; only base
MATLAB, no Instrument Control / DAQ Toolbox); Mac: `/Applications/MATLAB_R2026b.app/bin/matlab`.
- Newer functions (`serialport`, `arguments`, `tiledlayout`, `focus`, `uistyle`, ...) may be used now.
- Hardware I/O goes through `selfmade/LegacySerial.m` (serialport), `LegacyVisa.m` (visadev) and
  `LegacyDaq.m` (daq "mcc"). They keep the old calls (`fprintf`/`fscanf`/`BytesAvailable`,
  `fwrite`/`query`, `outputSingleScan`), so the app code did not change. `serial()` errors from
  R2026b on and `visa()` is removed: never call them again. `init_hardware.m` has
  `useDaqInterface` (false = old Session interface, which only warns in R2026).
- Java is not loaded at MATLAB start (R2025a+) and R2026b ships no JRE: Micro-Manager needs a JRE
  set with `jenv` (Java 8, since `MMCoreJ.jar` is built for Java 8). On the new PC
  `initializeMicroManager` adds `MMCoreJ.jar` itself (`javaaddpath`), so no `javaclasspath.txt`
  is needed there; the old PC (Micro-Manager 1.4) needs `config/javaclasspath.txt` in `prefdir`.
- checkcode "not recommended" for `datestr`/`now` is harmless; leave it unless the code is touched.