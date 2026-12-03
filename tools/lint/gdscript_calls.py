"""Check a top-level GDScript function for direct calls to named operations."""
import argparse
import re
from pathlib import Path

NON_CODE = re.compile(r'"""[\s\S]*?"""|\x27\x27\x27[\s\S]*?\x27\x27\x27|"(?:\\.|[^"\\])*"|\x27(?:\\.|[^\x27\\])*\x27|#[^\n]*')


def code_only(source):
    return NON_CODE.sub(lambda match: re.sub(r'[^\n]', ' ', match.group()), source)


def function_body(code, name):
    match = re.search(r'^(?:static[ \t]+)?func[ \t]+' + re.escape(name)
                      + r'[ \t]*\(.*?(?=^[A-Za-z_@]|\Z)', code, re.M | re.S)
    return match.group() if match else ''


def call_names(code):
    return set(re.findall(r'\b(\w+)\s*\(', code))


def forbidden_calls(source, function, names):
    body = function_body(code_only(source), function)
    if not body:
        return [f'{function}: guarded function missing']
    calls = call_names(body.split('(', 1)[1])
    return [f'{function}: calls {name}()' for name in sorted(calls.intersection(names))]


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('script', type=Path)
    parser.add_argument('function')
    parser.add_argument('forbidden', nargs='+', metavar='CALL')
    args = parser.parse_args()
    errors = forbidden_calls(args.script.read_text(encoding='utf-8'), args.function, args.forbidden)
    for error in errors:
        print(f'{args.script}: {error}')
    raise SystemExit(bool(errors))
