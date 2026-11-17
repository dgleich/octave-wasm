printf('%s\n', version); t0 = tic;
A = sparse([101 -100; -100 100.21]); b = [3.090169943749474; 0];
x = A\b; printf('deck step 1: %.16g %.16g\n', x)
try, [L,U,P,Q] = lu(A); y = Q*(U\(L\(P*b))); printf('sparse lu: %s %.16g %.16g\n', class(L), y); catch err, disp(['sparse lu FAILED: ' err.message]); end
ref = [2.5547886318219377; 2.5494348187026623];  % deck values as exact doubles (17 digits); allow at most 1 ulp
if max(abs(x-ref)./eps(ref)) <= 1 && exist('y','var') && max(abs(y-ref)./eps(ref)) <= 1, printf('deck check ok (ulps: backslash %d %d, sparse lu %d %d)\n', abs(x-ref)./eps(ref), abs(y-ref)./eps(ref)); else, disp('deck check FAILED'); end
rand('seed',1); S = sprand(300,300,0.02); S = S+S' + 10*speye(300);
try, xs = S\ones(300,1); printf('spd sparse backslash resid %.2e\n', norm(S*xs-1)); catch err, disp(['spd backslash FAILED: ' err.message]); end
try, R = chol(S); printf('sparse chol ok, issparse=%d\n', issparse(R)); catch err, disp(['chol FAILED: ' err.message]); end
G = sprand(300,300,0.02) + 10*speye(300);
try, xg = G\ones(300,1); printf('general sparse backslash resid %.2e\n', norm(G*xg-1)); catch err, disp(['general backslash FAILED: ' err.message]); end
try, [L,U,P,Q] = lu(G); printf('sparse lu 300: nnz(L+U)=%d resid %.2e\n', nnz(L)+nnz(U), norm(P*G*Q - L*U, 1)); catch err, disp(['sparse lu 300 FAILED: ' err.message]); end
try, p = amd(S); printf('amd ok %d\n', numel(p)); catch err, disp(['amd FAILED: ' err.message]); end
try, p = colamd(G); printf('colamd ok %d\n', numel(p)); catch err, disp(['colamd FAILED: ' err.message]); end
try, p = symamd(S); printf('symamd ok %d\n', numel(p)); catch err, disp(['symamd FAILED: ' err.message]); end
try, p = ccolamd(G); q = csymamd(S); printf('ccolamd/csymamd ok %d %d\n', numel(p), numel(q)); catch err, disp(['ccolamd/csymamd FAILED: ' err.message]); end
try, [cnt, h, parent] = symbfact(S); printf('symbfact ok, nnz(chol) predicted %d\n', sum(cnt)); catch err, disp(['symbfact FAILED: ' err.message]); end
try, pe = etree(S); printf('etree ok %d\n', numel(pe)); catch err, disp(['etree FAILED: ' err.message]); end
try, d = eigs(S, 4, 'sm'); printf('eigs ok, smallest %.6f\n', min(d)); catch err, disp(['eigs FAILED: ' err.message]); end
try, sv = svds(G, 2); printf('svds ok, largest %.6f\n', sv(1)); catch err, disp(['svds FAILED: ' err.message]); end
try, p = symrcm(S); printf('symrcm ok %d\n', numel(p)); catch err, disp(['symrcm FAILED: ' err.message]); end
try, [xp, flag] = pcg(S, ones(300,1), 1e-10, 200); printf('pcg flag %d\n', flag); catch err, disp(['pcg FAILED: ' err.message]); end
try, [xg2, flag] = gmres(G, ones(300,1), 20, 1e-10, 50); printf('gmres flag %d\n', flag); catch err, disp(['gmres FAILED: ' err.message]); end
try, printf('toolkit %s; available %s\n', graphics_toolkit(), strjoin(available_graphics_toolkits(), ',')); catch err, disp(['toolkit FAILED: ' err.message]); end
try, figure; plot(1:10, (1:10).^2); title('test plot'); spy(G); disp('plot ok'); catch err, disp(['plot FAILED: ' err.message]); end
printf('elapsed %.2f s\n', toc(t0)); disp('DONE-MARKER')
