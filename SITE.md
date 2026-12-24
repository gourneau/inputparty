# The website

The site is `docs/index.html` and `docs/assets/`: plain HTML, CSS and JavaScript, with nothing to build. GitHub Pages publishes the `docs` folder from the `main` branch, so a push to `main` updates it in a minute or two.

It's at <https://gourneau.github.io/inputparty/>.

To look at it on your Mac before pushing: `python3 -m http.server --directory docs`, then open <http://localhost:8000>.

## Connect inputparty.app

Do these in order. Telling GitHub first means nobody else can claim the domain in between.

1. **Buy `inputparty.app`** from any registrar.
2. **Tell GitHub.** In the [Pages settings](https://github.com/gourneau/inputparty/settings/pages), under *Custom domain*, type `inputparty.app` and click *Save*. GitHub adds a file called `docs/CNAME` to the repo, so run `git pull` before your next change.
3. **Point the domain at GitHub.** Where you bought it, open the DNS settings. Remove any "parked page" or forwarding records for `@` and `www`, then add these:

   | Type | Name | Value |
   |---|---|---|
   | A | @ | 185.199.108.153 |
   | A | @ | 185.199.109.153 |
   | A | @ | 185.199.110.153 |
   | A | @ | 185.199.111.153 |
   | AAAA | @ | 2606:50c0:8000::153 |
   | AAAA | @ | 2606:50c0:8001::153 |
   | AAAA | @ | 2606:50c0:8002::153 |
   | AAAA | @ | 2606:50c0:8003::153 |
   | CNAME | www | gourneau.github.io |

   On Cloudflare, set each one to *DNS only* (the gray cloud), or GitHub can't make the certificate.
4. **Wait, then turn on HTTPS.** Back in the Pages settings, tick *Enforce HTTPS* once GitHub allows it. That can take from a few minutes to a day. Browsers only open `.app` addresses over HTTPS, so the site won't load at the new address until then. The old address works until step 2, and forwards to the new one after it.
5. **Update the addresses in the page.** In `docs/index.html`, change `https://gourneau.github.io/inputparty/` to `https://inputparty.app/` (the `canonical`, `og:url` and `og:image` lines), and change the website link on the repo's front page.

To check the DNS: `dig +short inputparty.app` should print the four 185.199 numbers.

## The picture shown when the site is shared

It's `docs/assets/share.jpg`. To change it, edit `docs/assets/card.html`, open it in a 1200 by 630 window, and save a picture of it.
