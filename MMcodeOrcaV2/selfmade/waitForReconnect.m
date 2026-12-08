function [ok, why] = waitForReconnect(cp, lasers, galvoXY, analog640, dlg, where, err, totalS, everyS, firstS)
% WAITFORRECONNECT  After an imaging error: lasers off, wait until the devices answer again.
%   [ok, why] = waitForReconnect(controlParameters, allLasers, [galvoX galvoY], isAnalog640, ...
%                                progressDialog, where, err, totalS, everyS, firstS)
%   (2026-12-08, Fengyi: a connection is usually lost only for a moment; stopping the
%   whole run loses too much.) Used by startimagealltilesButtonPushed:
%     1. imagingSafeState: shutter closed, all lasers off, 640 nm Analog off, camera stopped
%     2. probeHardware after firstS seconds, then every everyS seconds, until totalS seconds
%        after the error (startimagealltiles: 5 s, then every 60 s, for 10 min)
%     3. ok = true as soon as every device answers: the caller images the color again.
%        ok = false, why = 'cancelled' (Cancel in the progress window) or 'timeout'.
%   The lasers stay off the whole time. Every step is printed to the log ([retry] lines).
ok = false;
why = '';
t0 = tic;
fprintf('[retry] %s: error at %s: %s\n', where, char(datetime('now', 'Format', 'HH:mm:ss')), ...
    firstLine(err.message));
imagingSafeState(cp, lasers, galvoXY, analog640);
fprintf('[retry] lasers off, shutter closed. Connection test after %d s, then every %d s, for %d min.\n', ...
    round(firstS), round(everyS), round(totalS / 60));
flushLog();
nextTry = firstS;
n = 0;
while true
    while toc(t0) < nextTry
        if cancelled(dlg)
            why = 'cancelled';
            fprintf('[retry] %s: Cancel pressed while waiting for the connection.\n', where);
            flushLog();
            return;
        end
        show(dlg, sprintf(['%s: imaging error, lasers are off.\nConnection test %d in %d s ', ...
            '(gives up %d min after the error).'], where, n + 1, ceil(nextTry - toc(t0)), round(totalS / 60)));
        pause(0.5);
    end
    n = n + 1;
    show(dlg, sprintf('%s: imaging error, lasers are off.\nConnection test %d ...', where, n));
    [good, msg] = probeHardware(cp, lasers, galvoXY);
    if good
        ok = true;
        fprintf('[retry] %s: connection back after %s (test %d): imaging this color again.\n', ...
            where, mmss(toc(t0)), n);
        flushLog();
        show(dlg, sprintf('%s: connection back, imaging this color again.', where));
        return;
    end
    fprintf('[retry] %s: test %d after %s failed: %s\n', where, n, mmss(toc(t0)), msg);
    flushLog();
    if toc(t0) >= totalS
        why = 'timeout';
        fprintf('[retry] %s: no connection for %s: imaging stops.\n', where, mmss(toc(t0)));
        flushLog();
        return;
    end
    nextTry = min(firstS + n * everyS, totalS);
end
end

function tf = cancelled(dlg)
tf = false;
try
    tf = ~isempty(dlg) && isvalid(dlg) && dlg.CancelRequested;
catch
end
end

function show(dlg, txt)
try
    if ~isempty(dlg) && isvalid(dlg)
        dlg.Message = txt;
    end
catch
end
end

function flushLog()
try
    flushDiary();
catch
end
end

function s = mmss(sec)
s = sprintf('%d min %02d s', floor(sec / 60), floor(mod(sec, 60)));
end

function s = firstLine(s)
% the message on one line, without the "Java exception occurred:" header and the Java
% stack lines ("at mmcorej...."), at most 200 characters
s = regexprep(char(s), '^\s*Java exception occurred:\s*', '');
s = regexprep(s, '\s+at \S+\(.*$', '');
s = strtrim(regexprep(s, '\s+', ' '));
if numel(s) > 200
    s = [s(1:200) ' ...'];
end
end
