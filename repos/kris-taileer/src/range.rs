use std::fs::File;
use std::io::{self, Read, Seek, SeekFrom, Write};
use std::time::{Duration, Instant};

use crate::{Budget, Span};

pub(crate) struct Reader<'a> {
    file: &'a mut File,
    span: Span,
    position: u64,
    needs_seek: bool,
    remaining: u64,
    started: Instant,
    duration: Duration,
    limit: Option<&'static str>,
}

impl<'a> Reader<'a> {
    pub(crate) fn new(file: &'a mut File, span: Span, budget: &Budget) -> Self {
        Self {
            file,
            span,
            position: 0,
            needs_seek: true,
            remaining: budget.decoder_left,
            started: budget.started,
            duration: budget.duration,
            limit: None,
        }
    }

    pub(crate) fn finish(self, budget: &mut Budget) -> Option<&'static str> {
        budget.decoder_left = self.remaining;
        self.limit
    }

    fn limited(&mut self, reason: &'static str) -> io::Error {
        self.limit = Some(reason);
        io::Error::other(reason)
    }

    fn check_time(&mut self) -> io::Result<()> {
        if self.started.elapsed() >= self.duration {
            return Err(self.limited("time budget"));
        }
        Ok(())
    }
}

impl Read for Reader<'_> {
    fn read(&mut self, bytes: &mut [u8]) -> io::Result<usize> {
        self.check_time()?;
        let requested = (bytes.len() as u64).min(self.span.length - self.position);
        if requested == 0 {
            return Ok(0);
        }
        if self.remaining == 0 {
            return Err(self.limited("decoder input byte budget"));
        }
        let length = requested.min(self.remaining) as usize;
        if self.needs_seek {
            self.file
                .seek(SeekFrom::Start(self.span.offset + self.position))?;
            self.needs_seek = false;
        }
        let count = self.file.read(&mut bytes[..length])?;
        self.position += count as u64;
        self.remaining -= count as u64;
        Ok(count)
    }
}

impl Seek for Reader<'_> {
    fn seek(&mut self, position: SeekFrom) -> io::Result<u64> {
        self.check_time()?;
        let candidate = match position {
            SeekFrom::Start(position) => Some(position),
            SeekFrom::Current(delta) => self.position.checked_add_signed(delta),
            SeekFrom::End(delta) => self.span.length.checked_add_signed(delta),
        };
        let next = candidate
            .filter(|&value| value <= self.span.length)
            .ok_or_else(|| {
                io::Error::new(
                    io::ErrorKind::InvalidData,
                    "decoder seek outside input range",
                )
            })?;
        self.needs_seek |= next != self.position;
        self.position = next;
        Ok(next)
    }
}

impl Write for Reader<'_> {
    fn write(&mut self, _: &[u8]) -> io::Result<usize> {
        Err(io::Error::new(
            io::ErrorKind::PermissionDenied,
            "read-only input range",
        ))
    }

    fn flush(&mut self) -> io::Result<()> {
        Ok(())
    }
}
