# Jhumka Base: sign-in setup (about 15 minutes, once)

What you get: every person signs in with email + password. You (the owner) add emails; only added emails can create an account. First time, Jhumka sends a verification email: tap the link in it (or type the 6-digit code, if you switch the email to codes). Access lasts until you remove the email.

## 1. Create the Supabase project
1. Go to supabase.com, sign up (free), **New project**. Pick a region near India (Mumbai) and save the database password.
2. Open **SQL Editor > New query**, paste all of `supabase/setup.sql`, change the owner email on the line marked `<<< YOUR EMAIL` if needed, press **Run**.

## 2. Turn on the verification email
1. **Authentication > Providers > Email**: Enable email provider, keep **Confirm email ON**, minimum password length 8.
2. **Authentication > URL Configuration** (needed, or the email link opens the wrong address):
   - **Site URL**: `https://jhumkasore.github.io/jhumka.base/`
   - **Redirect URLs > Add URL**: `https://jhumkasore.github.io/jhumka.base/`
3. **Authentication > SMTP Settings**: set up custom SMTP so mail comes from "Jhumka" and goes to any address. Without it Supabase only sends a few emails an hour, and only to members of your Supabase team. Use any provider (Brevo, Resend, Gmail app password...). Sender name: `Jhumka`, sender email: your brand email.

No template changes are needed. Supabase's standard emails contain a **link**; tapping it opens Jhumka Base already verified (or on the New password screen for a reset).

Optional, codes instead of links: once custom SMTP is on, the **Authentication > Emails > Templates** editor unlocks. In **Confirm signup** and **Reset Password**, replace the body with:

       <h2>Your Jhumka security code</h2>
       <p>Enter this code in Jhumka Base:</p>
       <h1 style="letter-spacing:6px">{{ .Token }}</h1>
       <p>It expires in one hour. If this was not you, ignore this email.</p>

   and keep the code length at 6 under **Providers > Email**. The app accepts both, so either way works.

## 3. Connect the website
1. **Project Settings > API**: copy the **Project URL** and the **anon public** key (the anon key is meant to be public).
2. Open `config.js` in this folder, paste them between the quotes, save, and upload to GitHub with the rest.

## 4. First use
1. Open the site, tap **Create account**, enter your name, your owner email and a password, tap **Create account**, then open the email from Jhumka and tap the link (or type the code).
2. Profile > **People with access**: type an email, tap **Give access**. Tell that person to open the site and tap Create account.
3. To end someone's access: **Remove access** next to their email. They are signed out within a minute and cannot sign up again unless you add them again.

## The sign-in screen
It uses the app's own look (same colours, fonts and light/dark switch), and works on phones and desktop.
- **Sign in / Create account** switch at the top of the card.
- **Create account** shows 3 steps: Your details, Verify email, Ready. The name entered here fills in the person's profile.
- **Check your inbox**: tap the link in the email. If the link opens in another tab on the same device, the first tab carries on by itself when you come back to it. If the email has a 6-digit code instead, type it in the six boxes (paste and phone autofill work). "Send the email again" unlocks after 60 seconds.
- Used or expired links show "That email link has expired or was already used" on the sign-in screen.
- If someone created an account but never verified, signing in sends a fresh verification email.
- Only emails the owner added can create an account, and removed people are signed out within a minute.

## Notes
- Existing data on one device does not move to the cloud automatically. Use Profile > Backup to export before switching, then import after signing in.
- Staff can add and change entries; settings, roles and monthly targets are owner-only, enforced by the database. Which tabs each role sees is still set in the app.
- Forgot password: **Forgot password** on the sign-in screen emails a reset link; it opens the New password screen.
- Leave `config.js` empty to run without sign-in (data stays on the device).

## Customer order form (Orders page)

Open **Orders** from the bottom bar, then enter the Firebase API key, the admin email and password from your order form's Firebase project (`jhumka-orders`). New customer orders appear within 20 seconds. Each order gets its courier label (tracking ID) the moment it arrives. Review the orders, then tap **Review, then add all to Deliveries** to move them in one click. The "Auto-add" button, off by default, skips the review. The password is never saved. This needs the app hosted on your own site (such as GitHub Pages).

## Roles

- **Owner**: everything, including expenses and profit, and can add or remove people. You can make as many owners as you like.
- **Manager**: sales, stock, purchases, products, orders and customers. No expenses or profit.
- **Packing staff**: deliveries and stock.

## If sign-in shows "Load failed" or "Failed to fetch"
The page cannot reach Supabase. On the free plan a project **pauses after about 7 days without activity**, and then every sign-in fails like this on phone and computer. Open https://supabase.com/dashboard, choose the project and press **Restore project**. Wait a couple of minutes, then try again.
To keep it from pausing again, the repository has a small scheduled job (`.github/workflows/keep-supabase-awake.yml`) that pings the project twice a week. Check that it is enabled under the repository's **Actions** tab. If it still pauses, or you want it to never pause, use a paid Supabase plan.
Also check that `config.js` has the right Project URL and the publishable (anon) key from **Project Settings > API**.

## If "Give access" says "Could not find the function public.invite_member"
The database still has an older version of the setup. Open Supabase > **SQL Editor** > **New query**, paste the whole of `supabase/setup.sql`, press **Run**, and wait for "Success". Then refresh the app and add the email again. Running it twice is safe.

## Customer order form (built into Jhumka Base)
Open **Orders**: the "Customer order form" card shows the link (`https://jhumkasore.github.io/jhumka.base/?order#order`). Copy it or press Share and send it to any customer. They need no account. When they press Confirm, the order appears in Orders with its label already made. Review it, then add it to Deliveries (or turn on Auto-add).
This needs the latest `supabase/setup.sql` run once in the Supabase SQL Editor (it adds the `submit_web_order` function). The separate Firebase form repository is no longer needed.

## Order form says "not switched on yet" / 404 in the Supabase logs
The database does not have the order function. Run `supabase/order-form.sql` (short) or the whole `supabase/setup.sql` in the SQL Editor. To confirm, run `supabase/check.sql`: every row should say OK.

## More than one owner
Owners add other owners in **People with access**: type the email, choose **Owner**, press Give access. Each owner then creates their account with that email. Running setup.sql again never removes or downgrades an owner, and adding an existing owner again with a lower role does nothing to them. To lower someone, use the role menu next to their name.

## Start fresh (remove test data, keep barcodes)
Download a backup first (Profile > Backup). Then run `supabase/clear-business-data.sql` once in the SQL Editor. It deletes customers, sales, products, purchases, expenses, returns, collaborations, order-form orders, goals and the activity log, and keeps barcodes, people with access and settings. The app itself never adds demo data in the live version.

## Orders go to Deliveries by themselves
When a customer sends the form, the order shows in Orders and is added to Deliveries with its label right away, from whichever owner or manager device has the app open. Editing an order in Orders (tap the customer, Edit order details) also updates its Deliveries record and customer.

### Customers can order several products (important: run once)

The order form now has an **Add another product** button. To switch it on in your database, open Supabase, go to SQL Editor, paste everything from `supabase/order-form.sql`, and press Run. It is safe to run again and deletes nothing. Until you run it, an order with more than one product would save only the first product.

Each product becomes its own order line. Lines for the same customer and date go into one parcel with one label. The delivery charge (40 or 60) is added once.

### The form link

Always share the link from the Orders page. It ends in `?order#order`. The extra `#order` keeps the customer on the form even if an app (WhatsApp, Instagram) cuts off the first part of the link.
