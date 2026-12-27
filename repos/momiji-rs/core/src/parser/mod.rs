//! The SCSS parser: a character-level recursive-descent parser.
//!
//! SCSS is context-sensitive — a leading `:` can begin a declaration
//! value or a pseudo-class selector — so statements are disambiguated by
//! a bounded lookahead ([`Parser::classify`]) that finds whether a
//! top-level `{` (a rule) or `;`/`}` (a declaration) comes first.

use std::rc::Rc;

use crate::ast::{
    AtRuleStmt, BinOp, CallArg, Callable, ConfigEntry, Conjunction, CssCustomAtRuleStmt, CssCustomItem,
    CssCustomValue, CustomDecl, EachStmt, Expr, ForStmt, ForwardMember, ForwardStmt, FuncCall, IfBranch,
    IfClause, IfCond, ImportArg, ImportModifier, IncludeStmt, InterpAtRuleStmt, InterpFuncCall,
    KeyframesStmt, MediaFeature, MediaInParens, MediaQuery, MediaQueryList, MediaStmt, NsVarExpr, Param,
    ParamList, PropertySet, Rule, SrcLines, Stmt, Stylesheet, SupportsCondition, SupportsStmt, SupportsValue,
    Template, TplPiece, UnOp, UseStmt, VarDecl,
};
use crate::error::Error;
use crate::scanner::{Mark, Pos, Scanner};
use crate::selector::is_css_whitespace;
use crate::value::{named_color, Color, ListSep};

mod at_rules;
mod control_flow;
mod statements;
mod value;

enum NextKind {
    Rule,
    Declaration,
}

/// How [`Parser::parse_template_mode`] treats `/* */` (loud) and `//` (silent)
/// comments encountered while scanning a selector / prelude / property.
#[derive(Clone, Copy, PartialEq)]
enum CommentMode {
    /// Keep every comment verbatim in the literal (legacy behaviour: values
    /// and grammars that capture text exactly).
    Keep,
    /// Drop every comment, replacing it with a single space, at any nesting.
    /// dart-sass normalises selectors and structured grammars this way, so a
    /// comment behaves purely as whitespace (`a/**/b` → `a b`).
    Strip,
    /// Strip only *top-level* (outside `()`/`[]`) comments, replacing them with
    /// a single space; comments nested inside parentheses are kept verbatim.
    /// dart-sass parses `@supports` and `@-moz-document` preludes with a
    /// structured grammar that drops trivia comments between tokens while the
    /// parenthesised content is captured raw (`(a /**/ b)` is preserved).
    StripTopLevel,
    /// Unknown / interpolation-prelude directives (`@page`, `@font-face`,
    /// `@layer`, any unknown `@foo`, …): a `//` silent comment is dropped to
    /// end of line (it acts as whitespace); a `/* */` loud comment is *kept*
    /// verbatim. A leading comment is already removed by `skip_ws_inline`
    /// before the prelude template starts. Applied only at the top level;
    /// nested content is kept verbatim.
    UnknownPrelude,
    /// A declaration's property name: like `Strip`, except that ONE loud
    /// comment directly glued to the name (no whitespace between) joins it
    /// verbatim — dart `_declarationOrBuffer` appends `rawText(loudComment)`
    /// to the name buffer when `/*` immediately follows the identifier
    /// (issue_1422: `foo/*c*/: bar` keeps the comment, `foo /*c*/ : bar`
    /// drops it).
    DeclName,
}

enum MessageKind {
    Warn,
    Debug,
    Error,
}

/// `trim(piece)` as a new shared buffer, or `None` when the trim removed
/// nothing and the piece can be left alone. A literal's text is shared, so
/// copying it to say "unchanged" is pure waste.
fn trimmed_lit(piece: &Rc<str>, trim: fn(&str) -> &str) -> Option<Rc<str>> {
    let trimmed = trim(piece);
    (trimmed.len() != piece.len()).then(|| Rc::from(trimmed))
}

/// Trim leading/trailing whitespace from a parsed prelude template, dropping
/// any whitespace-only literals at the ends. Interior interpolation is kept.
fn trim_prelude(tpl: Template) -> Template {
    match tpl {
        Template::Lit(first) => {
            let trimmed = first.trim_matches(is_css_whitespace);
            if trimmed.is_empty() {
                Template::empty()
            } else if trimmed.len() == first.len() {
                Template::Lit(first)
            } else {
                Template::Lit(Rc::from(trimmed))
            }
        }
        Template::Parts(ps) => {
            if ps.is_empty() {
                return Template::Parts(ps);
            }
            let mut pieces = Vec::from(ps);
            if let Some(TplPiece::Lit(first)) = pieces.first_mut() {
                // A prelude written without leading padding — the usual one — has
                // nothing to trim, and keeps the buffer it was parsed into.
                if let Some(trimmed) = trimmed_lit(first, |s| s.trim_start_matches(is_css_whitespace)) {
                    *first = trimmed;
                }
                if first.is_empty() {
                    pieces.remove(0);
                }
            }
            if let Some(TplPiece::Lit(last)) = pieces.last_mut() {
                if let Some(trimmed) = trimmed_lit(last, |s| s.trim_end_matches(is_css_whitespace)) {
                    *last = trimmed;
                }
                if last.is_empty() {
                    pieces.pop();
                }
            }
            Template::from_pieces(pieces)
        }
    }
}

/// Whether a parsed media identifier template is exactly the plain keyword
/// `kw` (case-insensitively). Interpolation never matches a keyword.
fn media_ident_is(tpl: &Template, kw: &str) -> bool {
    match tpl.as_plain() {
        Some(s) => s.eq_ignore_ascii_case(kw),
        None => false,
    }
}

/// The plain (non-interpolated) text of a template, or `None` if it contains
/// any `#{…}` interpolation (dart-sass `Interpolation.asPlain`).
fn tpl_plain(tpl: &Template) -> Option<String> {
    tpl.plain_string()
}

/// If `tpl` is exactly one `#{…}` interpolation (no surrounding literal),
/// return its expression; otherwise `None`.
fn tpl_single_interp(tpl: Template) -> Option<Expr> {
    tpl.take_single_interp().ok()
}

/// Whether a `@supports` declaration name is a CSS custom property: an unquoted
/// identifier whose plain text begins with `--` (dart-sass
/// `SupportsDeclaration.isCustomProperty`).
fn expr_is_custom_property(name: &Expr) -> bool {
    match name {
        Expr::Ident(tpl) => match tpl.first_lit() {
            Some(s) => s.starts_with("--"),
            None => false,
        },
        _ => false,
    }
}

/// Whether two range comparison operators form a valid range: both must point
/// the same direction (`<`/`<=` then `<`/`<=`, or `>`/`>=` then `>`/`>=`), and
/// neither may be `=`.
fn range_ops_compatible(op1: &str, op2: &str) -> bool {
    let dir = |op: &str| match op {
        "<" | "<=" => Some(true),
        ">" | ">=" => Some(false),
        _ => None,
    };
    match (dir(op1), dir(op2)) {
        (Some(a), Some(b)) => a == b,
        _ => false,
    }
}

struct Parser {
    sc: Scanner,
    /// Interned unit names for numeric literals. A stylesheet spells a handful
    /// of distinct units — `px`, `rem`, `%`, and the empty one — hundreds of
    /// times each, and the AST hands its `Rc<str>` to every value the literal
    /// evaluates to, so one buffer per distinct name serves the whole file.
    /// Searched linearly: the list is a few entries long, never more.
    unit_names: Vec<Rc<str>>,
    /// Depth of enclosing `calc()`/math-function contexts. Inside one, `/`
    /// is always real division (never a slash separator) and `+`/`-` must be
    /// surrounded by whitespace.
    calc_depth: u32,
    /// Set by `parse_unicode_range` when a `?`-wildcard range token is
    /// immediately followed (no whitespace) by an identifier. dart-sass treats
    /// the wildcard as terminal and starts a new space-list element with an
    /// implicit separator (`U+A?BCDE` -> `U+A? BCDE`); `space_list` consumes
    /// the flag to continue without requiring whitespace.
    pending_unicode_split: bool,
    /// Depth of enclosing `{ … }` blocks. `@use`/`@forward` are only valid at
    /// the top level (depth 0); inside any block they are "This at-rule is not
    /// allowed here.".
    block_depth: u32,
    /// When set, `parse_template_mode` records each top-level `#{…}`
    /// interpolation's expression span (line, start col, col of `}`) here —
    /// used by rule selectors for the dual-span "error in interpolated
    /// output" diagnostic. Nested template parses (inside an interpolation's
    /// expression) suspend collection.
    collect_interp_spans: bool,
    interp_spans: Vec<(u32, u32, u32)>,
    /// Set once a top-level statement that is *not* a variable declaration,
    /// comment, `@charset`, `@use`, or `@forward` has been parsed. A later
    /// `@use`/`@forward` then errors ("@use rules must be written before any
    /// other rules.").
    seen_non_module_stmt: bool,
    /// Plain-CSS mode (a `.css` file loaded via `@use`/`@forward`). SassScript
    /// and Sass-only statements are rejected: this is the analogue of dart-sass's
    /// `CssParser`. Nesting is still parsed (CSS nesting is preserved in output);
    /// the difference is that Sass features become errors.
    plain_css: bool,
    /// Set once an interpolation body has been read in plain-CSS mode, where
    /// `#{…}` is an error wherever it stands. A backtracking attempt (the
    /// modern `if()` grammar) that read one therefore cannot be retried under
    /// another grammar — no grammar accepts that text — so it must propagate
    /// the error dart reports instead of the one the retry would raise.
    plain_css_interp: bool,
    /// Indented-syntax mode: the input is the position-preserving SCSS
    /// reconstruction of a `.sass` file (see `sass_parser`), and the few
    /// grammar liberties dart's `SassParser` takes over `ScssParser` apply —
    /// an `@import` URL may be an unquoted token.
    indented: bool,
    /// Dart Sass 2.x: outside a calculation `/` separates list elements
    /// instead of dividing.
    slash_lists: bool,
    /// Inside a block where a declaration may stand — a style rule, `@mixin`,
    /// an `@include` content block, or an unknown at-rule (dart's
    /// `_inStyleRule || _inUnknownAtRule || _inMixin || _inContentBlock`).
    /// A style rule there is parsed by dart's declaration-or-rule lookahead,
    /// which rewrites the whitespace after a leading identifier (see
    /// `Rule::squashed_lead_ws`).
    decl_context: bool,
    /// Reusable scratch stacks backing nested list/block/template parses.
    /// Growth always pauses the bump arena (see [`scratch_push`]), so doubling
    /// buffers stay on the system allocator and never leak abandoned slabs into
    /// the arena. Finishing a list calls `split_off(start).into_boxed_slice()`
    /// inside the active arena scope, allocating one exact-length slice via a
    /// single bulk copy. On error, truncating to the saved length restores
    /// the outer parse's entries for backtracking (e.g. `try_parse_modern_if`).
    /// Dropping discarded entries leaves their arena allocations in place
    /// until the compile scope resets the arena.
    stmt_scratch: Vec<Stmt>,
    expr_scratch: Vec<Expr>,
    map_scratch: Vec<(Expr, Expr)>,
    arg_scratch: Vec<CallArg>,
    param_scratch: Vec<Param>,
    tpl_scratch: Vec<TplPiece>,
    str_scratch: String,
}

/// Push onto a reusable parser scratch `Vec`, pausing the bump arena only on
/// reallocation so the scratch buffer stays on the system allocator.
#[inline]
fn scratch_push<T>(buf: &mut Vec<T>, val: T) {
    if buf.len() == buf.capacity() {
        scratch_grow_vec(buf, val);
    } else {
        buf.push(val);
    }
}

#[cold]
#[inline(never)]
fn scratch_grow_vec<T>(buf: &mut Vec<T>, val: T) {
    let _paused = crate::arena::pause();
    buf.push(val);
}

/// Push a `char` onto `Parser::str_scratch`, pausing the bump arena only on
/// reallocation.
#[inline]
fn scratch_push_char(buf: &mut String, c: char) {
    if buf.capacity() - buf.len() < c.len_utf8() {
        scratch_grow_char(buf, c);
    } else {
        buf.push(c);
    }
}

#[cold]
#[inline(never)]
fn scratch_grow_char(buf: &mut String, c: char) {
    let _paused = crate::arena::pause();
    buf.push(c);
}

/// Append `&str` onto `Parser::str_scratch`, pausing the bump arena only on
/// reallocation.
#[inline]
fn scratch_push_str(buf: &mut String, s: &str) {
    if buf.capacity() - buf.len() < s.len() {
        scratch_grow_str(buf, s);
    } else {
        buf.push_str(s);
    }
}

#[cold]
#[inline(never)]
fn scratch_grow_str(buf: &mut String, s: &str) {
    let _paused = crate::arena::pause();
    buf.push_str(s);
}

/// Finalize the elements pushed into `buf` since `start` into an exact-length
/// `Box<[T]>` in the active bump arena via one allocation and one bulk copy.
#[inline]
fn finish_scratch<T>(buf: &mut Vec<T>, start: usize) -> Box<[T]> {
    if buf.len() == start {
        Box::new([])
    } else {
        // `Vec::split_off` allocates with exact capacity `len - start` and bulk
        // copies, so `into_boxed_slice` performs zero reallocation.
        buf.split_off(start).into_boxed_slice()
    }
}

// Preserve the split_off bulk copy for ordinary blocks. Only a shared
// @include body needs a reference-counted slice with a separate header.
trait StatementList {
    fn take_from(buf: &mut Vec<Stmt>, start: usize) -> Self;
}

impl StatementList for Box<[Stmt]> {
    fn take_from(buf: &mut Vec<Stmt>, start: usize) -> Self {
        finish_scratch(buf, start)
    }
}

impl StatementList for Rc<[Stmt]> {
    fn take_from(buf: &mut Vec<Stmt>, start: usize) -> Self {
        buf.drain(start..).collect()
    }
}

/// Parse a complete stylesheet (SCSS). `slash_lists` selects the Dart Sass 2.x
/// reading of `/` (see [`Parser::slash_lists`]).
pub(crate) fn parse(src: &str, slash_lists: bool) -> Result<Stylesheet, Error> {
    parse_inner(src, false, false, slash_lists)
}

/// Parse a plain-CSS stylesheet (a loaded `.css` file): the same brace/semicolon
/// grammar, but Sass features are rejected.
pub(crate) fn parse_plain_css(src: &str, slash_lists: bool) -> Result<Stylesheet, Error> {
    parse_inner(src, true, false, slash_lists)
}

/// Parse the SCSS reconstruction of an indented-syntax (`.sass`) stylesheet.
pub(crate) fn parse_indented(src: &str, slash_lists: bool) -> Result<Stylesheet, Error> {
    parse_inner(src, false, true, slash_lists)
}

fn parse_inner(src: &str, plain_css: bool, indented: bool, slash_lists: bool) -> Result<Stylesheet, Error> {
    let mut p = Parser {
        sc: Scanner::new(src),
        unit_names: Vec::new(),
        calc_depth: 0,
        pending_unicode_split: false,
        block_depth: 0,
        collect_interp_spans: false,
        interp_spans: Vec::new(),
        seen_non_module_stmt: false,
        plain_css,
        plain_css_interp: false,
        indented,
        slash_lists,
        decl_context: false,
        stmt_scratch: Vec::new(),
        expr_scratch: Vec::new(),
        map_scratch: Vec::new(),
        arg_scratch: Vec::new(),
        param_scratch: Vec::new(),
        tpl_scratch: Vec::new(),
        str_scratch: String::new(),
    };
    let stmts = p.parse_statements(true)?;
    // A failed speculative parse can leave entries below the next scratch
    // mark without changing the CSS. Check for them after the outermost parse.
    debug_assert!(p.stmt_scratch.is_empty());
    debug_assert!(p.expr_scratch.is_empty());
    debug_assert!(p.map_scratch.is_empty());
    debug_assert!(p.arg_scratch.is_empty());
    debug_assert!(p.param_scratch.is_empty());
    debug_assert!(p.tpl_scratch.is_empty());
    debug_assert!(p.str_scratch.is_empty());
    Ok(Stylesheet { stmts })
}

fn is_ident_char(c: char) -> bool {
    // dart `isName`: any non-ASCII code point is a valid identifier char
    // (`$vär`, `föö` need no escaping).
    c.is_ascii_alphanumeric() || c == '-' || c == '_' || (c as u32) >= 0x80
}

/// Reject generic/unknown at-rules in a context that forbids them (function
/// bodies, nested property sets), recursing into control-flow bodies.
fn reject_at_rules_in(stmts: &[Stmt]) -> Result<(), Error> {
    for s in stmts {
        match s {
            Stmt::AtRule { .. } | Stmt::InterpAtRule { .. } => {
                return Err(Error::unpositioned("This at-rule is not allowed here."));
            }
            Stmt::If(branches) => {
                for b in branches.iter() {
                    reject_at_rules_in(&b.body)?;
                }
            }
            Stmt::For(f) => reject_at_rules_in(&f.body)?,
            Stmt::Each(e) => reject_at_rules_in(&e.body)?,
            Stmt::While { body, .. } => {
                reject_at_rules_in(body)?;
            }
            _ => {}
        }
    }
    Ok(())
}

/// Whether `name` is a global Sass function with no plain-CSS meaning, so a
/// `.css` file calling it is an error (the CSS color/math functions — `rgb`,
/// `hsl`, `grayscale`, `saturate`, `min`, `calc`, … — are deliberately absent,
/// since plain CSS preserves those verbatim).
fn is_sass_only_function(name: &str) -> bool {
    matches!(
        name,
        // list
        "index" | "nth" | "set-nth" | "join" | "append" | "zip" | "list-separator"
            | "is-bracketed" | "length"
            // map
            | "map-get" | "map-merge" | "map-remove" | "map-keys" | "map-values" | "map-has-key"
            // meta
            | "type-of" | "unit" | "unitless" | "comparable" | "inspect" | "keywords"
            | "feature-exists" | "variable-exists" | "global-variable-exists" | "function-exists"
            | "mixin-exists" | "content-exists" | "get-function" | "call" | "get-mixin"
            // string
            | "str-length" | "str-insert" | "str-index" | "str-slice" | "to-upper-case"
            | "to-lower-case" | "unique-id"
            // color (Sass-only adjusters / getters, not CSS functions)
            | "mix" | "adjust-hue" | "lighten" | "darken" | "desaturate" | "opacify"
            | "transparentize" | "fade-in" | "fade-out" | "scale-color" | "adjust-color"
            | "change-color" | "ie-hex-str"
            // selector
            | "selector-nest" | "selector-append" | "selector-replace" | "selector-unify"
            | "is-superselector" | "simple-selectors" | "selector-parse" | "selector-extend"
    )
}

/// Whether a top-level statement may legally appear *before* a `@use` rule.
/// dart-sass permits variable declarations, loud comments, `@charset`, `@use`,
/// and `@forward`; everything else means a following `@use` is too late.
fn stmt_allowed_before_use(stmt: &Stmt) -> bool {
    match stmt {
        Stmt::VarDecl(_) | Stmt::Comment(..) | Stmt::Use { .. } | Stmt::Forward { .. } => true,
        Stmt::AtRule(ar) => ar.name.eq_ignore_ascii_case("charset"),
        _ => false,
    }
}

/// Whether `c` may begin a CSS identifier *without* escaping: an ASCII letter,
/// `_`, or any non-ASCII code point (matches dart-sass `isNameStart`).
fn is_name_start_codepoint(c: char) -> bool {
    c.is_ascii_alphabetic() || c == '_' || (c as u32) >= 0x80
}

/// Whether `c` may appear in an identifier body without escaping (matches
/// dart-sass `isName`): a name-start char, an ASCII digit, or `-`.
fn is_name_codepoint(c: char) -> bool {
    is_name_start_codepoint(c) || c.is_ascii_digit() || c == '-'
}

// Dart Sass 1.109.0 (2026-12-25) keys source names by identifier
// spelling. Plain values keep private-use code points until serialization.
pub(crate) fn source_name(name: &str) -> std::borrow::Cow<'_, str> {
    if name.is_ascii() || !name.chars().any(|c| crate::value::is_private_use(c as u32)) {
        return std::borrow::Cow::Borrowed(name);
    }
    let mut out = String::with_capacity(name.len());
    for c in name.chars() {
        if crate::value::is_private_use(c as u32) {
            use std::fmt::Write;
            let _ = write!(out, "\\{:x} ", c as u32);
        } else {
            out.push(c);
        }
    }
    std::borrow::Cow::Owned(out)
}

/// The [`source_name`] key of a name that was written with escapes, given its
/// DECODED characters. This is dart-sass's `toCssIdentifier`: only a character
/// that could not stand unescaped where it is gets an escape, so a hyphen never
/// does (except as the whole name) and a digit does only at the start.
fn escaped_source_name(decoded: &str) -> String {
    if decoded == "-" {
        return "\\2d ".to_owned();
    }
    let mut out = String::with_capacity(decoded.len() + 4);
    for (i, c) in decoded.char_indices() {
        // `-` itself is one byte, so index 1 is "right after a leading hyphen".
        let at_start = i == 0 || (i == 1 && decoded.starts_with('-'));
        if c == '-' {
            out.push(c);
        } else {
            push_ident_escape(&mut out, c, at_start);
        }
    }
    match source_name(&out) {
        std::borrow::Cow::Owned(name) => name,
        std::borrow::Cow::Borrowed(_) => out,
    }
}

/// The key of a source name with `_` folded to `-`. A leading `_` can turn into
/// a hyphen that no longer stands unescaped: `$_1` is `$-\31 ` and `$_` is
/// `$\2d `, so those get the escape. Only a leading `_` does this; the string
/// `"-1"` names nothing (Dart Sass 1.109.0, 2026-12-26).
#[inline]
pub(crate) fn fold_underscores(name: &str) -> std::borrow::Cow<'_, str> {
    if name.contains('_') {
        std::borrow::Cow::Owned(folded_name(name))
    } else {
        std::borrow::Cow::Borrowed(name)
    }
}

/// The allocating half of [`fold_underscores`], out of line so that the
/// no-underscore case inlines into every lookup.
fn folded_name(name: &str) -> String {
    match name.as_bytes() {
        [b'_'] => "\\2d ".to_owned(),
        [b'_', digit @ b'0'..=b'9', ..] => format!("-\\{digit:x} {}", name[2..].replace('_', "-")),
        _ => name.replace('_', "-"),
    }
}

/// Whether a source name, as [`source_name`] spells it, is private to its
/// module. `\2d ` is the name `-`, the one private name that starts escaped.
///
/// A module listing asks this of every member, so it decides on the first byte.
#[inline]
pub(crate) fn is_private_name(name: &str) -> bool {
    match name.as_bytes().first() {
        Some(b'-' | b'_') => true,
        Some(b'\\') => name == "\\2d ",
        _ => false,
    }
}

/// [`source_name`] for an identifier scanned as a VALUE, whose escapes are
/// already in the value spelling. That spelling keeps an escaped leading hyphen
/// (`a: \-b` prints `\-b`), but a function or namespace named by it does not:
/// `\-b()` calls `-b` (Dart Sass 1.109.0, 2026-12-26).
pub(crate) fn source_name_of_value(spelling: &str) -> std::borrow::Cow<'_, str> {
    if !spelling.contains('\\') {
        return source_name(spelling);
    }
    let chars: Vec<char> = spelling.chars().collect();
    let (decoded, _) = decode_ident(&chars, 0);
    std::borrow::Cow::Owned(escaped_source_name(&decoded))
}

/// Append the canonical spelling of an *escaped* identifier code point to `out`,
/// matching dart-sass's `escape()`. `identifier_start` is true when this escape
/// is the first code point of the identifier (or the code point right after a
/// single leading `-`), in which case digits and `-` are escaped and only a
/// name-start char passes through literally.
fn push_ident_escape(out: &mut String, c: char, identifier_start: bool) {
    let cp = c as u32;
    let literal_ok = if identifier_start {
        is_name_start_codepoint(c)
    } else {
        is_name_codepoint(c)
    };
    if literal_ok {
        out.push(c);
    } else if cp <= 0x1F || cp == 0x7F || (identifier_start && c.is_ascii_digit()) {
        // Control characters (and a leading digit) serialize as a hex escape
        // with a trailing space, e.g. `\9 ` for a tab or `\30 ` for a leading 0.
        out.push('\\');
        out.push_str(&format!("{cp:x}"));
        out.push(' ');
    } else {
        // Other printable ASCII punctuation: a backslash followed by the literal
        // character (e.g. `\:`, `\@`, `\-`).
        out.push('\\');
        out.push(c);
    }
}

/// Classify a function name (the identifier immediately before a `(`) as a
/// "special" CSS function whose argument list must be preserved verbatim
/// rather than parsed as SassScript. Matching is case-insensitive and the
/// returned name is the dart-sass canonical (lower-cased) spelling that is
/// emitted.
///
/// `calc`, `element`, and `expression` are special with or without a single
/// vendor prefix (`-x-`). `type` is special only when *un*prefixed. `url`,
/// `var`, and `env` are handled separately (they have their own raw paths).
fn special_function_name(name: &str) -> Option<String> {
    let lower = name.to_ascii_lowercase();
    // Strip a single leading vendor prefix: `-<vendor>-`.
    let unprefixed = strip_vendor_prefix(&lower);
    match unprefixed {
        "calc" | "element" | "expression" => Some(lower),
        // `type` is special only with no vendor prefix.
        "type" if unprefixed == lower => Some(lower),
        _ => None,
    }
}

/// Strip a single leading `-<vendor>-` prefix from an already-lower-cased
/// identifier, returning the remainder. A vendor prefix is `-`, one or more
/// identifier characters, then `-` (e.g. `-webkit-`). If no such prefix is
/// present the whole string is returned unchanged.
fn strip_vendor_prefix(lower: &str) -> &str {
    let bytes = lower.as_bytes();
    if bytes.first() != Some(&b'-') {
        return lower;
    }
    // Find the second `-` after at least one inner character.
    if let Some(rel) = lower[1..].find('-') {
        if rel >= 1 {
            return &lower[1 + rel + 1..];
        }
    }
    lower
}

/// Decode the CSS identifier starting at `cs[i]`, resolving `\XXXXXX` hex and
/// `\c` literal escapes, and return it with the index just past its last
/// character. An empty name means there was no identifier there.
pub(crate) fn decode_ident(cs: &[char], mut i: usize) -> (String, usize) {
    let mut name = String::new();
    while let Some(&c) = cs.get(i) {
        if c == '\\' {
            i += 1;
            let mut hex = String::new();
            while hex.len() < 6 && cs.get(i).is_some_and(|c| c.is_ascii_hexdigit()) {
                hex.push(cs[i]);
                i += 1;
            }
            if hex.is_empty() {
                match cs.get(i) {
                    Some(&c) => {
                        name.push(c);
                        i += 1;
                    }
                    None => break,
                }
            } else {
                // One whitespace character may terminate a hex escape — dart's
                // `isWhitespace`, which is space, tab and the three CSS
                // newlines, NOT every Unicode space (a vertical tab ends the
                // identifier instead, as the parser reads it).
                if matches!(cs.get(i), Some(' ' | '\t' | '\n' | '\r' | '\u{c}')) {
                    i += 1;
                    if cs.get(i - 1) == Some(&'\r') && cs.get(i) == Some(&'\n') {
                        i += 1;
                    }
                }
                // A surrogate or out-of-range code point becomes the
                // replacement character, as `read_escape_char` resolves it —
                // stopping here instead would report the name's PREFIX
                // (`@import\D800` as `import`), and the line analysis would
                // then apply `@import`'s rules to a generic at-rule.
                let value = u32::from_str_radix(&hex, 16).unwrap_or(0xFFFD);
                name.push(if (0xD800..=0xDFFF).contains(&value) || value > 0x10FFFF {
                    '\u{FFFD}'
                } else {
                    char::from_u32(value).unwrap_or('\u{FFFD}')
                });
            }
            continue;
        }
        if is_ident_char(c) {
            name.push(c);
            i += 1;
            continue;
        }
        break;
    }
    (name, i)
}

/// Whether `name` is a `url(` function — `url` itself or any vendor-prefixed
/// `-x-url`, case-insensitively. dart-sass parses these with its special URL
/// grammar (a plain, unquoted URL is preserved verbatim and the call is
/// emitted as a bare `url(...)`).
pub(crate) fn is_url_function(name: &str) -> bool {
    let lower = name.to_ascii_lowercase();
    strip_vendor_prefix(&lower) == "url"
}

/// Whether `name` (the identifier immediately before a `:`) introduces an IE
/// `progid:` special function — `progid` itself or any vendor-prefixed
/// `-x-progid`, case-insensitively. dart-sass recognises a value-position
/// token of the form `[-vendor-]progid:Name(...)` and preserves its argument
/// list verbatim. The whole `[-vendor-]progid` prefix is lower-cased on emit
/// (the `Name` after the `:` keeps its original case).
fn is_progid_name(name: &str) -> bool {
    let lower = name.to_ascii_lowercase();
    strip_vendor_prefix(&lower) == "progid"
}

/// Validate a modern `if()` condition: an evaluated `sass()` may not coexist
/// in an `and`/`or` chain with an *unparenthesised* multi-token "arbitrary
/// substitution". Parenthesising the substitution shields it (a `sass()`
/// nested in parens is NOT shielded). Returns `(sass_anywhere, direct_multi)`
/// where `sass_anywhere` is true if any `sass()` exists in the subtree
/// (descending through parens), and `direct_multi` is true if an
/// unparenthesised multi-token raw exists at this boolean level.
fn validate_if_cond(cond: &IfCond) -> Result<(bool, bool), Error> {
    let (sass, multi) = match cond {
        IfCond::Sass(_) => (true, false),
        IfCond::Raw { multi, .. } => (false, *multi),
        IfCond::Not(inner) => validate_if_cond(inner)?,
        // A paren shields a multi-token substitution from the parent level,
        // but a `sass()` inside still propagates.
        IfCond::Paren(inner) => {
            let (s, _) = validate_if_cond(inner)?;
            (s, false)
        }
        IfCond::And(items) | IfCond::Or(items) => {
            let mut sass = false;
            let mut multi = false;
            for it in items {
                let (s, m) = validate_if_cond(it)?;
                sass |= s;
                multi |= m;
            }
            (sass, multi)
        }
    };
    if sass && multi {
        return Err(Error::unpositioned(
            "if() conditions with arbitrary substitutions may not contain sass() expressions.",
        ));
    }
    Ok((sass, multi))
}

/// Whether a quoted `@import` URL (parsed into template pieces) is a *plain
/// CSS* URL — one ending in `.css`, or beginning with a protocol/`//`. Such
/// URLs are emitted verbatim rather than inlined as Sass partials. Only the
/// leading/trailing literal text is inspected (interpolated URLs are dynamic
/// Sass paths and handled elsewhere).
fn import_url_is_css(tpl: &Template) -> bool {
    let head = tpl.first_lit().unwrap_or("");
    let tail = tpl.last_lit().unwrap_or("");
    tail.ends_with(".css")
        || head.starts_with("http://")
        || head.starts_with("https://")
        || head.starts_with("//")
}

/// Drop trailing whitespace-only literal pieces and trim the last literal.
/// Append a single literal character to a template, merging into a trailing
/// `Lit` piece when possible.
///
/// The merge is load-bearing, not an optimization: adjacent literals must stay
/// one piece, because [`import_url_is_css`] reads the first and last piece as
/// whole affixes, [`trim_prelude`] trims only the end pieces, and a template
/// that is a single literal is the one evaluation hands out without copying.
/// Rebuilding the piece is what an `Rc<str>` costs to extend, and this runs a
/// few times per `@import` that has modifiers at all — never in a loop.
fn push_lit(pieces: &mut Vec<TplPiece>, c: char) {
    if let Some(TplPiece::Lit(s)) = pieces.last_mut() {
        *s = Rc::from(format!("{s}{c}"));
    } else {
        pieces.push(TplPiece::Lit(c.to_string().into()));
    }
}

/// End the literal piece accumulated in `lit`, keeping its buffer for the next
/// one. A piece's text is shared from here on — a single-literal template hands
/// it straight to the string it evaluates to — so it is copied into its own
/// allocation exactly once, here.
fn take_lit(lit: &mut String) -> TplPiece {
    let piece = TplPiece::Lit(Rc::from(lit.as_str()));
    lit.clear();
    piece
}

/// Build a [`Template`] from an accumulated piece vector + trailing literal
/// buffer. When no interpolation was seen (`pieces` stayed empty), no `Vec`
/// allocation ever happens and `lit` turns directly into `Template::Lit`.
#[inline]
fn finish_template(mut pieces: Vec<TplPiece>, lit: String) -> Template {
    if pieces.is_empty() {
        return Template::lit(lit);
    }
    if !lit.is_empty() {
        pieces.push(TplPiece::Lit(Rc::from(lit)));
    }
    Template::from_pieces(pieces)
}

/// Whether `expr` is eligible to keep the deprecated `/` slash spelling.
/// dart-sass keeps the slash only between number literals (including a
/// unary-signed literal) and chains of such slash divisions; variables,
/// function calls, parentheses, and other operations force real division.
fn is_slash_operand(expr: &Expr) -> bool {
    match expr {
        Expr::Number(_, _) => true,
        // dart-sass also keeps the slash spelling when an operand is a
        // `calc()` (and the math-function family parsed as calculations):
        // `calc(1)/2` -> `1/2`, `calc(2px)/calc(4px)` -> `2px/4px`. The calc
        // operand folds to a number at eval time, so the slash repr is its
        // serialized value.
        Expr::Calc(_) => true,
        Expr::Div { slash, .. } => *slash,
        Expr::Unary {
            op: UnOp::Neg,
            operand,
        } => is_slash_operand(operand),
        _ => false,
    }
}

/// Whether `expr` is a bare quoted-string atom. dart-sass forms an implicit
/// space-separated list when a quoted string abuts an adjacent value atom with
/// no whitespace, so the space-list parser uses this to decide whether a
/// no-whitespace boundary continues the list (`"["'foo'"]"` -> a three-element
/// list) rather than ending it.
fn expr_is_quoted_string(expr: &Expr) -> bool {
    matches!(expr, Expr::QuotedString(_))
}

/// Strip a `-foo-` vendor prefix (a `-`, ASCII letters, then `-`). `--x`,
/// `-moz_x` (underscore), and an unprefixed name are returned unchanged.
fn unvendor(name: &str) -> &str {
    let bytes = name.as_bytes();
    if bytes.first() != Some(&b'-') || bytes.get(1) == Some(&b'-') {
        return name;
    }
    for (i, &c) in bytes.iter().enumerate().skip(1) {
        if c == b'-' {
            return &name[i + 1..];
        }
        if !c.is_ascii_alphabetic() {
            return name;
        }
    }
    name
}

/// Whether `name` is reserved and may not be a user `@function` name (dart-sass
/// "Invalid function name."). The SassScript operators and the raw-content CSS
/// functions `url`/`expression` match exactly (so `-a-and`, `AND`, `-a-url` are
/// allowed); `element` matches after stripping a vendor prefix; `type` matches
/// case-insensitively.
fn is_reserved_function_name(name: &str) -> bool {
    matches!(name, "and" | "or" | "not" | "url" | "expression")
        || unvendor(name) == "element"
        || name.eq_ignore_ascii_case("type")
}

/// Whether a property-name template begins, *literally*, with `--` (a custom
/// property). A name whose first piece is `#{…}` interpolation is not literal,
/// so `#{--b}` namespaces normally while a written `--b` is a custom property.
fn property_is_literal_custom(property: &Template) -> bool {
    match property.first_lit() {
        Some(s) => s.trim_start_matches(is_css_whitespace).starts_with("--"),
        None => false,
    }
}

/// Whether the span between a `property:` colon and the following `{` is empty
/// of any value — only whitespace and `/* */` / `//` comments. Such a span
/// makes `property: { … }` a bare nested property set (no leading value).
fn value_is_only_comments(span: &[char]) -> bool {
    let mut i = 0;
    while i < span.len() {
        let c = span[i];
        if is_css_whitespace(c) {
            i += 1;
        } else if c == '/' && span.get(i + 1) == Some(&'*') {
            i += 2;
            while i + 1 < span.len() && !(span[i] == '*' && span[i + 1] == '/') {
                i += 1;
            }
            i += 2;
        } else if c == '/' && span.get(i + 1) == Some(&'/') {
            while i < span.len() && span[i] != '\n' {
                i += 1;
            }
        } else {
            return false;
        }
    }
    true
}

impl Parser {
    /// Skip inline whitespace; report whether any was consumed.
    fn skip_ws_inline(&mut self) -> bool {
        let mut any = false;
        loop {
            match self.sc.peek() {
                Some(c) if is_css_whitespace(c) => {
                    self.sc.bump();
                    any = true;
                }
                // `/* ... */` loud and `// ...` silent comments act as
                // whitespace between value tokens (`c /* d */ e`, `c // d`).
                Some('/') if self.sc.peek_at(1) == Some('*') => {
                    self.sc.bump();
                    self.sc.bump();
                    while let Some(c) = self.sc.peek() {
                        if c == '*' && self.sc.peek_at(1) == Some('/') {
                            self.sc.bump();
                            self.sc.bump();
                            break;
                        }
                        self.sc.bump();
                    }
                    any = true;
                }
                // In plain CSS `//` is not a comment: each `/` is a value token
                // (`1///bar` round-trips), so it must not be skipped.
                Some('/') if self.sc.peek_at(1) == Some('/') && !self.plain_css => {
                    while let Some(c) = self.sc.peek() {
                        if c == '\n' {
                            break;
                        }
                        self.sc.bump();
                    }
                    any = true;
                }
                _ => break,
            }
        }
        any
    }

    /// Parse a `{ … }` statement block.
    fn parse_braced_body(&mut self) -> Result<Box<[Stmt]>, Error> {
        Ok(self.parse_braced_body_lines()?.0)
    }

    /// `parse_braced_body_lines` for a block where a declaration may stand.
    fn parse_decl_body_lines<B: StatementList>(&mut self) -> Result<(B, SrcLines), Error> {
        let saved = std::mem::replace(&mut self.decl_context, true);
        let body = self.parse_braced_body_lines();
        self.decl_context = saved;
        body
    }

    /// Parse a `{ … }` statement block, also reporting the `{`/`}` source
    /// lines (for the serializer's trailing-comment rule; `file` stays 0).
    fn parse_braced_body_lines<B: StatementList>(&mut self) -> Result<(B, SrcLines), Error> {
        self.skip_ws_inline();
        let brace_line = self.sc.position().line;
        if !self.sc.eat('{') {
            return Err(Error::at("expected \"{\".", self.sc.position()));
        }
        self.block_depth += 1;
        let body = self.parse_statements(false);
        self.block_depth -= 1;
        let body = body?;
        if !self.sc.eat('}') {
            return Err(Error::at("expected \"}\"", self.sc.position()));
        }
        let lines = SrcLines {
            file: 0,
            start: brace_line,
            end: self.sc.position().line,
            col: 0,
            start_col: 0,
            map_file: 0,
            map_line: 0,
        };
        Ok((body, lines))
    }

    /// Parse an interpolated template (selector or property name) up to,
    /// but not including, one of `stops` at bracket depth 0.
    fn parse_template(&mut self, stops: &[char]) -> Result<Template, Error> {
        self.parse_template_mode(stops, CommentMode::Keep)
    }

    /// Skip a `/* ... */` loud comment at the cursor without allocating.
    fn skip_loud_comment(&mut self) {
        self.sc.bump();
        self.sc.bump();
        loop {
            match self.sc.peek() {
                None => break,
                Some('*') if self.sc.peek_at(1) == Some('/') => {
                    self.sc.bump();
                    self.sc.bump();
                    break;
                }
                Some(_) => {
                    self.sc.bump();
                }
            }
        }
    }

    /// Consume the `/* ... */` loud comment at the cursor directly into
    /// `self.str_scratch` (including the surrounding `/*` and `*/`).
    fn consume_loud_comment_into_scratch(&mut self) {
        scratch_push_str(&mut self.str_scratch, "/*");
        self.sc.bump();
        self.sc.bump();
        loop {
            match self.sc.peek() {
                None => break,
                Some('*') if self.sc.peek_at(1) == Some('/') => {
                    self.sc.bump();
                    self.sc.bump();
                    scratch_push_str(&mut self.str_scratch, "*/");
                    break;
                }
                Some(c) => {
                    scratch_push_char(&mut self.str_scratch, c);
                    self.sc.bump();
                }
            }
        }
    }

    /// Flush any literal bytes accumulated in `self.str_scratch[str_start..]`
    /// onto `self.tpl_scratch` and truncate `str_scratch` back to `str_start`.
    #[inline]
    fn flush_str_to_tpl(&mut self, str_start: usize) {
        if self.str_scratch.len() > str_start {
            let piece = TplPiece::Lit(Rc::from(&self.str_scratch[str_start..]));
            self.str_scratch.truncate(str_start);
            scratch_push(&mut self.tpl_scratch, piece);
        }
    }

    /// Finalize a template built in `tpl_scratch[tpl_start..]` and
    /// `str_scratch[str_start..]`, restoring both scratch buffers to their
    /// marks. Plain literals allocate one exact `Rc<str>` and touch no slice.
    #[inline]
    fn finish_tpl_scratch(&mut self, tpl_start: usize, str_start: usize) -> Template {
        if self.tpl_scratch.len() == tpl_start {
            let s = &self.str_scratch[str_start..];
            let tpl = if s.is_empty() {
                Template::empty()
            } else {
                Template::Lit(Rc::from(s))
            };
            self.str_scratch.truncate(str_start);
            tpl
        } else {
            self.flush_str_to_tpl(str_start);
            Template::Parts(finish_scratch(&mut self.tpl_scratch, tpl_start))
        }
    }

    /// Consume the `/* ... */` loud comment at the cursor (the leading `/*`
    /// must already be confirmed by the caller) and return its inner text
    /// including the surrounding delimiters, i.e. the full `/* ... */`.
    fn consume_loud_comment(&mut self) -> String {
        let mut s = String::from("/*");
        self.sc.bump();
        self.sc.bump();
        loop {
            match self.sc.peek() {
                None => break,
                Some('*') if self.sc.peek_at(1) == Some('/') => {
                    self.sc.bump();
                    self.sc.bump();
                    s.push_str("*/");
                    break;
                }
                Some(c) => {
                    s.push(c);
                    self.sc.bump();
                }
            }
        }
        s
    }

    /// Consume the `// ...` silent comment at the cursor up to (but not
    /// including) the newline; the leading `//` must already be confirmed.
    fn consume_silent_comment(&mut self) {
        while let Some(c) = self.sc.peek() {
            if c == '\n' {
                break;
            }
            self.sc.bump();
        }
    }

    /// In plain-CSS mode, a `#{…}` interpolation is an error. dart-sass raises
    /// it at the END of `singleInterpolation`, once the body has parsed and the
    /// `}` is consumed, so a malformed expression inside reports itself first
    /// (`#{$x}` is "Sass variables aren't allowed in plain CSS", `#{ }` is
    /// "Expected expression") and the caret spans the whole `#{…}`. `mark` must
    /// be the cursor as it stood at the `#`.
    fn reject_plain_css_interp(&self, mark: Mark) -> Result<(), Error> {
        if self.plain_css {
            return Err(Error::at("Interpolation isn't allowed in plain CSS.", mark.pos())
                .with_length(self.sc.byte_len_from(mark)));
        }
        Ok(())
    }

    /// Parse the expression inside a `#{ … }` (cursor just past the `{`).
    ///
    /// Interpolation is a full SassScript context even when it sits inside a
    /// calculation: dart-sass evaluates `#{-$x}` in `calc(#{-$x} - 1px)` as an
    /// ordinary expression and splices the resulting text into the calc. So
    /// the calc-only grammar restrictions (no `-$x`, no `- 1px`, no `/`
    /// division) must not leak into the interpolated expression — suspend
    /// `calc_depth` for its duration.
    pub(super) fn parse_interp_value(&mut self) -> Result<Expr, Error> {
        self.plain_css_interp |= self.plain_css;
        let saved = std::mem::replace(&mut self.calc_depth, 0);
        let e = self.parse_value();
        self.calc_depth = saved;
        e
    }

    fn parse_template_mode(&mut self, stops: &[char], comments: CommentMode) -> Result<Template, Error> {
        let tpl_start = self.tpl_scratch.len();
        let str_start = self.str_scratch.len();
        let res = self.parse_template_mode_into(stops, comments, tpl_start, str_start);
        match res {
            Ok(()) => Ok(self.finish_tpl_scratch(tpl_start, str_start)),
            Err(e) => {
                self.str_scratch.truncate(str_start);
                self.tpl_scratch.truncate(tpl_start);
                Err(e)
            }
        }
    }

    fn parse_template_mode_into(
        &mut self,
        stops: &[char],
        comments: CommentMode,
        tpl_start: usize,
        str_start: usize,
    ) -> Result<(), Error> {
        let mut paren = 0i32;
        let mut bracket = 0i32;
        // Whether a glued loud comment already joined a DeclName template
        // (dart appends at most ONE `rawText(loudComment)` to the name).
        let mut glued = false;
        while let Some(c) = self.sc.peek() {
            // A CSS escape makes the next character literal identifier text:
            // an escaped stop char (`.govuk-\!-font-size-19`) is part of the
            // selector, never a boundary (dart consumes `\X` in identifiers).
            // A NEWLINE is not a character it can escape — dart's `escape()`
            // fails there, so `.a,\` + `.b` is an error rather than a selector
            // containing an escaped line break.
            if c == '\\' {
                if matches!(self.sc.peek_at(1), Some('\n' | '\r' | '\u{c}')) {
                    self.sc.bump();
                    return Err(Error::at("Expected escape sequence.", self.sc.position()));
                }
                scratch_push_char(&mut self.str_scratch, c);
                self.sc.bump();
                if let Some(n) = self.sc.bump() {
                    scratch_push_char(&mut self.str_scratch, n);
                }
                continue;
            }
            if paren == 0 && bracket == 0 && stops.contains(&c) {
                break;
            }
            // Comment handling depends on the mode and nesting depth.
            if c == '/' && comments != CommentMode::Keep {
                let top = paren == 0 && bracket == 0;
                let strip_here = match comments {
                    CommentMode::Strip | CommentMode::DeclName => true,
                    CommentMode::StripTopLevel | CommentMode::UnknownPrelude => top,
                    CommentMode::Keep => false,
                };
                if strip_here {
                    match self.sc.peek_at(1) {
                        Some('*') => {
                            // A loud comment is kept verbatim for unknown
                            // preludes (dart-sass preserves it) and when glued
                            // directly to a declaration name (issue_1422);
                            // otherwise it collapses to whitespace.
                            let glue_to_name = comments == CommentMode::DeclName
                                && !glued
                                && self.str_scratch[str_start..]
                                    .chars()
                                    .last()
                                    .map_or(self.tpl_scratch.len() > tpl_start, |p| !is_css_whitespace(p));
                            if comments == CommentMode::UnknownPrelude || glue_to_name {
                                self.consume_loud_comment_into_scratch();
                                glued = true;
                            } else {
                                self.skip_loud_comment();
                                scratch_push_char(&mut self.str_scratch, ' ');
                            }
                            continue;
                        }
                        Some('/') => {
                            // A silent comment always acts as whitespace. For
                            // unknown preludes nothing is inserted (the trailing
                            // newline left in the source provides the gap and
                            // edges are trimmed); otherwise a single space.
                            self.consume_silent_comment();
                            if comments != CommentMode::UnknownPrelude {
                                scratch_push_char(&mut self.str_scratch, ' ');
                            }
                            continue;
                        }
                        _ => {}
                    }
                }
            }
            // For unknown at-rule preludes dart collapses a whitespace run
            // WITHOUT a newline to one space and keeps a run WITH one from
            // its first newline (`@asdf a  b` → `a b`; `c \n   d` →
            // `c\n   d`). Comments terminate a run, so `foo //\n  bar`
            // keeps foo's trailing space AND the newline indent.
            if comments == CommentMode::UnknownPrelude && is_css_whitespace(c) {
                let mut seen_nl = false;
                while matches!(self.sc.peek(), Some(w) if is_css_whitespace(w)) {
                    if let Some(w) = self.sc.bump() {
                        if w == '\n' {
                            seen_nl = true;
                        }
                        if seen_nl {
                            scratch_push_char(&mut self.str_scratch, w);
                        }
                    }
                }
                if !seen_nl {
                    scratch_push_char(&mut self.str_scratch, ' ');
                }
                continue;
            }
            match c {
                '#' if self.sc.peek_at(1) == Some('{') => {
                    let interp_mark = self.sc.mark();
                    self.flush_str_to_tpl(str_start);
                    self.sc.bump();
                    self.sc.bump();
                    // Record the expression span for a rule selector's
                    // dual-span diagnostic; nested template parses inside the
                    // expression suspend collection.
                    let span_start = self.sc.position();
                    let collect = std::mem::replace(&mut self.collect_interp_spans, false);
                    let e = self.parse_value()?;
                    self.skip_ws_inline();
                    self.collect_interp_spans = collect;
                    if collect {
                        let end = self.sc.position();
                        self.interp_spans.push((span_start.line, span_start.col, end.col));
                    }
                    if !self.sc.eat('}') {
                        return Err(Error::at("expected \"}\"", self.sc.position()));
                    }
                    self.reject_plain_css_interp(interp_mark)?;
                    scratch_push(&mut self.tpl_scratch, TplPiece::Interp(Box::new(e)));
                }
                '"' | '\'' => {
                    // The quote characters are literal prelude text, but `#{…}`
                    // inside the string is still interpolation (dart-sass resolves
                    // `"foo#{x}baz"` in an at-rule prelude to `"foo<x>baz"`).
                    scratch_push_char(&mut self.str_scratch, c);
                    self.sc.bump();
                    while let Some(ch) = self.sc.peek() {
                        if ch == '\\' {
                            // A `\` before a newline is a CSS line continuation
                            // and the pair vanishes, as in any other string;
                            // copying it through left a raw line break in the
                            // selector text.
                            if matches!(self.sc.peek_at(1), Some('\n' | '\r' | '\u{c}')) {
                                self.sc.bump();
                                if self.sc.peek() == Some('\r') {
                                    self.sc.bump();
                                    self.sc.eat('\n');
                                } else {
                                    self.sc.bump();
                                }
                                continue;
                            }
                            scratch_push_char(&mut self.str_scratch, ch);
                            self.sc.bump();
                            if let Some(n) = self.sc.bump() {
                                scratch_push_char(&mut self.str_scratch, n);
                            }
                            continue;
                        }
                        if ch == '#' && self.sc.peek_at(1) == Some('{') {
                            let interp_mark = self.sc.mark();
                            self.flush_str_to_tpl(str_start);
                            self.sc.bump();
                            self.sc.bump();
                            let e = self.parse_value()?;
                            self.skip_ws_inline();
                            if !self.sc.eat('}') {
                                return Err(Error::at("expected \"}\"", self.sc.position()));
                            }
                            self.reject_plain_css_interp(interp_mark)?;
                            scratch_push(&mut self.tpl_scratch, TplPiece::Interp(Box::new(e)));
                            continue;
                        }
                        // An unescaped line break ends no string: dart's
                        // `_interpolatedString` fails on it as on EOF, where
                        // this passed it through into the selector.
                        if matches!(ch, '\n' | '\r' | '\u{c}') {
                            return Err(Error::at(format!("Expected {c}."), self.sc.position()));
                        }
                        scratch_push_char(&mut self.str_scratch, ch);
                        self.sc.bump();
                        if ch == c {
                            break;
                        }
                    }
                }
                '(' => {
                    paren += 1;
                    scratch_push_char(&mut self.str_scratch, c);
                    self.sc.bump();
                }
                ')' => {
                    paren -= 1;
                    scratch_push_char(&mut self.str_scratch, c);
                    self.sc.bump();
                }
                '[' => {
                    bracket += 1;
                    scratch_push_char(&mut self.str_scratch, c);
                    self.sc.bump();
                }
                ']' => {
                    bracket -= 1;
                    scratch_push_char(&mut self.str_scratch, c);
                    self.sc.bump();
                }
                _ => {
                    scratch_push_char(&mut self.str_scratch, c);
                    self.sc.bump();
                }
            }
        }
        Ok(())
    }

    /// Consume a CSS escape sequence and return the code point it stands for.
    /// The opening `\` must be the next character; it is consumed here. A
    /// backslash at end-of-input decodes to U+FFFD, matching dart-sass; a
    /// backslash before a NEWLINE is not an escape at all (dart's `escape()`
    /// fails there, and only its string reader drops the pair as a CSS line
    /// continuation before ever calling it). Errors on an out-of-range Unicode
    /// code point.
    fn consume_escape(&mut self) -> Result<char, Error> {
        self.sc.bump(); // the leading backslash
        match self.sc.peek() {
            // A line continuation is legal only inside a quoted string, and the
            // string reader consumes it before this is reached.
            Some('\n' | '\r' | '\u{c}') => Err(Error::at("Expected escape sequence.", self.sc.position())),
            Some(c) if c.is_ascii_hexdigit() => {
                let mut value: u32 = 0;
                let mut digits = 0;
                while digits < 6 {
                    match self.sc.peek() {
                        Some(h) if h.is_ascii_hexdigit() => {
                            value = value * 16 + h.to_digit(16).unwrap_or(0);
                            self.sc.bump();
                            digits += 1;
                        }
                        _ => break,
                    }
                }
                // A single trailing whitespace character terminates the escape
                // and is consumed — one CHARACTER, so the `\n` of a CRLF is
                // left behind and still separates tokens: dart reads
                // `b: \61` + CRLF + `b` as the two identifiers `a b`.
                if matches!(self.sc.peek(), Some(' ' | '\t' | '\n' | '\r' | '\u{c}')) {
                    self.sc.bump();
                }
                // Surrogate code points cannot be represented and become the
                // replacement char; NUL is kept (it serializes as `\0 `).
                Ok(char::from_u32(value).unwrap_or('\u{FFFD}'))
            }
            // Any other character escapes to itself literally.
            Some(c) => {
                self.sc.bump();
                Ok(c)
            }
            None => Ok('\u{FFFD}'),
        }
    }

    /// Scan a Sass name (decoding `\` escapes, optionally normalizing `_` to
    /// `-`) into `self.str_scratch` starting at `str_start`. Truncates on `Err`.
    ///
    /// The result is the lookup key of a variable, callable or namespace, so
    /// every spelling of one name has to produce the same text. An escape is
    /// therefore decoded first and the WHOLE name re-serialized afterwards:
    /// `$\-foo`, `$\2d foo` and `$-foo` are one variable (Dart Sass 1.109.0,
    /// 2026-12-26).
    fn scan_ident_to_scratch(&mut self, str_start: usize, normalize_underscores: bool) -> Result<(), Error> {
        let mut escaped = false;
        loop {
            match self.sc.peek() {
                Some(c) if is_ident_char(c) => {
                    self.sc.bump();
                    scratch_push_char(&mut self.str_scratch, c);
                }
                Some('\\') => match self.read_escape_char() {
                    Ok(c) => {
                        escaped = true;
                        scratch_push_char(&mut self.str_scratch, c);
                    }
                    Err(e) => {
                        self.str_scratch.truncate(str_start);
                        return Err(e);
                    }
                },
                _ => break,
            }
        }
        if self.str_scratch.len() == str_start {
            return Err(Error::at("expected an identifier", self.sc.position()));
        }
        if escaped {
            let _paused = crate::arena::pause();
            let name = escaped_source_name(&self.str_scratch[str_start..]);
            self.str_scratch.replace_range(str_start.., &name);
        } else if let std::borrow::Cow::Owned(name) = source_name(&self.str_scratch[str_start..]) {
            let _paused = crate::arena::pause();
            self.str_scratch.replace_range(str_start.., &name);
        }
        // An initial underscore is an ordinary name character, even when
        // escaped. Only fold it to a hyphen after deciding escape positions.
        if normalize_underscores && self.str_scratch[str_start..].contains('_') {
            let _paused = crate::arena::pause();
            let normalized = fold_underscores(&self.str_scratch[str_start..]).into_owned();
            self.str_scratch.replace_range(str_start.., &normalized);
        }
        Ok(())
    }

    /// Read a variable name (after `$`), normalizing `_` to `-` like dart's
    /// `variableName()` — `$a_b` and `$a-b` are the SAME variable. Function /
    /// mixin and CSS identifiers keep their spelling (normalization for those
    /// happens at definition/lookup, so plain-CSS output preserves `_`).
    fn read_variable_name(&mut self) -> Result<String, Error> {
        let start = self.str_scratch.len();
        self.scan_ident_to_scratch(start, true)?;
        let s = self.str_scratch[start..].to_owned();
        self.str_scratch.truncate(start);
        Ok(s)
    }

    /// Like [`Self::read_variable_name`], returning an exact-length `Box<str>`
    /// directly without an intermediate `String` or shrinking realloc.
    fn read_variable_name_boxed(&mut self) -> Result<Box<str>, Error> {
        let start = self.str_scratch.len();
        self.scan_ident_to_scratch(start, true)?;
        let s: Box<str> = self.str_scratch[start..].into();
        self.str_scratch.truncate(start);
        Ok(s)
    }

    fn read_ident_name(&mut self) -> Result<String, Error> {
        let start = self.str_scratch.len();
        self.scan_ident_to_scratch(start, false)?;
        let s = self.str_scratch[start..].to_owned();
        self.str_scratch.truncate(start);
        Ok(s)
    }

    /// Read a module namespace / forward prefix. dart-sass requires a real
    /// identifier here, so a digit-leading name (`@use "x" as 0`) is
    /// "Expected identifier." rather than a silently-accepted namespace.
    fn read_namespace_ident(&mut self) -> Result<String, Error> {
        if matches!(self.sc.peek(), Some(c) if c.is_ascii_digit()) {
            return Err(Error::at("Expected identifier.", self.sc.position()));
        }
        self.read_ident_name()
    }

    /// Decode a `\` escape inside an identifier (dart `escapeCharacter`):
    /// 1-6 hex digits (plus one optional trailing whitespace) become the
    /// code point — zero, surrogates, and out-of-range collapse to U+FFFD —
    /// and any other character is taken literally.
    fn read_escape_char(&mut self) -> Result<char, Error> {
        self.sc.bump(); // the backslash
        let first = match self.sc.peek() {
            // A form feed is a newline to dart (`isNewline`), so it is not a
            // character an escape can stand for either.
            None | Some('\n') | Some('\r') | Some('\u{c}') => {
                return Err(Error::at("Expected escape sequence.", self.sc.position()))
            }
            Some(c) => c,
        };
        if first.is_ascii_hexdigit() {
            let mut value: u32 = 0;
            for _ in 0..6 {
                match self.sc.peek() {
                    Some(c) if c.is_ascii_hexdigit() => {
                        value = (value << 4) + c.to_digit(16).unwrap();
                        self.sc.bump();
                    }
                    _ => break,
                }
            }
            // One optional whitespace terminator. A CRLF counts as ONE line
            // break here — `--x: \61` + CRLF + `b` is `ab` in dart, with no
            // line break left in the value.
            if matches!(self.sc.peek(), Some(' ' | '\t' | '\n' | '\r' | '\u{c}')) {
                let cr = self.sc.peek() == Some('\r');
                self.sc.bump();
                if cr {
                    self.sc.eat('\n');
                }
            }
            // The standalone \0 exception is handled by the expression
            // reader. Media types and units use the replacement character.
            if value == 0 || (0xD800..=0xDFFF).contains(&value) || value > 0x10FFFF {
                return Ok('\u{FFFD}');
            }
            Ok(char::from_u32(value).unwrap_or('\u{FFFD}'))
        } else {
            self.sc.bump();
            Ok(first)
        }
    }
}
