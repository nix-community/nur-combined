use crate::{Budget, Problem, invalid};

#[derive(Clone, Copy)]
pub(crate) struct Method {
    pub name: &'static str,
    family: Family,
    word_bytes: usize,
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum Family {
    B,
    D,
    E,
}

impl Method {
    pub fn from_code(code: u8) -> Option<Self> {
        let (name, family) = match code {
            2..=4 => ("NRV2B", Family::B),
            5..=7 => ("NRV2D", Family::D),
            8..=10 => ("NRV2E", Family::E),
            _ => return None,
        };
        Some(Self {
            name,
            family,
            word_bytes: [4, 1, 2][usize::from((code - 2) % 3)],
        })
    }
}

struct Input<'a> {
    bytes: &'a [u8],
    position: usize,
    word: u32,
    bits: u8,
    word_bytes: usize,
}

impl Input<'_> {
    fn bit(&mut self) -> Result<u32, Problem> {
        if self.bits == 0 {
            let end = self.position + self.word_bytes;
            let source = self.bytes.get(self.position..end).ok_or_else(eof)?;
            let mut code = [0; 4];
            code[..source.len()].copy_from_slice(source);
            self.word = u32::from_le_bytes(code);
            self.bits = (self.word_bytes * 8) as u8;
            self.position = end;
        }
        self.bits -= 1;
        Ok(self.word >> self.bits & 1)
    }

    fn byte(&mut self) -> Result<u8, Problem> {
        let byte = *self.bytes.get(self.position).ok_or_else(eof)?;
        self.position += 1;
        Ok(byte)
    }

    fn offset_prefix(&mut self, family: Family) -> Result<u32, Problem> {
        let mut prefix = 1;
        loop {
            prefix = (prefix << 1) | self.bit()?;
            if prefix > 0x0100_0002 {
                return Err(invalid("invalid NRV distance prefix"));
            }
            if self.bit()? != 0 {
                return Ok(prefix);
            }
            if family != Family::B {
                prefix = ((prefix - 1) << 1) | self.bit()?;
            }
        }
    }

    fn variable_length(&mut self, base: usize, limit: usize) -> Result<usize, Problem> {
        let mut value = 1usize;
        loop {
            value = value * 2 + self.bit()? as usize;
            if value > limit {
                return Err(invalid("NRV match length exceeds the output bound"));
            }
            if self.bit()? != 0 {
                return Ok(value + base);
            }
        }
    }
}

fn eof() -> Problem {
    invalid("truncated NRV stream")
}

pub(crate) fn decode(
    bytes: &[u8],
    method: Method,
    limit: usize,
    budget: &mut Budget,
) -> Result<(Vec<u8>, usize), Problem> {
    let mut input = Input {
        bytes,
        position: 0,
        word: 0,
        bits: 0,
        word_bytes: method.word_bytes,
    };
    let mut output = Vec::new();
    let mut previous = 1;
    let mut next_time_check = 0;
    loop {
        if output.len() >= next_time_check {
            budget.check_time()?;
            next_time_check = output.len() + 16 * 1024;
        }
        if input.bit()? == 1 {
            let byte = input.byte()?;
            reserve_output(&mut output, 1, limit, budget)?;
            output.push(byte);
            continue;
        }

        let prefix = input.offset_prefix(method.family)?;
        let (distance, first_length_bit) = if prefix == 2 {
            let first = input.bit()?;
            (previous, first)
        } else {
            let code = (prefix - 3) * 256 + u32::from(input.byte()?);
            if code == u32::MAX {
                return Ok((output, input.position));
            }
            if method.family == Family::B {
                (code as usize + 1, input.bit()?)
            } else {
                ((code >> 1) as usize + 1, !code & 1)
            }
        };
        previous = distance;
        if distance > output.len() {
            return Err(invalid("NRV match references data before the output"));
        }

        let first = first_length_bit as usize;
        let length = if method.family == Family::E {
            if first != 0 {
                1 + input.bit()? as usize
            } else if input.bit()? != 0 {
                3 + input.bit()? as usize
            } else {
                input.variable_length(3, limit)?
            }
        } else {
            let length = first * 2 + input.bit()? as usize;
            if length == 0 {
                input.variable_length(2, limit)?
            } else {
                length
            }
        };
        let threshold = if method.family == Family::B {
            0xd00
        } else {
            0x500
        };
        let count = length + 1 + usize::from(distance > threshold);
        reserve_output(&mut output, count, limit, budget)?;
        let start = output.len();
        output.resize(start + count, 0);
        let first_copy = count.min(distance);
        output.copy_within(start - distance..start - distance + first_copy, start);
        let mut copied = first_copy;
        while copied < count {
            let length = copied.min(count - copied);
            output.copy_within(start..start + length, start + copied);
            copied += length;
        }
    }
}

fn reserve_output(
    output: &mut Vec<u8>,
    count: usize,
    limit: usize,
    budget: &mut Budget,
) -> Result<(), Problem> {
    if count > limit - output.len() {
        return Err(Problem::Limited("native NRV decoded block size"));
    }
    budget.output_left = budget
        .output_left
        .checked_sub(count as u64)
        .ok_or(Problem::Limited("decompressed byte budget"))?;
    output
        .try_reserve(count)
        .map_err(|_| Problem::Limited("native NRV decoder memory"))
}
