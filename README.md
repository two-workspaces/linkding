# Deploy and Host linkding on Railway

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/deploy/linkding-server?referralCode=sLjDXb&utm_medium=integration&utm_source=button&utm_campaign=linkding-server)

[linkding](https://github.com/sissbruecker/linkding) is a fast, minimal, self-hosted bookmark manager: save links with tags and notes, find them again with full-text search and filters, keep a reading list of unread links, share bookmarks with other users or publicly, and add pages from any browser with the official Firefox and Chrome extensions or a bookmarklet. It imports and exports the standard browser bookmark file, attaches uploaded files to bookmarks, and has a REST API used by mobile apps and scripts. This template runs the official linkding 1.47.0 image on Railway with its database on a persistent volume and an admin account created from your variables.

## About Hosting linkding

Deploy, wait for the green check, and open the Railway domain. Sign in as `admin` with the generated `LD_SUPERUSER_PASSWORD`, which is on the service's Variables tab.

**The admin account is made once.** On the first boot linkding creates `LD_SUPERUSER_NAME` with `LD_SUPERUSER_PASSWORD`. After that the variables are not read again for the password: change it in linkding (Settings > General > Change password). The first boot refuses to start with an empty name or a password under 12 characters, and shows a page saying so, so a fresh install never ends up with an account nobody can sign in to.

**No public sign-up.** linkding has no registration page. Add more users in the admin panel at `/admin` (Users > Add user); each user gets their own bookmarks. Sharing is off until a user turns it on in their settings, and public sharing (an anonymous page and feed of shared bookmarks) is a separate switch, also off.

**Browser extension and apps.** Install the linkding extension for Firefox or Chrome, then create an API token in Settings > Integrations and enter your Railway URL and the token. The same token works for the REST API (`Authorization: Token …`) and the third-party mobile apps.

**Your data lives on the volume at `/etc/linkding/data`:** the SQLite database, uploaded files, favicons and preview images, and the secret key. Redeploys, restarts and upgrades keep them. Back them up with Railway's volume backups, or export your bookmarks as an HTML file in Settings > General.

**Custom domain.** Add it in the service's Networking settings; nothing else to change. Sign-in and forms work on the Railway domain and a custom domain alike.

**Page archiving.** This template uses linkding's standard image, so it does not make HTML snapshots of saved pages: that needs the "plus" image, which runs a headless Chromium for every snapshot and does not fit the 0.5 GB of Railway's Free plan. Uploading a file (a PDF, a saved page) to a bookmark works, and the Internet Archive integration (Settings > General) asks the Wayback Machine to keep a snapshot of every page you save.

## Common Use Cases

- A private, searchable home for links instead of browser bookmarks spread over devices
- A reading list: save now, mark as read later
- A shared link collection for a family or small team, each with their own account
- Publishing a public, tagged list of resources with an RSS feed
- Saving links from scripts, Shortcuts or a phone through the REST API

## Dependencies for linkding Hosting

- None. One service with one volume; the database is SQLite on the volume.

### Deployment Dependencies

- [linkding on GitHub](https://github.com/sissbruecker/linkding)
- [linkding documentation](https://linkding.link)
- [Browser extension (Firefox and Chrome)](https://linkding.link/browser-extension/)
- [Template source](https://github.com/two-workspaces/linkding)

### Implementation Details

- **Image:** upstream's `sissbruecker/linkding:1.47.0` (Debian, Python 3.13, uWSGI), pinned, plus a small entrypoint. Upstream's own startup script still runs: secret key, database migrations, the initial admin, background tasks, then the web server.
- **HTTPS behind Railway:** Railway ends TLS at its edge, so the template tells Django to trust the `X-Forwarded-Proto` header Railway sends. That makes linkding's CSRF check pass on any domain without `LD_CSRF_TRUSTED_ORIGINS`, and its session and CSRF cookies Secure. Set `LD_SECURE_COOKIES=false` only if you reach linkding over plain http.
- **Background tasks** (titles and descriptions of new links, favicons, preview images) run in the same container. Loading those makes requests from Railway's network to the sites you bookmark; addresses on private networks are refused unless you list them in `LD_ALLOWED_INTERNAL_HOSTS`.
- **Never crash-looping:** if linkding stops during startup, a variable holds a value its settings can't load (for example `LD_DB_OPTIONS` that isn't JSON), or the first-boot admin variables are missing, the service answers with a page saying what to fix and the deploy logs have the details, instead of restarting in a loop.
- **Memory:** measured on Railway, linkding uses about 0.15–0.2 GB at rest and 0.25 GB at most under steady load (5,000 page views, searches and API saves in two minutes), so it fits the 0.5 GB of Railway's Free plan. Below 200 MB the service shows a page that says to raise the limit.
- **Saving from several clients at once:** SQLite transactions take their write lock up front and wait up to 20 seconds for it, so parallel saves (the extension, an API script and the background tasks) queue instead of failing with "database is locked". Every response says `Connection: close`, which keeps Railway's proxy from reusing a connection the web server has just closed.
- **Healthcheck:** `/health`.
- **More options:** every linkding setting is an environment variable (OIDC single sign-on, auth proxy, favicon provider, request limits); see the [options page](https://linkding.link/options/).
- **Upgrades:** the template pins a linkding release. New releases are tested and pushed to the template's repository, and Railway offers them to your deploys as an update; migrations run on boot.

## Why Deploy linkding on Railway?

Railway is a singular platform to deploy your infrastructure stack. Railway will host your infrastructure so you don't have to deal with configuration, while allowing you to vertically and horizontally scale it.

By deploying linkding on Railway, you are one step closer to supporting a complete full-stack application with minimal burden. Host your servers, databases, AI agents, and more on Railway.

---

This is an independent community template, not affiliated with or endorsed by the linkding project. linkding is MIT-licensed; the template's own files are MIT too.
