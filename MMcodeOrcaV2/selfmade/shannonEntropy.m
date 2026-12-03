function ent = shannonEntropy(x)
% SHANNONENTROPY  Shannon entropy of an image, as the old (legacy syntax)
%   wentropy(x, 'shannon') of the Wavelet Toolbox:
%       ent = -sum(s.^2 .* log(s.^2)) over the nonzero values s of x
%   (0*log(0) = 0). Used by the Entropy autofocus in dynamic_focus of
%   LightSheetControl: FM(i) = shannonEntropy(double(I(...)))
%
%   Why (2026-12-03): the new microscope PC has no Wavelet Toolbox, so
%   wentropy is undefined there and an imaging run with the default
%   autofocus "Entropy (Original)" stopped with an error at the first
%   autofocus. (Since R2022b wentropy also has a new syntax with different
%   results.) This file gives the old formula on every PC, no toolbox needed.

    x = double(x(:));
    x = x(x ~= 0).^2;
    ent = -sum(x .* log(eps + x));
end
