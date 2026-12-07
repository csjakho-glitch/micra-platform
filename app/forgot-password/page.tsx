'use client';

import { FormEvent, useState } from 'react';
import Link from 'next/link';
import { createClient } from '@/lib/supabase/client';

export default function ForgotPasswordPage() {
  const [email, setEmail] = useState('');
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);

  async function submit(event: FormEvent) {
    event.preventDefault();
    setLoading(true);
    setMessage('');
    setError('');
    const redirectTo = `${window.location.origin}/auth/callback?next=/reset-password`;
    const { error } = await createClient().auth.resetPasswordForEmail(email, { redirectTo });
    if (error) setError('Permintaan pemulihan tidak dapat dikirim. Silakan coba lagi.');
    else setMessage('Jika alamat email terdaftar, tautan pemulihan akan dikirim. Periksa kotak masuk dan folder spam.');
    setLoading(false);
  }

  return <main className="authPage"><section className="authCard"><div className="brand"><div className="brandMark">M</div><div><strong>MICRA</strong><span>Platform OS</span></div></div><div className="kicker">ACCOUNT RECOVERY</div><h1>Reset your password.</h1><p>Masukkan email akun MICRA untuk menerima tautan pemulihan.</p><form onSubmit={submit}><label>Email<input type="email" required value={email} onChange={e=>setEmail(e.target.value)} /></label>{error && <div className="formError">{error}</div>}{message && <p role="status">{message}</p>}<button className="primary authButton" disabled={loading}>{loading ? 'Sending…' : 'Send recovery email'}</button></form><p><Link href="/login">Back to sign in</Link></p></section></main>;
}
