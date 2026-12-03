#!/usr/bin/env python3
"""Replace Orbiter's .NET Framework InterfaceBuilder when it cannot run under Wine."""

import pathlib
import re
import sys


def parse_method(line):
    declaration = line.replace("gc_interface", "", 1).split(";", 1)[0].strip()
    # Match InterfaceBuilder's whitespace normalization before splitting the
    # return type and function name.
    declaration = re.sub(r"\s+([(),])", r"\1", declaration)
    declaration = re.sub(r"\s+([*&])", r"\1 ", declaration)
    declaration = re.sub(r"\s+", " ", declaration)
    open_paren = declaration.index("(")
    signature = declaration[:open_paren]
    name_match = re.search(r"([A-Za-z_]\w*)$", signature)
    if name_match is None:
        raise ValueError(f"cannot parse interface method: {line}")
    name = name_match.group(1)
    ret = signature[: name_match.start()].rstrip()
    params = declaration[open_paren:]
    parameter_list = params[1:-1]
    clean_parameters = []
    for parameter in parameter_list.split(","):
        clean_parameters.append(parameter.split("=", 1)[0].rstrip())
    params = "(" + ", ".join(clean_parameters) + ")"
    return ret, name, params


def methods_from_header(lines):
    in_interface = False
    parsing = False
    depth = 0
    methods = []
    for line in lines:
        if "INTERFACE_BUILDER" in line:
            in_interface = True
        if in_interface:
            depth += line.count("{") - line.count("}")
            if depth > 0:
                parsing = True
        if parsing and depth == 0:
            parsing = False
            in_interface = False
        if parsing and "gc_interface" in line:
            ret, name, params = parse_method(line)
            # Keep the source parameter list for function pointer declarations;
            # remove defaults from the forwarded wrapper arguments.
            args = []
            for param in params[1:-1].split(","):
                param = param.split("=", 1)[0].strip()
                if param:
                    args.append(re.findall(r"[A-Za-z_]\w*", param)[-1])
            methods.append((line[: len(line) - len(line.lstrip())], ret, name, params, args))
    return methods


def main():
    if len(sys.argv) != 4:
        raise SystemExit("usage: generate-d3d9-interface.py gcCore.h gcCoreAPI.h gcCore.cpp")
    header_path, api_path, cpp_path = map(pathlib.Path, sys.argv[1:])
    header_lines = header_path.read_text(encoding="utf-8-sig").splitlines()
    cpp_lines = cpp_path.read_text(encoding="utf-8-sig").splitlines()
    methods = methods_from_header(header_lines)

    output = [
        "",
        "// WARNING ===============================================================================",
        "// This is computer generated file. Do not modify. Make modifications to gcCore.h instead.",
        "// WARNING ===============================================================================",
        "",
    ]
    in_interface = False
    parsing = False
    depth = 0
    for line in header_lines:
        if "INTERFACE_BUILDER" in line:
            in_interface = True
        if "#define" in line and "fnc_typedefs" in line:
            output.extend(f"\t{ret} (__cdecl * p{name}){params};" for _, ret, name, params, _ in methods)
            continue
        if "#define" in line and "fnc_binder" in line:
            output.extend(f'\t\tpBindCoreMethod((void**)&p{name}, "{name}");' for _, _, name, _, _ in methods)
            continue
        if in_interface:
            depth += line.count("{") - line.count("}")
            if depth > 0:
                parsing = True
        if parsing and depth == 0:
            parsing = False
            in_interface = False
        if parsing and "gc_interface" in line:
            declaration = line.replace("gc_interface ", "", 1).replace(";", "")
            output.append(declaration)
            for whitespace, _, name, _, args in methods:
                if re.search(rf"\b{re.escape(name)}\s*\(", declaration):
                    output.extend((whitespace + "{", whitespace + "\treturn p" + name + "(" + ", ".join(args) + ");", whitespace + "}"))
                    break
        else:
            output.append(line)
    api_path.write_text("\n".join(output) + "\n", encoding="utf-8")

    # Orbiter ships gcCore.cpp with the generated binder table. Check that the
    # pinned table agrees with the interface parsed above before using it.
    bound_methods = re.findall(
        r'\*ppFnc = &gcCore2::([A-Za-z_]\w*)', "\n".join(cpp_lines)
    )
    expected_methods = [name for _, _, name, _, _ in methods]
    if bound_methods != expected_methods:
        raise SystemExit("gcCore.cpp binder table does not match gcCore.h")


if __name__ == "__main__":
    main()
