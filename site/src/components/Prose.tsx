import Link from "next/link";
import { Fragment } from "react";

/**
 * Draws the small part of Markdown the pages in content/ use: headings, paragraphs, lists, tables, code and images.
 * Links, `code` and **bold** work inside a line. Anything else shows as plain text.
 */
export function Prose({ md }: { md: string }) {
  return (
    <div className="prose">
      {md.split(/\n{2,}/).map((block, i) => (
        <Block key={i} text={block.trim()} />
      ))}
    </div>
  );
}

function Block({ text }: { text: string }) {
  const lines = text.split("\n");
  const first = lines[0];
  if (first.startsWith("### ")) return <h3 id={slug(first.slice(4))}>{inline(first.slice(4))}</h3>;
  if (first.startsWith("## ")) return <h2 id={slug(first.slice(3))}>{inline(first.slice(3))}</h2>;
  if (first.startsWith("```")) return <pre className="no-scrollbar" tabIndex={0}><code>{lines.slice(1, -1).join("\n")}</code></pre>;
  if (first.startsWith("|")) return <Table lines={lines} />;
  if (first.startsWith("- ")) return <ul>{lines.map((l) => <li key={l}>{inline(l.slice(2))}</li>)}</ul>;
  if (/^\d+\. /.test(first)) return <ol>{lines.map((l) => <li key={l}>{inline(l.replace(/^\d+\. /, ""))}</li>)}</ol>;
  const image = /^!\[(.+)\]\((.+)\)$/.exec(text);
  // eslint-disable-next-line @next/next/no-img-element
  if (image) return <img src={image[2]} alt={image[1]} {...SIZES[image[2]]} />;
  return <p>{inline(text)}</p>;
}

/** Real sizes, so the page does not jump while they load. */
const SIZES: Record<string, { width: number; height: number }> = {
  "/shots/evening.webp": { width: 720, height: 530 },
  "/shots/quota.webp": { width: 720, height: 424 },
};

/** On a phone every row becomes a small list, with the column name in front of each value. The roles keep it a table for screen readers. */
function Table({ lines }: { lines: string[] }) {
  const cells = (l: string) => l.replace(/^\| | \|$/g, "").split(" | ");
  const [head, , ...rows] = lines;
  const names = cells(head);
  return (
    <table role="table">
      <thead role="rowgroup">
        <tr role="row">{names.map((c) => <th key={c} role="columnheader" scope="col">{c}</th>)}</tr>
      </thead>
      <tbody role="rowgroup">
        {rows.map((r) => (
          <tr key={r} role="row">
            {cells(r).map((c, i) => i === 0
              ? <th key={i} role="rowheader" scope="row">{inline(c)}</th>
              : <td key={i} role="cell" data-label={names[i]}><span>{inline(c)}</span></td>)}
          </tr>
        ))}
      </tbody>
    </table>
  );
}

export function inline(text: string): React.ReactNode {
  return text.split(/(\[[^\]]+\]\([^)]+\)|`[^`]+`|\*\*[^*]+\*\*)/).map((part, i) => {
    const link = /^\[(.+)\]\((.+)\)$/.exec(part);
    if (link) return link[2].startsWith("/") ? <Link key={i} href={link[2]}>{link[1]}</Link> : <a key={i} href={link[2]} target="_blank" rel="noopener noreferrer">{link[1]}</a>;
    if (part.startsWith("`")) return <code key={i}>{part.slice(1, -1)}</code>;
    if (part.startsWith("**")) return <strong key={i}>{part.slice(2, -2)}</strong>;
    return <Fragment key={i}>{part}</Fragment>;
  });
}

const slug = (text: string) => text.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
