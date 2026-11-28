#!/usr/bin/env python3
"""Convert a Jira ADF (Atlassian Document Format) document to Markdown.

Reads `acli jira workitem view <KEY> --fields description --json` output
(or a bare ADF doc) on stdin. Writes Markdown to stdout.
With `--comments`, reads `... --fields comment --json` and writes one section per comment.
Exits non-zero when the input has no ADF content, so callers can fall back.
"""
import json
import sys

# The context file owns H1 (task title) and H2 (sections), so an ADF heading
# of level N becomes a Markdown heading of level N + HEADING_SHIFT, capped.
HEADING_SHIFT = 2
MAX_HEADING = 6


def inline(nodes):
    return "".join(inline_node(n) for n in nodes or [])


def inline_node(n):
    t = n.get("type")
    a = n.get("attrs", {})
    if t == "text":
        s = n.get("text", "")
        href = None
        for m in n.get("marks", []):
            mt = m.get("type")
            if mt == "code":
                s = f"`{s}`"
            elif mt == "strong":
                s = f"**{s}**"
            elif mt == "em":
                s = f"*{s}*"
            elif mt == "strike":
                s = f"~~{s}~~"
            elif mt == "link":
                href = m.get("attrs", {}).get("href")
        if href and href != n.get("text"):
            s = f"[{s}]({href})"
        return s
    if t == "hardBreak":
        return "  \n"
    if t == "mention":
        return a.get("text") or "@" + a.get("id", "user")
    if t == "emoji":
        return a.get("text") or a.get("shortName", "")
    if t in ("inlineCard", "blockCard", "embedCard"):
        return a.get("url", "")
    if t == "date":
        return a.get("timestamp", "")
    if t == "status":
        return f"[{a.get('text', '')}]"
    return inline(n.get("content"))


def cell_text(cell):
    parts = []
    for c in cell.get("content", []):
        parts.append(" ".join(block(c, "").split("\n")).strip())
    return "<br>".join(p for p in parts if p).replace("|", "\\|")


def table(n):
    rows = [[cell_text(c) for c in r.get("content", [])] for r in n.get("content", [])]
    if not rows:
        return ""
    width = max(len(r) for r in rows)
    rows = [r + [""] * (width - len(r)) for r in rows]
    out = ["| " + " | ".join(rows[0]) + " |", "|" + "---|" * width]
    out += ["| " + " | ".join(r) + " |" for r in rows[1:]]
    return "\n".join(out)


def _item_lines(item, indent, marker):
    """Lines for one list item: the marker on its first line, continuation
    lines padded to the marker's width, nested lists indented one level."""
    pad = " " * (len(marker) + 1)
    lines = []
    has_text = False
    for child in item.get("content", []):
        if child.get("type") in ("bulletList", "orderedList"):
            lines.append(block(child, indent + pad))
            continue
        for line in block(child, "").split("\n"):
            if not has_text:
                lines.append(f"{indent}{marker} {line}")
                has_text = True
            else:
                lines.append(f"{indent}{pad}{line}" if line else "")
    if not has_text:
        lines.append(f"{indent}{marker}")
    return lines


def list_block(n, indent, ordered):
    start = n.get("attrs", {}).get("order", 1) if ordered else None
    lines = []
    for i, item in enumerate(n.get("content", [])):
        marker = f"{start + i}." if ordered else "-"
        lines += _item_lines(item, indent, marker)
    return "\n".join(lines)


def block(n, indent=""):
    t = n.get("type")
    a = n.get("attrs", {})
    if t == "paragraph":
        return inline(n.get("content"))
    if t == "heading":
        level = min(int(a.get("level", 3)) + HEADING_SHIFT, MAX_HEADING)
        return "#" * level + " " + inline(n.get("content"))
    if t == "bulletList":
        return list_block(n, indent, False)
    if t == "orderedList":
        return list_block(n, indent, True)
    if t == "table":
        return table(n)
    if t == "codeBlock":
        return f"```{a.get('language', '')}\n{inline(n.get('content'))}\n```"
    if t == "blockquote":
        return "\n".join("> " + l for l in blocks(n.get("content")).split("\n"))
    if t == "panel":
        body = blocks(n.get("content"))
        label = a.get("panelType", "info").upper()
        return "\n".join("> " + l for l in f"**{label}:**\n{body}".split("\n"))
    if t in ("expand", "nestedExpand"):
        title = a.get("title", "")
        return (f"**{title}**\n\n" if title else "") + blocks(n.get("content"))
    if t == "rule":
        return "---"
    if t in ("mediaSingle", "mediaGroup", "media"):
        return "_[attachment]_"
    if t in ("blockCard", "embedCard"):
        return a.get("url", "")
    if "content" in n:
        return blocks(n.get("content"))
    return inline_node(n)


def blocks(nodes):
    return "\n\n".join(b for b in (block(n) for n in nodes or []) if b.strip())


def comments_main(data):
    """Render `view --fields comment --json` output as one section per comment."""
    page = data.get("fields", {}).get("comment")
    if not isinstance(page, dict) or not isinstance(page.get("comments"), list):
        sys.exit("Jira response has no comment list")
    comments = page["comments"]
    if page.get("startAt", 0) or page.get("total", len(comments)) != len(comments):
        sys.exit("Jira returned a partial comment list")
    out = []
    for c in comments:
        body = c.get("body")
        if not isinstance(body, dict) or body.get("type") != "doc":
            sys.exit("Jira comment has no ADF body")
        text = blocks(body.get("content"))
        if not text.strip():
            continue
        author = c.get("author", {}).get("displayName", "Unknown")
        out.append(f"### {author} (ID: {c.get('id', '')})\n\n{text}\n")
    if out:
        print("\n".join(out))


def main():
    data = json.load(sys.stdin)
    if "--comments" in sys.argv[1:]:
        comments_main(data)
        return
    doc = data
    if isinstance(data, dict) and "fields" in data:
        if "description" not in data["fields"]:
            sys.exit("Jira response has no description field")
        doc = data["fields"]["description"]
        if doc is None:
            return
    if not isinstance(doc, dict) or doc.get("type") != "doc":
        sys.exit("Jira description has no ADF document")
    print(blocks(doc.get("content")))


if __name__ == "__main__":
    main()
