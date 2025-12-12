import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'
import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { create, getNumericDate } from "https://deno.land/x/djwt@v2.9/mod.ts"

const supabase = createClient(
  Deno.env.get('SUPABASE_URL') ?? '',
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
)

// Helper to import PEM key as CryptoKey
async function importServiceAccountKey(pem: string): Promise<CryptoKey> {
  // remove headers and newlines
  const pemHeader = "-----BEGIN PRIVATE KEY-----";
  const pemFooter = "-----END PRIVATE KEY-----";
  const pemContents = pem.substring(
    pem.indexOf(pemHeader) + pemHeader.length,
    pem.indexOf(pemFooter)
  ).replace(/\s/g, ""); // remove all whitespace

  // base64 decode
  const binaryDerString = atob(pemContents);
  const binaryDer = new Uint8Array(binaryDerString.length);
  for (let i = 0; i < binaryDerString.length; i++) {
    binaryDer[i] = binaryDerString.charCodeAt(i);
  }

  return await crypto.subtle.importKey(
    "pkcs8",
    binaryDer,
    {
      name: "RSASSA-PKCS1-v1_5",
      hash: "SHA-256",
    },
    true,
    ["sign"]
  );
}

async function getAccessToken(serviceAccount: any) {
  const iat = getNumericDate(0)
  const exp = getNumericDate(3600) // 1 hour

  // Import the key first
  const key = await importServiceAccountKey(serviceAccount.private_key)

  const jwt = await create(
    { alg: "RS256", typ: "JWT" },
    {
      iss: serviceAccount.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      exp,
      iat,
    },
    key // Pass the CryptoKey object, not the string
  )

  const resp = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: `grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=${jwt}`,
  })

  const json = await resp.json()
  return json.access_token
}

serve(async (req) => {
  try {
    // 1. Parse The Webhook Payload
    const payload = await req.json()
    const newEntry = payload.record // The inserted row from 'entries' table

    if (!newEntry) {
      return new Response('No record found', { status: 400 })
    }

    // 2. Get All FCM Tokens
    const { data: tokens, error } = await supabase
      .from('user_fcm_tokens')
      .select('fcm_token')

    if (error || !tokens || tokens.length === 0) {
      return new Response('No tokens found', { status: 200 })
    }

    // 3. Get Access Token
    let secretStr = Deno.env.get('FCM_SERVICE_ACCOUNT') ?? '{}'
    
    // DEBUG: Print the string to see what's wrong
    console.log("DEBUG: Secret Length:", secretStr.length)
    console.log("DEBUG: First 50 chars:", secretStr.substring(0, 50))
    console.log("DEBUG: Raw String:", secretStr) 

    // Sanitize: Remove surrounding single quotes if present (often added by CLI)
    if (secretStr.startsWith("'") && secretStr.endsWith("'")) {
      secretStr = secretStr.slice(1, -1)
    }
    
    // Attempt parse
    let serviceAccount;
    try {
       serviceAccount = JSON.parse(secretStr)
    } catch (e) {
       console.error("JSON Parse Error. String was:", secretStr)
       throw e
    }

    const accessToken = await getAccessToken(serviceAccount)

    if (!accessToken) {
      throw new Error("Failed to generate Access Token")
    }

    // 4. Send Notifications (Multicast Loop)
    const promises = tokens.map(async (t) => {
      const message = {
        message: {
          token: t.fcm_token,
          notification: {
            title: 'New Entry!',
            body: `${newEntry.customer_name} added`,
          },
          data: {
            entry_id: newEntry.id,
            click_action: 'FLUTTER_NOTIFICATION_CLICK',
          },
        },
      }

      await fetch(
        `https://fcm.googleapis.com/v1/projects/${serviceAccount.project_id}/messages:send`,
        {
          method: 'POST',
          headers: {
            'Authorization': `Bearer ${accessToken}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify(message),
        }
      )
    })

    await Promise.all(promises)

    return new Response(JSON.stringify({ success: true, count: tokens.length }), {
      headers: { 'Content-Type': 'application/json' },
    })

  } catch (error) {
    console.error(error)
    return new Response(JSON.stringify({ error: error.message }), { status: 500 })
  }
})
