format PE64 GUI 6.0
entry start
include 'win64a.inc'
include 'encoding/utf8.inc'

ID_PASTE = 100
ID_SAVE = 101
ID_COPY = 102
ID_DONATE = 103
ID_STUN = 104
ID_CHAT = 107
ID_CHAT_SEND = 139
ID_CHAT_INPUT = 140
ID_CHAT_HISTORY = 141
ID_SCREEN = 142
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
ID_ERROR_LOG = 133
ID_ROUTE_SETTINGS = 134
ID_VOLUME_DOWN = 135
ID_VOLUME_UP = 136
ID_FORGET_RELAY = 138
WM_STUN_DONE = 8001h
CURRENT_USER = 0FFFFFFFF80000001h
BACKGROUND = 1C1910h
FOREGROUND = 0F3F4EEh
MINT = 0C7EA81h
CARD = 262317h
FIELD = 201D12h
SELF_TILE = 3D3622h
OUTLINE = 43402Dh
MUTED = 0B8B8A4h
BUTTON = 3C3826h
BUTTON_PUSHED = 514D34h
BUTTON_DISABLED = 322E21h
INK = 26191Eh
ACCENT = 0E9E476h
DANGER = 5035B2h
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
    jnz @f
    invoke GetLastError
    log_error log_control_creation, identifier
    jmp .creation_failed
@@:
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

macro log_error event, value
{
    fastcall log_write, event, value
}

macro log_socket event
{
    invoke WSAGetLastError
    fastcall log_write, event, eax
}

section '.text' code readable executable
start:
    sub rsp, 8
    invoke GetModuleHandleW, 0
    mov [instance], rax
    mov [window_class.hInstance], rax
    call log_init
    call mf_init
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
    invoke CreateFontW, -12, 7, 0, 0, 400, 0, 0, 0, 1, 0, 0, 5, 0, id_face
    mov [id_font], rax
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
    invoke CreateSolidBrush, 49432Bh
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
    cmp [msg.message], WM_KEYDOWN
    jne .dialog
    cmp [msg.wParam], VK_ESCAPE
    jne .shortcut
    cmp [chat_visible],0
    je .dialog
    invoke SendMessageW,[main_window],WM_COMMAND,ID_CHAT,0
    invoke SetFocus,[chat_button]
    jmp .messages
.shortcut:
    cmp [msg.wParam],'M'
    jne .enter
    invoke GetKeyState,VK_CONTROL
    test ax,8000h
    jz .dialog
    invoke GetKeyState,VK_SHIFT
    test ax,8000h
    jz .dialog
    test [msg.lParam],40000000h
    jnz .messages
    invoke SendMessageW,[main_window],WM_COMMAND,ID_MIC_MUTE,0
    jmp .messages
.enter:
    cmp [msg.wParam], VK_RETURN
    jne .dialog
    invoke GetFocus
    cmp rax, [chat_input]
    jne .dialog
    call chat_submit
    jmp .messages
.dialog:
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
    invoke DeleteObject, [id_font]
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
    invoke GetLastError
    log_error log_app_start, eax
    invoke MessageBoxW, 0, start_error, window_title, MB_ICONERROR
    invoke ExitProcess, 1

proc window_proc uses rbx rsi rdi, hwnd, event, wparam, lparam
    mov [hwnd], rcx
    mov [event], rdx
    mov [wparam], r8
    mov [lparam], r9
    cmp edx, WM_LBUTTONDOWN
    je .slider_begin
    cmp edx, WM_MOUSEMOVE
    je .slider_move
    cmp edx, WM_LBUTTONUP
    je .slider_end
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
    cmp edx, 318h ; WM_PRINTCLIENT
    je .print_client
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
    control button_class, volume_down_label, WS_TABSTOP or BS_OWNERDRAW, 737, 602, 32, 32, ID_VOLUME_DOWN, volume_down
    control button_class, volume_up_label, WS_TABSTOP or BS_OWNERDRAW, 967, 602, 32, 32, ID_VOLUME_UP, volume_up
    control static_class, own_label, SS_LEFT, 737, 149, 151, 24, 0, own_caption
    control edit_class, empty, WS_BORDER or WS_TABSTOP or ES_AUTOHSCROLL or ES_READONLY, 737, 177, 262, 26, ID_OWN_EDIT, own_edit
    control button_class, own_copy_label, WS_TABSTOP or BS_OWNERDRAW, 898, 143, 101, 28, ID_COPY_OWN, own_copy_button
    control static_class, id_label, SS_LEFT, 737, 217, 262, 24, 0, peer_label
    control edit_class, empty, WS_BORDER or WS_TABSTOP or ES_AUTOHSCROLL, 737, 243, 262, 29, ID_PEER_EDIT, peer_edit
    invoke SendMessageW, [own_edit], WM_SETFONT, [id_font], 0
    invoke SendMessageW, [peer_edit], WM_SETFONT, [id_font], 0
    control button_class, paste_label, WS_TABSTOP or BS_OWNERDRAW, 737, 281, 125, 32, ID_PASTE, 0
    control button_class, copy_label, WS_TABSTOP or BS_OWNERDRAW, 874, 281, 125, 32, ID_COPY, 0
    control button_class, save_label, WS_TABSTOP or BS_OWNERDRAW, 737, 322, 262, 34, ID_SAVE, 0
    control static_class, help_label, SS_LEFT, 746, 385, 244, 62, 0, status_label
    control button_class, donate_label, WS_TABSTOP or BS_OWNERDRAW, 737, 470, 126, 33, ID_DONATE, 0
    control button_class, stun_label, WS_TABSTOP or BS_OWNERDRAW, 872, 470, 127, 33, ID_STUN, stun_button
    control button_class, share_label, WS_DISABLED or WS_TABSTOP or BS_OWNERDRAW, 450, 511, 94, 35, ID_SCREEN, screen_button
    control button_class, chat_label, WS_DISABLED or WS_TABSTOP or BS_OWNERDRAW, 550, 511, 135, 35, ID_CHAT, chat_button
    control edit_class, empty, ES_MULTILINE or ES_READONLY or ES_AUTOVSCROLL or WS_VSCROLL or WS_TABSTOP, 48, 162, 628, 263, ID_CHAT_HISTORY, chat_history
    control edit_class, empty, ES_AUTOHSCROLL or WS_TABSTOP or WS_BORDER, 48, 440, 480, 36, ID_CHAT_INPUT, chat_input
    control button_class, send_label, WS_TABSTOP or BS_OWNERDRAW, 537, 440, 139, 36, ID_CHAT_SEND, chat_send_button
    invoke SendMessageW, [chat_input], EM_SETLIMITTEXT, CHAT_LIMIT, 0
    invoke ShowWindow, [chat_input], 0
    invoke ShowWindow, [chat_history], 0
    invoke ShowWindow, [chat_send_button], 0
    control button_class, book_title, WS_TABSTOP or BS_OWNERDRAW, 650, 45, 176, 36, ID_BOOK, book_button
    control button_class, settings_label, WS_TABSTOP or BS_OWNERDRAW, 841, 45, 176, 36, ID_SETTINGS, settings_button
    control static_class, nick_label, SS_LEFT, 45, 579, 125, 25, 0, nick_caption
    control edit_class, empty, WS_BORDER or WS_TABSTOP or ES_AUTOHSCROLL, 181, 573, 350, 31, 0, nick_edit
    control button_class, nick_save_label, WS_TABSTOP or BS_OWNERDRAW, 541, 573, 144, 32, ID_SAVE_NICK, 0
    control button_class, mic_test_label, WS_TABSTOP or BS_OWNERDRAW, 41, 631, 179, 33, ID_MIC_TEST, mic_test_button
    control button_class, mic_mute_label, WS_TABSTOP or BS_OWNERDRAW, 171, 511, 147, 35, ID_MIC_MUTE, mic_mute_button
    control static_class, mic_idle_label, SS_LEFT, 236, 637, 260, 24, ID_MIC_STATUS, mic_status
    control button_class, audio_call_label, WS_TABSTOP or BS_OWNERDRAW, 41, 673, 205, 35, ID_AUDIO_CALL, voice_call_button
    control button_class, video_call_label, WS_TABSTOP or BS_OWNERDRAW, 255, 673, 205, 35, ID_VIDEO_CALL, video_call_button
    control button_class, camera_label, WS_TABSTOP or BS_OWNERDRAW, 324, 511, 120, 35, ID_CAMERA, video_camera_button
    control button_class, hangup_label, WS_DISABLED or BS_OWNERDRAW, 469, 673, 216, 35, ID_HANGUP, voice_end_button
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
    invoke SendMessageW, [voice_key_edit], EM_SETLIMITTEXT, 256, 0
    mov eax, [ui_language]
    invoke SetWindowTextW, [voice_key_caption], qword [voice_key_label+rax*8]
    invoke SetWindowTextW, [voice_local_edit], voice_default_port
    invoke SetWindowTextW, [voice_remote_edit], voice_default_port
    invoke SendMessageW, [voice_ip_edit], EM_SETLIMITTEXT, 21, 0
    invoke SendMessageW, [voice_local_edit], EM_SETLIMITTEXT, 5, 0
    invoke SendMessageW, [voice_remote_edit], EM_SETLIMITTEXT, 5, 0
    invoke SendMessageW, [nick_edit], EM_SETLIMITTEXT, 32, 0
    call device_load
    invoke RegGetValueW,CURRENT_USER,settings_path,flip_key,10h,0,camera_flip,flip_bytes
    and [camera_flip],1
    call load_profile
    invoke RegGetValueW, CURRENT_USER, settings_path, volume_value, 10h, 0, playback_volume, volume_bytes
    cmp [playback_volume], 100
    jbe @f
    mov [playback_volume], 100
@@:
    invoke RegGetValueW, CURRENT_USER, settings_path, relay_value, 8, 0, saved_relay, saved_relay_bytes
    test eax, eax
    jnz .clear_saved_relay
    cmp [saved_relay_bytes], 16
    je .route_ready
.clear_saved_relay:
    mov word [saved_relay], 0
.route_ready:
    fastcall show_route_controls, [hwnd]
    call render_volume
    invoke SetWindowTextW, [nick_edit], nickname
    call ensure_local_id
    test eax, eax
    jz .identity_error
    invoke SetWindowTextW, [own_edit], local_id
    jmp .load_peer
.identity_error:
    log_error log_identity, 0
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
.print_client:
    mov rsi, [wparam]
    invoke SaveDC, rsi
    jmp .paint_content
.paint:
    invoke BeginPaint, [hwnd], paint_state
    mov rsi, rax
    mov [paint_target], rax
    cmp [paint_buffer], 0
    jne .buffer_ready
    ; The window is fixed at 1056 x 778 including its non-client area.
    invoke CreateCompatibleDC, rsi
    test rax, rax
    jz .paint_content
    mov [paint_buffer], rax
    invoke CreateCompatibleBitmap, rsi, 1056, 778
    test rax, rax
    jz .buffer_failed
    mov [paint_bitmap], rax
    invoke SelectObject, [paint_buffer], rax
    test rax, rax
    jnz .buffer_ready
    invoke DeleteObject, [paint_bitmap]
    mov [paint_bitmap], 0
.buffer_failed:
    invoke DeleteDC, [paint_buffer]
    mov [paint_buffer], 0
    jmp .paint_content
.buffer_ready:
    mov rsi, [paint_buffer]
    invoke SaveDC, rsi
    mov [paint_saved], eax
.paint_content:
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
    cmp [chat_visible], 0
    jne .stage_chrome
    cmp [preview_active], 0
    je @f
    cmp [video_present], 0
    je .stage_chrome
    cmp [mf_active],0
    je @f
    invoke SetStretchBltMode,rsi,4
    invoke StretchDIBits,rsi,104,108,520,390,0,0,640,480,hd_local,hd_format,0,00CC0020h
    jmp .stage_chrome
@@:
    invoke StretchDIBits, rsi, 104, 108, 520, 390, 0, 0, VIDEO_WIDTH, VIDEO_HEIGHT, video_local_pixels, video_display_format, 0, 00CC0020h
    jmp .stage_chrome
@@:
    cmp [video_remote_visible], 0
    je .stage_pattern
    cmp [jpeg_show],0
    je @f
    invoke SetStretchBltMode,rsi,4
    invoke StretchDIBits,rsi,104,108,520,390,0,0,640,480,hd_remote,hd_format,0,00CC0020h
    jmp .no_remote_video
@@:
    invoke StretchDIBits, rsi, 104, 108, 520, 390, 0, 0, VIDEO_WIDTH, VIDEO_HEIGHT, video_remote_pixels, video_display_format, 0, 00CC0020h
    jmp .no_remote_video
.stage_pattern:
    mov ebx, 151
.pattern_row:
    mov edi, 60
.pattern_dot:
    invoke SetPixelV, rsi, edi, ebx, 49432Ch
    add edi, 27
    cmp edi, 680
    jb .pattern_dot
    add ebx, 24
    cmp ebx, 491
    jb .pattern_row
.no_remote_video:
    paint_box outline_brush, 539, 392, 678, 487, 18
    paint_box self_brush, 540, 393, 677, 486, 16
    cmp [video_present], 0
    je .self_avatar
    cmp [mf_active],0
    je @f
    cmp [screen_active],0
    jne @f
    invoke SetStretchBltMode,rsi,4
    invoke StretchDIBits,rsi,550,397,116,87,0,0,640,480,hd_local,hd_format,0,00CC0020h
    jmp .stage_icon
@@:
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
    invoke DrawIconEx, rsi, 24, 9, [window_class.hIcon], 34, 34, 0, 0, 3
    cmp word [call_name],0
    je .short_caption
    cmp [chat_visible],0
    jne .short_caption
    paint_box card_brush,43,117,320,150,13
    jmp .caption_done
.short_caption:
    paint_box card_brush, 43, 117, 190, 150, 13
.caption_done:
    cmp [chat_visible],0
    jne .badge_done
    cmp [voice_connected],0
    je .badge_done
    cmp [mic_muted],0
    je .badge_done
    paint_box danger_brush,454,117,680,150,13
.badge_done:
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
    paint_label heading, 68, 18, 650, 40, DT_LEFT
    invoke SelectObject, rsi, [section_font]
    paint_label panel_heading, 737, 115, 998, 146, DT_LEFT
    cmp [route_visible], 0
    jne .advanced_heading
    paint_label audio_panel_heading, 737, 523, 998, 545, DT_LEFT
    invoke SelectObject, rsi, [body_font]
    invoke SetTextColor, rsi, FOREGROUND
    paint_label volume_label, 737, 548, 930, 572, DT_LEFT
    invoke SetTextColor, rsi, MUTED
    mov ax, word [dev_saved]
    or ax, word [dev_saved+256]
    jz @f
    paint_label audio_custom, 737, 574, 998, 597, DT_LEFT
    jmp .volume_percent
@@:
    paint_label volume_device_label, 737, 574, 998, 597, DT_LEFT
.volume_percent:
    invoke SetTextColor, rsi, FOREGROUND
    paint_label volume_display_label, 930, 548, 998, 572, DT_RIGHT or DT_VCENTER
    paint_box outline_brush, 781, 615, 956, 621, 6
    imul eax, [playback_volume], 174
    add eax, 50
    xor edx, edx
    mov ecx, 100
    div ecx
    lea edi, [rax+781]
    paint_box mint_brush, 781, 615, edi, 621, 6
    invoke SelectObject, rsi, [accent_brush]
    lea eax, [rdi-7]
    add edi, 8
    invoke RoundRect, rsi, eax, 611, edi, 626, 15, 15
    jmp .panel_heading_done
.advanced_heading:
    paint_label route_heading, 737, 523, 998, 545, DT_LEFT
.panel_heading_done:
    invoke SelectObject,rsi,[body_font]
    invoke SetTextColor,rsi,MUTED
    paint_label mute_shortcut,498,631,685,664,DT_RIGHT or DT_VCENTER
    invoke SetTextColor, rsi, FOREGROUND
    invoke SelectObject, rsi, [heading_font]
    paint_label preview_label, 24, 46, 680, 90, DT_LEFT
    invoke SelectObject, rsi, [body_font]
    cmp [chat_visible],0
    jne .no_mute_badge
    cmp [voice_connected],0
    je .no_mute_badge
    cmp [mic_muted],0
    je .no_mute_badge
    paint_label mic_muted_label,456,117,678,150,DT_CENTER or DT_VCENTER
.no_mute_badge:
    cmp [chat_visible], 0
    je .peer_header
    cmp word [call_name],0
    je @f
    paint_label call_name_label,55,117,182,150,DT_LEFT or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX
    jmp .chat_hint
@@:
    paint_label chat_label, 55, 125, 185, 151, DT_LEFT
.chat_hint:
    invoke SetTextColor,rsi,MUTED
    paint_label chat_keys,195,117,560,150,DT_CENTER or DT_VCENTER
    invoke GetWindowTextLengthW,[chat_input]
    mov ebx,eax
    cmp eax,CHAT_LIMIT
    jb @f
    invoke SetTextColor,rsi,CAUTION
@@:
    invoke wsprintfW,chat_count_text,chat_count_format,ebx,CHAT_LIMIT
    paint_label chat_count_label,565,117,675,150,DT_RIGHT or DT_VCENTER
    jmp .stage_footer
.peer_header:
    cmp [preview_active], 0
    je @f
    paint_label preview_label_local, 55, 125, 185, 151, DT_LEFT
    jmp .stage_footer
@@:
    cmp word [call_name],0
    je @f
    paint_label call_name_label,55,117,309,150,DT_LEFT or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX
    jmp .peer_painted
@@:
    paint_label peer_caption, 55, 125, 185, 151, DT_LEFT
.peer_painted:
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
    paint_label footer_ready, 60, 516, 167, 542, DT_LEFT or DT_VCENTER or DT_END_ELLIPSIS
    jmp .end_paint
.footer_live:
    invoke SetTextColor, rsi, MINT
    paint_label duration_label, 60, 516, 167, 542, DT_LEFT or DT_VCENTER
    jmp .end_paint
.footer_reconnecting:
    invoke SetTextColor, rsi, CAUTION
    paint_label duration_label, 60, 516, 167, 542, DT_LEFT or DT_VCENTER
    jmp .end_paint
.footer_pending:
    invoke SetTextColor, rsi, CAUTION
    paint_label footer_pending, 60, 516, 167, 542, DT_LEFT or DT_VCENTER or DT_END_ELLIPSIS
.end_paint:
    cmp [event], 318h
    jne @f
    invoke RestoreDC, rsi, -1
    jmp .done
@@:
    cmp [paint_buffer], 0
    je .finish_paint
    invoke RestoreDC, rsi, [paint_saved]
    ; BeginPaint clips this single transfer to the damaged area and excludes controls.
    invoke BitBlt, [paint_target], 0, 0, 1056, 778, rsi, 0, 0, 00CC0020h
.finish_paint:
    invoke EndPaint, [hwnd], paint_state
    jmp .done
.draw_button:
    mov rbx, [lparam]
    cmp dword [rbx], 4
    jne .default
    mov rsi, [rbx+32]
    lea rdx, [rbx+40]
    mov r8, [card_brush]
    cmp dword [rbx+4], ID_BOOK
    je .background_button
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
    cmp ecx, ID_CHAT_SEND
    je .primary_button
    cmp ecx, ID_CHAT
    jne @f
    cmp [chat_unread], 0
    jne .primary_button
@@:
    cmp ecx, ID_VIDEO_CALL
    je .primary_button
    cmp ecx, ID_AUDIO_CALL
    je .audio_button
    cmp ecx, ID_HANGUP
    je .danger_button
    cmp ecx, ID_SCREEN
    jne @f
    cmp [screen_active], 0
    jne .danger_button
@@:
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
    invoke RoundRect, rsi, dword [rbx+40], dword [rbx+44], dword [rbx+48], dword [rbx+52], 18, 18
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
    cmp ecx, ID_CHAT_SEND
    je .button_ink
    cmp ecx, ID_CHAT
    jne @f
    cmp [chat_unread], 0
    jne .button_ink
@@:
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
    cmp eax, ID_SCREEN
    jne @f
    mov ax, 0E7F4h
    cmp [screen_active], 0
    je .glyph_ready
    mov ax, 0E71Ah
    jmp .glyph_ready
@@:
    cmp eax,ID_BOOK
    jne @f
    mov ax,0E716h
    jmp .glyph_ready
@@:
    cmp eax, ID_CHAT_SEND
    jne @f
    mov ax, 0E724h
    jmp .glyph_ready
@@:
    sub eax, ID_PASTE
    cmp eax, ID_VOICE_GENERATE - ID_PASTE
    ja .plain_text
    mov ax, [button_icons+rax*2]
    cmp dword [rbx+4], ID_CHAT
    jne @f
    cmp [chat_visible], 0
    je .glyph_ready
    mov ax, 0E72Bh
    jmp .glyph_ready
@@:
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
    cmp eax,703
    jne @f
    xor [camera_flip],1
    invoke RegSetKeyValueW,CURRENT_USER,settings_path,flip_key,4,camera_flip,4
    jmp .done
@@:
    cmp eax, DEV_BASE
    jb .regular
    cmp eax, DEV_TEST+2
    ja .regular
    cmp [voice_socket], -1
    jne .done
    cmp eax, DEV_TEST
    je .mic_test
    cmp eax, DEV_TEST+1
    je .test_output
    cmp eax, DEV_TEST+2
    je .camera
    cmp eax,703
    jne @f
    xor [camera_flip],1
    invoke RegSetKeyValueW,CURRENT_USER,settings_path,flip_key,4,camera_flip,4
    jmp .done
@@:
    cmp eax, DEV_BASE+192
    jae .done
    fastcall device_choose, eax
    invoke InvalidateRect, [hwnd], audio_route_rect, 0
    jmp .done
.test_output:
    call tone_play
    jmp .done
.regular:
    cmp eax,ID_CHAT_INPUT
    jne .regular_action
    cmp word [wparam+2],EN_CHANGE
    jne .done
    cmp [chat_visible],0
    je .done
    invoke InvalidateRect,[hwnd],chat_count_rect,0
    jmp .done
.regular_action:
    cmp eax,ID_BOOK
    jne @f
    call book_open
    jmp .done
@@:
    cmp eax, ID_SCREEN
    je .screen
    cmp eax, ID_CHAT
    je .toggle_chat
    cmp eax, ID_CHAT_SEND
    je .submit_chat
    cmp eax, ID_ERROR_LOG
    je .error_log
    cmp eax, ID_ROUTE_SETTINGS
    je .route_settings
    cmp eax, ID_FORGET_RELAY
    je .forget_relay
    cmp eax, ID_VOLUME_DOWN
    je .volume_down
    cmp eax, ID_VOLUME_UP
    je .volume_up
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
.screen:
    fastcall screen_toggle, [hwnd]
    jmp .done
.toggle_chat:
    mov [chat_unread], 0
    xor [chat_visible], 1
    call chat_show
    cmp [chat_visible], 0
    je .done
    invoke SetFocus, [chat_input]
    jmp .done
.submit_chat:
    call chat_submit
    jmp .done
.route_settings:
    xor [route_visible], 1
    fastcall show_route_controls, [hwnd]
    jmp .done
.forget_relay:
    cmp [voice_socket], -1
    jne .done
    mov word [saved_relay], 0
    invoke RegDeleteKeyValueW, CURRENT_USER, settings_path, relay_value
    jmp .done
.slider_begin:
    cmp [route_visible], 0
    jne .default
    movzx eax, word [lparam]
    sub eax, 773
    cmp eax, 190
    ja .default
    movzx eax, word [lparam+2]
    sub eax, 602
    cmp eax, 32
    ja .default
    invoke SetCapture, [hwnd]
.slider_move:
    test [wparam], 1
    jz .default
    invoke GetCapture
    cmp rax, [hwnd]
    jne .default
    cmp [route_visible], 0
    jne .slider_end
    movsx eax, word [lparam]
    sub eax, 781
    jge @f
    xor eax, eax
@@:
    imul eax, 100
    add eax, 87
    xor edx, edx
    mov ecx, 174
    div ecx
    cmp eax, 100
    jbe @f
    mov eax, 100
@@:
    cmp eax, [playback_volume]
    je .done
    mov [playback_volume], eax
    call render_volume
    jmp .done
.slider_end:
    invoke GetCapture
    cmp rax, [hwnd]
    jne .default
    invoke ReleaseCapture
    jmp .store_volume
.volume_down:
    mov eax, [playback_volume]
    sub eax, 10
    jnc .set_volume
    xor eax, eax
    jmp .set_volume
.volume_up:
    mov eax, [playback_volume]
    add eax, 10
    cmp eax, 100
    jbe .set_volume
    mov eax, 100
.set_volume:
    mov [playback_volume], eax
.store_volume:
    invoke RegSetKeyValueW, CURRENT_USER, settings_path, volume_value, 4, playback_volume, 4
    call render_volume
    jmp .done
.error_log:
    fastcall log_open, [hwnd]
    jmp .done
.update_check:
    fastcall update_launch, 1
    jmp .done
.voice_generate:
    cmp [voice_socket], -1
    jne .done
    call voice_generate_key
    mov [voice_state],key_crypto_hint
    test eax,eax
    jz @f
    mov [voice_state],voice_key_created_label
@@:
    fastcall voice_render,[hwnd]
    jmp .done
.camera:
    cmp [voice_socket], -1
    jne @f
    call preview_toggle
    jmp .done
@@:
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
    cmp [wparam], PREVIEW_TIMER
    jne @f
    call preview_poll
    jmp .done
@@:
    cmp [wparam], TONE_TIMER
    jne @f
    call tone_poll
    jmp .done
@@:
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
    cmp [mic_muted], 0
    je @f
    mov [mic_test], 0
    jmp .mic_muted
@@:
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
.settings:
    invoke CreatePopupMenu
    test rax, rax
    jz .done
    mov rbx, rax
    mov eax, [ui_language]
    fastcall device_menu, rbx, 0
    fastcall device_menu, rbx, 1
    call mf_refresh
    fastcall device_menu, rbx, 2
    invoke AppendMenuW, rbx, 800h, 0, 0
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
    mov eax, [ui_language]
    mov r9, [log_menu_label+rax*8]
    invoke AppendMenuW, rbx, 0, ID_ERROR_LOG, r9
    mov eax, [ui_language]
    mov r9, [route_menu_label+rax*8]
    xor edx, edx
    cmp [route_visible], 0
    je @f
    mov edx, 8
@@:
    invoke AppendMenuW, rbx, edx, ID_ROUTE_SETTINGS, r9
    cmp word [saved_relay], 2
    jne @f
    mov eax, [ui_language]
    mov r9, [relay_forget_label+rax*8]
    invoke AppendMenuW, rbx, 0, ID_FORGET_RELAY, r9
@@:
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
    call render_volume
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
    jnz .stun_started
    invoke GetLastError
    log_error log_stun_thread, eax
    jmp .stun_done
.stun_started:
    invoke CloseHandle, rax
    jmp .done
.stun_done:
    lea rbx, [stun_error]
    cmp [event], WM_STUN_DONE
    jne @f
    cmp [wparam], 1
    je .stun_ok
    log_error log_stun_failed, dword [lparam]
    jmp @f
.stun_ok:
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
    call peer_check
    test eax,eax
    jz .invalid
    lea edi,[rax*2+2]
    invoke RegSetKeyValueW, CURRENT_USER, settings_path, value_name, 1, peer_buffer, edi
    test eax, eax
    jnz .save_failed
    invoke SetWindowTextW, [peer_edit], peer_buffer
    cmp edi,258
    jne @f
    status legacy_save_hint
    jmp .done
@@:
    status saved_label
    jmp .done
.invalid:
    mov rax,[input_hint]
    mov [current_status],rax
    call render_status
    jmp .done
.save_failed:
    log_error log_contact_save, eax
    status save_error
    jmp .done
.color:
    mov rbx, [lparam]
    invoke SetTextColor, [wparam], FOREGROUND
    cmp [event], WM_CTLCOLOREDIT
    je .field_color
    cmp rbx, [chat_history]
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
    cmp [paint_buffer], 0
    je @f
    invoke DeleteDC, [paint_buffer]
    invoke DeleteObject, [paint_bitmap]
    mov [paint_buffer], 0
@@:
    call preview_close
    call tone_close
    invoke KillTimer, [hwnd], UPDATE_TIMER
    fastcall voice_stop, [hwnd]
    fastcall mic_stop, [hwnd]
    call mf_clear
    call mf_reap
    cmp [mf_worker],0
    jne @f
    cmp [mf_started],0
    je @f
    invoke MFShutdown
    invoke CoUninitialize
@@:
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

include 'log.inc'
include 'stun.inc'
include 'profile.inc'
include 'identity.inc'
include 'audio.inc'
include 'voice.inc'
include 'chat.inc'
include 'screen.inc'
include 'voice-crypto.inc'
include 'discovery.inc'
include 'video.inc'
include 'mf-camera.inc'
include 'jpeg.inc'
include 'update.inc'
include 'relay.inc'
include 'call-settings.inc'
include 'devices.inc'
include 'contacts.inc'

section '.data' data readable writeable
include 'devices-data.inc'
include 'mf-data.inc'
include 'hd-data.inc'
include 'contacts-data.inc'
log_ready db 0
log_environment du 'LOCALAPPDATA',0
log_directory du '\EvilFox',0
log_filename du '\errors.log',0
log_notepad du '\notepad.exe',0
log_open_format du '"%s"',0
log_format db '%04u-%02u-%02uT%02u:%02u:%02uZ %s code=0x%08X',13,10,0
log_app_start db 'app.start',0
log_control_creation db 'app.control_creation_id',0
log_identity db 'profile.identity',0
log_contact_save db 'profile.save_contact',0
log_socket_start db 'network.winsock_start',0
log_socket_open db 'network.socket_open',0
log_socket_bind db 'network.bind',0
log_socket_connect db 'network.connect',0
log_socket_mode db 'network.nonblocking',0
log_discovery db 'network.discovery',0
log_address db 'call.invalid_endpoint',0
log_peer_id db 'call.invalid_peer_id',0
log_key_format db 'call.invalid_key_format',0
log_cng db 'call.crypto_init',0
log_call_timer db 'call.timer',0
log_call_lost db 'call.connection_lost',0
log_call_timeout db 'call.connection_timeout',0
log_discovery_timeout db 'network.discovery_timeout',0
log_relay_timeout db 'relay.no_response',0
log_relay_peer db 'relay.peer_timeout',0
log_playback db 'audio.playback_init',0
log_playback_write db 'audio.playback_write',0
log_capture db 'audio.capture_init',0
log_capture_write db 'audio.capture_requeue',0
log_mic_timer db 'audio.test_timer',0
log_camera db 'video.camera_unavailable',0
log_camera_frames db 'video.frames_unavailable',0
log_stun_thread db 'stun.worker_start',0
log_stun_failed db 'stun.failed',0
log_update_launch db 'update.launch',0
bilingual log_menu_label, 'Открыть журнал ошибок', 'Open error log'
bilingual log_missing_label, 'Журнал ошибок пуст или недоступен.', 'The error log is empty or unavailable.'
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
paint_target dq 0
paint_buffer dq 0
paint_bitmap dq 0
paint_saved dd 0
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
video_present db 0
align 2
video_remote_visible db 0
video_empty_frames db 0
video_rect RECT 32, 107, 693, 501
call_name rw 33
call_name_label dq call_name,call_name
call_started dq 0
clock_next dq 0
duration_label dq duration_text,duration_text
duration_text rw 48
duration_format du '%02u:%02u:%02u',0
bilingual retry_time, 'Связь %u:%02u', 'Retry %u:%02u'
clock_rect RECT 55,512,169,545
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
video_staging rb VIDEO_CHUNK*64
video_remote_pixels rb VIDEO_BYTES
bilingual video_remote_label, 'Видео собеседника', 'Incoming video'
bilingual video_live_label, 'Камера включена. Идёт видеозвонок.', 'Camera is on. Video call is active.'
bilingual video_error_label, 'Камера недоступна. Аудиозвонок продолжается.', 'Camera unavailable. The audio call continues.'
bilingual video_mute_label, 'Выкл. видео', 'Video off'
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
input_hint dq 0
input_reason dd 0
bilingual legacy_call_hint, 'Для звонка нужен ID fox- из FASM.', 'Calls require a native fox- ID.'
bilingual legacy_save_hint, 'ID сохранён. Для звонка нужен ID fox- из FASM.', 'ID saved. Calls require a native fox- ID.'
bilingual key_empty_hint, 'Вставьте ключ или нажмите «Создать».', 'Paste a key or select Generate.'
bilingual key_id_hint, 'Здесь нужен общий ключ, а не ID.', 'Paste a shared key here, not an ID.'
bilingual key_crypto_hint, 'Ошибка шифрования. См. журнал.', 'Encryption error. Check the log.'
voice_key_text rw 258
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
route_controls:
voice_ip_edit dq 0
voice_local_edit dq 0
voice_remote_edit dq 0
voice_ip_caption dq 0
voice_local_caption dq 0
voice_remote_caption dq 0
route_controls_end:
volume_down dq 0
volume_up dq 0
audio_controls_end:
audio_route_rect RECT 730, 518, 1005, 644
route_visible dd 0
playback_volume dd 100
volume_bytes dd 4
align 2
volume_display_label dq volume_text, volume_text
volume_text rw 12
volume_format du '%u%%',0
volume_value du 'PlaybackVolume',0
relay_value du 'RelayEndpoint',0
saved_relay rb 16
saved_relay_bytes dd 16
voice_auto_relay db 0
voice_explicit_relay db 0
voice_auto_at dq 0
align 2
bilingual audio_panel_heading, 'Звук в EvilFox', 'EvilFox audio'
bilingual volume_label, 'Громкость собеседника', 'Call volume'
bilingual volume_device_label, 'Автовыбор гарнитуры', 'Automatic headset selection'
bilingual volume_down_label, '−', '−'
bilingual volume_up_label, '+', '+'
bilingual route_menu_label, 'Расширенные настройки сети', 'Advanced network settings'
bilingual relay_forget_label, 'Забыть сохранённый ретранслятор', 'Forget saved relay'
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
voice_play_error_logged db 0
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
bilingual voice_id_error_label, 'Введите ID собеседника (fox-…).', 'Add a peer ID or configure a relay.'
voice_reconnecting db 0
voice_local dw 2, 0
            dd 0
            dq 0
voice_remote dw 2, 0
             dd 0
             dq 0
voice_bound rb 16
voice_bound_size dd 16
voice_port_valid dd 0
voice_nonblock dd 1
voice_false dd 0
voice_ioctl_bytes dd 0
voice_default_port du '45671', 0
voice_ip_text rw 22
voice_via_relay db 0
relay_prefix du 'relay:'
relay_domain db 'EvilFox UDP relay room v1'
relay_domain_bytes = $ - relay_domain
align 8
relay_next dq 0
relay_join db 'EFR1'
relay_room rb 32
relay_session dq 0
relay_cookie rb 16
relay_join_bytes = $ - relay_join
voice_wsa rb 512
voice_hello dd VOICE_MAGIC
            db VOICE_HELLO
            dq 0
voice_end dd VOICE_MAGIC
          db VOICE_END
          dq 0
align 8
chat_input dq 0
chat_history dq 0
chat_button dq 0
chat_send_button dq 0
chat_retry dq 0
chat_last dd 0
chat_sequence dd 0
bilingual mute_shortcut, 'Микрофон  Ctrl+Shift+M', 'Microphone  Ctrl+Shift+M'
bilingual chat_keys, 'Enter — отправить     Esc — к звонку', 'Enter to send     Esc to return'
chat_count_rect RECT 560,116,680,152
chat_count_label dq chat_count_text,chat_count_text
chat_count_format du '%u / %u',0
chat_count_text rw 24
chat_visible dd 0
chat_unread dd 0
chat_pending db 0
chat_attempts db 0
chat_newline du 13,10,0
bilingual chat_label, 'Чат', 'Chat'
bilingual back_label, 'К звонку', 'Back to call'
bilingual send_label, 'Отправить', 'Send'
bilingual sending_label, 'Отправка…', 'Sending…'
bilingual chat_new, 'Сообщение', 'New message'
bilingual chat_me, 'Вы  ·  ', 'You  ·  '
bilingual chat_peer, 'Собеседник  ·  ', 'Peer  ·  '
bilingual chat_failure, 'Доставка не подтверждена', 'Delivery unconfirmed'
chat_packet dd VOICE_MAGIC
            db CHAT_DATA
            dq 0
            rb VOICE_BYTES
chat_ack_packet dd VOICE_MAGIC
                db CHAT_ACK
                dq 0
                rb VOICE_BYTES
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
bilingual voice_ip_label, 'IPv4 / relay:IPv4 / пусто для ID', 'IPv4 / relay:IPv4 / blank for ID'
bilingual voice_local_label, 'Свой порт', 'Local port'
bilingual voice_remote_label, 'Удалённый порт', 'Peer port'
bilingual voice_key_label, 'Общий ключ', 'Shared key'
bilingual voice_generate_label, 'Создать', 'Generate'
bilingual voice_key_created_label, 'Ключ создан. Передайте его собеседнику.', 'Key created. Share it with the other person.'
bilingual voice_key_error_label, 'Общий ключ — 32 знака 0–9, a–f.', 'Use 32 hex digits for the shared key.'
bilingual voice_idle_label, 'Укажите тот же ключ, что у собеседника.', 'Use the same shared key on both clients.'
bilingual voice_relay_label, 'Ждём собеседника на ретрансляторе…', 'Waiting for the peer on the relay…'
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
bilingual mic_mute_label, 'Выкл. микр.', 'Mute mic'
bilingual mic_unmute_label, 'Вкл. микр.', 'Unmute mic'
bilingual mic_idle_label, 'Проверка по запросу', 'Microphone test is idle'
bilingual mic_muted_label, 'Микрофон выключен', 'Microphone is muted'
bilingual mic_level_label, 'Микрофон работает · %u%%', 'Microphone working · %u%%'
bilingual mic_error_label, 'Микрофон недоступен', 'Microphone unavailable'
bilingual audio_call_label, 'Аудиозвонок', 'Audio call'
bilingual video_call_label, 'Видеозвонок', 'Video call'
bilingual camera_label, 'Вкл. видео', 'Video on'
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
button_icons dw 0E77Fh, 0E74Eh, 0E8C8h, 0EB51h, 0E701h, 0, 0
             dw 0E8BDh, 0E713h, 0, 0, 0, 0, 0E74Eh, 0, 0E8C8h
             dw 0E720h, 0E720h, 0E717h, 0E714h, 0E714h, 0E137h
             dw 0, 0, 0, 0, 0, 0, 0E72Eh
stage_outer_brush dq 0
window_gradient:
    dd 0, 0
    dw 1A00h, 2A00h, 2C00h, 0
    dd 1060, 780
    dw 1000h, 1900h, 1C00h, 0
stage_gradient:
    dd 32, 107
    dw 1420h, 2920h, 3020h, 0
    dd 693, 501
    dw 2040h, 4540h, 4220h, 0
stage_camera_icon dq stage_camera_glyph, stage_camera_glyph
stage_camera_glyph du 0E714h, 0
gradient_edges dd 0, 1
dark_mode dd 1
title_color dd BACKGROUND
peer_bytes dd 514
language_bytes dd 4
ui_language dd 0
current_status dq help_label
buttons dq ID_BOOK, book_title, ID_PASTE, paste_label, ID_COPY, copy_label, ID_SAVE, save_label
        dq ID_DONATE, donate_label, ID_STUN, stun_label
        dq ID_CHAT, chat_label, ID_SETTINGS, settings_label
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
bilingual nick_save_label, 'Сохранить', 'Save name'
bilingual nick_hide_label, 'Скрыть ник', 'Hide nickname'
bilingual nick_saved, 'Ник сохранён на этом компьютере.', 'Nickname saved on this computer.'
bilingual avatar_pick_label, 'Загрузить аватар', 'Choose avatar'
bilingual avatar_reset_label, 'Стандартный аватар', 'Reset avatar'
bilingual avatar_saved, 'Аватар выбран.', 'Avatar selected.'
bilingual avatar_reset, 'Стандартный аватар восстановлен.', 'Default avatar restored.'
bilingual avatar_error, 'Не удалось загрузить или сохранить аватар.', 'Could not load or save the avatar.'
bilingual profile_error, 'Не удалось сохранить профиль.', 'Could not save the profile.'
peer_buffer rw 258
class_name du 'EvilFoxNativeWindow', 0
window_title du 'EvilFox Video Chat - FASM', 0
bilingual heading, 'EvilFox Video Chat · 3.0.0 BETA', 'EvilFox Video Chat · 3.0.0 BETA'
bilingual preview_label, 'Комната звонка', 'Call room'
bilingual id_label, 'ID собеседника', 'Peer ID'
bilingual panel_heading, 'Собеседник и ID', 'Contact and ID'
bilingual route_heading, 'Маршрут звонка', 'Call route'
bilingual peer_caption, 'Собеседник', 'Other person'
bilingual self_caption, 'Вы', 'You'
bilingual room_label, 'Ожидание собеседника', 'Waiting for the other person'
bilingual room_note, 'Введите ID и выберите аудио или видео.', 'Enter a peer ID and choose audio or video.'
bilingual footer_ready, 'Готов к звонку', 'Ready to call'
bilingual footer_live, 'В звонке', 'Connected'
bilingual footer_pending, 'Подключение…', 'Connecting…'
bilingual footer_reconnecting, 'Повтор…', 'Retrying…'
bilingual paste_label, 'Вставить ID', 'Paste ID'
bilingual save_label, 'Сохранить ID', 'Save ID'
bilingual copy_label, 'Копировать', 'Copy ID'
bilingual donate_label, 'Поддержать', 'Support'
bilingual help_label, 'Вставьте ID собеседника или поделитесь своим.', 'Paste a contact’s ID or share yours.'
bilingual saved_label, 'ID сохранён на этом компьютере.', 'Peer ID saved on this computer.'
bilingual invalid_label, 'Нужен ID вида fox- и 32 знака 0–9, a–f.', 'Use fox- followed by 32 hex digits.'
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
align 8
screen_button dq 0
screen_caption dq 0
screen_bits dq 0
screen_active dd 0
bilingual share_label, 'Экран', 'Screen'
bilingual screen_stop_label, 'Стоп', 'Stop'
bilingual screen_question, 'Показать собеседнику весь основной экран, включая уведомления?', 'Share your entire primary screen, including notifications?'
bilingual screen_live, 'Вы показываете экран', 'Sharing your screen'
bilingual screen_failure, 'Не удалось получить изображение экрана.', 'Unable to capture the screen.'
static_class du 'STATIC', 0
edit_class du 'EDIT', 0
button_class du 'BUTTON', 0
face du 'Segoe UI', 0
id_font dq 0
id_face du 'Consolas', 0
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
log_path rw 1024
log_open_arg rw 1024
log_editor rw 512
log_line rb 192
align 16
hd_local rb 640*480*4
hd_pending rb 640*480*4
hd_remote rb 640*480*4
jpeg_bytes rb VIDEO_CHUNK*64+8

section '.idata' import data readable writeable
library shlwapi,'shlwapi.dll', ole32, 'ole32.dll', mfplat, 'mfplat.dll', mfapi, 'mf.dll', mfread, 'mfreadwrite.dll', \
        kernel32, 'KERNEL32.DLL', user32, 'USER32.DLL', gdi32, 'GDI32.DLL', \
        advapi32, 'ADVAPI32.DLL', shell32, 'SHELL32.DLL', dwmapi, 'DWMAPI.DLL', \
        ws2_32, 'WS2_32.DLL', bcrypt, 'BCRYPT.DLL', comdlg32, 'COMDLG32.DLL', gdiplus, 'GDIPLUS.DLL', winmm, 'WINMM.DLL', crypt32, 'CRYPT32.DLL', avicap32, 'AVICAP32.DLL'
import ole32, CoInitializeEx,'CoInitializeEx',CoUninitialize,'CoUninitialize',CoTaskMemFree,'CoTaskMemFree'
import mfplat, MFStartup,'MFStartup',MFShutdown,'MFShutdown',MFCreateAttributes,'MFCreateAttributes',MFCreateMediaType,'MFCreateMediaType'
import mfapi, MFEnumDeviceSources,'MFEnumDeviceSources'
import mfread, MFCreateSourceReaderFromMediaSource,'MFCreateSourceReaderFromMediaSource'
import kernel32, LocalFree,'LocalFree', GetModuleHandleW, 'GetModuleHandleW', ExitProcess, 'ExitProcess', \
       CreateThread, 'CreateThread', CloseHandle, 'CloseHandle', lstrlenW, 'lstrlenW', lstrcpyW, 'lstrcpyW', \
       CreateMutexW, 'CreateMutexW', WaitForSingleObject, 'WaitForSingleObject', ReleaseMutex, 'ReleaseMutex', lstrcmpW, 'lstrcmpW', GetTickCount64, 'GetTickCount64', \
       GetSystemDirectoryW, 'GetSystemDirectoryW', GetModuleFileNameW, 'GetModuleFileNameW', \
       MultiByteToWideChar, 'MultiByteToWideChar', GetCurrentProcessId, 'GetCurrentProcessId', \
       SetEnvironmentVariableW, 'SetEnvironmentVariableW', CreateProcessW, 'CreateProcessW', \
       GetEnvironmentVariableW, 'GetEnvironmentVariableW', CreateDirectoryW, 'CreateDirectoryW', \
       GetFileAttributesW, 'GetFileAttributesW', GetLastError, 'GetLastError', GetSystemTime, 'GetSystemTime', \
       CreateFileW, 'CreateFileW', GetFileSizeEx, 'GetFileSizeEx', SetFilePointer, 'SetFilePointer', \
       SetEndOfFile, 'SetEndOfFile', WriteFile, 'WriteFile'
import user32, GetKeyState,'GetKeyState',DialogBoxParamW,'DialogBoxParamW', EndDialog,'EndDialog', SetDlgItemTextW,'SetDlgItemTextW', \
       GetDlgItemTextW,'GetDlgItemTextW', SendDlgItemMessageW,'SendDlgItemMessageW', RegisterClassExW, 'RegisterClassExW', CreateWindowExW, 'CreateWindowExW', ShowWindow, 'ShowWindow', \
       GetMessageW, 'GetMessageW', TranslateMessage, 'TranslateMessage', DispatchMessageW, 'DispatchMessageW', \
       DefWindowProcW, 'DefWindowProcW', LoadCursorW, 'LoadCursorW', SendMessageW, 'SendMessageW', \
       GetWindowTextLengthW,'GetWindowTextLengthW',GetWindowTextW, 'GetWindowTextW', SetWindowTextW, 'SetWindowTextW', PostQuitMessage, 'PostQuitMessage', \
       MessageBoxW, 'MessageBoxW', IsDialogMessageW, 'IsDialogMessageW', \
       BeginPaint, 'BeginPaint', EndPaint, 'EndPaint', DrawTextW, 'DrawTextW', \
       EnableWindow, 'EnableWindow', PostMessageW, 'PostMessageW', wsprintfW, 'wsprintfW', wsprintfA, 'wsprintfA', \
       FillRect, 'FillRect', InflateRect, 'InflateRect', DrawFocusRect, 'DrawFocusRect', \
       CreatePopupMenu, 'CreatePopupMenu', AppendMenuW, 'AppendMenuW', CheckMenuRadioItem, 'CheckMenuRadioItem', \
       GetWindowRect, 'GetWindowRect', TrackPopupMenu, 'TrackPopupMenu', DestroyMenu, 'DestroyMenu', \
       SetCapture, 'SetCapture', GetCapture, 'GetCapture', ReleaseCapture, 'ReleaseCapture', \
       GetDlgItem, 'GetDlgItem', InvalidateRect, 'InvalidateRect', LoadIconW, 'LoadIconW', DrawIconEx, 'DrawIconEx', \
       SetTimer, 'SetTimer', KillTimer, 'KillTimer', GetDlgItemInt, 'GetDlgItemInt', DestroyWindow, 'DestroyWindow', SetFocus, 'SetFocus', GetFocus, 'GetFocus', GetDC, 'GetDC', ReleaseDC, 'ReleaseDC', GetSystemMetrics, 'GetSystemMetrics'
import gdi32, CreateFontW, 'CreateFontW', CreateSolidBrush, 'CreateSolidBrush', DeleteObject, 'DeleteObject', \
       SetTextColor, 'SetTextColor', SetBkColor, 'SetBkColor', SetBkMode, 'SetBkMode', \
       GetStockObject, 'GetStockObject', SelectObject, 'SelectObject', RoundRect, 'RoundRect', \
       SaveDC, 'SaveDC', RestoreDC, 'RestoreDC', CreateRoundRectRgn, 'CreateRoundRectRgn', \
       SelectClipRgn, 'SelectClipRgn', GdiGradientFill, 'GdiGradientFill', Ellipse, 'Ellipse', StretchDIBits, 'StretchDIBits', SetPixelV, 'SetPixelV', \
       CreateCompatibleBitmap, 'CreateCompatibleBitmap', BitBlt, 'BitBlt', \
       CreateCompatibleDC, 'CreateCompatibleDC', DeleteDC, 'DeleteDC', CreateDIBSection, 'CreateDIBSection', \
       StretchBlt, 'StretchBlt', SetStretchBltMode, 'SetStretchBltMode', GdiFlush, 'GdiFlush'
import advapi32, RegGetValueW, 'RegGetValueW', RegSetKeyValueW, 'RegSetKeyValueW', RegDeleteKeyValueW, 'RegDeleteKeyValueW'
import shell32, ShellExecuteW, 'ShellExecuteW'
import dwmapi, DwmSetWindowAttribute, 'DwmSetWindowAttribute'
import ws2_32, WSAStartup, 'WSAStartup', WSACleanup, 'WSACleanup', GetAddrInfoW, 'GetAddrInfoW', \
       FreeAddrInfoW, 'FreeAddrInfoW', socket, 'socket', setsockopt, 'setsockopt', connect, 'connect', \
       send, 'send', recv, 'recv', closesocket, 'closesocket', InetNtopW, 'InetNtopW', \
       InetPtonW, 'InetPtonW', bind, 'bind', ioctlsocket, 'ioctlsocket', WSAIoctl, 'WSAIoctl', sendto, 'sendto', recvfrom, 'recvfrom', WSAGetLastError, 'WSAGetLastError', getsockname, 'getsockname'
import bcrypt, BCryptGenRandom, 'BCryptGenRandom', BCryptHash, 'BCryptHash', BCryptOpenAlgorithmProvider, 'BCryptOpenAlgorithmProvider', \
       BCryptSetProperty, 'BCryptSetProperty', BCryptGenerateSymmetricKey, 'BCryptGenerateSymmetricKey', \
       BCryptEncrypt, 'BCryptEncrypt', BCryptDecrypt, 'BCryptDecrypt', BCryptDestroyKey, 'BCryptDestroyKey', \
       BCryptCloseAlgorithmProvider, 'BCryptCloseAlgorithmProvider'
import avicap32, capGetDriverDescriptionW, 'capGetDriverDescriptionW', capCreateCaptureWindowW, 'capCreateCaptureWindowW'
import crypt32, CryptProtectData,'CryptProtectData',CryptUnprotectData,'CryptUnprotectData', CryptStringToBinaryW, 'CryptStringToBinaryW', CryptBinaryToStringW, 'CryptBinaryToStringW'
import comdlg32, GetOpenFileNameW, 'GetOpenFileNameW'
import shlwapi, StrStrIW,'StrStrIW',SHCreateMemStream,'SHCreateMemStream'
import gdiplus, GdipCreateBitmapFromScan0,'GdipCreateBitmapFromScan0',GdipSaveImageToStream,'GdipSaveImageToStream', \
       GdipLoadImageFromStream,'GdipLoadImageFromStream',GdipGetImageWidth,'GdipGetImageWidth',GdipGetImageHeight,'GdipGetImageHeight', \
       GdipGetImageGraphicsContext,'GdipGetImageGraphicsContext', \
       GdiplusStartup, 'GdiplusStartup', GdiplusShutdown, 'GdiplusShutdown', \
       GdipLoadImageFromFile, 'GdipLoadImageFromFile', GdipDisposeImage, 'GdipDisposeImage', \
       GdipCreateFromHDC, 'GdipCreateFromHDC', GdipDeleteGraphics, 'GdipDeleteGraphics', GdipDrawImageRectI, 'GdipDrawImageRectI'

import winmm, waveInGetDevCapsW, 'waveInGetDevCapsW', waveOutGetDevCapsW, 'waveOutGetDevCapsW', \
       waveInOpen, 'waveInOpen', waveInPrepareHeader, 'waveInPrepareHeader', \
       waveInAddBuffer, 'waveInAddBuffer', waveInStart, 'waveInStart', waveInReset, 'waveInReset', \
       waveInUnprepareHeader, 'waveInUnprepareHeader', waveInClose, 'waveInClose', \
       waveOutOpen, 'waveOutOpen', waveOutPrepareHeader, 'waveOutPrepareHeader', waveOutWrite, 'waveOutWrite', \
       waveOutReset, 'waveOutReset', waveOutUnprepareHeader, 'waveOutUnprepareHeader', waveOutClose, 'waveOutClose'

section '.rsrc' resource data readable
directory RT_GROUP_ICON, icon_groups, RT_ICON, icons, RT_VERSION, versions, RT_DIALOG, book_dialogs
include 'contacts-dialog.inc'
resource icon_groups, 1, LANG_NEUTRAL, app_icon
resource icons, 1, LANG_NEUTRAL, app_icon_image
icon app_icon, app_icon_image, 'evilfox.ico'
resource versions, 1, 0409h, version_record

version_record dd RVA version_data, version_end-version_data, 0, 0
version_data:
    dw version_end-version_data, 52, 0
    du 'VS_VERSION_INFO', 0
    align 4
    dd 0FEEF04BDh, 10000h, 30000h, 0, 30000h, 0, 3Fh, 2, 40004h, 1, 0, 0, 0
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
    du '3.0.0 BETA', 0
file_version_end:
    align 4
product_version:
    dw product_version_end-product_version, 11, 1
    du 'ProductVersion', 0
    align 4
    du '3.0.0 BETA', 0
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
