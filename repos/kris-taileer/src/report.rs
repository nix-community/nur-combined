use serde::Serialize;

#[derive(Clone, Copy, Debug, Serialize, PartialEq, Eq)]
pub struct Span {
    pub offset: u64,
    pub length: u64,
}

#[derive(Clone, Copy, Debug, Serialize, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum Status {
    Complete,
    Partial,
    Rejected,
    Unsupported,
    Limited,
    Heuristic,
}

#[derive(Debug, Serialize)]
pub struct Artifact {
    pub id: usize,
    pub path: Option<String>,
    pub sha256: Option<String>,
    pub size: u64,
    pub depth: usize,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub pe: Option<crate::PeImage>,
}

#[derive(Debug, Serialize)]
pub struct Repair {
    pub offset: u64,
    pub before_hex: String,
    pub after_hex: &'static str,
}

#[derive(Debug, Serialize)]
pub struct DecoderAttempt {
    pub decoder: &'static str,
    pub status: Status,
    pub detail: String,
}

#[derive(Debug, Serialize)]
pub struct JpegImage {
    pub width: u16,
    pub height: u16,
    pub scans: u64,
}

#[derive(Debug, Serialize)]
pub struct ImageInfo {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub width: Option<u32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub height: Option<u32>,
}

#[derive(Debug, Serialize, Clone, Copy)]
pub struct StegoInfo {
    pub method: &'static str,
    pub channels: &'static str,
    pub order: &'static str,
    pub bit_plane: u8,
    pub bits_per_sample: u8,
    pub lsb_first: bool,
    pub skip_bits: u8,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub derived_offset: Option<usize>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub derived_length: Option<usize>,
}

impl StegoInfo {
    pub(crate) fn new(
        method: &'static str,
        channels: &'static str,
        order: &'static str,
        bit_plane: u8,
        bits_per_sample: u8,
        lsb_first: bool,
    ) -> Self {
        Self {
            method,
            channels,
            order,
            bit_plane,
            bits_per_sample,
            lsb_first,
            skip_bits: 0,
            derived_offset: None,
            derived_length: None,
        }
    }
}

impl ImageInfo {
    pub(crate) fn new(dimensions: Option<(u32, u32)>) -> Self {
        Self {
            width: dimensions.map(|(width, _)| width),
            height: dimensions.map(|(_, height)| height),
        }
    }
}

#[derive(Debug, Serialize)]
pub struct Finding {
    pub source: usize,
    pub format: &'static str,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub profile: Option<&'static str>,
    pub offset: u64,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub span: Option<Span>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub link_target: Option<String>,
    pub status: Status,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub output: Option<usize>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub intermediate: Option<usize>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub container_offset: Option<u64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub repair: Option<Repair>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub upx_header: Option<crate::UpxHeader>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub upx_payload: Option<crate::UpxPayload>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub pe_fixups: Option<crate::PeFixups>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub wrp: Option<crate::WrpMetadata>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub jpeg: Option<JpegImage>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub image: Option<ImageInfo>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub stego: Option<StegoInfo>,
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub decoder_attempts: Vec<DecoderAttempt>,
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub evidence: Vec<&'static str>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub detail: Option<String>,
}

impl Finding {
    pub(crate) fn new(source: usize, format: &'static str, offset: u64) -> Self {
        Self {
            source,
            format,
            profile: None,
            offset,
            span: None,
            name: None,
            link_target: None,
            status: Status::Complete,
            output: None,
            intermediate: None,
            container_offset: None,
            repair: None,
            upx_header: None,
            upx_payload: None,
            pe_fixups: None,
            wrp: None,
            jpeg: None,
            image: None,
            stego: None,
            decoder_attempts: Vec::new(),
            evidence: Vec::new(),
            detail: None,
        }
    }
}

#[derive(Debug, Serialize)]
pub struct Report {
    pub schema_version: u32,
    pub engine_version: &'static str,
    pub limits: crate::Limits,
    pub options: crate::Options,
    #[serde(skip_serializing_if = "std::ops::Not::not")]
    pub stego_analysis: bool,
    pub artifacts: Vec<Artifact>,
    pub findings: Vec<Finding>,
    pub scanned_bytes: u64,
    pub decoder_input_bytes: u64,
    pub decoded_bytes: u64,
    pub pe_comparisons: Vec<PeComparison>,
}

#[derive(Debug, Serialize)]
pub struct PeComparison {
    pub source: usize,
    pub output: usize,
    pub source_size: u64,
    pub output_size: u64,
    pub size_delta: i128,
    pub packed_entry_rva: u32,
    pub unpacked_entry_rva: u32,
    pub packed_entry_file_offset: Option<u64>,
    pub unpacked_entry_file_offset: Option<u64>,
    pub packed_sections: Vec<String>,
    pub unpacked_sections: Vec<String>,
    pub source_sha256: Option<String>,
    pub output_sha256: Option<String>,
}

impl Report {
    pub(crate) fn compare_pe_outputs(&mut self) {
        self.pe_comparisons = self
            .findings
            .iter()
            .filter_map(|finding| {
                if !matches!(finding.format, "upx" | "upx-pe") || finding.status != Status::Complete
                {
                    return None;
                }
                let source = &self.artifacts[finding.source];
                let output = &self.artifacts[finding.output?];
                let before = source.pe.as_ref()?;
                let after = output.pe.as_ref()?;
                Some(PeComparison {
                    source: source.id,
                    output: output.id,
                    source_size: source.size,
                    output_size: output.size,
                    size_delta: i128::from(output.size) - i128::from(source.size),
                    packed_entry_rva: before.entry_rva,
                    unpacked_entry_rva: after.entry_rva,
                    packed_entry_file_offset: before.entry_file_offset,
                    unpacked_entry_file_offset: after.entry_file_offset,
                    packed_sections: before
                        .sections
                        .iter()
                        .map(|section| section.name.clone())
                        .collect(),
                    unpacked_sections: after
                        .sections
                        .iter()
                        .map(|section| section.name.clone())
                        .collect(),
                    source_sha256: source.sha256.clone(),
                    output_sha256: output.sha256.clone(),
                })
            })
            .collect();
    }
}
