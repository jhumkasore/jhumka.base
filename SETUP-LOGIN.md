# Jhumka Base: sign-in setup (about 15 minutes, once)

What you get: every person signs in with email + password. You (the owner) add emails; only added emails can create an account. First time, Jhumka emails a 6-digit security code. Access lasts until you remove the email.

## 1. Create the Supabase project
1. Go to supabase.com, sign up (free), **New project**. Pick a region near India (Mumbai) and save the database password.
2. Open **SQL Editor > New query**, paste all of `supabase/setup.sql`, change the owner email on the line marked `<<< YOUR EMAIL` if needed, press **Run**.

## 2. Turn on the security code email
1. **Authentication > Providers > Email**: Enable email provider, keep **Confirm email ON**, minimum password length 8. Keep OTP length 6.
2. **Authentication > Emails > Templates**. In **Confirm signup**, **Reset Password** and **Magic Link**, replace the body with:

       <h2>Your Jhumka security code</h2>
       <p>Enter this code in Jhumka Base:</p>
       <h1 style="letter-spacing:6px">{{ .Token }}</h1>
       <p>It expires in one hour. If this was not you, ignore this email.</p>

   Set the subject to `Your Jhumka security code`. The body must contain `{{ .Token }}` (the code), not a link.
3. **Authentication > SMTP Settings**: enable custom SMTP so mail comes from "Jhumka" and is not rate-limited to 2 per hour. Use any provider (Brevo, Resend, Gmail app password...). Sender name: `Jhumka`, sender email: your brand email.
4. **Authentication > URL Configuration**: set Site URL to your website address (the GitHub Pages link).

## 3. Connect the website
1. **Project Settings > API**: copy the **Project URL** and the **anon public** key (the anon key is meant to be public).
2. Open `config.js` in this folder, paste them between the quotes, save, and upload to GitHub with the rest.

## 4. First use
1. Open the site, tap **First time here? Create account**, use your owner email, choose a password, enter the code from your email.
2. Profile > **People with access**: type an email, choose what they can do, tap **Give access**. Tell that person to open the site and tap Create account.
   - **Owner**: everything, including expenses and profit, and can add or remove people. You can make as many owners as you like.
   - **Manager**: sales, stock, purchases, products, orders and customers. No expenses or profit.
   - **Packing staff**: orders and stock.
   Change anyone's level later from the dropdown next to their email. You cannot change or remove your own access.
3. To end someone's access: **Remove access** next to their email. They are signed out within a minute and cannot sign up again unless you add them again.

## Updating an existing setup
If you already ran an older `supabase/setup.sql`, run the new one again in the SQL Editor. It is safe to run twice and keeps your data.

## Notes
- Existing data on one device does not move to the cloud automatically. Use Profile > Backup to export before switching, then import after signing in.
- Expenses, settings and monthly targets are owner-only, enforced by the database. Which tabs Manager and Packing staff see is set in the app.
- Forgot password: **Forgot password** on the sign-in screen sends a new code.
- Leave `config.js` empty to run without sign-in (data stays on the device).

## Customer order form (Orders page)

Open **Orders** from the + menu, then enter the Firebase API key, the admin email and password from your order form's Firebase project (`jhumka-orders`). New customer orders then appear within 20 seconds. Each order gets its courier label (tracking ID) the moment it arrives. Review the orders, then tap **Review, then add all to Deliveries** to move them in one click. (The "Auto-add" button, off by default, skips the review.) The password is never saved. This needs the app to be hosted on your own site (such as GitHub Pages), not inside Claude.
