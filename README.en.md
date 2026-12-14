# EvilFox Video Chat 2.1.0 for Windows x64 (FASM)

[Русский](README.md) · **English**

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
& 'C:\fasm\FASM.EXE' .\main.asm .\EvilFoxNative.exe
~~~

## Features

- A native Win32 interface with a dark violet theme, color-coded call buttons, a connection indicator, and separate contact and call route panels.
- Paste or copy a peer ID, validate its format, and save one peer ID in your Windows profile.
- The app creates a persistent EvilFox ID beginning with `fox-` on first launch. Other FASM clients can find it on the same local network.
- **Support** opens the project's Lava support page in a browser.
- **Sound** and **Mixer** open Windows audio settings. **Share screen** is currently disabled.
- The controls below the call area let you test your microphone, see its peak level, and stop capture. During a call, you can mute the microphone while continuing to hear the other person.
- **Settings** includes language and audio options. Switch between Russian and English without restarting. The app saves your selection in your Windows profile.
- Set a nickname below the call area. In **Settings**, hide it from your tile, choose a PNG, JPEG, or BMP avatar, or restore the default. The app stores the profile and avatar path locally. If you move the image file, select it again.
- **UDP test** sends an IPv4 STUN request to `stun.l.google.com:19302` in the background and shows the IP address and port the server observed. A direct call still depends on the route between the two peers.

## Call by EvilFox ID on a local network

1. Exchange EvilFox IDs. Enter the other person's ID on both clients and leave the IPv4 field blank.
2. On one client, select **Generate** next to **Shared key**. Send the key over a private channel and paste it into **Shared key** on the other client.
3. On both clients, select **Audio call** or **Video call**. The app discovers the address and port automatically. The local network must allow IPv4 multicast between devices.

## Call directly over IPv4

1. Start `EvilFoxNative.exe` on both computers and enter the other person's IPv4 address. On the same network, use their local address. Over the internet, the UDP endpoints must be reachable. A router may require UDP port forwarding.
2. Enter your local UDP port and the peer port. On separate computers you can leave both at `45671`. For two instances on one computer, use `127.0.0.1` and different ports, such as `45671` and `45672`. Swap the local and peer ports in the second instance.
3. On one client, select **Generate** next to **Shared key**. Send the copied key over a private channel and paste it into **Shared key** on the other client. AES-128-GCM encrypts and authenticates audio and call commands. Generate a fresh random key for each call.
4. On both clients, select **Audio call** or **Video call**. The microphone starts sending audio after the call connects. Use **Mute mic** to stop sending your audio or **Hang up** to end the call and notify the other person. After a connection loss, the client pauses capture and waits up to three minutes for the connection to recover.

You can turn the camera and microphone on or off independently. Video requires a camera compatible with Windows Video for Windows (AVICap) and runs at up to five frames per second at 128 × 96. If the camera is unavailable, the audio call continues. After a connection loss, turn the camera back on manually.

ID discovery works on the local network. Calls between networks require a reachable IPv4 address and UDP port. Global ID discovery, automatic NAT traversal, calls with the Electron client, screen sharing, chat, and file transfers are unavailable in this build.

## Windows updates

The client checks [GitHub Releases](https://github.com/orohimaru2/EvilFox-Video-Chat/releases) on startup and every six hours while it is open. You can also choose **Settings → Check for updates**.

- **Install on exit** downloads the release and checks the file size, the SHA-256 digest from GitHub, and the version embedded in the EXE. You can keep using the client until you exit. The next launch opens the new version.
- **Skip this version** saves your choice in your Windows profile. The client offers a newer version when one becomes available.
- **Later** postpones the decision until the next check.

A public release must include an uploaded `EvilFoxNative.exe` with a SHA-256 digest in GitHub's release metadata. Use a tag such as `v2.0.1` or `v2.0.1-beta` and matching version information in the EXE. Updates use Windows PowerShell and require write access to the client folder.
