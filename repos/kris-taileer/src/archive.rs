use std::ffi::{CStr, c_char, c_int, c_void};
use std::fs::File;
use std::io::{Read, Seek, SeekFrom};
use std::marker::PhantomData;
use std::ptr::{self, NonNull};
use std::time::{Duration, Instant};

use crate::{Budget, Problem, Span, invalid, le16, le32, read_at};

mod iso;
mod records;
mod xar;
pub(crate) use iso::{MARKER as ISO_MARKER, MARKER_OFFSET as ISO_MARKER_OFFSET};
pub(crate) use records::{AR, CAB, CPIO_CRC, CPIO_HEADER_LEN, NEWC};
pub(crate) use xar::MAGIC as XAR;

pub(crate) const SEVEN: &[u8] = b"7z\xbc\xaf\x27\x1c";
pub(crate) const RAR: &[u8] = b"Rar!\x1a\x07";
pub(crate) const COMPRESS: &[u8] = b"\x1f\x9d";
pub(crate) const MAX_BUFFERED_INPUT: u64 = 64 * 1024 * 1024;
const READ_BLOCK: usize = 64 * 1024;
const ARCHIVE_FAILED: i64 = -25;
const ARCHIVE_FATAL: i64 = -30;

#[derive(Clone, Copy)]
pub(crate) enum Kind {
    Seven,
    Rar4,
    Rar5,
    Tar,
    Ar,
    Deb,
    Cpio,
    Cab,
    Xar,
    Compress,
    Iso,
}

impl Kind {
    pub(crate) fn name(self) -> &'static str {
        match self {
            Self::Seven => "7z",
            Self::Rar4 => "rar4",
            Self::Rar5 => "rar5",
            Self::Tar => "tar",
            Self::Ar => "ar",
            Self::Deb => "deb",
            Self::Cpio => "cpio",
            Self::Cab => "cab",
            Self::Xar => "xar",
            Self::Compress => "compress",
            Self::Iso => "iso9660",
        }
    }

    pub(crate) fn entry_name(self) -> &'static str {
        match self {
            Self::Seven => "7z-entry",
            Self::Rar4 => "rar4-entry",
            Self::Rar5 => "rar5-entry",
            Self::Tar => "tar-entry",
            Self::Ar => "ar-entry",
            Self::Deb => "deb-entry",
            Self::Cpio => "cpio-entry",
            Self::Cab => "cab-entry",
            Self::Xar => "xar-entry",
            Self::Compress => "compress-data",
            Self::Iso => "iso-entry",
        }
    }
}

pub(crate) fn probe(
    file: &mut File,
    start: u64,
    end: u64,
    kind: Kind,
    budget: &mut Budget,
) -> Result<(Kind, Span), Problem> {
    let mut source = Source {
        file,
        start,
        length: end - start,
        budget,
    };
    let (kind, length) = match kind {
        Kind::Seven => (Kind::Seven, seven_span(&mut source)?),
        Kind::Rar4 | Kind::Rar5 => {
            let magic = source.read::<7>(0)?;
            match magic[6] {
                0 => (Kind::Rar4, rar4_span(&mut source)?),
                1 if source.read::<1>(7)? == [0] => (Kind::Rar5, rar5_span(&mut source)?),
                _ => return Err(invalid("invalid RAR archive signature")),
            }
        }
        Kind::Ar => records::ar(&mut source)?,
        Kind::Cpio => (Kind::Cpio, records::cpio(&mut source)?),
        Kind::Cab => (Kind::Cab, records::cab(&mut source)?),
        Kind::Xar => (Kind::Xar, xar::probe(&mut source)?),
        Kind::Iso => (Kind::Iso, iso::probe(&mut source)?),
        Kind::Compress => {
            let header = source.read::<3>(0)?;
            if !header.starts_with(COMPRESS)
                || !(9..=16).contains(&(header[2] & 31))
                || header[2] & 0x60 != 0
            {
                return Err(invalid("invalid Unix compress header"));
            }
            (Kind::Compress, source.length)
        }
        Kind::Tar | Kind::Deb => return Err(invalid("unexpected native archive probe kind")),
    };
    Ok((
        kind,
        Span {
            offset: start,
            length,
        },
    ))
}

struct Source<'a> {
    file: &'a mut File,
    start: u64,
    length: u64,
    budget: &'a mut Budget,
}

impl Source<'_> {
    fn read<const N: usize>(&mut self, pos: u64) -> Result<[u8; N], Problem> {
        let mut data = [0; N];
        self.fill(pos, &mut data)?;
        Ok(data)
    }

    fn end(&self, pos: u64, n: u64) -> Result<u64, Problem> {
        pos.checked_add(n)
            .filter(|&end| end <= self.length)
            .ok_or_else(|| invalid("archive range extends beyond input"))
    }

    fn fill(&mut self, pos: u64, bytes: &mut [u8]) -> Result<(), Problem> {
        self.budget.check_time()?;
        self.end(pos, bytes.len() as u64)?;
        self.budget.decoder_left = self
            .budget
            .decoder_left
            .checked_sub(bytes.len() as u64)
            .ok_or(Problem::Limited("decoder input byte budget"))?;
        read_at(self.file, self.start + pos, bytes)?;
        Ok(())
    }

    fn crc(&mut self, start: u64, end: u64) -> Result<u32, Problem> {
        let mut crc = crc32fast::Hasher::new();
        let mut bytes = [0; 8192];
        let mut pos = start;
        while pos < end {
            let size = (end - pos).min(bytes.len() as u64) as usize;
            self.fill(pos, &mut bytes[..size])?;
            crc.update(&bytes[..size]);
            pos += size as u64;
        }
        Ok(crc.finalize())
    }
}

fn seven_span(source: &mut Source<'_>) -> Result<u64, Problem> {
    let header = source.read::<32>(0)?;
    if &header[..6] != SEVEN || header[6] != 0 || crc32fast::hash(&header[12..]) != le32(&header, 8)
    {
        return Err(invalid("invalid 7z start header or CRC"));
    }
    let begin = source.end(32, u64::from_le_bytes(header[12..20].try_into().unwrap()))?;
    let end = source.end(
        begin,
        u64::from_le_bytes(header[20..28].try_into().unwrap()),
    )?;
    if source.crc(begin, end)? != le32(&header, 28) {
        return Err(invalid("7z next-header CRC mismatch"));
    }
    Ok(end)
}

fn rar4_span(source: &mut Source<'_>) -> Result<u64, Problem> {
    let mut next = 7;
    loop {
        source.budget.check_time()?;
        let header = source.read::<7>(next)?;
        let code = header[2];
        let flags = le16(&header, 3);
        let size = u64::from(le16(&header, 5));
        if size < 7 || (next == 7 && code != 0x73) {
            return Err(invalid("invalid RAR4 block header"));
        }
        let end = source.end(next, size)?;
        if source.crc(next + 2, end)? as u16 != le16(&header, 0) {
            return Err(invalid("RAR4 block header CRC mismatch"));
        }
        if code == 0x73 && flags & 0x81 != 0 || code == 0x7b && flags & 1 != 0 {
            return Err(Problem::Unsupported(
                "RAR4 multi-volume archive or encrypted headers".into(),
            ));
        }
        if code == 0x7b {
            return Ok(end);
        }
        let mut data = 0;
        if flags & 0x8000 != 0 {
            if size < 11 {
                return Err(invalid("short RAR4 data block"));
            }
            data = u64::from(u32::from_le_bytes(source.read::<4>(next + 7)?));
            if code == 0x74 && flags & 0x0100 != 0 {
                if size < 40 {
                    return Err(invalid("short RAR4 large file header"));
                }
                data |= u64::from(u32::from_le_bytes(source.read::<4>(next + 32)?)) << 32;
            }
        }
        next = source.end(end, data)?;
    }
}

fn rar5_span(source: &mut Source<'_>) -> Result<u64, Problem> {
    let mut next = 8;
    loop {
        source.budget.check_time()?;
        let crc = u32::from_le_bytes(source.read::<4>(next)?);
        let mut body = next + 4;
        let header_size = vint(source, &mut body, source.length)?;
        if !(2..=2 * 1024 * 1024).contains(&header_size) {
            return Err(invalid("invalid RAR5 header size"));
        }
        let end = source.end(body, header_size)?;
        if source.crc(next + 4, end)? != crc {
            return Err(invalid("RAR5 block header CRC mismatch"));
        }
        let code = vint(source, &mut body, end)?;
        let flags = vint(source, &mut body, end)?;
        let extra = if flags & 1 != 0 {
            vint(source, &mut body, end)?
        } else {
            0
        };
        let data = if flags & 2 != 0 {
            vint(source, &mut body, end)?
        } else {
            0
        };
        if extra > end - body || (next == 8 && !matches!(code, 1 | 4)) {
            return Err(invalid("invalid RAR5 block layout"));
        }
        if code == 4 || flags & 0x18 != 0 {
            return Err(Problem::Unsupported(
                "RAR5 multi-volume archive or encrypted headers".into(),
            ));
        }
        if matches!(code, 1 | 5) && vint(source, &mut body, end - extra)? & 1 != 0 {
            return Err(Problem::Unsupported("multi-volume RAR5 archive".into()));
        }
        if code == 5 {
            return Ok(end);
        }
        next = source.end(end, data)?;
    }
}

fn vint(source: &mut Source<'_>, pos: &mut u64, limit: u64) -> Result<u64, Problem> {
    let mut result = 0;
    for shift in (0..=63).step_by(7) {
        if *pos >= limit {
            break;
        }
        let [byte] = source.read::<1>(*pos)?;
        *pos += 1;
        if shift == 63 && byte > 1 {
            break;
        }
        result |= u64::from(byte & 127) << shift;
        if byte & 128 == 0 {
            return Ok(result);
        }
    }
    Err(invalid("invalid RAR5 variable integer"))
}

#[repr(C)]
struct Handle {
    opaque: [u8; 0],
}

#[repr(C)]
struct RawEntry {
    opaque: [u8; 0],
}

type ReadCallback = unsafe extern "C" fn(*mut Handle, *mut c_void, *mut *const c_void) -> isize;
type SeekCallback = unsafe extern "C" fn(*mut Handle, *mut c_void, i64, c_int) -> i64;
type SkipCallback = unsafe extern "C" fn(*mut Handle, *mut c_void, i64) -> i64;
type LifecycleCallback = unsafe extern "C" fn(*mut Handle, *mut c_void) -> c_int;

unsafe extern "C" {
    fn archive_read_new() -> *mut Handle;
    fn archive_read_free(handle: *mut Handle) -> c_int;
    fn archive_read_support_format_7zip(handle: *mut Handle) -> c_int;
    fn archive_read_support_format_rar(handle: *mut Handle) -> c_int;
    fn archive_read_support_format_rar5(handle: *mut Handle) -> c_int;
    fn archive_read_support_format_tar(handle: *mut Handle) -> c_int;
    fn archive_read_support_format_ar(handle: *mut Handle) -> c_int;
    fn archive_read_support_format_cpio(handle: *mut Handle) -> c_int;
    fn archive_read_support_format_cab(handle: *mut Handle) -> c_int;
    fn archive_read_support_format_xar(handle: *mut Handle) -> c_int;
    fn archive_read_support_format_iso9660(handle: *mut Handle) -> c_int;
    fn archive_read_support_filter_compress(handle: *mut Handle) -> c_int;
    fn archive_read_support_format_raw(handle: *mut Handle) -> c_int;
    fn archive_read_set_seek_callback(handle: *mut Handle, seek: SeekCallback) -> c_int;
    fn archive_read_open2(
        handle: *mut Handle,
        data: *mut c_void,
        open: Option<LifecycleCallback>,
        read: ReadCallback,
        skip: Option<SkipCallback>,
        close: Option<LifecycleCallback>,
    ) -> c_int;
    fn archive_read_next_header(handle: *mut Handle, entry: *mut *mut RawEntry) -> c_int;
    fn archive_read_data(handle: *mut Handle, dest: *mut c_void, len: usize) -> isize;
    fn archive_error_string(handle: *mut Handle) -> *const c_char;
    fn archive_entry_pathname(entry: *mut RawEntry) -> *const c_char;
    fn archive_entry_pathname_utf8(entry: *mut RawEntry) -> *const c_char;
    fn unpaxer_archive_entry_is_regular(entry: *mut RawEntry) -> c_int;
    fn archive_entry_is_encrypted(entry: *mut RawEntry) -> c_int;
    fn archive_entry_size(entry: *mut RawEntry) -> i64;
    fn archive_entry_size_is_set(entry: *mut RawEntry) -> c_int;
    fn archive_entry_symlink_utf8(entry: *mut RawEntry) -> *const c_char;
    fn archive_entry_symlink(entry: *mut RawEntry) -> *const c_char;
    fn archive_entry_hardlink_utf8(entry: *mut RawEntry) -> *const c_char;
    fn archive_entry_hardlink(entry: *mut RawEntry) -> *const c_char;
}

pub(crate) struct ArchiveInput<'a> {
    file: &'a mut File,
    span: Span,
    position: u64,
    needs_seek: bool,
    remaining: u64,
    started: Instant,
    duration: Duration,
    buffer: Vec<u8>,
    failure: Option<Problem>,
}

impl<'a> ArchiveInput<'a> {
    pub(crate) fn new(file: &'a mut File, span: Span, budget: &Budget) -> Self {
        Self {
            file,
            span,
            position: 0,
            needs_seek: true,
            remaining: budget.decoder_left,
            started: budget.started,
            duration: budget.duration,
            buffer: vec![0; READ_BLOCK],
            failure: None,
        }
    }

    pub(crate) fn remaining(&self) -> u64 {
        self.remaining
    }

    pub(crate) fn reader(&mut self, kind: Kind) -> Result<Reader<'_, 'a>, Problem> {
        Reader::open(self, kind)
    }

    fn check_time(&self) -> Result<(), Problem> {
        if self.started.elapsed() >= self.duration {
            return Err(Problem::Limited("time budget"));
        }
        Ok(())
    }

    fn read(&mut self) -> Result<usize, Problem> {
        self.check_time()?;
        let unread = self.span.length - self.position;
        if unread == 0 {
            return Ok(0);
        }
        let length = unread.min(self.remaining).min(self.buffer.len() as u64) as usize;
        if length == 0 {
            return Err(Problem::Limited("decoder input byte budget"));
        }
        if self.needs_seek {
            self.file
                .seek(SeekFrom::Start(self.span.offset + self.position))?;
            self.needs_seek = false;
        }
        self.file.read_exact(&mut self.buffer[..length])?;
        self.position += length as u64;
        self.remaining -= length as u64;
        Ok(length)
    }
}

unsafe extern "C" fn read_block(
    _: *mut Handle,
    data: *mut c_void,
    output: *mut *const c_void,
) -> isize {
    let source = unsafe { &mut *data.cast::<ArchiveInput<'_>>() };
    unsafe { *output = ptr::null() };
    if source.failure.is_some() {
        return -1;
    }
    match source.read() {
        Ok(length) => {
            unsafe { *output = source.buffer.as_ptr().cast() };
            length as isize
        }
        Err(error) => {
            source.failure = Some(error);
            -1
        }
    }
}

unsafe extern "C" fn seek_block(
    _: *mut Handle,
    data: *mut c_void,
    offset: i64,
    whence: c_int,
) -> i64 {
    let source = unsafe { &mut *data.cast::<ArchiveInput<'_>>() };
    if source.failure.is_some() {
        return ARCHIVE_FATAL;
    }
    if let Err(error) = source.check_time() {
        source.failure = Some(error);
        return ARCHIVE_FATAL;
    }
    let base = match whence {
        0 => 0,
        1 => source.position,
        2 => source.span.length,
        _ => return ARCHIVE_FAILED,
    };
    match base
        .checked_add_signed(offset)
        .filter(|&position| position <= source.span.length)
        .and_then(|position| i64::try_from(position).ok())
    {
        Some(position) => {
            source.needs_seek |= position as u64 != source.position;
            source.position = position as u64;
            position
        }
        _ => ARCHIVE_FAILED,
    }
}

pub(crate) struct Reader<'source, 'file> {
    handle: NonNull<Handle>,
    source: NonNull<ArchiveInput<'file>>,
    _input: PhantomData<&'source mut ArchiveInput<'file>>,
}

pub(crate) struct Entry {
    pub name: Option<String>,
    pub link_target: Option<String>,
    pub regular: bool,
    pub encrypted: bool,
    pub size: Option<u64>,
    pub warning: Option<String>,
}

impl<'source, 'file> Reader<'source, 'file> {
    fn open(input: &'source mut ArchiveInput<'file>, kind: Kind) -> Result<Self, Problem> {
        let handle = NonNull::new(unsafe { archive_read_new() })
            .ok_or(Problem::Limited("native archive decoder allocation"))?;
        let mut reader = Self {
            handle,
            source: NonNull::from(input),
            _input: PhantomData,
        };
        let handle = reader.handle.as_ptr();
        let selection = unsafe {
            match kind {
                Kind::Seven => archive_read_support_format_7zip(handle),
                Kind::Rar4 => archive_read_support_format_rar(handle),
                Kind::Rar5 => archive_read_support_format_rar5(handle),
                Kind::Tar => archive_read_support_format_tar(handle),
                Kind::Ar | Kind::Deb => archive_read_support_format_ar(handle),
                Kind::Cpio => archive_read_support_format_cpio(handle),
                Kind::Cab => archive_read_support_format_cab(handle),
                Kind::Xar => archive_read_support_format_xar(handle),
                Kind::Iso => archive_read_support_format_iso9660(handle),
                Kind::Compress => {
                    let filter = archive_read_support_filter_compress(handle);
                    if filter == 0 {
                        archive_read_support_format_raw(handle)
                    } else {
                        filter
                    }
                }
            }
        };
        if selection != 0 {
            return Err(Problem::Unsupported(format!(
                "libarchive backend for {}",
                kind.name()
            )));
        }
        if unsafe { archive_read_set_seek_callback(handle, seek_block) } != 0 {
            return Err(reader.error());
        }
        let status = with_utf8_locale(|| unsafe {
            archive_read_open2(
                handle,
                reader.source.as_ptr().cast(),
                None,
                read_block,
                None,
                None,
            )
        });
        reader.check_input()?;
        if status != 0 {
            return Err(reader.error());
        }
        Ok(reader)
    }

    pub(crate) fn next(&mut self) -> Result<Option<Entry>, Problem> {
        with_utf8_locale(|| self.next_entry())
    }

    fn next_entry(&mut self) -> Result<Option<Entry>, Problem> {
        let mut entry = ptr::null_mut();
        let status = unsafe { archive_read_next_header(self.handle.as_ptr(), &mut entry) };
        self.check_input()?;
        if status == 1 {
            return Ok(None);
        }
        let warning = if status == -20 && !entry.is_null() {
            match self.error() {
                Problem::Invalid(detail) if detail.starts_with("Pathname cannot be converted") => {
                    Some(detail)
                }
                error => return Err(error),
            }
        } else if status != 0 || entry.is_null() {
            return Err(self.error());
        } else {
            None
        };
        Ok(Some(unsafe {
            let mut name = archive_entry_pathname_utf8(entry);
            if name.is_null() {
                name = archive_entry_pathname(entry);
            }
            let mut link = archive_entry_symlink_utf8(entry);
            if link.is_null() {
                link = archive_entry_symlink(entry);
            }
            if link.is_null() {
                link = archive_entry_hardlink_utf8(entry);
            }
            if link.is_null() {
                link = archive_entry_hardlink(entry);
            }
            Entry {
                name: (!name.is_null())
                    .then(|| CStr::from_ptr(name).to_string_lossy().into_owned()),
                link_target: (!link.is_null())
                    .then(|| CStr::from_ptr(link).to_string_lossy().into_owned()),
                regular: link.is_null() && unpaxer_archive_entry_is_regular(entry) != 0,
                encrypted: archive_entry_is_encrypted(entry) > 0,
                size: (archive_entry_size_is_set(entry) != 0)
                    .then(|| u64::try_from(archive_entry_size(entry)).ok())
                    .flatten(),
                warning,
            }
        }))
    }

    pub(crate) fn read(&mut self, dest: &mut [u8]) -> Result<usize, Problem> {
        let size = unsafe {
            archive_read_data(self.handle.as_ptr(), dest.as_mut_ptr().cast(), dest.len())
        };
        self.check_input()?;
        usize::try_from(size).map_err(|_| self.error())
    }

    fn check_input(&mut self) -> Result<(), Problem> {
        let source = unsafe { self.source.as_mut() };
        if let Some(error) = source.failure.take() {
            return Err(error);
        }
        source.check_time()
    }

    fn error(&self) -> Problem {
        let message = unsafe { archive_error_string(self.handle.as_ptr()) };
        if message.is_null() {
            return invalid("native archive decoder rejected input");
        }
        let detail = unsafe { CStr::from_ptr(message) }
            .to_string_lossy()
            .into_owned();
        let reason = detail.to_ascii_lowercase();
        if reason.contains("encrypt")
            || reason.contains("passphrase")
            || reason.contains("unsupported")
        {
            Problem::Unsupported(detail)
        } else {
            invalid(detail)
        }
    }
}

#[cfg(any(target_os = "linux", target_os = "macos"))]
fn with_utf8_locale<T>(read: impl FnOnce() -> T) -> T {
    struct Locale {
        current: libc::locale_t,
        previous: libc::locale_t,
    }
    impl Drop for Locale {
        fn drop(&mut self) {
            unsafe {
                libc::uselocale(self.previous);
                libc::freelocale(self.current);
            }
        }
    }

    let name = if cfg!(target_os = "macos") {
        c"en_US.UTF-8"
    } else {
        c"C.UTF-8"
    };
    let current = unsafe { libc::newlocale(libc::LC_CTYPE_MASK, name.as_ptr(), ptr::null_mut()) };
    if current.is_null() {
        return read();
    }
    let previous = unsafe { libc::uselocale(current) };
    if previous.is_null() {
        unsafe { libc::freelocale(current) };
        return read();
    }
    let _locale = Locale { current, previous };
    read()
}

#[cfg(not(any(target_os = "linux", target_os = "macos")))]
fn with_utf8_locale<T>(read: impl FnOnce() -> T) -> T {
    read()
}

impl Drop for Reader<'_, '_> {
    fn drop(&mut self) {
        unsafe {
            archive_read_free(self.handle.as_ptr());
        }
    }
}

pub(crate) fn archive_bytes(
    file: &mut File,
    span: Span,
    budget: &mut Budget,
) -> Result<Vec<u8>, Problem> {
    if span.length > MAX_BUFFERED_INPUT {
        return Err(Problem::Limited("native archive input size"));
    }
    let mut bytes = vec![0; span.length as usize];
    let mut source = Source {
        file,
        start: span.offset,
        length: span.length,
        budget,
    };
    for (index, chunk) in bytes.chunks_mut(64 * 1024).enumerate() {
        source.fill(index as u64 * 64 * 1024, chunk)?;
    }
    Ok(bytes)
}

#[cfg(test)]
mod tests {
    use std::io::Write;

    use super::*;

    #[test]
    fn archive_callbacks_bound_seeks_and_charge_repeated_reads() {
        let mut file = tempfile::tempfile().unwrap();
        file.write_all(b"prefixARCHIVEsuffix").unwrap();
        let mut input = ArchiveInput::new(
            &mut file,
            Span {
                offset: 6,
                length: 7,
            },
            &Budget {
                started: Instant::now(),
                duration: Duration::from_secs(60),
                decoder_left: 5,
                scan_left: 0,
                output_left: 0,
                candidates_left: 0,
                entries_left: 0,
            },
        );
        let context = NonNull::from(&mut input).as_ptr().cast();
        let mut bytes = ptr::null();
        unsafe {
            assert_eq!(seek_block(ptr::null_mut(), context, 1, 2), ARCHIVE_FAILED);
            assert_eq!(seek_block(ptr::null_mut(), context, -2, 2), 5);
            assert_eq!(read_block(ptr::null_mut(), context, &mut bytes), 2);
            assert_eq!(std::slice::from_raw_parts(bytes.cast::<u8>(), 2), b"VE");
            assert_eq!(read_block(ptr::null_mut(), context, &mut bytes), 0);
            assert_eq!(seek_block(ptr::null_mut(), context, 0, 0), 0);
            assert_eq!(read_block(ptr::null_mut(), context, &mut bytes), 3);
            assert_eq!(std::slice::from_raw_parts(bytes.cast::<u8>(), 3), b"ARC");
            assert_eq!(read_block(ptr::null_mut(), context, &mut bytes), -1);
        }
        assert!(matches!(
            input.failure,
            Some(Problem::Limited("decoder input byte budget"))
        ));
        assert_eq!(input.remaining(), 0);
    }
}
