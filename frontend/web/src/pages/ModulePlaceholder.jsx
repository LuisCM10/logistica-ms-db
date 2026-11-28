export default function ModulePlaceholder({ title, description, Icon }) {
  return (
    <section className="module-placeholder panel">
      <div className="metric-icon metric-icon--blue"><Icon size={24} aria-hidden="true" /></div>
      <h1>{title}</h1>
      <p>{description}</p>
    </section>
  );
}
