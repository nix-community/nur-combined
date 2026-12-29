## What this changes

<!-- One or two sentences. Link the issue if there is one. -->

## Type of change

- [ ] Log or sample submission (data only)
- [ ] New or improved detection
- [ ] Bug fix
- [ ] Documentation
- [ ] Other

## For log submissions

- [ ] I ran `scripts/strip-private-info.py` on the data before submitting
- [ ] Summary is in the description: UTC date range, sensor type, likely
      attempts, unique sources, top sources
- [ ] File is under `contributions/YYYY-MM-DD-<handle>.json`, one entry per
      source per sensor
- [ ] No malware binaries attached, download URLs are defanged

## For code changes

- [ ] `python3 -m pytest` passes
- [ ] No new third-party dependencies (standard library only)
- [ ] The honeypot still never executes request data
- [ ] New or changed detections have test coverage

## Notes

<!-- Anything the maintainer should know: new payload shapes, markers, or
     paths worth calling out, related advisories, and so on. -->
