'use client';

import { FormEvent, useEffect, useState } from 'react';
import Link from 'next/link';
import { createClient } from '@/lib/supabase/client';

export default function ResetPasswordPage() {
  const [ready, setReady] = useState(false);
  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    let active = true;
    createClient().auth.getSession().then(({ data, error }) => {
      if (!active) return;
      if (error || !data.session) setError('Sesi pemulihan tidak ditemukan atau sudah kedaluwarsa. Minta tautan pemulihan baru.');
      else setReady(true);
    });
    return () => { active = false; };
  }, []);

  async function submit(event: FormEvent) {
    event.preventDefault();
    setError('');
    setMessage('');
    if (password.length < 8) { setError('Password harus terdiri dari minimal 8 karakter.'); return; }
    if (password !== confirmPassword) { setError('Konfirmasi password tidak cocok.'); return; }
    setLoading(true);
    const { error } = await createClient().auth.updateUser({ password });
    if (error) setError(error.message);
    else {
      setMessage('Password berhasil diperbarui. Silakan masuk menggunakan password baru.');
      setReady(false);
    }
    setLoading(false);
  }

  return <main className="authPage"><section className="authCard"><div className="brand"><div className="brandMark">M</div><div><strong>MICRA</strong><span>Platform OS</span></div></div><div className="kicker">ACCOUNT RECOVERY</div><h1>Choose a new password.</h1>{ready ? <form onSubmit={submit}><label>New password<input type="password" minLength={8} required value={password} onChange={e=>setPassword(e.target.value)} /></label><label>Confirm new password<input type="password" minLength={8} required value={confirmPassword} onChange={e=>setConfirmPassword(e.target.value)} /></label>{error && <div className="formError">{error}</div>}<button className="primary authButton" disabled={loading}>{loading ? 'Updating…' : 'Update password'}</button></form> : <p>{message || error || 'Memeriksa sesi pemulihan…'}</p>}{message && <p role="status">{message}</p>}<p><Link href="/login">Back to sign in</Link></p></section></main>;
}
