//! The parsed syntax tree.
//!
//! Selectors and property names are templates ([`TplPiece`]) because they
//! may contain `#{...}` interpolation that is only resolved at eval time.

use std::rc::Rc;

use crate::scanner::Pos;
use crate::value::{Color, ListSep};

/// A parsed stylesheet: an ordered list of top-level statements.
pub(crate) struct Stylesheet {
    pub stmts: Box<[Stmt]>,
}

/// 1-based source-line metadata for the serializer's trailing-comment rule
/// (dart `_isTrailingComment`). `file` is an evaluator-interned source id
/// (0 = unknown, never trailing).
#[derive(Clone, Copy, Default, PartialEq)]
pub(crate) struct SrcLines {
    pub file: u32,
    /// A comment's `/*` line; a block's opening-brace line.
    pub start: u32,
    /// The construct's last line (closing delimiter / end of value).
    pub end: u32,
    /// A comment's 1-based `/*` column (0 elsewhere): two comments with the
    /// same file/lines/column are span-identical CLONES (the same file
    /// imported twice), which dart's span-containment branch rejects as
    /// trailing — distinct same-line comments differ in column and still join.
    pub col: u32,
    /// The 0-based source COLUMN of the mapped token's start (a selector's
    /// first character, a declaration/at-rule keyword, a comment's `/*`), used
    /// ONLY by source-map generation — never by the serializer. Default 0 when
    /// unknown. Distinct from [`Self::col`], which is overloaded for the
    /// trailing-comment / custom-property-reindent heuristics; this field is a
    /// pure additive carrier and changes no CSS output.
    pub start_col: u32,
    /// Source-map-only OVERRIDE for the mapped source file id (0 = fall back to
    /// [`Self::file`]). A bubbled `@media`/`@at-root` wrapper re-uses the
    /// enclosing rule's selector position for its mapping while keeping
    /// `file`/`start`/`end` at 0 so the trailing-comment heuristic stays
    /// disabled (dart maps the duplicated parent selector to the ORIGINAL rule's
    /// span). Like [`Self::start_col`] this changes no CSS output.
    pub map_file: u32,
    /// Source-map-only OVERRIDE for the mapped 1-based source line (0 = fall
    /// back to [`Self::start`]). Set together with [`Self::map_file`] on a
    /// bubbled-selector wrapper; see that field.
    pub map_line: u32,
}

impl SrcLines {
    /// The 1-based source line a mapping for this construct points at:
    /// [`Self::map_line`] when set (a rule maps its selector's first line,
    /// which is not its brace line), else [`Self::start`].
    pub(crate) fn mapped_line(&self) -> u32 {
        if self.map_line != 0 {
            self.map_line
        } else {
            self.start
        }
    }
}

/// A statement, valid at the top level or inside a rule body.
pub(crate) enum Stmt {
    /// `$name: value [!default] [!global];`
    VarDecl(Box<VarDecl>),
    /// `selector { ... }`
    Rule(Rule),
    /// `property: value [!important];`
    ///
    /// Fields are stored inline rather than in a wrapper struct so `Stmt`'s
    /// discriminant shares their trailing padding, keeping `Stmt` at 80 bytes
    /// instead of 88.
    Decl {
        property: Template,
        value: Expr,
        important: bool,
        pos: Pos,
        /// 1-based line where the declaration's value ends (0 when unavailable),
        /// for the serializer's trailing-comment rule.
        end_line: u32,
        /// 1-based position where `value`'s text starts. For source maps dart
        /// wraps the serialized value in `forSpan(valueSpanForMap)`
        /// (serialize.dart:389), which defaults to the value expression's own
        /// span and becomes the *variable definition's* span when the value is
        /// a bare `$name` (evaluate.dart:1414 -> `_expressionNode`,
        /// evaluate.dart:4538).
        value_pos: Pos,
        /// Byte length of the expression for deferred CSS diagnostics.
        value_len: u16,
    },
    /// A nested property set: `property: [value] { children }`. The optional
    /// value is emitted as `property: value;` first, then each child
    /// declaration is namespaced as `property-<child>` and emitted in source
    /// order (dart-sass property-set / namespaced-declaration form).
    PropertySet(Box<PropertySet>),
    /// A custom-property declaration (`--name: value`) whose name *literally*
    /// begins with `--`. Its value is captured verbatim (a template) — only
    /// `#{…}` interpolation is resolved, never SassScript — matching dart-sass
    /// `_interpolatedDeclarationValue`.
    CustomDecl(CustomDecl),
    /// `@import "a", "b";` — each entry is either a Sass path to inline or a
    /// plain CSS import emitted verbatim.
    /// `@import <args>;` — `pos`/`length` span the rule up to its `;`
    /// (`@import "x"`, trailing whitespace included), the caret dart uses when
    /// the rule is misplaced.
    Import {
        args: Vec<ImportArg>,
        pos: Pos,
        length: usize,
    },
    /// `@use "<url>" [as <namespace>|as *] [with (...)];`. Built-in `sass:*`
    /// modules and user stylesheets are both supported: the namespace defaults
    /// to the final URL segment (or the part after `sass:`), `as ns` overrides
    /// it, and `as *` exposes the members unprefixed. `with (...)` overrides the
    /// loaded module's `!default` variables before it is evaluated.
    Use(Box<UseStmt>),
    /// `@forward "<url>" [as <prefix>-*] [show ...|hide ...] [with (...)];` —
    /// re-export another module's members from the current module.
    Forward(Box<ForwardStmt>),
    /// `/* ... */` loud comment (inner text, without the delimiters). The body
    /// is a template so `#{…}` interpolation is resolved at eval time. The
    /// [`SrcLines`] carry the comment's source lines (parser fills start/end,
    /// `file` stays 0 until the evaluator stamps it).
    Comment(Template, SrcLines),
    /// `@if`/`@else if`/`@else` — evaluated top to bottom, first match wins.
    If(Box<[IfBranch]>),
    /// `@for $i from A through|to B { … }`.
    For(Box<ForStmt>),
    /// `@each $v[, $k…] in <list> { … }`.
    Each(Box<EachStmt>),
    /// `@while <cond> { … }`.
    While { cond: Expr, body: Box<[Stmt]> },
    /// `@function name(params) { … @return … }`. Shared in an `Rc` so the
    /// definition survives in the environment after its source drops.
    FunctionDef(Rc<Callable>),
    /// `@return <expr>;`
    Return(Expr),
    /// `@mixin name(params) { … }`.
    MixinDef(Rc<Callable>),
    /// `@include name(args) [{ content }];`. `module` is the namespace of a
    /// `@include ns.mixin(...)` reference; `None` for an unqualified include.
    Include(Box<IncludeStmt>),
    /// `@content;` or `@content(args)` — runs the `@include`'s content block,
    /// passing any arguments to its `using (params)`.
    Content { args: Box<[CallArg]>, pos: Pos },
    /// A generic at-rule: `@name <prelude> { body }` or `@name <prelude>;`.
    /// `body == None` is the statement (`;`) form. Used for `@font-face`,
    /// `@page`, `@charset`, `@supports`, vendor `@foo`, and unknown
    /// directives alike.
    AtRule(Box<AtRuleStmt>),
    /// A generic at-rule whose NAME contains interpolation
    /// (`@#{"media"} … {}`): always treated as unknown — no Sass parse-time
    /// behavior — except `@keyframes`, whose frame handling happens at eval
    /// time once the name resolves.
    InterpAtRule(Box<InterpAtRuleStmt>),
    /// A plain-CSS custom `@function`/`@mixin` whose name begins with `--`.
    /// dart-sass does not treat these as Sass definitions: the whole construct
    /// is emitted verbatim as a generic at-rule. `name` is the keyword exactly
    /// as written (`function`/`FUNCTION`/`mixin`). The prelude (`--a(...)
    /// [returns ...]`) and each body declaration value are preserved literally;
    /// only `#{...}` interpolation is resolved.
    CssCustomAtRule(Box<CssCustomAtRuleStmt>),
    /// `@media <media-query-list> { body }`. The query is parsed into a
    /// structured form so SassScript inside feature values is resolved and the
    /// query is re-serialized (and bubbled/merged) exactly like dart-sass.
    Media(Box<MediaStmt>),
    /// `@supports <condition> { body }`. The condition is parsed into a
    /// structured form (`SupportsCondition`) so it serializes canonically and
    /// malformed conditions are rejected; the body bubbles like any at-rule.
    Supports(Box<SupportsStmt>),
    /// `@at-root [query] { body }` — runs the body with the parent selector
    /// reset to the document root.
    AtRoot {
        query: Option<Template>,
        body: Box<[Stmt]>,
    },
    /// `@keyframes <name> { from {…} 50% {…} … }`. The inner block selectors
    /// are keyframe selectors, not CSS selectors (no `&`/parent resolution),
    /// so the body is run with the parent context reset to root.
    Keyframes(Box<KeyframesStmt>),
    /// `@extend <selector> [!optional];` — registers an extension of the
    /// enclosing rule onto the target selector. The selector is a template
    /// so `#{...}` interpolation resolves at eval time.
    Extend {
        selector: Template,
        optional: bool,
        pos: Pos,
        /// Byte length of `@extend <selector> [!optional]` and the blanks after
        /// it on its line, before the `;` (dart's span).
        length: usize,
    },
    /// `@warn <expr>;` — writes to stderr, emits no CSS. `pos` is the 1-based
    /// position of the `@warn` keyword (the innermost stack frame).
    Warn { value: Expr, pos: Pos },
    /// `@debug <expr>;` — writes to stderr, emits no CSS. `pos` is the 1-based
    /// position of the `@debug` keyword (only its line is reported).
    Debug { value: Expr, pos: Pos },
    /// `@error <expr>;` — aborts compilation with the message. `pos` is the
    /// 1-based position of the `@error` keyword and `length` the byte length of
    /// the `@error <expr>` span (used as the snippet span only at the document
    /// root; inside a call the innermost call site is used instead).
    Error { value: Expr, pos: Pos, length: usize },
}

/// Boxed payload of [`Stmt::Use`].
pub(crate) struct UseStmt {
    pub url: String,
    pub namespace: Option<String>,
    pub star: bool,
    pub config: Vec<ConfigEntry>,
    pub pos: Pos,
    /// Byte length of the rule (`@use "x" as y`, excluding the `;`) — the
    /// span dart reports a load failure or a misplaced rule against.
    pub length: usize,
}

/// Boxed payload of [`Stmt::Forward`].
pub(crate) struct ForwardStmt {
    pub url: String,
    pub prefix: Option<String>,
    pub show: Option<Vec<ForwardMember>>,
    pub hide: Option<Vec<ForwardMember>>,
    pub config: Vec<ConfigEntry>,
    /// Byte length of the rule, as for [`UseStmt`].
    pub length: usize,
    pub pos: Pos,
}

/// Boxed payload of [`Stmt::For`].
pub(crate) struct ForStmt {
    pub var: String,
    pub from: Expr,
    pub to: Expr,
    pub inclusive: bool,
    pub body: Box<[Stmt]>,
    /// 1-based start of `from`'s text. Source-map only: the loop variable's
    /// definition node is `_expressionNode(node.from)` (evaluate.dart:1666).
    pub from_pos: Pos,
}

/// Boxed payload of [`Stmt::Each`].
pub(crate) struct EachStmt {
    pub vars: Vec<String>,
    pub list: Expr,
    pub body: Box<[Stmt]>,
    /// 1-based start of `list`'s text. Source-map only: every `@each`
    /// variable's definition node is `_expressionNode(node.list)`
    /// (evaluate.dart:1441).
    pub list_pos: Pos,
}

/// Boxed payload of [`Stmt::Include`].
pub(crate) struct IncludeStmt {
    pub name: String,
    pub args: Box<[CallArg]>,
    pub content: Option<Rc<[Stmt]>>,
    /// The `using (params)` clause's parameters, if any — the content block
    /// declares these and they're bound from the `@content(args)` call.
    pub content_params: Option<Rc<ParamList>>,
    pub module: Option<String>,
    /// 1-based position of the `@include` keyword (the `@`), used as the
    /// call-site span for diagnostic stack frames.
    pub pos: Pos,
    /// Byte length of the CALL (`@include name(args)`, excluding the
    /// trailing `;`, a `using` clause and a content block) — dart's
    /// `spanWithoutContent`, which sizes the caret of an error about the
    /// call itself: a content block the mixin does not take, a missing
    /// argument.
    pub length: usize,
    /// Byte length of the WHOLE statement, `using` clause and content block
    /// included — dart's `span`, which sizes the caret of an error about
    /// the rule: an undefined mixin, a namespace that is not there.
    pub full_length: usize,
    /// `name()`, the member the diagnostic frame this include pushes
    /// names: dart prints the bare mixin name with empty parens, without
    /// the `ns.` namespace. Made once when the rule is parsed, not on every
    /// execution:
    /// the frame is pushed before the mixin is resolved, so the
    /// definition's own `frame_name` is not available yet.
    pub frame_name: Rc<str>,
}

/// Boxed payload of [`Stmt::AtRule`].
pub(crate) struct AtRuleStmt {
    pub name: String,
    pub prelude: Template,
    pub body: Option<Box<[Stmt]>>,
    /// Source lines: `start` = the `{` line (or the rule's own line for the
    /// `;` form), `end` = the `}` line (or the same line).
    pub lines: SrcLines,
}

/// Boxed payload of [`Stmt::InterpAtRule`].
pub(crate) struct InterpAtRuleStmt {
    pub name: Template,
    pub prelude: Template,
    pub body: Option<Box<[Stmt]>>,
    /// Source lines, as for [`AtRuleStmt`]: `start` = the `{` line (or
    /// the rule's own line for the `;` form), `end` = the `}` line.
    pub lines: SrcLines,
}

/// Boxed payload of [`Stmt::CssCustomAtRule`].
pub(crate) struct CssCustomAtRuleStmt {
    pub name: String,
    pub prelude: Template,
    pub body: Vec<CssCustomItem>,
}

/// Boxed payload of [`Stmt::Media`].
pub(crate) struct MediaStmt {
    pub query: MediaQueryList,
    pub body: Box<[Stmt]>,
    /// `{`/`}` source lines for the serializer's trailing-comment rule.
    pub lines: SrcLines,
}

/// Boxed payload of [`Stmt::Supports`].
pub(crate) struct SupportsStmt {
    pub condition: SupportsCondition,
    pub body: Box<[Stmt]>,
    /// `{`/`}` source lines (+ the `@` keyword column in `start_col`) for
    /// the serializer's trailing-comment rule and source-map output.
    pub lines: SrcLines,
}

/// Boxed payload of [`Stmt::Keyframes`].
pub(crate) struct KeyframesStmt {
    pub name: String,
    pub prelude: Template,
    pub body: Box<[Stmt]>,
    /// Source lines: `start` = the `{` line, `end` = the `}` line.
    pub lines: SrcLines,
}

/// One `$name: value [!default]` entry in a `@use`/`@forward` `with (...)`
/// configuration clause.
pub(crate) struct ConfigEntry {
    pub name: String,
    pub value: Expr,
    /// `!default` on a `@forward ... with` entry: the override only applies if
    /// the downstream module does not configure the variable itself.
    pub is_default: bool,
}

/// A member name in a `@forward ... show/hide` clause. Variables keep their
/// leading `$`; functions/mixins are bare identifiers.
pub(crate) enum ForwardMember {
    /// A `$variable` name (stored without the `$`).
    Var(String),
    /// A function or mixin name.
    Name(String),
}

/// One entry in an `@import` statement.
pub(crate) enum ImportArg {
    /// A Sass import: the (unquoted) path of a partial to resolve and inline,
    /// plus the 1-based position and byte length of the quoted URL token (for
    /// the `[import]` deprecation snippet).
    Sass { path: String, pos: Pos, length: usize },
    /// A plain CSS `@import`: emitted as `@import <url> <modifiers>;`. The URL
    /// is a template (only `#{…}` interpolation resolves); the modifiers are
    /// parsed structurally so `supports(...)` and media queries re-serialize
    /// canonically (dart-sass `tryImportModifiers`). `pos` is the 1-based
    /// position of the URL token (`url(` or the opening quote): a source map
    /// maps the emitted rule there, as dart's `visitCssImport` does.
    Css {
        url: Template,
        modifiers: Vec<ImportModifier>,
        pos: Pos,
    },
}

/// One parsed `@import` modifier (dart-sass `tryImportModifiers`).
pub(crate) enum ImportModifier {
    /// A run of bare identifiers and unknown functions (`b`, `c(d)`), joined
    /// by single spaces; captured as a template (only `#{…}` resolves).
    Raw(Template),
    /// `supports(<query>)`. `declaration` is true for a bare `supports(a: b)`
    /// query, whose `Declaration` serialization already carries its own parens
    /// (`supports((a: b))` also unwraps to this); every other condition gets
    /// wrapped in one explicit pair.
    Supports {
        condition: SupportsCondition,
        declaration: bool,
    },
    /// The trailing media query list (always the final modifier).
    /// `comma_before` distinguishes `b, (c: d)` (a list continued after a
    /// bare-identifier query) from `b (c: d)` (a space-joined list start).
    Media {
        list: MediaQueryList,
        comma_before: bool,
    },
}

/// One arm of an `@if` chain. `cond == None` is the trailing `@else`.
pub(crate) struct IfBranch {
    pub cond: Option<Expr>,
    pub body: Box<[Stmt]>,
}

/// A `@function` or `@mixin` definition (same shape).
pub(crate) struct Callable {
    pub name: String,
    pub params: ParamList,
    pub body: Box<[Stmt]>,
    /// 1-based start of the declaration's `name(params)` text, and its byte
    /// length. dart underlines exactly that as the `declaration` half of an
    /// argument-binding error — `m($x)` for `@mixin m($x)`, and just `m` when
    /// there is no parameter list at all.
    pub decl_pos: Pos,
    pub decl_length: usize,
}

/// A declared parameter list: positional/defaulted params plus an optional
/// trailing rest parameter (`$args...`).
pub(crate) struct ParamList {
    pub params: Box<[Param]>,
    pub rest: Option<String>,
    /// The parameters whose declaration does not write [`Param::name`] itself
    /// (`$a_b`, `$\-a`), by index: dart quotes the written spelling in
    /// `Missing argument`. Kept here because it is rare and [`Param`] is
    /// size-guarded.
    pub spellings: Vec<(usize, Box<str>)>,
}

impl ParamList {
    /// The spelling of parameter `index` that an error message quotes.
    pub fn display_name(&self, index: usize) -> &str {
        match self.spellings.iter().find(|(i, _)| *i == index) {
            Some((_, written)) => written,
            None => &self.params[index].name,
        }
    }
}

/// One declared parameter, with an optional default expression.
pub(crate) struct Param {
    pub name: Box<str>,
    pub default: Option<Expr>,
    /// 1-based position where `default`'s text starts ([`Pos::NONE`] when there
    /// is no default). Source-map only: a parameter bound from its declared
    /// default takes that default's span as its definition node, exactly like
    /// a `$x: <value>` declaration (dart `_expressionNode(parameter
    /// .defaultValue!)`, evaluate.dart:3588).
    pub default_pos: Pos,
}

pub(crate) struct VarDecl {
    /// The declaration span, excluding the trailing semicolon, for assignment errors.
    pub span: (Pos, usize),
    pub name: String,
    pub value: Expr,
    pub is_default: bool,
    pub is_global: bool,
    /// `Some(ns)` for a namespaced assignment `ns.$name: value`, which updates
    /// the variable in the `@use`d module bound to `ns`.
    pub namespace: Option<String>,
    /// 1-based position where `value`'s text starts. Source-map only: this is
    /// the span dart records as the variable's *definition node* so a later
    /// bare `$name` reference in a declaration maps back here (dart
    /// `Environment._variableNodes`, environment.dart:93).
    pub value_pos: Pos,
}

pub(crate) struct Rule {
    pub selector: Template,
    /// Whether the rule stands where a declaration may (see the parser's
    /// `decl_context`): dart's declaration-or-rule lookahead then replaces the
    /// whitespace after a leading identifier with one space, so a newline
    /// there does not break the selector list's line (`a\nb, c`).
    pub in_decl_context: bool,
    pub body: Box<[Stmt]>,
    /// 1-based position where the selector text starts, for mapping a
    /// resolved-selector error column back to the source.
    pub selector_pos: crate::scanner::Pos,
    /// Expression spans (line, start col, col of `}`) of the selector's
    /// top-level `#{…}` interpolations, parallel to its `Interp` pieces —
    /// for the dual-span "error in interpolated output" diagnostic. `None`
    /// (8 bytes, zero allocation) when the selector has no interpolation;
    /// `Option<Box<Vec<_>>>` stays 8 bytes inline (vs 16 for `Box<[_]>` or 24
    /// for `Vec`), keeping `Rule <= 72` and `Stmt <= 80`.
    #[allow(clippy::box_collection)]
    pub selector_interp_spans: Option<Box<Vec<(u32, u32, u32)>>>,
    /// 1-based line of the rule's opening `{` (0 when unavailable), for the
    /// serializer's trailing-comment rule.
    pub brace_line: u32,
    /// 1-based line of the rule's closing `}` (0 when unavailable).
    pub end_line: u32,
}

/// One top-level item in a plain-CSS custom `@function`/`@mixin` body. The
/// value is captured as a template (preserving arbitrary CSS characters
/// verbatim, resolving only `#{...}`) when the property is a plain literal,
/// or as a SassScript expression when the property contains interpolation —
/// matching dart-sass's declaration parsing inside these constructs.
pub(crate) struct CssCustomItem {
    pub property: Template,
    /// `Err` holds the verbatim value template; `Ok` holds a SassScript value.
    pub value: CssCustomValue,
}

pub(crate) enum CssCustomValue {
    /// Verbatim value template (literal property): whitespace runs collapse to
    /// single spaces and `#{...}` resolves, otherwise emitted exactly.
    Raw(Template),
    /// SassScript value (interpolated property): evaluated normally.
    Script(Expr),
    /// A nested property set on an interpolated property (`#{re}sult: {b: c}`):
    /// each `(suffix, value)` child emits as `property-suffix: value`.
    Set(Vec<(Template, Expr)>),
}

/// A custom-property declaration (`--name: value`). The name and the value
/// are both templates so `#{…}` interpolation resolves at eval time; the value
/// is otherwise emitted verbatim (no SassScript evaluation).
pub(crate) struct CustomDecl {
    pub property: Template,
    pub value: Template,
    pub pos: Pos,
    /// 1-based line where the declaration's value ends (0 when unavailable),
    /// for the serializer's trailing-comment rule.
    pub end_line: u32,
    /// 1-based position where the verbatim value text starts. Source-map only:
    /// a custom property is serialized inside `_for(node.value, …)`
    /// (serialize.dart:379), i.e. always the value's OWN span — a custom
    /// property never routes through `_expressionNode`, so `--x: $c` maps to
    /// the `$c` text, not to `$c`'s definition.
    pub value_pos: Pos,
}

/// A nested property set: a declaration whose value (which may be empty) is
/// followed by a `{ … }` block whose children are namespaced with the parent
/// property name joined by `-`.
pub(crate) struct PropertySet {
    pub property: Template,
    /// The optional leading value (`b: c { … }` keeps `c`; `b: { … }` is
    /// `None`). When present it is emitted as `<property>: <value>;` first.
    pub value: Option<Expr>,
    pub value_pos: Pos,
    pub value_len: u16,
    pub important: bool,
    pub body: Box<[Stmt]>,
    pub pos: Pos,
}

/// One piece of an interpolated template: literal text or an embedded
/// expression (`#{...}`).
pub(crate) enum TplPiece {
    /// Literal text, held as `Rc<str>` because a template that is a single
    /// literal — which is what nearly every property name and unquoted value
    /// keyword is — hands this buffer straight to the string it evaluates to
    /// rather than copying it. The parser builds it once and never edits it.
    Lit(Rc<str>),
    /// Boxed so `TplPiece` stays 16 bytes (reusing `Rc<str>`'s non-null niche)
    /// instead of inflating every literal piece to `size_of::<Expr>()`.
    Interp(Box<Expr>),
}

/// An interpolated template: either a single plain literal (kept inline with
/// zero slice allocation for the overwhelming non-interpolated case: property
/// names, selectors, identifiers, quoted strings) or a multi-piece /
/// interpolated sequence stored at exact length.
pub(crate) enum Template {
    /// A single plain literal piece — no `Vec` or slice heap allocation.
    Lit(Rc<str>),
    /// Zero pieces (empty, zero allocation) or a multi-piece / interpolated
    /// sequence stored at exact length.
    Parts(Box<[TplPiece]>),
}

impl Template {
    /// An empty template (zero heap allocation).
    #[inline]
    pub(crate) fn empty() -> Self {
        Template::Parts(Box::new([]))
    }

    /// A single plain literal template (zero slice allocation; empty text
    /// allocates nothing at all).
    #[inline]
    pub(crate) fn lit(s: impl AsRef<str> + Into<Rc<str>>) -> Self {
        if s.as_ref().is_empty() {
            Template::empty()
        } else {
            Template::Lit(s.into())
        }
    }

    /// Build a template from collected pieces, collapsing 0 or 1 literal piece
    /// without retaining a slice.
    pub(crate) fn from_pieces(mut pieces: Vec<TplPiece>) -> Self {
        match pieces.len() {
            0 => Template::empty(),
            1 => match pieces.pop() {
                Some(TplPiece::Lit(s)) => {
                    if s.is_empty() {
                        Template::empty()
                    } else {
                        Template::Lit(s)
                    }
                }
                Some(interp) => Template::Parts(Box::new([interp])),
                None => Template::empty(),
            },
            _ => Template::Parts(pieces.into_boxed_slice()),
        }
    }

    /// Build a template from a single `#{...}` interpolation.
    #[inline]
    pub(crate) fn single_interp(e: Expr) -> Self {
        Template::Parts(Box::new([TplPiece::Interp(Box::new(e))]))
    }

    /// Whether the template has no content.
    #[inline]
    pub(crate) fn is_empty(&self) -> bool {
        match self {
            Template::Lit(s) => s.is_empty(),
            Template::Parts(ps) => ps.is_empty(),
        }
    }

    /// The literal text if this template is plain (empty or a single literal).
    #[inline]
    pub(crate) fn as_plain(&self) -> Option<&str> {
        match self {
            Template::Lit(s) => Some(s),
            Template::Parts(ps) => match &**ps {
                [] => Some(""),
                [TplPiece::Lit(s)] => Some(s),
                _ => None,
            },
        }
    }

    /// The text of the leading literal piece, if the template starts with one.
    #[inline]
    pub(crate) fn first_lit(&self) -> Option<&str> {
        match self {
            Template::Lit(s) => Some(s),
            Template::Parts(ps) => match ps.first() {
                Some(TplPiece::Lit(s)) => Some(s),
                _ => None,
            },
        }
    }

    /// The text of the trailing literal piece, if the template ends with one.
    #[inline]
    pub(crate) fn last_lit(&self) -> Option<&str> {
        match self {
            Template::Lit(s) => Some(s),
            Template::Parts(ps) => match ps.last() {
                Some(TplPiece::Lit(s)) => Some(s),
                _ => None,
            },
        }
    }

    /// Whether any piece is an `#{...}` interpolation.
    #[inline]
    pub(crate) fn has_interp(&self) -> bool {
        match self {
            Template::Lit(_) => false,
            Template::Parts(ps) => ps.iter().any(|p| matches!(p, TplPiece::Interp(_))),
        }
    }

    /// If the template is plain (contains no `#{...}`), return its concatenated
    /// literal text.
    pub(crate) fn plain_string(&self) -> Option<String> {
        match self {
            Template::Lit(s) => Some(s.as_ref().to_owned()),
            Template::Parts(ps) => {
                let mut s = String::new();
                for p in ps.iter() {
                    match p {
                        TplPiece::Lit(t) => s.push_str(t),
                        TplPiece::Interp(_) => return None,
                    }
                }
                Some(s)
            }
        }
    }

    /// Whether all pieces are whitespace-only literals (or the template is empty).
    pub(crate) fn is_blank_literal(&self, is_ws: fn(char) -> bool) -> bool {
        match self {
            Template::Lit(s) => s.trim_matches(is_ws).is_empty(),
            Template::Parts(ps) => ps
                .iter()
                .all(|p| matches!(p, TplPiece::Lit(s) if s.trim_matches(is_ws).is_empty())),
        }
    }

    /// If the template is a single `#{...}` interpolation, unpack its
    /// expression; otherwise return `Err(self)` untouched.
    pub(crate) fn take_single_interp(self) -> Result<Expr, Self> {
        let is_single = matches!(&self, Template::Parts(ps) if matches!(&**ps, [TplPiece::Interp(_)]));
        if is_single {
            if let Template::Parts(ps) = self {
                if let Some(TplPiece::Interp(e)) = Vec::from(ps).into_iter().next() {
                    return Ok(*e);
                }
            }
            unreachable!()
        }
        Err(self)
    }

    /// Prepend `:` to a property name template (the IE `:x: y` hack).
    pub(crate) fn prepend_colon(&mut self) {
        match self {
            Template::Lit(lit) => *lit = Rc::from(format!(":{lit}")),
            Template::Parts(ps) => {
                let mut v = Vec::from(std::mem::replace(ps, Box::new([])));
                match v.first_mut() {
                    Some(TplPiece::Lit(lit)) => *lit = Rc::from(format!(":{lit}")),
                    _ => v.insert(0, TplPiece::Lit(":".into())),
                }
                *self = Template::from_pieces(v);
            }
        }
    }

    /// Convert into owned pieces (used when an at-rule wraps a parsed template
    /// with surrounding literal delimiters).
    pub(crate) fn into_pieces(self) -> Vec<TplPiece> {
        match self {
            Template::Lit(s) => vec![TplPiece::Lit(s)],
            Template::Parts(ps) => Vec::from(ps),
        }
    }
}

/// Everything about a function call that follows from its NAME alone, and so
/// can never change between two evaluations of the same call. The evaluator's
/// call path used to ask each of these questions, one string comparison or
/// list scan at a time, on every call; now they are answered once per call
/// site, on its first evaluation ([`CallFacts::of`], next to the predicates it
/// delegates to).
///
/// What depends on evaluation state is deliberately absent: whether a user
/// `@function`, a host function or an `@use … as *` member shadows the name,
/// and whether the call sits in plain CSS or a `@supports` declaration. So is
/// the one question only those two contexts ask (`is_supports_calc_function`):
/// answering it for every call site cost more than it saved.
#[derive(Default, Debug, PartialEq)]
pub(crate) struct CallFacts {
    /// The canonical spelling (`_` read as `-`), when it differs from the name
    /// as written.
    pub canonical: Option<Box<str>>,
    /// Starts with `--`: always a plain-CSS custom function.
    pub dashed: bool,
    /// Starts with `-` or `_`: a private member name.
    pub private: bool,
    pub is_if: bool,
    /// `calc`, any case.
    pub calc: bool,
    pub calc_size: bool,
    /// One of the calculation functions that cannot take a rest argument.
    pub calc_function: bool,
    /// One of the single-/double-argument math calculations (`sin`, `pow`, …).
    pub pure_calc_math: bool,
    pub clamp: bool,
    pub abs: bool,
    pub round: bool,
    /// `min` or `max`, any case.
    pub min_max: bool,
    /// Canonically `alpha`, for the Microsoft filter overload.
    pub alpha: bool,
    /// A built-in function name.
    pub builtin: bool,
    /// A `sass:meta` global the evaluator answers itself.
    pub eval_global: bool,
    /// The module function a GLOBAL call to this name is deprecated in favour
    /// of (`[global-builtin]`), if any.
    pub global_replacement: Option<&'static str>,
    /// Canonically `feature-exists`, deprecated however it is spelled.
    pub feature_exists: bool,
    /// A legacy colour function with a `[color-functions]` deprecation.
    pub color_deprecates: bool,
    /// The built-in dispatch for the canonical name: the row a global call
    /// is verified against, and where the family chain can start.
    pub dispatch: crate::builtins::Dispatch,
}

/// Boxed payload of [`Expr::NsVar`].
pub(crate) struct NsVarExpr {
    pub module: String,
    pub name: String,
    /// The `ns` identifier's position, and the byte length of the whole
    /// `ns.$name` reference — the span dart reports against.
    pub pos: Pos,
    pub length: usize,
}

/// Boxed payload of [`Expr::Func`].
pub(crate) struct FuncCall {
    pub name: String,
    pub args: Box<[CallArg]>,
    /// 1-based position of the function-name start (the call's primary span
    /// origin for diagnostics — `rgb(…)` points at `rgb`).
    pub pos: Pos,
    /// Byte length of the whole call `name(args)`, for the diagnostic caret.
    pub length: usize,
    pub module: Option<String>,
    /// What the name alone decides, worked out the first time this call
    /// is evaluated rather than re-derived on every evaluation. Lazily,
    /// not by the parser: working it out for a call that never runs, or
    /// runs once, costs more than the checks it replaces.
    pub facts: std::cell::OnceCell<Box<CallFacts>>,
}

/// Boxed payload of [`Expr::InterpFunc`].
pub(crate) struct InterpFuncCall {
    pub name: Template,
    pub args: Box<[CallArg]>,
    pub pos: Pos,
}

/// A value expression.
pub(crate) enum Expr {
    /// Numeric literal: value + unit (`""` for unitless). The unit is spelled
    /// out once, here, and every evaluation of the literal shares it — a
    /// `1px` inside a loop body allocates no unit at all.
    Number(f64, Rc<str>),
    /// Color literal (hex or named), parsed eagerly. Boxed so the 56-byte
    /// [`Color`] does not inflate every `Expr`.
    Color(Rc<Color>),
    /// Quoted string, possibly with interpolation.
    QuotedString(Template),
    /// Unquoted identifier/string, possibly with interpolation
    /// (e.g. `solid`, `sans-serif`, `col-#{$n}`).
    Ident(Template),
    /// `true` / `false`.
    Bool(bool),
    /// `null`.
    Null,
    /// `$name` variable reference.
    Var { name: Box<str>, pos: Pos },
    /// `ns.$name` — a module variable reference (e.g. `math.$pi`). Resolved by
    /// the evaluator against the used module bound to `module`.
    NsVar(Box<NsVarExpr>),
    /// The parent selector `&` used in value position. Resolves to the current
    /// resolved selector as a comma-separated list of space-separated
    /// compound-selector strings, or `null` at the document root.
    Parent,
    /// Binary arithmetic / string concatenation.
    Binary {
        op: BinOp,
        lhs: Box<Expr>,
        rhs: Box<Expr>,
        pos: Pos,
    },
    /// The `a / b` slash operator. When `slash` is true (both operands are
    /// number literals or themselves slash divisions), it produces a
    /// slash-separated value that serializes as `a/b`; otherwise it performs
    /// real division.
    Div {
        lhs: Box<Expr>,
        rhs: Box<Expr>,
        slash: bool,
        pos: Pos,
    },
    /// A `calc()` calculation whose interior is the wrapped expression.
    /// Evaluated with calc simplification rules (numeric subtrees fold,
    /// everything else is preserved verbatim). The whole call is kept, its one
    /// argument being the interior: a function named `calc` replaces the
    /// calculation, and which spelling it matches is known at evaluation.
    Calc(Box<FuncCall>),
    /// Unary negation.
    Unary { op: UnOp, operand: Box<Expr> },
    /// Function call. `module` is the namespace of a `ns.fn(...)` call (the
    /// part before the dot); `None` for an ordinary unqualified call.
    Func(Box<FuncCall>),
    /// A function call whose name contains interpolation (`qu#{o}te(arg)`).
    /// dart-sass treats these as *plain CSS* calls: the name resolves at
    /// eval time, the arguments are evaluated, and the call serializes
    /// verbatim — never dispatched to a built-in or user function.
    InterpFunc(Box<InterpFuncCall>),
    /// A space- or comma-separated list. `bracketed` marks `[a b]`/`[a, b]`
    /// literals, which serialize wrapped in square brackets.
    List {
        items: Box<[Expr]>,
        sep: ListSep,
        bracketed: bool,
    },
    /// `( expr )`.
    Paren(Box<Expr>),
    /// A map literal `(k1: v1, k2: v2)`. Disambiguated from a parenthesised
    /// expression / list by the `:` after the first key. An empty map is
    /// written `()` but parses as the empty list; only a non-empty
    /// `(k: v, …)` produces this node.
    Map(Box<[(Expr, Expr)]>),
    /// `#{ expr }` used in value position — always yields an unquoted
    /// string.
    Interp(Box<Expr>),
    /// The modern CSS `if()` conditional: a `;`-separated list of clauses,
    /// each `<condition>: <value>` (or `else: <value>`). Conditions mix
    /// `sass(<expr>)` (evaluated) and `css(...)`/other "arbitrary
    /// substitution" pieces (kept verbatim). Distinct from the legacy
    /// `if($cond, $t, $f)` builtin, which routes through [`Expr::Func`].
    ModernIf(Box<[IfClause]>),
}

/// One clause of a modern `if()`: an optional condition (absent for the
/// trailing `else` clause) and its value expression.
pub(crate) struct IfClause {
    /// `None` for the `else` clause; otherwise the parsed condition tree.
    pub condition: Option<IfCond>,
    pub value: Expr,
}

/// A modern `if()` condition tree. Atoms are either an evaluated
/// `sass(<expr>)` or a verbatim "raw" CSS sequence (`css(...)`, `var(...)`,
/// nested `if(...)`, interpolation, ...); combined with `not`/`and`/`or`
/// and parentheses.
pub(crate) enum IfCond {
    /// `sass(<expr>)` — evaluated for truthiness.
    Sass(Box<Expr>),
    /// One or more space-separated raw substitution tokens forming a single
    /// non-evaluable CSS condition (each token is a template so embedded
    /// `#{...}` resolves at eval time). `multi` is true when the sequence has
    /// more than one token (an "arbitrary substitution", which may not
    /// coexist with `sass()` in the same condition).
    Raw { pieces: Template, multi: bool },
    /// `not <cond>`.
    Not(Box<IfCond>),
    /// `<cond> and <cond>` (one or more, left-associative chain).
    And(Vec<IfCond>),
    /// `<cond> or <cond>` (one or more, left-associative chain).
    Or(Vec<IfCond>),
    /// `( <cond> )`.
    Paren(Box<IfCond>),
}

/// A call argument, optionally named (`$name: value`).
///
/// A `splat` argument (`$list...`) is expanded at call time: a list spreads
/// into positional arguments and a map spreads into keyword arguments. A
/// splat argument never carries a `name`.
pub(crate) struct CallArg {
    pub name: Option<Box<str>>,
    pub value: Expr,
    pub splat: bool,
    /// 1-based position where `value`'s text starts. Source-map only: binding a
    /// parameter to this argument records the argument's span as the
    /// parameter's definition node, so `@mixin m($p) { pad: $p }` invoked as
    /// `@include m(4px)` maps the emitted `4px` back to the CALL SITE (dart
    /// `evaluated.positionalNodes` / `namedNodes`, evaluate.dart:3572-3592).
    pub value_pos: Pos,
}

#[derive(Clone, Copy)]
pub(crate) enum BinOp {
    Add,
    Sub,
    Mul,
    Mod,
    Eq,
    Neq,
    Lt,
    Gt,
    Le,
    Ge,
    And,
    Or,
    /// The single-`=` Microsoft-filter operator, valid only inside a function
    /// argument list (`alpha(opacity=80)`). It is the lowest-precedence value
    /// operator: both sides are evaluated and joined with `=` (no spaces) as an
    /// unquoted string.
    SingleEq,
}

#[derive(Clone, Copy)]
pub(crate) enum UnOp {
    Neg,
    /// Unary `+`: numeric identity (`+5` -> `5`); on any other operand an
    /// unquoted string prefixed with `+` (`+foo` -> `+foo`), matching
    /// dart-sass's `unaryPlus`.
    Plus,
    Not,
}

// ---- media queries -----------------------------------------------------

/// A `@media` prelude: a comma-separated list of media queries.
pub(crate) struct MediaQueryList {
    pub queries: Vec<MediaQuery>,
    /// Each query's source span (start, byte length), parallel to `queries`:
    /// the `extension @media` label of a cross-media `@extend` error.
    pub spans: Vec<(crate::scanner::Pos, usize)>,
}

/// One media query: either a media-type form (`[not|only]? <type> [and
/// <cond>]*`) or a condition-only form (`<cond> [<and|or> <cond>]*`).
pub(crate) enum MediaQuery {
    /// `[modifier]? <type> [and <cond>]*`. The modifier (`not`/`only`,
    /// already lowercased) and type may contain interpolation.
    Type {
        modifier: Option<Template>,
        mtype: Template,
        conditions: Vec<MediaInParens>,
    },
    /// `<cond> [<and|or> <cond>]*`.
    Condition {
        conditions: Vec<MediaInParens>,
        conjunction: Conjunction,
    },
}

/// `and` / `or`, the conjunction joining media conditions.
#[derive(Clone, Copy, PartialEq, Eq)]
pub(crate) enum Conjunction {
    And,
    Or,
}

/// A single "media in parens": one operand of a media condition.
pub(crate) enum MediaInParens {
    /// `(<feature>)` — serialized wrapped in parentheses. Boxed because a
    /// [`MediaFeature`] is large relative to the other variants.
    Feature(Box<MediaFeature>),
    /// `not <media-in-parens>` — serialized without wrapping parentheses.
    Not(Box<MediaInParens>),
    /// `(<cond> <and|or> <cond>…)` — a parenthesised sub-condition group,
    /// serialized keeping its parentheses.
    Group {
        conditions: Vec<MediaInParens>,
        conjunction: Conjunction,
    },
    /// Raw interpolation spliced into the query verbatim, e.g.
    /// `(a) and #{"(b) and (c)"}`.
    Interp(Expr),
}

/// The interior of a single `(...)` media feature.
pub(crate) enum MediaFeature {
    /// `(<name>)` or `(<name>: <value>)`.
    Decl { name: Expr, value: Option<Expr> },
    /// A range feature: `<first> <op1> <second> [<op2> <third>]`.
    Range {
        first: Expr,
        op1: String,
        second: Expr,
        rest: Option<(String, Expr)>,
    },
}

// ---- @supports conditions ----------------------------------------------

/// A parsed `@supports` condition (dart-sass `SupportsCondition`). The
/// condition is re-serialized canonically at eval time: `(a: b)` declaration
/// spacing, stripped trivia comments, normalized whitespace.
pub(crate) enum SupportsCondition {
    /// `(<name>: <value>)`. `custom` is true when the name is a literal
    /// unquoted identifier starting with `--`; its value is then captured
    /// verbatim (a template) and serialized with no space after the colon.
    Declaration {
        name: Expr,
        value: Box<SupportsValue>,
        custom: bool,
    },
    /// `not <condition-in-parens>`.
    Negation(Box<SupportsCondition>),
    /// `<left> <and|or> <right>`.
    Operation {
        left: Box<SupportsCondition>,
        right: Box<SupportsCondition>,
        op: Conjunction,
    },
    /// A lone `#{…}` interpolation spliced in verbatim (unquoted).
    Interpolation(Expr),
    /// `<name>(<arguments>)` — a `supports()`-style function call. Both the
    /// name and the arguments are templates captured verbatim.
    Function { name: Template, arguments: Template },
    /// `(<anything>)` — an arbitrary parenthesised value captured verbatim
    /// (the declaration grammar didn't match, e.g. `(a b)` or `(a !&$)`).
    Anything(Template),
}

/// The right-hand side of a `@supports` declaration condition.
pub(crate) enum SupportsValue {
    /// A normal SassScript expression value (`(a: 1 + 1)` -> `(a: 2)`).
    Expr(Expr),
    /// A custom-property value captured verbatim as a template (only `#{…}`
    /// interpolation resolves); serialized with no space after the colon.
    Raw(Template),
}

// Compile-time layout guards for the hot AST types (64-bit upper bounds).
// Bump a bound only with a deliberate measurement.
const _: () = {
    use std::mem::size_of;
    assert!(size_of::<Pos>() <= 8);
    assert!(size_of::<TplPiece>() <= 16);
    assert!(size_of::<Template>() <= 24);
    assert!(size_of::<Expr>() <= 32);
    assert!(size_of::<Param>() <= 56);
    assert!(size_of::<CallArg>() <= 64);
    assert!(size_of::<IfBranch>() <= 48);
    assert!(size_of::<IfClause>() <= 64);
    assert!(size_of::<MediaInParens>() <= 40);
    assert!(size_of::<MediaQuery>() <= 72);
    assert!(size_of::<SupportsCondition>() <= 56);
    assert!(size_of::<CustomDecl>() <= 72);
    assert!(size_of::<Rule>() <= 72);
    assert!(size_of::<Stmt>() <= 80);
};
