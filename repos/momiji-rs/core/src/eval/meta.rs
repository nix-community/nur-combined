use super::*;

/// Resolve `member` against the built-in modules a user module re-exports with
/// `@forward "sass:…"`, returning the owning module and the member's bare name.
///
/// Both the member and the forward's prefix are read in their canonical
/// spelling first: `_` and `-` are one character in a Sass identifier, so
/// `@forward "sass:map" as p-*` answers to `p_get` and `as p_*` answers to
/// `p-get`. (The `show`/`hide` sets are canonicalized when the forward is
/// recorded, so `visible` is asked with the canonical bare name.)
pub(super) fn resolve_forwarded_builtin(module: &Module, member: &str) -> Option<(String, String)> {
    resolve_forwarded(module, member, ForwardKind::Name, |m, b| {
        crate::builtins::module_has_member(m, b)
    })
}

/// The same, for a `$variable` a `@forward "sass:…"` re-exports (`$pi` from
/// `sass:math`).
pub(super) fn resolve_forwarded_builtin_var(module: &Module, member: &str) -> Option<(String, String)> {
    resolve_forwarded(module, member, ForwardKind::Var, |m, b| {
        crate::builtins::module_variable_names(m).contains(&b)
    })
}

/// The same, for a built-in mixin (`load-css`/`apply` from `sass:meta`).
pub(super) fn resolve_forwarded_builtin_mixin(module: &Module, member: &str) -> Option<(String, String)> {
    resolve_forwarded(module, member, ForwardKind::Name, is_builtin_mixin)
}

fn resolve_forwarded(
    module: &Module,
    member: &str,
    kind: ForwardKind,
    owns: impl Fn(&str, &str) -> bool,
) -> Option<(String, String)> {
    let member = normalize_var_name(member);
    for fb in &module.forwarded_builtins {
        let Some(bare) = member.strip_prefix(fb.prefix()) else {
            continue;
        };
        if fb.visible(bare, kind) && owns(&fb.module, bare) {
            return Some((fb.module.clone(), bare.to_string()));
        }
    }
    None
}

/// The module a `$module` argument names (see [`Evaluator::module_ref`]).
pub(super) enum ModuleRef {
    User(Rc<Module>),
    Builtin(&'static str),
}

/// The public module exposing an unqualified variable at this use site.
pub(super) enum StarVariable<'a> {
    User(&'a Module),
    Builtin(String, String),
}

impl StarVariable<'_> {
    pub(super) fn value(&self, name: &str, pos: Pos) -> Result<Value, Error> {
        match self {
            Self::User(module) => module
                .var(name)
                .ok_or_else(|| Error::at("Undefined variable.", pos)),
            Self::Builtin(owner, bare) => crate::builtins::module_var(owner, bare, pos),
        }
    }
}

impl<'a> Evaluator<'a> {
    /// The module a `$module` argument names: a namespace this scope has
    /// `@use`d, or a first-class module value (dart-sass 1.105, from
    /// `meta.get-module` or `meta.load`).
    pub(super) fn module_ref(&self, v: &Value, pos: Pos) -> Result<ModuleRef, Error> {
        match v {
            Value::Str(s) => self.module_by_namespace(&s.text, pos),
            Value::Module(m) => Ok(match &m.target {
                crate::value::ModuleTarget::Builtin(name) => ModuleRef::Builtin(name),
                crate::value::ModuleTarget::User(user) => ModuleRef::User(
                    Rc::clone(user)
                        .downcast::<Module>()
                        .expect("a user module value holds a Module"),
                ),
            }),
            other => Err(Error::at(
                format!(
                    "$module: {} is neither a string nor a module reference.",
                    other.to_inspect_message()
                ),
                pos,
            )),
        }
    }

    /// `meta.get-module($module)`: a first-class reference to the module this
    /// scope `@use`d under namespace `$module`, or `$module` itself when it is
    /// one already.
    fn meta_get_module(
        &self,
        pos_args: &[Value],
        named: &[(String, Value)],
        pos: Pos,
    ) -> Result<Value, Error> {
        let v = pos_args
            .first()
            .or_else(|| named.iter().find(|(n, _)| n == "module").map(|(_, v)| v))
            .ok_or_else(|| Error::at("Missing argument $module.", pos))?;
        if let Value::Module(_) = v {
            return Ok(v.clone());
        }
        let (name, target) = match self.module_ref(v, pos)? {
            ModuleRef::Builtin(builtin) => (
                Some(builtin.to_string()),
                crate::value::ModuleTarget::Builtin(builtin),
            ),
            ModuleRef::User(module) => (
                module.default_name.clone(),
                crate::value::ModuleTarget::User(module as Rc<dyn std::any::Any>),
            ),
        };
        Ok(Value::Module(Rc::new(crate::value::SassModule { name, target })))
    }

    /// The module this scope `@use`d under namespace `ns`.
    fn module_by_namespace(&self, ns: &str, pos: Pos) -> Result<ModuleRef, Error> {
        if let Some(m) = self.used_user_modules.get(ns) {
            return Ok(ModuleRef::User(Rc::clone(m)));
        }
        if let Some(&builtin) = self.used_modules.get(ns) {
            return Ok(ModuleRef::Builtin(builtin));
        }
        Err(Error::at(
            format!("There is no module with namespace \"{ns}\"."),
            pos,
        ))
    }

    /// Dispatch a namespaced call `ns.member(args)`. Resolves a user module
    /// first, then a built-in module bound to `ns`.
    pub(super) fn eval_module_call(
        &mut self,
        ns: &str,
        member: &str,
        args: &[CallArg],
        pos: Pos,
        length: usize,
    ) -> Result<Value, Error> {
        // A user module bound to this namespace.
        if let Some(module) = self.used_user_modules.get(ns).cloned() {
            if is_private_member(member) {
                // Not part of the module's public view: dart reports it missing
                // (a literal `ns.-name` is the parser's privacy error instead).
                return Err(Error::at("Undefined function.".to_string(), pos).with_length(length));
            }
            if let Some(func) = module.function(member) {
                // The captured callable already owns its definition's lexical
                // scopes, namespaces and file, including through a forward.
                return self.call_function(&func, args, Some((pos, length)));
            }
            // Fall back to a built-in re-exported by this module via @forward.
            // Its errors report against the call, like a direct built-in's.
            match self.try_forwarded_builtin_call(&module, member, args, pos, length) {
                Ok(Some(v)) => return Ok(v),
                Ok(None) => {}
                Err(e) => return Err(e.with_length_at(pos, length)),
            }
            return Err(Error::at("Undefined function.".to_string(), pos).with_length(length));
        }
        // A built-in module bound to this namespace.
        let module = match self.used_modules.get(ns) {
            Some(m) => *m,
            None => {
                return Err(
                    Error::at(format!("There is no module with namespace \"{ns}\"."), pos)
                        .with_length(length),
                );
            }
        };
        // `call_module` canonicalizes the member (`_` and `-` are one
        // character in a Sass identifier); so must every lookup here, or
        // `meta.feature_exists(…)` reaches the dispatcher unannounced and
        // `meta.get_function(…)` never reaches the evaluator at all.
        let canonical = if member.contains('_') {
            Cow::Owned(member.replace('_', "-"))
        } else {
            Cow::Borrowed(member)
        };
        let member = canonical.as_ref();
        self.eval_builtin_module_call(module, member, args, pos, length)
    }

    /// Builtins borrow their evaluated arguments. USWDS and Bulma mostly
    /// pass at most three positional values, sometimes with a final keyword.
    /// Keep their storage in this frame, separate from recursive user calls.
    #[inline(never)]
    fn eval_builtin_module_call(
        &mut self,
        module: &str,
        member: &str,
        args: &[CallArg],
        pos: Pos,
        length: usize,
    ) -> Result<Value, Error> {
        let mut inline = [Value::Null, Value::Null, Value::Null];
        let (positional, trailing) = match args.split_last() {
            Some((
                CallArg {
                    name: Some(name),
                    value,
                    splat: false,
                    ..
                },
                rest,
            )) => (rest, Some((name, value))),
            _ => (args, None),
        };
        let single_named;
        let mut evaluated;
        let (pos_args, named): (&[Value], &[(String, Value)]) =
            if positional.len() <= inline.len() && positional.iter().all(|a| !a.splat && a.name.is_none()) {
                let values = &mut inline[..positional.len()];
                for (out, arg) in values.iter_mut().zip(positional) {
                    *out = self.eval_expr(&arg.value)?.without_slash();
                }
                if let Some((name, value)) = trailing {
                    single_named = (name.as_ref().to_owned(), self.eval_expr(value)?.without_slash());
                    (values, std::slice::from_ref(&single_named))
                } else {
                    (values, &[])
                }
            } else {
                evaluated = self.eval_call_args(args)?;
                for v in &mut evaluated.0 {
                    *v = std::mem::replace(v, Value::Null).without_slash();
                }
                for (_, v) in &mut evaluated.1 {
                    *v = std::mem::replace(v, Value::Null).without_slash();
                }
                (&evaluated.0, &evaluated.1)
            };
        // Reported AFTER the arguments, so a deprecated call inside one warns
        // first, as dart's does — and against the module's REAL name, which is
        // not the namespace it was bound to (`@use "sass:meta" as m`).
        self.emit_call_deprecations(member, Some(module), pos, length);
        // The `sass:meta` introspection predicates need the evaluator's scopes /
        // definitions, which the value-only `call_module` cannot see.
        if module == "meta" {
            if let Some(r) = self.try_meta_eval_call(member, pos_args, named, pos, length) {
                return r;
            }
        }
        // Call results are slash-free (dart `withoutSlash()` on every call).
        let v = crate::builtins::call_module(module, member, pos_args, named, pos)
            .map_err(|e| e.with_length_at(pos, length))?;
        self.emit_color_function_deprecation(member, Some(module), pos, length, pos_args, named);
        Ok(v.without_slash())
    }

    /// Handle a `sass:meta` member that depends on the evaluator's state
    /// (variable/function/mixin/content existence). Returns `None` for any
    /// member this layer does not own, so the caller falls back to the
    /// value-only `call_module`. The arguments are already evaluated.
    pub(super) fn try_meta_eval_call(
        &mut self,
        member: &str,
        pos_args: &[Value],
        named: &[(String, Value)],
        pos: Pos,
        length: usize,
    ) -> Option<Result<Value, Error>> {
        // Whatever these report, dart carets the CALL that reported it.
        let sized = |r: Result<Value, Error>| r.map_err(|e| e.with_length_at(pos, length));
        // BEFORE the arm runs, not after. dart verifies the arguments and never
        // reaches the body, which is observable through `meta.call`: with the
        // check afterwards, `meta.call(get-function("noisy"), $function: …)`
        // emitted `noisy`'s `@warn` and then reported the duplicate, where dart
        // reports it alone (r4130125500).
        //
        // Safe to run before knowing whether this layer owns the member: a name
        // the table does not have verifies vacuously, and one it does have would
        // fail the same way in `call_module` a moment later. Every route here is
        // already narrowed to a `sass:meta` member — `owner == "meta"` in
        // `eval::expr`, `resolve_forwarded_builtin` for a `@forward`ed one — so
        // a user function that happens to share a name is not reachable.
        if let Err(e) = crate::builtins::verify_member_args("meta", member, pos_args, named, pos) {
            return Some(sized(Err(e)));
        }
        let out = match member {
            "variable-exists" => Some(self.meta_variable_exists(pos_args, named, pos, false)),
            "global-variable-exists" => Some(self.meta_variable_exists(pos_args, named, pos, true)),
            "mixin-exists" => Some(self.meta_mixin_exists(pos_args, named, pos)),
            "function-exists" => Some(self.meta_function_exists(pos_args, named, pos)),
            "content-exists" => Some(self.meta_content_exists(pos_args, pos)),
            "get-function" => Some(self.meta_get_function(pos_args, named, pos)),
            "get-mixin" => Some(self.meta_get_mixin(pos_args, named, pos)),
            "get-module" => Some(self.meta_get_module(pos_args, named, pos)),
            "call" => Some(self.meta_call(pos_args, named, pos, length)),
            "module-variables" => Some(self.meta_module_members(pos_args, named, pos, MemberKind::Variable)),
            "module-functions" => Some(self.meta_module_members(pos_args, named, pos, MemberKind::Function)),
            "module-mixins" => Some(self.meta_module_members(pos_args, named, pos, MemberKind::Mixin)),
            "accepts-content" => Some(self.meta_accepts_content(pos_args, named, pos)),
            "keywords" => Some(Self::meta_keywords(pos_args, named, pos)),
            _ => None,
        };
        // The thirteen above never reach `call_module`, which is why the table's
        // declaration is applied here as well — otherwise they are the one part
        // of it nothing verifies, and `meta.variable-exists("v", $nope: 1)`
        // answers `true` where dart says `No parameter named $nope.` (#62,
        // r4128127579).
        out.map(sized)
    }

    /// `meta.keywords($args)`: the keyword arguments captured by a `$args...`
    /// rest parameter, as a map from each name (hyphen-normalized, unquoted) to
    /// its value. The argument must be an argument list, not an ordinary value.
    fn meta_keywords(pos_args: &[Value], named: &[(String, Value)], pos: Pos) -> Result<Value, Error> {
        let v = pos_args
            .first()
            .or_else(|| named.iter().find(|(n, _)| n == "args").map(|(_, v)| v))
            .ok_or_else(|| Error::at("Missing argument $args.".to_string(), pos))?;
        match v {
            // A fresh map, not a share of the argument list's storage.
            // `sass_eq` treats two maps with the same `Rc` as equal without
            // walking their values, which is what makes a NaN map equal to
            // itself. Two `meta.keywords` results are distinct maps: dart-sass
            // 1.104.1 answers `false` for
            // `meta.keywords($args) == meta.keywords($args)` when a keyword is
            // `math.div(0, 0)` (measured 2026-12-20). Sharing the `Rc` made
            // that comparison `true`.
            Value::List(l) if l.keywords.is_some() => Ok(Value::Map(Map::new(
                l.keywords.as_deref().cloned().unwrap_or_default(),
            ))),
            other => Err(Error::at(
                format!("$args: {} is not an argument list.", other.to_inspect_message()),
                pos,
            )),
        }
    }

    /// `meta.accepts-content($mixin)`: whether the mixin reference's body uses a
    /// `@content` block. The only built-in mixin that does is `meta.apply`.
    fn meta_accepts_content(
        &self,
        pos_args: &[Value],
        named: &[(String, Value)],
        pos: Pos,
    ) -> Result<Value, Error> {
        let v = pos_args
            .first()
            .or_else(|| named.iter().find(|(n, _)| n == "mixin").map(|(_, v)| v))
            .ok_or_else(|| Error::at("Missing argument $mixin.".to_string(), pos))?;
        let mixin = match v {
            Value::Mixin(m) => m,
            other => {
                return Err(Error::at(
                    format!("$mixin: {} is not a mixin reference.", other.to_inspect_message()),
                    pos,
                ))
            }
        };
        let accepts = match &mixin.user {
            Some(any) => Rc::clone(any)
                .downcast::<UserCallable>()
                .map(|c| body_uses_content(&c.def.body))
                .unwrap_or(false),
            None => mixin.name == "apply",
        };
        Ok(Value::Bool(accepts))
    }

    /// `meta.get-function($name, $css: false, $module: null)`: capture a
    /// reference to the named function. A `$module` argument needs the user
    /// module loader (unsupported here) and is reported as an error. A user
    /// `@function` is captured by identity; otherwise a built-in (or, with
    /// `$css: true`, a plain-CSS) reference is returned.
    fn meta_get_function(
        &self,
        pos_args: &[Value],
        named: &[(String, Value)],
        pos: Pos,
    ) -> Result<Value, Error> {
        let params = ["name", "css", "module"];
        crate::builtins::check_arity(params.len(), pos_args, named, pos)?;
        let arg = |i: usize| -> Option<&Value> {
            pos_args
                .get(i)
                .or_else(|| named.iter().find(|(n, _)| n == params[i]).map(|(_, v)| v))
        };
        let name = match arg(0) {
            Some(Value::Str(s)) => s.text.to_string(),
            Some(other) => {
                return Err(Error::at(
                    format!("$name: {} is not a string.", other.to_inspect_message()),
                    pos,
                ))
            }
            None => return Err(Error::at("Missing argument $name.", pos)),
        };
        let css = matches!(arg(1), Some(v) if v.is_truthy());
        // A `$module` namespace resolves the function from that `@use`d module.
        if let Some(module_v) = arg(2) {
            if !matches!(module_v, Value::Null) {
                let module = self.module_ref(module_v, pos)?;
                return self.get_function_from_module(&name, &module, pos);
            }
        }
        if css {
            return Ok(Value::function(SassFunction {
                name,
                css: true,
                module: None,
                user: None,
            }));
        }
        match self.resolve_function_name(&name, pos)? {
            Some(f) => Ok(Value::function(f)),
            None => Err(Error::at(
                format!("Function not found: {}", crate::value::serialize_quoted(&name)),
                pos,
            )),
        }
    }

    /// The function a bare NAME resolves to: a user `@function` first, then a
    /// member a `@use … as *` exposes (from a user module or a built-in one),
    /// then the global. `None` when nothing owns it — `get-function` reports
    /// that as an error, while `call("name")` lets the plain-CSS dispatcher
    /// have it.
    pub(super) fn resolve_function_name(&self, name: &str, pos: Pos) -> Result<Option<SassFunction>, Error> {
        let name = name.to_string();
        // A user `@function` of that name (dash/underscore-insensitive) wins.
        let key = normalize_arg_name(&name);
        if let Some(f) = self.lookup_function_norm(&key) {
            return Ok(Some(SassFunction {
                name,
                css: false,
                module: None,
                user: Some(f as Rc<dyn std::any::Any>),
            }));
        }
        // A function exposed unprefixed via `@use … as *` (or forwarded into one).
        if !is_private_member(&name) {
            // A built-in module's member exposed unprefixed the same way is
            // still that module's: dart keeps `get-function("get")` bound to
            // `map.get` after `@use "sass:map" as *`, not to the global alias.
            // Both kinds compete for the bare name, so one check covers them.
            let star_user: Vec<Rc<UserCallable>> = self
                .star_user_modules
                .iter()
                .filter_map(|m| m.function(&name))
                .collect();
            let star_builtin = self.star_builtin_hits(&name, MemberKind::Function);
            if star_user.len() + star_builtin.len() > 1 {
                return Err(Error::at(
                    "This function is available from multiple global modules.",
                    pos,
                ));
            }
            if let Some(f) = star_user.into_iter().next() {
                return Ok(Some(SassFunction {
                    name,
                    css: false,
                    module: None,
                    user: Some(f as Rc<dyn std::any::Any>),
                }));
            }
            if let Some((owner, bare)) = star_builtin.into_iter().next() {
                if let Some(module) = crate::value::BuiltinModule::from_name(&owner) {
                    return Ok(Some(SassFunction {
                        name: bare,
                        css: false,
                        module: Some(module),
                        user: None,
                    }));
                }
            }
        }
        // The canonical spelling is what a reference is stored under, as dart
        // stores it: `inspect(get-function("map_get"))` is
        // `get-function("map-get")`.
        let canonical = name.replace('_', "-");
        if crate::builtins::is_builtin(&canonical)
            || crate::builtins::EVAL_GLOBAL_NAMES.contains(&canonical.as_str())
        {
            return Ok(Some(SassFunction {
                name: canonical,
                css: false,
                module: None,
                user: None,
            }));
        }
        Ok(None)
    }

    /// `meta.get-mixin($name, $module: null)`: capture a reference to the named
    /// mixin. A user `@mixin` is captured by identity (so a later redefinition
    /// yields a distinct reference); the built-in `sass:meta` mixins
    /// (`load-css`, `apply`) are captured by name. A `$module` argument resolves
    /// the mixin from that `@use`d module's namespace.
    fn meta_get_mixin(
        &self,
        pos_args: &[Value],
        named: &[(String, Value)],
        pos: Pos,
    ) -> Result<Value, Error> {
        let params = ["name", "module"];
        crate::builtins::check_arity(params.len(), pos_args, named, pos)?;
        let arg = |i: usize| -> Option<&Value> {
            pos_args
                .get(i)
                .or_else(|| named.iter().find(|(n, _)| n == params[i]).map(|(_, v)| v))
        };
        let name = match arg(0) {
            Some(Value::Str(s)) => s.text.to_string(),
            Some(other) => {
                return Err(Error::at(
                    format!("$name: {} is not a string.", other.to_inspect_message()),
                    pos,
                ))
            }
            None => return Err(Error::at("Missing argument $name.", pos)),
        };
        // A `$module` argument resolves the mixin from another module's scope.
        if let Some(module_val) = arg(1) {
            if !matches!(module_val, Value::Null) {
                let module = self.module_ref(module_val, pos)?;
                return self.get_mixin_from_module(&name, &module, pos);
            }
        }
        // A user `@mixin` of that name (dash/underscore-insensitive) wins.
        let key = normalize_arg_name(&name);
        if let Some(m) = self.lookup_mixin_norm(&key) {
            return Ok(Value::Mixin(Box::new(SassMixin {
                name,
                user: Some(m as Rc<dyn std::any::Any>),
            })));
        }
        // A bare name may resolve through `@use … as *`, including a built-in
        // that a starred module re-exports.
        let builtin_hits = self.star_builtin_hits(&name, MemberKind::Mixin);
        {
            let hits: Vec<Rc<UserCallable>> = if is_private_member(&name) {
                Vec::new()
            } else {
                self.star_user_modules
                    .iter()
                    .filter_map(|m| m.mixin(&name))
                    .collect()
            };
            if hits.len() + builtin_hits.len() > 1 {
                return Err(Error::at(
                    "This mixin is available from multiple global modules.",
                    pos,
                ));
            }
            if let Some(m) = hits.into_iter().next() {
                return Ok(Value::Mixin(Box::new(SassMixin {
                    name,
                    user: Some(m as Rc<dyn std::any::Any>),
                })));
            }
            if let Some((_, bare)) = builtin_hits.into_iter().next() {
                return Ok(Value::Mixin(Box::new(SassMixin {
                    name: bare,
                    user: None,
                })));
            }
        }
        Err(Error::at(
            format!("Mixin not found: {}", crate::value::serialize_quoted(&name)),
            pos,
        ))
    }

    /// Resolve a `$module`-qualified mixin reference for `meta.get-mixin`. The
    /// namespace must name a currently-`@use`d module; a built-in module's
    /// mixins (`meta.load-css`, `meta.apply`) resolve by name.
    /// `meta.get-function($name, $module: ns)`: capture a function reference from
    /// the module bound to `ns` — a user `@function` by identity, or a built-in
    /// member by name.
    fn get_function_from_module(&self, name: &str, module_ref: &ModuleRef, pos: Pos) -> Result<Value, Error> {
        if let ModuleRef::User(module) = module_ref {
            if is_private_member(name) {
                // A private member is not in the module's public view, so the
                // by-name lookup simply does not find it.
                return Err(Error::at(
                    format!("Function not found: {}", crate::value::serialize_quoted(name)),
                    pos,
                ));
            }
            if let Some(f) = module.function(name) {
                return Ok(Value::function(SassFunction {
                    name: name.to_string(),
                    css: false,
                    module: None,
                    user: Some(Rc::clone(&f) as Rc<dyn std::any::Any>),
                }));
            }
            // A built-in this module re-exports with `@forward "sass:…"` is
            // reachable by reference exactly as it is by call, under the name
            // the forward gives it. The reference itself is the MEMBER's
            // (`@forward "sass:map" as p-*` answers to `p-get` and inspects as
            // `get-function("get")`).
            if let Some((owner, bare)) = resolve_forwarded_builtin(module, name) {
                if let Some(owner) = crate::value::BuiltinModule::from_name(&owner) {
                    return Ok(Value::function(SassFunction {
                        name: bare,
                        css: false,
                        module: Some(owner),
                        user: None,
                    }));
                }
            }
            return Err(Error::at(
                format!("Function not found: {}", crate::value::serialize_quoted(name)),
                pos,
            ));
        }
        if let ModuleRef::Builtin(builtin) = module_ref {
            if crate::builtins::module_has_member(builtin, name) {
                // The reference keeps the MEMBER's name and remembers the
                // module it came from, so invoking it dispatches through that
                // module (`color.scale` is not the global `scale-color`, and
                // dart neither prints nor compares them as the same function).
                let module = crate::value::BuiltinModule::from_name(builtin);
                return Ok(Value::function(SassFunction {
                    name: name.replace('_', "-"),
                    css: false,
                    module,
                    user: None,
                }));
            }
            return Err(Error::at(
                format!("Function not found: {}", crate::value::serialize_quoted(name)),
                pos,
            ));
        }
        unreachable!("a module reference is a user or a built-in module")
    }

    fn get_mixin_from_module(&self, name: &str, module_ref: &ModuleRef, pos: Pos) -> Result<Value, Error> {
        if let ModuleRef::User(module) = module_ref {
            if is_private_member(name) {
                return Err(Error::at(
                    format!("Mixin not found: {}", crate::value::serialize_quoted(name)),
                    pos,
                ));
            }
            if let Some(m) = module.mixin(name) {
                return Ok(Value::Mixin(Box::new(SassMixin {
                    name: name.to_string(),
                    user: Some(m as Rc<dyn std::any::Any>),
                })));
            }
            // A built-in mixin this module re-exports is part of its public
            // API too (`@forward "sass:meta"` brings `load-css`/`apply`).
            if let Some((_, bare)) = resolve_forwarded_builtin_mixin(module, name) {
                return Ok(Value::Mixin(Box::new(SassMixin {
                    name: bare,
                    user: None,
                })));
            }
            return Err(Error::at(
                format!("Mixin not found: {}", crate::value::serialize_quoted(name)),
                pos,
            ));
        }
        if let ModuleRef::Builtin(builtin) = module_ref {
            // The RESOLVED module, not the namespace it was bound to: `@use
            // "sass:meta" as m` makes `$module: "m"` the `meta` module.
            if is_builtin_mixin(builtin, name) {
                return Ok(Value::Mixin(Box::new(SassMixin {
                    // Canonical, as dart stores it: `get-mixin("load_css")`
                    // inspects as `get-mixin("load-css")` and compares equal
                    // to one taken under that spelling.
                    name: name.replace('_', "-"),
                    user: None,
                })));
            }
            return Err(Error::at(
                format!("Mixin not found: {}", crate::value::serialize_quoted(name)),
                pos,
            ));
        }
        unreachable!("a module reference is a user or a built-in module")
    }

    /// `meta.call($function, $args...)`: invoke a function reference (or, when
    /// `$function` is a string, the named function). The trailing arguments were
    /// already splat-expanded by `eval_call_args`. `pos`/`length` span the
    /// `meta.call(...)` expression, the call site in dart's trace.
    fn meta_call(
        &mut self,
        pos_args: &[Value],
        named: &[(String, Value)],
        pos: Pos,
        length: usize,
    ) -> Result<Value, Error> {
        // `$function` is the first positional argument, or the named `$function`.
        let (func_val, rest_pos): (Value, Vec<Value>) = if let Some(first) = pos_args.first() {
            (first.clone(), pos_args[1..].to_vec())
        } else if let Some((_, v)) = named.iter().find(|(n, _)| n == "function") {
            (v.clone(), Vec::new())
        } else {
            return Err(Error::at("Missing argument $function.", pos));
        };
        // The remaining named args (excluding `$function`) are call keywords.
        let rest_named: Vec<(String, Value)> =
            named.iter().filter(|(n, _)| n != "function").cloned().collect();

        match func_val {
            // A first-class function reference.
            Value::Function(f) => self.invoke_function_ref(&f, rest_pos, rest_named, pos, length),
            // The deprecated string form: look up by name.
            Value::Str(s) => {
                self.emit_deprecation(
                    &crate::deprecation::Deprecation::call_string(&s.text),
                    pos,
                    length,
                );
                // The NAME resolves exactly as it would have if it were
                // written: a user `@function`, a member a `@use … as *`
                // exposes, then the global. An unknown one is left alone for
                // the plain-CSS dispatcher.
                let f = self.resolve_function_name(&s.text, pos)?.unwrap_or(SassFunction {
                    name: s.text.to_string(),
                    css: false,
                    module: None,
                    user: None,
                });
                self.invoke_function_ref(&f, rest_pos, rest_named, pos, length)
            }
            other => Err(Error::at(
                format!(
                    "$function: {} is not a function reference.",
                    other.to_inspect_message()
                ),
                pos,
            )),
        }
    }

    /// Invoke a resolved function reference with already-evaluated arguments.
    /// `pos`/`length` span the invoking expression (`meta.call(...)`), which
    /// is the call site in dart's trace and the caret of an `@error` raised in
    /// the body; a caller with no span passes a zero position.
    pub(super) fn invoke_function_ref(
        &mut self,
        f: &SassFunction,
        pos_args: Vec<Value>,
        named: Vec<(String, Value)>,
        pos: Pos,
        length: usize,
    ) -> Result<Value, Error> {
        // Reaching a built-in through a reference is still using it, and dart
        // reports that against the INVOCATION — as the GLOBAL it is only when
        // the reference was taken globally, which is why the module it came
        // from is remembered. (A reference with no position is an internal
        // invocation — the user-overridden `calc()` hook — which reports
        // nothing.)
        // A reference resolves to the same built-in, so it takes the same
        // plain-CSS path for a plain-CSS argument and deprecates as little:
        // `meta.call(meta.get-function("grayscale"), 1)` is the CSS filter and
        // dart says nothing. Fixing only the direct call left this one warning
        // (#122).
        let css_filter_ref =
            f.module.is_none() && crate::builtins::is_plain_css_filter_call(&f.name, &pos_args, &named);
        if f.user.is_none() && !f.css && pos.line > 0 && !css_filter_ref {
            self.emit_call_deprecations(&f.name, f.module.map(|m| m.name()), pos, length);
        }
        // A captured user `@function`: bind the evaluated args and run its
        // body in the callable's lexical closure. The payload is a
        // type-erased `Rc<UserCallable>` (cloning the `Rc` releases the
        // borrow on `f` before running the body).
        if let Some(any) = &f.user {
            if let Ok(callable) = Rc::clone(any).downcast::<UserCallable>() {
                // dart's trace: the `meta.call(...)` expression is a call
                // site (a frame at `pos`, attributed to the current member),
                // and frames inside the body name the function itself
                // (`f()`). An internal invocation with no position (the
                // user-overridden `calc()` hook) records no frame. The body
                // then runs against the function's defining file.
                let saved_member =
                    (pos.line > 0).then(|| self.enter_call(pos, length, Rc::clone(&callable.frame_name)));
                // The body resolves `ns.member` against ITS definition site's
                // `@use` namespaces, not the caller's (as the direct-call and
                // mixin-reference paths already do).
                let saved_env = self.enter_callable(&callable);
                // Like `invoke_mixin_ref`: the arguments arrive already
                // evaluated and reordered by `meta.call`, so no per-argument
                // span survives. Bind with none rather than guess.
                let result = self
                    .bind_evaled_into_scope(
                        &callable.def.params,
                        (pos_args, named, ListSep::Comma),
                        ArgSpans::default(),
                        &super::control_flow::declared(&callable),
                    )
                    .and_then(|()| {
                        self.in_mixin.push(false);
                        let r = self.run_fn_body(&callable.def.body);
                        self.in_mixin.pop();
                        r
                    })
                    .map_err(|e| self.finalize_error(e));
                self.leave_callable(saved_env);
                if let Some(saved_member) = saved_member {
                    self.leave_call(saved_member);
                }
                return match result? {
                    Some(v) => Ok(v.without_slash()),
                    None => Err(Error::unpositioned(format!(
                        "Function {}() did not @return a value.",
                        callable.def.name
                    ))),
                };
            }
        }
        // A plain-CSS reference is preserved verbatim as a CSS function call.
        if f.css {
            // Plain CSS has no keyword arguments, as on the direct call path.
            if !named.is_empty() {
                return Err(Error::at(
                    "Plain CSS functions don't support keyword arguments.",
                    pos,
                ));
            }
            // A map or a first-class value has no CSS form and is rejected
            // rather than written into the call. An empty list is not: dart
            // writes `foo()` for `meta.call(<css fn>, ())`.
            for v in &pos_args {
                if let Some(bad) = find_not_css(v) {
                    let msg = format!("{} isn't a valid CSS value.", bad.to_inspect_message());
                    return Err(Error::at(msg, pos));
                }
            }
            let parts: Vec<String> = pos_args.iter().map(|v| v.to_css(false)).collect();
            return Ok(Value::Str(SassStr {
                text: format!("{}({})", f.name, parts.join(", ")).into(),
                quoted: false,
            }));
        }
        // A built-in reference. The `sass:meta` introspection functions need
        // the evaluator's scopes/definitions; everything else dispatches
        // through the value-only builtin library — through the MODULE when the
        // reference was taken from one, since a member and its global alias are
        // not always the same function (`color.scale` vs `scale-color`).
        //
        // The name is looked up canonically (`call("variable_exists", …)` comes
        // straight from a string and has never been through `get-function`),
        // while `f.name` keeps the spelling a plain-CSS reference serializes.
        let canonical = if f.name.contains('_') {
            Cow::Owned(f.name.replace('_', "-"))
        } else {
            Cow::Borrowed(f.name.as_str())
        };
        let canonical = canonical.as_ref();
        if f.module.map_or(true, |m| m == crate::value::BuiltinModule::Meta) {
            if let Some(r) = self.try_meta_eval_call(canonical, &pos_args, &named, pos, length) {
                return r;
            }
        }
        let owner = f.module.map(|m| m.name());
        let v = match owner {
            Some(m) => crate::builtins::call_module(m, canonical, &pos_args, &named, pos)?,
            None => crate::builtins::call(canonical, &pos_args, &named, pos)?,
        };
        // A reference reaches the same function, so it carries the same
        // deprecation — reported against the INVOCATION, as the others are.
        if pos.line > 0 {
            self.emit_color_function_deprecation(canonical, owner, pos, length, &pos_args, &named);
        }
        Ok(v.without_slash())
    }

    /// Read the single string `$name` argument of an existence predicate,
    /// enforcing arity (1 positional, or `$name`) and the string type.
    /// Parse the `$name` (and optional `$module` namespace, when `allow_module`)
    /// arguments of an existence predicate. A `null` `$module` is treated as
    /// absent. Returns `(name, module)`.
    fn exists_name_module_args(
        &self,
        pos_args: &[Value],
        named: &[(String, Value)],
        pos: Pos,
        allow_module: bool,
    ) -> Result<(String, Option<ModuleRef>), Error> {
        let max = if allow_module { 2 } else { 1 };
        crate::builtins::check_arity(max, pos_args, named, pos)?;
        let name_v = pos_args
            .first()
            .or_else(|| named.iter().find(|(n, _)| n == "name").map(|(_, v)| v))
            .ok_or_else(|| Error::at("Missing argument $name.".to_string(), pos))?;
        let name = match name_v {
            Value::Str(s) => s.text.to_string(),
            other => {
                return Err(Error::at(
                    format!("$name: {} is not a string.", other.to_inspect_message()),
                    pos,
                ))
            }
        };
        let module = if allow_module {
            let m = pos_args
                .get(1)
                .or_else(|| named.iter().find(|(n, _)| n == "module").map(|(_, v)| v));
            match m {
                None | Some(Value::Null) => None,
                Some(other) => Some(self.module_ref(other, pos)?),
            }
        } else {
            None
        };
        Ok((name, module))
    }

    /// Whether the module bound to namespace `ns` defines a member `name` of the
    /// given kind (function/mixin/variable). An unknown namespace is an error.
    fn module_member_exists(
        &self,
        module: &ModuleRef,
        name: &str,
        kind: MemberKind,
        pos: Pos,
    ) -> Result<bool, Error> {
        if let ModuleRef::User(m) = module {
            // A built-in the module re-exports brings its own members along.
            let forwarded = || resolve_forwarded_builtin(m, name);
            return Ok(match kind {
                MemberKind::Function => m.function(name).is_some() || forwarded().is_some(),
                MemberKind::Mixin => {
                    m.mixin(name).is_some() || resolve_forwarded_builtin_mixin(m, name).is_some()
                }
                MemberKind::Variable => {
                    m.var(name).is_some() || resolve_forwarded_builtin_var(m, name).is_some()
                }
            });
        }
        if let ModuleRef::Builtin(builtin) = *module {
            return Ok(match kind {
                MemberKind::Function => crate::builtins::module_has_member(builtin, name),
                MemberKind::Mixin => is_builtin_mixin(builtin, name),
                MemberKind::Variable => crate::builtins::module_var(builtin, name, pos).is_ok(),
            });
        }
        unreachable!("a module reference is a user or a built-in module")
    }

    /// `meta.module-variables/-functions/-mixins($module)`: a map from each
    /// (non-private) member name of the `@use`d module bound to `$module` to its
    /// value (variables) or a first-class reference (functions/mixins).
    ///
    /// The order is observable — the result is a map, and a Sass map keeps
    /// insertion order — and the two branches below order differently on
    /// purpose:
    ///
    /// - a BUILT-IN module answers in dart's DECLARATION order, from the member
    ///   table in `builtins`. `sass:math` ends with `div`, not `unit`, and
    ///   `sass:meta` begins `feature-exists, inspect, type-of` (#64).
    /// - a USER module answers SORTED BY NAME, and dart uses declaration order
    ///   there too, so this one still diverges (#209). It is not a choice so
    ///   much as what the data allows: the member scopes are `HashMap`s, whose
    ///   iteration order is randomized, so sorting is the only deterministic
    ///   answer available until the order is recorded. The reason no test
    ///   notices is that every spec module happens to declare its members
    ///   alphabetically — a property of the corpus, not of the compiler.
    ///
    /// So do NOT unify these by sorting both: that would undo #64. Unifying
    /// them the other way is #209.
    fn meta_module_members(
        &self,
        pos_args: &[Value],
        named: &[(String, Value)],
        pos: Pos,
        kind: MemberKind,
    ) -> Result<Value, Error> {
        if pos_args.len() > 1 {
            return Err(Error::at(
                format!("Only 1 argument allowed, but {} were passed.", pos_args.len()),
                pos,
            ));
        }
        let v = pos_args
            .first()
            .or_else(|| named.iter().find(|(n, _)| n == "module").map(|(_, v)| v))
            .ok_or_else(|| Error::at("Missing argument $module.".to_string(), pos))?;
        let module = match self.module_ref(v, pos)? {
            ModuleRef::User(module) => module,
            ModuleRef::Builtin(builtin) => {
                // A built-in module: all seven are modelled member by member,
                // from the one table in `builtins`. This used to say that only
                // `sass:meta` was, that the others "have no variables", and that
                // their callables are "dispatched, not enumerated" — none of the
                // three survived #64: `sass:math` has seven variables, and every
                // module's members are enumerable and callable as references.
                // The enumerated references belong to the module, not to the
                // namespace they were reached through.
                let owner = crate::value::BuiltinModule::from_name(builtin);
                // Every built-in module answers now, from the one table in
                // `builtins`, and in DART'S ORDER — a Sass map keeps insertion
                // order, so this is observable. `sass:meta` was the only
                // module modelled member-by-member before, which is why every
                // other one returned an empty map (#64).
                let names: Vec<&str> = match kind {
                    MemberKind::Function => crate::builtins::module_function_names(builtin),
                    MemberKind::Mixin => crate::builtins::module_mixin_names(builtin).to_vec(),
                    MemberKind::Variable => crate::builtins::module_variable_names(builtin).to_vec(),
                };
                let entries: Vec<(Value, Value)> = names
                    .into_iter()
                    .map(|name| {
                        let key = Value::Str(SassStr {
                            text: name.to_string().into(),
                            quoted: true,
                        });
                        let val = match kind {
                            MemberKind::Function => Value::function(SassFunction {
                                name: name.to_string(),
                                css: false,
                                module: owner,
                                user: None,
                            }),
                            MemberKind::Mixin => Value::Mixin(Box::new(SassMixin {
                                name: name.to_string(),
                                user: None,
                            })),
                            // The real value, not `null`: dart answers
                            // `("e": 2.718281828459045, "pi": …)` and this
                            // used to answer `("e": null, …)` — the keys were
                            // right and every value was wrong. `module_var`
                            // already owned these; nothing was asking it.
                            //
                            // PROPAGATED, where this was `unwrap_or(Null)`: a
                            // name the table lists that `module_var` cannot
                            // answer is a bug in this build, and `null` is a
                            // legitimate Sass value, so swallowing it dressed
                            // the bug up as data (r4119082581).
                            // `every_listed_variable_has_a_value` is what keeps
                            // this from firing.
                            MemberKind::Variable => crate::builtins::module_var(builtin, name, pos)?,
                        };
                        Ok((key, val))
                    })
                    .collect::<Result<Vec<_>, Error>>()?;
                return Ok(Value::Map(Map::new(entries)));
            }
        };
        let mut names: Vec<String> = match kind {
            MemberKind::Variable => module.vars.borrow().keys().cloned().collect(),
            MemberKind::Function => module.functions.borrow().keys().cloned().collect(),
            MemberKind::Mixin => module.mixins.borrow().keys().cloned().collect(),
        };
        names.retain(|n| !is_private_member(n));
        names.sort();
        let entries: Vec<(Value, Value)> = names
            .into_iter()
            .map(|name| {
                // Member names are canonicalized to the dashed form for the map
                // key (dart-sass: `$e_f` is keyed `"e-f"`); the value keeps the
                // variable's own value verbatim.
                let key = Value::Str(SassStr {
                    text: name.replace('_', "-").into(),
                    quoted: true,
                });
                let val = match kind {
                    MemberKind::Variable => module.var(&name).unwrap_or(Value::Null),
                    MemberKind::Function => Value::function(SassFunction {
                        name: name.clone(),
                        css: false,
                        module: None,
                        user: module
                            .function(&name)
                            .map(|f| Rc::clone(&f) as Rc<dyn std::any::Any>),
                    }),
                    MemberKind::Mixin => Value::Mixin(Box::new(SassMixin {
                        name: name.clone(),
                        user: module.mixin(&name).map(|m| m as Rc<dyn std::any::Any>),
                    })),
                };
                (key, val)
            })
            .collect();
        Ok(Value::Map(Map::new(entries)))
    }

    /// `meta.variable-exists($name)` / `meta.global-variable-exists($name)`:
    /// whether a variable of that name is in scope (globally only when
    /// `global`). Names are matched dash/underscore-insensitively.
    fn meta_variable_exists(
        &self,
        pos_args: &[Value],
        named: &[(String, Value)],
        pos: Pos,
        global: bool,
    ) -> Result<Value, Error> {
        // Only `global-variable-exists` takes the optional `$module` namespace.
        let (name, module) = self.exists_name_module_args(pos_args, named, pos, global)?;
        if let Some(ns) = module {
            return Ok(Value::Bool(self.module_member_exists(
                &ns,
                &name,
                MemberKind::Variable,
                pos,
            )?));
        }
        let key = normalize_arg_name(&name);
        let scopes: &[Scope] = if global { &self.scopes[..1] } else { &self.scopes };
        let found = scopes
            .iter()
            .any(|s| s.borrow().keys().any(|k| normalize_arg_name(k) == key));
        if found {
            return Ok(Value::Bool(true));
        }
        // A variable exposed unprefixed via `@use … as *` (or forwarded into
        // one) — from a user module or a built-in one. Exposure of two
        // DIFFERENT variables under the name is ambiguous.
        Ok(Value::Bool(self.star_variable(&name, pos)?.is_some()))
    }

    /// `meta.mixin-exists($name)`: whether a mixin of that name is defined.
    fn meta_mixin_exists(
        &self,
        pos_args: &[Value],
        named: &[(String, Value)],
        pos: Pos,
    ) -> Result<Value, Error> {
        let (name, module) = self.exists_name_module_args(pos_args, named, pos, true)?;
        if let Some(ns) = module {
            return Ok(Value::Bool(self.module_member_exists(
                &ns,
                &name,
                MemberKind::Mixin,
                pos,
            )?));
        }
        let key = normalize_arg_name(&name);
        let local = self.lookup_mixin_norm(&key).is_some();
        if local {
            return Ok(Value::Bool(true));
        }
        let count = self.star_member_count(&name, MemberKind::Mixin)
            + self.star_builtin_hits(&name, MemberKind::Mixin).len();
        if count > 1 {
            return Err(Error::at(
                "This mixin is available from multiple global modules.",
                pos,
            ));
        }
        Ok(Value::Bool(count >= 1))
    }

    /// `meta.function-exists($name)`: whether a user `@function` or a built-in
    /// of that name exists.
    fn meta_function_exists(
        &self,
        pos_args: &[Value],
        named: &[(String, Value)],
        pos: Pos,
    ) -> Result<Value, Error> {
        let (name, module) = self.exists_name_module_args(pos_args, named, pos, true)?;
        if let Some(ns) = module {
            return Ok(Value::Bool(self.module_member_exists(
                &ns,
                &name,
                MemberKind::Function,
                pos,
            )?));
        }
        let key = normalize_arg_name(&name);
        let user = self.lookup_function_norm(&key).is_some();
        if user {
            return Ok(Value::Bool(true));
        }
        // A function exposed unprefixed via `@use … as *` (or forwarded into a
        // module that is itself `@use`d as `*`), and a BUILT-IN module's member
        // exposed the same way — `map.get` is no global, so only that lookup
        // finds it. They compete for one name, so one count covers both.
        let count = self.star_member_count(&name, MemberKind::Function)
            + self.star_builtin_hits(&name, MemberKind::Function).len();
        if count > 1 {
            return Err(Error::at(
                "This function is available from multiple global modules.",
                pos,
            ));
        }
        if count >= 1 {
            return Ok(Value::Bool(true));
        }
        Ok(Value::Bool(
            crate::builtins::is_builtin(&name)
                || crate::builtins::EVAL_GLOBAL_NAMES.contains(&name.replace('_', "-").as_str()),
        ))
    }

    /// Dart compares the ultimate writing modules for variable identity.
    /// Two forwards of the same module may expose different read shadows or
    /// differently prefixed names. The first matching view supplies the value.
    pub(super) fn star_variable(&self, name: &str, pos: Pos) -> Result<Option<StarVariable<'_>>, Error> {
        if is_private_member(name) {
            return Ok(None);
        }
        let mut users = self
            .star_user_modules
            .iter()
            .filter(|m| m.local_var(&m.vars.borrow(), name).is_some());
        let first = users.next();
        let mut builtins = self.star_builtin_hits(name, MemberKind::Variable).into_iter();
        let builtin = builtins.next();
        let ambiguous = || Error::at("This variable is available from multiple global modules.", pos);
        if let Some(first) = first {
            if builtin.is_some() {
                return Err(ambiguous());
            }
            if let Some(second) = users.next() {
                let home = first.variable_write_target(name).0;
                if std::iter::once(second)
                    .chain(users)
                    .any(|m| !std::ptr::eq(m.variable_write_target(name).0, home))
                {
                    return Err(ambiguous());
                }
            }
            return Ok(Some(StarVariable::User(first)));
        }
        if builtins.next().is_some() {
            return Err(ambiguous());
        }
        Ok(builtin.map(|(owner, bare)| StarVariable::Builtin(owner, bare)))
    }

    /// Every built-in member a `name` written unprefixed reaches through a
    /// `@use … as *` — a built-in module starred directly, or a user module
    /// starred that re-exports one with `@forward "sass:…"` (under whatever
    /// name that forward gives it).
    ///
    /// Deduplicated by IDENTITY, because that is what dart's ambiguity rule is
    /// about: `@use "fwd" as *` next to `@use "sass:map" as *`, where `fwd`
    /// forwards `sass:map`, exposes ONE `map.get` and resolves fine, while
    /// `sass:list`'s `index` next to `sass:string`'s is two members and an
    /// error.
    pub(super) fn star_builtin_hits(&self, name: &str, kind: MemberKind) -> Vec<(String, String)> {
        // The common case is no `@use … as *` at all; every call, variable and
        // include asks this, so answer it before allocating anything.
        if self.star_modules.is_empty() && self.star_user_modules.is_empty() {
            return Vec::new();
        }
        let canonical = normalize_var_name(name);
        let name = canonical.as_ref();
        let mut hits: Vec<(String, String)> = Vec::new();
        for m in self.star_modules.iter() {
            let owns = match kind {
                MemberKind::Function => crate::builtins::module_has_member(m, name),
                MemberKind::Variable => crate::builtins::module_variable_names(m).contains(&name),
                MemberKind::Mixin => is_builtin_mixin(m, name),
            };
            if owns && !hits.iter().any(|(owner, bare)| owner == m && bare == name) {
                hits.push((m.to_string(), name.to_owned()));
            }
        }
        for m in self
            .star_user_modules
            .iter()
            .filter(|m| !m.forwarded_builtins.is_empty())
        {
            // A module's OWN member shadows the built-in it forwards under the
            // same name — `@forward "sass:string"` beside `@function index` is
            // that module's `index`, namespaced and starred alike — so the
            // forwarded one is not a second member competing for the name.
            let own = match kind {
                MemberKind::Function => m.function(name).is_some(),
                MemberKind::Variable => m.local_var(&m.vars.borrow(), name).is_some(),
                MemberKind::Mixin => m.mixin(name).is_some(),
            };
            if own {
                continue;
            }
            let found = match kind {
                MemberKind::Function => resolve_forwarded_builtin(m, name),
                MemberKind::Variable => resolve_forwarded_builtin_var(m, name),
                MemberKind::Mixin => resolve_forwarded_builtin_mixin(m, name),
            };
            if let Some(hit) = found {
                if !hits.contains(&hit) {
                    hits.push(hit);
                }
            }
        }
        hits
    }

    /// Count how many `@use … as *` modules expose `name` as the given member
    /// kind; more than one means an unqualified reference is ambiguous.
    fn star_member_count(&self, name: &str, kind: MemberKind) -> usize {
        if is_private_member(name) {
            return 0;
        }
        self.star_user_modules
            .iter()
            .filter(|m| match kind {
                MemberKind::Variable => m.local_var(&m.vars.borrow(), name).is_some(),
                MemberKind::Mixin => m.mixin(name).is_some(),
                MemberKind::Function => m.function(name).is_some(),
            })
            .count()
    }

    /// `meta.content-exists()`: whether the enclosing mixin was passed a
    /// `@content` block. It is an error to call this outside a mixin body.
    fn meta_content_exists(&self, pos_args: &[Value], pos: Pos) -> Result<Value, Error> {
        if !pos_args.is_empty() {
            return Err(Error::at(
                format!("Only 0 arguments allowed, but {} were passed.", pos_args.len()),
                pos,
            ));
        }
        if self.in_mixin.last().copied() != Some(true) {
            return Err(Error::at(
                "content-exists() may only be called within a mixin.",
                pos,
            ));
        }
        let has = matches!(self.content_stack.last(), Some(Some(_)));
        Ok(Value::Bool(has))
    }

    /// Try `member` against a built-in module re-exported by `module` via
    /// `@forward "sass:x"` (honouring an `as p-*` prefix).
    fn try_forwarded_builtin_call(
        &mut self,
        module: &Rc<Module>,
        member: &str,
        args: &[CallArg],
        pos: Pos,
        length: usize,
    ) -> Result<Option<Value>, Error> {
        let Some((owner, bare)) = resolve_forwarded_builtin(module, member) else {
            return Ok(None);
        };
        // Reached through a `@forward "sass:…"`, the member is still that
        // module's — and still deprecated if it is (`m.feature-exists(…)`
        // after `@forward "sass:meta"`).
        let (mut pos_args, mut named, _) = self.eval_call_args(args)?;
        self.emit_call_deprecations(&bare, Some(&owner), pos, length);
        for v in &mut pos_args {
            *v = std::mem::replace(v, Value::Null).without_slash();
        }
        for (_, v) in &mut named {
            *v = std::mem::replace(v, Value::Null).without_slash();
        }
        // The `sass:meta` predicates resolve against the evaluator, which the
        // value-only dispatcher cannot do — a forwarded `meta.get-function` is
        // still `get-function`.
        if owner == "meta" {
            if let Some(r) = self.try_meta_eval_call(&bare, &pos_args, &named, pos, length) {
                return r.map(Some);
            }
        }
        let v = crate::builtins::call_module(&owner, &bare, &pos_args, &named, pos)?;
        self.emit_color_function_deprecation(&bare, Some(&owner), pos, length, &pos_args, &named);
        Ok(Some(v.without_slash()))
    }
}
