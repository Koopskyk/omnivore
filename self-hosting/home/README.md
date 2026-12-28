# Omnivore at home, on Proxmox

This installs Omnivore from this repository in its own virtual machine (VM). Your router needs no open ports. Omnivore can
reach the internet to fetch articles, but not your other machines.

You choose how to reach it in step 3. For use at home only, take [3C](#3c-only-at-home). To also reach it away from home:

| | Tailscale | Cloudflare |
|---|---|---|
| What it is | A private network between your own devices | Your own web address, with Cloudflare's login in front of Omnivore's |
| Who can see the login page | Only your devices | Cloudflare's login: anyone. Omnivore's: only people you allow |
| On each phone or computer | Tailscale app, which takes the phone's one VPN place | Nothing to install |
| Second person | Gets their own Tailscale login (up to 6 people for free) | Add their email address |
| Cost | Free | The domain name, roughly $10 a year. The login is free, but needs a payment method on file |
| Who can read the traffic | Only your devices | Cloudflare technically can |
| Browser extension | Works | Works while that browser is signed in at Cloudflare |
| [Omnivore's own Android app](https://github.com/omnivore-app/omnivore/releases) | Works | Doesn't work: it can't get past Cloudflare's login |

You can switch later. Commands in a grey box go in the VM, unless the step says otherwise. Do the steps in order.

## 1. Create the VM

A separate VM is safer than your existing Docker container. Omnivore opens web pages with a real browser, and a VM keeps
that further away from Proxmox than an LXC does. Proxmox also
[recommends a VM for Docker](https://gitea.basealt.ru/Proxmox/pve-docs/src/commit/b9495945a1205b3421a0d0ed59e3fc9b10a7d41f/pct.adoc).

In Proxmox, choose **Create VM** with:

| Setting | Value |
|---|---|
| System | Debian 13, without a desktop, with "SSH server" ticked |
| Name | `omnivore` |
| Processor | 2 cores or more, type `host` |
| Memory | 4 GB |
| Disk | 32 GB |
| Options | Start at boot: yes |

Already have a VM with Docker and nothing else in it? Then you can use that one, if it has this much memory and disk.

If the installer lets you leave the root password empty, do that. Your own user then gets `sudo`.

## 2. Install the basics

```bash
sudo apt update && sudo apt install -y git curl cron unattended-upgrades
sudo dpkg-reconfigure -plow unattended-upgrades   # choose Yes: installs security updates by itself
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker $USER
```

Log out and in again, so that you can use Docker without `sudo`.

## 3. Choose how to reach it

Do 3A, 3B or 3C.

### 3A. Tailscale

1. Create an account on [tailscale.com](https://tailscale.com). Sign in with an account that has two-step verification turned
   on, because that account is now the key to Omnivore.
2. In the VM:

   ```bash
   curl -fsSL https://tailscale.com/install.sh | sh
   sudo tailscale up --hostname=omnivore --accept-dns=false
   ```

   Open the link it shows and approve the VM.
3. On the [Machines page](https://login.tailscale.com/admin/machines), open the menu next to `omnivore` and choose
   **Disable key expiry**. Otherwise the VM drops off your network after 180 days.
4. Give Omnivore its private `https://` address:

   ```bash
   sudo tailscale serve --bg 3000
   tailscale serve status
   ```

   The first time, it shows a link to turn on HTTPS. After that, `status` shows your address, such as
   `https://omnivore.tail1234.ts.net`. It keeps working after a restart.

That machine name ends up in a public list of certificates. People can see that the name exists, but can't open it.

**Never use `tailscale funnel`.** That does put Omnivore on the public internet.

For a second person, choose **Users > Invite users** in the Tailscale admin console.

### 3B. Cloudflare

1. Create an account on [cloudflare.com](https://dash.cloudflare.com/sign-up) and turn on two-step verification. This account
   decides who gets in.
2. Buy a domain name on the **Register domains** page ([how](https://developers.cloudflare.com/registrar/get-started/register-domain)).
3. Open **Zero Trust**, pick a team name and choose the **Free** plan. It asks for a payment method, but costs nothing.
4. On the **Get Started** tab, find **Set up secure access to private apps from any browser** and choose **Get started**, then
   **Connect a private web application**. This makes the login first and the connection after it, so Omnivore is never open
   without a login. Fill in:

   | Question | Answer |
   |---|---|
   | Name | `omnivore` |
   | Address, protocol and port | `localhost`, HTTP, `3000` |
   | Domain and subdomain | Your domain, with `omnivore` in front |
   | Who gets access | Your email address, and that of anyone else who may use it |
   | Tunnel | New, named `omnivore` |
   | Operating system | Debian, 64-bit. Run the commands it shows in the VM |

5. Under **Access controls > Applications**, edit `omnivore` and set **Session Duration** to one month. Otherwise you need a new
   code every day.
6. Under **Networking > Tunnels > omnivore > Routes**, edit the route. Under **Additional application settings**, turn on
   **Protect with Access**. The VM then also refuses visitors who didn't go through the login.

Your address is now `https://omnivore.your-domain.com`. It shows an error until step 4 is done.

### 3C. Only at home

This gives Omnivore a free name with a real certificate, because the Android app and Omnivore's login need `https`. Nothing
is opened to the internet, and it doesn't work away from home. Anyone can look up the name and the VM's home address, but they
can't connect to it from outside.

1. Sign in on [duckdns.org](https://www.duckdns.org) and add a name, such as `my-reads`. Keep the token on that page secret.
2. In your router, give the VM a fixed address.
3. In step 4, use `https://my-reads.duckdns.org` as your address. After `docker compose up -d`, run this and paste the token:

   ```bash
   ./home-address.sh my-reads
   ```

It points the name to the VM, gets the certificate and opens port 443 to your home network. If the address doesn't open on
your devices, your router may block names that point to a home address ("DNS rebind protection"). Allow `duckdns.org` there.

## 4. Install Omnivore

Your server downloads the version that GitHub builds from your fork. Set that up once, on GitHub:

1. Open the **Actions** tab of your fork and turn workflows on.
2. Open **Build Home Images** and choose **Run workflow**. Wait until it's done.
3. Open the `omnivore` package on your GitHub profile and set its visibility to public. It holds only the program, no passwords
   or articles.

Then, in the VM, with your own address from step 3:

```bash
git clone --depth 1 https://github.com/Koopskyk/omnivore.git
cd omnivore/self-hosting/home
./setup.sh https://omnivore.your-domain.com
docker compose up -d
sudo ./harden.sh
```

`setup.sh` creates `.env`, a file with fresh random passwords. `harden.sh` keeps
Omnivore away from the rest of your home network.

## 5. Create the accounts, then close the door

1. Open your address and choose **Sign up** with email. With Cloudflare, you first enter the code it emails you.
2. Does someone else use it too? Let them sign up now as well. Everyone has their own library.
3. Turn off new accounts:

   ```bash
   sed -i 's/^ENABLE_EMAIL_SIGNUP=.*/ENABLE_EMAIL_SIGNUP=false/' .env
   docker compose up -d
   ```

To add someone later, set it back to `true` for a moment.

## 6. Set up your phone

1. With Tailscale: install the Tailscale app and sign in.
2. Open your Omnivore address in the browser and sign in.
3. In the browser menu, choose **Add to Home screen** or **Install app**.

Prefer Omnivore's own Android app? Download the `.apk` from the
[original project](https://github.com/omnivore-app/omnivore/releases), choose **Self-hosting options**, and enter your address
in both fields. This doesn't work with Cloudflare.

On Android, install the web version from Chrome. Omnivore then also appears in the Share menu, so you can save a page from any app.
Everything lives on the server, so all your devices show the same library.

## 7. Back up

1. Every night, save the database in `backups/`. The newest 14 are kept:

   ```bash
   (crontab -l 2>/dev/null; echo "30 3 * * * $PWD/backup.sh >/dev/null") | crontab -
   ```

2. In Proxmox, go to **Datacenter > Backup** and add a daily backup of this VM, to another disk or a NAS. That covers
   everything, including `.env`.

PDFs and other uploaded files are in `files/`. The nightly database backup doesn't include them, the Proxmox backup does.

To go back to an earlier database backup, run `./restore.sh backups/FILE.dump`. On a new machine, first put the old `.env`
back next to `restore.sh`, and the `files/` folder too (copy it with `cp -a`).

## Updating

Once a month, or sooner after a security warning:

1. On GitHub, open your fork and choose **Sync fork** to bring in the newest Omnivore.
2. In the **Actions** tab, wait until **Build Home Images** is done. It also runs every month, for browser security updates.
3. In the VM, in this folder: `./update.sh`. It makes a backup first, then downloads the new version and restarts.

If the new version doesn't work, restore the Proxmox backup of the night before.

## Check the protection

| Check | Expected |
|---|---|
| `docker compose ps` | Only `gateway` shows a port, and it starts with `127.0.0.1`. With 3C, `home` also shows port 443 |
| `sudo ./harden.sh --check` | `Active.` |
| Tailscale: `tailscale serve status` | Says `tailnet only` |
| Tailscale: open your address with Tailscale off | Doesn't load |
| Cloudflare: open your address in a private window | Cloudflare's login, not Omnivore's |

## When something is wrong

- What is going wrong: `docker compose logs --tail=100 api web`
- To change the address, for example to switch between Tailscale and Cloudflare: run `./setup.sh` with the new address, then
  `docker compose up -d`. Turn off the old way with `sudo tailscale serve reset`, by deleting the tunnel at Cloudflare, or
  for 3C with `docker compose rm -sf home`, then remove the `COMPOSE_FILE` line from `.env` and the `home-address.sh` line with
  `crontab -e`.
- Never delete or recreate `.env` on a working install. The database depends on its passwords.

## Not set up yet

Newsletters by email, and exports, which are sent by email.
