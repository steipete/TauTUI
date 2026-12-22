"""Exercise the sample executables with disposable input and output files."""

import fcntl
import os
from pathlib import Path
import pty
import select
import struct
import subprocess
import sys
import termios
import time
import tempfile


products = Path(sys.argv[1]).resolve()
version = Path(".release-version").read_text().strip()


def run(*args, expected=0, data=b""):
    result = subprocess.run(
        [products / args[0], *args[1:]], input=data, capture_output=True, cwd=directory,
        env={"HOME": directory, "PATH": os.defpath, "TERM": "xterm-256color"}, timeout=10,
    )
    assert result.returncode == expected, (args, result.returncode)
    if expected:
        assert result.stderr and not result.stdout, args
    else:
        assert not result.stderr, args
    return result.stdout


def keyboard_interrupt(name):
    master, slave = pty.openpty()
    process = None
    try:
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 35, 80, 0, 0))
        initial = termios.tcgetattr(slave)
        process = subprocess.Popen(
            [products / name], stdin=slave, stdout=slave, stderr=slave, cwd=directory,
            env={"HOME": directory, "PATH": os.defpath, "TERM": "xterm-256color"},
            start_new_session=True,
        )
        output = bytearray()

        def wait_for(marker):
            deadline = time.monotonic() + 15
            while marker not in output:
                remaining = deadline - time.monotonic()
                if remaining <= 0 or not select.select([master], [], [], remaining)[0]:
                    raise AssertionError((name, "missing terminal sequence", marker))
                output.extend(os.read(master, 4096))

        wait_for(b"\x1b[?2026l")
        assert not termios.tcgetattr(slave)[3] & termios.ICANON
        # Keep both descriptors open so EOF cannot substitute for keyboard input.
        os.write(master, b"\x03")
        wait_for(b"\x1b[?2004l")
        # macOS waits for pending terminal output to drain while restoring termios.
        deadline = time.monotonic() + 10
        while process.poll() is None and time.monotonic() < deadline:
            if select.select([master], [], [], 0.05)[0]:
                output.extend(os.read(master, 4096))
        assert process.poll() == 0, (name, "did not exit on Ctrl+C")
        assert b"\x1b[?25h" in output and termios.tcgetattr(slave) == initial
    finally:
        if process is not None and process.poll() is None:
            process.kill()
            process.wait()
        os.close(master)
        os.close(slave)


with tempfile.TemporaryDirectory() as directory:
    folder = Path(directory)
    sample = folder / "example.json"
    body = Path("Examples/TTYSampler/sample.json").read_bytes()
    sample.write_bytes(body)
    whitespace = folder / "  "
    whitespace.write_bytes(body)
    output = folder / "snapshot"
    output.write_bytes(b"original")
    sampler = "TTYSampler"

    run(sampler, expected=1)
    for name in [sampler, "ChatDemo", "KeyTester"]:
        for flag in ["--help", "-h"]:
            help_text = run(name, flag)
            assert b"Usage:" in help_text and b"\x1b" not in help_text
        assert run(name, "--version").decode().strip() == f"{name} {version}"
        if name != sampler:
            run(name, "--unknown", expected=1)
            null_input = subprocess.run(
                [products / name], stdin=subprocess.DEVNULL, timeout=10, capture_output=True, cwd=directory,
                env={"HOME": directory, "PATH": os.defpath},
            )
            assert null_input.returncode == 0 and not null_input.stdout and not null_input.stderr
            for payload in [b"", body, b"\x1b[200~" + b"x" * 4100 + b"\x1b[201~"]:
                redirected_path = folder / "stdin.txt"
                redirected_path.write_bytes(payload)
                with redirected_path.open("rb") as redirected:
                    file_input = subprocess.run(
                        [products / name], stdin=redirected, timeout=10, capture_output=True, cwd=directory,
                        env={"HOME": directory, "PATH": os.defpath},
                    )
                    assert file_input.returncode == 0 and redirected.tell() == len(payload)
                    assert b"\x1b[?2004l" in file_input.stdout and b"\x1b[?25h" in file_input.stdout
            keyboard_interrupt(name)
            for payload in [b"", b"ordinary input", b"test\x03"]:
                stream = run(name, data=payload)
                assert b"\x1b[?2004l" in stream and b"\x1b[?25h" in stream

    for option in ["--script", "--scenario", "--output"]:
        for tail in [[], [""], ["  "], ["--other"]]:
            for write in [True, False]:
                args = [] if option == "--script" else [sample.name]
                if write and option != "--output":
                    args += ["--output", output.name]
                run(sampler, *args, option, *tail, expected=1)
    for args in [[""], ["  "], ["--typo"], ["bad.json"], ["extra", sample.name],
                 [sample.name, "--scenario", "unknown"], [sample.name, "--script", sample.name],
                 [sample.name, "--output", sample.name], [sample.name, "--output", "missing/out"]]:
        run(sampler, *args, expected=1)
    for alias in [folder / "symlink", folder / "hardlink"]:
        if alias.name == "symlink":
            alias.symlink_to(sample)
        else:
            os.link(sample, alias)
        run(sampler, sample.name, "--output", alias.name, expected=1)
    run(sampler, sample.name, "--output", output.name, "--help")
    assert output.read_bytes() == b"original"
    assert whitespace.read_bytes() == body and sample.read_bytes() == body
    for payload in [b"{", b'{"events":[{"type":"sleep","ms":9223372036854775807}]}']:
        (folder / "bad.json").write_bytes(payload)
        run(sampler, "bad.json", "--output", output.name, expected=1)
        assert output.read_bytes() == b"original"
    (folder / "before.json").write_text('{"events":[{"type":"key","data":"a"}]}')
    (folder / "ctrl.json").write_text(
        '{"events":[{"type":"key","data":"a"},{"type":"key","data":"c","modifiers":["ctrl"]},'
        '{"type":"paste","data":"after-interrupt"}]}'
    )
    before = run(sampler, "before.json")
    assert before and run(sampler, "ctrl.json") == before
    assert run(sampler, sample.name) == run(sampler, "--script", sample.name, "--scenario", "editor")
    for scenario, fixture in [("editor", "sample"), ("select", "select"),
                              ("markdown", "markdown"), ("markdownTable", "markdown-table")]:
        script = Path(f"Examples/TTYSampler/{fixture}.json").resolve()
        stdout = run(sampler, script, "--scenario", scenario)
        assert not run(sampler, "--script", script, "--scenario", scenario, "--output", output)
        assert stdout == output.read_bytes() + b"\n"
        if scenario != "editor":
            assert output.read_bytes() == Path(f"Tests/Fixtures/TTY/{fixture}.snapshot").read_bytes()
print("CLI help, terminal cleanup, argument rejection and replay snapshots passed")
