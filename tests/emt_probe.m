% Capabilities an EMT numerical-linear-algebra course is likely to touch.
% Each line prints "<name> ok ..." or "<name> FAILED: <message>". Ends with DONE-MARKER.
function emt_probe_line(name, f)
  try
    s = f();
    printf('%-10s ok %s\n', name, s);
  catch err
    printf('%-10s FAILED: %s\n', name, err.message);
  end
end
function s = qz_resid(A, B)
  [AA, BB, Q, Z] = qz(A, B);
  s = sprintf('%.1e', max(norm(Q*A*Z - AA, 1), norm(Q*B*Z - BB, 1)) / norm(A, 1));
end
function s = qrupdate_resid(A)
  % Rank-one QR update; without the qrupdate library Octave warns that it
  % recomputes the factorization.
  u = (1:rows(A))'; v = ones(columns(A), 1);
  [Q, R] = qr(A); [Q1, R1] = qrupdate(Q, R, u, v);
  s = sprintf('%.1e', norm(Q1*R1 - (A + u*v'), 1) / norm(A, 1));
end
n = 200; e = ones(n,1); A = spdiags([-e 4*e -e], -1:1, n, n); b = A*e;
emt_probe_line('fft',      @() sprintf('%.6f', abs(fft([1 2 3 4]))(2)));
emt_probe_line('ifft',     @() sprintf('%.3g', norm(ifft(fft(1:8)) - (1:8))));
emt_probe_line('ode45',    @() sprintf('%.6f', getfield(ode45(@(t,y) -y, [0 1], 1), 'y')(end)));
emt_probe_line('ode23s',   @() sprintf('%.6f', getfield(ode23s(@(t,y) -100*(y-cos(t)), [0 1], 0), 'y')(end)));
emt_probe_line('ode15s',   @() sprintf('%.6f', getfield(ode15s(@(t,y) -100*(y-cos(t)), [0 1], 0), 'y')(end)));
Lap = spdiags([e -2*e e], -1:1, n, n) * (n+1)^2;   % sparse Jacobian -> SUNDIALS KLU path
emt_probe_line('ode15s sp',@() sprintf('%.6f', getfield(ode15s(@(t,y) Lap*y, [0 0.01], sin(pi*(1:n)'/(n+1)), odeset('Jacobian', @(t,y) Lap)), 'y')(n/2, end)));
emt_probe_line('ode15i',   @() sprintf('%.6f', getfield(ode15i(@(t,y,yp) yp + y, [0 1], 1, -1), 'y')(end)));
emt_probe_line('decic',    @() sprintf('%.3f', decic(@(t,y,yp) yp + y, 0, 1, 1, 0, 0)));
emt_probe_line('qr sparse',@() sprintf('nnz(R)=%d', nnz(qr(A))));
emt_probe_line('ilu',      @() sprintf('nnz(L)=%d', nnz(ilu(A))));
emt_probe_line('ichol',    @() sprintf('nnz(L)=%d', nnz(ichol(A))));
emt_probe_line('bicgstab', @() sprintf('flag %d', nthargout(2, @bicgstab, A, b, 1e-10, 100)));
emt_probe_line('condest',  @() sprintf('%.4f', condest(A)));
emt_probe_line('expm',     @() sprintf('%.6f', expm(full(A(1:3,1:3)))(1)));
emt_probe_line('eig',      @() sprintf('%.6f', min(eig(full(A)))));
emt_probe_line('svd',      @() sprintf('%.6f', max(svd(full(A)))));
emt_probe_line('fsolve',   @() sprintf('%.6f', fsolve(@(x) x.^3 - 2, 1)));
emt_probe_line('fzero',    @() sprintf('%.6f', fzero(@(x) cos(x) - x, 0.5)));
emt_probe_line('interp1',  @() sprintf('%.3f', interp1([0 1 2], [0 10 20], 1.5)));
% qz: generalized Schur form with Q*A*Z = AA and Q*B*Z = BB (the four-output
% form; Octave 9 changed what one output means). Prints the residual.
qzA = magic(4); qzB = eye(4) + triu(ones(4), 1);
emt_probe_line('qz',      @() qz_resid(qzA, qzB));
emt_probe_line('qrupdate', @() qrupdate_resid(full(A(1:6,1:6))));
emt_probe_line('lsode',    @() sprintf('%.6f', lsode(@(y,t) -y, 1, [0 1])(end)));
emt_probe_line('dassl',    @() sprintf('%.6f', dassl(@(y,yp,t) yp + y, 1, -1, [0 1])(end)));
emt_probe_line('daspk',    @() sprintf('%.6f', daspk(@(y,yp,t) yp + y, 1, -1, [0 1])(end)));
emt_probe_line('dasrt',    @() sprintf('%.6f', dasrt(@(y,yp,t) yp + y, 1, -1, [0 1])(end)));
emt_probe_line('quad',     @() sprintf('%.6f', quad(@(x) x.^2, 0, 1)));
emt_probe_line('filter',   @() sprintf('%.4f', filter(1, [1 -0.5], ones(1,5))(end)));
emt_probe_line('conv',     @() sprintf('%d', conv([1 1], [1 -1])(end)));
emt_probe_line('residue',  @() sprintf('%.3f', residue([1], [1 3 2])(1)));
% help renders Texinfo with the makeinfo program, which the browser cannot
% start; octave patch 0025 reads the prebuilt doc cache instead.
emt_probe_line('help',     @() sprintf('%d', numel(strfind(help('lu'), 'Compute the LU decomposition'))));
disp('DONE-MARKER')
