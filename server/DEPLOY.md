# Deploying the Bhopal Royale backend to a VPS

This puts Nakama (accounts, friends, invites) on an always-on server so friends
can log in from anywhere. Gameplay still flows peer-to-peer through the host's
playit tunnel — only identity/friends/invites go through this server.

## 0. What you need
- A small Linux VPS (1 vCPU / 2 GB RAM is plenty). Ubuntu 22.04/24.04.
- A domain or subdomain you can point at the VPS (needed for HTTPS, which
  phones require). A subdomain like `api.yourgame.com` is fine.
- SSH access to the VPS.

## 1. DNS
Create an **A record**: `api.yourgame.com -> <VPS public IP>`. Wait until
`ping api.yourgame.com` shows the VPS IP.

## 2. Install Docker on the VPS
```sh
curl -fsSL https://get.docker.com | sh
```

## 3. Open the firewall
Allow 22 (SSH), 80 and 443. Example with ufw:
```sh
sudo ufw allow 22 && sudo ufw allow 80 && sudo ufw allow 443 && sudo ufw enable
```

## 4. Copy this `server/` folder to the VPS
From your PC (Git Bash / PowerShell), e.g.:
```sh
scp -r D:/bhopal-royale/server user@VPS_IP:~/bhopal-server
```

## 5. Configure secrets
On the VPS:
```sh
cd ~/bhopal-server
cp .env.example .env
nano .env          # set NAKAMA_DOMAIN, ACME_EMAIL, and strong passwords/key
```
Generate strong values with `openssl rand -hex 24`.

## 6. Launch
```sh
docker compose -f docker-compose.prod.yml up -d
docker compose -f docker-compose.prod.yml logs -f caddy    # watch TLS be issued
```
Verify: `curl https://api.yourgame.com/healthcheck` returns `{}`.

## 7. Point the game at the server
In `scripts/online.gd` set:
```gdscript
const SERVER_KEY := "<the NAKAMA_SERVER_KEY you put in .env>"
const HOST := "api.yourgame.com"
const PORT := 443
const SCHEME := "https"
```
Rebuild the APK and reinstall. Players can now register/login from anywhere.

## Admin console (optional)
Kept on localhost for safety. From your PC:
```sh
ssh -L 7351:127.0.0.1:7351 user@VPS_IP
```
then open http://localhost:7351 (login = NAKAMA_CONSOLE_USER/PASSWORD).

## Notes
- The dev `docker-compose.yml` (plaintext, localhost) stays for local testing.
- Never commit the real `.env`.
- Back up the `bhopal_db` volume to keep accounts if you rebuild.
