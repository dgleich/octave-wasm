% Several figures in one run: titles, labels, a small spy ('*' markers) and a
% large spy ('.' markers, nnz >= 1000). Prints DONE-MARKER at the end.
n = 30; e = ones(n,1);
T = spdiags([-e 2*e -e], -1:1, n, n);
A = kron(speye(n), T) + kron(T, speye(n));      % 2-D Laplacian, 900 x 900
[L,U,P,Q] = lu(A);
figure; plot(1:10, (1:10).^2, 'o-'); title('figure 1: plot with a title'); xlabel('k'); ylabel('k^2');
figure; spy(T); title('figure 2: spy(T), 88 nonzeros');
figure; spy(A); title('figure 3: spy(A), 2-D Laplacian');
figure; spy(L+U); title(sprintf('figure 4: spy(L+U), nnz = %d', nnz(L)+nnz(U)));
disp('DONE-MARKER')
