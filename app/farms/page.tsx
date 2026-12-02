import { createClient } from '@/lib/supabase/server';
import Link from 'next/link';
import FarmCreateForm from './farm-create-form';

export default async function FarmsPage() {
  const supabase = await createClient();
  const { data: farms, error } = await supabase
    .from('farms')
    .select('id,farm_code,name,location,area_ha,status,baseline_score,risk_class,created_at')
    .order('created_at', { ascending: false });

  return (
    <main className="registryPage">
      <div className="registryTop">
        <div><div className="kicker">MODULE A · FARM ASSESSMENT</div><h1>Farm registry</h1><p>Register and manage farms before starting an assessment.</p></div>
        <Link className="registryBack" href="/">Back to dashboard</Link>
      </div>

      <FarmCreateForm />

      <section className="registryList">
        <div className="registryListHeading"><div><h2>Registered farms</h2><p>{farms?.length ?? 0} farm records</p></div><span className="registrySource">SUPABASE REGISTRY</span></div>
        {error ? <div className="registryError" role="alert">Unable to load farms: {error.message}</div> : (
          <div className="registryTableWrap">
            <table className="registryTable">
              <thead><tr><th>Farm</th><th>Location</th><th>Area</th><th>Status</th><th>Baseline</th><th>Risk</th></tr></thead>
              <tbody>
                {farms?.map(farm => (
                  <tr key={farm.id}>
                    <td><strong>{farm.name}</strong><small>{farm.farm_code}</small></td>
                    <td>{farm.location || '—'}</td>
                    <td>{farm.area_ha == null ? '—' : `${farm.area_ha} ha`}</td>
                    <td><span className="registryStatus">{farm.status}</span></td>
                    <td>{farm.baseline_score == null ? '—' : `${farm.baseline_score}/100`}</td>
                    <td>{farm.risk_class || '—'}</td>
                  </tr>
                ))}
                {!farms?.length && <tr><td colSpan={6} className="registryEmpty">No farms registered yet. Use the form above to add the first farm.</td></tr>}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </main>
  );
}
