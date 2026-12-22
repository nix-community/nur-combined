{ fetchpatch, intel-llvm }:
intel-llvm.overrideScope (
  _: prev: {
    unwrapped = prev.unwrapped.overrideAttrs (prevAttrs: {
      patches = prevAttrs.patches ++ [
        # The Level Zero adapter rejects the `post_initialize` query that UMF sends to memory
        # providers, so with UMF 1.3 creating a USM pool (and thus a SYCL context) fails.
        # Remove once nixpkgs' intel-llvm includes it.
        # https://github.com/intel/llvm/pull/23158
        (fetchpatch {
          url = "https://github.com/intel/llvm/commit/bc6d50709ca548c135913c1b1732a3e8a45b45da.patch";
          hash = "sha256-gC8aR1T3/IbI5Q/IZqfD8iTp0+37Xfr8qp1SuwssnZo=";
        })
      ];
    });
  }
)
