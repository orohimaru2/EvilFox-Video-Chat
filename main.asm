format PE64 GUI 6.0
entry start
include 'win64a.inc'
include 'encoding/utf8.inc'

ID_PASTE = 100
ID_SAVE = 101
ID_COPY = 102
ID_DONATE = 103
ID_STUN = 104
ID_SOUND = 105
ID_MIXER = 106
ID_SHARE = 107
ID_SETTINGS = 108
ID_RUSSIAN = 109
ID_ENGLISH = 110
ID_AVATAR = 111
ID_RESET_AVATAR = 112
ID_SAVE_NICK = 113
ID_HIDE_NICK = 114
ID_COPY_OWN = 115
ID_MIC_TEST = 116
ID_MIC_MUTE = 117
ID_AUDIO_CALL = 118
ID_VIDEO_CALL = 119
ID_CAMERA = 120
ID_HANGUP = 121
ID_MIC_STATUS = 122
ID_VOICE_IP = 123
ID_VOICE_LOCAL = 124
ID_VOICE_REMOTE = 125
ID_VOICE_STATUS = 126
ID_VOICE_KEY = 127
ID_VOICE_GENERATE = 128
ID_OWN_EDIT = 129
ID_PEER_EDIT = 130
ID_KEY_CAPTION = 131
ID_UPDATE_CHECK = 132
WM_STUN_DONE = 8001h
CURRENT_USER = 0FFFFFFFF80000001h
BACKGROUND = 1D1411h
FOREGROUND = 0FAF4F4h
MINT = 0CDECA7h
CARD = 302224h
FIELD = 24191Bh
SELF_TILE = 51334Ah
OUTLINE = 4E3746h
MUTED = 0C9B8C8h
BUTTON = 49334Ah
BUTTON_PUSHED = 634565h
BUTTON_DISABLED = 382A38h
INK = 26191Eh
ACCENT = 0FFBCDFh
DANGER = 50416Ch
CAUTION = 0A9C7FFh
DIMMED = 0A894A7h

macro paint_box color, left, top, right, bottom, radius
{
    invoke SelectObject, rsi, [color]
    invoke RoundRect, rsi, left, top, right, bottom, radius, radius
}

macro paint_label label, left, top, right, bottom, flags
{
    mov [paint_rect.left], left
    mov [paint_rect.top], top
    mov [paint_rect.right], right
    mov [paint_rect.bottom], bottom
    mov eax, [ui_language]
    mov rdx, [label+rax*8]
    invoke DrawTextW, rsi, rdx, -1, paint_rect, flags or DT_SINGLELINE
}

macro control class, caption, style, x, y, width, height, identifier, output
{
    mov eax, [ui_language]
    mov r8, [caption+rax*8]
    invoke CreateWindowExW, 0, class, r8, WS_CHILD or WS_VISIBLE or style, \
           x, y, width, height, [hwnd], identifier, [instance], 0
    test rax, rax
    jz .creation_failed
    if ~ output eq 0
        mov [output], rax
    end if
    invoke SendMessageW, rax, WM_SETFONT, [body_font], 0
}

macro bilingual label, russian, english
{
    local ru, en
    label dq ru, en
    ru du russian, 0
    en du english, 0
}

macro status label
{
    mov [current_status], label
    call render_status
}

section '.text' code readable executable
start:
    sub rsp, 8
    invoke GetModuleHandleW, 0
    mov [instance], rax
    mov [window_class.hInstance], rax
    invoke LoadIconW, [instance], 1
    mov [window_class.hIcon], rax
    mov [window_class.hIconSm], rax
    invoke GdiplusStartup, gdiplus_token, gdiplus_input, 0
    invoke RegGetValueW, CURRENT_USER, settings_path, language_value, 10h, 0, ui_language, language_bytes
    cmp [ui_language], 1
    jbe @f
    mov [ui_language], 0
@@:
    invoke CreateFontW, -16, 0, 0, 0, 400, 0, 0, 0, 1, 0, 0, 5, 0, face
    mov [body_font], rax
    invoke CreateFontW, -17, 0, 0, 0, 650, 0, 0, 0, 1, 0, 0, 5, 0, face
    mov [section_font], rax
    invoke CreateFontW, -34, 0, 0, 0, 650, 0, 0, 0, 1, 0, 0, 5, 0, face
    mov [heading_font], rax
    invoke CreateFontW, -15, 0, 0, 0, 400, 0, 0, 0, 1, 0, 0, 5, 0, icon_face
    mov [icon_font], rax
    invoke CreateFontW, -30, 0, 0, 0, 400, 0, 0, 0, 1, 0, 0, 5, 0, icon_face
    mov [stage_icon_font], rax
    invoke CreateSolidBrush, BACKGROUND
    test rax, rax
    jz failed
    mov [window_class.hbrBackground], rax
    invoke CreateSolidBrush, CARD
    mov [card_brush], rax
    invoke CreateSolidBrush, SELF_TILE
    mov [self_brush], rax
    invoke CreateSolidBrush, 59395Ah
    mov [stage_outer_brush], rax
    invoke CreateSolidBrush, OUTLINE
    mov [outline_brush], rax
    invoke CreateSolidBrush, MINT
    mov [mint_brush], rax
    invoke CreateSolidBrush, BUTTON
    mov [button_brush], rax
    invoke CreateSolidBrush, BUTTON_PUSHED
    mov [pressed_brush], rax
    invoke CreateSolidBrush, BUTTON_DISABLED
    mov [disabled_brush], rax
    invoke CreateSolidBrush, ACCENT
    mov [accent_brush], rax
    invoke CreateSolidBrush, DANGER
    mov [danger_brush], rax
    invoke CreateSolidBrush, FIELD
    mov [field_brush], rax
    invoke CreateSolidBrush, CAUTION
    mov [caution_brush], rax
    invoke LoadCursorW, 0, IDC_ARROW
    mov [window_class.hCursor], rax
    invoke RegisterClassExW, window_class
    test eax, eax
    jz failed
    invoke CreateWindowExW, 0, class_name, window_title, WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX or WS_CLIPCHILDREN, \
           CW_USEDEFAULT, CW_USEDEFAULT, 1056, 778, 0, 0, [instance], 0
    test rax, rax
    jz failed
    mov [main_window], rax
    invoke ShowWindow, rax, SW_SHOWNORMAL
    if ~ defined TEST_SETTINGS
        invoke SetTimer, [main_window], UPDATE_TIMER, 7000, 0
    end if
.messages:
    invoke GetMessageW, msg, 0, 0, 0
    test eax, eax
    js failed
    jz .finished
    invoke IsDialogMessageW, [main_window], msg
    test eax, eax
    jnz .messages
    invoke TranslateMessage, msg
    invoke DispatchMessageW, msg
    jmp .messages
.finished:
    cmp [avatar_image], 0
    je @f
    invoke GdipDisposeImage, [avatar_image]
@@:
    cmp [gdiplus_token], 0
    je @f
    invoke GdiplusShutdown, [gdiplus_token]
@@:
    invoke DeleteObject, [body_font]
    invoke DeleteObject, [heading_font]
    invoke DeleteObject, [section_font]
    invoke DeleteObject, [accent_brush]
    invoke DeleteObject, [danger_brush]
    invoke DeleteObject, [field_brush]
    invoke DeleteObject, [caution_brush]
    invoke DeleteObject, [icon_font]
    invoke DeleteObject, [stage_icon_font]
    invoke DeleteObject, [window_class.hbrBackground]
    invoke DeleteObject, [card_brush]
    invoke DeleteObject, [self_brush]
    invoke DeleteObject, [stage_outer_brush]
    invoke DeleteObject, [outline_brush]
    invoke DeleteObject, [mint_brush]
    invoke DeleteObject, [button_brush]
    invoke DeleteObject, [pressed_brush]
    invoke DeleteObject, [disabled_brush]
    cmp [update_process], 0
    je @f
    invoke CloseHandle, [update_process]
@@:
    invoke ExitProcess, 0
failed:
    invoke MessageBoxW, 0, start_error, window_title, MB_ICONERROR
    invoke ExitProcess, 1

proc window_proc uses rbx rsi rdi, hwnd, event, wparam, lparam
    mov [hwnd], rcx
    mov [event], rdx
    mov [wparam], r8
    mov [lparam], r9
    cmp edx, WM_CREATE
    je .create
    cmp edx, WM_COMMAND
    je .command
    cmp edx, WM_CTLCOLORSTATIC
    je .color
    cmp edx, WM_CTLCOLOREDIT
    je .color
    cmp edx, WM_ERASEBKGND
    je .background_handled
    cmp edx, WM_PAINT
    je .paint
    cmp edx, WM_DRAWITEM
    je .draw_button
    cmp edx, WM_STUN_DONE
    je .stun_done
    cmp edx, WM_TIMER
    je .timer
    cmp edx, WM_DESTROY
    je .quit
.default:
    invoke DefWindowProcW, [hwnd], [event], [wparam], [lparam]
    ret
.create:
    invoke DwmSetWindowAttribute, [hwnd], 20, dark_mode, 4
    invoke DwmSetWindowAttribute, [hwnd], 35, title_color, 4
    control static_class, own_label, SS_LEFT, 737, 148, 262, 24, 0, own_caption
    control edit_class, empty, WS_BORDER or WS_TABSTOP or ES_AUTOHSCROLL or ES_READONLY, 737, 174, 157, 29, ID_OWN_EDIT, own_edit
    control button_class, own_copy_label, WS_TABSTOP or BS_OWNERDRAW, 903, 174, 96, 29, ID_COPY_OWN, own_copy_button
    control static_class, id_label, SS_LEFT, 737, 217, 262, 24, 0, peer_label
    control edit_class, empty, WS_BORDER or WS_TABSTOP or ES_AUTOHSCROLL, 737, 243, 262, 29, ID_PEER_EDIT, peer_edit
    control button_class, paste_label, WS_TABSTOP or BS_OWNERDRAW, 737, 281, 125, 32, ID_PASTE, 0
    control button_class, copy_label, WS_TABSTOP or BS_OWNERDRAW, 874, 281, 125, 32, ID_COPY, 0
    control button_class, save_label, WS_TABSTOP or BS_OWNERDRAW, 737, 322, 262, 34, ID_SAVE, 0
    control static_class, help_label, SS_LEFT, 746, 385, 244, 62, 0, status_label
    control button_class, donate_label, WS_TABSTOP or BS_OWNERDRAW, 737, 470, 126, 33, ID_DONATE, 0
    control button_class, stun_label, WS_TABSTOP or BS_OWNERDRAW, 872, 470, 127, 33, ID_STUN, stun_button
    control button_class, sound_label, WS_TABSTOP or BS_OWNERDRAW, 308, 511, 105, 35, ID_SOUND, 0
    control button_class, mixer_label, WS_TABSTOP or BS_OWNERDRAW, 422, 511, 106, 35, ID_MIXER, 0
    control button_class, share_label, WS_DISABLED or BS_OWNERDRAW, 537, 511, 148, 35, ID_SHARE, 0
    control button_class, settings_label, WS_TABSTOP or BS_OWNERDRAW, 841, 45, 176, 36, ID_SETTINGS, settings_button
    control static_class, nick_label, SS_LEFT, 45, 579, 125, 25, 0, nick_caption
    control edit_class, empty, WS_BORDER or WS_TABSTOP or ES_AUTOHSCROLL, 181, 573, 350, 31, 0, nick_edit
    control button_class, nick_save_label, WS_TABSTOP or BS_OWNERDRAW, 541, 573, 160, 32, ID_SAVE_NICK, 0
    control button_class, mic_test_label, WS_TABSTOP or BS_OWNERDRAW, 41, 631, 179, 33, ID_MIC_TEST, mic_test_button
    control button_class, mic_mute_label, WS_TABSTOP or BS_OWNERDRAW, 228, 631, 173, 33, ID_MIC_MUTE, mic_mute_button
    control static_class, mic_idle_label, SS_LEFT, 415, 637, 273, 24, ID_MIC_STATUS, mic_status
    control button_class, audio_call_label, WS_TABSTOP or BS_OWNERDRAW, 41, 673, 153, 35, ID_AUDIO_CALL, voice_call_button
    control button_class, video_call_label, WS_TABSTOP or BS_OWNERDRAW, 205, 673, 153, 35, ID_VIDEO_CALL, video_call_button
    control button_class, camera_label, WS_DISABLED or BS_OWNERDRAW, 369, 673, 153, 35, ID_CAMERA, video_camera_button
    control button_class, hangup_label, WS_DISABLED or BS_OWNERDRAW, 533, 673, 153, 35, ID_HANGUP, voice_end_button
    control static_class, voice_ip_label, SS_LEFT, 737, 544, 262, 22, 0, voice_ip_caption
    control edit_class, empty, WS_BORDER or WS_TABSTOP or ES_AUTOHSCROLL, 737, 566, 262, 27, ID_VOICE_IP, voice_ip_edit
    control static_class, voice_local_label, SS_LEFT, 737, 595, 125, 21, 0, voice_local_caption
    control static_class, voice_remote_label, SS_LEFT, 874, 595, 125, 21, 0, voice_remote_caption
    control edit_class, empty, WS_BORDER or WS_TABSTOP or ES_NUMBER, 737, 615, 125, 25, ID_VOICE_LOCAL, voice_local_edit
    control edit_class, empty, WS_BORDER or WS_TABSTOP or ES_NUMBER, 874, 615, 125, 25, ID_VOICE_REMOTE, voice_remote_edit
    control static_class, voice_key_label, SS_LEFT, 737, 641, 262, 20, ID_KEY_CAPTION, voice_key_caption
    control edit_class, empty, WS_BORDER or WS_TABSTOP or ES_AUTOHSCROLL, 737, 659, 133, 26, ID_VOICE_KEY, voice_key_edit
    control button_class, voice_generate_label, WS_TABSTOP or BS_OWNERDRAW, 875, 659, 124, 26, ID_VOICE_GENERATE, voice_generate_button
    control static_class, voice_idle_label, SS_LEFT, 737, 689, 262, 38, ID_VOICE_STATUS, voice_status
    invoke SendMessageW, [voice_key_edit], EM_SETLIMITTEXT, 33, 0
    mov eax, [ui_language]
    invoke SetWindowTextW, [voice_key_caption], qword [voice_key_label+rax*8]
    invoke SetWindowTextW, [voice_local_edit], voice_default_port
    invoke SetWindowTextW, [voice_remote_edit], voice_default_port
    invoke SendMessageW, [voice_ip_edit], EM_SETLIMITTEXT, 15, 0
    invoke SendMessageW, [voice_local_edit], EM_SETLIMITTEXT, 5, 0
    invoke SendMessageW, [voice_remote_edit], EM_SETLIMITTEXT, 5, 0
    invoke SendMessageW, [nick_edit], EM_SETLIMITTEXT, 32, 0
    call load_profile
    invoke SetWindowTextW, [nick_edit], nickname
    call ensure_local_id
    test eax, eax
    jz .identity_error
    invoke SetWindowTextW, [own_edit], local_id
    jmp .load_peer
.identity_error:
    invoke EnableWindow, [own_copy_button], 0
    status own_error
.load_peer:
    invoke SendMessageW, [peer_edit], EM_SETLIMITTEXT, 256, 0
    invoke RegGetValueW, CURRENT_USER, settings_path, value_name, 2, 0, peer_buffer, peer_bytes
    test eax, eax
    jnz .done
    invoke SetWindowTextW, [peer_edit], peer_buffer
    jmp .done
.creation_failed:
    mov rax, -1
    ret
.background_handled:
    mov eax, 1
    ret
.paint:
    invoke BeginPaint, [hwnd], paint_state
    mov rsi, rax
    invoke GdiGradientFill, rsi, window_gradient, 2, gradient_edges, 1, 0
    invoke GetStockObject, 8
    invoke SelectObject, rsi, rax
    paint_box outline_brush, 24, 99, 702, 557, 28
    paint_box card_brush, 25, 100, 701, 556, 28
    paint_box outline_brush, 721, 99, 1017, 509, 28
    paint_box card_brush, 722, 100, 1016, 508, 28
    paint_box field_brush, 737, 375, 999, 454, 16
    paint_box outline_brush, 24, 563, 702, 615, 18
    paint_box card_brush, 25, 564, 701, 614, 18
    paint_box outline_brush, 721, 516, 1017, 730, 18
    paint_box card_brush, 722, 517, 1016, 729, 18
    paint_box outline_brush, 24, 620, 702, 716, 18
    paint_box card_brush, 25, 621, 701, 715, 18
    invoke SaveDC, rsi
    mov ebx, eax
    invoke CreateRoundRectRgn, 32, 107, 693, 501, 22, 22
    mov rdi, rax
    invoke SelectClipRgn, rsi, rdi
    invoke GdiGradientFill, rsi, stage_gradient, 2, gradient_edges, 1, 1
    invoke RestoreDC, rsi, ebx
    invoke DeleteObject, rdi
    cmp [video_remote_visible], 0
    je .stage_pattern
    invoke StretchDIBits, rsi, 104, 108, 520, 390, 0, 0, VIDEO_WIDTH, VIDEO_HEIGHT, video_remote_pixels, video_display_format, 0, 00CC0020h
    jmp .no_remote_video
.stage_pattern:
    mov ebx, 151
.pattern_row:
    mov edi, 60
.pattern_dot:
    invoke SetPixelV, rsi, edi, ebx, 64476Bh
    add edi, 27
    cmp edi, 680
    jb .pattern_dot
    add ebx, 24
    cmp ebx, 491
    jb .pattern_row
.no_remote_video:
    paint_box outline_brush, 539, 392, 678, 487, 18
    paint_box self_brush, 540, 393, 677, 486, 16
    cmp [video_ready], 0
    je .self_avatar
    invoke StretchDIBits, rsi, 550, 397, 116, 87, 0, 0, VIDEO_WIDTH, VIDEO_HEIGHT, video_local_pixels, video_display_format, 0, 00CC0020h
    jmp .stage_icon
.self_avatar:
    fastcall draw_avatar, rsi
.stage_icon:
    cmp [video_remote_visible], 0
    jne .stage_chrome
    paint_box self_brush, 309, 184, 418, 293, 109
    paint_box stage_outer_brush, 314, 189, 413, 288, 99
    paint_box self_brush, 319, 194, 408, 283, 89
    paint_box card_brush, 327, 202, 400, 275, 73
    invoke SelectObject, rsi, [stage_icon_font]
    invoke SetBkMode, rsi, TRANSPARENT
    invoke SetTextColor, rsi, ACCENT
    paint_label stage_camera_icon, 327, 202, 400, 275, DT_CENTER or DT_VCENTER
.stage_chrome:
    invoke DrawIconEx, rsi, 24, 14, [window_class.hIcon], 24, 24, 0, 0, 3
    paint_box card_brush, 43, 117, 190, 150, 13
    cmp [voice_connected], 0
    jne .live_dot
    cmp [voice_socket], -1
    jne .pending_dot
    paint_box self_brush, 44, 525, 52, 533, 8
    jmp .status_dot
.live_dot:
    paint_box mint_brush, 44, 525, 52, 533, 8
    jmp .status_dot
.pending_dot:
    paint_box caution_brush, 44, 525, 52, 533, 8
.status_dot:
    invoke SelectObject, rsi, [body_font]
    invoke SetBkMode, rsi, TRANSPARENT
    invoke SetTextColor, rsi, ACCENT
    paint_label heading, 57, 18, 650, 40, DT_LEFT
    invoke SelectObject, rsi, [section_font]
    paint_label panel_heading, 737, 115, 998, 146, DT_LEFT
    paint_label route_heading, 737, 523, 998, 544, DT_LEFT
    invoke SetTextColor, rsi, FOREGROUND
    invoke SelectObject, rsi, [heading_font]
    paint_label preview_label, 24, 46, 680, 90, DT_LEFT
    invoke SelectObject, rsi, [body_font]
    paint_label peer_caption, 55, 125, 185, 151, DT_LEFT
    paint_box field_brush, 550, 456, 667, 481, 10
    cmp [nick_hidden], 0
    jne .self_default
    cmp word [nickname], 0
    je .self_default
    paint_label nickname_label, 552, 460, 667, 484, DT_CENTER or DT_END_ELLIPSIS or DT_NOPREFIX
    jmp .self_painted
.self_default:
    paint_label self_caption, 552, 460, 667, 484, DT_CENTER
.self_painted:
    cmp [video_remote_visible], 0
    jne .stage_footer
    cmp [voice_connected], 0
    jne .active_voice
    paint_label room_label, 49, 304, 677, 335, DT_CENTER
    invoke SetTextColor, rsi, MUTED
    paint_label room_note, 49, 337, 677, 362, DT_CENTER
    jmp .stage_footer
.active_voice:
    paint_label voice_live_label, 49, 304, 677, 335, DT_CENTER
.stage_footer:
    invoke SetTextColor, rsi, MUTED
    cmp [voice_connected], 0
    jne .footer_live
    cmp [voice_reconnecting], 0
    jne .footer_reconnecting
    cmp [voice_socket], -1
    jne .footer_pending
    paint_label footer_ready, 62, 516, 298, 542, DT_LEFT or DT_VCENTER
    jmp .end_paint
.footer_live:
    invoke SetTextColor, rsi, MINT
    paint_label footer_live, 62, 516, 298, 542, DT_LEFT or DT_VCENTER
    jmp .end_paint
.footer_reconnecting:
    invoke SetTextColor, rsi, CAUTION
    paint_label footer_reconnecting, 62, 516, 298, 542, DT_LEFT or DT_VCENTER
    jmp .end_paint
.footer_pending:
    invoke SetTextColor, rsi, CAUTION
    paint_label footer_pending, 62, 516, 298, 542, DT_LEFT or DT_VCENTER
.end_paint:
    invoke EndPaint, [hwnd], paint_state
    jmp .done
.draw_button:
    mov rbx, [lparam]
    cmp dword [rbx], 4
    jne .default
    mov rsi, [rbx+32]
    lea rdx, [rbx+40]
    mov r8, [card_brush]
    cmp dword [rbx+4], ID_SETTINGS
    je .background_button
    jmp @f
.background_button:
    mov r8, [window_class.hbrBackground]
@@:
    invoke FillRect, rsi, rdx, r8
    invoke GetStockObject, 8
    invoke SelectObject, rsi, rax
    mov rax, [button_brush]
    test dword [rbx+16], 4
    jnz .disabled_button
    test dword [rbx+16], 1
    jnz .pressed_button
    mov ecx, [rbx+4]
    cmp ecx, ID_VIDEO_CALL
    je .primary_button
    cmp ecx, ID_AUDIO_CALL
    je .audio_button
    cmp ecx, ID_HANGUP
    je .danger_button
    cmp ecx, ID_MIC_MUTE
    jne .camera_face
    cmp [mic_muted], 0
    jne .danger_button
.camera_face:
    cmp ecx, ID_CAMERA
    jne .button_bg
    cmp [video_camera], 0
    je .button_bg
    jmp .audio_button
.primary_button:
    mov rax, [accent_brush]
    jmp .button_bg
.audio_button:
    mov rax, [mint_brush]
    jmp .button_bg
.danger_button:
    mov rax, [danger_brush]
    jmp .button_bg
.pressed_button:
    mov rax, [pressed_brush]
    jmp .button_bg
.disabled_button:
    mov rax, [disabled_brush]
.button_bg:
    invoke SelectObject, rsi, rax
    invoke RoundRect, rsi, dword [rbx+40], dword [rbx+44], dword [rbx+48], dword [rbx+52], 12, 12
    invoke SelectObject, rsi, [body_font]
    invoke SetBkMode, rsi, TRANSPARENT
    mov eax, FOREGROUND
    test dword [rbx+16], 4
    jz @f
    mov eax, DIMMED
    jmp .button_text
@@:
    test dword [rbx+16], 1
    jnz .button_text
    mov ecx, [rbx+4]
    cmp ecx, ID_VIDEO_CALL
    je .button_ink
    cmp ecx, ID_AUDIO_CALL
    je .button_ink
    cmp ecx, ID_CAMERA
    jne .button_text
    cmp [video_camera], 0
    je .button_text
.button_ink:
    mov eax, INK
.button_text:
    invoke SetTextColor, rsi, eax
    mov eax, [rbx+4]
    sub eax, ID_PASTE
    cmp eax, ID_UPDATE_CHECK
    je .update_check
    cmp eax, ID_VOICE_GENERATE - ID_PASTE
    ja .plain_text
    mov ax, [button_icons+rax*2]
    cmp dword [rbx+4], ID_MIC_MUTE
    jne .glyph_ready
    cmp [mic_muted], 0
    je .glyph_ready
    mov ax, 0EC54h
.glyph_ready:
    test ax, ax
    jz .plain_text
    mov [button_glyph], ax
    mov eax, [rbx+40]
    add eax, 9
    mov [paint_rect.left], eax
    add eax, 19
    mov [paint_rect.right], eax
    mov eax, [rbx+44]
    mov [paint_rect.top], eax
    mov eax, [rbx+52]
    mov [paint_rect.bottom], eax
    invoke SelectObject, rsi, [icon_font]
    invoke DrawTextW, rsi, button_glyph, 1, paint_rect, DT_CENTER or DT_VCENTER or DT_SINGLELINE
    invoke SelectObject, rsi, [body_font]
    mov eax, [rbx+40]
    add eax, 28
    mov [paint_rect.left], eax
    mov eax, [rbx+48]
    sub eax, 7
    mov [paint_rect.right], eax
    lea rdi, [paint_rect]
    jmp .draw_label
.plain_text:
    lea rdi, [rbx+40]
.draw_label:
    invoke GetWindowTextW, qword [rbx+24], button_text, 64
    invoke DrawTextW, rsi, button_text, -1, rdi, DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS
    test dword [rbx+16], 10h
    jz @f
    mov rax, [rbx+40]
    mov [paint_rect], rax
    mov rax, [rbx+48]
    mov qword [paint_rect+8], rax
    invoke InflateRect, paint_rect, -4, -4
    invoke DrawFocusRect, rsi, paint_rect
@@:
    mov eax, 1
    ret
.command:
    movzx eax, word [wparam]
    cmp eax, ID_PASTE
    je .paste
    cmp eax, ID_SAVE
    je .save
    cmp eax, ID_COPY
    je .copy
    cmp eax, ID_COPY_OWN
    je .copy_own
    cmp eax, ID_STUN
    je .stun
    cmp eax, ID_SOUND
    je .sound
    cmp eax, ID_MIXER
    je .mixer
    cmp eax, ID_SETTINGS
    je .settings
    cmp eax, ID_AVATAR
    je .avatar
    cmp eax, ID_RESET_AVATAR
    je .reset_avatar
    cmp eax, ID_SAVE_NICK
    je .save_nick
    cmp eax, ID_HIDE_NICK
    je .hide_nick
    cmp eax, ID_RUSSIAN
    je .language
    cmp eax, ID_ENGLISH
    je .language
    cmp eax, ID_UPDATE_CHECK
    je .update_check
    cmp eax, ID_VOICE_GENERATE
    je .voice_generate
    cmp eax, ID_VIDEO_CALL
    je .start_video
    cmp eax, ID_CAMERA
    je .camera
    cmp eax, ID_AUDIO_CALL
    je .start_audio
    cmp eax, ID_HANGUP
    je .voice_end
    cmp eax, ID_MIC_TEST
    je .mic_test
    cmp eax, ID_MIC_MUTE
    je .mic_mute
    cmp eax, ID_DONATE
    jne .default
    invoke ShellExecuteW, [hwnd], 0, donation_url, 0, 0, SW_SHOWNORMAL
    cmp rax, 32
    ja .done
    status donate_error
    jmp .done
.update_check:
    fastcall update_launch, 1
    jmp .done
.voice_generate:
    cmp [voice_socket], -1
    jne .done
    call voice_generate_key
    jmp .done
.camera:
    fastcall video_toggle, [hwnd]
    jmp .done
.start_video:
    cmp [voice_socket], -1
    jne .done
    mov [video_requested], 1
    jmp .voice_start
.start_audio:
    cmp [voice_socket], -1
    jne .done
    mov [video_requested], 0
.voice_start:
    cmp [voice_socket], -1
    jne .done
    fastcall voice_start, [hwnd]
    jmp .done
.voice_end:
    fastcall voice_stop, [hwnd]
    fastcall voice_render, [hwnd]
    jmp .done
.timer:
    cmp [wparam], UPDATE_TIMER
    jne .voice_timer
    invoke SetTimer, [hwnd], UPDATE_TIMER, 21600000, 0
    fastcall update_launch, 0
    jmp .done
.voice_timer:
    cmp [wparam], VOICE_TIMER
    jne .mic_timer
    fastcall voice_poll, [hwnd]
    fastcall video_poll, [hwnd]
    jmp .done
.mic_timer:
    cmp [wparam], MIC_TIMER
    jne .default
    fastcall mic_poll, [hwnd]
    jmp .done
.mic_test:
    cmp [voice_socket], -1
    jne .done
    xor [mic_test], 1
    jmp .update_mic
.mic_mute:
    xor [mic_muted], 1
    cmp [voice_socket], -1
    je .update_mic
    fastcall voice_update_input, [hwnd]
    jmp .done
.update_mic:
    cmp [mic_muted], 0
    jne .mic_muted
    cmp [mic_test], 0
    je .mic_idle
    fastcall mic_start, [hwnd]
    jmp .show_mic
.mic_muted:
    fastcall mic_stop, [hwnd]
    mov [mic_state], mic_muted_label
    jmp .show_mic
.mic_idle:
    fastcall mic_stop, [hwnd]
    mov [mic_state], mic_idle_label
.show_mic:
    call render_mic
    jmp .done
.sound:
    lea rdi, [sound_uri]
    jmp .open_settings
.mixer:
    lea rdi, [mixer_uri]
.open_settings:
    invoke ShellExecuteW, [hwnd], 0, rdi, 0, 0, SW_SHOWNORMAL
    cmp rax, 32
    ja .done
    status sound_error
    jmp .done
.settings:
    invoke CreatePopupMenu
    test rax, rax
    jz .done
    mov rbx, rax
    mov eax, [ui_language]
    mov r9, [language_label+rax*8]
    invoke AppendMenuW, rbx, 2, 0, r9
    invoke AppendMenuW, rbx, 0, ID_RUSSIAN, russian_choice
    invoke AppendMenuW, rbx, 0, ID_ENGLISH, english_choice
    mov eax, [ui_language]
    add eax, ID_RUSSIAN
    invoke CheckMenuRadioItem, rbx, ID_RUSSIAN, ID_ENGLISH, eax, 0
    invoke AppendMenuW, rbx, 800h, 0, 0
    mov eax, [ui_language]
    mov r9, [sound_label+rax*8]
    invoke AppendMenuW, rbx, 0, ID_SOUND, r9
    mov eax, [ui_language]
    mov r9, [mixer_label+rax*8]
    invoke AppendMenuW, rbx, 0, ID_MIXER, r9
    invoke AppendMenuW, rbx, 800h, 0, 0
    mov eax, [ui_language]
    mov r9, [avatar_pick_label+rax*8]
    invoke AppendMenuW, rbx, 0, ID_AVATAR, r9
    mov eax, [ui_language]
    mov r9, [avatar_reset_label+rax*8]
    invoke AppendMenuW, rbx, 0, ID_RESET_AVATAR, r9
    mov eax, [ui_language]
    mov r9, [nick_hide_label+rax*8]
    xor edx, edx
    cmp [nick_hidden], 0
    je @f
    mov edx, 8
@@:
    invoke AppendMenuW, rbx, edx, ID_HIDE_NICK, r9
    invoke AppendMenuW, rbx, 800h, 0, 0
    mov eax, [ui_language]
    mov r9, [update_menu_label+rax*8]
    invoke AppendMenuW, rbx, 0, ID_UPDATE_CHECK, r9
    invoke GetWindowRect, [settings_button], menu_rect
    invoke TrackPopupMenu, rbx, 100h or 80h or 8, [menu_rect.right], [menu_rect.bottom], 0, [hwnd], 0
    mov esi, eax
    invoke DestroyMenu, rbx
    test esi, esi
    jz .done
    invoke SendMessageW, [hwnd], WM_COMMAND, rsi, 0
    jmp .done
.avatar:
    fastcall choose_avatar, [hwnd]
    jmp .done
.reset_avatar:
    invoke RegSetKeyValueW, CURRENT_USER, settings_path, avatar_value, 1, blank_text, 2
    test eax, eax
    jnz .profile_error
    cmp [avatar_image], 0
    je @f
    invoke GdipDisposeImage, [avatar_image]
    mov [avatar_image], 0
@@:
    status avatar_reset
    jmp .redraw_profile
.save_nick:
    invoke GetWindowTextW, [nick_edit], nick_input, 33
    lea eax, [eax*2+2]
    invoke RegSetKeyValueW, CURRENT_USER, settings_path, nick_value, 1, nick_input, eax
    test eax, eax
    jnz .profile_error
    invoke lstrcpyW, nickname, nick_input
    status nick_saved
    jmp .redraw_profile
.hide_nick:
    xor [nick_hidden], 1
    invoke RegSetKeyValueW, CURRENT_USER, settings_path, hidden_value, 4, nick_hidden, 4
    test eax, eax
    jz .redraw_profile
    xor [nick_hidden], 1
.profile_error:
    status profile_error
    jmp .done
.redraw_profile:
    invoke InvalidateRect, [hwnd], 0, 1
    jmp .done
.language:
    sub eax, ID_RUSSIAN
    mov [ui_language], eax
    invoke RegSetKeyValueW, CURRENT_USER, settings_path, language_value, 4, ui_language, 4
    mov eax, [ui_language]
    invoke SetWindowTextW, [peer_label], qword [id_label+rax*8]
    lea rbx, [buttons]
.translate_button:
    cmp qword [rbx], 0
    je .translated
    invoke GetDlgItem, [hwnd], dword [rbx]
    mov ecx, [ui_language]
    mov rdx, [rbx+8]
    mov rdx, [rdx+rcx*8]
    invoke SetWindowTextW, rax, rdx
    add rbx, 16
    jmp .translate_button
.translated:
    mov eax, [ui_language]
    invoke SetWindowTextW, [own_caption], qword [own_label+rax*8]
    mov eax, [ui_language]
    invoke SetWindowTextW, [nick_caption], qword [nick_label+rax*8]
    mov eax, [ui_language]
    invoke SetWindowTextW, [voice_ip_caption], qword [voice_ip_label+rax*8]
    mov eax, [ui_language]
    invoke SetWindowTextW, [voice_local_caption], qword [voice_local_label+rax*8]
    mov eax, [ui_language]
    invoke SetWindowTextW, [voice_remote_caption], qword [voice_remote_label+rax*8]
    mov eax, [ui_language]
    invoke SetWindowTextW, [voice_key_caption], qword [voice_key_label+rax*8]
    call render_status
    fastcall voice_render, [hwnd]
    invoke InvalidateRect, [hwnd], 0, 1
    jmp .done
.paste:
    invoke SendMessageW, [peer_edit], EM_SETSEL, 0, -1
    invoke SendMessageW, [peer_edit], WM_PASTE, 0, 0
    jmp .done
.stun:
    invoke EnableWindow, [stun_button], 0
    status stun_waiting
    invoke CreateThread, 0, 0, stun_probe, [hwnd], 0, 0
    test rax, rax
    jz .stun_done
    invoke CloseHandle, rax
    jmp .done
.stun_done:
    lea rbx, [stun_error]
    cmp [event], WM_STUN_DONE
    jne @f
    cmp [wparam], 1
    jne @f
    lea rbx, [stun_result_label]
@@:
    mov [current_status], rbx
    call render_status
    invoke EnableWindow, [stun_button], 1
    jmp .done
.copy:
    invoke SendMessageW, [peer_edit], EM_SETSEL, 0, -1
    invoke SendMessageW, [peer_edit], WM_COPY, 0, 0
    jmp .done
.copy_own:
    cmp word [local_id], 0
    je .done
    invoke SendMessageW, [own_edit], EM_SETSEL, 0, -1
    invoke SendMessageW, [own_edit], WM_COPY, 0, 0
    jmp .done
.save:
    invoke GetWindowTextW, [peer_edit], peer_buffer, 257
    lea rbx, [peer_buffer]
    mov edi, 258
    mov ecx, 128
    cmp eax, 128
    je .digit
    cmp eax, 36
    jne .invalid
    mov rax, qword [peer_buffer]
    mov rdx, 0020002000200020h
    or rax, rdx
    cmp rax, qword [own_prefix]
    jne .invalid
    mov qword [peer_buffer], rax
    add rbx, 8
    mov edi, 74
    mov ecx, 32
.digit:
    movzx eax, word [rbx]
    cmp eax, '0'
    jb .invalid
    cmp eax, '9'
    jbe .next
    or eax, 20h
    cmp eax, 'a'
    jb .invalid
    cmp eax, 'f'
    ja .invalid
    mov [rbx], ax
.next:
    add rbx, 2
    dec ecx
    jnz .digit
    invoke lstrcmpW, peer_buffer, local_id
    test eax, eax
    jz .own_peer
    invoke RegSetKeyValueW, CURRENT_USER, settings_path, value_name, 1, peer_buffer, edi
    test eax, eax
    jnz .save_failed
    invoke SetWindowTextW, [peer_edit], peer_buffer
    status saved_label
    jmp .done
.invalid:
    status invalid_label
    jmp .done
.own_peer:
    status own_not_peer
    jmp .done
.save_failed:
    status save_error
    jmp .done
.color:
    mov rbx, [lparam]
    invoke SetTextColor, [wparam], FOREGROUND
    cmp [event], WM_CTLCOLOREDIT
    je .field_color
    cmp rbx, [own_edit]
    je .field_color
    cmp rbx, [peer_edit]
    je .field_color
    cmp rbx, [voice_ip_edit]
    je .field_color
    cmp rbx, [voice_key_edit]
    je .field_color
    cmp rbx, [voice_local_edit]
    je .field_color
    cmp rbx, [voice_remote_edit]
    je .field_color
    cmp rbx, [status_label]
    je .field_color
    cmp rbx, [voice_key_caption]
    je .card_color
    cmp rbx, [voice_status]
    je .card_color
    cmp rbx, [voice_ip_caption]
    je .card_color
    cmp rbx, [voice_local_caption]
    je .card_color
    cmp rbx, [voice_remote_caption]
    je .card_color
    cmp rbx, [mic_status]
    je .card_color
    cmp rbx, [peer_label]
    je .card_color
    cmp rbx, [own_caption]
    je .card_color
    cmp rbx, [nick_caption]
    je .card_color
    invoke SetBkColor, [wparam], BACKGROUND
    mov rax, [window_class.hbrBackground]
    ret
.field_color:
    invoke SetBkColor, [wparam], FIELD
    mov rax, [field_brush]
    ret
.card_color:
    invoke SetBkColor, [wparam], CARD
    mov rax, [card_brush]
    ret
.quit:
    invoke KillTimer, [hwnd], UPDATE_TIMER
    fastcall voice_stop, [hwnd]
    fastcall mic_stop, [hwnd]
    invoke PostQuitMessage, 0
.done:
    xor eax, eax
    ret
endp

proc render_status
    mov eax, [ui_language]
    mov rdx, [current_status]
    invoke SetWindowTextW, [status_label], qword [rdx+rax*8]
    ret
endp

include 'stun.inc'
include 'profile.inc'
include 'identity.inc'
include 'audio.inc'
include 'voice.inc'
include 'voice-crypto.inc'
include 'discovery.inc'
include 'video.inc'
include 'update.inc'

section '.data' data readable writeable
update_script file 'update.ps1'
update_script_end:
align 8
update_process dq 0
update_startup dd 104
               rb 100
update_child rb 24
update_chars dd 0
update_pid_format du '%u',0
update_options du '0',0,'1',0
update_powershell_suffix du '\WindowsPowerShell\v1.0\powershell.exe',0
update_command_prefix du 'powershell.exe -NoLogo -NoProfile -NonInteractive -STA -EncodedCommand '
update_prefix_length = ($ - update_command_prefix)/2
                      du 0
update_file_var du 'EVILFOX_UPDATE_FILE',0
update_pid_var du 'EVILFOX_UPDATE_PID',0
update_language_var du 'EVILFOX_UPDATE_LANGUAGE',0
update_manual_var du 'EVILFOX_UPDATE_MANUAL',0
bilingual update_menu_label, 'Проверить обновления', 'Check for updates'
update_pid rw 16
update_powershell rw 512
window_class WNDCLASSEX sizeof.WNDCLASSEX, 0, window_proc, 0, 0, 0, 0, 0, 0, 0, class_name, 0
msg MSG
paint_state PAINTSTRUCT
paint_rect RECT
menu_rect RECT
instance dq 0
main_window dq 0
body_font dq 0
heading_font dq 0
section_font dq 0
stage_icon_font dq 0
accent_brush dq 0
danger_brush dq 0
field_brush dq 0
caution_brush dq 0
icon_font dq 0
peer_edit dq 0
status_label dq 0
video_call_button dq 0
video_camera_button dq 0
video_camera dq 0
video_next dq 0
video_remote_until dq 0
video_mask dq 0
video_stride dd 0
video_source_height dd 0
video_pixel_bytes dd 0
video_frame_id dd 0
video_remote_id dd 0
video_remote_seq dd 0
video_staging_seq dd 0
video_requested db 0
video_ready db 0
video_remote_visible db 0
video_empty_frames db 0
video_rect RECT 32, 107, 693, 501
voice_visual_rect RECT 32, 107, 695, 548
video_preferred dd 40, 320, 240
                dw 1, 24
                dd 0, 320*240*3, 0, 0, 0, 0
video_display_format dd 40, VIDEO_WIDTH, -VIDEO_HEIGHT
                     dw 1, 16
                     dd 0, VIDEO_BYTES, 0, 0, 0, 0
video_tx dd VOICE_MAGIC
         db VIDEO_DATA
         dq 0
         rb VOICE_BYTES
video_off_packet dd VOICE_MAGIC
                 db VIDEO_OFF
                 dq 0
video_capture_format rb 4096
video_local_pixels rb VIDEO_PARTS*VIDEO_CHUNK
video_staging rb VIDEO_PARTS*VIDEO_CHUNK
video_remote_pixels rb VIDEO_BYTES
bilingual video_remote_label, 'Видео собеседника', 'Incoming video'
bilingual video_live_label, 'Камера включена. Идёт видеозвонок.', 'Camera is on. Video call is active.'
bilingual video_error_label, 'Камера недоступна. Аудиозвонок продолжается.', 'Camera unavailable. The audio call continues.'
bilingual video_mute_label, 'Выкл. камеру', 'Camera off'
voice_key_caption dq 0
voice_key_edit dq 0
voice_generate_button dq 0
voice_aes dq 0
voice_key dq 0
voice_echo dq 0
voice_peer_prefix dq 0
voice_peer_seq dd 0
voice_replay_mask dq 0
voice_secret_size dd 0
voice_crypto_bytes dd 0
voice_secret rb 16
voice_key_text rw 34
voice_hex du '0123456789abcdef'
voice_aes_name du 'AES', 0
voice_mode_name du 'ChainingMode', 0
voice_gcm_name du 'ChainingModeGCM', 0
align 8
voice_gcm_tx dd 88, 1
             dq voice_wire_tx, 12, 0, 0, voice_wire_tx+12, 16, 0, 0, 0, 0
voice_gcm_rx dd 88, 1
             dq voice_wire_rx, 12, 0, 0, voice_wire_rx+12, 16, 0, 0, 0, 0
voice_wire_tx rb VOICE_ENVELOPE+VOICE_AUDIO_BYTES
voice_wire_rx rb VOICE_ENVELOPE+VOICE_AUDIO_BYTES+1
voice_call_button dq 0
voice_end_button dq 0
voice_ip_edit dq 0
voice_local_edit dq 0
voice_remote_edit dq 0
voice_ip_caption dq 0
voice_local_caption dq 0
voice_remote_caption dq 0
voice_status dq 0
voice_state dq voice_idle_label
voice_socket dq -1
voice_deadline dq 0
voice_hello_at dq 0
voice_in dq 0
voice_out dq 0
voice_input_next dq 0
voice_wsa_open db 0
voice_connected db 0
voice_by_id db 0
voice_route_ready db 0
align 8
discovery_socket dq -1
discovery_at dq 0
discovery_local dw 2, 72B2h
                dd 0
                dq 0
discovery_group dw 2, 72B2h
                db 239,255,76,83
                dq 0
discovery_membership db 239,255,76,83,0,0,0,0
discovery_source rb 16
discovery_source_size dd 16
discovery_peer rw 38
discovery_tx dd DISCOVERY_MAGIC
             rb DISCOVERY_BYTES-4
discovery_rx rb DISCOVERY_BYTES
bilingual voice_discovery_label, 'Ищем собеседника по EvilFox ID в локальной сети…', 'Looking for the EvilFox ID on the local network…'
bilingual voice_id_error_label, 'Введите EvilFox ID собеседника или его IPv4.', 'Enter the other person’s EvilFox ID or IPv4.'
voice_reconnecting db 0
voice_local dw 2, 0
            dd 0
            dq 0
voice_remote dw 2, 0
             dd 0
             dq 0
voice_port_valid dd 0
voice_nonblock dd 1
voice_false dd 0
voice_ioctl_bytes dd 0
voice_default_port du '45671', 0
voice_ip_text rw 16
voice_wsa rb 512
voice_hello dd VOICE_MAGIC
            db VOICE_HELLO
            dq 0
voice_end dd VOICE_MAGIC
          db VOICE_END
          dq 0
voice_tx dd VOICE_MAGIC
         db 0
         dq 0
         rb VOICE_BYTES
voice_rx rb VOICE_AUDIO_BYTES
align 8
voice_input rb VOICE_INPUTS*VOICE_SLOT
voice_input_end:
voice_output rb VOICE_OUTPUTS*VOICE_SLOT
voice_output_end:
bilingual voice_ip_label, 'IPv4 (пусто для поиска по ID)', 'IPv4 (leave blank to use ID)'
bilingual voice_local_label, 'Свой порт', 'Local port'
bilingual voice_remote_label, 'Удалённый порт', 'Peer port'
bilingual voice_key_label, 'Общий ключ', 'Shared key'
bilingual voice_generate_label, 'Создать', 'Generate'
bilingual voice_key_created_label, 'Ключ создан. Передайте его собеседнику.', 'Key created. Share it with the other person.'
bilingual voice_key_error_label, 'Введите общий ключ из 32 символов.', 'Enter the 32-character shared key.'
bilingual voice_idle_label, 'Для звонка используйте один общий ключ.', 'Use the same shared key on both clients.'
bilingual voice_wait_label, 'Ждём, пока собеседник нажмёт «Аудиозвонок».', 'Waiting for the other person to start the call.'
bilingual voice_live_label, 'Аудиозвонок подключён.', 'Voice call connected.'
bilingual voice_sending_label, 'Микрофон включён', 'Microphone is on'
bilingual voice_address_error_label, 'Укажите IPv4 и порты 1024–65535.', 'Enter an IPv4 address and ports 1024–65535.'
bilingual voice_network_error_label, 'Не удалось открыть UDP. Проверьте свой порт.', 'Could not open UDP. Check the local port.'
bilingual voice_device_error_label, 'Устройство воспроизведения недоступно.', 'Playback device is unavailable.'
bilingual voice_timeout_label, 'Связь потеряна или собеседник не ответил.', 'Peer did not answer or connection was lost.'
bilingual voice_reconnect_label, 'Связь потеряна. Ждём восстановления 3 минуты.', 'Connection lost. Reconnecting for 3 minutes.'
bilingual voice_ended_label, 'Собеседник завершил звонок.', 'The other person ended the call.'
mic_test_button dq 0
mic_mute_button dq 0
mic_status dq 0
mic_state dq mic_idle_label
mic_handle dq 0
mic_test db 0
mic_muted db 0
align 4
mic_peak dd 0
mic_format dw 1, 1
           dd 16000, 32000
           dw 2, 16, 0
align 8
mic_header dq mic_samples
           dd MIC_BUFFER_BYTES, 0
           dq 0
           dd 0, 0
           dq 0, 0
mic_display rw 80
mic_samples rb MIC_BUFFER_BYTES
bilingual mic_test_label, 'Тест микрофона', 'Test microphone'
bilingual mic_stop_label, 'Остановить тест', 'Stop mic test'
bilingual mic_mute_label, 'Выкл. микрофон', 'Mute mic'
bilingual mic_unmute_label, 'Вкл. микрофон', 'Unmute mic'
bilingual mic_idle_label, 'Проверка по запросу', 'Microphone test is idle'
bilingual mic_muted_label, 'Микрофон выключен', 'Microphone is muted'
bilingual mic_level_label, 'Уровень микрофона: %u%%', 'Microphone level: %u%%'
bilingual mic_error_label, 'Микрофон недоступен', 'Microphone unavailable'
bilingual audio_call_label, 'Аудиозвонок', 'Audio call'
bilingual video_call_label, 'Видеозвонок', 'Video call'
bilingual camera_label, 'Вкл. камеру', 'Camera on'
bilingual hangup_label, 'Завершить', 'Hang up'
stun_button dq 0
settings_button dq 0
peer_label dq 0
card_brush dq 0
self_brush dq 0
outline_brush dq 0
mint_brush dq 0
button_brush dq 0
pressed_brush dq 0
disabled_brush dq 0
button_text rw 64
button_glyph dw 0
button_icons dw 0E77Fh, 0E74Eh, 0E8C8h, 0EB51h, 0E701h, 0E767h, 0E9E9h
             dw 0E7F4h, 0E713h, 0, 0, 0, 0, 0E74Eh, 0, 0E8C8h
             dw 0E720h, 0E720h, 0E717h, 0E714h, 0E714h, 0E137h
             dw 0, 0, 0, 0, 0, 0, 0E72Eh
stage_outer_brush dq 0
window_gradient:
    dd 0, 0
    dw 2010h, 1520h, 2A00h, 0
    dd 1060, 780
    dw 1110h, 0E20h, 1A00h, 0
stage_gradient:
    dd 32, 107
    dw 5030h, 2E00h, 5720h, 0
    dd 693, 501
    dw 1820h, 1E00h, 3830h, 0
stage_camera_icon dq stage_camera_glyph, stage_camera_glyph
stage_camera_glyph du 0E714h, 0
gradient_edges dd 0, 1
dark_mode dd 1
title_color dd BACKGROUND
peer_bytes dd 514
language_bytes dd 4
ui_language dd 0
current_status dq help_label
buttons dq ID_PASTE, paste_label, ID_COPY, copy_label, ID_SAVE, save_label
        dq ID_DONATE, donate_label, ID_STUN, stun_label, ID_SOUND, sound_label
        dq ID_MIXER, mixer_label, ID_SHARE, share_label, ID_SETTINGS, settings_label
        dq ID_SAVE_NICK, nick_save_label, ID_COPY_OWN, own_copy_label
        dq ID_AUDIO_CALL, audio_call_label, ID_VIDEO_CALL, video_call_label
        dq ID_CAMERA, camera_label, ID_HANGUP, hangup_label
        dq ID_VOICE_GENERATE, voice_generate_label, 0
own_edit dq 0
own_caption dq 0
own_copy_button dq 0
local_id_bytes dd 74
local_id rw 37
identity_random rb 16
identity_lock du 'Local\EvilFoxNativePreviewIdentity', 0
hex_digits du '0123456789abcdef'
own_value du 'LocalId', 0
own_prefix du 'fox-'
bilingual own_label, 'Мой локальный ID', 'My local ID'
bilingual own_copy_label, 'Копия', 'Copy'
bilingual own_error, 'Не удалось создать или загрузить локальный ID.', 'Could not create or load the local ID.'
bilingual own_not_peer, 'Это ваш ID. Вставьте ID собеседника.', 'This is your ID. Paste the other person’s ID.'
nick_caption dq 0
nick_edit dq 0
nick_hidden dd 0
hidden_bytes dd 4
nick_bytes dd 66
avatar_bytes dd 65536
gdiplus_token dq 0
avatar_graphics dq 0
avatar_image dq 0
pending_image dq 0
gdiplus_input dd 1, 0
              dq 0
              dd 0, 0
nickname_label dq nickname, nickname
nickname rw 33
nick_input rw 33
blank_text du 0
nick_value du 'Nickname', 0
hidden_value du 'HideNickname', 0
avatar_value du 'AvatarPath', 0
avatar_filter du 'PNG, JPEG, BMP', 0, '*.png;*.jpg;*.jpeg;*.bmp', 0, 0
avatar_path rw 32768
open_file:
    dd 152, 0
    dq 0, 0, avatar_filter, 0
    dd 0, 1
    dq avatar_path
    dd 32768, 0
    dq 0, 0, 0, 0
    dd 81808h, 0
    dq 0, 0, 0, 0, 0
    dd 0, 0
bilingual nick_label, 'Ник', 'Nickname'
bilingual nick_save_label, 'Сохранить ник', 'Save nickname'
bilingual nick_hide_label, 'Скрыть ник', 'Hide nickname'
bilingual nick_saved, 'Ник сохранён на этом компьютере.', 'Nickname saved on this computer.'
bilingual avatar_pick_label, 'Загрузить аватар', 'Choose avatar'
bilingual avatar_reset_label, 'Стандартный аватар', 'Reset avatar'
bilingual avatar_saved, 'Аватар выбран.', 'Avatar selected.'
bilingual avatar_reset, 'Стандартный аватар восстановлен.', 'Default avatar restored.'
bilingual avatar_error, 'Не удалось загрузить или сохранить аватар.', 'Could not load or save the avatar.'
bilingual profile_error, 'Не удалось сохранить профиль.', 'Could not save the profile.'
peer_buffer rw 257
class_name du 'EvilFoxNativeWindow', 0
window_title du 'EvilFox Video Chat - FASM', 0
bilingual heading, 'EvilFox Video Chat · 2.1.0', 'EvilFox Video Chat · 2.1.0'
bilingual preview_label, 'Комната звонка', 'Call room'
bilingual id_label, 'ID собеседника', 'Peer ID'
bilingual panel_heading, 'Собеседник и ID', 'Contact and ID'
bilingual route_heading, 'Маршрут звонка', 'Call route'
bilingual peer_caption, 'Собеседник', 'Other person'
bilingual self_caption, 'Вы', 'You'
bilingual room_label, 'Ожидание собеседника', 'Waiting for the other person'
bilingual room_note, 'Выберите аудио или видео под комнатой.', 'Choose audio or video below the call room.'
bilingual footer_ready, 'Готов к звонку', 'Ready to call'
bilingual footer_live, 'Соединение установлено', 'Connected'
bilingual footer_pending, 'Подключение…', 'Connecting…'
bilingual footer_reconnecting, 'Восстанавливаем связь…', 'Reconnecting…'
bilingual paste_label, 'Вставить ID', 'Paste ID'
bilingual save_label, 'Сохранить ID', 'Save ID'
bilingual copy_label, 'Копировать', 'Copy ID'
bilingual donate_label, 'Поддержать', 'Support'
bilingual help_label, 'Здесь можно сохранить один ID собеседника.', 'Save one peer ID on this computer.'
bilingual saved_label, 'ID сохранён на этом компьютере.', 'Peer ID saved on this computer.'
bilingual invalid_label, 'Проверьте ID собеседника. Допустимы ID основной версии и ID с префиксом fox-.', 'Check the peer ID. Main client IDs and IDs starting with fox- are accepted.'
bilingual save_error, 'Не удалось сохранить ID.', 'Could not save the peer ID.'
bilingual donate_error, 'Не удалось открыть страницу Lava.', 'Could not open the Lava page.'
start_error du 'Не удалось открыть нативное окно.', 0
if defined TEST_SETTINGS
    settings_path du 'Software\EvilFox\NativePreviewLanguageTest', 0
else
    settings_path du 'Software\EvilFox\NativePreview', 0
end if
value_name du 'PeerId', 0
language_value du 'Language', 0
russian_choice du 'Русский', 0
english_choice du 'English', 0
donation_url du 'https://pay.lava.ru/w/2a8a8410-7fa8-4a5b-9c54-46cef561a2b6/link', 0
bilingual sound_label, 'Звук', 'Sound'
bilingual mixer_label, 'Микшер', 'Mixer'
bilingual share_label, 'Показать экран', 'Share screen'
sound_uri du 'ms-settings:sound', 0
mixer_uri du 'ms-settings:apps-volume', 0
bilingual sound_error, 'Не удалось открыть настройки звука Windows.', 'Could not open Windows audio settings.'
static_class du 'STATIC', 0
edit_class du 'EDIT', 0
button_class du 'BUTTON', 0
face du 'Segoe UI', 0
icon_face du 'Segoe MDL2 Assets', 0
bilingual empty, '', ''
bilingual stun_label, 'Тест UDP', 'UDP test'
bilingual stun_waiting, 'Ожидаем ответ STUN-сервера…', 'Waiting for the STUN server…'
bilingual stun_error, 'Не получен корректный ответ STUN по IPv4.', 'No valid IPv4 STUN response.'
bilingual settings_label, 'Настройки', 'Settings'
bilingual language_label, 'Язык интерфейса', 'Interface language'
stun_format du 'STUN: %s:%u', 0
stun_result_label dq stun_result, stun_result
if defined TEST_STUN
    stun_host du '127.0.0.1', 0
else
    stun_host du 'stun.l.google.com', 0
end if
stun_service du '19302', 0
stun_hints dd 0, 2, 2, 17
           dq 0, 0, 0, 0
stun_addresses dq 0
stun_timeout dd 2500
stun_ip dd 0
stun_port dd 0
stun_attempts dd 0
stun_request db 0, 1, 0, 0, 21h, 12h, 0A4h, 42h
             rb 12
stun_response rb 2048
stun_ip_text rw 16
stun_result rw 128
winsock_data rb 512

update_file rw 32768
update_utf16 rw 12000
update_command rw UPDATE_COMMAND_CAPACITY

section '.idata' import data readable writeable
library kernel32, 'KERNEL32.DLL', user32, 'USER32.DLL', gdi32, 'GDI32.DLL', \
        advapi32, 'ADVAPI32.DLL', shell32, 'SHELL32.DLL', dwmapi, 'DWMAPI.DLL', \
        ws2_32, 'WS2_32.DLL', bcrypt, 'BCRYPT.DLL', comdlg32, 'COMDLG32.DLL', gdiplus, 'GDIPLUS.DLL', winmm, 'WINMM.DLL', crypt32, 'CRYPT32.DLL', avicap32, 'AVICAP32.DLL'
import kernel32, GetModuleHandleW, 'GetModuleHandleW', ExitProcess, 'ExitProcess', \
       CreateThread, 'CreateThread', CloseHandle, 'CloseHandle', lstrlenW, 'lstrlenW', lstrcpyW, 'lstrcpyW', \
       CreateMutexW, 'CreateMutexW', WaitForSingleObject, 'WaitForSingleObject', ReleaseMutex, 'ReleaseMutex', lstrcmpW, 'lstrcmpW', GetTickCount64, 'GetTickCount64', \
       GetSystemDirectoryW, 'GetSystemDirectoryW', GetModuleFileNameW, 'GetModuleFileNameW', \
       MultiByteToWideChar, 'MultiByteToWideChar', GetCurrentProcessId, 'GetCurrentProcessId', \
       SetEnvironmentVariableW, 'SetEnvironmentVariableW', CreateProcessW, 'CreateProcessW'
import user32, RegisterClassExW, 'RegisterClassExW', CreateWindowExW, 'CreateWindowExW', ShowWindow, 'ShowWindow', \
       GetMessageW, 'GetMessageW', TranslateMessage, 'TranslateMessage', DispatchMessageW, 'DispatchMessageW', \
       DefWindowProcW, 'DefWindowProcW', LoadCursorW, 'LoadCursorW', SendMessageW, 'SendMessageW', \
       GetWindowTextW, 'GetWindowTextW', SetWindowTextW, 'SetWindowTextW', PostQuitMessage, 'PostQuitMessage', \
       MessageBoxW, 'MessageBoxW', IsDialogMessageW, 'IsDialogMessageW', \
       BeginPaint, 'BeginPaint', EndPaint, 'EndPaint', DrawTextW, 'DrawTextW', \
       EnableWindow, 'EnableWindow', PostMessageW, 'PostMessageW', wsprintfW, 'wsprintfW', \
       FillRect, 'FillRect', InflateRect, 'InflateRect', DrawFocusRect, 'DrawFocusRect', \
       CreatePopupMenu, 'CreatePopupMenu', AppendMenuW, 'AppendMenuW', CheckMenuRadioItem, 'CheckMenuRadioItem', \
       GetWindowRect, 'GetWindowRect', TrackPopupMenu, 'TrackPopupMenu', DestroyMenu, 'DestroyMenu', \
       GetDlgItem, 'GetDlgItem', InvalidateRect, 'InvalidateRect', LoadIconW, 'LoadIconW', DrawIconEx, 'DrawIconEx', \
       SetTimer, 'SetTimer', KillTimer, 'KillTimer', GetDlgItemInt, 'GetDlgItemInt', DestroyWindow, 'DestroyWindow'
import gdi32, CreateFontW, 'CreateFontW', CreateSolidBrush, 'CreateSolidBrush', DeleteObject, 'DeleteObject', \
       SetTextColor, 'SetTextColor', SetBkColor, 'SetBkColor', SetBkMode, 'SetBkMode', \
       GetStockObject, 'GetStockObject', SelectObject, 'SelectObject', RoundRect, 'RoundRect', \
       SaveDC, 'SaveDC', RestoreDC, 'RestoreDC', CreateRoundRectRgn, 'CreateRoundRectRgn', \
       SelectClipRgn, 'SelectClipRgn', GdiGradientFill, 'GdiGradientFill', Ellipse, 'Ellipse', StretchDIBits, 'StretchDIBits', SetPixelV, 'SetPixelV'
import advapi32, RegGetValueW, 'RegGetValueW', RegSetKeyValueW, 'RegSetKeyValueW'
import shell32, ShellExecuteW, 'ShellExecuteW'
import dwmapi, DwmSetWindowAttribute, 'DwmSetWindowAttribute'
import ws2_32, WSAStartup, 'WSAStartup', WSACleanup, 'WSACleanup', GetAddrInfoW, 'GetAddrInfoW', \
       FreeAddrInfoW, 'FreeAddrInfoW', socket, 'socket', setsockopt, 'setsockopt', connect, 'connect', \
       send, 'send', recv, 'recv', closesocket, 'closesocket', InetNtopW, 'InetNtopW', \
       InetPtonW, 'InetPtonW', bind, 'bind', ioctlsocket, 'ioctlsocket', WSAIoctl, 'WSAIoctl', sendto, 'sendto', recvfrom, 'recvfrom'
import bcrypt, BCryptGenRandom, 'BCryptGenRandom', BCryptOpenAlgorithmProvider, 'BCryptOpenAlgorithmProvider', \
       BCryptSetProperty, 'BCryptSetProperty', BCryptGenerateSymmetricKey, 'BCryptGenerateSymmetricKey', \
       BCryptEncrypt, 'BCryptEncrypt', BCryptDecrypt, 'BCryptDecrypt', BCryptDestroyKey, 'BCryptDestroyKey', \
       BCryptCloseAlgorithmProvider, 'BCryptCloseAlgorithmProvider'
import avicap32, capCreateCaptureWindowW, 'capCreateCaptureWindowW'
import crypt32, CryptStringToBinaryW, 'CryptStringToBinaryW', CryptBinaryToStringW, 'CryptBinaryToStringW'
import comdlg32, GetOpenFileNameW, 'GetOpenFileNameW'
import gdiplus, GdiplusStartup, 'GdiplusStartup', GdiplusShutdown, 'GdiplusShutdown', \
       GdipLoadImageFromFile, 'GdipLoadImageFromFile', GdipDisposeImage, 'GdipDisposeImage', \
       GdipCreateFromHDC, 'GdipCreateFromHDC', GdipDeleteGraphics, 'GdipDeleteGraphics', GdipDrawImageRectI, 'GdipDrawImageRectI'

import winmm, waveInOpen, 'waveInOpen', waveInPrepareHeader, 'waveInPrepareHeader', \
       waveInAddBuffer, 'waveInAddBuffer', waveInStart, 'waveInStart', waveInReset, 'waveInReset', \
       waveInUnprepareHeader, 'waveInUnprepareHeader', waveInClose, 'waveInClose', \
       waveOutOpen, 'waveOutOpen', waveOutPrepareHeader, 'waveOutPrepareHeader', waveOutWrite, 'waveOutWrite', \
       waveOutReset, 'waveOutReset', waveOutUnprepareHeader, 'waveOutUnprepareHeader', waveOutClose, 'waveOutClose'

section '.rsrc' resource data readable
directory RT_GROUP_ICON, icon_groups, RT_ICON, icons, RT_VERSION, versions
resource icon_groups, 1, LANG_NEUTRAL, app_icon
resource icons, 1, LANG_NEUTRAL, app_icon_image
icon app_icon, app_icon_image, 'evilfox.ico'
resource versions, 1, 0409h, version_record

version_record dd RVA version_data, version_end-version_data, 0, 0
version_data:
    dw version_end-version_data, 52, 0
    du 'VS_VERSION_INFO', 0
    align 4
    dd 0FEEF04BDh, 10000h, 20001h, 0, 20001h, 0, 3Fh, 0, 40004h, 1, 0, 0, 0
version_strings:
    dw version_strings_end-version_strings, 0, 1
    du 'StringFileInfo', 0
    align 4
version_table:
    dw version_table_end-version_table, 0, 1
    du '040904B0', 0
    align 4
file_version:
    dw file_version_end-file_version, 11, 1
    du 'FileVersion', 0
    align 4
    du '2.1.0', 0
file_version_end:
    align 4
product_version:
    dw product_version_end-product_version, 11, 1
    du 'ProductVersion', 0
    align 4
    du '2.1.0', 0
product_version_end:
version_table_end:
version_strings_end:
    align 4
version_translation:
    dw version_translation_end-version_translation, 0, 1
    du 'VarFileInfo', 0
    align 4
version_language:
    dw version_language_end-version_language, 4, 0
    du 'Translation', 0
    align 4
    dw 0409h, 04B0h
version_language_end:
version_translation_end:
version_end:
