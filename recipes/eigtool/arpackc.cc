// arpackc.cc: GNU Octave replacement for MATLAB's private arpackc MEX file,
// which EigTool's copy of MATLAB's eigs (private/aeigs12a.m) uses to drive
// ARPACK's reverse communication routines directly.
//
// MATLAB's arpackc overwrites its input arrays in place. Octave functions
// cannot do that, so this one takes the same arguments as MATLAB's
// pre-8.2 calls and returns every array ARPACK writes, in argument order:
//
//   [ido, resid, v, iparam, ipntr, workd, workl, info] = arpackc ('dnaupd' or
//       'dsaupd', ido, bmat, n, which, nev, tol, resid, ncv, v, ldv, iparam,
//       ipntr, workd, workl, lworkl, info)
//   [ido, resid, zv, iparam, ipntr, zworkd, workl, rwork, info] = arpackc
//       ('znaupd', ido, bmat, n, which, nev, tol, resid, ncv, zv, ldv, iparam,
//       ipntr, zworkd, workl, lworkl, rwork, info)
//   [d, z, workl, info] = arpackc ('dseupd', rvec, howmny, select, d, z, ldz,
//       sigma, bmat, n, which, nev, tol, resid, ncv, v, ldv, iparam, ipntr,
//       workd, workl, lworkl, info)
//   [dr, di, z, workev, workl, info] = arpackc ('dneupd', rvec, howmny,
//       select, dr, di, z, ldz, sigmar, sigmai, workev, bmat, n, which, nev,
//       tol, resid, ncv, v, ldv, iparam, ipntr, workd, workl, lworkl, info)
//   [zd, zz, workev, workl, info] = arpackc ('zneupd', rvec, howmny, select,
//       zd, zz, ldz, zsigma, workev, bmat, n, which, nev, tol, resid, ncv, zv,
//       ldv, iparam, ipntr, zworkd, workl, lworkl, rwork, info)
//
// As in MATLAB, complex arrays (resid, zv, zworkd, workl, zd, zsigma, workev
// of the complex routines) are real arrays holding interleaved real and
// imaginary parts, and lworkl counts doubles; ARPACK is given lworkl/2 complex
// words. EigTool always passes V as Z to the *eupd routines, which makes ARPACK
// overwrite the Arnoldi basis with the Ritz vectors; here Z and V share one
// buffer, initialized from V (the Z argument only keeps the argument order).
// Integer outputs have the class of the corresponding input.

#include <octave/oct.h>
#include <octave/f77-fcn.h>
#define HAVE_ARPACK 1
#include <octave/lo-arpack-proto.h>


#include <string>
#include <vector>

namespace
{
  // An array argument, copied so ARPACK can write it.
  struct dbuf
  {
    NDArray a;
    explicit dbuf (const octave_value& v, const char *what)
    {
      if (v.iscomplex ())
        error ("arpackc: %s must be real (interleave complex data)", what);
      a = v.array_value ();
    }
    double *p () { return a.fortran_vec (); }
    F77_DBLE_CMPLX *z () { return reinterpret_cast<F77_DBLE_CMPLX *> (a.fortran_vec ()); }
    octave_value out () const { return a; }
  };

  // An integer array argument, returned in its input class.
  struct ibuf
  {
    std::vector<F77_INT> a;
    octave_value proto;
    explicit ibuf (const octave_value& v) : proto (v)
    {
      NDArray d = v.array_value ();
      a.resize (d.numel ());
      for (octave_idx_type i = 0; i < d.numel (); i++)
        a[i] = static_cast<F77_INT> (d(i));
    }
    F77_INT *p () { return a.data (); }
    octave_value out () const
    {
      NDArray d (proto.dims ());
      for (octave_idx_type i = 0; i < d.numel (); i++)
        d(i) = a[i];
      return int_like (d);
    }
    octave_value int_like (const NDArray& d) const
    {
      if (proto.is_int64_type ()) return int64NDArray (d);
      if (proto.is_int32_type ()) return int32NDArray (d);
      return d;
    }
  };

  F77_INT ival (const octave_value& v) { return static_cast<F77_INT> (v.double_value ()); }

  octave_value int_out (F77_INT x, const octave_value& proto)
  {
    if (proto.is_int64_type ()) return octave_int64 (x);
    if (proto.is_int32_type ()) return octave_int32 (x);
    return double (x);
  }

  std::string chars (const octave_value& v, std::size_t len, const char *what)
  {
    std::string s = v.string_value ();
    if (s.size () != len)
      error ("arpackc: %s must have %zu characters", what, len);
    return s;
  }

  void check_size (const dbuf& b, octave_idx_type need, const char *what)
  {
    if (b.a.numel () < need)
      error ("arpackc: %s has %ld elements, ARPACK needs %ld", what,
             static_cast<long> (b.a.numel ()), static_cast<long> (need));
  }
}

DEFUN_DLD (arpackc, args, nargout,
           "-*- texinfo -*-\n@deftypefn {} {[@dots{}] =} arpackc (@var{routine}, @dots{})\n"
           "Call ARPACK's reverse communication @var{routine} as MATLAB's private\n"
           "arpackc MEX file does, returning the arrays ARPACK writes.\n"
           "See arpackc.cc for the argument lists.\n@end deftypefn")
{
  if (args.length () < 1)
    print_usage ();
  std::string fn = args(0).string_value ();
  octave_value_list r;
  int nargs = args.length () - 1;
  auto a = [&] (int i) -> const octave_value& { return args(i + 1); };

  if (fn == "dnaupd" || fn == "dsaupd" || fn == "znaupd")
    {
      bool cplx = (fn == "znaupd");
      if (nargs != (cplx ? 17 : 16))
        error ("arpackc: %s takes %d arguments after the name", fn.c_str (), cplx ? 17 : 16);
      F77_INT ido = ival (a(0));
      std::string bmat = chars (a(1), 1, "bmat");
      F77_INT n = ival (a(2));
      std::string which = chars (a(3), 2, "which");
      F77_INT nev = ival (a(4));
      double tol = a(5).double_value ();
      dbuf resid (a(6), "resid");
      F77_INT ncv = ival (a(7));
      dbuf v (a(8), "v");
      F77_INT ldv = ival (a(9));
      ibuf iparam (a(10)), ipntr (a(11));
      dbuf workd (a(12), "workd"), workl (a(13), "workl");
      F77_INT lworkl = ival (a(14));
      int w = cplx ? 2 : 1;   // doubles per element
      check_size (resid, w * n, "resid");
      check_size (v, w * ldv * ncv, "v");
      check_size (workd, w * 3 * n, "workd");
      check_size (workl, lworkl, "workl");
      if (iparam.a.size () < 11 || ipntr.a.size () < (cplx ? 14u : 11u))
        error ("arpackc: iparam needs 11 and ipntr %d elements", cplx ? 14 : 11);
      if (cplx)
        {
          dbuf rwork (a(15), "rwork");
          check_size (rwork, ncv, "rwork");
          F77_INT info = ival (a(16));
          F77_XFCN (znaupd, ZNAUPD,
                    (ido, F77_CONST_CHAR_ARG2 (bmat.c_str (), 1), n,
                     F77_CONST_CHAR_ARG2 (which.c_str (), 2), nev, tol,
                     resid.z (), ncv, v.z (), ldv, iparam.p (), ipntr.p (),
                     workd.z (), workl.z (), lworkl / 2, rwork.p (), info
                     F77_CHAR_ARG_LEN (1) F77_CHAR_ARG_LEN (2)));
          r = ovl (int_out (ido, a(0)), resid.out (), v.out (), iparam.out (),
                   ipntr.out (), workd.out (), workl.out (), rwork.out (),
                   int_out (info, a(16)));
        }
      else
        {
          F77_INT info = ival (a(15));
          if (fn == "dnaupd")
            F77_XFCN (dnaupd, DNAUPD,
                      (ido, F77_CONST_CHAR_ARG2 (bmat.c_str (), 1), n,
                       F77_CONST_CHAR_ARG2 (which.c_str (), 2), nev, tol,
                       resid.p (), ncv, v.p (), ldv, iparam.p (), ipntr.p (),
                       workd.p (), workl.p (), lworkl, info
                       F77_CHAR_ARG_LEN (1) F77_CHAR_ARG_LEN (2)));
          else
            F77_XFCN (dsaupd, DSAUPD,
                      (ido, F77_CONST_CHAR_ARG2 (bmat.c_str (), 1), n,
                       F77_CONST_CHAR_ARG2 (which.c_str (), 2), nev, tol,
                       resid.p (), ncv, v.p (), ldv, iparam.p (), ipntr.p (),
                       workd.p (), workl.p (), lworkl, info
                       F77_CHAR_ARG_LEN (1) F77_CHAR_ARG_LEN (2)));
          r = ovl (int_out (ido, a(0)), resid.out (), v.out (), iparam.out (),
                   ipntr.out (), workd.out (), workl.out (),
                   int_out (info, a(15)));
        }
      return r;
    }

  if (fn == "dseupd" || fn == "dneupd" || fn == "zneupd")
    {
      // Arguments before bmat differ; those from bmat on are as for *aupd.
      int nhead = (fn == "dseupd") ? 7 : (fn == "dneupd") ? 10 : 8;
      bool cplx = (fn == "zneupd");
      int w = cplx ? 2 : 1;
      if (nargs != nhead + (cplx ? 16 : 15))
        error ("arpackc: %s takes %d arguments after the name", fn.c_str (),
               nhead + (cplx ? 16 : 15));
      F77_INT rvec = ival (a(0));
      std::string howmny = chars (a(1), 1, "howmny");
      ibuf select (a(2));
      int t = nhead;
      std::string bmat = chars (a(t), 1, "bmat");
      F77_INT n = ival (a(t+1));
      std::string which = chars (a(t+2), 2, "which");
      F77_INT nev = ival (a(t+3));
      double tol = a(t+4).double_value ();
      dbuf resid (a(t+5), "resid");
      F77_INT ncv = ival (a(t+6));
      dbuf v (a(t+7), "v");
      F77_INT ldv = ival (a(t+8));
      ibuf iparam (a(t+9)), ipntr (a(t+10));
      dbuf workd (a(t+11), "workd"), workl (a(t+12), "workl");
      F77_INT lworkl = ival (a(t+13));
      check_size (resid, w * n, "resid");
      check_size (v, w * ldv * ncv, "v");
      check_size (workd, w * 3 * n, "workd");
      check_size (workl, lworkl, "workl");
      if (select.a.size () < static_cast<std::size_t> (ncv))
        error ("arpackc: select needs ncv elements");
      F77_INT ldz = ival (a(fn == "dneupd" ? 6 : 5));
      if (ldz != ldv)
        error ("arpackc: ldz must equal ldv (Z and V share one buffer)");
      double *z = v.p ();
      if (fn == "dseupd")
        {
          dbuf d (a(3), "d");
          check_size (d, nev, "d");
          double sigma = a(6).double_value ();
          F77_INT info = ival (a(t+14));
          F77_XFCN (dseupd, DSEUPD,
                    (rvec, F77_CONST_CHAR_ARG2 (howmny.c_str (), 1), select.p (),
                     d.p (), z, ldz, sigma,
                     F77_CONST_CHAR_ARG2 (bmat.c_str (), 1), n,
                     F77_CONST_CHAR_ARG2 (which.c_str (), 2), nev, tol,
                     resid.p (), ncv, v.p (), ldv, iparam.p (), ipntr.p (),
                     workd.p (), workl.p (), lworkl, info
                     F77_CHAR_ARG_LEN (1) F77_CHAR_ARG_LEN (1) F77_CHAR_ARG_LEN (2)));
          r = ovl (d.out (), v.out (), workl.out (), int_out (info, a(t+14)));
        }
      else if (fn == "dneupd")
        {
          dbuf dr (a(3), "dr"), di (a(4), "di"), workev (a(9), "workev");
          check_size (dr, nev + 1, "dr");
          check_size (di, nev + 1, "di");
          check_size (workev, 3 * ncv, "workev");
          double sigmar = a(7).double_value (), sigmai = a(8).double_value ();
          F77_INT info = ival (a(t+14));
          F77_XFCN (dneupd, DNEUPD,
                    (rvec, F77_CONST_CHAR_ARG2 (howmny.c_str (), 1), select.p (),
                     dr.p (), di.p (), z, ldz, sigmar, sigmai, workev.p (),
                     F77_CONST_CHAR_ARG2 (bmat.c_str (), 1), n,
                     F77_CONST_CHAR_ARG2 (which.c_str (), 2), nev, tol,
                     resid.p (), ncv, v.p (), ldv, iparam.p (), ipntr.p (),
                     workd.p (), workl.p (), lworkl, info
                     F77_CHAR_ARG_LEN (1) F77_CHAR_ARG_LEN (1) F77_CHAR_ARG_LEN (2)));
          r = ovl (dr.out (), di.out (), v.out (), workev.out (), workl.out (),
                   int_out (info, a(t+14)));
        }
      else
        {
          dbuf d (a(3), "zd"), zsigma (a(6), "zsigma"), workev (a(7), "workev");
          check_size (d, 2 * (nev + 1), "zd");
          check_size (zsigma, 2, "zsigma");
          check_size (workev, 2 * 2 * ncv, "workev");
          dbuf rwork (a(t+14), "rwork");
          check_size (rwork, ncv, "rwork");
          F77_INT info = ival (a(t+15));
          F77_XFCN (zneupd, ZNEUPD,
                    (rvec, F77_CONST_CHAR_ARG2 (howmny.c_str (), 1), select.p (),
                     d.z (), v.z (), ldz, zsigma.z (), workev.z (),
                     F77_CONST_CHAR_ARG2 (bmat.c_str (), 1), n,
                     F77_CONST_CHAR_ARG2 (which.c_str (), 2), nev, tol,
                     resid.z (), ncv, v.z (), ldv, iparam.p (), ipntr.p (),
                     workd.z (), workl.z (), lworkl / 2, rwork.p (), info
                     F77_CHAR_ARG_LEN (1) F77_CHAR_ARG_LEN (1) F77_CHAR_ARG_LEN (2)));
          r = ovl (d.out (), v.out (), workev.out (), workl.out (),
                   int_out (info, a(t+15)));
        }
      return r;
    }

  error ("arpackc: unknown ARPACK routine '%s'", fn.c_str ());
}
