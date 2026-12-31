import { GROUPS, needsText, PERMISSIONS, PHRASES, type Group } from "@/lib/features";
import { ParkPiece, Piece, ShortcutList } from "./FeaturePieces";
import { inline } from "./Prose";

const JUMP = [...GROUPS.map((g) => [g.id, g.title]), ["permissions", "Permissions"], ["shortcuts", "Shortcuts"], ["phrases", "Quick add phrases"]];

/** Groups with a live piece beside them, drawn in FeaturePieces.tsx. */
const LIVE = ["capture", "today", "agents", "privacy", "focus"];

/** Every feature by the moment it helps, then all the keys. The words come from lib/features.ts. */
export function Features() {
  return (
    <div className="features">
      <nav aria-label="On this page">
        {JUMP.map(([id, title]) => <a key={id} href={`#${id}`}>{title}</a>)}
      </nav>
      {GROUPS.map((g) => <Section key={g.id} group={g} />)}
      <section id="permissions" aria-labelledby="permissions-title">
        <h2 id="permissions-title">Permissions</h2>
        <p className="feature-note">None is needed to start. macOS asks for each one on its own.</p>
        <dl className="feature-list">
          {Object.entries(PERMISSIONS).map(([name, why]) => (
            <div key={name}><dt>{name}</dt><dd>{why[0].toUpperCase() + why.slice(1)}.</dd></div>
          ))}
        </dl>
      </section>
      <section id="shortcuts" aria-labelledby="shortcuts-title">
        <h2 id="shortcuts-title">Shortcuts</h2>
        <p className="feature-note"><span className="with-keys">Press one, and it lights up here. </span>The keys that open the panel and the keys that park text can be changed or turned off in settings.</p>
        <ShortcutList />
      </section>
      <section id="phrases" aria-labelledby="phrases-title">
        <h2 id="phrases-title">Quick add phrases</h2>
        <p className="feature-note">Type them in the task field, or in the Reminders list on your phone. The day goes at the end of the line.</p>
        <dl className="keylist phrases">
          {PHRASES.map((p) => (
            <div key={p.get}>
              <dt>{p.type.map((t) => <code key={t}>{t}</code>)}</dt>
              <dd>{p.get}</dd>
            </div>
          ))}
        </dl>
      </section>
    </div>
  );
}

function Section({ group: g }: { group: Group }) {
  const piece = LIVE.includes(g.id);
  return (
    <section id={g.id} aria-labelledby={`${g.id}-title`} data-piece={piece || undefined}>
      <h2 id={`${g.id}-title`}>{g.title}</h2>
      {g.id === "park" && <div className="mt-8 mb-14"><ParkPiece /></div>}
      <dl className="feature-list">
        {g.features.map((f) => (
          <div key={f.name}>
            <dt>{f.name}</dt>
            <dd>
              {inline(f.text)}
              {f.needs && <small>{needsText(f.needs)}</small>}
            </dd>
          </div>
        ))}
      </dl>
      {piece && <div className="feature-piece"><Piece id={g.id} /></div>}
    </section>
  );
}
