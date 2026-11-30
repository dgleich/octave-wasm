% Inside the solver: ordering and reuse of the factorization.
%
% An EMT program solves G*v = rhs at every time step, and G only changes
% when a switch opens or closes. For the grid network of the capacitor
% example at several sizes: how much fill does the Cholesky factor of G
% have with and without a fill-reducing ordering? And for the largest grid,
% what does reusing one factorization save over backslash at every step?
%
% generated: claude-opus-5-5 2026-11-30 (LLM-written; see llm-markdown-and-markup)

w = 2*pi*60; dt = 20e-6; R = 0.02; L = 0.2/w; g = 1/(R + 2*L/dt);
sizes = [10 20 40 60 80 100]; buses = sizes.^2;
fill_natural = zeros(size(sizes)); fill_ordered = zeros(size(sizes));
for s = 1:numel(sizes)
  n = sizes(s); Nb = n^2; id = reshape(1:Nb, n, n);
  from = [reshape(id(1:n-1,:), [], 1); reshape(id(:,1:n-1), [], 1)];
  to   = [reshape(id(2:n,:),   [], 1); reshape(id(:,2:n),   [], 1)];
  Ne = numel(from);
  A = sparse([from; to], [1:Ne, 1:Ne]', [ones(Ne,1); -ones(Ne,1)], Nb, Ne);
  G = g*(A*A') + speye(Nb)/(10*Nb);         % branches and loads
  fill_natural(s) = nnz(chol(G));           % natural (bus number) order
  [R1, flag, P] = chol(G);                  % fill-reducing order
  fill_ordered(s) = nnz(R1);
  fprintf('%6d buses: nnz(G) %6d, factor %8d natural, %7d fill-reducing\n', ...
          Nb, nnz(G), fill_natural(s), fill_ordered(s));
end

b = randn(Nb, 1);                           % the largest grid
tic; for k = 1:10, v = G\b; end; tback = toc/10;
tic; [R1, flag, P] = chol(G); tfact = toc;
tic; for k = 1:200, v = P*(R1\(R1'\(P'*b))); end; tsolve = toc/200;
fprintf('%d buses, backslash every step: %7.2f ms per step\n', Nb, 1e3*tback);
fprintf('%d buses, reuse one factor:     %7.2f ms per step (factoring took %.1f ms)\n', ...
        Nb, 1e3*tsolve, 1e3*tfact);

loglog(buses, fill_natural, 'o-', buses, fill_ordered, 's-', buses, nnz(G)/Nb*buses, 'k:');
xlabel('buses'); ylabel('nonzeros');
legend('Cholesky factor, natural order', 'Cholesky factor, fill-reducing order', ...
       'G itself', 'location', 'northwest');
title('Fill in the Cholesky factor of the grid network');
