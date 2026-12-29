# Accessibility

This project aims to be usable by everyone, including people who use
assistive technology.

## Our commitment

- Documentation is plain Markdown that renders to semantic HTML on GitHub,
  readable by screen readers and text-only browsers.
- The honeypot itself is a command-line program. Its output is plain text log
  lines and JSON, with no color-only or graphical-only information.
- Published data (`logs.json`, `SAMPLES.md`) is provided in text formats that
  can be searched, copied, and read aloud by assistive tools.
- Images in the documentation carry alt text. Charts or screenshots are
  always paired with the underlying numbers in text.

## Known limitations

- The default IIS start page the honeypot serves is a byte-for-byte copy of
  Microsoft's original, kept that way on purpose for fingerprint fidelity.
  Its accessibility is whatever the original page has.
- Some linked third-party resources, such as vendor advisories, are outside
  this project's control.

## Reporting a barrier

If you hit an accessibility barrier in this repository, its documentation, or
its published data, please open an issue with the "Bug report" template and
say accessibility in the title, or email me@gnpk.zip. Reports are welcome
from anyone, no contribution history needed, and they will be treated as
ordinary bugs to fix.
