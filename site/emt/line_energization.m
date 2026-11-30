% Energizing an open-ended transmission line, simulated with Dommel's method.
%
% The 100 km line is a ladder of N pi-sections. The trapezoidal rule turns
% each inductor and capacitor into a conductance plus a "history" current
% source, so every time step is one linear solve G*v = rhs with the same
% sparse, symmetric positive definite matrix G. We factor G once and reuse
% the factor for all the time steps.
%
% generated: claude-opus-5-5 2026-11-30 (LLM-written; see llm-markdown-and-markup)

len = 100; N = 200; dx = len/N;             % line length (km), sections
R = 0.03*dx; L = 1.0e-3*dx; C = 12e-9*dx;   % ohm, H, F per section
Vm = 1; w = 2*pi*60;                        % 1 per-unit, 60 Hz source
dt = 0.5e-6; nt = 6000;                     % time step (s), 3 ms in all

% Node k (k = 1..N) is the end of section k; node 0 is the source. Branch k
% runs from node k-1 to node k, so the branch voltages are vb = M*v + e1*vs.
e = ones(N,1);
M = spdiags([-e e], [0 -1], N, N);
e1 = sparse(1, 1, 1, N, 1);

gL = 1/(R + 2*L/dt);                        % series R-L companion conductance
gC = 2*C/dt;                                % shunt C companion conductance
G = gL*(M'*M) + gC*speye(N);                % nodal conductance matrix
[Rf, flag, P] = chol(G);                    % factor once: P'*G*P = Rf'*Rf

% The line is dead and the breaker closes at t = 0, at the peak of the source.
v = zeros(N,1); hL = zeros(N,1); hC = zeros(N,1);
t = (1:nt)'*dt; vrecv = zeros(nt,1); vmid = zeros(nt,1);
for n = 1:nt
  vs = Vm*cos(w*t(n));
  rhs = -M'*(gL*e1*vs + hL) - hC;           % history sources and the source
  v = P*(Rf\(Rf'\(P'*rhs)));                % two triangular solves
  vb = M*v + e1*vs;  i = gL*vb + hL;  iC = gC*v + hC;
  hL = gL*(vb + (2*L/dt - R)*i);            % history for the next step
  hC = -gC*v - iC;
  vrecv(n) = v(N); vmid(n) = v(N/2);
end

tau = len*sqrt(1.0e-3*12e-9);               % travel time of the line
arrive = t(find(vrecv > 1, 1));
plateau = median(vrecv(t > tau + 1e-4 & t < 3*tau - 1e-4));
fprintf('travel time %.3f ms; the wave reaches the open end at %.3f ms\n', ...
        1e3*tau, 1e3*arrive);
fprintf('and the voltage there settles near %.2f per unit\n', plateau);
plot(1e3*t, vmid, 1e3*t, vrecv);
xlabel('time (ms)'); ylabel('voltage (per unit)');
legend('middle of the line', 'open receiving end');
title('Energizing a 100 km line: the voltage doubles at the open end');
