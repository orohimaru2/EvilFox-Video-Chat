# Independent review · EvilFox Video Chat 3.0.0 BETA

## Независимая проверка

Это исходный код нативного клиента Windows x64 на FASM и дополнительного UDP-ретранслятора. Клиенты Electron и macOS в этот комплект не входят. Публикация кода позволяет провести проверку. Заключения независимого аудита здесь нет.

1. Скачайте архив конкретного коммита, запишите его идентификатор. Проверьте скрипты перед запуском. Работайте в чистой виртуальной машине без личных ключей и контактов.
2. Используйте FASM 1.73.35 с каталогом INCLUDE из того же комплекта. В PowerShell из корня репозитория запустите `./verify-build.ps1 -Fasm C:\fasm\FASM.EXE`. Если в архиве нет EXE, укажите файл для сравнения через `-Reference`. Для сборки без эталона используйте команды из README.
3. Скрипт не запускает приложение. Он проверяет SHA-256 эталона, собирает отдельный EXE и сравнивает все байты, кроме десяти полей времени PE и поля контрольной суммы PE. Файлы на диске при сравнении не изменяются. Смещения привязаны к этой сборке.
4. Для проверки поведения используйте два тестовых профиля Windows. Проверьте отказ в разрешениях камеры и микрофона, выключение микрофона, завершение показа экрана, отказ от обновления, очистку чата и удаление тестового контакта. Сопоставьте сетевую активность с кодом ниже. Не публикуйте действующие ключи и частные журналы.

## Scope and verification

This repository contains the native FASM Windows x64 client and the optional UDP relay. Electron and macOS clients are separate. Publication does not imply an independent security audit.

Download a specific commit and record its ID. Inspect the scripts first. Use a clean Windows VM and FASM 1.73.35 with its matching INCLUDE directory. Run `./verify-build.ps1 -Fasm C:\fasm\FASM.EXE`. For a source-only archive, provide the reference executable using `-Reference` or follow the manual README build. The script builds a separate executable without launching it. It checks the reference hash, validates the timestamps and compares all bytes except ten PE timestamps and the PE checksum. The comparison changes only in-memory copies. Offsets are specific to this binary. A match establishes build correspondence, not safety or publisher identity.

For runtime tests, use two disposable Windows profiles. Check denied camera and microphone access, mute, screen sharing termination, declining an update, chat cleanup and contact deletion. Compare observed network activity with the modules below. Keep real keys and private logs out of reports.

## SHA-256

| File | SHA-256 |
| --- | --- |
| EvilFoxNative.exe | `44CAF607181AC5A2A9B387395A47F5796DF524505A5E284B7F760827222DE15D` |
| FASM.EXE used locally | `7A67C0D0BEEBE8CC399166FAF2269B94E58EB2B99574AFEE0DC82E845B5EB509` |
| update.ps1 embedded verbatim, LF | `C7160B35421A7AA47943D73607881CD40CF7C1F3A110260030CB2DD7C6663B1F` |

Only EvilFoxNative.exe is the reference for this snapshot. Older EXE files in the repository are outside this comparison. Verify the compiler independently. The local hash documents the tool used.

## Карта кода / Source map

| Area | Files and review points |
| --- | --- |
| Win32 | main.asm, profile.inc, identity.inc, evilfox.ico, build-icon.ps1. The icon is an input. Regeneration is optional. |
| Local data | contacts*.inc, call-settings.inc, log.inc. Windows DPAPI protects the contact book. Inspect HKCU\Software\EvilFox\NativePreview, clipboard operations and %LOCALAPPDATA%\EvilFox\errors.log. |
| Calls and chat | voice.inc, voice-crypto.inc, chat.inc. Check shared key handling, session lifecycle, packet authentication and replay checks. |
| Network | discovery.inc, relay.inc, stun.inc, relay.mjs. Check LAN multicast, manually configured UDP relay and STUN. The optional relay uses Node.js built-ins and is separate from the EXE. |
| Media | audio.inc, devices*.inc, video.inc, mf-*.inc, jpeg.inc, hd-data.inc, screen.inc. Review permissions, frame handling and shutdown. |
| Updates | update.inc and update.ps1. The running client can contact GitHub. Review version checks, download verification and replacement after exit. |

Report issues through [GitHub](https://github.com/orohimaru2/EvilFox-Video-Chat/issues). Include the commit ID, build tools, observed behavior and a sanitized reproduction. Use private reporting for sensitive findings where available.
