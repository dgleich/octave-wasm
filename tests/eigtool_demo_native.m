% Run one of EigTool's bundled demos in native Octave and save its picture.
% Usage: octave-cli --eval "et='<eigtool dir>'; demo='Dwave'; out='Dwave.png'; source('tests/eigtool_demo_native.m')"
% Optional: sz = 'S' or 'L' (matrix size, default 'S'), grid = 'C' or 'F'
% (grid, default 'C'). Uses the demo's own parameters from EigTool's
% private set_demo_params.m (copied under another name, since private
% functions cannot be called from outside), prints the eigenvalue
% estimates EigTool plotted, and writes the printable plot to OUT.
if ~exist('sz', 'var'), sz = 'S'; end
if ~exist('grid', 'var'), grid = 'C'; end
addpath(et);
graphics_toolkit gnuplot; set(0, 'defaultfigurevisible', 'off');
tmp = tempname(); mkdir(tmp); addpath(tmp);
src = fileread(fullfile(et, 'private', 'set_demo_params.m'));
src = strrep(src, 'function [N,opts,routine] = set_demo_params(', 'function [N,opts,routine] = et_demo_params_copy(');
fid = fopen(fullfile(tmp, 'et_demo_params_copy.m'), 'w'); fputs(fid, src); fclose(fid);
rand('seed', 1); randn('seed', 1); rand('state', 1); randn('state', 1);
[N, opts, routine] = et_demo_params_copy(sz, grid, demo);
A = feval(routine, N);
opts.print_plot = 1; opts.no_waitbar = 1;
printf('%s: %s(%d), %dx%d, nnz %d, sparse %d\n', demo, routine, N, rows(A), columns(A), nnz(A), issparse(A));
t0 = tic; eigtool(A, opts); printf('eigtool %.1f s\n', toc(t0));
for h = findall(0, 'type', 'line').'
  if ~strcmp(get(h, 'marker'), 'none') && numel(get(h, 'xdata')) > 3
    z = get(h, 'xdata') + 1i*get(h, 'ydata');
    printf('ew %.8f %+.8f\n', [real(z); imag(z)]);
  end
end
print('-dpng', out);
