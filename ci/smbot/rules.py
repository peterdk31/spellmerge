"""Hard rules check (docs/PLAN.md, "Filter 1: hard rules").

Checks what a PR changes against the security and copyright rules. Hard rules
are kept to security and copyright; everything else is guidance for the review.
The one addition is typed GDScript: a warning for outside contributors (Claude
fixes it after merging) and an error for the bot's own PRs.

Every finding names the rule, the file, the line and the fix, so a person or an
agent can act on it directly.

Usage:
  python3 -m smbot.rules --base origin/main               committed changes
  python3 -m smbot.rules --base origin/main --worktree    also uncommitted files
  python3 -m smbot.rules --repo pr --policy trusted --base SHA \\
      --author LOGIN --format github                       in CI

--policy is the checkout that CODEOWNERS and ci/config.json are read from. In CI
it is the base branch, never the PR, so a PR can't loosen the rules it is
checked against.
"""

from __future__ import annotations

import argparse
import fnmatch
import json
import os
import re
import subprocess
import sys
from dataclasses import asdict, dataclass
from pathlib import Path, PurePosixPath

from . import config as config_mod

# --- Policy -------------------------------------------------------------------

# Paths only Claude's own PRs may change (docs/PLAN.md, "Path tiers"), plus the
# Godot project files, which can register autoload scripts and export settings.
BOT_PATHS = (
    "docs/DESIGN.md",  # the bot keeps the vision in line with the owner's direction (develop.md, "Paths")
    "CONTRIBUTING.md",
    "tools/",  # the check scripts contributors run; CI runs main's rules, never these
    ".github/ISSUE_TEMPLATE/",  # the issue forms; their labels are limited (check_issue_form)
    "docs/ROADMAP.md",
    "docs/NEXT.md",
    "docs/BACKLOG.md",
    "docs/DECISIONS.md",
    "docs/LOG.md",
    "docs/milestones/",
    "docs/STYLE.md",
    "docs/STORY.md",
    "docs/cla-signatures.json",
    "AGENTS.md",
    "CLAUDE.md",
    "llms.txt",
    "core/",
    "bench/",  # the benchmark and the bots (bench/README.md): they ship in every build and drive the game
    "native/",  # the native module's C++ (native/README.md): Claude's and the owner's only
    "net/",  # the netcode (net/README.md): the one folder that may hold networking classes
    "server/",  # the room server (server/signal/README.md): Claude's and the owner's only; its deploy is the owner's
    "project.godot",
    "export_presets.cfg",
    "tests/build.json",  # the build settings and exported-build tests (smbot.config)
)

# File types outside contributors may add: images, .ogg, Godot text files,
# GDScript and JSON, plus REUSE .license sidecars and empty-folder markers.
CONTRIBUTOR_TYPES = frozenset(
    {".png", ".svg", ".ogg", ".gd", ".tscn", ".tres", ".import", ".uid", ".gdshader", ".gdshaderinc", ".json", ".license"}
)
CONTRIBUTOR_NAMES = frozenset({".gitkeep"})
# The bot also maintains docs and the Godot project files, and tools/ scripts.
BOT_TYPES = CONTRIBUTOR_TYPES | {".md", ".txt", ".cfg", ".godot", ".html", ".css"}
BOT_NAMES = CONTRIBUTOR_NAMES | {".gitignore", ".gitattributes", ".gdignore"}
BOT_TOOL_TYPES = frozenset({".sh", ".py"})
# The native module (native/README.md): C++ sources and its SCons build, in native/ only. Its built
# libraries are committed (the owner's decision of 2026-11-29): only in native/bin/, only by Claude's
# and the owner's PRs (native/ is a BOT_PATH), each its platform's real library (NATIVE_LIB_MAGIC) of
# at most NATIVE_LIB_LIMIT, with the .gdextension that names them and the stamp of the sources they
# were built from (NATIVE_STAMP, written by ci/build/native.sh). No other binary is ever allowed.
NATIVE_DIR = "native/"
BOT_NATIVE_TYPES = frozenset({".cpp", ".h"})
BOT_NATIVE_NAMES = frozenset({"SConstruct"})
NATIVE_BIN_DIR = "native/bin/"
NATIVE_LIB_MAGIC = {".so": b"\x7fELF", ".dll": b"MZ", ".wasm": b"\0asm\1\0\0\0"}
# The module's libraries by name, one a platform, as ci/build/native.sh builds them.
NATIVE_LIBS = frozenset({"libspellmerge.linux.template_release.x86_64.so",
                         "libspellmerge.web.template_release.wasm32.wasm",
                         "libspellmerge.windows.template_release.x86_64.dll"})
NATIVE_GDEXTENSION = "native/spellmerge.gdextension"
NATIVE_STAMP = "native/bin/sources.sha256"
# What the module's C++ may do (check_native_source). The owner's decision of 2026-12-02: no limit
# on what it does with the engine and the language, where that serves performance or a better
# design: any engine class, calls of engine and script methods, nodes, signals, threads in any file,
# any standard header, SIMD and assembly. What stays is what GDScript is banned from too (AGENTS.md
# hard rule 4): starting programs, the network, files, and loading other code at runtime. (Files: a
# path cannot be checked in C++ as a literal `user://` path is in GDScript, so the module reads and
# writes none; what it needs of a file it is handed by GDScript.) Who writes it is unchanged:
# native/ is a BOT_PATH, so Claude's and the owner's PRs only.
# A scan of source text is best effort, never a sandbox: C++ reaches anything through a pointer, and
# a call by name through a string built at runtime. It catches the plain ways; the guard is who may
# write native/ and the review of every PR.
# Headers that reach those: sockets, files and loading code, the system's and the engine's.
_NATIVE_BANNED_HEADER = re.compile(
    # the system's: sockets, programs, files, loading code; the browser's fetch, sockets and JavaScript
    r"sys/socket\.h|sys/un\.h|netinet/.+|arpa/.+|netdb\.h|winsock2?\.h|ws2tcpip\.h|ws2def\.h|wininet\.h|winhttp\.h|curl/.+|"
    r"dlfcn\.h|spawn\.h|process\.h|wordexp\.h|"
    r"fstream|filesystem|experimental/filesystem|fcntl\.h|sys/stat\.h|sys/mman\.h|dirent\.h|ftw\.h|glob\.h|io\.h|direct\.h|"
    r"emscripten/(fetch|websocket|val|bind|em_js|em_asm)\.h|"
    # the engine's
    r"godot_cpp/classes/(http_\w+|ip|stream_peer_(tcp|tls)|tcp_server|udp_server|packet_peer\w*|web_socket_\w+|"
    r"web_rtc_\w+|e_net_\w+|multiplayer_\w+|scene_multiplayer|upnp\w*|dtls_server|"
    r"file_access\w*|dir_access\w*|resource_loader|resource_saver|resource_format_\w+|resource_preloader|"
    r"config_file|zip_\w+|pck_packer|xml_parser|image_loader|image_format_loader\w*|gltf_\w+|"
    r"gd_script\w*|expression|gd_extension\w*|class_db_singleton|java_script_\w+|java_class\w*|jni_singleton)\.hpp",
    re.IGNORECASE)
_NATIVE_INCLUDE = re.compile(r"^\s*#\s*include\s*([<\"])([^>\"]+)[>\"]", re.MULTILINE)
# Calls that reach them. The system's are free functions: a member of the same name is not one
# (`bus->connect("hit", callable)` is a signal's). An engine method that reaches them is banned as a
# member call and as its name in a string (a call by name reaches any method), so those names are
# reserved: the module's own classes and signals do not use them.
_NATIVE_ENGINE_REACH = (
    r"execute|execute_with_pipe|create_process|create_instance|shell_open|shell_show_in_file_manager|open_with_program|"
    r"kill|set_restart_on_exit|read_string_from_stdin|read_buffer_from_stdin|"
    r"set_environment|get_environment|unset_environment|has_environment|"
    r"resolve_hostname\w*|load_resource_pack|change_scene_to_file|append_from_file|set_script|load_extension")
_NATIVE_BANNED = re.compile(
    # programs and the environment
    r"\b(system|popen|fork|vfork|posix_spawnp?|fexecve|execveat|execl|execlp|execle|execv|execvp|execve|execvpe|"
    r"wordexp|WinExec|CreateProcess\w*|ShellExecute\w*|"
    r"getenv|secure_getenv|getenv_s|setenv|putenv|GetEnvironmentVariable\w*|GetCommandLine\w*)\s*\(|"
    r"\b_w?(system|popen|spawn\w*|exec\w*|putenv|getenv\w*|dupenv_s)\s*\(|"
    # the network
    r"(?<![\w.>])(?<!\w::)(socket|socketpair|getaddrinfo|gethostbyname|WSAStartup|WSASocket\w*|WSAConnect)\s*\(|"
    r"(?<![\w.>])(?<!\w::)connect\s*\((?!\s*(\"|&|StringName|SNAME|sname))|"
    # loading other code, making or swapping code at runtime (JavaScript on the web is other code)
    r"\b(dlopen|dlsym|LoadLibrary\w*|GetProcAddress)\s*\(|\bClassDBSingleton\b|\bClassDB::instantiate\b|"
    r"\b(EM_ASM\w*|EM_JS|MAIN_THREAD_EM_ASM\w*|emscripten_(run_script\w*|fetch\w*|websocket_\w+|async_wget\w*|wget\w*))\b|"
    r"\bgdextension_interface::(classdb_construct_object\w*|object_set_script\w*|file_access_\w+|get_library_path)\b|"
    # files: the system's, and an Image's (a kernel fills an Image's bytes, never reads or writes a file with it)
    r"\b(fopen\w*|freopen\w*|_wfopen\w*|_fsopen|fdopen|tmpfile|tmpnam|mkstemp|opendir|shm_open|mmap|unlink|rmdir|"
    r"_wopen|_sopen\w*|CreateFile\w*|OpenFile|MapViewOfFile\w*)\s*\(|"
    r"\bstd::(i|o|)fstream\b|\bstd::filesystem\b|\bstd::rename\b|(?<!\w)::remove\s*\(|"
    r"\b(save_(png|jpg|webp|exr|dds)\w*|load_from_file|load_\w+_from_buffer)\s*\(|"
    r"\bImage::load\b|->\s*load\s*\((?!\s*(\)|std::memory_order|memory_order))|"
    # the engine's methods that reach them, as a member call and by name
    r"(->|\.)\s*(" + _NATIVE_ENGINE_REACH + r")\s*\(|\"(" + _NATIVE_ENGINE_REACH + r")\"")
# The room server (server/signal/README.md; the owner's decision 9 of 2026-11-10,
# docs/milestones/online-lobby.md): a few hundred lines of JavaScript that run on Cloudflare, never
# in the game, in server/signal/ only. Its JavaScript and its deploy settings are Claude's and the
# owner's (BOT_PATHS); it imports nothing but its own files, Cloudflare's Workers module and the
# parts of Node its local server and tests use, never makes code from text, and calls no other
# server (check_signal_source). No dependency is ever committed (node_modules stays out).
SIGNAL_DIR = "server/signal/"
BOT_SIGNAL_TYPES = frozenset({".js", ".toml"})
# Compute shaders for the desktop builds' RenderingDevice (the owner, 2026-11-22): Claude's only,
# for drawing only, in these folders (AGENTS.md hard rule 2).
BOT_COMPUTE_TYPES = frozenset({".glsl"})
BOT_COMPUTE_DIRS = ("core/", "gameplay/feel/")
SIGNAL_TESTS = SIGNAL_DIR + "test/"
SIGNAL_IMPORTS = frozenset({"cloudflare:workers", "node:crypto", "node:http"})
SIGNAL_TEST_IMPORTS = frozenset({"node:assert/strict", "node:test"})
_SIGNAL_IMPORT = re.compile(r"""\bfrom\s*["']([^"']+)["']|\bimport\s*["']([^"']+)["']""")
_SIGNAL_BANNED = re.compile(
    r"\beval\s*\(|\bnew\s+Function\b|\bimport\s*\(|\brequire\s*\(|\bprocess\.env\b|\bchild_process\b|"
    r"\bimportScripts\b|\bWebAssembly\b|\bconnect\s*\(|\bglobalThis\b|\bself\s*[.\[]")
# Other ways out of the server than fetch (its tests open sockets to the local server).
_SIGNAL_CALLS_OUT = re.compile(r"\bnew\s+WebSocket\b|\bWebSocket\s*\(|\bRequest\s*\(|\bEventSource\b|\bsendBeacon\b|\bXMLHttpRequest\b")
# The word fetch anywhere (comments too: they have other words), but a method of that name
# defined (`async fetch(`, a Worker's own) or called on an object (`.fetch(`). So the global
# fetch cannot be called, named, kept in a variable or handed on.
_SIGNAL_FETCH = re.compile(r"\bfetch\b")
_SIGNAL_FETCH_METHOD = re.compile(r"(?:\basync |\.)fetch\($")
# The one other server the room server calls (the owner's exception of 2026-11-11,
# server/signal/README.md, "The relay"): Cloudflare's TURN service, to draw a relay credential
# for a join. Exactly this call, once, in worker.js; its key id is a Worker secret, so only that
# part of the address is not written here.
SIGNAL_RELAY_FILE = SIGNAL_DIR + "worker.js"
SIGNAL_RELAY_FETCH = ("fetch(`https://rtc.live.cloudflare.com/v1/turn/keys/${encodeURIComponent(env.TURN_KEY_ID)}"
                      "/credentials/generate-ice-servers`, {")
ISSUE_FORMS = ".github/ISSUE_TEMPLATE/"
# The labels an issue form may put on a new issue. The intake gives the others (scheduled, the
# priorities, backlog), and the work queue trusts them, so a form must never set them.
ISSUE_FORM_LABELS = frozenset({"bug", "idea", "copyright"})

# Editor scripts (the owner's decision of 2026-11-11: "@tool (editor scripts) are hereby UNBANNED",
# kept to the folders contributors cannot change, since an editor script runs in the editor of
# whoever opens the project): `@tool` is allowed in these folders, which Claude and the owner
# maintain (BOT_PATHS); editor plugins and the editor's classes stay banned everywhere.
TOOL_DIRS = ("tools/", "core/")
_TOOL_ANNOTATION = re.compile(r"^\s*@tool\b")

# The netcode (net/README.md; the owner's exception of 2026-11-10 to the networking ban): the one
# folder whose scripts may name networking classes, and only the ones the netcode uses (a WebRTC
# peer and its data channel, and since the online lobby the WebSocket to the room server;
# HTTP, raw sockets and the rest stay banned there too). It is one of
# BOT_PATHS, so only Claude's and the owner's PRs change it; every other ban holds there as
# everywhere.
NET_DIR = "net/"
NET_CLASSES = frozenset({"WebRTCPeerConnection", "WebRTCDataChannel", "WebSocketPeer"})

# Dependabot only updates GitHub Actions; those files still need owner review.
DEPENDENCY_BOT_PATHS = (".github/workflows/*.yml", ".github/workflows/*.yaml", ".github/dependabot.yml")

MB = 1_000_000
SIZE_LIMITS = {".png": 1 * MB, ".svg": 1 * MB, ".ogg": 5 * MB}
DEFAULT_SIZE_LIMIT = 1 * MB
NATIVE_LIB_LIMIT = 8 * MB

# The only binary formats allowed, checked by their magic bytes.
BINARY_MAGIC = {".png": b"\x89PNG\r\n\x1a\n", ".ogg": b"OggS"}

SCRIPT_TYPES = frozenset({".gd", ".tscn", ".tres"})

# Licenses allowed for files that declare their own (docs/PLAN.md, "Copyright
# and licensing"). Files without a declaration get the REUSE.toml default.
CODE_LICENSES = frozenset(
    {"GPL-3.0-or-later", "GPL-3.0-only", "MIT", "BSD-2-Clause", "BSD-3-Clause", "Apache-2.0",
     "Zlib", "ISC", "0BSD", "CC0-1.0"}
)
ASSET_LICENSES = frozenset({"CC0-1.0", "CC-BY-4.0", "CC-BY-SA-4.0"})
ASSET_TYPES = frozenset({".png", ".svg", ".ogg"})


@dataclass(frozen=True)
class BannedApi:
    id: str
    pattern: re.Pattern[str]
    message: str
    fix: str
    # core/ (bot-maintained) and tests/ (never exported) may load and read files.
    relaxed_in_core_and_tests: bool = False


def _rx(pattern: str) -> re.Pattern[str]:
    return re.compile(pattern, re.MULTILINE)


_NOT_USER_PATH = r"""\s*\(\s*(?!["']user://)"""

BANNED_APIS = (
    BannedApi(
        "process",
        _rx(r"\bOS\s*\.\s*(execute|execute_with_pipe|create_process|create_instance|shell_open|"
            r"shell_show_in_file_manager|kill|set_environment|unset_environment|move_to_trash|"
            r"set_restart_on_exit|crash)\b"),
        "Starting programs, opening URLs or changing the environment is not allowed in the game.",
        "Remove the call. If the feature truly needs it, open an issue to discuss it.",
    ),
    BannedApi(
        "dynamic-call",
        _rx(r"\bOS\s*\.\s*(call|callv|call_deferred)\b|\bCallable\s*\(\s*OS\b|\bEngine\s*\.\s*get_singleton\b"),
        "Calling engine singletons by name can hide banned calls.",
        "Call the method directly, for example `Input.is_action_pressed(...)`.",
    ),
    BannedApi(
        "network",
        _rx(r"\b(HTTPRequest|HTTPClient|StreamPeerTCP|StreamPeerTLS|TCPServer|UDPServer|PacketPeerUDP|"
            r"PacketPeerDTLS|DTLSServer|WebSocketPeer|WebSocketMultiplayerPeer|WebRTCPeerConnection|"
            r"WebRTCDataChannel|WebRTCMultiplayerPeer|ENetMultiplayerPeer|ENetConnection|ENetPacketPeer|"
            r"MultiplayerPeerExtension|WebRTCPeerConnectionExtension|WebRTCDataChannelExtension|MultiplayerPeer|"
            r"OfflineMultiplayerPeer|MultiplayerAPI|MultiplayerAPIExtension|SceneMultiplayer|MultiplayerSpawner|"
            r"MultiplayerSynchronizer)\b|\bIP\s*\.\s*\w+|^\s*@rpc\b"),
        "Networking and HTTP code is only allowed in net/, which Claude and the owner maintain (no tracking, no downloads).",
        "Remove the networking code. Player feedback goes through GitHub Discussions links instead.",
    ),
    BannedApi(
        "javascript",
        _rx(r"\bJavaScript(Bridge|Object)\b"),
        "Calling into the browser's JavaScript is not allowed.",
        "Remove the JavaScriptBridge use; web-specific behaviour belongs in core/.",
    ),
    BannedApi(
        "native-code",
        _rx(r"\bGDExtensionManager\b|[\"'][^\"'\n]*\.gdextension[\"']"),
        "Native code (GDExtension) is not allowed.",
        "Write the feature in typed GDScript instead.",
    ),
    BannedApi(
        "dynamic-code",
        _rx(r"\bGDScript\s*\.\s*new\b|\.source_code\b|\bExpression\s*\.\s*new\b|\bClassDB\s*\.\s*(instantiate|"
            r"class_call_static|class_set_property)\b|\bbytes_to_var_with_objects\b|\bset_script\s*\("),
        "Creating or swapping code at runtime can hide banned calls.",
        "Use a normal script file attached in the scene or resource.",
    ),
    BannedApi(
        "editor-code",
        _rx(r"^\s*@tool\b|\bEditor(Plugin|Interface|Script|ImportPlugin|ExportPlugin)\b"),
        "Editor code runs inside the editor of whoever opens the project: @tool scripts only in the folders "
        "Claude and the owner maintain (tools/, core/), editor plugins nowhere.",
        "Remove @tool and editor classes here; an editor helper belongs in tools/ (the owner's decision of 2026-11-11).",
    ),
    BannedApi(
        "file-access",
        _rx(r"\b(FileAccess|DirAccess)\s*\.\s*(open|open_encrypted|open_encrypted_with_pass|open_compressed|"
            r"get_file_as_string|get_file_as_bytes|make_dir_absolute|make_dir_recursive_absolute|"
            r"remove_absolute|rename_absolute|copy_absolute|get_files_at|get_directories_at)"
            + _NOT_USER_PATH + r"|\bResourceSaver\s*\.\s*save\s*\(\s*[^,]+,\s*(?![\"']user://)"
            r"|\.save_(png|jpg|webp|exr)" + _NOT_USER_PATH
            + r"|(?<!ResourceLoader)(?<!ResourceSaver)\.\s*(load|save|load_from_file|load_encrypted|save_encrypted|load_encrypted_pass|"
            r"save_encrypted_pass)" + _NOT_USER_PATH),
        "File access is only allowed inside user:// and the path must be written out as text.",
        'Use a literal path starting with "user://", or load content through the content registry.',
        relaxed_in_core_and_tests=True,
    ),
    BannedApi(
        "dynamic-load",
        _rx(r"(?<![.\w])(load|ResourceLoader\s*\.\s*load|ResourceLoader\s*\.\s*load_threaded_request)"
            r"\s*\(\s*(?![\"']res://)|\bstr_to_var\s*\("),
        "Loading from a computed path (or from user://) could run code that was never reviewed.",
        'Use a literal "res://..." path or preload(); dynamic loading is done by core/registry.',
        relaxed_in_core_and_tests=True,
    ),
)

# --- Model ----------------------------------------------------------------------

OWNER, BOT, DEPENDENCY_BOT, CONTRIBUTOR = "owner", "bot", "dependency-bot", "contributor"


@dataclass(frozen=True)
class Change:
    status: str  # A, M, D, T (type change)
    path: str
    mode: str  # new git file mode, "000000" when deleted


@dataclass
class Finding:
    rule: str
    severity: str  # "error" or "warning"
    path: str
    line: int
    message: str
    fix: str


def role_for(author: str | None, cfg: config_mod.Config) -> str:
    if author == cfg.owner.login:
        return OWNER
    if author == cfg.bot.login:
        return BOT
    if author in cfg.dependency_bots:
        return DEPENDENCY_BOT
    return CONTRIBUTOR


# --- Git ------------------------------------------------------------------------


def _git(repo: Path, *args: str) -> bytes:
    return subprocess.run(["git", "-C", str(repo), *args], check=True, capture_output=True).stdout


# Claude Code's sandbox protects these paths by leaving empty (or unreadable) placeholder files
# in the working directory. They are never part of a change, so local checks skip them.
SANDBOX_PLACEHOLDERS = {".bashrc", ".bash_profile", ".bash_login", ".bash_logout", ".zshrc", ".zprofile",
                        ".zshenv", ".zlogin", ".profile", ".gitconfig", ".gitmodules", ".ripgreprc", ".mcp.json"}
SANDBOX_PLACEHOLDER_DIRS = (".idea/", ".vscode/", ".claude/commands/", ".claude/agents/")


def is_sandbox_placeholder(repo: Path, path: str) -> bool:
    if path not in SANDBOX_PLACEHOLDERS and not path.startswith(SANDBOX_PLACEHOLDER_DIRS):
        return False
    try:
        return (repo / path).stat().st_size == 0 or not os.access(repo / path, os.R_OK)
    except OSError:
        return True


def changes_between(repo: Path, base: str, worktree: bool) -> list[Change]:
    if worktree:
        merge_base = _git(repo, "merge-base", base, "HEAD").decode().strip()
        raw = _git(repo, "diff", "--raw", "-z", "--no-renames", merge_base)
    else:
        raw = _git(repo, "diff", "--raw", "-z", "--no-renames", f"{base}...HEAD")
    parts = raw.decode("utf-8", "surrogateescape").split("\0")
    out: list[Change] = []
    i = 0
    while i + 1 < len(parts) and parts[i].startswith(":"):
        meta = parts[i][1:].split()
        out.append(Change(status=meta[4][0], path=parts[i + 1], mode=meta[1]))
        i += 2
    if worktree:
        untracked = _git(repo, "ls-files", "--others", "--exclude-standard", "-z").decode().split("\0")
        out += [Change("A", p, "100644") for p in untracked if p and not is_sandbox_placeholder(repo, p)]
    return out


def read_file(repo: Path, change: Change, worktree: bool) -> bytes:
    if worktree:
        return (repo / change.path).read_bytes()
    return _git(repo, "show", f"HEAD:{change.path}")


# --- Path tiers -------------------------------------------------------------------


def owner_only_patterns(codeowners: str, owner: str) -> list[tuple[str, bool]]:
    """CODEOWNERS lines in order: (pattern, whether the owner owns it). A line with no owners exempts a
    path from a broader one above it, as on GitHub, where the last matching line wins."""
    patterns = []
    for line in codeowners.splitlines():
        line = line.split("#", 1)[0].strip()
        if not line:
            continue
        pattern, *owners = line.split()
        patterns.append((pattern, f"@{owner}" in owners))
    return patterns


def is_owner_only(path: str, owner_only: list[tuple[str, bool]]) -> bool:
    owned = [mine for pattern, mine in owner_only if matches(path, pattern)]
    return bool(owned) and owned[-1]


def matches(path: str, pattern: str) -> bool:
    """CODEOWNERS-style match for the simple patterns used in this repo."""
    anchored = pattern.startswith("/")
    pattern = pattern.lstrip("/")
    if pattern.endswith("/"):
        return path.startswith(pattern) if anchored else f"/{pattern}" in f"/{path}"
    if anchored:
        return fnmatch.fnmatchcase(path, pattern)
    return fnmatch.fnmatchcase(path, pattern) or fnmatch.fnmatchcase(PurePosixPath(path).name, pattern)


def is_bot_path(path: str) -> bool:
    if PurePosixPath(path).name == "README.md":
        return True  # area READMEs and the root README
    return any(path.startswith(p) if p.endswith("/") else path == p for p in BOT_PATHS)


# --- Checks -----------------------------------------------------------------------


def _suffix(path: str) -> str:
    return PurePosixPath(path).suffix.lower()


def check_paths(change: Change, role: str, owner_only: list[tuple[str, bool]]) -> list[Finding]:
    path = change.path
    if role == OWNER:
        return []
    if role == DEPENDENCY_BOT:
        if any(fnmatch.fnmatchcase(path, p) for p in DEPENDENCY_BOT_PATHS):
            return []  # still needs the owner's review through CODEOWNERS
        return [Finding("dependency-bot", "error", path, 0, "Dependency updates may only change GitHub Actions files.",
                        "Close this PR; the owner updates other dependencies by hand.")]
    if is_owner_only(path, owner_only):
        return [Finding("protected-path", "error", path, 0, "This path is owner-only.",
                        "Remove this change from the PR. If it is needed, open an issue instead.")]
    if is_bot_path(path) and role != BOT:
        return [Finding("bot-path", "error", path, 0,
                        "This path is maintained by Claude and only changes through Claude's own PRs.",
                        "Remove this change from the PR, or describe what should change in an issue.")]
    return []


def check_file_type(change: Change, role: str) -> list[Finding]:
    path = change.path
    if role in (OWNER, DEPENDENCY_BOT) or change.status == "D":
        return []
    name, suffix = PurePosixPath(path).name, _suffix(path)
    if role == BOT:
        allowed = (name in BOT_NAMES or suffix in BOT_TYPES or (path.startswith("tools/") and suffix in BOT_TOOL_TYPES)
                   or (path.startswith(NATIVE_DIR) and (suffix in BOT_NATIVE_TYPES or name in BOT_NATIVE_NAMES))
                   or is_native_lib(path) or path in (NATIVE_GDEXTENSION, NATIVE_GDEXTENSION + ".uid", NATIVE_STAMP)
                   or (path.startswith(SIGNAL_DIR) and suffix in BOT_SIGNAL_TYPES)
                   or (path.startswith(BOT_COMPUTE_DIRS) and suffix in BOT_COMPUTE_TYPES)
                   or (path.startswith(ISSUE_FORMS) and suffix in (".yml", ".yaml")))
    else:
        allowed = name in CONTRIBUTOR_NAMES or suffix in CONTRIBUTOR_TYPES
    if allowed:
        return []
    return [Finding("file-type", "error", path, 0, f"Files of type '{suffix or name}' can't be added.",
                    "Allowed: .png and .svg images, .ogg audio, .gd, .tscn, .tres, .json and other Godot "
                    "text files. Convert the file or remove it.")]


def check_mode(change: Change, role: str) -> list[Finding]:
    if role == OWNER or change.status == "D":
        return []
    if change.mode == "120000":
        return [Finding("symlink", "error", change.path, 0, "Symbolic links are not allowed.",
                        "Replace the link with the real file.")]
    if change.mode == "160000":
        return [Finding("submodule", "error", change.path, 0, "Git submodules are not allowed.",
                        "Remove the submodule; third-party code is only added by the owner.")]
    return []


def is_native_lib(path: str) -> bool:
    """A built library of the native module: native/bin/, by one of its own names (NATIVE_LIBS)."""
    return path.startswith(NATIVE_BIN_DIR) and path[len(NATIVE_BIN_DIR):] in NATIVE_LIBS


def _is_platform_library(suffix: str, data: bytes) -> bool:
    """The header of a 64-bit x86 ELF shared object, a 64-bit x86 PE DLL, or a WebAssembly v1 module."""
    if not data.startswith(NATIVE_LIB_MAGIC[suffix]):
        return False
    if suffix == ".so":  # ELFCLASS64, little-endian, e_type ET_DYN (3), e_machine x86-64 (0x3E)
        return len(data) >= 20 and data[4] == 2 and data[5] == 1 and data[16:18] == b"\3\0" and data[18:20] == b"\x3e\0"
    if suffix == ".dll":  # "PE\0\0" at e_lfanew, machine AMD64 (0x8664), the DLL flag in its characteristics
        if len(data) < 0x40:
            return False
        pe = int.from_bytes(data[0x3C:0x40], "little")
        return (len(data) >= pe + 24 and data[pe:pe + 4] == b"PE\0\0" and data[pe + 4:pe + 6] == b"\x64\x86"
                and int.from_bytes(data[pe + 22:pe + 24], "little") & 0x2000 != 0)
    return True


def check_native_lib(path: str, data: bytes) -> list[Finding]:
    findings: list[Finding] = []
    if len(data) > NATIVE_LIB_LIMIT:
        findings.append(Finding("file-size", "error", path, 0,
                                f"The library is {len(data) / MB:.1f} MB; the limit is {NATIVE_LIB_LIMIT // MB} MB.",
                                "Build it as ci/build/native.sh does (template_release); the owner raises the limit if needed."))
    if not _is_platform_library(_suffix(path), data):
        findings.append(Finding("binary", "error", path, 0, f"This is not a real {_suffix(path)} library.",
                                "Commit what ci/build/native.sh builds, unchanged."))
    return findings


_GDEXTENSION_LINE = re.compile(
    r'(;.*|\[(configuration|libraries)\]|entry_symbol = "spellmerge_library_init"|compatibility_minimum = "4\.7"'
    r'|reloadable = false|(linux|web|windows)\.[a-z0-9_]+ = "res://(native/bin/[^"]+)")?')


def check_native_gdextension(path: str, text: str) -> list[Finding]:
    """The module's .gdextension, line by line as ci/build/native.sh writes it: it loads only the
    module's own libraries, from native/bin/."""
    findings: list[Finding] = []
    for i, line in enumerate(text.splitlines(), 1):
        m = _GDEXTENSION_LINE.fullmatch(line.strip())
        if m is None or (m.group(4) is not None and not is_native_lib(m.group(4))):
            findings.append(Finding("banned-api", "error", path, i,
                                    "The native module's .gdextension holds only what ci/build/native.sh writes, "
                                    "loading only its own libraries from native/bin/.",
                                    "Write it again with ci/build/native.sh."))
    return findings


def check_content(change: Change, data: bytes, role: str) -> list[Finding]:
    path, suffix = change.path, _suffix(change.path)
    findings: list[Finding] = []
    if is_native_lib(path):
        return check_native_lib(path, data)

    limit = SIZE_LIMITS.get(suffix, DEFAULT_SIZE_LIMIT)
    if len(data) > limit:
        findings.append(Finding("file-size", "error", path, 0,
                                f"The file is {len(data) / MB:.1f} MB; the limit for this type is {limit // MB} MB.",
                                "Make the file smaller, for example split a sprite sheet or shorten the track."))

    magic = BINARY_MAGIC.get(suffix)
    if magic is not None:
        if not data.startswith(magic):
            findings.append(Finding("binary", "error", path, 0, f"This is not a real {suffix} file.",
                                    f"Export the file again as {suffix}."))
        return findings
    if b"\0" in data[:8192]:
        findings.append(Finding("binary", "error", path, 0, "Binary files are not allowed (only .png and .ogg).",
                                "Remove the file, or save it in a text format."))
        return findings

    text = data.decode("utf-8", "replace")
    if path.startswith(ISSUE_FORMS):
        findings += check_issue_form(path, text)
    if path == config_mod.BUILD_FILE:
        try:
            config_mod.parse_build(json.loads(text))
        except (ValueError, AttributeError) as e:  # JSONDecodeError is a ValueError
            findings.append(Finding("build-file", "error", path, 0, f"The build settings can't be read: {e}",
                                    "Fix the file; smbot.config.parse_build says what each field may hold."))
    if suffix == ".svg":
        findings += _check_svg(path, text)
    if (suffix == ".gdextension" or "type=\"GDExtension\"" in text) and path != NATIVE_GDEXTENSION:
        findings.append(Finding("banned-api", "error", path, 1,
                                "Only the native module's own GDExtension is committed (native/spellmerge.gdextension, written by ci/build/native.sh).",
                                "Remove the file; native code is the native module's (native/README.md), built by ci/build/native.sh."))
    if path == NATIVE_GDEXTENSION:
        findings += check_native_gdextension(path, text)
    if suffix in SCRIPT_TYPES:
        findings += check_banned_apis(path, text)
    if path.startswith(NATIVE_DIR) and suffix in BOT_NATIVE_TYPES:
        findings += check_native_source(path, text)
    if path.startswith(SIGNAL_DIR) and suffix == ".js":
        findings += check_signal_source(path, text)
    if suffix == ".gd":
        findings += check_typed(path, text, "error" if role == BOT else "warning")
    findings += check_license(path, text)
    return findings


def check_signal_source(path: str, text: str) -> list[Finding]:
    """The room server's JavaScript (server/signal/README.md) imports only its own files and
    SIGNAL_IMPORTS, makes no code from text and calls no other server."""
    findings = []
    in_tests = path.startswith(SIGNAL_TESTS)
    for m in _SIGNAL_IMPORT.finditer(text):
        module = m.group(1) or m.group(2)
        own = re.fullmatch(r"\.{1,2}/[\w./-]+\.js", module) is not None and "/../" not in module[2:]
        if not (own or module in SIGNAL_IMPORTS or (in_tests and module in SIGNAL_TEST_IMPORTS)):
            findings.append(Finding("signal-source", "error", path, _line_of(text, m.start()),
                                    f"The room server may not import `{module}`.",
                                    "Import only its own files, cloudflare:workers, node:crypto and node:http "
                                    "(its tests also node:test and node:assert/strict). It has no dependencies."))
    banned = list(_SIGNAL_BANNED.finditer(text))
    if not in_tests:
        banned += list(_SIGNAL_CALLS_OUT.finditer(text))
        relay_allowed = path == SIGNAL_RELAY_FILE
        for m in _SIGNAL_FETCH.finditer(text):
            if _SIGNAL_FETCH_METHOD.search(text[max(0, m.start() - 6):m.end() + 1]):
                continue
            if relay_allowed and text.startswith(SIGNAL_RELAY_FETCH, m.start()):
                relay_allowed = False
                continue
            banned.append(m)
    for m in banned:
        findings.append(Finding("signal-source", "error", path, _line_of(text, m.start()),
                                f"The room server may not do this (found `{m.group(0).strip()}`): it only hands "
                                "messages between the sockets of one room.",
                                "Remove it; the server makes no code from text, loads nothing and calls no other server "
                                "(but Cloudflare's TURN service, once, in worker.js: SIGNAL_RELAY_FETCH)."))
    return findings


def check_native_source(path: str, text: str) -> list[Finding]:
    """The module's C++ (native/README.md) includes no header of _NATIVE_BANNED_HEADER and calls none of
    _NATIVE_BANNED: programs, the network, files, loading other code. Everything else is allowed."""
    findings = []
    for m in _NATIVE_INCLUDE.finditer(text):
        header = m.group(2)
        if ".." in header.split("/") or _NATIVE_BANNED_HEADER.fullmatch(header) is not None:
            findings.append(Finding("native-source", "error", path, _line_of(text, m.start()),
                                    f"The native module may not include <{header}>: it starts no program, reaches no "
                                    "network, reads and writes no file and loads no other code.",
                                    "Remove it; what the module needs of a file or the network it is handed by GDScript."))
    for m in _NATIVE_BANNED.finditer(text):
        findings.append(Finding("native-source", "error", path, _line_of(text, m.start()),
                                f"The native module may not call this (found `{m.group(0).strip()}`): it starts no "
                                "program, reaches no network, reads and writes no file and loads no other code.",
                                "Remove the call; that stays in GDScript, under hard rule 4."))
    return findings


def _check_svg(path: str, text: str) -> list[Finding]:
    if re.search(r"<\s*(script|foreignObject)\b|\son\w+\s*=|(href|src)\s*=\s*[\"']\s*(https?:|javascript:|data:text)",
                 text, re.IGNORECASE):
        return [Finding("svg-script", "error", path, 0, "SVGs may not contain scripts, event handlers or external links.",
                        "Export a plain SVG (for example 'Plain SVG' in Inkscape).")]
    return []


def _line_of(text: str, index: int) -> int:
    return text.count("\n", 0, index) + 1


# The one place the game may open a web page (docs/DECISIONS.md, "Opening web links, narrowly"):
# a bot-maintained file that opens only entries of its own constant table of known addresses.
LINKS_FILE = "core/links/links.gd"
def link_prefixes(cfg: config_mod.Config) -> tuple[str, ...]:
    """The project's own addresses: the repository, its Pages site and its itch.io page."""
    return tuple(p for p in (f"https://github.com/{cfg.repo}", cfg.pages, cfg.game.itch) if p)


LINK_PREFIXES = link_prefixes(config_mod.load())
_SHELL_OPEN = re.compile(r"\bOS\s*\.\s*shell_open\b")
_SHELL_OPEN_FROM_TABLE = re.compile(r"\bOS\s*\.\s*shell_open\s*\(\s*URLS\s*\[\s*\w+\s*\]\s*\)")
_URL_LITERAL = re.compile(r"[\"']([a-zA-Z][\w+.-]*://[^\"']*)[\"']")


def check_links_file(path: str, text: str) -> list[Finding]:
    """Rules for LINKS_FILE: shell_open only as OS.shell_open(URLS[key]), URLS a const of known addresses."""
    findings = []
    calls, safe = list(_SHELL_OPEN.finditer(text)), len(_SHELL_OPEN_FROM_TABLE.findall(text))
    if calls and (len(calls) != safe or not re.search(r"^const\s+URLS\b", text, re.MULTILINE)):
        findings.append(Finding("banned-api", "error", path, _line_of(text, calls[0].start()),
                                "Here `OS.shell_open` may only open an entry of the constant `URLS` table.",
                                "Write `const URLS := {...}` and call `OS.shell_open(URLS[key])`, nothing else."))
    if re.search(r"\bURLS\s*(\[[^\]]*\]\s*=(?!=)|\.(merge|erase|clear|assign)\b)", text):
        findings.append(Finding("banned-api", "error", path, 0, "The `URLS` table may not be changed at run time.",
                                "Keep `URLS` a constant with literal entries."))
    for m in _URL_LITERAL.finditer(text):
        if not m.group(1).startswith(LINK_PREFIXES):
            findings.append(Finding("banned-api", "error", path, _line_of(text, m.start()),
                                    f"`{m.group(1)}` is not one of the project's own addresses.",
                                    "Only " + ", ".join(LINK_PREFIXES) + " may be linked."))
    return findings


def check_issue_form(path: str, text: str) -> list[Finding]:
    """An issue form may only apply the labels in ISSUE_FORM_LABELS, and assign nobody."""
    findings = []
    for m in re.finditer(r"^(labels|assignees|projects|type)\s*:(.*)$", text, re.MULTILINE):  # top-level keys
        key, value = m.group(1), m.group(2)
        names = set(re.findall(r"[\w.-]+", value))
        if key != "labels" or not names <= ISSUE_FORM_LABELS:
            findings.append(Finding("issue-form", "error", path, _line_of(text, m.start()),
                                    f"An issue form may only add the labels {', '.join(sorted(ISSUE_FORM_LABELS))} "
                                    f"(here: `{m.group(0).strip()}`).",
                                    "The daily intake labels and schedules issues; keep the form to those labels, "
                                    "on one line, e.g. labels: [\"idea\"]."))
    if re.search(r"^labels\s*:\s*$", text, re.MULTILINE):
        findings.append(Finding("issue-form", "error", path, 0, "Write the form's labels on one line.",
                                'For example: labels: ["bug"]'))
    return findings


# The one place GDScript makes the native module's classes (native/README.md): naming such a class
# in GDScript would not parse where the module is not built, so this file instantiates it by name,
# with a literal name of one of the module's own classes.
NATIVE_FILE = "core/native/native.gd"
NATIVE_CLASSES = frozenset({"ShotKernel", "MoteKernel", "DMathKernel", "BodyKernel", "GroundKernel", "LightKernel"})
_NATIVE_INSTANTIATE = re.compile(r"\bClassDB\s*\.\s*instantiate\s*\(\s*&?[\"'](\w+)[\"']\s*\)")


def _is_native_instantiate(path: str, text: str, start: int) -> bool:
    if path != NATIVE_FILE:
        return False
    m = _NATIVE_INSTANTIATE.match(text, start)
    return m is not None and m.group(1) in NATIVE_CLASSES


def check_banned_apis(path: str, text: str) -> list[Finding]:
    relaxed = path.startswith(("core/", "tests/"))
    findings = []
    for api in BANNED_APIS:
        if api.relaxed_in_core_and_tests and relaxed:
            continue
        for m in api.pattern.finditer(text):
            if path == LINKS_FILE and m.group(0).strip().endswith("shell_open"):
                continue  # checked by check_links_file
            if api.id == "dynamic-code" and _is_native_instantiate(path, text, m.start()):
                continue
            if api.id == "network" and path.startswith(NET_DIR) and m.group(0) in NET_CLASSES:
                continue
            if api.id == "editor-code" and path.startswith(TOOL_DIRS) and _TOOL_ANNOTATION.match(m.group(0)):
                continue
            findings.append(Finding("banned-api", "error", path, _line_of(text, m.start()),
                                    f"{api.message} (found `{m.group(0).strip()}`)", api.fix))
    if path == LINKS_FILE:
        findings += check_links_file(path, text)
    return findings


_UNTYPED_VAR = re.compile(
    r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:static\s+)?var\s+(\w+)\s*(?:=(?!=)|(?:#.*)?$)", re.MULTILINE)
_FUNC = re.compile(r"^\s*(?:static\s+)?func\s+(\w+)\s*\((.*?)\)\s*(->\s*[\w.\[\], ]+)?\s*:", re.MULTILINE | re.DOTALL)


def check_typed(path: str, text: str, severity: str) -> list[Finding]:
    findings = []
    for m in _UNTYPED_VAR.finditer(text):
        findings.append(Finding("untyped", severity, path, _line_of(text, m.start(1)),
                                f"Variable `{m.group(1)}` has no type.",
                                f"Add a type, for example `var {m.group(1)}: int = ...` or `var {m.group(1)} := ...`."))
    for m in _FUNC.finditer(text):
        name, params, ret = m.group(1), m.group(2), m.group(3)
        line = _line_of(text, m.start(1))
        for param in _split_params(params):
            pname = re.split(r"[:=]", param, maxsplit=1)[0].strip()
            if pname and ":" not in param:
                findings.append(Finding("untyped", severity, path, line,
                                        f"Parameter `{pname}` of `{name}()` has no type.",
                                        f"Write it as `{pname}: Type`."))
        if ret is None:
            findings.append(Finding("untyped", severity, path, line, f"Function `{name}()` has no return type.",
                                    "Add `-> Type` before the colon, or `-> void` if it returns nothing."))
    return findings


def _split_params(params: str) -> list[str]:
    out, depth, cur = [], 0, ""
    for ch in params:
        if ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
        if ch == "," and depth == 0:
            out.append(cur)
            cur = ""
        else:
            cur += ch
    out.append(cur)
    return [p.strip() for p in out if p.strip()]


_SPDX = re.compile(
    r"^[ \t]*(?:#|//|;|<!--|\*)?[ \t]*SPDX-License-Identifier:[ \t]*([^\n*]+?)[ \t]*(?:-->|\*/)?[ \t]*$", re.MULTILINE)


def check_license(path: str, text: str) -> list[Finding]:
    target = path[: -len(".license")] if path.endswith(".license") else path
    is_asset = _suffix(target) in ASSET_TYPES or target.startswith("content/story/")
    allowed = ASSET_LICENSES if is_asset else CODE_LICENSES
    findings = []
    for m in _SPDX.finditer(text):
        ids = [t for t in re.findall(r"[A-Za-z0-9.+-]+", m.group(1)) if t not in ("AND", "OR", "WITH")]
        bad = [i for i in ids if i not in allowed]
        if bad:
            findings.append(Finding("license", "error", path, _line_of(text, m.start()),
                                    f"License {', '.join(bad)} is not allowed for this kind of file.",
                                    f"Use one of: {', '.join(sorted(allowed))}. Files without a license line "
                                    "get the project's default license."))
    return findings


# --- Runner -----------------------------------------------------------------------


def run(repo: Path, policy: Path, base: str, author: str | None, worktree: bool) -> list[Finding]:
    cfg = config_mod.load(policy / "ci" / "config.json")
    role = role_for(author, cfg)
    codeowners = (policy / ".github" / "CODEOWNERS").read_text()
    owner_only = owner_only_patterns(codeowners, cfg.owner.login)

    findings: list[Finding] = []
    for change in changes_between(repo, base, worktree):
        findings += check_paths(change, role, owner_only)
        findings += check_file_type(change, role)
        findings += check_mode(change, role)
        if change.status != "D" and change.mode not in ("120000", "160000") and role != DEPENDENCY_BOT:
            try:
                data = read_file(repo, change, worktree)
            except OSError as e:  # e.g. a sandbox's own unreadable files in a local checkout
                findings.append(Finding("unreadable", "warning", change.path, 0, f"Couldn't read the file ({e}).",
                                        "Check its permissions; if it isn't part of your change, remove it or "
                                        "add it to .gitignore."))
                continue
            findings += check_content(change, data, role)

    if role == OWNER:
        for f in findings:
            if f.severity == "error":
                f.severity = "warning"
                f.message += " (allowed: the owner made this change)"
    return findings


def _escape(value: str) -> str:
    return value.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")


def report(findings: list[Finding], fmt: str) -> str:
    errors = sum(f.severity == "error" for f in findings)
    warnings = len(findings) - errors
    if fmt == "json":
        return json.dumps({"ok": errors == 0, "errors": errors, "warnings": warnings,
                           "findings": [asdict(f) for f in findings]}, indent=2)
    lines = []
    for f in findings:
        where = f"{f.path}:{f.line}" if f.line else f.path
        if fmt == "github":
            loc = f"file={f.path}" + (f",line={f.line}" if f.line else "")
            lines.append(f"::{f.severity} {loc},title={f.rule}::{_escape(f.message + ' Fix: ' + f.fix)}")
        else:
            lines.append(f"{f.severity.upper()} [{f.rule}] {where}\n  {f.message}\n  Fix: {f.fix}")
    lines.append(f"{errors} error(s), {warnings} warning(s)" + ("" if errors else " - the hard rules pass."))
    return "\n".join(lines)


def summary_markdown(findings: list[Finding]) -> str:
    if not findings:
        return "### Hard rules\n\nAll hard rules pass.\n"
    rows = ["### Hard rules\n", "| | Rule | File | Problem | Fix |", "| --- | --- | --- | --- | --- |"]
    for f in findings:
        icon = "❌" if f.severity == "error" else "⚠️"
        where = f"`{f.path}`" + (f" line {f.line}" if f.line else "")
        rows.append(f"| {icon} | {f.rule} | {where} | {f.message} | {f.fix} |".replace("\n", " "))
    return "\n".join(rows) + "\n"


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--repo", type=Path, default=Path("."), help="checkout to check (default: .)")
    ap.add_argument("--policy", type=Path, help="trusted checkout with the rules (default: --repo)")
    ap.add_argument("--base", required=True, help="base commit or branch, e.g. origin/main")
    ap.add_argument("--author", help="GitHub login of the PR author (default: an outside contributor)")
    ap.add_argument("--worktree", action="store_true", help="include uncommitted and untracked files")
    ap.add_argument("--format", choices=("text", "github", "json"), default="text")
    args = ap.parse_args(argv)

    try:
        findings = run(args.repo, args.policy or args.repo, args.base, args.author, args.worktree)
    except subprocess.CalledProcessError as e:
        print(f"git failed: {' '.join(e.cmd)}\n{e.stderr.decode(errors='replace')}", file=sys.stderr)
        return 2
    print(report(findings, args.format))
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary and args.format == "github":
        with open(summary, "a") as fh:
            fh.write(summary_markdown(findings))
    return 1 if any(f.severity == "error" for f in findings) else 0


if __name__ == "__main__":
    sys.exit(main())
