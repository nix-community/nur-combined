use std::fs::File;
use std::io;

use crate::{Engine, Finding, NativeSelection, Problem, Span, invalid, le32, read_at, sandbox};

const LOADER_MAGICS: [&[u8; 12]; 2] = [b"rDlPtS\xcd\xe6\xd7{\x0b*", b"nS5W7dT\x83\xaa\x1b\x0fj"];

impl Engine<'_> {
    pub(crate) fn extract_inno(
        &mut self,
        id: usize,
        input: &mut File,
        loader: Span,
        pe_end: u64,
    ) -> io::Result<bool> {
        if loader.length < 44 || self.budget.decoder_left < 44 {
            return Ok(false);
        }
        let mut header = [0; 44];
        read_at(input, loader.offset, &mut header)?;
        self.budget.decoder_left -= 44;
        if !LOADER_MAGICS.iter().any(|magic| header.starts_with(*magic)) {
            return Ok(false);
        }
        let mut finding = Finding::new(id, "inno", loader.offset);
        let bundle = (|| {
            if crc32fast::hash(&header[..40]) != le32(&header, 40) {
                return Err(invalid("Inno Setup loader table CRC mismatch"));
            }
            if le32(&header, 12) != 1 {
                return Err(Problem::Unsupported(
                    "Inno Setup loader table revision".into(),
                ));
            }
            let length = u64::from(le32(&header, 16));
            if length < pe_end
                || length > self.report.artifacts[id].size
                || [20, 32, 36].iter().any(|&position| {
                    let offset = u64::from(le32(&header, position));
                    offset < pe_end || offset >= length
                })
            {
                return Err(invalid(
                    "Inno Setup loader offsets outside the declared installer",
                ));
            }
            let span = Span { offset: 0, length };
            finding.span = Some(span);
            finding
                .evidence
                .push("Inno Setup loader CRC32 and installer extent verified");
            if self.report.options.native_only {
                return Err(Problem::Unsupported(
                    "Inno Setup extraction requires sandboxed innoextract and tar".into(),
                ));
            }
            let source = sandbox::Input::stage(input, span, self.directory, &mut self.budget)?;
            sandbox::inno(&source, self.directory, &mut self.budget)
        })();
        let bundle = match bundle {
            Ok(bundle) => bundle,
            Err(error) => {
                finding.failed(error)?;
                self.report.findings.push(finding);
                return Ok(true);
            }
        };
        finding.evidence.push(
            "Inno Setup decoder checked payload checksums before streaming the extracted files",
        );
        self.read_sandboxed_bundle(id, finding, "inno-entry", bundle, NativeSelection::Files)?;
        Ok(true)
    }
}
