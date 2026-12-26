{ prusa-slicer }:

prusa-slicer.overrideAttrs (old: {
  # Clang 23 fails template argument deduction for `line_alg::distance_to*` when
  # `point` is an Eigen expression (e.g. `Eigen::CwiseUnaryOp` from `.cast<...>()`),
  # because `Vec<Dim<L>, Scalar<L>>` is a class template specialization in a
  # deduced context. Keep `pname = "prusa-slicer"` because nixpkgs' prePatch and
  # postPatch gate PrusaSlicer-specific substitutions on `finalAttrs.pname`.
  patches = (old.patches or [ ]) ++ [
    ./line-alg-nondeduced-point.patch
  ];
})
