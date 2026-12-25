{
  lib,
  handbrake,
  testers,
}:

# nixpkgs' handbrake 1.11.2 applies HandBrake's FFmpeg patchset on top of
# ffmpeg_8-full, which was bumped to 8.1.4. FFmpeg 8.1.4 already contains the
# movenc fix from HandBrake's
# A26-avformat-movenc-fix-mov_create_dvd_sub_decoder_speci.patch, so applying
# it again fails ffmpeg-hb's patchPhase ("Reversed (or previously applied)
# patch detected"). Drop that one patch; the rest of the set still applies.
handbrake.overrideAttrs (
  finalAttrs: old:
  let
    oldFfmpegHb = old.passthru.ffmpeg-hb;
    ffmpeg-hb = oldFfmpegHb.overrideAttrs (ffmpegOld: {
      patches = builtins.filter (
        p:
        !(
          lib.versionAtLeast (ffmpegOld.version or "0") "8.1.4"
          && lib.hasSuffix "/A26-avformat-movenc-fix-mov_create_dvd_sub_decoder_speci.patch" (toString p)
        )
      ) (ffmpegOld.patches or [ ]);
    });
  in
  {
    buildInputs = map (dep: if dep == oldFfmpegHb then ffmpeg-hb else dep) (old.buildInputs or [ ]);

    passthru = builtins.removeAttrs (old.passthru or { }) [ "updateScript" ] // {
      inherit ffmpeg-hb;

      # nixpkgs' tests reference its own (unbuildable) derivation; point them
      # at this package instead.
      tests = (old.passthru.tests or { }) // {
        basic-conversion = old.passthru.tests.basic-conversion.overrideAttrs {
          nativeBuildInputs = [ finalAttrs.finalPackage ];
        };

        version = testers.testVersion {
          package = finalAttrs.finalPackage;
          command = "HandBrakeCLI --version";
        };
      };
    };
  }
)
