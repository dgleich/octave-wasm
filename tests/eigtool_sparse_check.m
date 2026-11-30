% Run EigTool's ten sparse demos (ARPACK through arpackc.oct) with each demo's
% own parameters, and check the eigenvalue estimates EigTool plots against
% Octave's eigs with the same k, which, p and start vector: each line ends in
% "ok" or "FAILED". Works natively and in the browser; set ET_DEMOS to a cell
% array of demo names to run fewer.
%
% The parameters come from EigTool's private set_demo_params.m, which cannot
% be called from outside, so it is copied under another name.
if ~exist('ET_DEMOS', 'var')
  ET_DEMOS = {'Dwave', 'Markov', 'PDE', 'Olmstead', 'RDB', 'SkewLap', ...
              'SparseRand', 'SparseCD', 'SUPG', 'Tolosa'};
end
et = fileparts(which('eigtool'));
tmp = tempname(); mkdir(tmp); addpath(tmp);
src = fileread(fullfile(et, 'private', 'set_demo_params.m'));
src = strrep(src, 'function [N,opts,routine] = set_demo_params(', ...
             'function [N,opts,routine] = et_demo_params_copy(');
fid = fopen(fullfile(tmp, 'et_demo_params_copy.m'), 'w'); fputs(fid, src); fclose(fid);
for c = 1:numel(ET_DEMOS)
  demo = ET_DEMOS{c};
  try
    rand('seed', 1); randn('seed', 1); rand('state', 1); randn('state', 1);
    [N, opts, routine] = et_demo_params_copy('S', 'C', demo);
    A = feval(routine, N);
    opts.print_plot = 1; opts.no_waitbar = 1;
    before = findall(0, 'type', 'line');
    t0 = tic; eigtool(A, opts); t = toc(t0);
    ew = [];
    for h = setdiff(findall(0, 'type', 'line'), before).'
      if ~strcmp(get(h, 'marker'), 'none') && numel(get(h, 'xdata')) > 3
        ew = get(h, 'xdata') + 1i*get(h, 'ydata');
      end
    end
    ew = ew(:);
    eo.p = opts.p; eo.tol = eps;
    if isfield(opts, 'v0'), eo.v0 = opts.v0; end
    if isfield(opts, 'tol'), eo.tol = opts.tol; end
    which_ = opts.which;
    if isreal(A) && issymmetric(A) && strcmpi(which_, 'LR'), which_ = 'LA'; end
    ref = eigs(A, opts.k, which_, eo);
    % EigTool may plot either member of a conjugate pair that k splits.
    d = arrayfun(@(z) min(min(abs(ew - z)), min(abs(ew - conj(z)))), ref);
    err = max(d) / max(abs(ref));
    ok = numel(ew) == opts.k && err < 1e-8;
    status = {'FAILED', 'ok'}{ok + 1};
    printf('%-10s n=%5d k=%2d p=%3d  %5.1f s  max rel diff %.1e  %s\n', ...
           demo, rows(A), opts.k, opts.p, t, err, status);
  catch e
    printf('%-10s FAILED: %s\n', demo, e.message);
  end
  close all
end
