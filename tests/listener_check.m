% Regression check for Octave patches 0023-0024: change a contour property
% (which runs __contour__'s listeners), delete the contour, create figures.
% Before the patches the listeners ran late, on deleted objects, and the
% browser kernel's heap was corrupted (Firefox: "RuntimeError: index out of
% bounds"; Chromium: tab crash). Prints "listener check ok" or an error.
for i = 1:10
  f = figure('visible', 'off'); ax = axes('parent', f);
  [c, h] = contour(ax, peaks(20), -6:2:6);
  set(h, 'linewidth', 2, 'linestyle', '--');
  close all;
  g = figure('visible', 'off'); plot(1:3); close(g);
end
disp('listener check ok');
