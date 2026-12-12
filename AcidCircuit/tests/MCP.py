"""Drive the standalone app's MCP server through its real stdin and stdout."""

import json
import select
import subprocess
import sys
import wave
from contextlib import contextmanager
from pathlib import Path
from tempfile import TemporaryDirectory

VERSION = "2026-07-28"
PREFIX = "io.modelcontextprotocol/"
META = {PREFIX + "protocolVersion": VERSION, PREFIX + "clientCapabilities": {}}


@contextmanager
def server(app, directory):
    """Check that a response arrives before the next request or EOF."""
    command = [app, "--mcp", directory]
    with subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          encoding="utf-8") as process:
        sequence = 0

        def exchange(line):
            print(line, file=process.stdin, flush=True)
            assert select.select([process.stdout], [], [], 15)[0], "MCP timeout"
            return json.loads(process.stdout.readline())

        def request(method, *, error=None, **params):
            nonlocal sequence
            sequence += 1
            params.setdefault("_meta", META)
            message = {"jsonrpc": "2.0", "method": method, "params": params, "id": sequence}
            reply = exchange(json.dumps(message))
            assert reply["jsonrpc"] == "2.0" and reply["id"] == sequence, reply
            if error is not None:
                assert reply["error"]["code"] == error, reply
                return reply["error"]
            assert "result" in reply, reply
            assert reply["result"]["resultType"] == "complete"
            assert PREFIX + "serverInfo" in reply["result"]["_meta"]
            if method in ("server/discover", "tools/list"):
                assert reply["result"]["ttlMs"] == 0
                assert reply["result"]["cacheScope"] == "public"
            return reply["result"]

        def tool(tool_name, *, fails=False, **arguments):
            result = request("tools/call", name=tool_name, arguments=arguments)
            text = result["content"][0]["text"]
            assert result["isError"] is fails and text, result
            if not fails:
                assert json.loads(text) == result["structuredContent"]
                return result["structuredContent"]

        assert exchange("{")["error"]["code"] == -32700
        assert exchange("x" * (1024 * 1024 + 1))["error"]["code"] == -32700
        init = exchange('{"jsonrpc":"2.0","method":"initialize","id":0}')
        assert init["error"]["code"] == -32601 and VERSION in init["error"]["message"]
        request("tools/list", _meta={}, error=-32602)
        unsupported = {**META, PREFIX + "protocolVersion": "2025-11-25"}
        error = request("server/discover", _meta=unsupported, error=-32022)
        assert error["data"]["supported"] == [VERSION]
        discovery = request("server/discover")
        assert discovery["supportedVersions"] == [VERSION] and "tools" in discovery["capabilities"]
        assert "compose_project" in discovery["instructions"]
        notification = {"jsonrpc": "2.0", "method": "notifications/cancelled",
                        "params": {"requestId": sequence}}
        print(json.dumps(notification), file=process.stdin)
        request("ping")
        request("tools/call", name="unknown", error=-32602)
        request("tools/call", name="list_music", arguments=[], error=-32602)
        schemas = {t["name"]: t["inputSchema"] for t in request("tools/list")["tools"]}
        assert {"list_music", "compose_project", "inspect_project", "export_wav"} <= schemas.keys()
        edit = schemas["compose_project"]["properties"]["edit"]["properties"]
        bass = edit["patterns"]["items"]["properties"]["bass"]
        assert bass["minItems"] == bass["maxItems"] == 16
        yield tool
        process.stdin.close()
        assert process.wait(timeout=5) == 0 and not process.stdout.read()


def check_music(app, directory):
    """Save, restart, vary and render a song without an audio device or GUI."""
    sample = directory / "tick.wav"
    with wave.open(str(sample), "wb") as clip:
        clip.setparams((1, 2, 48000, 0, "NONE", "not compressed"))
        clip.writeframes(b"\x00\x40" * 256)
    project = directory / "beat.acidcircuit"
    pattern = {
        "bank": "A", "bass": [33, 36, 0, 45] * 4, "accents": "x..." * 4,
        "slides": "x..." * 4, "hits": {"kick": "X..." * 4, "sample": "..x." * 4},
    }
    variation = {"bank": "H", "copy_from": "A", "hits": {"clap": "....X..." * 2}}
    arrangement = [{"bank": bank, "bars": 1} for bank in ("A", "H")]
    edit = {
        "bpm": 120, "mode": "loop", "selected": "H", "controls": {"cutoff": 0.25},
        "mutes": {"snare": True}, "levels": {"kick": 70},
        "patterns": [pattern, variation], "arrangement": arrangement,
    }
    with server(app, directory) as tool:
        result = tool("compose_project", name=project.name, edit=edit, sample=sample.name)
        assert result["project"] == project.name and Path(result["path"]) == project
        original = project.read_bytes()
        tool("compose_project", name=project.name, edit={"bpm": 130}, fails=True)
        tool("compose_project", name="../escape.acidcircuit", edit=edit, fails=True)
        assert not (directory.parent / "escape.acidcircuit").exists()
        tool("compose_project", name="空.acidcircuit", edit={"reset": True})
        tool("export_wav", project="空.acidcircuit", name="empty.wav", fails=True)
        assert not (directory / "empty.wav").exists()
        (directory / "link.wav").symlink_to(sample)
        tool("compose_project", name="bad.acidcircuit", sample="link.wav", edit=edit, fails=True)
        outside = directory.parent / project.name
        outside.write_bytes(original)
        link = directory / "link.acidcircuit"
        link.symlink_to(outside)
        tool("inspect_project", project=link.name, fails=True)
        for invalid in [
            {}, {"bpm": 191}, {"controls": {"cutoff": True}}, {"unknown": 123},
            {"selected": "I"}, {"mutes": {"bass": 1}}, {"levels": {"kick": -1}},
            {"arrangement": [{"bank": "A", "bars": 17}]},
            {"patterns": [{"bank": "C", "copy_from": "A", "clear": True}]},
            {"patterns": [pattern, pattern]}, {"patterns": [{"bank": "A", "bass": [23] * 16}]},
            {"patterns": [{"bank": "A", "hits": {"kick": "x" * 15}}]},
        ]:
            tool("compose_project", source=project.name, name="bad.acidcircuit", edit=invalid, fails=True)
            assert not (directory / "bad.acidcircuit").exists()

    sample.rename(directory / "moved.wav")
    with server(app, directory) as tool:
        listing = tool("list_music")
        assert Path(listing["directory"]) == directory and project.name in listing["files"]
        assert "空.acidcircuit" in listing["files"] and link.name not in listing["files"]
        state = tool("inspect_project", project=project.name)
        assert state["sample"] == sample.name and state["bpm"] == 120
        assert state["mode"] == "loop" and state["selected"] == "H"
        assert state["bars"] == 2 and state["arrangement"] == arrangement
        assert state["patterns"][0] == pattern and state["patterns"][1]["hits"] == {}
        assert state["patterns"][7]["hits"] == {**pattern["hits"], **variation["hits"]}
        assert state["mutes"]["snare"] and state["levels"]["kick"] == 70
        assert state["controls"]["cutoff"] == 0.25
        copy = "mix.acidcircuit"
        tool("compose_project", source=project.name, name=copy, edit={"controls": {"cutoff": 0.75}})
        updated = tool("inspect_project", project=copy)
        assert updated["controls"]["cutoff"] == 0.75 and updated["patterns"] == state["patterns"]
        assert project.read_bytes() == original
        output = directory / "mix.wav"
        result = tool("export_wav", project=copy, name=output.name)
        assert Path(result["path"]) == output
        tool("export_wav", project=project.name, name=output.name, fails=True)
        with wave.open(str(output), "rb") as audio:
            # Two bars at 120 BPM followed by the three-second effects tail.
            assert audio.getparams()[:4] == (2, 3, 48000, 7 * 48000)
            pcm = audio.readframes(48000)
            assert any(8 < byte < 248 for byte in pcm[2::6]), "Only silence or dither"


if __name__ == "__main__":
    with TemporaryDirectory(dir=sys.argv[2]) as folder:
        workspace = Path(folder) / "MCP Music"
        workspace.mkdir()
        check_music(sys.argv[1], workspace)
