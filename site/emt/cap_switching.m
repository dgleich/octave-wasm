% Switching a capacitor bank into a meshed network.
%
% 900 buses on a 30-by-30 grid, joined by R-L branches, each with a resistive
% load; a source behind an R-L impedance feeds one corner. The run starts in
% the sinusoidal steady state, found with one complex sparse solve (the phasor
% solution), as EMT programs do. When the bank at the center bus closes, the
% conductance matrix changes, so we factor it again; between switching
% events every time step reuses one Cholesky factorization.
%
% generated: claude-opus-5-5 2026-11-30 (LLM-written; see llm-markdown-and-markup)

n = 30; Nb = n^2; w = 2*pi*60; Vm = 1;      % per unit, 60 Hz
id = reshape(1:Nb, n, n);
from = [reshape(id(1:n-1,:), [], 1); reshape(id(:,1:n-1), [], 1)];
to   = [reshape(id(2:n,:),   [], 1); reshape(id(:,2:n),   [], 1)];
Ne = numel(from);
A = sparse([from; to], [1:Ne, 1:Ne]', [ones(Ne,1); -ones(Ne,1)], Nb, Ne);

R = 0.02; L = 0.2/w;                        % each branch
Rload = 10*Nb;                              % each bus; 0.1 per unit in all
Rs = 0.005; Ls = 0.1/w;                     % source impedance
Cb = 0.3/w;                                 % 0.3 per unit capacitor bank
ks = id(1,1); kb = id(n/2,n/2); kf = id(n,n);   % source, bank, far corner
es = sparse(ks, 1, 1, Nb, 1); eb = sparse(kb, 1, 1, Nb, 1);

% Phasor steady state before switching: Y*V = I with complex Y.
zb = R + 1i*w*L; zs = Rs + 1i*w*Ls;
Y = (A*A')/zb + speye(Nb)/Rload + (es*es')/zs;
V = Y \ (es*Vm/zs);

% Trapezoidal companion models; time step and switching time.
dt = 20e-6; nt = 2500; t = (1:nt)'*dt;      % 50 ms
g = 1/(R + 2*L/dt); gs = 1/(Rs + 2*Ls/dt); gb = 2*Cb/dt;
G = g*(A*A') + speye(Nb)/Rload + gs*(es*es');
tsw = (2*pi*ceil((w*0.01 + angle(V(kb)))/(2*pi)) - angle(V(kb)))/w;  % a voltage peak after 10 ms

v = real(V); i = real(A'*V/zb); is = real((Vm - V(ks))/zs);   % state at t = 0
h = g*(A'*v + (2*L/dt - R)*i);
hs = gs*((Vm - v(ks)) + (2*Ls/dt - Rs)*is);
hb = 0; closed = false;
[Rf, flag, P] = chol(G);
vbank = zeros(nt,1); vfar = zeros(nt,1);
for k = 1:nt
  if ~closed && t(k) >= tsw                 % the breaker closes: refactor
    closed = true;
    G = G + gb*(eb*eb');
    [Rf, flag, P] = chol(G);
  end
  vs = Vm*cos(w*t(k));
  rhs = -A*h + es*(gs*vs + hs) - eb*hb;
  v = P*(Rf\(Rf'\(P'*rhs)));
  vb = A'*v;  i = g*vb + h;  h = g*(vb + (2*L/dt - R)*i);
  is = gs*(vs - v(ks)) + hs;  hs = gs*((vs - v(ks)) + (2*Ls/dt - Rs)*is);
  if closed
    ib = gb*v(kb) + hb;  hb = -gb*v(kb) - ib;
  end
  vbank(k) = v(kb); vfar(k) = v(kf);
end

fprintf('%d buses, %d branches; G has %d nonzeros, its Cholesky factor %d\n', ...
        Nb, Ne, nnz(G), nnz(Rf));
fprintf('bank closes at %.2f ms; peak bank-bus voltage %.2f per unit (%.2f before)\n', ...
        1e3*tsw, max(abs(vbank(t > tsw))), max(abs(vbank(t < tsw))));
plot(1e3*t, vbank, 1e3*t, vfar);
xlabel('time (ms)'); ylabel('voltage (per unit)');
legend('bank bus', 'far corner bus');
title('Closing a capacitor bank at a voltage peak');
