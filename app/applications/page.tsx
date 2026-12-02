import Link from 'next/link';

const stages = [
  { number: '01', title: 'Application draft', detail: 'Applicant and proposed cluster information', state: 'available' },
  { number: '02', title: 'Submission', detail: 'Application snapshot and submission record', state: 'upcoming' },
  { number: '03', title: 'Basic eligibility review', detail: 'Configurable gate — criteria pending approval', state: 'guarded' },
  { number: '04', title: 'Admin decision', detail: 'Referral authorization after approved evaluation', state: 'guarded' },
  { number: '05', title: 'Engineer field survey', detail: 'WP-01 / CSE referral after authorized handoff', state: 'downstream' },
];

export default function ApplicationsPage() {
  return (
    <main className="simplePage applicationPage">
      <div className="pageTitle">
        <div>
          <div className="kicker">MODULE A · FARM ASSESSMENT & RETROFIT DEVELOPMENT</div>
          <h1>Retrofit applications</h1>
          <p>Application intake and controlled referral workflow.</p>
        </div>
        <Link className="primary" href="/">Back to control center</Link>
      </div>

      <section className="applicationNotice">
        <span className="noticeIcon">i</span>
        <div>
          <strong>Basic Retrofit Application Eligibility Gate — configuration pending</strong>
          <p>The component is available as a workflow control point. Eligibility indicators and PASS/FAIL rules have not been approved. Evaluation is disabled; no application can be automatically classified or referred to an Engineer by this gate.</p>
        </div>
      </section>

      <section className="applicationSection">
        <div className="sectionHeading">
          <div><span className="kicker">APPLICATION LIFECYCLE</span><h2>From application to field survey</h2></div>
          <span className="statusPill">Workflow shell</span>
        </div>
        <div className="applicationStages">
          {stages.map((stage) => (
            <article className={`applicationStage ${stage.state}`} key={stage.number}>
              <span className="stageNumber">{stage.number}</span>
              <div><h3>{stage.title}</h3><p>{stage.detail}</p></div>
              <span className="stageState">{stage.state === 'available' ? 'Intake scope' : stage.state === 'guarded' ? 'Guarded' : stage.state === 'downstream' ? 'Downstream' : 'Defined'}</span>
            </article>
          ))}
        </div>
      </section>

      <section className="applicationSection gateConfiguration">
        <div className="sectionHeading">
          <div><span className="kicker">CONFIGURABLE COMPONENT</span><h2>Basic eligibility gate</h2></div>
          <span className="statusPill pending">Evaluation disabled</span>
        </div>
        <div className="gateSummary">
          <div><span className="summaryLabel">Configuration status</span><strong>NOT_CONFIGURED</strong></div>
          <div><span className="summaryLabel">Ruleset version</span><strong>None approved</strong></div>
          <div><span className="summaryLabel">Evaluation mode</span><strong>DISABLED</strong></div>
        </div>
        <div className="emptyCriteria">
          <div className="emptyCriteriaMark">＋</div>
          <h3>No eligibility indicators configured</h3>
          <p>Indicator definitions, evidence requirements, thresholds, exceptions and decision transitions will be entered only after the separate eligibility decision is approved.</p>
          <span className="criteriaFootnote">No default criteria · No score · No PASS/FAIL · No automatic Engineer referral</span>
        </div>
      </section>

      <section className="applicationSection">
        <div className="sectionHeading">
          <div><span className="kicker">CONTROL BOUNDARY</span><h2>Referral safeguards</h2></div>
        </div>
        <ul className="safeguardList">
          <li>Application review remains independent from G-ENV, G-FIX and G-CONTRACT technical acceptance.</li>
          <li>Each application has its own review state; a pending application does not stop platform development or other applications.</li>
          <li>Engineer referral requires an approved and active ruleset, an evaluation tied to that version, and a recorded Admin authorization.</li>
          <li>Application, Farm, Cluster, Party and WP-01 records must use their canonical domain contracts; this page does not create parallel records.</li>
        </ul>
      </section>
      <footer className="applicationFooter"><span>MICRA Module A · Configurable gate shell v0.1</span><span>Criteria pending separate decision</span></footer>
    </main>
  );
}
