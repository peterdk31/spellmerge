# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Which pieces of the engine a recipe is played by, so that a change to the engine makes stale the
sounds it can change and no others. Standard library only: the sources are read, never run.

A piece is one top-level function, class or value of a module of the engine (or of tools/, where the
engine imports one). `reached` starts at what plays a recipe and measures it, and follows every name a
piece uses. The engine's tables, a row a kind (`TABLES`), are followed only in the rows whose key is said,
by the checked recipe or a piece already reached: so a new source, instrument or material is a new row, and
touches nothing that does not name it. Code whose use cannot be told by reading it (a star import, a module
handed about, a registry filled by a decorator) is refused. Comments and docstrings are not part of a piece.

Checking a recipe also decides what is played (patches and defaults merged in, lines read), so the checked
recipe itself is in the stamp: whatever changes it counts, and a check's limits, which change no sound, do not.
"""

from __future__ import annotations

import ast
import dataclasses
import functools
import hashlib
import io
import tokenize
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Iterable, Iterator

Name = tuple[str, str]  # a module ("acoustic.dsp") and one of its top-level names
TOOLS = Path(__file__).resolve().parent.parent
# What plays a checked recipe or score, and the meters a bake sets its level by.
METERS: tuple[Name, ...] = (("acoustic.meter", "momentary_max"), ("acoustic.meter", "integrated"))
SOUND: tuple[Name, ...] = (("acoustic.render", "sound"), *METERS)
MUSIC: tuple[Name, ...] = (("acoustic.render", "music"), *METERS)
TABLES: frozenset[Name] = frozenset({
    ("acoustic.render", "SOURCES"), ("acoustic.render", "LINED"), ("acoustic.render", "LAYER_CHAIN"),
    ("acoustic.render", "MASTER_CHAIN"), ("acoustic.players", "PLAYERS"), ("acoustic.players", "STRUCK"), ("acoustic.players", "STEADY"),
    ("acoustic.instruments", "DEFAULTS"), ("acoustic.materials", "MATERIALS"), ("acoustic.rooms", "ROOMS"), ("acoustic.choir", "VOWELS")})
UNREADABLE = frozenset({"globals", "locals", "vars", "eval", "exec", "__import__", "importlib"})  # ways to use what is not named
REST = "*"  # a module's statements that define no name: used with any of its pieces


@dataclass(frozen=True)
class Piece:
    text: str
    uses: frozenset[Name]
    words: frozenset[str]  # the strings in it, which may be a table's keys


@dataclass(frozen=True)
class Module:
    pieces: dict[str, Piece]
    rows: dict[str, dict[str, Piece]]  # a table's, by key
    spans: dict[str, list[tuple[int, int]]]  # the lines each piece is on, and each table's row ("SOURCES[bell]")


class Engine:
    """The engine's sources in a `tools/` folder, read once."""

    def __init__(self, tools: Path = TOOLS) -> None:
        self.tools = tools
        self._modules: dict[str, Module] = {}

    def file(self, module: str) -> Path | None:
        path = self.tools / (module.replace(".", "/") + ".py")
        return path if path.is_file() else None

    def _ours(self, module: str) -> bool:
        top = module.split(".")[0]
        return self.file(top) is not None or (self.tools / top).is_dir()

    def module(self, name: str) -> Module:
        if name not in self._modules:
            self._modules[name] = self._read(name)
        return self._modules[name]

    def reached(self, roots: Iterable[Name], words: Iterable[str]) -> dict[str, str]:
        """Every piece used from `roots` by a recipe that says `words`: its name to its text."""
        found: dict[str, str] = {}
        said = set(words)
        tables: set[Name] = set()
        todo = list(roots)

        def take(label: str, piece: Piece) -> None:
            if label not in found:
                found[label] = piece.text
                said.update(piece.words)
                todo.extend(piece.uses)
        while todo:
            while todo:
                module, name = todo.pop()
                have = self.module(module)
                take(f"{module}.{REST}", have.pieces[REST])
                if name in have.rows:
                    tables.add((module, name))
                elif name in have.pieces:
                    take(f"{module}.{name}", have.pieces[name])
                else:
                    raise KeyError(f"{module} has no top-level {name}")
            before = -1
            while before < len(found):  # a row may say another's key, in any table
                before = len(found)
                for module, name in sorted(tables):
                    for key, row in self.module(module).rows[name].items():
                        if key in said:
                            take(f"{module}.{name}[{key}]", row)
        for module, name in tables:  # a table may be gone through in its order
            found[f"{module}.{name}"] = " ".join(key for key in self.module(module).rows[name] if key in said)
        return found

    def stamp(self, roots: Iterable[Name], checked: Any) -> str:
        """A hash of a checked recipe or score, as the engine is handed it, and of the pieces it is played by."""
        digest = hashlib.sha256(f"{plain(checked)}\n".encode("utf-8"))
        for label, text in sorted(self.reached(roots, words(checked)).items()):
            digest.update(f"{label}\n{text}\n".encode("utf-8"))
        return digest.hexdigest()[:16]

    def _read(self, name: str) -> Module:
        path = self.file(name)
        if path is None:
            raise KeyError(f"no module {name} in {self.tools}")
        source = path.read_text(encoding="utf-8")
        tree = ast.parse(source)
        lines = _bare(source, tree)
        aliases, taken = self._imports(tree)
        tops: dict[str, list[ast.stmt]] = {REST: []}
        for node in tree.body:
            if not isinstance(node, (ast.Import, ast.ImportFrom)) and not _is_text(node):
                for defined in _defines(node) or [REST]:
                    tops.setdefault(defined, []).append(node)
        _refuse(tree, name, {*tops, *aliases, *taken}, {*aliases, *taken})
        for top, nodes in tops.items():
            if (name, top) in TABLES and len(nodes) != 1:
                raise ValueError(f"{name}, line {nodes[1].lineno}: the table {top} is written once, whole")

        def piece(nodes: Iterable[ast.AST]) -> Piece:
            nodes = list(nodes)
            uses: set[Name] = set()
            for node in nodes:
                uses |= _uses(node, name, tops, aliases, taken)
            return Piece("\n".join(_text(node, lines) for node in nodes), frozenset(uses),
                         frozenset(n.value for node in nodes for n in ast.walk(node) if isinstance(n, ast.Constant) and isinstance(n.value, str)))
        tables = {top: _rows(nodes[0]) for top, nodes in tops.items() if (name, top) in TABLES}
        plainly = {top: nodes for top, nodes in tops.items() if top not in tables}
        spans = {top: [_span(node) for node in nodes] for top, nodes in plainly.items()}
        spans |= {f"{top}[{key}]": [_span(part) for part in parts] for top, rows in tables.items() for key, parts in rows.items()}
        return Module({top: piece(nodes) for top, nodes in plainly.items()},
                      {top: {key: piece(parts) for key, parts in rows.items()} for top, rows in tables.items()}, spans)

    def _imports(self, tree: ast.Module) -> tuple[dict[str, str], dict[str, Name]]:
        """What the module imports of ours: modules by the name they go by here, and single names."""
        aliases: dict[str, str] = {}
        taken: dict[str, Name] = {}
        for node in ast.walk(tree):
            if isinstance(node, ast.Import):
                for one in node.names:
                    if self._ours(one.name):
                        if not self.file(one.name):
                            raise ValueError(f"import {one.name}: import its modules, a package is not followed")
                        if "." in one.name and not one.asname:
                            raise ValueError(f"import {one.name}: import it `from` its package, so its use can be followed")
                        aliases[one.asname or one.name] = one.name
            elif isinstance(node, ast.ImportFrom) and node.level:
                raise ValueError(f"line {node.lineno}: a relative import is not followed: name the package")
            elif isinstance(node, ast.ImportFrom) and self._ours(node.module):
                for one in node.names:
                    if self.file(f"{node.module}.{one.name}"):
                        aliases[one.asname or one.name] = f"{node.module}.{one.name}"
                    elif self.file(node.module) and one.name != "*":
                        taken[one.asname or one.name] = (node.module, one.name)
                    else:
                        raise ValueError(f"from {node.module} import {one.name}: neither a module nor a name of one, so not followed")
        return aliases, taken


def words(said: Any) -> Iterator[str]:
    """Every word a recipe says, its keys too, but its notes."""
    if dataclasses.is_dataclass(said):
        said = _fields(said)
    if isinstance(said, dict):
        for key, value in said.items():
            if key != "notes":
                yield key
                yield from words(value)
    elif isinstance(said, (list, tuple)):
        for value in said:
            yield from words(value)
    elif isinstance(said, str):
        yield said
        yield from said.split()


def plain(said: Any) -> str:
    """A checked recipe written out, in its order, but its notes. Its numbers to twelve digits, so that the last
    bit of a sum, which another machine may round its own way, does not count."""
    if dataclasses.is_dataclass(said):
        said = _fields(said)
    if isinstance(said, dict):
        return "{" + ",".join(f"{key}:{plain(value)}" for key, value in said.items() if key != "notes") + "}"
    if isinstance(said, (list, tuple)):
        return "[" + ",".join(plain(value) for value in said) + "]"
    if isinstance(said, float):
        return f"{said:.12g}"
    if said is None or isinstance(said, (str, int)):
        return repr(said)
    raise TypeError(f"a checked recipe holds a {type(said).__name__}, which cannot be written out")


def _fields(said: Any) -> dict[str, Any]:
    return {field.name: getattr(said, field.name) for field in dataclasses.fields(said)}


def _refuse(tree: ast.Module, module: str, ours: set[str], imported: set[str]) -> None:
    """Raises ValueError for what makes a use that reading the names would miss."""
    named = {n.id: n.lineno for n in ast.walk(tree) if isinstance(n, ast.Name)}
    for name in sorted(UNREADABLE & named.keys()):
        raise ValueError(f"{module}, line {named[name]}: what {name} uses cannot be followed")
    for name in sorted(imported - named.keys()):
        raise ValueError(f"{module}: imports {name} and never names it, so what it does there cannot be followed")
    for node in tree.body:
        for mark in getattr(node, "decorator_list", []):
            if any(isinstance(n, ast.Name) and n.id in ours for n in ast.walk(mark)):
                raise ValueError(f"{module}, line {mark.lineno}: a decorator of ours may hand {node.name} to what does not name it")


def _defines(node: ast.stmt) -> list[str]:
    if isinstance(node, (ast.FunctionDef, ast.ClassDef)):
        return [node.name]
    targets = node.targets if isinstance(node, ast.Assign) else [node.target] if isinstance(node, ast.AnnAssign) else []
    return [n.id for target in targets for n in ast.walk(target) if isinstance(n, ast.Name) and isinstance(n.ctx, ast.Store)]


def _uses(tree: ast.AST, module: str, tops: Iterable[str], aliases: dict[str, str], taken: dict[str, Name]) -> set[Name]:
    found: set[Name] = set()

    def visit(node: ast.AST) -> None:
        if isinstance(node, ast.Attribute) and isinstance(node.value, ast.Name) and node.value.id in aliases:
            found.add((aliases[node.value.id], node.attr))
            return
        if isinstance(node, ast.Name):
            if node.id in aliases:
                raise ValueError(f"{module}, line {node.lineno}: the module {node.id} is used whole, which cannot be followed")
            if node.id in tops:
                found.add((module, node.id))
            elif node.id in taken:
                found.add(taken[node.id])
        for child in ast.iter_child_nodes(node):
            visit(child)
    visit(tree)
    return found


def _rows(node: ast.stmt) -> dict[str, list[ast.expr]]:
    """A table's rows by key: an object's of plain keys, or a list of names (each its own row)."""
    value = node.value if isinstance(node, (ast.Assign, ast.AnnAssign)) else None
    if isinstance(value, ast.Dict):
        keys, parts = value.keys, [[k, v] for k, v in zip(value.keys, value.values)]
    elif isinstance(value, ast.Tuple):
        keys, parts = value.elts, [[e] for e in value.elts]
    else:
        keys, parts = [None], [[]]
    if not all(isinstance(k, ast.Constant) and isinstance(k.value, str) for k in keys):
        raise ValueError(f"line {node.lineno}: a table is written out, its keys plain strings")
    return {k.value: part for k, part in zip(keys, parts)}


def _is_text(node: ast.AST) -> bool:
    return isinstance(node, ast.Expr) and isinstance(node.value, ast.Constant) and isinstance(node.value.value, str)


def _span(node: ast.AST) -> tuple[int, int]:
    return min([node.lineno, *(d.lineno for d in getattr(node, "decorator_list", []))]), node.end_lineno


def _bare(source: str, tree: ast.Module) -> list[bytes]:
    """The source's lines (as bytes: ast counts columns in them), its comments and docstrings taken out."""
    rows = source.split("\n")
    lines = [row.encode("utf-8") for row in rows]
    for token in tokenize.generate_tokens(io.StringIO(source).readline):
        if token.type == tokenize.COMMENT:
            row, column = token.start
            lines[row - 1] = rows[row - 1][:column].encode("utf-8")
    for node in ast.walk(tree):
        if isinstance(node, (ast.FunctionDef, ast.ClassDef)) and _is_text(node.body[0]):
            doc = node.body[0].value
            before, after = lines[doc.lineno - 1][:doc.col_offset], lines[doc.end_lineno - 1][doc.end_col_offset:]
            for row in range(doc.lineno, doc.end_lineno + 1):
                lines[row - 1] = b""
            lines[doc.lineno - 1] = before + after  # code may share its lines
    return lines


def _text(node: ast.AST, lines: list[bytes]) -> str:
    first, last = _span(node)
    kept = lines[first - 1:last]
    if first == last:
        kept = [kept[0][node.col_offset:node.end_col_offset]]
    elif isinstance(node, ast.expr):
        kept = [kept[0][node.col_offset:], *kept[1:-1], kept[-1][:node.end_col_offset]]
    return "\n".join(line.decode("utf-8").rstrip() for line in kept if line.strip())


@functools.lru_cache(maxsize=1)
def engine() -> Engine:
    """This repository's own."""
    return Engine()
