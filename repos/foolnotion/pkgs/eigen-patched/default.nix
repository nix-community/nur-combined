{ eigen_5 }:

# Eigen 5.0.1 with the Levenberg-Marquardt `lmqrsolv` fix: a zero scaling entry
# used to stop the elimination (and could leave `sdiag` unwritten); MINPACK
# skips only that row. Same change as libeigen/eigen#3297 (!3638); drop this
# package once a release carries it.
eigen_5.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [ ./lmqrsolv-zero-diag.patch ];

  meta = old.meta // {
    description = "${old.meta.description} (with the lmqrsolv zero-diagonal fix)";
  };
})
