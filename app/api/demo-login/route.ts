import { NextRequest, NextResponse } from 'next/server'
import { createClient } from '@/lib/supabase/server'
import { createAdminClient } from '@/lib/supabase/admin'

const DEMO_EMAIL = 'demo@batchburn.app'
// Same id as supabase/functions/reset-demo-batchburn.
const DEMO_USER_ID = '09fba5c4-c678-4b81-87a5-31b3cd2686fc'

// Returns null on success, or the reason the attempt failed.
async function signInDemo(): Promise<string | null> {
  const { data, error } = await createAdminClient().auth.admin.generateLink({
    type: 'magiclink',
    email: DEMO_EMAIL,
  })
  if (error) return `generateLink: ${error.message}`
  // Never sign a visitor in to any account but the read-only demo user.
  if (data.user.id !== DEMO_USER_ID) return 'generateLink: not the demo user'

  const supabase = await createClient()
  const { error: verifyError } = await supabase.auth.verifyOtp({
    token_hash: data.properties.hashed_token,
    type: 'email',
  })
  return verifyError ? `verifyOtp: ${verifyError.message}` : null
}

export async function POST(request: NextRequest) {
  // Stops another site from signing a visitor in to the demo account.
  if (request.headers.get('origin') !== request.nextUrl.origin) {
    return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
  }

  // A second demo sign-in landing between generate and verify replaces the
  // token, so one failure is worth a retry.
  for (let attempt = 1; attempt <= 2; attempt++) {
    const failure = await signInDemo()
    if (!failure) return NextResponse.json({ success: true })
    console.warn(`demo-login attempt ${attempt} failed: ${failure}`)
  }

  return NextResponse.json({ error: 'Demo unavailable' }, { status: 500 })
}
