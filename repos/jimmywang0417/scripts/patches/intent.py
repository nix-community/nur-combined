"""Regenerate only edits for which this repository defines a narrow policy."""

from .inputs import CC, DSH, IDE, TRAY
from .syntax import function, functions, one, parse, port, require, spelling, walk

FIELDS = ("auto_start_daemon", "auto_stop_daemon")
# Tests that exercise *enabled* lifecycle behavior must opt in. Do not
# globally substitute defaults or rewrite assertions to make the suite pass.
FIXTURES = (
    "running",
    "first_poll_autostarts_a_stopped_daemon_once",
    "first_poll_leaves_running_daemon_alone_or_respects_setting",
    "autostart_waits_for_a_mutation_made_before_the_first_poll",
    "autostart_waits_for_a_target_switch_being_written",
    "quit_before_the_first_poll_does_not_start_the_daemon",
    "quit_after_a_start_waits_for_a_fresh_poll_before_deciding",
    "a_poll_begun_before_the_command_finished_does_not_count",
    "quit_after_an_offline_save_stops_nothing_it_does_not_see_running",
    "a_lost_poller_cannot_hang_quitting",
)
HELPERS = r'''    fn managed() -> Settings {
        Settings {
            auto_start_daemon: true,
            auto_stop_daemon: true,
            ..Settings::default()
        }
    }

    #[test]
    fn lifecycle_is_opt_in() {
        let settings: Settings = toml::from_str("").unwrap();
        assert_eq!(settings, Settings::default());
        assert!(!settings.auto_start_daemon && !settings.auto_stop_daemon);
        let (_, fx) = update(&state(settings.clone()), polled(Status::Stopped));
        assert!(fx.is_empty(), "default must not start the daemon");
        let (active, _) = update(&state(settings), polled(Status::Running));
        let (_, fx) = update(&active, Event::Terminate);
        assert_eq!(fx, [Effect::Exit], "default must leave a running daemon alone");
        let explicit: Settings =
            toml::from_str("auto_start_daemon=true\nauto_stop_daemon=true").unwrap();
        assert_eq!(explicit, managed());
    }

'''
GUARD = 'if (g_strcmp0(base_url, DEFAULT_URL) != 0) return;'

POSIX_GUARD = 'if (base_url == NULL || strcmp(base_url, DEFAULT_URL) != 0) return;'


def defaults(config):
    root = parse("src/config.rs", config)
    impl = one((node for node in walk(root) if node.type == "impl_item"
                and node.child_by_field_name("trait") is not None
                and spelling(node.child_by_field_name("trait")) == "Default"
                and spelling(node.child_by_field_name("type")) == "Settings"), "Default for Settings")
    body = function(impl, "default")
    for field in FIELDS:
        init = one((n for n in walk(body) if n.type == "field_initializer"
                    and spelling(n.child_by_field_name("field")) == field), field)
        value = init.child_by_field_name("value")
        require(value.type == "boolean_literal", "nonliteral daemon policy")
        yield value


def rewrite(source, edits):
    raw = source.encode()
    for start, end, replacement in sorted(edits, reverse=True):
        raw = raw[:start] + replacement.encode() + raw[end:]
    return raw.decode()


def tray(files):
    config, state = files["src/config.rs"], files["src/state.rs"]
    changed = rewrite(config, [(n.start_byte, n.end_byte, "false") for n in defaults(config)])
    root = parse("src/state.rs", state)
    tests = one((n for n in walk(root) if n.type == "mod_item"
                 and spelling(n.child_by_field_name("name")) == "tests"), "test module")
    require(tests.prev_named_sibling is not None and
            spelling(tests.prev_named_sibling) == "#[cfg(test)]", "ungated tests")
    require("fn managed(" not in state and "fn lifecycle_is_opt_in(" not in state,
            "upstream test helper collision")
    anchor = function(tests, "running")
    edits = [(anchor.start_byte - anchor.start_point.column,)*2 + (HELPERS,)]
    for name in FIXTURES:
        fn = function(tests, name)
        calls = [n for n in walk(fn) if n.type == "call_expression"
                 and spelling(n) == "Settings::default()"]
        require(calls, "changed setup in " + name)
        node = calls[0]
        require(node.parent.type in ("arguments", "base_field_initializer"),
                "unsafe fixture edit in " + name)
        edits.append((node.start_byte, node.end_byte, "managed()"))
    return {"src/config.rs": changed, "src/state.rs": rewrite(state, edits)}


def token_function(root):
    # The callback may move or be renamed. Require one reader and a real
    # call from the HTTP response handler, not an occurrence in a comment.
    name, fn = one(((name, fn) for name, fn in functions(root)
                    if 'g_getenv("DSH_WEB_TOKEN")' in spelling(fn)), "session token reader")
    response = function(root, "on_resource_finished")
    one((n for n in walk(response) if n.type == "call_expression"
         and spelling(n.child_by_field_name("function")) == name), "401 callback")
    return fn


def activation(root):
    prefix = 'g_signal_connect(indicator, "activate", G_CALLBACK('
    signal = one((n for n in walk(root) if n.type == "expression_statement"
                  and spelling(n).startswith(prefix)), "indicator activation")
    name = spelling(signal).removeprefix(prefix).removesuffix("), NULL);")
    require(name.isidentifier(), "indirect indicator callback")
    handler = function(root, name)
    require("AppIndicator *" in spelling(handler) and "gpointer" in spelling(handler),
            "unexpected indicator callback signature")
    return signal


def dsh(files, guard=GUARD):
    src = files["dsh-gtk.c"]
    root = parse("dsh-gtk.c", src)
    token = token_function(root).child_by_field_name("body")
    main = function(root, "main")
    require(GUARD not in src and POSIX_GUARD not in src and "gtk_init_check(" not in src, "partial upstream GTK fix")
    edits = [(token.start_byte + 1, token.start_byte + 1,
              "\n    /* Never forward a local session token to a user-supplied server. */\n    "
              + guard)]
    handler = activation(root)
    connect = spelling(handler)
    def statement(scope, pattern):
        return one((n for n in walk(scope) if n.type == "expression_statement"
                    and spelling(n) == pattern), pattern)
    edits.append((handler.start_byte, handler.end_byte,
                  '/* Older Ayatana versions only expose a secondary activation target. */\n'
                  '    if (g_signal_lookup("activate", G_OBJECT_TYPE(indicator)) != 0)\n'
                  '        ' + connect + '\n    else\n'
                  '        app_indicator_set_secondary_activate_target(indicator, mi_show);'))
    init = statement(main, "gtk_init(&argc, &argv);")
    edits.append((init.start_byte, init.end_byte, "gboolean has_display = gtk_init_check(&argc, &argv);"))
    bus = statement(main, "bus = get_session_bus();")
    prev = bus.prev_named_sibling
    pos = prev.start_byte if prev.type == "comment" else bus.start_byte
    edits.append((pos, pos, 'if (!has_display) {\n'
                  '        g_printerr("dsh-gtk: cannot open display\\n");\n'
                  '        g_free(base_url);\n        return 1;\n    }\n\n    '))
    return {"dsh-gtk.c": rewrite(src, edits)}


def regenerate(pkg, old, applied, new):
    if pkg == TRAY:
        return tray(new)
    if pkg == DSH:
        return dsh(new)
    # For CC Switch and DevEco keep the reviewed payload. Re-anchor each
    # insertion independently inside its declaration, including moved ones.
    require(pkg in (CC, IDE), "unknown contract")
    return {p: port(p, old[p], applied[p], new[p]) for p in old}
