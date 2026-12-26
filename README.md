# Pepper Node

Run a private [Pepper](https://peppermessenger.com/) messaging node for yourself or up to 32 people including you. Each person has a separate passkey, identity, contacts and message archive. Use [Pepper on iPhone, Android, Mac or Windows](https://peppermessenger.com/download).

**Choose the host carefully.** A node operator can read stored conversations and media. Pepper does not provide end-to-end encryption between devices. Use encrypted storage, keep backups private and keep the host online. The apps connect over Iroh without a VPN or an inbound Internet port.

## Start a new node

Use a trusted computer or server with Docker and Compose, running Linux containers on AMD64 or ARM64. Already have an archive? Read [Upgrades](#upgrades) or [Moving an existing archive](#moving-an-existing-archive) before you start. A new, empty volume creates a **different node**. A passkey cannot recover a missing volume.

1. Check `docker compose version`. Save [compose.yaml](compose.yaml) in its own directory. Review the image name and local port before running it.
2. Keep the setup page private. The first person to register becomes the owner. On a shared host set a [registration password](#configuration) **before** first start. For Android passkeys, check [Android signing origins](#android-signing-origins) first.
3. Open a terminal in that directory and run

   ```sh
   docker compose up -d
   docker compose ps
   ```

   Wait for the `node` service to report `healthy`. If it keeps restarting, inspect `docker compose logs --tail 50 node` locally. Check port availability, the registration and Android settings and write access to the volume. Logs may contain private information.
4. On the Docker host, open [the setup page](http://127.0.0.1:8782/). For a remote host, run the following on your computer, replacing `user@server` with your SSH login. Leave the tunnel running and open that same page on your computer.

   ```sh
   ssh -N -L 127.0.0.1:8782:127.0.0.1:8782 user@server
   ```

5. Scan the private QR code in Pepper on your phone. Choose **Create account**, enter the password if required, pick a name and an optional photo, then save your passkey. If you canceled the prompt, retry on the same node. If the account already exists, sign in instead.
6. Confirm your account is the owner in **Manage node**. Save the Node ID in a safe place. Set `PEPPER_EXPECTED_NODE_ID` to that ID and `PEPPER_ALLOW_REGISTRATION=false` unless you're adding more people. Apply the settings with `docker compose up -d`.

The published port is **127.0.0.1 only**. Anyone with access to the setup listener can see the reusable QR code. Avoid public reverse proxies and untrusted containers on the same network. Never publish the internal health and device port 8781.

## Start a conversation

- **Chat with someone on their own node.** Reopen their contact link or choose **New chat → Share my contact**. Review the contact request and verify the person's Account ID before accepting. Send a message and check for **Delivered**.
- **Host an account for someone you trust.** With registration open, the owner can choose **Settings → Account & node → Invite to my node**. The invitation works once, expires after 24 hours and can be canceled before use. The owner and new member become contacts automatically. Send any registration password separately. Someone with an existing Pepper account can use a contact link instead.
- **Sign in on another device.** Use the node's recovery link or scan its QR code. Choose **I already have an account** or **Recover with passkey** and select your saved passkey. Your node issues a separate device session. You can also link a desktop from a signed-in phone. Neither an invitation nor a display name can restore a lost passkey.

The **Node ID** identifies the server. The **Account ID** identifies one person. Keep registration codes, QR images, bot tokens and invitations private.

## Configuration

Copy [.env.example](.env.example) to `.env` beside the Compose file if you need overrides. Restrict it to your account (`chmod 600 .env`). Leave unused entries commented out. Shell variables can override the file. Docker administrators can read container environment variables. Never post your resolved configuration.

| Variable | Effect |
| --- | --- |
| `PEPPER_ALLOW_REGISTRATION` | Defaults to `true` for the first account. Set to `false` to block new accounts, including outstanding invitations. Existing sign-ins and recovery continue. |
| `PEPPER_REGISTRATION_PASSWORD` | Optional extra password for every new account, including the owner and invited members. Use a unique secret. An empty value is invalid when registration is open. |
| `PEPPER_EXPECTED_NODE_ID` | Set after setup to the 64 lowercase hex characters reported by `docker compose exec node pepper-node id --data /data`. Protects against unintentionally initializing an empty replacement volume. Verify the actual ID after every move. |
| `PEPPER_ANDROID_ORIGINS` | Exact Android passkey origins trusted by this node. See below. |
| `PEPPER_SETUP_PORT` | Local host port, default `8782`. Adjust your browser URL and SSH tunnel if you change it. |
| `PEPPER_NODE_VERSION` | Container tag, default `latest`. Pin a published release tag for repeatable container deployments. App updates have separate controls. |
| `PEPPER_LOG_PATHS` | Set to `1` temporarily to diagnose `path=direct` or `path=relay` in node logs. |

Apply changes with `docker compose up -d`. The reusable registration link survives restarts. Closing registration disables it, but reopening can make it usable again. If it leaks, require a new password before reopening.

### Android signing origins

The official Pepper image includes the Google Play signing certificates for `com.friendlyventures.pepper`, including the previous signing key for older Android devices. Leave `PEPPER_ANDROID_ORIGINS` unset for normal installations. The relying party is `peppermessenger.com`.

An explicit `PEPPER_ANDROID_ORIGINS` value replaces the whole Android list. It does not change which apps the website authorizes for passkeys. Verify the release fingerprint against the official distribution and [Digital Asset Links](https://peppermessenger.com/.well-known/assetlinks.json) entry for `com.friendlyventures.pepper`. For Google Play use the app signing certificate, never an upload key or debug certificate. Each entry is `android:apk-key-hash:` followed by the unpadded base64url encoding of the 32 SHA-256 digest bytes. Separate approved entries with commas. Leave out any unverified certificate. Invalid syntax prevents startup.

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

The default Compose project is `pepper-node` and its named volume is `pepper-node_pepper-archive`, mounted at `/data`. A different Compose project selects another volume. Keep the same project and volume for all subsequent starts. Never use `docker compose down -v` on a node you want to keep.

Record the container version, Node ID and private configuration separately. Pause writes and let pending deliveries settle. Stop the node, then capture **all of /data** including hidden files, SQLite sidecars, keys, people, bot registry, media, chunks and the `.pepper-updates` directory. For example, on a Unix host, use a new filename in a protected directory for each backup.

```sh
umask 077
docker compose stop node
docker compose ps -a
```

Confirm the service exited cleanly before copying. Replace the example path with your private backup location.

```sh
docker compose cp -a node:/data/. - > /private/backup/pepper-node.tar
tar -tf /private/backup/pepper-node.tar
docker compose start node
```

Check that the archive contains `node.sqlite`, keys and the expected member and media files. Protect the tar file as a credential. Store an encrypted copy off the host and rehearse a restore in isolation. A file listing alone does not establish that restoration works.

## Moving an existing archive

Only load a complete Pepper snapshot or an independently verified, offline conversion into a **fresh, empty** volume. The public image does not convert other products' data. Keep the source stopped. Never operate two instances with the same node identity.

For a rolling conversion, use Pepper Node 0.68.0 or a compatible successor. It can exchange messages with peers that have yet to switch. Other homes stay online, including those in your groups. Only your home needs a maintenance window.

Confirm every active account hosted here can sign in to Pepper. Resolve outstanding contact requests, pause new registrations and updates, drain deliveries and bot work, then stop this home's node and workers. Back up their complete state and rehearse restoration in isolation. Convert a checkpointed snapshot into a separate directory with the transition release's offline tool. Verify signed history and media before importing the result. Preserve the source for recovery. Never rename fields in an archive by hand or merge two snapshots.

Create the tar from the directory that directly contains `node.sqlite`. The example uses the standalone converter’s output. Verify that `./node.sqlite` sits at the root of the tar. Protect the backup directory and use a fresh filename.

```sh
umask 077
tar -cf /private/backup/pepper-converted.tar -C /private/converted/pepper .
tar -tf /private/backup/pepper-converted.tar | grep -Fx ./node.sqlite
```

To restore either tar, use a separate Compose project. Substitute `pepper-converted.tar` below if importing the conversion. In its private `.env`, set a new `COMPOSE_PROJECT_NAME`, the correct `PEPPER_NODE_VERSION`, the original `PEPPER_EXPECTED_NODE_ID` and `PEPPER_ALLOW_REGISTRATION=false`. The following command runs as UID and GID 10001, requires an empty volume and preserves file permissions. It expects private directories (0700).

```sh
docker compose run --rm --no-deps -T --entrypoint sh node -ec '
    test -n "$PEPPER_EXPECTED_NODE_ID" &&
    test -z "$(ls -A /data)" &&
    tar -xpf - -C /data &&
    test -s /data/node.sqlite
' < /private/backup/pepper-node.tar
```

**Stop if the import fails.** Keep the source untouched and investigate before retrying with a new volume. Only after a successful import, start the service.

```sh
docker compose up -d
docker compose ps
docker compose exec node pepper-node id --data /data
docker compose exec node pepper-node people --data /data
```

Verify health and compare the Node ID, accounts, owner permissions, pins, history and media against your inventory. Use Pepper apps and matching bot workers with one consumer per bot. Check sign-in, device linking, two-way direct and group delivery with existing contacts, a bot reply and a notification. Check that queued messages arrive once.

Network access can bring in new writes immediately. If verification fails before any new writes, stop the replacement and restore this home's matching software and snapshot. After writes resume, restoring a stale backup can lose acknowledged messages or reactivate revoked devices. Reconcile the changes first.

## Upgrades

On a Pepper image with a configured signing key, owners can choose **Manage node → Updates** or **Settings → Account & node → Node updates** to install a signed app update. Automatic installation defaults to off. Enabling it selects a daily two-hour window for the node, stored in UTC. The launcher verifies the release and checks health after switching. A failed trial reverts the executable while keeping the current archive. Allow execution on the data volume, at least 256 MiB of free space and outbound HTTPS to GitHub and its release asset hosts.

For a base system patch, launcher upgrade or an image without an active update channel, back up the stopped volume first. Run these commands in the **existing project**. If you pinned the tag, update it to the intended release before pulling.

```sh
docker compose pull node
docker compose up -d
docker compose ps
docker compose exec node pepper-node --version
docker compose exec node pepper-node id --data /data
```

The running application version can differ from the image tag. Compare the Node ID and check message delivery after updating.

## Connectivity and notifications

Leave outbound HTTPS available for relays and the push gateway at `push.peppermessenger.com`. Direct connections also need outbound UDP and reply traffic. A connection may start on a relay, switch to direct or fall back when the network changes. Relays can see endpoint identifiers and traffic patterns. Peers that know your endpoint ID can learn network addresses during connection setup.

Enable notifications in each app and allow them in system settings. For a test, put the recipient app in the background, keep the chat closed elsewhere and have a contact send a new message. Preview content is encrypted separately for each device. Push providers can observe timing and some metadata, including enabled badge counts. Read the message on one device and check that other devices clear the alert. Dismissing a notification alone leaves the message unread.
