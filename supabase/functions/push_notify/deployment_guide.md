# Deployment Instructions for Push Notifications

## 1. Get Firebase Service Account

1.  Go to [Firebase Console](https://console.firebase.google.com/).
2.  Project Settings -> **Service accounts**.
3.  Click **Generate new private key**.
4.  Open the downloaded JSON file and copy its ENTIRE content.
5.  Minify it to a single line (remove newlines) if possible.

## 2. Set Secret in Supabase

Run this command in your terminal (using generic `supabase` CLI):
(Replace `<JSON_CONTENT>` with the text you copied)

```bash
supabase secrets set FCM_SERVICE_ACCOUNT='<JSON_CONTENT>'
```

## 3. Deploy Function

```bash
supabase functions deploy push_notify --no-verify-jwt
```

_Note: `--no-verify-jwt` allows the Database Webhook to call it without a user session._

## 4. Create Database Webhook

1.  Go to Supabase Dashboard -> **Database** -> **Webhooks**.
2.  **Create a new webhook**.
3.  Name: `notify-on-new-entry`.
4.  Table: `entries`.
5.  Events: `INSERT`.
6.  Type: `HTTP Request`.
7.  URL: `https://<YOUR_REF>.supabase.co/functions/v1/push_notify`
    _(Find this URL in the "Edge Functions" tab after deploying)_.
8.  Method: `POST`.
9.  HTTP Headers:
    - `Authorization`: `Bearer <YOUR_ANON_KEY>` (or service role key).
    - (Actually, if you used `--no-verify-jwt`, you might not need the header, but it's safe to send).
10. **Confirm**.

Now, when a row is inserted, Supabase triggers this function -> Function gets Tokens -> Function tells Google -> Phone Beeps!
