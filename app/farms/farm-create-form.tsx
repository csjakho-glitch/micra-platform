'use client';

import { FormEvent, useState } from 'react';
import { useRouter } from 'next/navigation';
import { createClient } from '@/lib/supabase/client';

export default function FarmCreateForm() {
  const router = useRouter();
  const [farmCode, setFarmCode] = useState('');
  const [name, setName] = useState('');
  const [location, setLocation] = useState('');
  const [area, setArea] = useState('');
  const [latitude, setLatitude] = useState('');
  const [longitude, setLongitude] = useState('');
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError('');
    const areaValue = Number(area);
    const latValue = latitude === '' ? null : Number(latitude);
    const lonValue = longitude === '' ? null : Number(longitude);

    if (!farmCode.trim() || !name.trim() || !location.trim()) {
      setError('Farm code, farm name, and location are required.');
      return;
    }
    if (!Number.isFinite(areaValue) || areaValue <= 0) {
      setError('Farm area must be greater than zero hectares.');
      return;
    }
    if (latValue !== null && (!Number.isFinite(latValue) || latValue < -90 || latValue > 90)) {
      setError('Latitude must be between -90 and 90.');
      return;
    }
    if (lonValue !== null && (!Number.isFinite(lonValue) || lonValue < -180 || lonValue > 180)) {
      setError('Longitude must be between -180 and 180.');
      return;
    }

    setSaving(true);
    const supabase = createClient();
    const { data: { user }, error: authError } = await supabase.auth.getUser();
    if (authError || !user) {
      setError('Your session has expired. Please sign in again.');
      setSaving(false);
      return;
    }

    const { error: insertError } = await supabase.from('farms').insert({
      farm_code: farmCode.trim().toUpperCase(),
      name: name.trim(),
      location: location.trim(),
      area_ha: areaValue,
      latitude: latValue,
      longitude: lonValue,
      created_by: user.id,
    });

    if (insertError) {
      setError(insertError.code === '23505' ? 'This farm code is already in use.' : insertError.message);
      setSaving(false);
      return;
    }

    setFarmCode('');
    setName('');
    setLocation('');
    setArea('');
    setLatitude('');
    setLongitude('');
    setSaving(false);
    router.refresh();
  }

  return (
    <form className="registryForm" onSubmit={submit}>
      <div className="registryFormHeading">
        <div><h2>Register a farm</h2><p>Add a farm to the MICRA registry.</p></div>
        <span className="registryStep">STEP 1 · FARM PROFILE</span>
      </div>
      <div className="registryFields">
        <label>Farm code<input value={farmCode} onChange={e => setFarmCode(e.target.value)} placeholder="e.g. MCR-LSM-001" required maxLength={40} /></label>
        <label>Farm name<input value={name} onChange={e => setName(e.target.value)} placeholder="Farm or pond group name" required maxLength={160} /></label>
        <label className="registryWide">Location<input value={location} onChange={e => setLocation(e.target.value)} placeholder="Village, district, city" required maxLength={240} /></label>
        <label>Farm area (hectares)<input type="number" min="0.01" step="0.01" value={area} onChange={e => setArea(e.target.value)} placeholder="e.g. 2.5" required /></label>
        <div className="registryFieldNote">GPS coordinates are optional and can be added now or during the field survey.</div>
        <label>Latitude<input type="number" min="-90" max="90" step="any" value={latitude} onChange={e => setLatitude(e.target.value)} placeholder="e.g. 5.18" /></label>
        <label>Longitude<input type="number" min="-180" max="180" step="any" value={longitude} onChange={e => setLongitude(e.target.value)} placeholder="e.g. 97.14" /></label>
      </div>
      {error && <div className="registryError" role="alert">{error}</div>}
      <div className="registryFormFooter"><span>Farm records are subject to your MICRA account permissions.</span><button className="primary" type="submit" disabled={saving}>{saving ? 'Saving…' : 'Save farm'}</button></div>
    </form>
  );
}
