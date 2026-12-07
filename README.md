# Resemblanced: setup after uploading to GitHub

## Database (Supabase > SQL Editor)
Run in order, each once: setup2, setup4, setup5 (already done), then `sql/setup6.sql`, then `sql/setup7.sql`.
setup7 needs the `pg_net` extension (it enables it for you; if it errors, turn it on in Database > Extensions).

## Edge functions
Re-deploy `crypto-create` (updated). `crypto-ipn` is unchanged.

## Files
Keep your existing `config.js`. `theme.js`, `song.mp3`, `pfp.png` are no longer used.

## Discord notifications
1. In your Discord server: Server Settings > Integrations > Webhooks > New Webhook > pick a channel > Copy Webhook URL.
2. Open `/admin` > "Payments & Discord", paste it in "Discord webhook URL", press "Save & send Discord test".
3. You then get a message for: new order, receipt uploaded (needs review), order paid, order rejected.
The webhook URL is stored in a private table that only admins can read. Never put it in a page or in GitHub.
Optional: paste your server invite (https://discord.gg/...) and a "Join our Discord server" link appears in the footer and contact section.

## Card (Visa / Mastercard)
Manual method, like Baridi Mob: the buyer pays through YOUR instructions/link, then uploads the receipt and you approve.
Set the text and optional payment link in `/admin` > "Payments & Discord", then tick "Card" on each product.
The site never asks for or stores card numbers.

## SEO / links
1. Put your domain in a file named `CNAME` (only the domain, e.g. `example.com`), or set the repo variable SITE_URL.
2. GitHub > Actions > "Build product pages" > Run workflow (once). It creates /product/<name>/ pages, sitemap.xml and robots.txt
   and replaces https://YOUR-DOMAIN.com in the pages. It refreshes every 6 hours.
3. Submit `https://your-domain/sitemap.xml` in Google Search Console and Bing Webmaster Tools.

## Editing the header/footer
Edit `tools/header.html` or `tools/footer.html`, run `python3 tools/inject.py`, then copy `product.html` over `404.html`.
