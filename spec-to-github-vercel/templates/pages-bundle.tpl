===FILE: pages/index.js===
import fs from 'fs'
import path from 'path'

export async function getServerSideProps() {
  const htmlPath = path.join(process.cwd(), 'public', 'spec.html')
  if (fs.existsSync(htmlPath)) {
    return {
      redirect: { destination: '/spec.html', permanent: false },
    }
  }
  const mdPath = path.join(process.cwd(), 'docs', 'spec.md')
  let raw = ''
  try {
    raw = fs.readFileSync(mdPath, 'utf8')
  } catch (e) {
    raw = '# ${CLIENT_SLUG} spec\n\nNo spec content yet.'
  }
  return { props: { raw } }
}

export default function Home({ raw }) {
  return (
    <main style={{ maxWidth: 760, margin: '40px auto', padding: '0 16px', fontFamily: 'system-ui, -apple-system, sans-serif', lineHeight: 1.55, color: '#131315' }}>
      <pre style={{ whiteSpace: 'pre-wrap', fontFamily: 'inherit' }}>{raw}</pre>
    </main>
  )
}
===FILE: pages/login.js===
import { useState } from 'react'

export default function Login() {
  const [pw, setPw] = useState('')
  const [err, setErr] = useState('')

  async function submit(e) {
    e.preventDefault()
    setErr('')
    const res = await fetch('/api/auth', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ password: pw }),
    })
    if (res.ok) {
      window.location.href = '/'
    } else {
      setErr('Wrong password.')
    }
  }

  return (
    <main style={{ maxWidth: 360, margin: '120px auto', padding: '0 16px', fontFamily: 'system-ui, -apple-system, sans-serif', color: '#131315' }}>
      <h1 style={{ fontSize: 22, marginBottom: 20 }}>${CLIENT_SLUG} spec</h1>
      <form onSubmit={submit}>
        <input
          type="password"
          value={pw}
          onChange={(e) => setPw(e.target.value)}
          placeholder="password"
          autoFocus
          style={{ width: '100%', padding: '10px 12px', fontSize: 14, border: '1px solid #909DA3', borderRadius: 8, marginBottom: 12, boxSizing: 'border-box' }}
        />
        <button
          type="submit"
          style={{ width: '100%', padding: '10px 12px', fontSize: 14, background: '#ff70db', color: '#131315', border: 0, borderRadius: 8, cursor: 'pointer', fontWeight: 600 }}
        >
          Enter
        </button>
        {err && <p style={{ color: '#F35F36', marginTop: 12, fontSize: 13 }}>{err}</p>}
      </form>
    </main>
  )
}
===FILE: pages/api/auth.js===
export default function handler(req, res) {
  if (req.method !== 'POST') {
    res.status(405).json({ error: 'method not allowed' })
    return
  }
  const { password } = req.body || {}
  if (typeof password !== 'string' || password !== process.env.SITE_PASSWORD) {
    res.status(401).json({ error: 'bad password' })
    return
  }
  const thirtyDays = 60 * 60 * 24 * 30
  res.setHeader(
    'Set-Cookie',
    `auth=${password}; Path=/; Max-Age=${thirtyDays}; HttpOnly; Secure; SameSite=Lax`
  )
  res.status(200).json({ ok: true })
}
