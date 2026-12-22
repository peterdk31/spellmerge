# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Which pieces of the engine a recipe is played by, so that a change to the engine makes stale the
sounds it can change and no others. Standard library only: the sources are read, never run.

A piece is one top-level function, class or value of a module of the engine (or of tools/, where the
engine imports one). `reached` starts at what plays a recipe and follows every name a piece uses. The
engine's tables, a row a kind (`TABLES`), are followed only in the rows whose key is said, by the recipe,
its patches or a piece already reached: so a new source, instrument or material is a new row, and touches
nothing that does not name it. What cannot be told is taken as used. Comments and docstrings are not
part of a piece.
"""

from __future__ import annotations

import ast
import functools
import hashlib
import io
import tokenize
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Iterable, Iterator

Name = tuple[str, str]  # a module ("acoustic.dsp") and one of its top-level names
TOOLS = Path(__file__).resolve().parent.parent
# What plays a checked recipe or score, and what checking puts into one that is heard (its patches, its
# defaults, its lines read). The checks' own limits change no sound.
SOUND: tuple[Name, ...] = (("acoustic.render", "sound"), ("acoustic.recipe", "patched"), ("acoustic.recipe", "variant"),
                           ("acoustic.instruments", "complete"))
MUSIC: tuple[Name, ...] = (("acoustic.render", "music"), ("acoustic.recipe", "patched"), ("acoustic.instruments", "complete"),
                           ("acoustic.lines", "parse"), ("acoustic.lines", "voices"))
TABLES: frozenset[Name] = frozenset({
    ("acoustic.render", "SOURCES"), ("acoustic.render", "LINED"), ("acoustic.render", "LAYER_CHAIN"),
    ("acoustic.render", "MASTER_CHAIN"), ("acoustic.players", "PLAYERS"), ("acoustic.players", "STRUCK"), ("acoustic.players", "STEADY"),
    ("acoustic.instruments", "DEFAULTS"), ("acoustic.materials", "MATERIALS"), ("acoustic.rooms", "ROOMS"), ("acoustic.choir", "VOWELS")})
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
    spans: dict[str, list[tuple[int, int]]]  # the lines each piece is on


class Engine:
    """The engine's sources in a `tools/` folder, read once."""

    def __init__(self, tools: Path = TOOLS) -> None:
        self.tools = tools
        self._modules: dict[str, Module] = {}

    def file(self, module: str) -> Path | None:
        path = self.tools / (module.replace(".", "/") + ".py")
        return path if path.is_file() else None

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
            for module, name in tables:  # what has been said by now may be more rows
                for key, row in self.module(module).rows[name].items():
                    if key in said:
                        take(f"{module}.{name}[{key}]", row)
        for module, name in tables:  # a table may be gone through in its order
            found[f"{module}.{name}"] = " ".join(key for key in self.module(module).rows[name] if key in said)
        return found

    def stamp(self, roots: Iterable[Name], said: Any) -> str:
        """A hash of the pieces a recipe (`said`: it and its patches, as read) is played by."""
        digest = hashlib.sha256()
        for label, text in sorted(self.reached(roots, words(said)).items()):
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

        def piece(nodes: Iterable[ast.AST]) -> Piece:
            nodes = list(nodes)
            uses: set[Name] = set()
            for node in nodes:
                uses |= _uses(node, name, tops, aliases, taken)
            return Piece("\n".join(_text(node, lines) for node in nodes), frozenset(uses),
                         frozenset(n.value for node in nodes for n in ast.walk(node) if isinstance(n, ast.Constant) and isinstance(n.value, str)))
        rows = {top: {key: piece(parts) for key, parts in _rows(nodes[0]).items()} for top, nodes in tops.items() if (name, top) in TABLES}
        return Module({top: piece(nodes) for top, nodes in tops.items() if top not in rows}, rows,
                      {top: [_span(node) for node in nodes] for top, nodes in tops.items()})

    def _imports(self, tree: ast.Module) -> tuple[dict[str, str], dict[str, Name]]:
        """What the module imports of ours: modules by the name they go by here, and single names."""
        aliases: dict[str, str] = {}
        taken: dict[str, Name] = {}
        for node in ast.walk(tree):
            if isinstance(node, ast.Import):
                for one in node.names:
                    if self.file(one.name):
                        if "." in one.name and not one.asname:
                            raise ValueError(f"import {one.name}: import it `from` its package, so its use can be followed")
                        aliases[one.asname or one.name] = one.name
            elif isinstance(node, ast.ImportFrom) and node.module:
                for one in node.names:
                    if self.file(f"{node.module}.{one.name}"):
                        aliases[one.asname or one.name] = f"{node.module}.{one.name}"
                    elif self.file(node.module):
                        taken[one.asname or one.name] = (node.module, one.name)
        return aliases, taken


def words(said: Any) -> Iterator[str]:
    """Every word a recipe says, its keys too, but its notes."""
    if isinstance(said, dict):
        for key, value in said.items():
            if key != "notes":
                yield key
                yield from words(value)
    elif isinstance(said, list):
        for value in said:
            yield from words(value)
    elif isinstance(said, str):
        yield said
        yield from said.split()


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
    lines = [line.encode("utf-8") for line in source.split("\n")]
    for token in tokenize.generate_tokens(io.StringIO(source).readline):
        if token.type == tokenize.COMMENT:
            row, column = token.start
            text = source.split("\n")[row - 1][:column].encode("utf-8")
            lines[row - 1] = text
    for node in ast.walk(tree):
        if isinstance(node, (ast.FunctionDef, ast.ClassDef)) and _is_text(node.body[0]):
            for row in range(node.body[0].lineno, node.body[0].end_lineno + 1):
                lines[row - 1] = b""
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
