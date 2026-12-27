use super::*;

/// What evaluating a call's arguments as a calculation came to.
pub(super) enum CalcCall {
    /// The call stays in the output as a calculation.
    Preserved(Value),
    /// Every argument is a number, for the builtin to compute with. They are
    /// handed over rather than evaluated again: an argument can have side
    /// effects (`min(next-id(), 99)`).
    Args(Vec<Value>),
}

/// An evaluated argument as the value the builtin takes.
pub(super) fn calc_node_arg(node: &CalcNode) -> Value {
    match node {
        CalcNode::Number(n) => Value::Number(n.clone()),
        // A keyword, such as the strategy in `round(up, 7px, 1px)`.
        CalcNode::Str(s) => Value::Str(SassStr {
            text: s.as_str().into(),
            quoted: false,
        }),
        other => Value::calc(other.clone()),
    }
}

/// Reject numbers no calculation could combine: complex units, or two units
/// known to differ in kind (dart-sass `_verifyCompatibleNumbers`).
pub(super) fn verify_calc_numbers(nodes: &[CalcNode]) -> Result<(), Error> {
    let numbers: Vec<&Number> = nodes
        .iter()
        .filter_map(|n| match n {
            CalcNode::Number(n) => Some(n),
            _ => None,
        })
        .collect();
    if let Some(n) = numbers.iter().find(|n| n.has_complex_units()) {
        return Err(Error::unpositioned(format!(
            "Number {} isn't compatible with CSS calculations.",
            n.to_css(false)
        )));
    }
    // Only the kind of unit matters, and there are few kinds, so one number
    // stands for all of its kind: a long `hypot()` stays linear, and the first
    // clashing pair is the same.
    let kind = |n: &Number| (n.is_unitless(), crate::value::known_calc_class(n.unit()));
    let mut distinct: Vec<&Number> = Vec::new();
    for n in numbers {
        if !distinct.iter().any(|d| kind(d) == kind(n)) {
            distinct.push(n);
        }
    }
    for (i, a) in distinct.iter().enumerate() {
        for b in &distinct[i + 1..] {
            if a.is_unitless() != b.is_unitless() || crate::value::calc_units_incompatible(a.unit(), b.unit())
            {
                return Err(calc_incompatible(a, b, Pos::NONE));
            }
        }
    }
    Ok(())
}

/// The arguments as values, if every one folded to a number.
pub(super) fn calc_number_args(nodes: &[CalcNode]) -> Option<Vec<Value>> {
    nodes
        .iter()
        .map(|n| match n {
            CalcNode::Number(n) => Some(Value::Number(n.clone())),
            _ => None,
        })
        .collect()
}

impl<'a> Evaluator<'a> {
    /// Serialize a CSS math function (`min`/`max`/`clamp`/…) verbatim inside a
    /// `@supports` declaration: each argument is resolved through the
    /// (non-folding) calc machinery and joined with `, `. Used only when
    /// `in_supports_declaration` is set.
    pub(super) fn eval_supports_calc_func(
        &mut self,
        name: &str,
        args: &[CallArg],
        pos: Pos,
    ) -> Result<Value, Error> {
        if args.iter().any(|a| a.splat) {
            return Err(Error::at("Rest arguments can't be used with calculations.", pos));
        }
        let mut parts = Vec::with_capacity(args.len());
        for a in args {
            let inner = self.eval_calc_as(&a.value, false)?.to_calc_css(self.compressed());
            // A named argument (`min($a: 1)`) is not valid in a calculation, but
            // we preserve any name verbatim to mirror the surface syntax.
            match &a.name {
                Some(n) => parts.push(format!("${n}: {inner}")),
                None => parts.push(inner),
            }
        }
        Ok(Value::Str(SassStr {
            text: format!("{name}({})", parts.join(", ")).into(),
            quoted: false,
        }))
    }

    /// Try to evaluate a single-/double-argument math calculation (`sin`,
    /// `sqrt`, `pow`, `log`, `hypot`, …) as a calculation. Each argument is
    /// evaluated through the calc machinery, which rejects disallowed operators
    /// (`%`, comparisons) the way dart-sass does.
    ///
    /// - When *every* argument folds to a single number, returns
    ///   [`CalcCall::Args`]: the caller hands them to the ordinary builtin,
    ///   which computes the result and applies its unit checks (so `sqrt(2)`,
    ///   `sin(1deg)`, `sin(1px)`-the-error all behave exactly as before).
    /// - Otherwise the call is preserved as a calculation string, whether an
    ///   argument carries an opaque operand (`sin(2px + var(--c))`) or a sum
    ///   that does not fold (`sqrt(1px + 1vw)`; dart-sass 1.109.0 and 2.3.0,
    ///   2026-12-26).
    pub(super) fn try_eval_calc_math_call(
        &mut self,
        name: &str,
        args: &[CallArg],
    ) -> Result<CalcCall, Error> {
        let lname = name.to_ascii_lowercase();
        let (required, allowed) = match lname.as_str() {
            "atan2" | "mod" | "pow" | "rem" => (2, 2),
            "log" => (1, 2),
            "hypot" => (1, usize::MAX),
            _ => (1, 1),
        };
        // The syntax alone decides these, before any argument is evaluated.
        if args.is_empty() {
            return Err(Error::unpositioned("Missing argument."));
        }
        if args.len() > allowed {
            return Err(Error::unpositioned(format!(
                "Only {allowed} argument{} allowed, but {} were passed.",
                if allowed == 1 { "" } else { "s" },
                args.len()
            )));
        }
        let mut nodes = Vec::with_capacity(args.len());
        for a in args {
            nodes.push(self.eval_calc_as(&a.value, false)?);
        }
        // One `var()` may stand for several arguments (`pow(var(--both))`).
        if nodes.len() < required && !nodes.iter().any(|n| matches!(n, CalcNode::Str(_))) {
            return Err(Error::unpositioned(format!(
                "{required} arguments required, but only {} was passed.",
                nodes.len()
            )));
        }
        // Every argument is a plain number: let the builtin compute.
        if let Some(values) = calc_number_args(&nodes) {
            return Ok(CalcCall::Args(values));
        }
        // These combine their arguments, so the numbers among them must agree.
        if matches!(lname.as_str(), "atan2" | "hypot" | "mod" | "rem") {
            verify_calc_numbers(&nodes)?;
        }
        Ok(CalcCall::Preserved(Value::calc(CalcNode::Func {
            name: lname,
            args: nodes.into(),
        })))
    }

    /// What separates a preserved calculation's arguments: compressed output
    /// takes the space out, exactly as `CalcNode::Func` does for the calls that
    /// reach emit as a typed node rather than as text.
    fn calc_arg_sep(&self) -> &'static str {
        if self.compressed() {
            ","
        } else {
            ", "
        }
    }

    /// Evaluate a three-argument `clamp(min, value, max)` calculation. Each
    /// argument is evaluated through the calc machinery (rejecting `%` and other
    /// non-calculation operators). When every argument folds to a single number,
    /// the builtin clamps/unit-checks them as before; when an argument keeps a
    /// `var()`/calculation operand the call is preserved
    /// (`clamp(1% + 1px, 2px, 3px)`). A resolved operand with complex units is
    /// rejected like dart-sass.
    pub(super) fn try_eval_clamp(&mut self, args: &[CallArg], pos: Pos) -> Result<Value, Error> {
        let mut nodes = Vec::with_capacity(args.len());
        for a in args {
            let node = self.eval_calc_as(&a.value, false)?;
            if let Some(complex) = calc_complex_unit_operand(&node) {
                return Err(Error::at(
                    format!(
                        "Number calc({}) isn't compatible with CSS calculations.",
                        complex.to_calc_css(false)
                    ),
                    pos,
                ));
            }
            nodes.push(node);
        }
        // Every argument is a plain number: let the builtin clamp them (and run
        // its incompatible-unit and complex-unit checks).
        if let Some(values) = calc_number_args(&nodes) {
            return crate::builtins::call("clamp", &values, &[], pos);
        }
        let parts: Vec<String> = nodes.iter().map(|n| n.to_calc_css(self.compressed())).collect();
        Ok(Value::Str(SassStr {
            text: format!("clamp({})", parts.join(self.calc_arg_sep())).into(),
            quoted: false,
        }))
    }

    /// Evaluate a `calc-size(target, value)` calculation. The target (`auto`,
    /// `none`, `size`, a `var()`, or a nested calculation) and the optional
    /// value are each evaluated through the calc machinery and the call is kept
    /// preserved (`calc-size()` never reduces to a number). Exactly one or two
    /// arguments are accepted.
    pub(super) fn eval_calc_size(&mut self, args: &[CallArg], pos: Pos) -> Result<Value, Error> {
        if args.is_empty() {
            return Err(Error::at("Missing argument.", pos));
        }
        if args.len() > 2 {
            return Err(Error::at(
                format!("Only 2 arguments allowed, but {} were passed.", args.len()),
                pos,
            ));
        }
        let mut parts = Vec::with_capacity(args.len());
        for a in args {
            parts.push(self.eval_calc_as(&a.value, false)?.to_calc_css(self.compressed()));
        }
        Ok(Value::Str(SassStr {
            text: format!("calc-size({})", parts.join(self.calc_arg_sep())).into(),
            quoted: false,
        }))
    }

    /// Evaluate `expr` as an operand of a calculation of its own. `legacy` is
    /// for the functions named at `Evaluator::calc_legacy`.
    pub(super) fn eval_calc_as(&mut self, expr: &Expr, legacy: bool) -> Result<CalcNode, Error> {
        let saved = std::mem::replace(&mut self.calc_legacy, legacy);
        let node = self.eval_calc(expr);
        self.calc_legacy = saved;
        node
    }

    /// Whether a function replaces the calculation written `name(…)`, some
    /// casing of `calc`: a `@function`, a member of a `@use … as *` module, or a
    /// host function. Function names are case-sensitive, so `calc` does not
    /// replace `CALC(…)`, and plain CSS calls no function (dart-sass 1.109.0 and
    /// 2.3.0, 2026-12-26).
    pub(super) fn calc_is_shadowed(&self, name: &str) -> bool {
        !self.in_plain_css
            && (self.lookup_function(name).is_some()
                || self.star_user_modules.iter().any(|m| m.function(name).is_some())
                || self.options.functions.iter().any(|f| f.name == name))
    }

    /// Combine two operands, folding unless inside a `@supports` declaration.
    fn calc_operation(&self, op: CalcOp, l: CalcNode, r: CalcNode, pos: Pos) -> Result<CalcNode, Error> {
        if self.in_supports_declaration {
            return Ok(CalcNode::Op {
                op,
                left: std::rc::Rc::new(l),
                right: std::rc::Rc::new(r),
            });
        }
        if self.calc_legacy {
            if let (CalcNode::Number(a), CalcNode::Number(b)) = (&l, &r) {
                let sign = match op {
                    CalcOp::Add => 1.0,
                    CalcOp::Sub => -1.0,
                    CalcOp::Mul | CalcOp::Div => 0.0,
                };
                if sign != 0.0 && a.is_unitless() != b.is_unitless() {
                    let units = if a.is_unitless() { b } else { a };
                    return Ok(CalcNode::Number(units.copy_units(a.value + sign * b.value)));
                }
            }
        }
        fold_calc(op, l, r, pos)
    }

    /// Evaluate a Dart Sass 2.x slash list as a calculation's arithmetic.
    /// `min(1 + 6 / 2, 9)` parses as an ordinary call, so its first argument is
    /// the list `(1 + 6) / 2`; as a calculation it means `1 + (6 / 2)`. The
    /// elements are flattened back into the operators and operands as written
    /// and combined with the usual precedence (dart's
    /// `_adjustSlashPrecedence`).
    fn eval_slash_list_calc(&mut self, items: &[Expr]) -> Result<CalcNode, Error> {
        fn flatten<'e>(expr: &'e Expr, lead: (CalcOp, Pos), out: &mut Vec<((CalcOp, Pos), &'e Expr)>) {
            let (op, lhs, rhs) = match expr {
                Expr::Binary { op, lhs, rhs, pos } => match op {
                    BinOp::Add => ((CalcOp::Add, *pos), lhs, rhs),
                    BinOp::Sub => ((CalcOp::Sub, *pos), lhs, rhs),
                    BinOp::Mul => ((CalcOp::Mul, *pos), lhs, rhs),
                    _ => return out.push((lead, expr)),
                },
                _ => return out.push((lead, expr)),
            };
            flatten(lhs, lead, out);
            flatten(rhs, op, out);
        }
        let mut terms = Vec::new();
        for item in items {
            // The " " the parser puts between two adjacent slashes.
            if matches!(item, Expr::Ident(t) if t.as_plain() == Some(" ")) {
                return Err(Error::unpositioned(
                    "This expression can't be used in a calculation.",
                ));
            }
            flatten(item, (CalcOp::Div, Pos::NONE), &mut terms);
        }
        let mut sum: Option<(CalcNode, (CalcOp, Pos))> = None;
        let mut product: Option<CalcNode> = None;
        // A list node carries no position for its slashes, but a division never
        // fails.
        for ((op, pos), operand) in terms {
            // What is left of a `+` or `-` is combined before its right side is
            // evaluated, so the first error is the one reported.
            if matches!(op, CalcOp::Add | CalcOp::Sub) {
                if let Some(r) = product.take() {
                    let total = match sum.take() {
                        Some((l, (prev, at))) => self.calc_operation(prev, l, r, at)?,
                        None => r,
                    };
                    sum = Some((total, (op, pos)));
                }
            }
            let node = self.eval_calc(operand)?;
            product = Some(match product.take() {
                Some(l) => self.calc_operation(op, l, node, pos)?,
                None => node,
            });
        }
        match (sum, product) {
            (Some((l, (op, pos))), Some(r)) => self.calc_operation(op, l, r, pos),
            (None, Some(node)) => Ok(node),
            // Unreachable: a slash list has at least two elements.
            (_, None) => Err(Error::unpositioned("Expected expression.")),
        }
    }

    /// The arguments of a calculation function such as `round(7/2)` as values,
    /// when Dart Sass 2.x parsed a `/` in one of them as a slash list. `None`
    /// leaves them to the ordinary evaluation, which is right for every call
    /// without such a list (so for all of 1.x) and for one using an operator
    /// calculations lack.
    pub(super) fn eval_slash_list_calc_args(
        &mut self,
        args: &[CallArg],
        legacy: bool,
    ) -> Result<Option<Vec<Value>>, Error> {
        if args.iter().any(|a| a.splat || a.name.is_some())
            || !args.iter().any(|a| expr_has_slash_list(&a.value))
            || args.iter().any(|a| expr_is_calc_unsafe(&a.value))
        {
            return Ok(None);
        }
        args.iter()
            .map(|a| self.eval_calc_as(&a.value, legacy).map(|n| calc_node_arg(&n)))
            .collect::<Result<Vec<_>, Error>>()
            .map(Some)
    }

    /// Evaluate the interior of a `calc()` into a simplified node tree.
    /// Numeric `number <op> number` subtrees with compatible units fold;
    /// everything else (variables, interpolations, incompatible units) is
    /// preserved for canonical serialization, mirroring dart-sass's
    /// "only simplify number+number" rule.
    pub(super) fn eval_calc(&mut self, expr: &Expr) -> Result<CalcNode, Error> {
        match expr {
            Expr::Binary { op, lhs, rhs, pos } => {
                let calc_op = match op {
                    BinOp::Add => CalcOp::Add,
                    BinOp::Sub => CalcOp::Sub,
                    BinOp::Mul => CalcOp::Mul,
                    // Modulo, comparisons, and `and`/`or` are not arithmetic;
                    // dart-sass rejects them inside a calculation rather than
                    // evaluating them (`calc(1px % 2px)`, `calc(1 > 2)`).
                    _ => return Err(Error::at("This operation can't be used in a calculation.", *pos)),
                };
                let l = self.eval_calc(lhs)?;
                let r = self.eval_calc(rhs)?;
                self.calc_operation(calc_op, l, r, *pos)
            }
            Expr::Div { lhs, rhs, pos, .. } => {
                let l = self.eval_calc(lhs)?;
                let r = self.eval_calc(rhs)?;
                self.calc_operation(CalcOp::Div, l, r, *pos)
            }
            Expr::List {
                items,
                sep: ListSep::Slash,
                bracketed: false,
            } => self.eval_slash_list_calc(items),
            Expr::Unary {
                op: UnOp::Neg,
                operand,
            } => {
                let node = self.eval_calc(operand)?;
                match node {
                    CalcNode::Number(ref n) => Ok(CalcNode::Number(n.copy_units(-n.value))),
                    other => Ok(CalcNode::Op {
                        op: CalcOp::Mul,
                        left: std::rc::Rc::new(CalcNode::Number(Number::unitless(-1.0))),
                        right: std::rc::Rc::new(other),
                    }),
                }
            }
            // Parentheses around a single opaque operand (a `var()`,
            // identifier, or interpolation) are preserved verbatim; around a
            // number or an operation they are redundant and dropped (operator
            // precedence reintroduces them where needed).
            Expr::Paren(inner) => {
                let node = self.eval_calc(inner)?;
                match node {
                    CalcNode::Str(ref s) => Ok(CalcNode::Str(format!("({s})"))),
                    other => Ok(other),
                }
            }
            // A nested calc() flattens into the surrounding calculation —
            // except inside a `@supports` declaration, where dart-sass keeps the
            // calculation unsimplified, so the inner `calc(...)` stays wrapped.
            // Otherwise an unresolved single-string operand (an interpolation or
            // a `var()` substitution that is not a clean operand) is
            // parenthesized: dart-sass writes `calc(calc(#{"c*"}))` as
            // `calc((c*))` and `calc(1 + calc(var(--c)))` as `calc(1 +
            // (var(--c)))`. A clean identifier, number, operation, or complete
            // sub-calculation flattens without extra parens.
            // A function named `calc` shadows it here too: the call is then a
            // leaf, whose value `eval_expr` gets from that function.
            Expr::Calc(call) if !self.calc_is_shadowed(&call.name) => {
                let inner = &call.args[0].value;
                if self.in_supports_declaration {
                    let s = self.eval_calc_as(inner, false)?.to_calc_css(self.compressed());
                    return Ok(CalcNode::Str(format!("calc({s})")));
                }
                let node = self.eval_calc_as(inner, false)?;
                match node {
                    CalcNode::Str(ref s) if nested_calc_needs_parens(s) => {
                        Ok(CalcNode::Str(format!("({s})")))
                    }
                    other => Ok(other),
                }
            }
            // A space-separated list written directly in the calc interior is
            // an "unparsed" run: it is only valid when it contains a `var()`/
            // `env()` substitution, an interpolation, or a variable holding an
            // unquoted string — all of which dart-sass splices verbatim
            // (`calc(var(--c) 1)`, `calc(#{"1 +"} 2)` -> `calc(1 + 2)`,
            // `calc(1 $c)` with `$c: unquote("+ 2")` -> `calc(1 + 2)`). A
            // space-list of ordinary operands (`calc(1 2)`, `calc(c 1 2)`) or
            // of number-valued variables (`calc(1 $n)`) has no operator
            // between adjacent terms: "Missing math operator.".
            Expr::List {
                items,
                sep: ListSep::Space,
                bracketed: false,
            } => {
                let has_subst = items.iter().any(expr_has_substitution);
                if !has_subst
                    && !items
                        .iter()
                        .any(|e| matches!(e, Expr::Var { .. } | Expr::NsVar { .. }))
                {
                    return Err(Error::unpositioned("Missing math operator."));
                }
                let mut parts = Vec::with_capacity(items.len());
                let mut any_str = false;
                for it in items.iter() {
                    let node = self.eval_calc(it)?;
                    if matches!(node, CalcNode::Str(_)) {
                        any_str = true;
                    }
                    parts.push(node.to_calc_css(false));
                }
                // Variables alone only justify the splice when at least one
                // resolved to raw text.
                if !has_subst && !any_str {
                    return Err(Error::unpositioned("Missing math operator."));
                }
                Ok(CalcNode::Str(parts.join(" ")))
            }
            // Any leaf (number, var(), interpolation, ident) evaluates to a
            // value and becomes a calc operand.
            other => {
                let v = self.eval_expr(other)?;
                // The calc constants `pi`/`e`/`infinity`/`-infinity`/`nan`
                // (case-insensitive) resolve to their numeric values inside a
                // calculation, so `calc(infinity * 2)` folds to `calc(infinity)`
                // and `calc(NaN)` canonicalizes its spelling.
                if let Value::Str(s) = &v {
                    if !s.quoted {
                        if let Some(value) = calc_constant(&s.text) {
                            return Ok(CalcNode::Number(Number::unitless(value)));
                        }
                    }
                }
                // Only a number, a nested calculation, or an unquoted string
                // (a `var()`, interpolation, ident, or other special CSS value)
                // is a legal calculation operand. A null, bool, color, list,
                // map, or quoted string evaluated into the calc — typically via
                // a `$variable` or function call — is rejected the way
                // dart-sass does ("Value … can't be used in a calculation.").
                match &v {
                    Value::Number(_) | Value::Calc(_) | Value::Slash(_, _) => {}
                    Value::Str(s) if !s.quoted => {}
                    value => {
                        let message =
                            format!("Value {} can't be used in a calculation.", calc_value_repr(value));
                        return Err(match other {
                            Expr::Var { name, pos } => Error::at(message, *pos).with_length(1 + name.len()),
                            Expr::Func(f) => Error::at(message, f.pos).with_length(f.length),
                            _ => Error::unpositioned(message),
                        });
                    }
                }
                Ok(value_to_calc_node(v))
            }
        }
    }
}
