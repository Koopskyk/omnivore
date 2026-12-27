# Omnivore at home, on Proxmox with Tailscale

This installs Omnivore from this repository in its own virtual machine (VM). You reach it from your phone and computers
through [Tailscale](https://tailscale.com), a private network between your own devices.

- Your router needs no open ports, and nothing is reachable from the public internet.
- Your home network can't reach Omnivore directly either. Only devices signed in to your Tailscale account can.
- Omnivore itself can reach the internet to fetch articles, but not your other machines.

Commands in a grey box go in the VM, unless the step says otherwise. Do the steps in order.

## 1. Create the VM

A separate VM is safer than your existing Docker container. Omnivore opens web pages with a real browser, and a VM keeps
that further away from Proxmox than an LXC does. Proxmox also
[recommends a VM for Docker](https://gitea.basealt.ru/Proxmox/pve-docs/src/commit/b9495945a1205b3421a0d0ed59e3fc9b10a7d41f/pct.adoc).

In Proxmox, choose **Create VM** with:

| Setting | Value |
|---|---|
| System | Debian 13, without a desktop, with "SSH server" ticked |
| Name | `omnivore` |
| Processor | 4 cores, type `host` |
| Memory | 8 GB (building needs more than running) |
| Disk | 64 GB |
| Options | Start at boot: yes |

If the installer lets you leave the root password empty, do that. Your own user then gets `sudo`.

## 2. Install the basics

```bash
sudo apt update && sudo apt install -y git curl unattended-upgrades
sudo dpkg-reconfigure -plow unattended-upgrades   # choose Yes: installs security updates by itself
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker $USER
```

Log out and in again, so that you can use Docker without `sudo`.

## 3. Connect Tailscale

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

## 4. Install Omnivore

Use your own address from step 3:

```bash
git clone https://github.com/Koopskyk/omnivore.git
cd omnivore/self-hosting/home
./setup.sh https://omnivore.tail1234.ts.net
docker compose up -d --build
sudo ./harden.sh
```

The build takes a while the first time. `setup.sh` creates `.env`, a file with fresh random passwords. `harden.sh` keeps
Omnivore away from the rest of your home network.

## 5. Create your account, then close the door

1. On a computer with Tailscale, open your address and choose **Sign up** with email.
2. Turn off new accounts:

   ```bash
   sed -i 's/^ENABLE_EMAIL_SIGNUP=.*/ENABLE_EMAIL_SIGNUP=false/' .env
   docker compose up -d
   ```

## 6. Set up your phone

1. Install the Tailscale app and sign in with the same account.
2. Open your Omnivore address in the browser and sign in.
3. In the browser menu, choose **Add to Home screen** or **Install app**.

On Android, the installed web app also appears in the Share menu, so you can save a page from any app. Everything lives on
the server, so your devices always show the same library.

A phone allows only one VPN app at a time, and Tailscale uses that place.

## 7. Back up

1. Every night, save the database in `backups/`. The newest 14 are kept:

   ```bash
   (crontab -l 2>/dev/null; echo "30 3 * * * $PWD/backup.sh >/dev/null") | crontab -
   ```

2. In Proxmox, go to **Datacenter > Backup** and add a daily backup of this VM, to another disk or a NAS. That covers
   everything, including `.env`.

To go back to an earlier database backup, run `./restore.sh backups/FILE.dump`. On a new machine, first put the old `.env`
back next to `restore.sh`.

## Updating

Once a month, or sooner after a security warning:

1. On GitHub, open your fork and choose **Sync fork** to bring in the newest Omnivore.
2. In the VM, in this folder: `./update.sh`. It makes a backup first, then rebuilds and restarts.

If the new version doesn't work, restore the Proxmox backup of the night before.

## Check the protection

| Check | Expected |
|---|---|
| `docker compose ps` | Only `gateway` shows a port, and it starts with `127.0.0.1` |
| `sudo ./harden.sh --check` | `Active.` |
| `tailscale serve status` | Says `tailnet only` |
| Phone with Tailscale off, open your address | Doesn't load |

## When something is wrong

- What is going wrong: `docker compose logs --tail=100 api web`
- After changing the address, change the four URL lines at the top of `.env`, then run `docker compose up -d --force-recreate`.
- Never delete or recreate `.env` on a working install. The database depends on its passwords.

## Not set up yet

File storage (needed for exports, YouTube transcripts and probably PDF uploads) and newsletters by email.
