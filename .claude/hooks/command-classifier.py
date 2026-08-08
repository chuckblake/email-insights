#!/usr/bin/env python3
"""Classify shell commands for Claude Bash safety hooks.

Reads a command from stdin and emits:
  <rspec_real> <push_real> <push_main> <push_delete> <push_ref>

The classifier intentionally ignores trigger words inside heredoc bodies,
quoted strings, and comments so guard-bash.sh only blocks real commands.
"""

import re
import shlex
import sys


def strip_heredoc_bodies(command: str) -> str:
    lines = command.split("\n")
    output = []
    index = 0
    heredoc = re.compile(r"<<-?\s*[\x27\"]?([A-Za-z_][A-Za-z0-9_]*)[\x27\"]?")

    while index < len(lines):
        output.append(lines[index])
        match = heredoc.search(lines[index])
        if match:
            tag = match.group(1)
            index += 1
            while index < len(lines) and lines[index].strip() != tag:
                index += 1
        index += 1

    return "\n".join(output)


def shell_tokens(command: str) -> list[str]:
    stripped = strip_heredoc_bodies(command)
    try:
        return shlex.split(stripped, comments=True, posix=True)
    except ValueError:
        return stripped.split()


def classify(tokens: list[str]) -> tuple[bool, bool, bool, bool, str]:
    operators = {"&&", "||", ";", "|", "&", "|&", "(", ")", "{", "}"}
    env_assignment = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*=")

    rspec_real = False
    push_real = False
    push_main = False
    push_delete = False
    push_ref = ""
    command_start = True
    index = 0

    while index < len(tokens):
        token = tokens[index]
        if token in operators:
            command_start = True
            index += 1
            continue

        if command_start:
            if token == "rspec" or (
                token == "bundle"
                and index + 2 < len(tokens)
                and tokens[index + 1] == "exec"
                and tokens[index + 2] == "rspec"
            ):
                rspec_real = True

            if token == "git" and index + 1 < len(tokens) and tokens[index + 1] == "push":
                push_real = True
                arg_index = index + 2
                args = []
                while arg_index < len(tokens) and tokens[arg_index] not in operators and tokens[arg_index] != "git":
                    args.append(tokens[arg_index])
                    arg_index += 1

                push_delete = push_delete or "--delete" in args or "-d" in args
                push_main = push_main or "main" in args
                refs = [arg for arg in args if not arg.startswith("-")]
                if not push_ref:
                    push_ref = refs[1] if len(refs) >= 2 else (refs[0] if refs else "")

        command_start = bool(env_assignment.match(token))
        index += 1

    return rspec_real, push_real, push_main, push_delete, push_ref


def yes_no(value: bool) -> str:
    return "yes" if value else "no"


def main() -> None:
    rspec_real, push_real, push_main, push_delete, push_ref = classify(shell_tokens(sys.stdin.read()))
    print(
        yes_no(rspec_real),
        yes_no(push_real),
        yes_no(push_main),
        yes_no(push_delete),
        push_ref,
    )


if __name__ == "__main__":
    main()
