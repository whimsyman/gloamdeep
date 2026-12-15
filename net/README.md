# Code-based co-op

Host an expedition, share the three groups of four characters privately, then have up to three friends enter the invitation in Join. Uppercase, lowercase, hyphens and spaces work. Use the same game version and a fictional nametag. The party ends when the host leaves.

## Returning to an expedition

The host chooses **Multiplayer → Resume party**, selects a slot and shares the **new** invitation. Guests choose Join with that code. Previously connected players can change their nametag and still recover their hero. The host keeps the authoritative record of each character, inventory, skills and explored world. Guests cache their checkpoint and personal map locally. A disconnected player can rejoin the same session, or return later at the current floor entrance if the party has moved on.

Each connected player must be alive and within 3.5 metres of the exit before the host can descend. Menus and switching away from the game leave online simulation running.

There are five solo slots and five hosted party slots. Choosing an occupied slot for a new character prompts you to confirm the replacement. Leaving the creator or lobby before starting the expedition preserves the original save. Guest maps occupy a separate five-slot cache. The game looks up each campaign automatically, using an empty slot or recycling the oldest entry for a new campaign.

The game checkpoints co-op every six seconds and solo every twenty seconds. Floor changes and leaving the expedition also trigger saves. A checksum protects new records and each slot keeps the previous good checkpoint as a backup. If the latest file is damaged, the load screen identifies the available backup. A completed or failed run retires only the active slot and its backup for connected players.

To transfer profiles to another computer, keep the contents of the Godot user folder together. Slot one keeps the original filenames `expedition.gd3`, `party_host.gd3` and `party_guest.gd3`. Additional slots use a number before the extension, as in `party_host_2.gd3`. Backups end in `.bak`. Keep the profile key `traveller.key` private. The host verifies a signature over the current connection IDs to recognize returning guests. A copied guest save alone cannot grant inventory, experience or another player's character.

All connections are outbound. The default prototype uses [EMQX](https://www.emqx.com/en/mqtt/public-mqtt5-broker) on TCP port 8084. If the host cannot connect while opening the room, it tries [ConnectMQ](https://connectmq.com/public-mqtt-broker/) on the same port. The code tells guests which relay to use. Both networks must allow secure WebSockets on that port. A guest can retry the same invitation as long as the host remains online.

**These are public test services.** Availability and latency vary. The broker sees connection metadata, including IP addresses, topic hashes, timing and packet sizes. The game compresses and encrypts packets using AES-CBC with random IVs and checks HMAC-SHA256 before decrypting. A randomly generated code supplies 59 bits of shared secret. Everyone with the invitation has the same keys and could impersonate another player. Play with trusted friends and keep personal information out of the game.

## Dedicated infrastructure

Before public distribution, point all builds at a dedicated MQTT 3.1.1 endpoint with a trusted TLS certificate and the WebSocket subprotocol `mqtt`. For private tests, set `GLOAMDEEP_BROKER_URL` to the full `wss://` URL on every machine. This disables public failover. For an authenticated private broker, set `GLOAMDEEP_BROKER_USER` and `GLOAMDEEP_BROKER_PASSWORD` locally. Never embed production credentials in an export. Use a suitable credential service and isolate users for a commercial deployment.

Allow QoS 0 publish and subscribe for exact topics under `gloamdeep/1/+/host` and `gloamdeep/1/+/party`, with last wills and clean sessions. The transport uses bounded snapshots, no retained messages, a 12-second join timeout and a 25-second peer timeout. Repeated snapshots repair dropped state packets. Guests resubmit unacknowledged actions until the host confirms them. The host includes menu and hit events with authoritative state until recipients acknowledge delivery.

## Test

The offline co-op test runs two isolated game worlds and a simulated broker through the actual room protocol. After importing the project, run `godot --headless --audio-driver Dummy --path . --script res://tests/co_op.gd -- --verify` from the project folder. It uses temporary test profiles. Append `--live-relay` after `--verify` to run the game test against a real broker instead.

To explicitly test live connections, run `godot --headless --audio-driver Dummy --path . --script res://net/smoke_test.gd`. This opens two live connections, sends a synthetic targeted greeting and three 1 KiB round trips, then verifies host departure. It uses the configured broker and exits with code zero on success.

For the four-player transport test run `godot --headless --audio-driver Dummy --path . --script res://net/party_test.gd`. The test opens independent live connections in one process, exchanges a snapshot of four synthetic characters, verifies targeted replies, checks rejection of a fifth player and admits a replacement after one guest disconnects.
