import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
README = ROOT / "README.md"
SECTIONS = [
    ("journal", "Journal"),
    ("mental-models", "Mental Models"),
    ("framework", "Framework"),
]
START_MARKER = "<!-- AUTO-INDEX:START -->"
END_MARKER = "<!-- AUTO-INDEX:END -->"


def parse_frontmatter(path: Path) -> dict[str, str]:
    text = path.read_text(encoding="utf-8")
    lines = text.splitlines()
    meta: dict[str, str] = {}
    if lines and lines[0].strip() == "---":
        for line in lines[1:]:
            if line.strip() == "---":
                break
            if ":" in line:
                k, v = line.split(":", 1)
                meta[k.strip()] = v.strip()
    return meta


def build_index() -> str:
    parts: list[str] = []
    for folder, heading in SECTIONS:
        folder_path = ROOT / folder
        if not folder_path.is_dir():
            continue
        files = sorted(folder_path.glob("*.md"))
        parts.append(f"### {heading}\n")
        for f in files:
            meta = parse_frontmatter(f)
            title = meta.get("title") or f.stem.replace("-", " ").title()
            rel = f.relative_to(ROOT).as_posix()
            date_str = meta.get("date", "")
            suffix = f" — `{date_str}`" if date_str else ""
            parts.append(f"- **[{title}]({rel})**{suffix}")
        parts.append("")
    return "\n".join(parts).strip()


def main() -> None:
    readme_text = README.read_text(encoding="utf-8")
    block = f"{START_MARKER}\n\n{build_index()}\n\n{END_MARKER}"
    pattern = re.compile(
        rf"{re.escape(START_MARKER)}.*?{re.escape(END_MARKER)}",
        re.DOTALL,
    )
    if pattern.search(readme_text):
        updated = pattern.sub(block, readme_text)
    else:
        updated = readme_text.rstrip() + "\n\n" + block + "\n"
    README.write_text(updated, encoding="utf-8")
    print("Updated README.md auto-index block.")


if __name__ == "__main__":
    main()
