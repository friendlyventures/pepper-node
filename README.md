# Pepper Node

Run a private [Pepper](https://peppermessenger.com/) messaging node for yourself or up to 32 people including you. Each person has a separate passkey, identity, contacts and message archive. Use [Pepper on iPhone, Android, Mac or Windows](https://peppermessenger.com/download).

**Choose the host carefully.** A node operator can read stored conversations and media. Pepper does not provide end-to-end encryption between devices. Use encrypted storage, keep backups private and keep the host online. The apps connect over Iroh without a VPN or an inbound Internet port.

This repository contains the Docker Compose templates and operator guide for the published node image. The [node implementation](https://github.com/friendlyventures/pepper/tree/main/apps/node) and client source live in the [Pepper source repository](https://github.com/friendlyventures/pepper). Start with the quickstart below; use the full template when you need explicit registration controls or a pinned node identity.

Want to change the node or these templates? See [Build and contribute](#build-and-contribute). Report a vulnerability through [SECURITY.md](SECURITY.md).

## Start a new node

Use a trusted computer or server with Docker and Compose, running Linux containers on AMD64 or ARM64. Already have an archive? Read [Upgrades](#upgrades) or [Moving an existing archive](#moving-an-existing-archive) before you start. A new, empty volume creates a **different node**. A passkey cannot recover a missing volume.

1. Check `docker compose version`. For a new private node, save [compose.quickstart.yaml](compose.quickstart.yaml) as **`compose.yaml`** in its own directory. No `.env` file is needed.
2. Keep the setup page private. The first person to register becomes the owner. On a shared host, use the [full template](compose.yaml), set `PEPPER_ALLOW_REGISTRATION=true` and a long random [registration password](#configuration) in a private `.env` **before** first start. The full template otherwise keeps registration closed.
3. Open a terminal in that directory and run

   ```sh
   docker compose up -d
   docker compose ps
   ```

   Wait for `node` to report `healthy`. Check that `preview` also becomes healthy. The node still starts and serves original files if `preview` fails; only PDF, EPUB and Office previews are blank. If either keeps restarting, inspect `docker compose logs --tail 50 preview node` locally. Check port availability, your registration settings and write access to the volume. Logs may contain private information.
4. On the Docker host, open [the setup page](http://127.0.0.1:8782/). For a remote host, run the following on your computer, replacing `user@server` with your SSH login. Leave the tunnel running and open that same page on your computer.

   ```sh
   ssh -N -L 127.0.0.1:8782:127.0.0.1:8782 user@server
   ```

5. Scan the private QR code in Pepper on your phone. Choose **Create account**, enter the password if required, pick a name and an optional photo, then save your passkey. If you canceled the prompt, retry on the same node. If the account already exists, sign in instead.
6. Confirm your account is the owner in **Manage node**. Save the Node ID in a safe place. Use the [full template](#configuration) to pin that ID and close registration unless you’re adding more people.

The setup port is **127.0.0.1 only**, and the direct setup listener accepts only `127.0.0.1` or `localhost` as the browser host. Anyone with local access to the setup listener can see the reusable QR code. Avoid public reverse proxies and untrusted containers on the same network. Never publish the internal health and device port 8781.

PDF, EPUB and Office document previews run in the `preview` service. It has no network, archive mount or persistent scratch space, uses a separate UID and receives only document bytes through a private Unix socket. If it stops, document previews are blank while originals remain downloadable. Keep both services on the same image version; this template requires a Pepper Node image with `preview-service` support. Do not add the archive volume or a network to `preview`.

## Start a conversation

- **Chat with someone on their own node.** Reopen their contact link or choose **New chat → Share my contact**. Review the contact request and verify the person's Account ID before accepting. Send a message and check for **Delivered**.
- **Host an account for someone you trust.** With registration open, the owner can choose **Settings → Account & node → Invite to my node**. The invitation works once, expires after 24 hours and can be canceled before use. The owner and new member become contacts automatically. Send any registration password separately. Someone with an existing Pepper account can use a contact link instead.
- **Sign in on another device.** Use the node's recovery link or scan its QR code. Choose **I already have an account** or **Recover with passkey** and select your saved passkey. Your node issues a separate device session. You can also link a desktop from a signed-in phone. Neither an invitation nor a display name can restore a lost passkey.

The **Node ID** identifies the server. The **Account ID** identifies one person. Keep registration codes, QR images, bot tokens and invitations private.

## Configuration

The quickstart uses the image defaults. For `.env` settings, replace your quickstart file with the [full compose.yaml](compose.yaml) in the **same directory**. Keep the same project name and volume so Pepper opens your existing archive. If you already use the full template, keep it.

If you don’t have a `.env` file, copy [.env.example](.env.example) to `.env` beside the Compose file. Restrict it to your account (`chmod 600 .env`). Leave unused entries commented out. Shell variables can override the file. Docker administrators can read container environment variables. Never post your resolved configuration.

| Variable | Effect |
| --- | --- |
| `PEPPER_ALLOW_REGISTRATION` | The quickstart opens registration for private first setup. The full template defaults to `false`. Set it to `true` only while enrolling accounts, then close it again. Existing users can still sign in while closed. |
| `PEPPER_REGISTRATION_PASSWORD` | Require a password to create an account, including the first one. Leave unset if you don’t need a password. |
| `PEPPER_EXPECTED_NODE_ID` | After setup, set this to the ID from `docker compose exec node pepper-node id --data /data`. Pepper will refuse to start with an empty volume or a different node. |

See [advanced settings](#advanced-settings) for other options. Apply changes with `docker compose up -d`. The reusable registration link survives restarts. Closing registration disables it, but reopening can make it usable again. If it leaks, require a new password before reopening.

## Manage the node

Open [Manage node](http://127.0.0.1:8782/admin) privately. Request a sign-in code, then open Pepper on an owner device. Check the displayed address before entering the code. For console access, run `docker compose exec node pepper-node admin-code --data /data` on the host. Never share the code. See the [bot guide](https://docs.peppermessenger.com/bots/v1/) for creating and connecting bots.

To revoke a lost device, list the accounts, find the correct device and revoke its session. Omit `--person ACCOUNT_ID` for the owner.

```sh
docker compose exec node pepper-node people --data /data
docker compose exec node pepper-node devices --data /data --person ACCOUNT_ID
docker compose exec node pepper-node revoke --data /data --person ACCOUNT_ID --id DEVICE_ID
```

Revocation prevents further use of that session. It cannot erase an offline copy. Logging out affects one device. Deleting an account erases that person's archive, profile and credentials on the node. It cannot erase backups or other people's copies. Deleting the owner leaves the node without an owner. New registrations do not take over that role.

## Back up the node

Both templates use the same backup procedure. Use the [full template](#configuration) for restores so you can pin the original Node ID. The default Compose project is `pepper-node` and its named volume is `pepper-node_pepper-archive`, mounted at `/data`. A different Compose project selects another volume. Keep the same project and volume for all subsequent starts. Never use `docker compose down -v` on a node you want to keep.

Record the container version, Node ID and private configuration separately. Pause writes, let pending deliveries settle and stop any bot workers. Record the active accounts from the original service, then stop the node and capture **all of /data** including hidden files, SQLite sidecars, keys, people, bot registry, media, chunks and the `.pepper-updates` directory. On a Unix host, replace `/private/backup` with a fresh, empty protected directory. Stop on any command failure.

```sh
umask 077
docker compose exec -T node pepper-node people --data /data > /private/backup/people.tsv
docker compose stop node
docker compose ps -a
```

Confirm the service exited cleanly before copying. Keep the file inventory and checksums separate from the archive and protect them against changes. This example uses the standard node image and a single volume.

```sh
docker compose cp -a node:/data/. - > /private/backup/pepper-node.tar
tar -tf /private/backup/pepper-node.tar
docker compose run --rm --no-deps -T --entrypoint sh node -ec '
    cd /data
    test -s node.sqlite
    find . -type f -exec sha256sum {} +
' > /private/backup/original.sha256
LC_ALL=C sort /private/backup/original.sha256 > /private/backup/files.sha256
```

Check that the archive contains `node.sqlite`, keys and the expected member and media files. For a routine backup, resume service with `docker compose start node`, then restart your workers. If you are moving hosts, leave the node and its bot workers stopped.

Protect the tar file as a credential. Store an encrypted copy off the host and rehearse a restore in isolation. A file listing alone does not establish that restoration works.

## Moving an existing archive

Use this procedure to move a Pepper node to another host or restore a backup. Keep the source node and its bot workers stopped and preserve the original volume. Never run two copies of the same node at once.

1. Use a complete [node backup](#back-up-the-node). Check that `node.sqlite` is at the root of the tar file. Keep a separate copy of the configuration and any bot worker state.
2. On the destination, save [compose.yaml](compose.yaml) in a new directory. Set a unique `COMPOSE_PROJECT_NAME` in its private `.env` to create a separate volume. Set `PEPPER_NODE_VERSION` to the matching image tag, `PEPPER_EXPECTED_NODE_ID` to the original Node ID and `PEPPER_ALLOW_REGISTRATION=false`. Restore any custom port or Android settings.
3. Before starting the service, run the following command from that directory. Replace the example path with your backup path. The container runs as UID and GID 10001. The command requires an empty volume and preserves file permissions, including private directories (0700).

```sh
docker compose run --rm --no-deps -T --entrypoint sh node -ec '
    test -n "$PEPPER_EXPECTED_NODE_ID" &&
    test -z "$(ls -A /data)" &&
    tar -xpf - -C /data &&
    test -s /data/node.sqlite
' < /private/backup/pepper-node.tar
```

**Stop if the restore fails.** Investigate before retrying with a new volume. Before starting the server, verify the restored contents using the inventory recorded at backup. If your archive came with a dedicated verification tool and receipt, run its documented offline checks against the actual destination volume instead.

```sh
umask 077
docker compose run --rm --no-deps -T --entrypoint sh node -ec '
    cd /data
    test -s node.sqlite
    find . -type f -exec sha256sum {} +
' > /private/backup/restored.sha256
LC_ALL=C sort /private/backup/restored.sha256 > /private/backup/check.sha256
cmp /private/backup/files.sha256 /private/backup/check.sha256
```

Require a successful comparison and a verified original Node ID pin. A missing or changed file, unexpected account, missing verification record or mismatch is a reason to stop. Rehearse on an isolated host and compare account IDs and roles with the original roster. Start the verified service only when ready for traffic and wait for `healthy`.

```sh
docker compose up -d
docker compose ps
docker compose exec node pepper-node id --data /data
docker compose exec node pepper-node people --data /data
```

Compare the Node ID and accounts against your records. Check owner permissions, sign-in, device linking, pins, history and media in Pepper. Verify two-way messaging, queued delivery and notifications. If you run bots, resume one worker per bot and test a reply. Reopen registration only if you want to add accounts.

Network access can bring in new writes immediately. If verification fails before any new writes, stop the replacement and restore this home's matching software and snapshot. After writes resume, restoring a stale backup can lose acknowledged messages or reactivate revoked devices. Reconcile the changes first.

## Upgrades

On a Pepper image with a configured signing key, owners can choose **Manage node → Updates** or **Settings → Account & node → Node updates** to install a signed app update. Automatic installation defaults to off. Enabling it selects a daily two-hour window for the node, stored in UTC. The launcher verifies the release and checks health after switching. A failed trial reverts the executable while keeping the current archive. Allow execution on the data volume, at least 256 MiB of free space and outbound HTTPS to GitHub and its release asset hosts.

Before installing Node 0.76.2 or newer, add the `preview` service, `pepper-preview-ipc` volume, and node's `PEPPER_PREVIEW_SOCKET` setting and socket mount from the current [quickstart](compose.quickstart.yaml) or [full Compose template](compose.yaml) to your existing project. Keep your project name, archive volume, `.env` settings and Node ID pin. Pull and start both services with the commands below. If an automatic app update reaches an older Compose deployment first, PDF, EPUB and Office previews are blank until you add and start `preview`; original files remain downloadable.

For a base system patch, launcher upgrade or an image without an active update channel, back up the stopped volume first. Run these commands in the **existing project**. If you pinned the tag, update it to the intended release before pulling.

```sh
docker compose pull
docker compose up -d
docker compose ps
docker compose exec node pepper-node --version
docker compose exec node pepper-node id --data /data
```

The running node application version can differ from the image tag because of signed in-app updates. The preview service stays at the image version and uses a versioned protocol. Signed in-app updates cannot update the preview parser. For a preview-parser security update, pull the new image and recreate both services with `docker compose up -d --force-recreate node preview`, even if the node already reports the new application version. The preview healthcheck confirms only that its socket exists, so compare the Node ID, check message delivery and open a PDF preview after updating.

## Connectivity and notifications

Leave outbound HTTPS available for relays and the push gateway at `push.peppermessenger.com`. Direct connections also need outbound UDP and reply traffic. A connection may start on a relay, switch to direct or fall back when the network changes. Relays can see endpoint identifiers and traffic patterns. Peers that know your endpoint ID can learn network addresses during connection setup.

Enable notifications in each app and allow them in system settings. For a test, put the recipient app in the background, keep the chat closed elsewhere and have a contact send a new message. Preview content is encrypted separately for each device. Push providers can observe timing and some metadata, including enabled badge counts. Read the message on one device and check that other devices clear the alert. Dismissing a notification alone leaves the message unread.

### Direct connections on a trusted LAN

On Yeet OS with UDP lease support and a dedicated private LAN address, both templates let Pepper Node 1.1.2 or later request a temporary UDP mapping for each account. Yeet supplies the address and port automatically. The preview service stays offline. If a direct connection is unavailable, Pepper can still use a relay.

For an existing Yeet installation, redeploy with the current template and the same archive volume. A signed node update alone cannot add the template’s `x-yeet-udp-leases` setting. If you previously configured fixed ports, remove `PEPPER_IROH_ADDR`, the corresponding UDP publications and any matching `dev.catchit.preserve-udp-ports` entries together to switch to automatic routing. Keep the saved `.iroh-port` files. Check **Settings → Account & node** in the app to see the current route.

#### Optional manual mappings

If hosted accounts keep using a relay on your LAN, Pepper Node 0.76.6 or later can advertise a separate UDP port for each account. Existing devices stay paired. A device can still use the relay if a direct route is unavailable.

First, confirm your network driver can restrict published ports to the host’s LAN address. If it ignores that address, leave the UDP mappings disabled. Keep setup on loopback and avoid Internet port forwarding.

1. Use the [full template](#configuration). In `.env`, set `PEPPER_IROH_ADDR=192.168.1.20:8783`, replacing the example IP with the Docker host’s stable LAN IPv4 address.
2. In [compose.yaml](compose.yaml), replace the example IP with that same address. Uncomment the owner’s UDP mapping for `8783` and run `docker compose up -d`.
3. The node assigns each member a port from `8784` through `8847` in this example. This command lists assigned ports without printing account IDs.

   ```sh
   docker compose exec -T node sh -c 'for f in /data/people/*/.iroh-port; do if [ -f "$f" ]; then cat "$f"; fi; done'
   ```

4. Enable one mapping per member port you want to make reachable. For example, `192.168.1.20:8784:8784/udp` forwards port `8784` to the same port in the container. Run `docker compose up -d` again. Check the list when someone joins or leaves.

Check that other interfaces cannot reach the new ports. To verify a member’s route, enable **Settings → Advanced → Debug mode** on their phone and transfer a photo. For a node-wide check, temporarily set `PEPPER_LOG_PATHS=1`, apply the change and look for `role=device path=direct` in the node logs.

Keep the owner port fixed and [back up](#back-up-the-node) the hidden `.iroh-port` files with the archive. Duplicate or out-of-range assignments prevent startup. If you must change the owner port, stop the node, back up the archive and shift every saved member port by the same amount. Preserve file permissions and update the mappings and `PEPPER_IROH_ADDR` together. If startup fails, restore the previous port assignments and configuration before restarting.

## Advanced settings

The [full template](compose.yaml) also supports these optional settings in `.env`. Most nodes can leave them unset.

| Variable | Effect |
| --- | --- |
| `PEPPER_ANDROID_ORIGINS` | Exact Android passkey origins trusted by this node. See below. |
| `PEPPER_SETUP_PORT` | Local host port, default `8782`. Adjust your browser URL and SSH tunnel if you change it. |
| `PEPPER_NODE_VERSION` | Container tag, default `latest`. Pin a published release tag for repeatable container deployments. App updates have separate controls. |
| `PEPPER_LOG_PATHS` | Set to `1` temporarily to diagnose `path=direct` or `path=relay` in node logs. |
| `PEPPER_IROH_ADDR` | Docker host’s LAN IPv4 address and owner UDP port for [direct LAN connections](#direct-connections-on-a-trusted-lan). Leave unset for automatic routing. |

### Android signing origins

The official Pepper image includes the Google Play signing certificates for `com.friendlyventures.pepper`, including the previous signing key for older Android devices. Leave `PEPPER_ANDROID_ORIGINS` unset for normal installations. The relying party is `peppermessenger.com`.

An explicit `PEPPER_ANDROID_ORIGINS` value replaces the whole Android list. It does not change which apps the website authorizes for passkeys. Verify the release fingerprint against the official distribution and [Digital Asset Links](https://peppermessenger.com/.well-known/assetlinks.json) entry for `com.friendlyventures.pepper`. For Google Play use the app signing certificate, never an upload key or debug certificate. Each entry is `android:apk-key-hash:` followed by the unpadded base64url encoding of the 32 SHA-256 digest bytes. Separate approved entries with commas. Leave out any unverified certificate. Invalid syntax prevents startup.

## Build and contribute

To check a change to the deployment templates from this checkout, run:

```sh
docker compose -f compose.quickstart.yaml config --quiet
docker compose -f compose.yaml config --quiet
```

To build the node image yourself, clone the [Pepper source repository](https://github.com/friendlyventures/pepper), then run `docker build -t pepper-node:local .` from its root. For node code changes, run `cargo test --locked --manifest-path apps/node/Cargo.toml` there. The image and the Compose templates have separate release paths; changing this repository does not change the published node binary.

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. This repository is licensed under [Apache 2.0](LICENSE).
