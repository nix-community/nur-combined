use super::meta::ModuleRef;
use super::*;

#[derive(Clone, Copy, PartialEq)]
enum LoadMode {
    Use,
    LoadCss,
    // Dart Sass 1.109.0 (2026-12-24): meta.load evaluates a live module
    // without emitting it or attaching its CSS to the caller's extension graph.
    Reference,
}

/// The evaluator file-context fields swapped by [`Evaluator::enter_origin_file`]
/// and restored by [`Evaluator::leave_module_file`]:
/// `(current_url, current_source, current_file_dir, current_canonical)`.
pub(super) type SavedModuleFile = (Rc<str>, Rc<str>, Option<Rc<str>>, Rc<CanonicalUrl>);

impl<'a> Evaluator<'a> {
    pub(super) fn module_closure(&self, start: &str) -> crate::fxhash::FxHashSet<String> {
        let deps = self.module_deps.borrow();
        let mut seen: crate::fxhash::FxHashSet<String> = crate::fxhash::FxHashSet::default();
        seen.insert(start.to_string());
        let mut stack = vec![start.to_string()];
        while let Some(k) = stack.pop() {
            if let Some(nexts) = deps.get(&k) {
                for n in nexts {
                    if seen.insert(n.clone()) {
                        stack.push(n.clone());
                    }
                }
            }
        }
        seen
    }

    /// Register an `@extend` directive: validate the (interpolation-resolved)
    /// target, then record one [`PendingExtend`] per comma-separated target.
    /// `parents` is the enclosing style-rule selector list; `@extend` outside a
    /// style rule (top level or directly inside `@at-root`/an at-rule) is an
    /// error.
    /// The error for a media-context conflict, labelled as dart 1.105.1 draws
    /// it (`MultiSpanSassException`): the extension and its `@media`, and the
    /// extended selector and its `@media`, or for a merge both copies and
    /// their `@media`. Without diagnostics, or without the primary span, it is
    /// the plain positioned error.
    fn media_conflict_error(&self, pos: Pos, message: &'static str, conflict: super::MediaConflict) -> Error {
        let diag = |j: usize| self.extends.get(j).and_then(|pe| pe.diag.as_ref());
        let mut secondaries: Vec<(super::SourceSpan, &str)> = Vec::new();
        let (primary, label, frames) = match &conflict {
            super::MediaConflict::Across {
                extension,
                extension_media,
                at_extension,
                selector,
                selector_media,
            } => {
                let Some(ext) = diag(*extension) else {
                    return Error::at(message, pos);
                };
                if let Some(m) = diag(*extension_media).and_then(|d| d.media) {
                    secondaries.push((m, "extension @media"));
                }
                if let Some(m) = selector_media {
                    secondaries.push((*m, "extended selector @media"));
                }
                if let Some(s) = selector {
                    secondaries.push((*s, "extended selector"));
                }
                let frames = if *at_extension { ext.frames.clone() } else { None };
                (ext, "extension", frames)
            }
            super::MediaConflict::Merge {
                second,
                first,
                first_media,
            } => {
                let Some(ext) = diag(*second) else {
                    return Error::at(message, pos);
                };
                if let Some(m) = ext.media {
                    secondaries.push((m, "second extension @media"));
                }
                if let Some(d) = diag(*first) {
                    secondaries.push((d.span, "first extension"));
                }
                if let Some(m) = diag(*first_media).and_then(|d| d.media) {
                    secondaries.push((m, "first extension @media"));
                }
                (ext, "second extension", ext.frames.clone())
            }
        };
        let file = |id: u32| self.file_diag.get((id as usize).checked_sub(1)?);
        let Some((url, source)) = file(primary.span.file) else {
            return Error::at(message, pos);
        };
        secondaries.retain(|(s, _)| file(s.file).is_some());
        // On a line, dart draws the primary row first and the rest left to
        // right; files keep the order they first appear in.
        let mut files: Vec<u32> = vec![primary.span.file];
        for (s, _) in &secondaries {
            if !files.contains(&s.file) {
                files.push(s.file);
            }
        }
        secondaries.sort_by_key(|(s, _)| (files.iter().position(|&f| f == s.file), s.span.line, s.span.col));
        let at = primary.span.span;
        let primary_pos = Pos::from_usize(at.line, at.col);
        // Raised as a SELECTOR registered, the stack is that rule's, which
        // nothing kept: dart's innermost line still names the extension's
        // span, so draw that, in the root stylesheet.
        let frames: Vec<super::DiagFrame> = match frames {
            Some(f) => f.to_vec(),
            None => vec![super::DiagFrame {
                url: Rc::clone(url),
                pos: primary_pos,
                member: Rc::from("root stylesheet"),
                length: at.length,
                content: false,
                source: Rc::clone(source),
            }],
        };
        let names: Vec<(String, &Rc<str>)> = secondaries
            .iter()
            .filter_map(|(s, _)| file(s.file).map(|(u, src)| (self.frame_name(u), src)))
            .collect();
        let labelled: Vec<crate::diag::Secondary<'_>> = secondaries
            .iter()
            .zip(&names)
            .map(|((s, label), (name, src))| crate::diag::Secondary {
                url: name,
                source: src,
                span: s.span,
                label,
            })
            .collect();
        let mut rendered = format!("Error: {message}\n");
        rendered.push_str(&crate::diag::render_labelled_snippet(
            &self.frame_name(url),
            source,
            at,
            label,
            &labelled,
            &[],
            self.options.glyphs,
        ));
        rendered.push('\n');
        rendered.push_str(&self.render_frame_block(&frames, 2));
        let mut e = Error::at(message, primary_pos).with_length(at.length);
        e.rendered = Some(rendered);
        e
    }

    pub(super) fn register_extend(
        &mut self,
        selector: &Template,
        optional: bool,
        pos: Pos,
        length: usize,
        parents: &[String],
    ) -> Result<(), Error> {
        // dart checks `_styleRule` (null inside `@at-root` before any nested
        // rule), not `_styleRuleIgnoringAtRoot` (which still feeds `&`).
        if parents.is_empty() || self.at_root_excluding_style_rule {
            return Err(Error::at("@extend may only be used within style rules.", pos));
        }
        let extenders = match &self.current_selector {
            Some(sel) => Rc::clone(sel),
            None => Rc::new(parents.to_vec()),
        };
        let target = self.eval_template(selector)?;
        if target.trim_matches(is_css_whitespace).is_empty() {
            return Err(Error::at("expected selector.", pos));
        }
        // dart rejects a *leading* empty component (`@extend ,a`) as
        // "expected selector.", while still allowing a trailing comma
        // (`@extend a,`); an empty middle component falls through to the
        // usual "target selector was not found." path.
        if target.trim_start_matches(is_css_whitespace).starts_with(',') {
            return Err(Error::at("expected selector.", pos));
        }
        // dart parses the whole list before it looks at any target.
        if let Some((_, msg)) = super::find_stray_selector_char(&target) {
            return Err(Error::at(msg, pos));
        }
        let media = self.media_context();
        // Every extension keeps its span (a merged extension can be named by a
        // copy outside any `@media`); only one inside `@media` can raise the
        // error, so only it keeps the stack.
        let diag = if self.diag_enabled() {
            let file = self.intern_current_file();
            Some(super::ExtendDiag {
                span: super::SourceSpan {
                    file,
                    span: crate::diag::Span {
                        line: pos.line as usize,
                        col: pos.col as usize,
                        length,
                    },
                },
                media: self.media_queries.last().and_then(|q| q.span),
                frames: media.is_some().then(|| Rc::from(self.frames_for(pos))),
            })
        } else {
            None
        };
        for t in split_commas(&target).iter() {
            let t = t.trim_matches(is_css_whitespace);
            if t.is_empty() {
                continue;
            }
            match crate::selector::classify_target(t) {
                crate::selector::TargetClass::Simple(simple) => {
                    self.extends.push(PendingExtend {
                        origin: self.current_module.clone(),
                        target: simple,
                        target_str: t.to_string(),
                        extenders: extenders.clone(),
                        extender_breaks: self.current_linebreaks.clone(),
                        optional,
                        media: media.clone(),
                        diag: diag.clone(),
                        pos,
                    });
                }
                crate::selector::TargetClass::Complex => {
                    return Err(Error::at("complex selectors may not be extended.", pos));
                }
                crate::selector::TargetClass::Compound => {
                    return Err(Error::at(
                        "compound selectors may no longer be extended.\n\
                         Consider `@extend a, :hover` instead.\n\
                         See https://sass-lang.com/d/extend-compound for details.",
                        pos,
                    ));
                }
                crate::selector::TargetClass::Invalid => {
                    return Err(Error::at("expected selector.", pos));
                }
            }
        }
        Ok(())
    }

    /// Post-eval extension pass: rewrite every emitted style-rule selector list
    /// according to the collected `@extend` directives, drop placeholder-only
    /// rules, and error on an unmatched non-`!optional` extend.
    pub(super) fn apply_extends(
        &mut self,
        out: &mut Vec<OutNode>,
        copy_start: Option<usize>,
    ) -> Result<(), Error> {
        // Per-origin upstream closures over the recorded load edges (the
        // module keys each origin can see, including itself).
        let deps = self.module_deps.borrow();
        let mut raw_cache: HashMap<String, crate::fxhash::FxHashSet<String>> = HashMap::default();
        for pe in &self.extends {
            if raw_cache.contains_key(&pe.origin) {
                continue;
            }
            let seen = self.module_closure(&pe.origin);
            raw_cache.insert(pe.origin.clone(), seen);
        }
        // A `meta.load-css` or `@import` copy scope is visible to any origin
        // inside the copied subtree (the clone carries that subtree's own
        // extensions, plus any re-cloned embedded copy scopes).
        let copies = self.load_css_copies.borrow();
        // A meta.css() check sees only copies created by this include. The
        // final pass sees only edges reachable from the entrypoint, including
        // copies embedded in emitted modules. A reference is not a load edge.
        let main_reach = match copy_start {
            Some(start) => copies[start..].iter().map(|c| c.copy_key.clone()).collect(),
            None if self.extends.is_empty() => crate::fxhash::FxHashSet::default(),
            None => self.module_closure(""),
        };
        let copied: crate::fxhash::FxHashSet<_> = copies
            .iter()
            .filter(|c| main_reach.contains(&c.copy_key))
            .map(|c| c.source_module.clone())
            .collect();
        raw_cache.retain(|origin, _| main_reach.contains(origin) || copied.contains(origin));
        let cloned_from_map: HashMap<&str, &str> = copies
            .iter()
            .map(|c| (c.copy_key.as_str(), c.cloned_from.as_str()))
            .collect();
        let subtree_members = |roots: &[String]| -> crate::fxhash::FxHashSet<String> {
            let mut seen: crate::fxhash::FxHashSet<String> = crate::fxhash::FxHashSet::default();
            let mut stack: Vec<String> = Vec::new();
            for r in roots {
                if seen.insert(r.clone()) {
                    stack.push(r.clone());
                }
            }
            while let Some(k) = stack.pop() {
                if let Some(nexts) = deps.get(&k) {
                    for n in nexts {
                        if seen.insert(n.clone()) {
                            stack.push(n.clone());
                        }
                    }
                }
                if let Some(&cf) = cloned_from_map.get(k.as_str()) {
                    if seen.insert(cf.to_string()) {
                        stack.push(cf.to_string());
                    }
                }
            }
            seen
        };
        let mut copy_subtrees: Vec<crate::fxhash::FxHashSet<String>> = Vec::with_capacity(copies.len());
        for copy in copies.iter() {
            let allowed = subtree_members(&copy.subtree_roots);
            for (origin, set) in raw_cache.iter_mut() {
                if allowed.contains(origin.as_str()) && set.contains(&copy.cloned_from) {
                    set.insert(copy.copy_key.clone());
                }
            }
            copy_subtrees.push(allowed);
        }
        // An origin NOT reachable from the root tree (it was only ever
        // pulled in through `meta.load-css`) exists solely inside the
        // clones: its extensions apply to copy scopes only, never to the
        // main tree's module scopes (dart: such a module's extension store
        // never joins the root `_combineCss`). Keep the pre-retain closures
        // for `first_media_error` so module-internal extensions from load-css
        // subtrees still validate against their own module-local `sites`.
        let media_closures = if !copies.is_empty() {
            let snap = raw_cache.clone();
            let copy_keys: crate::fxhash::FxHashSet<&str> =
                copies.iter().map(|c| c.copy_key.as_str()).collect();
            for (origin, set) in raw_cache.iter_mut() {
                if !origin.is_empty() && !main_reach.contains(origin) {
                    set.retain(|s| copy_keys.contains(s.as_str()));
                }
            }
            Some(snap)
        } else {
            None
        };
        let private_scopes: HashMap<String, Vec<String>> = copies
            .iter()
            .map(|c| (c.copy_key.clone(), c.private_origins.clone()))
            .collect();
        drop(copies);
        drop(deps);
        let closure_cache: HashMap<String, std::rc::Rc<crate::fxhash::FxHashSet<String>>> = raw_cache
            .into_iter()
            .map(|(k, v)| (k, std::rc::Rc::new(v)))
            .collect();
        let mut extensions: Vec<crate::selector::Extension> = Vec::new();
        for (reg_idx, pe) in self.extends.iter().enumerate() {
            if !closure_cache.contains_key(&pe.origin) {
                continue;
            }
            let mut extenders = Vec::new();
            let mut extender_breaks = Vec::new();
            for (i, ext) in pe.extenders.iter().enumerate() {
                if let Some(c) = crate::selector::parse_complex_one(ext) {
                    // A bogus extender with a trailing combinator (`d +`) can't
                    // extend anything — dart-sass drops it (with a deprecation).
                    if c.trailing.is_empty() {
                        extenders.push(c);
                        extender_breaks.push(pe.extender_breaks.get(i).copied().unwrap_or(false));
                    }
                }
            }
            extensions.push(crate::selector::Extension {
                target: Some(pe.target.clone()),
                extenders,
                extender_breaks,
                optional: pe.optional,
                matched: std::rc::Rc::new(std::cell::Cell::new(false)),
                origin: pe.origin.clone(),
                reg_idx,
                derived: false,
                via_origin: None,
                origin_closure: std::rc::Rc::clone(&closure_cache[&pe.origin]),
            });
        }
        // Keep GLOBAL REGISTRATION ORDER (module eval order): a scope's own
        // extensions register before its downstream loaders', and foreign
        // modules follow first-load order — the incremental fold inserts each
        // later application's products closest to the source complex, which
        // reproduces dart's combine-time sequence (own products innermost,
        // foreign stores reverse-load in the OUTPUT). Same-module extenders
        // stay in document order for the merged per-store batches. (An
        // earlier descending-closure-size sort approximated this but
        // misplaced sibling stores with unequal upstream counts — bulma's
        // form vs elements modules.)

        // Per-module visibility: an extension's origin can rewrite a module's
        // CSS when that module is (transitively) loaded by the origin.
        // Parallel to the (sorted) extensions list.
        let mut origins: Vec<String> = extensions.iter().map(|e| e.origin.clone()).collect();
        let closures: HashMap<String, crate::fxhash::FxHashSet<String>> = closure_cache
            .iter()
            .map(|(k, v)| (k.clone(), (**v).clone()))
            .collect();

        // dart checks media contexts as extensions and selectors register,
        // which this deferred pass replays (see `first_media_error`). It needs
        // `extensions` in registration order, so it runs before any reorder.
        let media_err = {
            let copies = self.load_css_copies.borrow();
            let mut sites: Vec<SiteRef<'_>> = (self.placeholder_rules.iter().chain(&self.bogus_selectors))
                .map(TargetSite::site)
                .chain(self.empty_rules.iter().map(EmptyRule::site))
                .collect();
            struct ReplayedSite {
                orig_idx: usize,
                copy_idx: usize,
                media: Option<String>,
                media_span: Option<super::SourceSpan>,
                extend_base: usize,
            }
            let mut replayed: Vec<ReplayedSite> = Vec::new();
            if !copies.is_empty() {
                let base_count = sites.len();
                for (copy_idx, copy) in copies.iter().enumerate() {
                    if copy.media_unreachable || !main_reach.contains(&copy.copy_key) {
                        continue;
                    }
                    for (orig_idx, orig) in sites[..base_count].iter().enumerate() {
                        if orig.module() != copy.source_module {
                            continue;
                        }
                        let orig_queries = orig.media_queries();
                        let eff_media = if orig_queries.is_empty() {
                            copy.media.clone()
                        } else if copy.media_queries.is_empty() {
                            orig.media().map(str::to_string)
                        } else {
                            match merge_media_query_lists(&copy.media_queries, orig_queries) {
                                Some(m) if m.is_empty() => continue,
                                Some(m) => Some(media_context_key(&m, self.compressed())),
                                None => orig.media().map(str::to_string),
                            }
                        };
                        let media_span = orig.media_span().or(copy.media_span);
                        replayed.push(ReplayedSite {
                            orig_idx,
                            copy_idx,
                            media: eff_media,
                            media_span,
                            extend_base: copy.extend_base,
                        });
                    }
                }
                for r in &replayed {
                    let copy = &copies[r.copy_idx];
                    let site = sites[r.orig_idx].in_copy(
                        &copy.copy_key,
                        r.media.as_deref(),
                        r.media_span,
                        r.extend_base,
                        Some(&copy_subtrees[r.copy_idx]),
                    );
                    sites.push(site);
                }
            }
            let locate = |lines: &SrcLines, selectors: &[String], target: &crate::selector::Simple| {
                let file = if lines.map_file != 0 {
                    lines.map_file
                } else {
                    lines.file
                };
                let line = if lines.map_line != 0 {
                    lines.map_line
                } else {
                    lines.start
                };
                let (_, source) = self.file_diag.get((file as usize).checked_sub(1)?)?;
                let span = crate::selector::locate_compound(
                    source,
                    line as usize,
                    lines.start_col as usize + 1,
                    if lines.start != 0 { lines.start } else { line } as usize,
                    target,
                    selectors,
                )?;
                Some(super::SourceSpan { file, span })
            };
            first_media_error(
                &self.extends,
                &extensions,
                out,
                &sites,
                media_closures.as_ref().unwrap_or(&closures),
                &private_scopes,
                &self.media_context_aliases,
                &self.media_node_spans,
                &locate,
            )
        };
        if let Some((pos, message, conflict)) = media_err {
            return Err(self.media_conflict_error(pos, message, conflict));
        }
        // The store-merge order context: reverse load edges + first-load
        // ranks (an origin's registrations are contiguous, so its smallest
        // reg index is its load rank).
        let mut rev_deps: HashMap<String, Vec<String>> = HashMap::default();
        for (loader, loadeds) in self.module_deps.borrow().iter() {
            for loaded in loadeds {
                rev_deps.entry(loaded.clone()).or_default().push(loader.clone());
            }
        }
        let mut first_reg: HashMap<String, usize> = HashMap::default();
        for (i, pe) in self.extends.iter().enumerate() {
            first_reg.entry(pe.origin.clone()).or_insert(i);
        }
        let has_import_clones = !copied.is_empty()
            || rev_deps
                .keys()
                .any(|k| main_reach.contains(k) && (k.contains("#import") || k.contains("#copy")));
        if has_import_clones {
            // Legacy order for @import-mixed compiles (the store-merge model
            // below assumes pure-@use module identity): downstream-first by
            // closure size, stable within a module.
            let mut keyed: Vec<(usize, crate::selector::Extension, String)> = extensions
                .into_iter()
                .zip(origins)
                .map(|(e, o)| (closure_cache.get(&o).map_or(0, |c| c.len()), e, o))
                .collect();
            keyed.sort_by_key(|(n, _, _)| std::cmp::Reverse(*n));
            extensions = keyed.iter().map(|(_, e, _)| e.clone()).collect();
            origins = keyed.into_iter().map(|(_, _, o)| o).collect();
        }
        let mut order = ExtendOrderCtx {
            rev_deps,
            first_reg,
            has_import_clones,
            last_rule_free: Vec::new(),
        };
        rewrite_nodes_scoped(
            out,
            "",
            &extensions,
            &origins,
            &closures,
            &private_scopes,
            &mut order,
        );

        // Report the first unmatched non-optional extend. A target that only
        // appears in an omitted bogus-combinator rule still counts as found
        // (dart extends it; the result is bogus too and is omitted).
        let mut ext_by_reg: Vec<Option<&crate::selector::Extension>> = vec![None; self.extends.len()];
        for ext in &extensions {
            ext_by_reg[ext.reg_idx] = Some(ext);
        }
        let copies = self.load_css_copies.borrow();
        for (reg_idx, pe) in self.extends.iter().enumerate() {
            let Some(ext) = ext_by_reg[reg_idx] else {
                continue;
            };
            // A private placeholder (`%-x`/`%_x`) is only visible within its
            // own module (or a caller that spliced it via `meta.load-css` /
            // module-loading `@import`); any other target is visible across
            // the extension's module closure.
            let private = matches!(&pe.target,
                crate::selector::Simple::Placeholder(n) if n.starts_with('-') || n.starts_with('_'));
            if !ext.optional
                && !ext.matched.get()
                && !self
                    .placeholder_rules
                    .iter()
                    .chain(&self.bogus_selectors)
                    .map(TargetSite::site)
                    .chain(self.empty_rules.iter().map(EmptyRule::site))
                    .any(|p| {
                        let visible = if private {
                            p.module() == ext.origin
                                || copies.iter().any(|c| {
                                    c.source_module == p.module()
                                        && c.private_origins.iter().any(|o| o == &ext.origin)
                                })
                        } else {
                            ext.origin_closure.contains(p.module())
                                || copies.iter().any(|c| {
                                    c.source_module == p.module() && ext.origin_closure.contains(&c.copy_key)
                                })
                        };
                        visible && p.contains(&pe.target)
                    })
            {
                return Err(Error::at(
                    format!(
                        "The target selector was not found.\nUse \"@extend {} !optional\" to avoid this error.",
                        pe.target_str
                    ),
                    pe.pos,
                ));
            }
        }
        Ok(())
    }

    /// `@include meta.load-css($url, $with: (...))`: load the module at `$url`
    /// and emit its CSS into the current sink, optionally configuring it with
    /// `$with`. Unlike `@use`, it binds no namespace and exposes no members; it
    /// reuses the shared `load_module` machinery (cache, cycle guard, CSS emit).
    pub(super) fn exec_load_css(
        &mut self,
        args: &[CallArg],
        content: Option<Rc<[Stmt]>>,
        pos: Pos,
        parents: &[String],
        sink: &mut Sink<'_>,
    ) -> Result<(), Error> {
        let (pos_args, named, _) = self.eval_call_args(args)?;
        self.load_css_evaled(pos_args, named, content, pos, parents, sink)
    }

    /// `meta.load-css` with its arguments already evaluated — the form a
    /// first-class reference to it arrives in (`meta.apply(meta.get-mixin(
    /// "load-css"), …)`).
    pub(super) fn load_css_evaled(
        &mut self,
        pos_args: Vec<Value>,
        named: Vec<(String, Value)>,
        content: Option<Rc<[Stmt]>>,
        pos: Pos,
        parents: &[String],
        sink: &mut Sink<'_>,
    ) -> Result<(), Error> {
        if content.is_some() {
            return Err(Error::at(
                "Mixin doesn't accept a content block.".to_string(),
                pos,
            ));
        }
        self.meta_load(&pos_args, &named, pos, Some((parents, sink)))?;
        Ok(())
    }

    pub(super) fn meta_load(
        &mut self,
        pos_args: &[Value],
        named: &[(String, Value)],
        pos: Pos,
        output: Option<(&[String], &mut Sink<'_>)>,
    ) -> Result<ModuleRef, Error> {
        let mut iter = pos_args.iter().cloned();
        let mut url_val = iter.next();
        let mut with_val = iter.next();
        if iter.next().is_some() {
            return Err(Error::at(
                "Only 2 arguments allowed, but 3 were passed.".to_string(),
                pos,
            ));
        }
        for (n, v) in named.iter().cloned() {
            match n.as_str() {
                "url" => url_val = Some(v),
                "with" => with_val = Some(v),
                other => return Err(Error::at(format!("No argument named ${other}."), pos)),
            }
        }
        let url = match url_val {
            Some(Value::Str(s)) => s.text,
            Some(other) => {
                return Err(Error::at(
                    format!("$url: {} is not a string.", other.to_inspect_message()),
                    pos,
                ))
            }
            None => return Err(Error::at("Missing argument $url.".to_string(), pos)),
        };
        // Build the configuration from the `$with` map (string keys → variables).
        let mut config: HashMap<String, (Value, bool)> = HashMap::default();
        match with_val.take() {
            None | Some(Value::Null) => {}
            // An empty literal `()` parses as an empty list, not a map.
            Some(Value::List(l)) if l.items.is_empty() => {}
            Some(Value::Map(m)) => {
                for (k, v) in m.entries.as_ref().clone() {
                    let key = match k {
                        Value::Str(s) => normalize_var_name(&s.text).into_owned(),
                        other => {
                            return Err(Error::at(
                                format!("$with key: {} is not a string.", other.to_inspect_message()),
                                pos,
                            ))
                        }
                    };
                    // Dash/underscore-insensitive: `a-b` and `a_b` collide.
                    if config.contains_key(&key) {
                        return Err(Error::at(
                            format!("The variable ${key} was configured twice."),
                            pos,
                        ));
                    }
                    config.insert(key, (v.without_slash(), false));
                }
            }
            Some(other) => {
                return Err(Error::at(
                    format!("$with: {} is not a map.", other.to_inspect_message()),
                    pos,
                ))
            }
        }
        // A built-in `sass:*` module emits no CSS (and can't be configured).
        if let Some(m) = url.strip_prefix("sass:") {
            if let Some(module) = crate::builtins::module_name(m) {
                if !config.is_empty() {
                    return Err(Error::at(
                        format!("Built-in module sass:{m} can't be configured."),
                        pos,
                    ));
                }
                return Ok(ModuleRef::Builtin(module));
            }
            return Err(Error::at("Can't find stylesheet to import.".to_string(), pos));
        }
        let conf_keys: Vec<String> = config.keys().cloned().collect();
        // Evaluate the module into a fresh TOP-LEVEL buffer so its body runs in
        // its own top-level context — a module top-level declaration errors no
        // matter where load-css is invoked (dart-sass) — then splice the emitted
        // nodes into the caller's position.
        let mut buf: Vec<OutNode> = Vec::new();
        let (parents, mode) = match &output {
            Some((parents, _)) => (*parents, LoadMode::LoadCss),
            None => (&[][..], LoadMode::Reference),
        };
        let (module, consumed) = {
            let mut module_sink = Sink::Top(&mut buf);
            let config_id = if config.is_empty() {
                0
            } else {
                self.fresh_config_id()
            };
            self.load_module(&url, config, config_id, pos, parents, mode, &mut module_sink)?
        };
        if conf_keys.iter().any(|k| !consumed.contains(k)) {
            return Err(Error::at(
                "This variable was not declared with !default in the @used module.".to_string(),
                pos,
            ));
        }
        if let Some((_, sink)) = output {
            splice_nodes(sink, buf);
        }
        Ok(ModuleRef::User(module))
    }

    pub(super) fn css_evaled(
        &mut self,
        args: Vec<Value>,
        named: Vec<(String, Value)>,
        content: Option<Rc<[Stmt]>>,
        pos: Pos,
        parents: &[String],
        sink: &mut Sink<'_>,
    ) -> Result<(), Error> {
        if content.is_some() {
            return Err(Error::at("Mixin doesn't accept a content block.", pos));
        }
        crate::builtins::verify_css_mixin_args(&args, &named, pos)?;
        let value = args.first().unwrap_or_else(|| &named[0].1);
        if let ModuleRef::User(module) = self.module_ref(value, pos)? {
            let nodes = self.explicit_css_copy(&module.key)?;
            let nodes = regroup_load_css_copy(nodes, &mut false);
            splice_nodes(sink, reparent_nodes(nodes, parents));
        }
        Ok(())
    }

    /// Install a saved environment snapshot, returning the displaced one to
    /// restore afterwards.
    pub(super) fn install_env(&mut self, env: ContentEnv) -> ContentEnv {
        ContentEnv {
            scopes: std::mem::replace(&mut self.scopes, env.scopes),
            var_spans: std::mem::replace(&mut self.var_spans, env.var_spans),
            scope_semi_global: std::mem::replace(&mut self.scope_semi_global, env.scope_semi_global),
            functions: std::mem::replace(&mut self.functions, env.functions),
            mixins: std::mem::replace(&mut self.mixins, env.mixins),
            used_modules: std::mem::replace(&mut self.used_modules, env.used_modules),
            star_modules: std::mem::replace(&mut self.star_modules, env.star_modules),
            used_user_modules: std::mem::replace(&mut self.used_user_modules, env.used_user_modules),
            star_user_modules: std::mem::replace(&mut self.star_user_modules, env.star_user_modules),
        }
    }

    /// Clone the current per-module environment (for capturing a content block's
    /// call-site closure).
    pub(super) fn snapshot_env(&mut self) -> ContentEnv {
        // Like a callable's closure, the snapshot SHARES its frames with the
        // chain it was taken from, so they have to exist first.
        materialize_fn_frames(&mut self.functions);
        materialize_fn_frames(&mut self.mixins);
        ContentEnv {
            scopes: self.scopes.clone(),
            var_spans: self.var_spans.clone(),
            scope_semi_global: self.scope_semi_global.clone(),
            functions: self.functions.clone(),
            mixins: self.mixins.clone(),
            used_modules: self.used_modules.clone(),
            star_modules: self.star_modules.clone(),
            used_user_modules: self.used_user_modules.clone(),
            star_user_modules: self.star_user_modules.clone(),
        }
    }

    /// Process a `@use "<url>" [as ns|as *] [with (...)];` for a built-in
    /// `sass:*` module or a user stylesheet.
    #[allow(clippy::too_many_arguments)]
    pub(super) fn exec_use(
        &mut self,
        url: &str,
        namespace: Option<&str>,
        star: bool,
        config: &[crate::ast::ConfigEntry],
        pos: Pos,
        parents: &[String],
        sink: &mut Sink<'_>,
    ) -> Result<(), Error> {
        // Built-in `sass:<mod>` modules.
        if let Some(m) = url.strip_prefix("sass:") {
            let Some(module) = crate::builtins::module_name(m) else {
                return Err(Error::at("Can't find stylesheet to import.".to_string(), pos));
            };
            if !config.is_empty() {
                return Err(Error::at(
                    "Built-in modules can't be configured.".to_string(),
                    pos,
                ));
            }
            if star {
                if !self.star_modules.contains(&module) {
                    Rc::make_mut(&mut self.star_modules).push(module);
                }
                return Ok(());
            }
            let ns = namespace.unwrap_or(module).to_string();
            self.check_namespace_free(&ns, pos)?;
            Rc::make_mut(&mut self.used_modules).insert(ns, module);
            return Ok(());
        }

        // A user stylesheet module.
        let conf = self.eval_config(config)?;
        let conf_keys: Vec<String> = conf.keys().cloned().collect();
        let config_id = if conf.is_empty() {
            0
        } else {
            self.fresh_config_id()
        };
        // `parents` is only non-empty when this `@use` sits at the top of a
        // sheet imported INSIDE a style rule: the module still evaluates in a
        // clean context, but its emitted CSS joins the importing rule's
        // selectors (dart nests the whole import subtree's CSS —
        // nested_import_into_use).
        // The load runs under a diagnostic `@use` frame so an error anywhere
        // in the module (parse or eval) carries the loader chain
        // (dart: `_mod.scss 3:19  @use` / `main.scss 1:1  root stylesheet`).
        let saved_member = self.enter_call(pos, 0, Rc::from("@use"));
        let result = self.load_module(url, conf, config_id, pos, parents, LoadMode::Use, sink);
        self.leave_call(saved_member);
        let (module, consumed) = result?;
        // Any configured variable the module did not consume via a `!default`
        // declaration is an error.
        if conf_keys.iter().any(|k| !consumed.contains(k)) {
            return Err(Error::at(
                "This variable was not declared with !default in the @used module.".to_string(),
                pos,
            ));
        }
        if star {
            // A member the new global module exposes that the current sheet
            // already defines at the top level is a conflict.
            if let Some(g) = self.scopes.first() {
                for name in module.vars.borrow().keys() {
                    if !is_private_member(name) && g.borrow().contains_key(name) {
                        return Err(Error::at(
                            format!(
                                "This module and the new module both define a variable named \"${name}\"."
                            ),
                            pos,
                        ));
                    }
                }
            }
            // `@use`ing the same module twice as `*` is idempotent (no
            // ambiguity), so de-duplicate by module identity.
            let ptr = Rc::as_ptr(&module);
            if !self.star_user_modules.iter().any(|m| Rc::as_ptr(m) == ptr) {
                Rc::make_mut(&mut self.star_user_modules).push(module);
            }
            return Ok(());
        }
        let ns = match namespace {
            Some(n) => n.to_string(),
            None => default_namespace(url, pos)?,
        };
        self.check_namespace_free(&ns, pos)?;
        Rc::make_mut(&mut self.used_user_modules).insert(ns, module);
        Ok(())
    }

    /// Reject a namespace already bound by another `@use` in the same sheet.
    fn check_namespace_free(&self, ns: &str, pos: Pos) -> Result<(), Error> {
        if self.used_modules.contains_key(ns) || self.used_user_modules.contains_key(ns) {
            return Err(Error::at(
                format!("There's already a module with namespace \"{ns}\"."),
                pos,
            ));
        }
        Ok(())
    }

    /// Evaluate a `with (...)` configuration clause into a name -> (value,
    /// is_default) map.
    fn eval_config(
        &mut self,
        config: &[crate::ast::ConfigEntry],
    ) -> Result<HashMap<String, (Value, bool)>, Error> {
        let mut map = HashMap::default();
        for entry in config {
            let v = self.eval_expr(&entry.value)?.without_slash();
            // Variable names are dash/underscore-insensitive: store the
            // canonical (dashed) form so `$a_b` and `$a-b` configure the same
            // variable. A duplicate key is an error.
            let key = normalize_var_name(&entry.name).into_owned();
            if map.contains_key(&key) {
                return Err(Error::unpositioned(format!(
                    "The variable ${} was configured twice.",
                    entry.name
                )));
            }
            map.insert(key, (v, entry.is_default));
        }
        Ok(map)
    }

    /// Load (and cache) a user module: resolve its URL, evaluate it once into an
    /// isolated environment with `config` applied to its `!default` variables,
    /// emit its CSS into `sink`, and return the shared module instance plus the
    /// list of config keys the module consumed (for `@forward ... with`
    /// pass-through).
    /// Collect a module's full subtree CSS (dependencies upstream-first,
    /// each module once), un-wrapping embedded module-scope nodes — used for
    /// `meta.load-css`, which re-emits the whole subtree at the call site
    /// (dart `_combineCss` with `clone: true`).
    /// A fresh explicit-configuration identity.
    fn fresh_config_id(&self) -> usize {
        let n = self.config_id_counter.get() + 1;
        self.config_id_counter.set(n);
        n
    }

    /// Allocate a fresh synthetic copy scope for `cloned_from` (either a real
    /// module key or an earlier copy key), recording caller load-edge visibility
    /// and private-placeholder origins in `self.load_css_copies`.
    fn alloc_copy_scope(&self, cloned_from: &str, subtree_root: &str, is_import: bool) -> (String, usize) {
        let n = self.copy_counter.get() + 1;
        self.copy_counter.set(n);
        let caller = self.current_module.clone();
        let (source_module, mut private_origins, prev_queries, prev_media_span, prev_unreachable) = {
            let copies = self.load_css_copies.borrow();
            if let Some(prev) = copies.iter().find(|c| c.copy_key == cloned_from) {
                (
                    prev.source_module.clone(),
                    prev.private_origins.clone(),
                    prev.media_queries.clone(),
                    prev.media_span,
                    prev.media_unreachable,
                )
            } else {
                (
                    cloned_from.to_string(),
                    vec![cloned_from.to_string()],
                    Vec::new(),
                    None,
                    false,
                )
            }
        };
        if !private_origins.iter().any(|o| o == &caller) {
            private_origins.push(caller.clone());
        }
        let caller_media_span = self.media_queries.last().and_then(|q| q.span);
        let (media_queries, media_span, media_unreachable) = if prev_unreachable {
            (Vec::new(), None, true)
        } else if prev_queries.is_empty() {
            (self.media_queries.clone(), caller_media_span, false)
        } else if self.media_queries.is_empty() {
            (prev_queries, prev_media_span, false)
        } else {
            match merge_media_query_lists(&self.media_queries, &prev_queries) {
                Some(m) if m.is_empty() => (Vec::new(), None, true),
                Some(m) => (m, prev_media_span.or(caller_media_span), false),
                None => (prev_queries, prev_media_span.or(caller_media_span), false),
            }
        };
        let media = (!media_queries.is_empty()).then(|| media_context_key(&media_queries, self.compressed()));
        let tag = if is_import { "#import" } else { "#copy" };
        let copy_key = format!("{source_module}{tag}{n}");
        self.module_deps
            .borrow_mut()
            .entry(caller)
            .or_default()
            .insert(copy_key.clone());
        let mut copies = self.load_css_copies.borrow_mut();
        let idx = copies.len();
        copies.push(LoadCssCopy {
            copy_key: copy_key.clone(),
            cloned_from: cloned_from.to_string(),
            source_module,
            subtree_roots: vec![subtree_root.to_string()],
            private_origins,
            media,
            media_queries,
            media_span,
            media_unreachable,
            extend_base: self.extends.len(),
        });
        (copy_key, idx)
    }

    /// Clone `nodes` for a copy subtree, allocating fresh copy scopes for any
    /// nested `ModuleScope` wrappers (recursing into `@media` / at-rule bodies).
    /// When `skip_plain_scopes` is true, plain dependency `ModuleScope`s at
    /// this level are omitted because `walk_subtree` already emitted them via
    /// `module_dep_order`.
    fn reclone_nodes(
        &self,
        nodes: &[OutNode],
        subtree_root: &str,
        is_import: bool,
        skip_plain_scopes: bool,
        created: &mut Vec<usize>,
        recloned_sources: &mut crate::fxhash::FxHashSet<String>,
    ) -> Vec<OutNode> {
        let mut out = Vec::with_capacity(nodes.len());
        for n in nodes {
            match n {
                OutNode::ModuleScope { key: k, nodes: inner } => {
                    if k.contains("#copy") || k.contains("#import") || !skip_plain_scopes {
                        let (new_key, idx) = self.alloc_copy_scope(k, subtree_root, is_import);
                        created.push(idx);
                        recloned_sources.insert(k.clone());
                        let cloned_inner = self.reclone_nodes(
                            inner,
                            subtree_root,
                            is_import,
                            false,
                            created,
                            recloned_sources,
                        );
                        out.push(OutNode::ModuleScope {
                            key: new_key,
                            nodes: cloned_inner,
                        });
                    }
                }
                OutNode::AtRule(ar) => {
                    let body = self.reclone_nodes(
                        &ar.body,
                        subtree_root,
                        is_import,
                        false,
                        created,
                        recloned_sources,
                    );
                    out.push(OutNode::at_rule(
                        ar.name.clone(),
                        ar.prelude.clone(),
                        body,
                        ar.kind,
                        ar.lines,
                    ));
                }
                other => out.push(other.clone()),
            }
        }
        out
    }

    fn walk_subtree(
        &self,
        key: &str,
        subtree_root: &str,
        is_import: bool,
        visited: &mut HashMap<String, Vec<usize>>,
        reused: &mut crate::fxhash::FxHashSet<String>,
        out: &mut Vec<OutNode>,
    ) {
        if let Some(existing_indices) = visited.get(key).cloned() {
            if reused.insert(key.to_string()) {
                let caller = self.current_module.clone();
                {
                    let mut copies = self.load_css_copies.borrow_mut();
                    let mut caller_deps = self.module_deps.borrow_mut();
                    let entry = caller_deps.entry(caller).or_default();
                    for idx in existing_indices {
                        if let Some(copy) = copies.get_mut(idx) {
                            if !copy.subtree_roots.iter().any(|r| r == subtree_root) {
                                copy.subtree_roots.push(subtree_root.to_string());
                            }
                            entry.insert(copy.copy_key.clone());
                        }
                    }
                }
                let deps = self
                    .module_dep_order
                    .borrow()
                    .get(key)
                    .cloned()
                    .unwrap_or_default();
                for d in deps {
                    self.walk_subtree(&d, subtree_root, is_import, visited, reused, out);
                }
            }
            return;
        }
        visited.insert(key.to_string(), Vec::new());
        let deps = self
            .module_dep_order
            .borrow()
            .get(key)
            .cloned()
            .unwrap_or_default();
        for d in deps {
            self.walk_subtree(&d, subtree_root, is_import, visited, reused, out);
        }
        let module = self.module_cache.borrow().get(key).cloned();
        if let Some(module) = module {
            let mut created = Vec::new();
            let mut recloned_sources = crate::fxhash::FxHashSet::default();
            let mut own_nodes = self.reclone_nodes(
                &module.css,
                subtree_root,
                is_import,
                true,
                &mut created,
                &mut recloned_sources,
            );
            // Re-clone any metadata-only embedded copies (e.g. empty placeholder modules
            // loaded via `meta.load-css` that emitted no `ModuleScope` node into `css`).
            let key_deps = self.module_deps.borrow().get(key).cloned();
            if let Some(key_deps) = key_deps {
                let missing: Vec<String> = self
                    .load_css_copies
                    .borrow()
                    .iter()
                    .filter(|c| key_deps.contains(&c.copy_key) && !recloned_sources.contains(&c.copy_key))
                    .map(|c| c.copy_key.clone())
                    .collect();
                for k in missing {
                    let (_, idx) = self.alloc_copy_scope(&k, subtree_root, is_import);
                    created.push(idx);
                }
            }
            let mut had_leading_blank = false;
            while matches!(own_nodes.first(), Some(OutNode::Blank)) {
                own_nodes.remove(0);
                had_leading_blank = true;
            }
            // Always allocate a copy scope even when `own_nodes` is empty so
            // empty-rule-only modules (e.g. `%-empty {}`) still record visibility.
            let (copy_key, idx) = self.alloc_copy_scope(key, subtree_root, is_import);
            created.push(idx);
            if !own_nodes.is_empty() {
                if had_leading_blank && !out.is_empty() && !matches!(out.last(), Some(OutNode::Blank)) {
                    out.push(OutNode::Blank);
                }
                out.push(OutNode::ModuleScope {
                    key: copy_key,
                    nodes: own_nodes,
                });
            }
            visited.insert(key.to_string(), created);
        }
    }

    /// `nodes`, a module's CSS about to enter the main tree for the first time,
    /// with each embedded dependency (the `ModuleScope` its own first
    /// evaluation wrapped a first-loaded module in) resolved against that
    /// tree: one already emitted there is dropped, any other is marked emitted
    /// and kept, its own embedded dependencies likewise.
    fn claim_embedded(&self, nodes: Vec<OutNode>) -> Vec<OutNode> {
        let mut out = Vec::with_capacity(nodes.len());
        // A dropped dependency takes the group separator after it along, or
        // the module's own CSS would open on a second blank line.
        let mut dropped = false;
        for node in nodes {
            if dropped && matches!(node, OutNode::Blank) {
                continue;
            }
            dropped = false;
            match node {
                // A copy's key names no cached module, so it stays as is; a
                // canonical URL may itself contain `#`.
                OutNode::ModuleScope { key, nodes } => {
                    let dep = self.module_cache.borrow().get(&key).cloned();
                    match dep {
                        Some(dep) if dep.emitted_main.get() => dropped = true,
                        Some(dep) => {
                            dep.emitted_main.set(true);
                            let nodes = self.claim_embedded(nodes);
                            out.push(OutNode::ModuleScope { key, nodes });
                        }
                        None => out.push(OutNode::ModuleScope { key, nodes }),
                    }
                }
                other => out.push(other),
            }
        }
        out
    }

    // Dart Sass 1.109.0 (2026-12-25) combines each explicit CSS include
    // independently, even inside a legacy import or a buffered reference.
    // Check the copy before reparenting. The final pass still needs the
    // original nodes to apply extensions registered later by the caller.
    fn explicit_css_copy(&mut self, key: &str) -> Result<Vec<OutNode>, Error> {
        let start = self.load_css_copies.borrow().len();
        let import = self.import_clone.take();
        let nodes = self.clone_module_css(key);
        self.import_clone = import;
        let copies = self.load_css_copies.borrow();
        let needs_check = self
            .extends
            .iter()
            .any(|e| copies[start..].iter().any(|c| c.source_module == e.origin));
        drop(copies);
        if needs_check {
            self.apply_extends(&mut nodes.clone(), Some(start))?;
        }
        Ok(nodes)
    }

    /// The per-module copy scopes and subtree CSS for one forced re-emit. Inside
    /// a module-loading `@import`, all loads share the import's visited map (a
    /// diamond's shared upstream emits once per import); a `meta.load-css` call
    /// gets a fresh walk.
    fn clone_module_css(&mut self, key: &str) -> Vec<OutNode> {
        let state = self.import_clone.take();
        if let Some(mut visited) = state {
            let mut out = Vec::new();
            let mut reused = crate::fxhash::FxHashSet::default();
            self.walk_subtree(key, key, true, &mut visited, &mut reused, &mut out);
            trim_leading_blanks(&mut out);
            self.import_clone = Some(visited);
            out
        } else {
            let mut out = Vec::new();
            let mut visited = HashMap::default();
            let mut reused = crate::fxhash::FxHashSet::default();
            self.walk_subtree(key, key, false, &mut visited, &mut reused, &mut out);
            trim_leading_blanks(&mut out);
            out
        }
    }

    #[allow(clippy::too_many_arguments)]
    fn load_module(
        &mut self,
        url: &str,
        config: HashMap<String, (Value, bool)>,
        config_id: usize,
        pos: Pos,
        parents: &[String],
        mode: LoadMode,
        sink: &mut Sink<'_>,
    ) -> Result<(Rc<Module>, Vec<String>), Error> {
        // Inside a module-loading `@import`, every load re-emits as a clone.
        // A TRUE `meta.load-css` call (not an @import clone): dart re-visits
        // the combined css node-by-node, so every re-visited top-level style
        // rule re-acquires isGroupEnd — the copy's rules blank-separate like
        // freshly written ones (reveal.js print/pdf.scss).
        let is_load_css = mode == LoadMode::LoadCss;
        let force_reemit = mode != LoadMode::Use || self.import_clone.is_some();
        let importer = self.options.importer;
        // The caller's importer runs OUTSIDE the arena scope: anything it
        // allocates (e.g. a cache of paths it owns) must survive past this
        // compile's arena reset, so route its allocations to the system
        // allocator. The returned `String`s are then deep-copied into the arena
        // below by the parse/eval pipeline.
        let paused = crate::arena::pause();
        // Phase 1 of resolution: canonicalize, inside the arena pause so the
        // importer's owned allocations survive this compile's arena reset.
        // `@use`/`@forward` never consider import-only files.
        //
        // Phase 2 (`load`) used to run here too, unconditionally. It is now
        // deferred past the module-cache probe below, because the canonical URL
        // is the cache key and a hit never reads the loaded text: a second
        // `@use` of an already-evaluated module re-emits nothing and re-parses
        // nothing, so reading the file again is a syscall spent on a string
        // that is dropped. dart-sass caches the same way and at the same
        // granularity -- `ImportCache.importCanonical` memoizes per canonical
        // URL, not per edge -- and this file's `@import` path already probes
        // `import_cache` ahead of both phases.
        let phase1 = match importer {
            Some(imp) => {
                let ctx = CanonicalizeContext {
                    from_import: false,
                    containing_url: Some(&self.current_canonical),
                };
                match imp.canonicalize(url, &ctx) {
                    Err(e) => return Err(Error::at(e.message, pos)),
                    Ok(None) => None,
                    // The key is built inside the pause: it outlives this
                    // compile's arena reset in `module_cache`. `imp` rides
                    // along so phase 2 cannot be handed a different importer
                    // than the one that produced `canon`.
                    Ok(Some(canon)) => Some((canon.as_str().to_string(), canon, imp)),
                }
            }
            None => None,
        };
        drop(paused);
        let (key, canon, imp) = match phase1 {
            Some(triple) => triple,
            None => {
                return Err(Error::at("Can't find stylesheet to import.".to_string(), pos));
            }
        };
        // The cache probe, and phase 2 only on a miss. Both sit ABOVE the sink
        // mutation below on purpose: popping the pre-module comment run is an
        // edit to the output, and an error out of `load` must not leave it
        // already popped.
        let cached = self.module_cache.borrow().get(&key).cloned();
        let loaded = if cached.is_some() {
            None
        } else {
            let paused = crate::arena::pause();
            let res = match imp.load(&canon) {
                Err(e) => return Err(Error::at(e.message, pos)),
                Ok(v) => v,
            };
            drop(paused);
            match res {
                Some(res) => Some((res.contents, res.syntax, res.source_map_url)),
                None => {
                    return Err(Error::at("Can't find stylesheet to import.".to_string(), pos));
                }
            }
        };
        // Pop the comment run textually preceding this `@use`/`@forward` so
        // each outcome below can put it back in front of the module's CSS.
        // dart-sass 1.104.1 emits such a comment exactly ONCE: up to 1.104.0 a
        // repeat edge into an already-loaded module re-emitted the comments
        // that preceded its first load, which is the duplication that release
        // fixed.
        let own_run: Vec<OutNode> = match sink {
            Sink::Top(out) => {
                let mut i = out.len();
                while i > 0 && matches!(out[i - 1], OutNode::Comment(..) | OutNode::Blank) {
                    i -= 1;
                }
                out.split_off(i)
            }
            _ => Vec::new(),
        };
        fn push_run(sink: &mut Sink<'_>, run: Vec<OutNode>) {
            if let Sink::Top(out) = sink {
                out.extend(run);
            }
        }
        // A module evaluated once and cached is shared; its CSS is NOT
        // re-emitted. Re-loading it with configuration is an error — unless the
        // configuration targets no variable the module actually defines (a
        // module with no configurable variables may be loaded with or without
        // config). The keys it *does* define count as consumed for the caller.
        if let Some(existing) = cached {
            let consumed: Vec<String> = config
                .keys()
                .filter(|k| existing.var(k).is_some())
                .cloned()
                .collect();
            if !consumed.is_empty() {
                // An *implicit* configuration (an `@import`'s visible
                // variables) silently reuses the already-evaluated module —
                // `$a: changed; @import "fwd"` keeps the first load's values
                // (dart `Configuration.implicit`) — and re-emits its CSS at
                // this import site (dart clones the module's CSS per import).
                if self.config_is_implicit {
                    self.module_deps
                        .borrow_mut()
                        .entry(self.current_module.clone())
                        .or_default()
                        .insert(key.clone());
                    {
                        let mut ord = self.module_dep_order.borrow_mut();
                        let v = ord.entry(self.current_module.clone()).or_default();
                        if !v.contains(&key) {
                            v.push(key.clone());
                        }
                    }
                    push_run(sink, own_run);
                    splice_nodes(
                        sink,
                        vec![OutNode::ModuleScope {
                            key: key.clone(),
                            nodes: reparent_nodes(existing.css.clone(), parents),
                        }],
                    );
                    return Ok((existing, consumed));
                }
                // A configuration distributed through several forwards keeps
                // its ORIGINAL identity: re-reaching an already-loaded module
                // with the same original silently reuses it (dart-sass
                // sameOriginal).
                if config_id != 0 && existing.config_origin.get() == config_id {
                    push_run(sink, own_run);
                    return Ok((existing, consumed));
                }
                return Err(Error::at(
                    "This module was already loaded, so it can't be configured using \"with\".".to_string(),
                    pos,
                ));
            }
            // The cached module consumed nothing (it defines none of the
            // configured variables); the caller's own/forwarded handling decides
            // whether the leftover configuration is an error. `meta.load-css`
            // still re-emits the cached CSS at the call site — WITHOUT a load
            // edge to the base module (the caller only gains the copy edge, so
            // a module pulled in solely through load-css never joins the main
            // tree's extension reachability).
            if !force_reemit {
                self.module_deps
                    .borrow_mut()
                    .entry(self.current_module.clone())
                    .or_default()
                    .insert(key.clone());
                let mut ord = self.module_dep_order.borrow_mut();
                let v = ord.entry(self.current_module.clone()).or_default();
                if !v.contains(&key) {
                    v.push(key.clone());
                }
            }
            // A repeat edge emits nothing of its own: this site's comments stay
            // in place, and dart-sass 1.104.1 no longer re-emits the ones that
            // preceded the module's first load.
            push_run(sink, own_run);
            if mode == LoadMode::Reference {
                return Ok((existing, consumed));
            }
            if force_reemit {
                // A `meta.load-css` copy re-emits the module's whole SUBTREE
                // at the call site with per-module copy scopes: the caller's
                // extensions apply to them (caller -> copy edges), each module's
                // own extensions apply to its own clone, and other loaders'
                // extensions do not (dart `_combineCss` with `clone: true`).
                let nodes = if is_load_css {
                    regroup_load_css_copy(self.explicit_css_copy(&key)?, &mut false)
                } else {
                    self.clone_module_css(&key)
                };
                splice_nodes(sink, reparent_nodes(nodes, parents));
            } else if !existing.emitted_main.get() {
                // First loaded inside an import/load-css clone: this plain
                // load is the module's first appearance in the MAIN tree.
                // Its own first evaluation embedded the dependencies it loaded
                // first; one already in the main tree by now is dropped, the
                // rest are claimed for it, so each lands there once.
                let nodes = match self.outside_main.last_mut() {
                    None => {
                        existing.emitted_main.set(true);
                        Some(self.claim_embedded(existing.css.clone()))
                    }
                    // Outside it, a module the CSS being built already embeds
                    // is not embedded again: each repeat edge would clone its
                    // whole tree once more, exponentially down a chain.
                    Some(frame) => frame.insert(key.clone()).then(|| {
                        frame.extend(existing.embedded.iter().cloned());
                        existing.css.clone()
                    }),
                };
                if let Some(nodes) = nodes {
                    splice_nodes(
                        sink,
                        vec![OutNode::ModuleScope {
                            key: key.clone(),
                            nodes: reparent_nodes(nodes, parents),
                        }],
                    );
                }
            }
            return Ok((existing, Vec::new()));
        }
        // Guard against a load cycle.
        if self.loading.iter().any(|p| p == &key) {
            return Err(Error::at(
                "Module loop: this module is already being loaded.".to_string(),
                pos,
            ));
        }
        // Past the cache-hit block, every branch of which returns, so phase 2
        // ran and this is `Some`. Erring rather than unwrapping keeps a later
        // edit to that block from turning a missed `return` into a panic.
        let Some((src, syntax, source_map_url)) = loaded else {
            return Err(Error::at("Can't find stylesheet to import.".to_string(), pos));
        };
        // The display URL a snippet/frame shows for this file.
        let diag_url = self.module_diag_url(url, &key);
        // One shared copy of the module's text: for the source-map table, for
        // the module's own evaluation context, and — through that context —
        // for the `MixinOrigin` every callable defined in the file captures,
        // which is what a later cross-module invocation renders against.
        // Nothing reads it when diagnostics and source maps are both off, so
        // skip the copy.
        let text: Rc<str> = if self.diag_enabled() || self.options.source_map {
            Rc::from(src.as_str())
        } else {
            Rc::from("")
        };
        if self.options.source_map {
            self.file_texts.insert(key.clone(), Rc::clone(&text));
        }
        // A loaded sheet is validated like the entry (a misplaced `@import`
        // in a mixin body is dart's "This at-rule is not allowed here.");
        // plain CSS has nothing to validate.
        let parsed = parse_with_syntax(&src, syntax).and_then(|sheet| {
            if !matches!(syntax, Syntax::Css) {
                super::validate_declarations(&sheet)?;
            }
            Ok(sheet)
        });
        let sheet = match parsed {
            Ok(sheet) => sheet,
            Err(e) => {
                // A parse or validation error names the LOADED file: render
                // eagerly under its url/source (the caller's `@use`/`@forward`
                // frame is already on the stack), like dart's
                // `_mod.scss 3:19  @use` + loader chain.
                let saved_url = std::mem::replace(&mut self.current_url, Rc::from(diag_url.as_str()));
                let saved_source = std::mem::replace(&mut self.current_source, Rc::clone(&text));
                let e = self.finalize_error(e);
                self.current_url = saved_url;
                self.current_source = saved_source;
                return Err(e);
            }
        };
        // If the importer asked for a custom source-map URL for this file, record
        // it under the canonical key the source map keys on (the `@import`
        // path in mod.rs does the same for a file it loads).
        if let Some(smu) = source_map_url {
            self.file_map_urls.insert(key.clone(), smu);
        }
        let is_css = matches!(syntax, Syntax::Css);
        // A `meta.load-css` first load also records only the copy edge (see
        // the cache-hit branch above).
        if !force_reemit {
            self.module_deps
                .borrow_mut()
                .entry(self.current_module.clone())
                .or_default()
                .insert(key.clone());
            let mut ord = self.module_dep_order.borrow_mut();
            let v = ord.entry(self.current_module.clone()).or_default();
            if !v.contains(&key) {
                v.push(key.clone());
            }
        }
        // Evaluate into a buffer so the emitted CSS can be captured on the
        // module (for per-import re-emission) before splicing into the
        // caller's sink.
        let mut css_buf: Vec<OutNode> = Vec::new();
        // A `meta.load-css` or `@import` copy is not the main tree: a module
        // first loaded while evaluating it is not emitted there yet.
        let outside = force_reemit || !self.outside_main.is_empty();
        if outside {
            self.outside_main.push(crate::fxhash::FxHashSet::default());
        }
        let was_loading_reference = self.loading_reference;
        self.loading_reference |= mode == LoadMode::Reference;
        let evaluated = {
            let mut buf_sink = Sink::Top(&mut css_buf);
            self.eval_module(
                &key,
                &diag_url,
                Rc::clone(&text),
                &sheet,
                config,
                config_id,
                pos,
                &mut buf_sink,
                is_css,
            )
        };
        self.loading_reference = was_loading_reference;
        let embedded = if outside {
            self.outside_main.pop().unwrap_or_default()
        } else {
            crate::fxhash::FxHashSet::default()
        };
        let (mut module, consumed) = evaluated?;
        module.css = css_buf.clone();
        module.embedded = embedded;
        let module = Rc::new(module);
        self.module_cache
            .borrow_mut()
            .insert(key.clone(), Rc::clone(&module));
        push_run(sink, own_run);
        if mode == LoadMode::Reference {
            return Ok((module, consumed));
        }
        // A first load through `meta.load-css` (force_reemit) splices the
        // module's whole subtree under per-module copy scopes at the call site;
        // an ordinary `@use`/`@forward` load wraps its own CSS in its module
        // scope.
        if force_reemit {
            let nodes = if is_load_css {
                regroup_load_css_copy(self.explicit_css_copy(&key)?, &mut false)
            } else {
                self.clone_module_css(&key)
            };
            splice_nodes(sink, reparent_nodes(nodes, parents));
        } else {
            match self.outside_main.last_mut() {
                Some(frame) => {
                    frame.insert(key.clone());
                    frame.extend(module.embedded.iter().cloned());
                }
                None => module.emitted_main.set(true),
            }
            splice_nodes(
                sink,
                vec![OutNode::ModuleScope {
                    key: key.clone(),
                    nodes: reparent_nodes(css_buf, parents),
                }],
            );
        }
        Ok((module, consumed))
    }

    /// Evaluate a parsed module sheet in an isolated environment. The module's
    /// top-level CSS is emitted into `sink`; its members are captured into a
    /// [`Module`]. `config` overrides its `!default` variables.
    #[allow(clippy::too_many_arguments)]
    fn eval_module(
        &mut self,
        key: &str,
        diag_url: &str,
        module_source: Rc<str>,
        sheet: &Stylesheet,
        config: HashMap<String, (Value, bool)>,
        config_id: usize,
        pos: Pos,
        sink: &mut Sink<'_>,
        css: bool,
    ) -> Result<(Module, Vec<String>), Error> {
        // Save and reset the per-module environment, then restore on the way out.
        // The module's body runs against its own source file for diagnostics
        // (`module_source` is the loaded text itself, not a display-url lookup).
        // Relative URLs inside the module resolve against ITS directory.
        let module_dir = dirname_of(key);
        let saved_dir = std::mem::replace(&mut self.current_file_dir, module_dir);
        // Track the module's canonical URL in lockstep with its directory, so a
        // relative `@use`/`@import` inside the module resolves against IT.
        let saved_canonical = std::mem::replace(&mut self.current_canonical, Rc::new(CanonicalUrl::new(key)));
        let saved_url = std::mem::replace(&mut self.current_url, Rc::from(diag_url));
        self.current_url_stamp = 0;
        let saved_source = std::mem::replace(&mut self.current_source, module_source);
        let saved_scopes = std::mem::replace(&mut self.scopes, vec![new_scope()]);
        let saved_var_spans = std::mem::replace(
            &mut self.var_spans,
            if self.options.source_map {
                vec![new_span_scope()]
            } else {
                Vec::new()
            },
        );
        let saved_semi = std::mem::replace(&mut self.scope_semi_global, vec![true]);
        let saved_funcs = std::mem::replace(&mut self.functions, vec![None]);
        let saved_mixins = std::mem::replace(&mut self.mixins, vec![None]);
        let saved_used = std::mem::take(&mut self.used_modules);
        let saved_star = std::mem::take(&mut self.star_modules);
        let saved_used_user = std::mem::take(&mut self.used_user_modules);
        let saved_star_user = std::mem::take(&mut self.star_user_modules);
        let saved_fwd = std::mem::take(&mut self.forwarded);
        let saved_config = std::mem::replace(&mut self.pending_config, config);
        let saved_config_id = std::mem::replace(&mut self.pending_config_id, config_id);
        let saved_consumed = std::mem::take(&mut self.consumed_config);
        let saved_selector = self.current_selector.take();
        let saved_module = std::mem::replace(&mut self.current_module, key.to_string());
        let saved_import_clone = self.import_clone.take();
        let saved_media_queries = std::mem::take(&mut self.media_queries);
        let saved_media_hoist = std::mem::take(&mut self.media_hoist);
        let saved_at_rule_ctx = std::mem::take(&mut self.at_rule_ctx);
        let saved_at_root_hoist = std::mem::take(&mut self.at_root_hoist);
        self.loading.push(key.to_string());

        let recorder = self.scopes.first().map(OrderRecorder::new);
        let saved_order = std::mem::replace(&mut self.member_order, recorder);

        // A plain-CSS module preserves its nesting (no Sass flattening, `&` kept
        // literal); a Sass module runs the normal evaluator — after its own
        // `@import` deprecations, which dart emits at parse time.
        let result = if css {
            self.exec_css(&sheet.stmts, &[], sink)
        } else {
            self.warn_import_rules(&sheet.stmts);
            self.exec(&sheet.stmts, &[], sink)
                .and_then(|_| self.settle_global_slots(&sheet.stmts))
                .map(|_| self.forwarded.finish_variable_views())
        };
        // Render a body error NOW, while the module's url/source and the
        // loader's `@use`/`@forward` frame are still current — after the
        // restores below, finalize would name the caller's file instead.
        let result = result.map_err(|e| self.finalize_error(e));
        let own_order = std::mem::replace(&mut self.member_order, saved_order);

        self.loading.pop();
        // Capture this module's evaluated members before restoring the caller's
        // environment.
        let vars_scope = std::mem::take(&mut self.scopes)
            .into_iter()
            .next()
            .unwrap_or_else(new_scope);
        // The definition-span frame parallel to `vars_scope` (source-map only).
        let var_spans_scope = std::mem::take(&mut self.var_spans)
            .into_iter()
            .next()
            .unwrap_or_else(new_span_scope);
        // The module's top-level function/mixin frames, shared by Rc with the
        // chains the module's own callables captured. A module always exposes a
        // table even when it declares nothing (its members are looked up
        // through the `Module`, not through a chain), so an empty frame
        // materializes here.
        let functions = std::mem::take(&mut self.functions)
            .into_iter()
            .next()
            .flatten()
            .unwrap_or_else(new_fn_scope);
        let mixins = std::mem::take(&mut self.mixins)
            .into_iter()
            .next()
            .flatten()
            .unwrap_or_else(new_fn_scope);
        let forwarded = std::mem::take(&mut self.forwarded);
        // Config keys this module actually consumed (via a `!default` declaration
        // or by passing them through a `@forward ... with`).
        let consumed = std::mem::take(&mut self.consumed_config);

        // Restore the caller's environment.
        self.scopes = saved_scopes;
        self.var_spans = saved_var_spans;
        self.scope_semi_global = saved_semi;
        self.functions = saved_funcs;
        self.mixins = saved_mixins;
        self.used_modules = saved_used;
        self.star_modules = saved_star;
        self.used_user_modules = saved_used_user;
        self.star_user_modules = saved_star_user;
        self.forwarded = saved_fwd;
        self.pending_config = saved_config;
        self.pending_config_id = saved_config_id;
        self.consumed_config = saved_consumed;
        self.current_selector = saved_selector;
        self.current_module = saved_module;
        self.import_clone = saved_import_clone;
        self.media_queries = saved_media_queries;
        self.media_hoist = saved_media_hoist;
        self.at_rule_ctx = saved_at_rule_ctx;
        self.at_root_hoist = saved_at_root_hoist;
        self.current_file_dir = saved_dir;
        self.current_canonical = saved_canonical;
        self.current_url = saved_url;
        self.current_url_stamp = 0;
        self.current_source = saved_source;

        result?;
        let _ = pos;

        // Merge `@forward`ed members (lower precedence than the module's own).
        // A member the module did NOT shadow keeps its origin binding, so
        // reads/writes/calls route to the defining module.
        let write_origins_canonical = forwarded.vars.keys().all(|k| !k.contains('_'));
        let share_origins = vars_scope.borrow().is_empty() && write_origins_canonical;
        let mut var_origins = HashMap::default();
        let var_write_origins = if share_origins {
            // Every forwarded name reads and writes the same binding. Canonical
            // names resolve by hash lookup, so the table can be sized up front.
            var_origins.reserve(forwarded.vars.len());
            None
        } else {
            // A local variable can shadow a read while writes still go upstream.
            // Preserve the original iteration order for noncanonical aliases.
            Some(
                forwarded
                    .vars
                    .iter()
                    .map(|(k, (_, origin))| (k.clone(), origin.clone()))
                    .collect(),
            )
        };
        let mut fn_origins: HashMap<String, Rc<Module>> = HashMap::default();
        let mut mixin_origins: HashMap<String, Rc<Module>> = HashMap::default();
        {
            let mut vars = vars_scope.borrow_mut();
            // Module reads follow a variable's live origin. Only a lexical
            // closure sharing the global frame can also read the snapshot.
            let mut spans = (Rc::strong_count(&var_spans_scope) > 1).then(|| var_spans_scope.borrow_mut());
            let count = forwarded.vars.len();
            let empty = vars.is_empty();
            // Reinsert the snapshots in their original traversal order. A later
            // forward can expose this table's order in its first conflict error.
            for (k, (value, origin)) in forwarded.vars {
                if empty && count >= 32 && vars.len() == vars.capacity() && vars.len() < count / 2 {
                    {
                        let _paused = crate::arena::pause();
                        vars.reserve(1);
                    }
                    // Keep only intermediate buffers on System. The final table
                    // may be captured by a cycle of module closures. If std
                    // grows past the expected doubling, move it into the arena
                    // before publishing the scope.
                    if vars.capacity() >= count {
                        *vars = vars.clone();
                    }
                }
                if let std::collections::hash_map::Entry::Vacant(e) = vars.entry(k.clone()) {
                    e.insert(value);
                    if let Some(spans) = &mut spans {
                        if let Some(sp) = origin.span {
                            spans.insert(k.clone(), sp);
                        }
                    }
                    var_origins.insert(k, origin);
                }
            }
        }
        {
            let mut fns = functions.borrow_mut();
            for (k, v) in forwarded.functions {
                if let std::collections::hash_map::Entry::Vacant(e) = fns.entry(k.clone()) {
                    e.insert(v);
                    if let Some(o) = forwarded.fn_origins.get(&k) {
                        fn_origins.insert(k, Rc::clone(o));
                    }
                }
            }
        }
        {
            let mut mxs = mixins.borrow_mut();
            for (k, v) in forwarded.mixins {
                if let std::collections::hash_map::Entry::Vacant(e) = mxs.entry(k.clone()) {
                    e.insert(v);
                    if let Some(o) = forwarded.mixin_origins.get(&k) {
                        mixin_origins.insert(k, Rc::clone(o));
                    }
                }
            }
        }

        let origins_canonical = write_origins_canonical || var_origins.keys().all(|k| !k.contains('_'));
        let fn_origins_canonical = fn_origins.keys().all(|k| !k.contains('_'));
        let mixin_origins_canonical = mixin_origins.keys().all(|k| !k.contains('_'));
        Ok((
            Module {
                key: key.to_owned(),
                vars: vars_scope,
                var_spans: var_spans_scope,
                functions,
                mixins,
                forwarded_builtins: forwarded.builtins,
                order: ModuleOrder::new(own_order.map(|o| o.names).unwrap_or_default(), forwarded.views),
                var_origins,
                var_write_origins,
                fn_origins,
                mixin_origins,
                config_origin: std::cell::Cell::new(self.pending_config_id),
                emitted_main: std::cell::Cell::new(false),
                embedded: crate::fxhash::FxHashSet::default(),
                css: Vec::new(),
                // (0, true) is right for an empty table and wrong for nothing:
                // the first lookup that finds a different count recomputes it.
                vars_canon: std::cell::Cell::new((0, true)),
                origins_canonical,
                write_origins_canonical,
                fns_canon: std::cell::Cell::new((0, true)),
                mixins_canon: std::cell::Cell::new((0, true)),
                fn_origins_canonical,
                mixin_origins_canonical,
                default_name: super::module_default_name(key),
            },
            consumed,
        ))
    }

    /// Process a `@forward "<url>" [as p-*] [show ..|hide ..] [with (..)];`:
    /// load the target module (emitting its CSS), then re-export its public
    /// members from the module currently being evaluated, applying prefix and
    /// show/hide filters.
    #[allow(clippy::too_many_arguments)]
    pub(super) fn exec_forward(
        &mut self,
        url: &str,
        prefix: Option<&str>,
        show: &Option<Vec<crate::ast::ForwardMember>>,
        hide: &Option<Vec<crate::ast::ForwardMember>>,
        config: &[crate::ast::ConfigEntry],
        pos: Pos,
        parents: &[String],
        sink: &mut Sink<'_>,
    ) -> Result<(), Error> {
        // `@forward "sass:<mod>"` re-exports a built-in module. Built-ins can't
        // be configured.
        if let Some(m) = url.strip_prefix("sass:") {
            if !crate::builtins::is_module(m) {
                return Err(Error::at("Can't find stylesheet to import.".to_string(), pos));
            }
            if !config.is_empty() {
                return Err(Error::at(
                    "Built-in modules can't be configured.".to_string(),
                    pos,
                ));
            }
            self.forwarded.builtins.push(ForwardedBuiltin {
                module: m.to_string(),
                // The prefix is stored canonically, like the `show`/`hide`
                // names: `@forward "sass:map" as p_*` answers to `p-get`.
                filters: vec![ForwardFilter {
                    prefix: prefix.map(|p| p.replace('_', "-")).unwrap_or_default(),
                    has_show: show.is_some(),
                    show: member_set(show, false),
                    hide: member_set(hide, false),
                    show_vars: member_set(show, true),
                    hide_vars: member_set(hide, true),
                }],
            });
            return Ok(());
        }

        // Build the configuration passed to the forwarded module. The forward's
        // own `with (...)` entries combine with the configuration of the module
        // currently being evaluated (`pending_config`): a non-`!default` forward
        // entry hard-overrides; a `!default` forward entry yields to a matching
        // downstream override; downstream entries for variables the forward
        // re-exports (visible and matching its `as` prefix) flow through.
        let forward_conf = self.eval_config(config)?;
        let downstream = self.pending_config.clone();
        // Only downstream config for variables this forward actually re-exports
        // flows through. A `show`/`hide` filter or an `as p-*` prefix that hides
        // a variable also makes it unconfigurable through this forward. The map
        // value tracks (upstream-name, downstream-name) so consumption maps back.
        let var_visible = forward_var_visibility(show, hide);
        let pfx_opt = prefix;
        let mut passthrough: HashMap<String, (Value, bool)> = HashMap::default();
        // upstream config key -> downstream key it came from.
        let mut passthrough_origin: HashMap<String, String> = HashMap::default();
        for (dk, dv) in &downstream {
            // Map a downstream (prefixed) name back to the upstream member name.
            let upstream_name = match pfx_opt {
                Some(p) => match dk.strip_prefix(p) {
                    Some(rest) => rest.to_string(),
                    None => continue,
                },
                None => dk.clone(),
            };
            if is_private_member(&upstream_name) || !var_visible(&upstream_name) {
                continue;
            }
            passthrough.insert(upstream_name.clone(), dv.clone());
            passthrough_origin.insert(upstream_name, dk.clone());
        }
        let mut combined: HashMap<String, (Value, bool)> = passthrough.clone();
        // Keys whose downstream entry a `!default` forward override consumed.
        let mut forward_claimed: Vec<String> = Vec::new();
        // The forward's own (non-passthrough) keys, which the forwarded module
        // must consume (else configuring a non-`!default` variable -> error).
        let mut forward_own: Vec<String> = Vec::new();
        // Keys (upstream-side) a non-`!default` forward entry hard-overrode.
        let mut forward_shadowed: Vec<String> = Vec::new();
        for (name, (val, is_default)) in &forward_conf {
            if *is_default {
                // A downstream override wins over a `!default` forward entry —
                // but a `null` downstream value counts as "not configured", so
                // the forward default still applies.
                let downstream_overrides = passthrough
                    .get(name)
                    .is_some_and(|(v, _)| !matches!(v, Value::Null));
                if downstream_overrides {
                    forward_claimed.push(name.clone());
                } else {
                    combined.insert(name.clone(), (val.clone(), false));
                    forward_own.push(name.clone());
                }
            } else {
                if passthrough.contains_key(name) {
                    forward_shadowed.push(name.clone());
                }
                combined.insert(name.clone(), (val.clone(), false));
                forward_own.push(name.clone());
            }
        }

        // A forward with its own `with (...)` entries makes the configuration
        // explicit (already-loaded then errors); pure passthrough keeps the
        // caller's implicit/explicit status.
        let saved_implicit = self.config_is_implicit;
        if !forward_conf.is_empty() {
            self.config_is_implicit = false;
        }
        // A pure passthrough keeps the original configuration identity; a
        // forward with its own `with (...)` starts a new one.
        let combined_id = if forward_conf.is_empty() {
            self.pending_config_id
        } else {
            self.fresh_config_id()
        };
        // Diagnostic `@forward` frame — see the matching `@use` wrap in
        // `exec_use`.
        let saved_member = self.enter_call(pos, 0, Rc::from("@forward"));
        let load_result = self.load_module(url, combined, combined_id, pos, parents, LoadMode::Use, sink);
        self.leave_call(saved_member);
        self.config_is_implicit = saved_implicit;
        let (module, consumed) = load_result?;

        // A non-passthrough forward entry the module never consumed configured a
        // variable that isn't `!default` in the forwarded module.
        if forward_own.iter().any(|k| !consumed.contains(k)) {
            return Err(Error::at(
                "This variable was not declared with !default in the @used module.".to_string(),
                pos,
            ));
        }
        // Mark the downstream config keys this forward consumed (passthrough +
        // `!default`-claimed) as consumed in the enclosing module, so they are
        // not reported as unused. A key a non-`!default` forward entry shadowed
        // stays unconsumed (the downstream override is then an error). The
        // consumed keys are upstream-side; map them back to downstream names.
        for up in consumed.iter().chain(forward_claimed.iter()) {
            if forward_shadowed.contains(up) {
                continue;
            }
            if let Some(dk) = passthrough_origin.get(up) {
                if !self.consumed_config.contains(dk) {
                    self.consumed_config.push(dk.clone());
                }
            }
        }

        let show_vars = member_set(show, true);
        let show_names = member_set(show, false);
        let hide_vars = member_set(hide, true);
        let hide_names = member_set(hide, false);
        let has_show = show.is_some();

        // `show`/`hide` names are dash/underscore-insensitive, so compare the
        // canonical (dashed) form.
        let visible_var = |name: &str| -> bool {
            if is_private_member(name) {
                return false;
            }
            let n = normalize_var_name(name);
            if has_show {
                show_vars
                    .as_ref()
                    .map(|s| s.contains(n.as_ref()))
                    .unwrap_or(false)
            } else {
                !hide_vars
                    .as_ref()
                    .map(|s| s.contains(n.as_ref()))
                    .unwrap_or(false)
            }
        };
        let visible_name = |name: &str| -> bool {
            if is_private_member(name) {
                return false;
            }
            let n = normalize_var_name(name);
            if has_show {
                show_names
                    .as_ref()
                    .map(|s| s.contains(n.as_ref()))
                    .unwrap_or(false)
            } else {
                !hide_names
                    .as_ref()
                    .map(|s| s.contains(n.as_ref()))
                    .unwrap_or(false)
            }
        };

        // Two `@forward`s that bring the same member name from DIFFERENT modules
        // conflict — an error reported immediately, even when the member is
        // never used. Re-forwarding the SAME module is idempotent.
        // With a prefix, `show`/`hide` names match the PREFIXED member name.
        // Private members (by their ORIGINAL name) are never re-exported.
        let pfx = prefix.unwrap_or("");
        for (name, value) in module.vars.borrow().iter() {
            if is_private_member(name) {
                continue;
            }
            let key = if pfx.is_empty() {
                std::borrow::Cow::Borrowed(name.as_str())
            } else {
                std::borrow::Cow::Owned(format!("{pfx}{name}"))
            };
            if !visible_var(&key) {
                continue;
            }
            let home = module.var_origin(name);
            let home_module = home.map_or(&module, |origin| &origin.module);
            let staged = &mut self.forwarded.vars;
            let home_name = home.map_or(name.as_str(), |origin| origin.name.as_ref());
            let span = if self.options.source_map {
                module
                    .var_spans
                    .borrow()
                    .get(name)
                    .copied()
                    .or_else(|| home.and_then(|origin| origin.span))
            } else {
                None
            };
            let capture = |span| match home {
                Some(origin) if origin.span == span => Rc::clone(origin),
                _ => Rc::new(VarOrigin {
                    module: Rc::clone(home_module),
                    name: home.map_or_else(|| Rc::from(home_name), |origin| Rc::clone(&origin.name)),
                    span,
                }),
            };
            if let Some((snapshot, previous)) = staged.get_mut(key.as_ref()) {
                if !Rc::ptr_eq(&previous.module, home_module) {
                    return Err(Error::at(
                        format!("Two forwarded modules both define a variable named ${key}."),
                        pos,
                    ));
                }
                // A second path to the same home refreshes the snapshot.
                *snapshot = value.clone();
                let span = span.or(previous.span);
                if previous.name.as_ref() != home_name || previous.span != span {
                    *previous = capture(span);
                }
            } else {
                let origin = capture(span);
                let key = key.into_owned();
                let snapshot = value.clone();
                // This table is dismantled when the module or import finishes.
                // Free its old buckets as it grows, keeping the payloads above
                // in the scoped arena.
                let _paused = (staged.len() == staged.capacity()).then(crate::arena::pause);
                staged.insert(key, (snapshot, origin));
            }
        }
        for (name, f) in module.functions.borrow().iter() {
            let key = format!("{pfx}{name}");
            if !is_private_member(name) && visible_name(&key) {
                let origin = module.fn_origin(name).unwrap_or_else(|| Rc::clone(&module));
                if let Some(previous) = self.forwarded.fn_origins.get(&key) {
                    if !Rc::ptr_eq(previous, &origin) {
                        return Err(Error::at(
                            format!("Two forwarded modules both define a function named {key}."),
                            pos,
                        ));
                    }
                }
                self.forwarded.functions.insert(key.clone(), Rc::clone(f));
                self.forwarded.fn_origins.insert(key, origin);
            }
        }
        for (name, m) in module.mixins.borrow().iter() {
            let key = format!("{pfx}{name}");
            if !is_private_member(name) && visible_name(&key) {
                let origin = module.mixin_origin(name).unwrap_or_else(|| Rc::clone(&module));
                if let Some(previous) = self.forwarded.mixin_origins.get(&key) {
                    if !Rc::ptr_eq(previous, &origin) {
                        return Err(Error::at(
                            format!("Two forwarded modules both define a mixin named {key}."),
                            pos,
                        ));
                    }
                }
                self.forwarded.mixins.insert(key.clone(), Rc::clone(m));
                self.forwarded.mixin_origins.insert(key, origin);
            }
        }
        self.forwarded.views.push(ForwardView::new(
            Rc::clone(&module),
            prefix,
            show.as_deref(),
            hide.as_deref(),
        ));
        // A built-in this module re-exports is re-exported again: its members
        // are as public here as the module's own. Each inner filter is re-based
        // under this forward's prefix and this forward's own `show`/`hide` is
        // appended, so a member has to survive every rule it passed through.
        let outer_prefix = pfx.replace('_', "-");
        for fb in &module.forwarded_builtins {
            let mut filters = fb.filters.clone();
            // Each existing filter keeps the prefix it was DECLARED under — an
            // inner `show p-get` names `p-get`, whatever the outer rule renames
            // it to. Only the filter this `@forward` adds sees the full name.
            filters.push(ForwardFilter {
                prefix: format!("{outer_prefix}{}", fb.prefix()),
                has_show,
                show: show_names.clone(),
                hide: hide_names.clone(),
                show_vars: show_vars.clone(),
                hide_vars: hide_vars.clone(),
            });
            self.forwarded.builtins.push(ForwardedBuiltin {
                module: fb.module.clone(),
                filters,
            });
        }
        Ok(())
    }

    /// Enter the file a callable or content block was written in, for the
    /// duration of its body (dart evaluates a mixin, function, or `@content`
    /// block where it was written: its output maps to that file, and its
    /// diagnostics show that file's name and source). Returns `None` — and
    /// swaps nothing — when the body is in the current file already, so a
    /// same-file call costs a string comparison; pass the result to
    /// [`Self::leave_module_file`].
    pub(super) fn enter_origin_file(
        &mut self,
        origin: Option<&crate::value::MixinOrigin>,
    ) -> Option<SavedModuleFile> {
        let o = origin?;
        if o.diag_url == self.current_url && o.canonical == self.current_canonical {
            return None;
        }
        // The source comes from the origin ITSELF (see `MixinOrigin::source`):
        // a display url is a name two files can share, never an identity.
        self.current_url_stamp = 0;
        Some((
            std::mem::replace(&mut self.current_url, o.diag_url.clone()),
            std::mem::replace(&mut self.current_source, Rc::clone(&o.source)),
            std::mem::replace(&mut self.current_file_dir, o.file_dir.clone()),
            std::mem::replace(&mut self.current_canonical, Rc::clone(&o.canonical)),
        ))
    }

    /// Snapshot the current file context as a [`crate::value::MixinOrigin`]:
    /// the defining file of a callable being captured, or of a content block
    /// at its `@include` (so a later `meta.apply` from another file still
    /// resolves its relative loads here). There is always a context to
    /// snapshot — an entry compiled without `Options::url` has an empty
    /// display url and canonical, and a callable it defines must still switch
    /// back to it (so its diagnostics report the entry's empty `url`/`path`)
    /// when invoked from inside a loaded file.
    pub(super) fn current_mixin_origin(&self) -> crate::value::MixinOrigin {
        crate::value::MixinOrigin {
            source: Rc::clone(&self.current_source),
            diag_url: self.current_url.clone(),
            file_dir: self
                .current_file_dir
                .as_ref()
                .filter(|dir| !dir.is_empty())
                .cloned(),
            canonical: Rc::clone(&self.current_canonical),
        }
    }

    /// Restore the file swapped out by [`Self::enter_origin_file`].
    pub(super) fn leave_module_file(&mut self, saved: Option<SavedModuleFile>) {
        if let Some((url, source, dir, canonical)) = saved {
            self.current_url = url;
            self.current_url_stamp = 0;
            self.current_source = source;
            self.current_file_dir = dir;
            self.current_canonical = canonical;
        }
    }

    /// The diagnostic display URL for a `@use`/`@import`ed module, as dart-sass
    /// spells it in stack frames. A filesystem path — the `FsImporter`'s
    /// canonical key is the resolved absolute path — is shown relative to the
    /// current directory (`src/sub/_partial.scss`, whether it was reached
    /// relatively or through a load path), unless that spelling has more
    /// segments than the absolute path, which is then shown as is (dart's
    /// `p.prettyUri`). Any other canonical URL (a custom importer's key) shows
    /// its last segment, falling back to the `@use` url when the key has none.
    pub(super) fn module_diag_url(&self, url: &str, key: &str) -> String {
        // `pretty_name` answers only for a key that names a file absolutely —
        // a path or a `file://` URL. A custom importer's key is neither, and
        // `virtual/foo.scss` must keep showing as `foo.scss` rather than
        // whole.
        if let Some(named) = self.pretty_name(key) {
            return named;
        }
        let base = key.rsplit(['/', '\\']).next().unwrap_or(key);
        if base.is_empty() {
            url.to_string()
        } else {
            base.to_string()
        }
    }

    /// How a stack frame names `key`, when `key` names a file at all.
    ///
    /// A path and a `file://` URL are two spellings the two front ends
    /// arrive with — the binary passes paths, the JS API passes URLs because
    /// its importer bridge resolves relative `@use` against them — and both
    /// must produce the frame dart produces. `None` is "not a file": a
    /// `data:` URL, or a custom importer's key, which keep their own rule.
    pub(crate) fn pretty_name(&self, key: &str) -> Option<String> {
        let cached = self
            .cwd_cache
            .get_or_init(|| crate::importer::resolve_cwd_pair(self.options.cwd, self.options.canonical_cwd));
        let (raw_cwd, canon_cwd) = match cached.as_ref() {
            Some((raw, canon)) => (Some(raw.as_str()), canon.as_deref()),
            None => (None, None),
        };
        crate::pathstyle::pretty_name_with_cwd_fallback(key, raw_cwd, canon_cwd)
    }

    /// Resolve a namespaced module variable `ns.$name`. Resolves a user module
    /// first, then a built-in module bound to `ns`.
    pub(super) fn eval_module_var(&self, ns: &str, name: &str, pos: Pos) -> Result<Value, Error> {
        if let Some(module) = self.used_user_modules.get(ns) {
            if is_private_member(name) {
                // Not part of the module's public view: dart reports it missing
                // (a literal `ns.-name` is the parser's privacy error instead).
                return Err(Error::at("Undefined variable.".to_string(), pos));
            }
            if let Some(v) = module.var(name) {
                return Ok(v.without_slash());
            }
            // A built-in this module re-exports brings its variables along
            // (`@forward "sass:math"` re-exports `$pi`).
            if let Some((owner, bare)) = super::meta::resolve_forwarded_builtin_var(module, name) {
                return crate::builtins::module_var(&owner, &bare, pos);
            }
            return Err(Error::at("Undefined variable.".to_string(), pos));
        }
        match self.used_modules.get(ns) {
            Some(module) => crate::builtins::module_var(module, name, pos),
            None => Err(Error::at(
                format!("There is no module with namespace \"{ns}\"."),
                pos,
            )),
        }
    }
}

/// dart `meta.load-css` re-visits the combined css node-by-node
/// (`_combineCss(module, clone: true).accept(this)`), so each re-visited
/// top-level STYLE RULE re-acquires `isGroupEnd` and the next visible node
/// blank-separates — regardless of how the rules were grouped in the source
/// module. Rebuild the copy's separators to that rule: drop the cloned
/// grouping (blanks + sentinels), walk through module-scope wrappers, leave
/// at-rule bodies untouched (their children keep their own separators).
fn regroup_load_css_copy(nodes: Vec<OutNode>, prev_rule: &mut bool) -> Vec<OutNode> {
    let mut out: Vec<OutNode> = Vec::new();
    for n in nodes {
        match n {
            OutNode::Blank | OutNode::GroupEnd | OutNode::AtRootPackTight => {}
            OutNode::ModuleScope { key, nodes } => {
                let mut inner_prev = false;
                let inner = regroup_load_css_copy(nodes, &mut inner_prev);
                if !inner.is_empty() {
                    if *prev_rule {
                        out.push(OutNode::Blank);
                    }
                    *prev_rule = inner_prev;
                    out.push(OutNode::ModuleScope { key, nodes: inner });
                }
            }
            other => {
                if *prev_rule {
                    out.push(OutNode::Blank);
                }
                *prev_rule = matches!(other, OutNode::Rule { .. });
                out.push(other);
            }
        }
    }
    out
}
