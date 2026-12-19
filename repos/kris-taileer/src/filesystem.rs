use std::collections::BTreeMap;
use std::fs::File;
use std::io;

use crate::{
    Engine, Finding, NativeSelection, Problem, Span, Status, invalid, le32, read_at, sandbox,
};

#[derive(Clone, Copy, PartialEq, Eq)]
enum Kind {
    Ext,
    Ntfs,
    Exfat,
}

impl Kind {
    fn name(self) -> &'static str {
        match self {
            Self::Ext => "ext",
            Self::Ntfs => "ntfs",
            Self::Exfat => "exfat",
        }
    }
}

impl Engine<'_> {
    pub(crate) fn extract_filesystem(
        &mut self,
        id: usize,
        input: &mut File,
        region: Span,
        partition_table: Option<u64>,
    ) -> io::Result<()> {
        let Some((kind, extent)) = probe(input, region)? else {
            return self.extract_fat(id, input, region, partition_table);
        };
        let mut volume = Finding::new(id, kind.name(), region.offset);
        volume.container_offset = partition_table;
        let result = (|| {
            let span = Span {
                offset: region.offset,
                length: extent?,
            };
            volume.span = Some(span);
            volume
                .evidence
                .push("declared filesystem geometry checked within the source range");
            if self.report.options.native_only {
                return Err(Problem::Unsupported(
                    "filesystem extraction requires sandboxed Sleuth Kit".into(),
                ));
            }
            let image = sandbox::Input::stage(input, span, self.directory, &mut self.budget)?;
            let result = sandbox::run(
                &image,
                "fls",
                &["-i", "raw", "-f", kind.name(), "-ruF", "-m", "/", "/input"],
                4 * 1024 * 1024,
                self.directory,
                &mut self.budget,
            )?;
            Ok((image, result.warned, result.bytes()?))
        })();
        let (image, warned, manifest) = match result {
            Ok(result) => result,
            Err(error) => {
                volume.failed(error)?;
                self.report.findings.push(volume);
                return Ok(());
            }
        };
        if warned {
            volume.status = Status::Partial;
            volume.detail = Some("filesystem listing emitted diagnostics".into());
        }
        let entries: Vec<_> = manifest
            .split(|&byte| byte == b'\n')
            .filter(|line| !line.is_empty())
            .filter_map(|line| parse_entry(kind, line).transpose())
            .take(self.budget.entries_left.saturating_add(1))
            .collect();
        if kind != Kind::Ntfs
            && entries.len() >= 8
            && entries.len() <= self.budget.entries_left / 2
            && let Some(mut expected) = batch_entries(&entries, self.budget.output_left)
            && let Ok(bundle) =
                sandbox::recover_filesystem(&image, kind.name(), self.directory, &mut self.budget)
        {
            volume
                .evidence
                .push("allocated files recovered in one filesystem traversal");
            let parent = self.report.findings.len();
            self.read_sandboxed_bundle(
                id,
                volume,
                "filesystem-entry",
                bundle,
                NativeSelection::Listed(&mut expected),
            )?;
            if !expected.is_empty() && self.report.findings[parent].detail.is_none() {
                self.report.findings[parent].detail = Some(format!(
                    "{} listed files missing from the recovered file stream",
                    expected.len()
                ));
            }
            for item in entries.into_iter().flatten().filter(|item| item.size == 0) {
                let mut child = Finding::new(id, "filesystem-entry", region.offset);
                child.container_offset = Some(region.offset);
                child.name = Some(item.name.into_owned());
                match self
                    .budget
                    .charge_entry()
                    .and_then(|()| self.store_bytes(id, &[]))
                {
                    Ok(output) => {
                        child.output = Some(output);
                        child
                            .evidence
                            .push("allocated zero-length file confirmed by the filesystem listing");
                    }
                    Err(error) => {
                        child.failed(error)?;
                        self.report.findings[parent].status = Status::Partial;
                    }
                }
                self.report.findings.push(child);
            }
            return Ok(());
        }
        let parent = self.report.findings.len();
        self.report.findings.push(volume);
        for entry in entries {
            let mut child = Finding::new(id, "filesystem-entry", region.offset);
            child.container_offset = Some(region.offset);
            let result = (|| {
                self.budget.charge_entry()?;
                let entry = entry?;
                child.name = Some(entry.name.into_owned());
                let result = sandbox::run(
                    &image,
                    "icat",
                    &["-i", "raw", "-f", kind.name(), "/input", entry.inode],
                    entry.size.saturating_add(1),
                    self.directory,
                    &mut self.budget,
                )?;
                if result.length != entry.size {
                    return Err(invalid(
                        "filesystem file size differs from its directory record",
                    ));
                }
                child.output = Some(self.store(id, result.output(&self.budget)?)?);
                child
                    .evidence
                    .push("allocated regular file read by inode and size checked");
                Ok(())
            })();
            match result {
                Ok(()) => self.report.findings.push(child),
                Err(error) => {
                    let stop = matches!(error, Problem::Limited(_) | Problem::Unsupported(_));
                    child.failed(error)?;
                    self.report.findings[parent].status = Status::Partial;
                    self.report.findings.push(child);
                    if stop {
                        break;
                    }
                }
            }
        }
        Ok(())
    }
}

struct Entry<'a> {
    name: std::borrow::Cow<'a, str>,
    inode: &'a str,
    size: u64,
}

fn batch_entries(
    entries: &[Result<Entry<'_>, Problem>],
    output_left: u64,
) -> Option<BTreeMap<String, u64>> {
    let mut expected = BTreeMap::new();
    let mut total = 0u64;
    for entry in entries {
        let entry = entry.as_ref().ok()?;
        if entry.name.chars().any(char::is_control)
            || entry
                .name
                .split('/')
                .any(|part| matches!(part, "" | "." | ".."))
        {
            return None;
        }
        if entry.size == 0 {
            continue;
        }
        if expected
            .insert(entry.name.to_string(), entry.size)
            .is_some()
        {
            return None;
        }
        total = total.checked_add(entry.size)?;
    }
    let overhead = 64 * 1024 + 4096 * entries.len() as u64;
    (total < (output_left.saturating_sub(overhead) / 3).min(128 * 1024 * 1024)).then_some(expected)
}

fn parse_entry(kind: Kind, line: &[u8]) -> Result<Option<Entry<'_>>, Problem> {
    let mut fields = line.rsplitn(10, |&byte| byte == b'|');
    let [
        Some(_birth),
        Some(_change),
        Some(_access),
        Some(_modify),
        Some(size),
        Some(_group),
        Some(_owner),
        Some(mode),
        Some(inode),
        Some(name),
    ] = std::array::from_fn(|_| fields.next())
    else {
        return Err(invalid("invalid filesystem listing record"));
    };
    if !mode.starts_with(b"r/r") {
        return Ok(None);
    }
    let inode = std::str::from_utf8(inode).map_err(|_| invalid("non-ASCII inode identifier"))?;
    let mut numbers = inode.split('-').map(str::parse::<u64>);
    let number = numbers
        .next()
        .and_then(Result::ok)
        .ok_or_else(|| invalid("invalid inode number"))?;
    let name = name
        .strip_prefix(b"0|/")
        .ok_or_else(|| invalid("invalid filesystem entry path"))?;
    if kind == Kind::Ntfs {
        if number < 16 || name.starts_with(b"$Extend/") || numbers.next() != Some(Ok(128)) {
            return Ok(None);
        }
        if !matches!(numbers.next(), Some(Ok(_))) || numbers.next().is_some() {
            return Err(invalid("invalid NTFS data attribute identifier"));
        }
    } else if numbers.next().is_some() {
        return Err(invalid("invalid inode identifier"));
    }
    let size = std::str::from_utf8(size)
        .ok()
        .and_then(|value| value.parse().ok())
        .ok_or_else(|| invalid("invalid filesystem entry size"))?;
    Ok(Some(Entry {
        name: String::from_utf8_lossy(name),
        inode,
        size,
    }))
}

fn probe(input: &mut File, region: Span) -> io::Result<Option<(Kind, Result<u64, Problem>)>> {
    let mut boot = [0; 512];
    if region.length < boot.len() as u64 {
        return Ok(None);
    }
    read_at(input, region.offset, &mut boot)?;
    let selected = match &boot[3..11] {
        b"NTFS    " => Some((Kind::Ntfs, ntfs(&boot, region.length))),
        b"EXFAT   " => Some((Kind::Exfat, exfat(&boot, region.length))),
        _ => None,
    };
    if selected.is_some() || region.length < 2048 {
        return Ok(selected);
    }
    let mut superblock = [0; 1024];
    read_at(input, region.offset + 1024, &mut superblock)?;
    if superblock[0x38..0x3a] != *b"\x53\xef" {
        return Ok(None);
    }
    Ok(Some((Kind::Ext, ext(&superblock, region.length))))
}

fn ext(header: &[u8], available: u64) -> Result<u64, Problem> {
    let log = le32(header, 0x18);
    let mut count = u64::from(le32(header, 4));
    if le32(header, 0x60) & 0x80 != 0 {
        count |= u64::from(le32(header, 0x150)) << 32;
    }
    if log > 6
        || count == 0
        || le32(header, 0) == 0
        || le32(header, 0x20) == 0
        || le32(header, 0x28) == 0
    {
        return Err(invalid("invalid ext filesystem geometry"));
    }
    extent(count, 1024 << log, available)
}

fn ntfs(boot: &[u8; 512], available: u64) -> Result<u64, Problem> {
    let sector = u64::from(u16::from_le_bytes([boot[11], boot[12]]));
    let sectors = u64_at(boot, 40);
    let cluster = match boot[13] {
        n @ 1..=128 if n.is_power_of_two() => u64::from(n),
        n @ 240..=249 => 1 << (256 - u16::from(n)),
        _ => return Err(invalid("invalid NTFS cluster geometry")),
    };
    if !matches!(sector, 512 | 1024 | 2048 | 4096)
        || boot[510..] != *b"\x55\xaa"
        || sectors < cluster
        || [u64_at(boot, 48), u64_at(boot, 56)]
            .iter()
            .any(|&position| position >= sectors / cluster)
    {
        return Err(invalid("invalid NTFS boot geometry"));
    }
    let sectors = sectors
        .checked_add(1)
        .ok_or_else(|| invalid("NTFS sector count overflow"))?;
    extent(sectors, sector, available)
}

fn exfat(boot: &[u8; 512], available: u64) -> Result<u64, Problem> {
    let shift = boot[108];
    let cluster_shift = boot[109];
    let sectors = u64_at(boot, 72);
    let fat_start = u64::from(le32(boot, 80));
    let fat_length = u64::from(le32(boot, 84));
    let clusters_start = u64::from(le32(boot, 88));
    let clusters = u64::from(le32(boot, 92));
    let root = u64::from(le32(boot, 96));
    let fats = u64::from(boot[110]);
    if !matches!(shift, 9..=12)
        || cluster_shift > 25 - shift
        || boot[510..] != *b"\x55\xaa"
        || boot[11..64].iter().any(|&byte| byte != 0)
        || boot[105] != 1
        || !matches!(fats, 1 | 2)
        || clusters == 0
        || root < 2
        || root > clusters + 1
        || fat_start < 24
        || fat_length * (1 << shift) < (clusters + 2) * 4
        || fat_start + fat_length * fats > clusters_start
        || clusters_start + (clusters << cluster_shift) > sectors
    {
        return Err(invalid("invalid exFAT boot geometry"));
    }
    extent(sectors, 1 << shift, available)
}

fn extent(blocks: u64, block: u64, available: u64) -> Result<u64, Problem> {
    blocks
        .checked_mul(block)
        .filter(|&size| (1024..=available).contains(&size))
        .ok_or_else(|| invalid("declared filesystem exceeds its source range"))
}

fn u64_at(bytes: &[u8], index: usize) -> u64 {
    u64::from_le_bytes(bytes[index..index + 8].try_into().unwrap())
}
