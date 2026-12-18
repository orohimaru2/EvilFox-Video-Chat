# EvilFox Video Chat 3.0.0 BETA for Windows x64 (FASM)

[Русский](README.md) · **English** · [Source and build verification](AUDIT.md) · [Apache 2.0](LICENSE)

The native Windows client supports direct audio and video calls. Open `EvilFoxNative.exe` on Windows 10 or 11 x64. The client uses Windows system components. FASM is required to rebuild it.

## About the project

EvilFox Video Chat is a free, noncommercial project for personal communication. We want people to be able to stay in touch with loved ones, including in authoritarian countries and places where familiar communication tools are restricted.

We oppose companies profiting from users' vulnerable circumstances, for example by reselling access to the official free build. The [Apache License 2.0](LICENSE) governs use and distribution of the code and permits commercial use under its terms.

## Support and partnerships

Individuals and companies can [support EvilFox development](https://pay.lava.ru/w/2a8a8410-7fa8-4a5b-9c54-46cef561a2b6/link) voluntarily. If your company needs a separate client, [contact us on GitHub](https://github.com/orohimaru2/EvilFox-Video-Chat/issues/new) and describe your use case, required features, and target platforms.

We have yet to decide whether to release a separate commercial client for companies. Follow [GitHub Releases](https://github.com/orohimaru2/EvilFox-Video-Chat/releases) for project news.

Regards,

EvilFox

## Build

Open the folder containing `main.asm` in PowerShell and run the build command.

~~~powershell
$env:INCLUDE = 'C:\fasm\INCLUDE'
& 'C:\fasm\FASM.EXE' .\main.asm .\build-local.exe
~~~

## Features

- A native Win32 interface with a dark violet theme, color-coded call buttons, a connection indicator, and separate contact and call route panels.
- Paste or copy a peer ID, validate its format, and save one peer ID in your Windows profile.
- The app creates a persistent EvilFox ID beginning with `fox-` on first launch. Other FASM clients can find it on the same local network.
- **Support** opens the project's Lava support page in a browser.
- Adjust incoming call volume directly in EvilFox without changing the system volume.
- The controls below the call area let you test your microphone, see its peak level, and stop capture. During a call, you can mute the microphone while continuing to hear the other person.
- **Settings** includes language and audio options. Switch between Russian and English without restarting. The app saves your selection in your Windows profile.
- Set a nickname below the call area. In **Settings**, hide it from your tile, choose a PNG, JPEG, or BMP avatar, or restore the default. The app stores the profile and avatar path locally. If you move the image file, select it again.
- **UDP test** sends an IPv4 STUN request to `stun.l.google.com:19302` in the background and shows the IP address and port the server observed. A direct call still depends on the route between the two peers.

## Trusted contacts

1. Exchange native `fox-…` IDs and agree on a separate shared key for this pair. Open **Contacts** next to Settings. The dialog copies the current ID and key from the main window.
2. Enter a name, verify the peer ID and shared key, and select **Save**. Use **New** for another contact.
3. Select the entry and choose **Audio call** or **Video call**. The other person also starts the call on their side. Calls are not answered automatically.

The book stores up to 64 contacts protected by Windows DPAPI for your user profile. Saved keys are never displayed. To rename an entry, leave the key blank. To replace the key, enter a new one and confirm. Removing an entry deletes it from your book. Change the shared key on both clients to retire the old key. Manual calling remains available.

## Automatic routing and audio

With a peer EvilFox ID, the client first looks for the other person on
the local network. If the call has not connected after about six seconds,
the client tries a saved relay when available. With no peer ID, it can
use the saved relay immediately. Both participants need the same shared key.

Before calling, open **Settings** and choose **Microphone**, **Headphones and speakers**, or **Webcam**. Reopen Settings to refresh the list. The app saves devices by name. If one is missing, select another device or choose Automatic. Identically named devices may be indistinguishable.

- Speak during the microphone test. Zero can mean silence.
- Play a test sound and listen for it in the selected headphones. The app checks playback completion.
- Select **Preview camera** or **Video on** before calling. The local preview ends when you select **Stop** or start a call.

In automatic mode the client opens the default Windows communications devices and falls
back to the regular Windows default devices if necessary. It selects the
devices again when the microphone reopens or a new call starts. Use
the slider or **−** and **+** in **EvilFox audio** to adjust incoming volume from 0 to 100%. The client saves the level in your profile.

## Call by EvilFox ID on a local network

1. Exchange EvilFox IDs. Enter the other person's ID on both clients and leave the IPv4 field blank.
2. On one client, select **Generate** next to **Shared key**. Send the key over a private channel and paste it into **Shared key** on the other client.
3. On both clients, select **Audio call** or **Video call**. The app discovers the address and port automatically. The local network must allow IPv4 multicast between devices.

## Call over the internet through a relay

1. On a publicly reachable IPv4 server with Node.js, run `node relay.mjs`.
   Allow inbound UDP 45671 in the firewall and hosting settings. Set
   `EVILFOX_RELAY_PORT` before starting the server to use a different port.
2. In both clients, open **Settings → Advanced network settings** and enter `relay:SERVER_IP` in the IPv4 field, for example
   `relay:203.0.113.10`, replacing the example with your server's address.
   Set **Peer port** to the relay's UDP port. The client picks its own
   local port. Participants do not need to forward ports if outbound
   UDP to the server is available.
3. On one client, select **Generate** next to **Shared key**. Send the
   new random key to the other person privately. Both clients must use
   the same relay address, port, and key. Select **Audio call** or
   **Video call** on both devices.

After a successful call, the client remembers the relay for automatic routing. Use **Settings → Forget saved relay** to clear it. For manual direct IPv4, first open **Advanced network settings**.

The relay forwards encrypted packets. It does not receive the
encryption key. The relay operator can see participant IP addresses
and traffic metadata. This mode requires UDP access to the relay.

## Call directly over IPv4

1. Start `EvilFoxNative.exe` on both computers and enter the other person's IPv4 address. On the same network, use their local address. Over the internet, the UDP endpoints must be reachable. A router may require UDP port forwarding.
2. Enter your local UDP port and the peer port. On separate computers you can leave both at `45671`. For two instances on one computer, use `127.0.0.1` and different ports, such as `45671` and `45672`. Swap the local and peer ports in the second instance.
3. On one client, select **Generate** next to **Shared key**. Send the copied key over a private channel and paste it into **Shared key** on the other client. AES-128-GCM encrypts and authenticates audio and call commands. Generate a fresh random key for each call.
4. On both clients, select **Audio call** or **Video call**. The microphone starts sending audio after the call connects. Use **Mute mic** to stop sending your audio or **Hang up** to end the call and notify the other person. After a connection loss, the client pauses capture and waits up to three minutes for the connection to recover.

You can turn the camera and microphone on or off independently. Automatic mode prefers Windows Media Foundation and tries Video for Windows (AVICap) if no modern camera is listed. The app requires Windows media components. Media Foundation preview uses a centered 4:3 crop at 640 × 480. Updated clients send JPEG at up to 640 × 480 and 5 fps, falling back to 128 × 96 for older clients or oversized frames. Use **Settings → Webcam → Flip vertically** before calling to correct the orientation. If the camera is unavailable, the audio call continues. After a connection loss, turn the camera back on manually.

On two 3.0.0 BETA clients, open Chat below the video and press Enter to send up to 300 UTF-16 code units. Sent messages appear after acknowledgement. History clears when the call ends.

Screen shares the entire primary monitor including notifications after confirmation, replacing camera video at 128 × 96 and up to 5 fps. Hide sensitive information first. Stop restores the previous camera mode. Sharing stops on disconnection.

ID discovery works on the local network. Calls between networks can use a relay or a reachable peer IPv4 address and UDP port. Global ID discovery, automatic NAT traversal, calls with the Electron client, and file transfers are unavailable in this build.

## Windows updates

The client checks [GitHub Releases](https://github.com/orohimaru2/EvilFox-Video-Chat/releases) on startup and every six hours while it is open. You can also choose **Settings → Check for updates**.

- **Install on exit** downloads the release and checks the file size, the SHA-256 digest from GitHub, and the version embedded in the EXE. You can keep using the client until you exit. The next launch opens the new version.
- **Skip this version** saves your choice in your Windows profile. The client offers a newer version when one becomes available.
- **Later** postpones the decision until the next check.

A public release must include an uploaded `EvilFoxNative.exe` with a SHA-256 digest in GitHub's release metadata. Use a tag such as `v2.0.1` or `v3.0.0-beta` and matching version information in the EXE. Updates use Windows PowerShell and require write access to the client folder.

## Error log

Choose **Settings → Open error log**. The first recorded failure
creates `%LOCALAPPDATA%\EvilFox\errors.log`. Each entry includes a UTC
timestamp, the operation that failed, and a numeric code when Windows
or the network service provides one. The log covers connection, relay,
STUN, camera, audio, and update errors.

The log stays on the device. It contains no call keys, peer IDs,
network addresses, or call content. Once it reaches 256 KiB, the next
entry starts the file over.

### Checking the contact ID and shared key

Discovery requires the other client's `fox-` ID followed by 32 hex digits. Both clients use the same 32-digit hex key. Spaces and letter case are ignored.

Older log entries with code 0 have no detailed reason. For `call.invalid_peer_id` and `call.invalid_key_format`, 1 means empty, 2 means wrong length or prefix, and 3 means invalid character. For IDs, 4 means your own ID, 5 means no local ID, and 6 means a main client ID. For keys, 4 means a contact ID was pasted instead.