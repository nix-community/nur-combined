//! The order `meta.module-variables/-functions/-mixins` lists a user module's
//! members in (#209).
//!
//! The member tables themselves are `HashMap`s, which is what the lookups on
//! the hot path want and which has no order to report. So the order is recorded
//! beside them: a module keeps the names IT declared, as it declared them, plus
//! one [`ForwardView`] per `@forward`, and [`Module::member_keys`] combines the
//! two only when a `meta.module-*` call asks.
//!
//! The combination ports dart's map views (`_EnvironmentModule._memberMap`,
//! `MergedMapView`, `ForwardedModuleView`, `ShadowedModuleView`) rather than a
//! rule of thumb, because their composition is observable: read against and
//! measured with dart-sass 1.104.1 on 2026-12-24.

use super::*;
use crate::ast::ForwardMember;
use crate::fxhash::FxHashSet;

/// One `T` per kind of member.
#[derive(Default)]
pub(super) struct PerKind<T> {
    vars: T,
    functions: T,
    mixins: T,
}

impl<T> PerKind<T> {
    fn of(&self, kind: MemberKind) -> &T {
        match kind {
            MemberKind::Variable => &self.vars,
            MemberKind::Function => &self.functions,
            MemberKind::Mixin => &self.mixins,
        }
    }

    fn of_mut(&mut self, kind: MemberKind) -> &mut T {
        match kind {
            MemberKind::Variable => &mut self.vars,
            MemberKind::Function => &mut self.functions,
            MemberKind::Mixin => &mut self.mixins,
        }
    }
}

/// Member names of each kind, canonical (dashed).
type MemberNames = PerKind<Vec<String>>;

/// The names a module declares, end to end in one buffer. Every module pays
/// for recording and almost none is ever listed, so a name costs a copy here
/// and not an allocation: one `String` each was 2.4% of the instructions of a
/// compile that only declares members (measured 2026-12-24).
#[derive(Default)]
pub(super) struct DeclaredNames {
    text: String,
    /// Where each name ends in `text`.
    ends: Vec<usize>,
}

impl DeclaredNames {
    #[inline]
    fn push(&mut self, name: &str) {
        self.text.push_str(name);
        self.ends.push(self.text.len());
    }

    fn iter(&self) -> impl Iterator<Item = &str> {
        let mut start = 0;
        self.ends.iter().map(move |&end| {
            let name = &self.text[start..end];
            start = end;
            name
        })
    }

    fn remove_all(&mut self, taken: &FxHashSet<String>) {
        if taken.is_empty() || self.ends.is_empty() {
            return;
        }
        let mut kept = DeclaredNames::default();
        for name in self.iter() {
            if !taken.contains(normalize_var_name(name).as_ref()) {
                kept.push(name);
            }
        }
        *self = kept;
    }
}

const KINDS: [MemberKind; 3] = [MemberKind::Variable, MemberKind::Function, MemberKind::Mixin];

/// The declarations of the module being evaluated, in the order they ran.
pub(super) struct OrderRecorder {
    /// The module's global scope. A callable or `@content` block of another
    /// module runs in that module's scopes, and its `!global` writes are not
    /// this module's declarations.
    scope: Scope,
    /// As written: a variable's name is made canonical when it is listed.
    pub(super) names: PerKind<DeclaredNames>,
    // Only a top-level import of a forwarding file can insert callables
    // that don't count as own declarations. Allocate only for those imports.
    imported: Option<Box<PerKind<FxHashSet<String>>>>,
}

impl OrderRecorder {
    pub(super) fn new(scope: &Scope) -> Self {
        OrderRecorder {
            scope: Rc::clone(scope),
            names: PerKind::default(),
            imported: None,
        }
    }
}

/// One `@forward`, as the member listing sees it.
pub(super) struct ForwardView {
    module: Rc<Module>,
    /// Number of late variables visible when this view was sealed.
    late_count: usize,
    /// Canonical, like every name here.
    prefix: Option<String>,
    show: Option<MemberNames>,
    hide: MemberNames,
    /// Names a later `@import` of a forwarding file took over (dart's
    /// `ShadowedModuleView`).
    shadowed: MemberNames,
}

/// Split a `show`/`hide` list by member kind, keeping its order.
fn clause_names(list: &[ForwardMember]) -> MemberNames {
    let mut names = MemberNames::default();
    for member in list {
        match member {
            ForwardMember::Var(n) => names.vars.push(normalize_var_name(n).into_owned()),
            ForwardMember::Name(n) => {
                let n = normalize_var_name(n).into_owned();
                names.functions.push(n.clone());
                names.mixins.push(n);
            }
        }
    }
    names
}

impl ForwardView {
    pub(super) fn new(
        module: Rc<Module>,
        prefix: Option<&str>,
        show: Option<&[ForwardMember]>,
        hide: Option<&[ForwardMember]>,
    ) -> Self {
        let late_count = module.order.late_vars.borrow().len();
        ForwardView {
            module,
            late_count,
            prefix: prefix.map(|p| normalize_var_name(p).into_owned()),
            show: show.map(clause_names),
            hide: hide.map(clause_names).unwrap_or_default(),
            shadowed: MemberNames::default(),
        }
    }

    fn unfiltered_vars(&self) -> bool {
        self.show.is_none() && self.hide.vars.is_empty() && self.shadowed.vars.is_empty()
    }

    fn keys(&self, kind: MemberKind) -> Rc<MemberKeys> {
        self.filter_keys(kind, self.module.member_keys(kind))
    }

    fn filter_keys(&self, kind: MemberKind, mut keys: Rc<MemberKeys>) -> Rc<MemberKeys> {
        if matches!(kind, MemberKind::Variable) && self.late_count != 0 {
            let late = self.module.order.late_vars.borrow();
            let visible = &late[..self.late_count];
            if keys.parts.is_empty() {
                let names = keys.names().map(str::to_owned).chain(visible.iter().cloned());
                keys = MemberKeys::flat(names.collect());
            } else if self.prefix.is_none() && self.unfiltered_vars() {
                // A plain forward replays the live parts of a merged map.
                // Its own declarations always form the final part.
                if let Some(own) = Rc::make_mut(&mut keys).parts.last_mut() {
                    own.extend_from_slice(visible);
                }
            }
        }
        if let Some(prefix) = &self.prefix {
            keys = MemberKeys::flat(keys.names().map(|n| format!("{prefix}{n}")).collect());
        }
        if let Some(show) = &self.show {
            // The CLAUSE's order, not the module's: dart intersects the
            // `show` set with the map's keys.
            let present: FxHashSet<&str> = keys.names().collect();
            let mut seen: FxHashSet<&str> = FxHashSet::default();
            let shown = show.of(kind).iter().map(String::as_str);
            let shown = shown.filter(|n| present.contains(n) && seen.insert(n));
            let shown = MemberKeys::flat(shown.map(str::to_string).collect());
            keys = shown;
        } else {
            keys = keys.without(self.hide.of(kind));
        }
        keys.without(self.shadowed.of(kind))
    }
}

impl Forwarded {
    /// A callable may extend an already forwarded module while this sheet
    /// runs. At sheet end capture those variables with their original write
    /// targets. A show/hide view fixed its keys at the directive instead.
    pub(super) fn finish_variable_views(&mut self) {
        for view in &mut self.views {
            let module = &view.module;
            let late = module.order.late_vars.borrow();
            if late.len() == view.late_count || !view.unfiltered_vars() {
                continue;
            }
            let prefix = view.prefix.as_deref().unwrap_or_default();
            for name in &late[view.late_count..] {
                let key = format!("{prefix}{name}");
                if is_private_member(&key) {
                    continue;
                }
                if let Some(value) = module.var(name) {
                    let origin = VarOrigin {
                        module: Rc::clone(module),
                        name: Rc::from(name.as_str()),
                        span: module.var_span(name),
                    };
                    self.vars.entry(key).or_insert((value, Rc::new(origin)));
                }
            }
            view.late_count = late.len();
        }
    }
}

/// The keys of one of dart's member maps.
#[derive(Clone)]
pub(super) struct MemberKeys {
    /// Each name with the index in `parts` of the map it is read from.
    entries: Vec<(String, usize)>,
    /// For a `MergedMapView`, the key lists of the maps it merged. Empty for
    /// any other map.
    parts: Vec<Vec<String>>,
}

impl MemberKeys {
    fn flat(names: Vec<String>) -> Rc<Self> {
        Rc::new(MemberKeys {
            entries: names.into_iter().map(|n| (n, 0)).collect(),
            parts: Vec::new(),
        })
    }

    pub(super) fn names(&self) -> impl Iterator<Item = &str> {
        self.entries.iter().map(|(n, _)| n.as_str())
    }

    /// Drop `hidden` names. An empty list leaves the map as it is, merged or
    /// not; a filtered one is no longer a `MergedMapView`.
    fn without(self: Rc<Self>, hidden: &[String]) -> Rc<Self> {
        if hidden.is_empty() {
            return self;
        }
        let hidden: FxHashSet<&str> = hidden.iter().map(String::as_str).collect();
        let kept = self.names().filter(|n| !hidden.contains(n));
        MemberKeys::flat(kept.map(str::to_string).collect())
    }

    /// dart's `MergedMapView`. A repeated key keeps its first position and
    /// reads from the last map that has it. A map that is itself merged is
    /// taken apart, and its parts are added in the order its keys first read
    /// from them: a module that shadows a forwarded member and is then
    /// forwarded itself lists differently from the way it lists on its own.
    fn merge(maps: &[Rc<MemberKeys>]) -> Rc<Self> {
        let mut entries: Vec<(String, usize)> = Vec::new();
        let mut parts: Vec<Vec<String>> = Vec::new();
        let mut index: HashMap<String, usize> = HashMap::default();
        // Dart replays one part per key. Its first visit sets positions,
        // its last visit decides ownership. Compare (map, last visit) so
        // even interleaved owners need only one scan and copy per part.
        let mut last_visits = Vec::new();
        let mut add = |part: Vec<String>, last: (usize, usize)| {
            last_visits.push(last);
            for name in &part {
                if let Some(&at) = index.get(name) {
                    let owner = &mut entries[at].1;
                    if last_visits[*owner] < last {
                        *owner = parts.len();
                    }
                } else {
                    index.insert(name.clone(), entries.len());
                    entries.push((name.clone(), parts.len()));
                }
            }
            parts.push(part);
        };
        for (i, map) in maps.iter().enumerate() {
            if map.parts.is_empty() {
                add(map.names().map(str::to_string).collect(), (i, 0));
                continue;
            }
            let mut last = vec![None; map.parts.len()];
            for (visit, &(_, part)) in map.entries.iter().enumerate() {
                last[part] = Some(visit);
            }
            for &(_, part) in &map.entries {
                if let Some(visit) = last[part].take() {
                    add(map.parts[part].clone(), (i, visit));
                }
            }
        }
        Rc::new(MemberKeys { entries, parts })
    }
}

/// Only the keys are stable between writes. Resolve values on each call.
struct Listing {
    table_len: usize,
    names: Rc<[Rc<str>]>,
}

/// Cache each module's load-time order once per kind. Only allocate the
/// final public listings for modules actually inspected by meta.module-*.
pub(super) struct ModuleOrder {
    listed: RefCell<Option<Box<PerKind<Option<Listing>>>>>,
    own: PerKind<DeclaredNames>,
    late_vars: RefCell<Vec<String>>,
    forwards: Vec<ForwardView>,
    keys: [std::cell::OnceCell<Rc<MemberKeys>>; 3],
}

impl ModuleOrder {
    pub(super) fn new(own: PerKind<DeclaredNames>, forwards: Vec<ForwardView>) -> Self {
        ModuleOrder {
            listed: Default::default(),
            own,
            late_vars: RefCell::default(),
            forwards,
            keys: Default::default(),
        }
    }

    fn merge_keys(&self, kind: MemberKind) -> Rc<MemberKeys> {
        let own = self.own.of(kind).iter().filter(|n| !is_private_member(n));
        let own = MemberKeys::flat(own.map(|n| normalize_var_name(n).into_owned()).collect());
        let mut maps = Vec::new();
        for view in &self.forwards {
            let keys = view.module.order.keys[kind as usize]
                .get()
                .expect("forward visited first");
            let keys = view.filter_keys(kind, Rc::clone(keys));
            if !keys.entries.is_empty() {
                maps.push(keys);
            }
        }
        if maps.is_empty() {
            return own;
        }
        maps.push(own);
        MemberKeys::merge(&maps)
    }
}

impl Module {
    /// The public members of one kind, in dart's order: forwarded ones first,
    /// then the module's own.
    fn member_keys(&self, kind: MemberKind) -> Rc<MemberKeys> {
        let index = kind as usize;
        if let Some(keys) = self.order.keys[index].get() {
            return Rc::clone(keys);
        }

        // A chain can be loaded one module at a time, so its depth isn't
        // bounded by the loader's stack guard. Fill caches in postorder on
        // an explicit stack. The loader already rejects module cycles.
        let mut pending = vec![(&self.order, false)];
        while let Some((order, expanded)) = pending.pop() {
            let cache = &order.keys[index];
            if cache.get().is_some() {
                continue;
            }
            if !expanded && !order.forwards.is_empty() {
                pending.push((order, true));
                pending.extend(order.forwards.iter().map(|view| (&view.module.order, false)));
                continue;
            }
            cache.get_or_init(|| order.merge_keys(kind));
        }
        Rc::clone(self.order.keys[index].get().expect("root visited last"))
    }

    /// The names `meta.module-*` lists: [`Self::member_keys`], checked against
    /// the member table, which is the authority on what exists.
    pub(super) fn listed_members(&self, kind: MemberKind) -> Rc<[Rc<str>]> {
        let mut cache = self.order.listed.borrow_mut();
        let slot = cache.get_or_insert_with(Default::default).of_mut(kind);
        match kind {
            MemberKind::Variable => self.listing(kind, slot, &self.vars.borrow()),
            MemberKind::Function => self.listing(kind, slot, &self.functions.borrow()),
            MemberKind::Mixin => self.listing(kind, slot, &self.mixins.borrow()),
        }
    }

    fn listing<T>(
        &self,
        kind: MemberKind,
        slot: &mut Option<Listing>,
        table: &HashMap<String, T>,
    ) -> Rc<[Rc<str>]> {
        // Once loaded, member tables only replace values or append names.
        // If removal or renaming is introduced, length alone will no longer
        // detect every change to the public keys.
        if let Some(listing) = slot {
            if listing.table_len == table.len() {
                return Rc::clone(&listing.names);
            }
        }
        let keys = self.member_keys(kind);
        let public = table.keys().filter(|n| !is_private_member(n));
        let mut left: FxHashSet<_> = public.map(|n| normalize_var_name(n)).collect();
        let mut names = Vec::with_capacity(left.len());
        let mut add = |name: &str| {
            if left.remove(name) {
                names.push(Rc::<str>::from(name));
            }
        };
        keys.names().for_each(&mut add);
        // Dart Sass 1.104.1 (2026-12-24): PublicMemberMapView is live.
        // MergedMapView fixes its keys when the module finishes loading.
        if matches!(kind, MemberKind::Variable) && keys.parts.is_empty() {
            for name in self.order.late_vars.borrow().iter() {
                add(name);
            }
        }
        let names: Rc<[Rc<str>]> = names.into();
        *slot = Some(Listing {
            table_len: table.len(),
            names: Rc::clone(&names),
        });
        names
    }
}

impl<'a> Evaluator<'a> {
    /// Dart Sass 1.104.1 (2026-12-24) finishes each sheet, including an
    /// imported partial, by declaring its still-unassigned globals in source
    /// order. Doing this before execution would make them visible to reads,
    /// control-flow assignments and `@use ... as *` during evaluation.
    pub(super) fn settle_global_slots(&mut self, stmts: &[Stmt]) -> Result<(), Error> {
        crate::stack::check()?;
        for stmt in stmts {
            let body: &[Stmt] = match stmt {
                Stmt::VarDecl(v) if v.is_global && v.namespace.is_none() => {
                    // A top-level null already has its slot and owner.
                    // Within a rule, a null outer binding permits a local
                    // declaration just as it does for an explicit !default.
                    if self.scopes.len() == 1 {
                        if self.scopes[0].borrow().contains_key(&v.name)
                            || self.star_variable(&v.name, v.span.0)?.is_some()
                        {
                            continue;
                        }
                    } else if self.default_is_set(v)? {
                        continue;
                    }
                    self.assign(&v.name, Value::Null, VarSpan::default());
                    continue;
                }
                Stmt::If(branches) => {
                    for branch in branches.iter() {
                        self.settle_global_slots(&branch.body)?;
                    }
                    continue;
                }
                Stmt::FunctionDef(c) | Stmt::MixinDef(c) => &c.body,
                Stmt::Include(inc) => inc.content.as_deref().unwrap_or_default(),
                Stmt::Rule(r) => &r.body,
                Stmt::PropertySet(p) => &p.body,
                Stmt::For(f) => &f.body,
                Stmt::Each(e) => &e.body,
                Stmt::While { body, .. } | Stmt::AtRoot { body, .. } => body,
                Stmt::Media(m) => &m.body,
                Stmt::Supports(s) => &s.body,
                Stmt::Keyframes(k) => &k.body,
                Stmt::AtRule(ar) => ar.body.as_deref().unwrap_or_default(),
                Stmt::InterpAtRule(ar) => ar.body.as_deref().unwrap_or_default(),
                _ => continue,
            };
            if !body.is_empty() {
                self.settle_global_slots(body)?;
            }
        }
        Ok(())
    }

    /// Record the first insertion in the owner of the active lexical scope.
    pub(super) fn record_global_variable(&mut self, name: &str, new: bool) {
        if !new {
            return;
        }
        if let Some(recorder) = &mut self.member_order {
            if Rc::ptr_eq(&self.scopes[0], &recorder.scope) {
                recorder.names.vars.push(name);
                return;
            }
        }
        // An escaped callable from a nested import can introduce a name
        // after its module has finished evaluating. Only this rare path
        // needs to find the retained module by its captured global frame.
        if self.scopes.len() > 1 && !is_private_member(name) {
            let cache = self.module_cache.borrow();
            if let Some(module) = cache.values().find(|m| Rc::ptr_eq(&m.vars, &self.scopes[0])) {
                module
                    .order
                    .late_vars
                    .borrow_mut()
                    .push(normalize_var_name(name).into_owned());
            }
        }
    }

    /// A function or mixin was defined in the innermost frame.
    pub(super) fn record_callable(&mut self, kind: MemberKind, name: &str, new: bool) {
        if self.scopes.len() != 1 {
            return;
        }
        let Some(recorder) = &mut self.member_order else {
            return;
        };
        // A local redeclaration of an imported callable is its first own
        // definition. Other replacements retain their original position.
        if new
            || recorder
                .imported
                .as_mut()
                .is_some_and(|set| set.of_mut(kind).remove(name))
        {
            recorder.names.of_mut(kind).push(name);
        }
    }

    /// A top-level `@import` brought in a file with these `@forward`s: they
    /// become the importing module's own forwards, and take their names over
    /// from everything declared or forwarded before (dart `importForwards`).
    pub(super) fn import_forward_views(&mut self, views: Vec<ForwardView>) {
        let Some(recorder) = &mut self.member_order else {
            return;
        };
        if views.is_empty() {
            return;
        }
        let collect_taken = |kind| {
            let keys: Vec<_> = views.iter().map(|v| v.keys(kind)).collect();
            let names = keys.iter().flat_map(|k| k.names().map(str::to_string));
            names.collect::<FxHashSet<String>>()
        };
        let taken = PerKind {
            vars: collect_taken(MemberKind::Variable),
            functions: collect_taken(MemberKind::Function),
            mixins: collect_taken(MemberKind::Mixin),
        };
        for kind in KINDS {
            recorder.names.of_mut(kind).remove_all(taken.of(kind));
        }
        // A forward that loses a name moves behind the ones that do not.
        let mut kept = Vec::new();
        let mut moved = Vec::new();
        for mut view in std::mem::take(&mut self.forwarded.views) {
            let mut loses = false;
            for kind in KINDS {
                let keys = view.keys(kind);
                let lost = keys.names().filter(|n| taken.of(kind).contains(*n));
                let lost: Vec<String> = lost.map(str::to_string).collect();
                loses |= !lost.is_empty();
                view.shadowed.of_mut(kind).extend(lost);
            }
            if loses {
                moved.push(view);
            } else {
                kept.push(view);
            }
        }
        if !taken.functions.is_empty() || !taken.mixins.is_empty() {
            let imported = recorder.imported.get_or_insert_with(Default::default);
            imported.functions.extend(taken.functions);
            imported.mixins.extend(taken.mixins);
        }
        kept.extend(moved);
        kept.extend(views);
        self.forwarded.views = kept;
    }
}
