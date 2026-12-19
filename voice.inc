; Direct IPv4 UDP voice with authenticated media.
VOICE_TIMER = 2
VOICE_BYTES = 640
VOICE_INPUTS = 4
VOICE_OUTPUTS = 8
VOICE_SLOT = 48 + VOICE_BYTES
VOICE_MAGIC = 31465645h
VOICE_HELLO = 1
VOICE_END = 2

proc voice_start uses rbx, owner
    mov [owner], rcx
    mov [video_frame_id], 0
    mov [voice_play_error_logged], 0
    mov [voice_by_id], 0
    mov [voice_via_relay], 0
    mov [voice_auto_relay], 0
    mov [voice_explicit_relay], 0
    mov [voice_route_ready], 0
    cmp [book_pick],0
    jne .automatic
    cmp [route_visible], 0
    je .automatic
    invoke GetWindowTextW, [voice_ip_edit], voice_ip_text, 22
    test eax, eax
    jnz .manual_address
.automatic:
    call discovery_prepare
    test eax, eax
    jz .relay_only
    mov [voice_by_id], 1
    cmp word [saved_relay], 2
    jne .automatic_port
    mov [voice_auto_relay], 1
.automatic_port:
    mov word [voice_local+2], 0
    jmp .key
.relay_only:
    cmp [input_reason],1
    jne .id_error
    cmp word [saved_relay], 2
    jne .id_error
    call use_saved_relay
    mov word [voice_local+2], 0
    jmp .key
.manual_address:
    lea rdx, [voice_ip_text]
    mov rax, qword [relay_prefix]
    cmp qword [rdx], rax
    jne .parse_address
    mov eax, dword [relay_prefix+8]
    cmp dword [rdx+8], eax
    jne .parse_address
    mov [voice_via_relay], 1
    mov [voice_explicit_relay], 1
    add rdx, 12
.parse_address:
    invoke InetPtonW, 2, rdx, voice_remote+4
    cmp eax, 1
    jne .address_error
    mov al, byte [voice_remote+4]
    test al, al
    jz .address_error
    cmp al, 224
    jae .address_error
.local_port:
    cmp [voice_via_relay], 0
    jne .ephemeral
    cmp [voice_auto_relay], 0
    je .read_local_port
.ephemeral:
    mov word [voice_local+2], 0
    jmp .read_remote_port
.read_local_port:
    invoke GetDlgItemInt, [owner], ID_VOICE_LOCAL, voice_port_valid, 0
    cmp eax, 1024
    jb .address_error
    cmp eax, 65535
    ja .address_error
    xchg al, ah
    mov word [voice_local+2], ax
.read_remote_port:
    cmp [voice_by_id], 0
    jne .key
    invoke GetDlgItemInt, [owner], ID_VOICE_REMOTE, voice_port_valid, 0
    cmp eax, 1024
    jb .address_error
    cmp eax, 65535
    ja .address_error
    xchg al, ah
    mov word [voice_remote+2], ax
.key:
    call voice_crypto_start
    test eax, eax
    jz .key_error
    call preview_close
    call tone_close
    status help_label
    invoke WSAStartup, 0202h, voice_wsa
    test eax, eax
    jnz .wsa_error
    mov [voice_wsa_open], 1
    invoke socket, 2, 2, 17
    cmp rax, -1
    je .socket_error
    mov [voice_socket], rax
    invoke bind, [voice_socket], voice_local, 16
    test eax, eax
    jnz .bind_error
    cmp [voice_by_id], 0
    jne .discovery
    invoke connect, [voice_socket], voice_remote, 16
    test eax, eax
    jnz .connect_error
    mov [voice_route_ready], 1
    jmp .nonblock
.discovery:
    mov [voice_bound_size], 16
    invoke getsockname, [voice_socket], voice_bound, voice_bound_size
    test eax, eax
    jnz .bind_error
    mov ax, word [voice_bound+2]
    mov word [voice_local+2], ax
    call discovery_open
    test eax, eax
    jnz .nonblock
    cmp [voice_auto_relay], 0
    je .cleanup_error
    mov [voice_by_id], 0
    mov [voice_auto_relay], 0
    call use_saved_relay
    invoke connect, [voice_socket], voice_remote, 16
    test eax, eax
    jnz .connect_error
    mov [voice_route_ready], 1
.nonblock:
    invoke ioctlsocket, [voice_socket], 8004667Eh, voice_nonblock
    test eax, eax
    jnz .socket_mode_error
    ; Ignore asynchronous ICMP port-unreachable on a connectionless call.
    invoke WSAIoctl, [voice_socket], 9800000Ch, voice_false, 4, 0, 0, voice_ioctl_bytes, 0, 0
    call open_call_output
    test eax, eax
    jnz .audio_error
    lea rbx, [voice_output]
.prepare:
    lea rax, [rbx+48]
    mov [rbx], rax
    mov dword [rbx+8], VOICE_BYTES
    mov dword [rbx+24], 0
    invoke waveOutPrepareHeader, [voice_out], rbx, 48
    test eax, eax
    jnz .audio_error
    add rbx, VOICE_SLOT
    cmp rbx, voice_output_end
    jb .prepare
    fastcall mic_stop, [owner]
    mov [mic_test], 0
    invoke SetTimer, [owner], VOICE_TIMER, 10, 0
    test rax, rax
    jz .timer_error
    invoke GetTickCount64
    mov [voice_deadline], rax
    add [voice_deadline], 45000
    add rax, 6000
    mov [voice_auto_at], rax
    mov [voice_reconnecting], 0
    mov [voice_hello_at], 0
    mov [voice_state], voice_wait_label
    cmp [voice_via_relay], 0
    je .discovery_status
    call relay_prepare
    mov [voice_state], voice_relay_label
.discovery_status:
    cmp [voice_by_id], 0
    je .started
    mov [voice_state], voice_discovery_label
.started:
    mov rdx,[book_pick]
    test rdx,rdx
    jz @f
    add rdx,BOOK_NAME
    invoke lstrcpyW,call_name,rdx
@@:
    fastcall voice_render, [owner]
    ret
.id_error:
    log_error log_peer_id,[input_reason]
    invoke SetFocus,[peer_edit]
    jmp .input_error
.key_error:
    invoke SetFocus,[voice_key_edit]
.input_error:
    mov rax,[input_hint]
    mov [voice_state],rax
    jmp .render
.address_error:
    log_error log_address, 0
    mov [voice_state], voice_address_error_label
    jmp .render
.audio_error:
    log_error log_playback, eax
    fastcall voice_stop, [owner]
    mov [voice_state], voice_device_error_label
    jmp .render
.wsa_error:
    log_error log_socket_start, eax
    jmp .cleanup_error
.socket_error:
    log_socket log_socket_open
    jmp .cleanup_error
.bind_error:
    log_socket log_socket_bind
    jmp .cleanup_error
.connect_error:
    log_socket log_socket_connect
    jmp .cleanup_error
.socket_mode_error:
    log_socket log_socket_mode
    jmp .cleanup_error
.timer_error:
    invoke GetLastError
    log_error log_call_timer, eax
.cleanup_error:
    fastcall voice_stop, [owner]
    mov [voice_state], voice_network_error_label
.render:
    fastcall voice_render, [owner]
    ret
endp

proc voice_input_start uses rbx
    cmp [voice_in], 0
    jne .active
    fastcall open_call_input, voice_in
    test eax, eax
    jnz .failed
    lea rbx, [voice_input]
.prepare:
    lea rax, [rbx+48]
    mov [rbx], rax
    mov dword [rbx+8], VOICE_BYTES
    mov dword [rbx+24], 0
    invoke waveInPrepareHeader, [voice_in], rbx, 48
    test eax, eax
    jnz .cleanup
    invoke waveInAddBuffer, [voice_in], rbx, 48
    test eax, eax
    jnz .cleanup
    add rbx, VOICE_SLOT
    cmp rbx, voice_input_end
    jb .prepare
    invoke waveInStart, [voice_in]
    test eax, eax
    jnz .cleanup
    lea rax, [voice_input]
    mov [voice_input_next], rax
.active:
    mov eax, 1
    ret
.cleanup:
    log_error log_capture, eax
    call voice_input_stop
    jmp .return_failure
.failed:
    log_error log_capture, eax
.return_failure:
    xor eax, eax
    ret
endp

proc voice_input_stop uses rbx
    cmp [voice_in], 0
    je .done
    invoke waveInReset, [voice_in]
    lea rbx, [voice_input]
.unprepare:
    test dword [rbx+24], 2
    jz .next
    invoke waveInUnprepareHeader, [voice_in], rbx, 48
.next:
    add rbx, VOICE_SLOT
    cmp rbx, voice_input_end
    jb .unprepare
    invoke waveInClose, [voice_in]
    mov [voice_in], 0
.done:
    ret
endp

proc voice_stop uses rbx, owner
    mov [owner], rcx
    invoke KillTimer, rcx, VOICE_TIMER
    fastcall video_reset, [owner]
    call voice_input_stop
    cmp [voice_out], 0
    je .network
    invoke waveOutReset, [voice_out]
    lea rbx, [voice_output]
.unprepare:
    test dword [rbx+24], 2
    jz .next
    invoke waveOutUnprepareHeader, [voice_out], rbx, 48
.next:
    add rbx, VOICE_SLOT
    cmp rbx, voice_output_end
    jb .unprepare
    invoke waveOutClose, [voice_out]
    mov [voice_out], 0
.network:
    call discovery_close
    cmp [voice_socket], -1
    je .release
    cmp [voice_route_ready], 0
    je .close_socket
    fastcall voice_send, voice_end, VOICE_CONTROL_BYTES
.close_socket:
    invoke closesocket, [voice_socket]
    mov [voice_socket], -1
.release:
    cmp [voice_wsa_open], 0
    je .done
    invoke WSACleanup
    mov [voice_wsa_open], 0
.done:
    call voice_crypto_stop
    mov [voice_connected], 0
    mov [call_started],0
    mov [clock_next],0
    mov word [call_name],0
    call chat_reset
    mov [voice_reconnecting], 0
    mov [voice_state], voice_idle_label
    cmp [mic_test], 0
    jne .leave_mic_state
    mov [mic_state], mic_idle_label
    cmp [mic_muted], 0
    je .leave_mic_state
    mov [mic_state], mic_muted_label
.leave_mic_state:
    ret
endp

proc refresh_call_clock, now
    cmp rcx,[clock_next]
    jb .done
    cmp [voice_connected],0
    je .retry
    mov rax,rcx
    sub rax,[call_started]
    xor edx,edx
    mov r8d,1000
    div r8
    add rcx,1000
    sub rcx,rdx
    mov [clock_next],rcx
    xor edx,edx
    mov ecx,60
    div ecx
    mov r10d,edx
    xor edx,edx
    div ecx
    mov r9d,edx
    mov r8d,eax
    invoke wsprintfW,duration_text,duration_format,r8,r9,r10
    jmp .paint
.retry:
    cmp [voice_reconnecting],0
    je .done
    mov rax,[voice_deadline]
    sub rax,rcx
    jbe .done
    add rax,999
    xor edx,edx
    mov r8d,1000
    div r8
    lea rcx,[rcx+rdx+1]
    mov [clock_next],rcx
    xor edx,edx
    mov ecx,60
    div ecx
    mov r8d,eax
    mov r9d,edx
    mov eax,[ui_language]
    invoke wsprintfW,duration_text,qword [retry_time+rax*8],r8,r9
.paint:
    invoke InvalidateRect,[main_window],clock_rect,0
.done:
    ret
endp

proc voice_poll uses rbx rsi rdi r12 r13, owner
    mov [owner], rcx
    cmp [voice_socket], -1
    je .done
    invoke GetTickCount64
    mov r12, rax
    fastcall refresh_call_clock,r12
    cmp r12, [voice_deadline]
    jae .timeout
    cmp [voice_auto_relay], 0
    je .poll_route
    cmp r12, [voice_auto_at]
    jb .poll_route
    fastcall try_automatic_relay, [owner]
    cmp [voice_socket], -1
    je .done
.poll_route:
    fastcall discovery_poll, r12
    fastcall relay_poll, r12
    fastcall chat_poll, r12
    cmp [voice_route_ready], 0
    je .done
    cmp r12, [voice_hello_at]
    jb .receive
    lea rax, [r12+500]
    mov [voice_hello_at], rax
    fastcall voice_send, voice_hello, VOICE_CONTROL_BYTES
    cmp [voice_connected],0
    je .receive
    fastcall voice_send,jpeg_cap,VOICE_CONTROL_BYTES
.receive:
    mov r13d, 24
.packet:
    call voice_receive
    cmp eax, VOICE_CONTROL_BYTES
    jl .capture
    cmp dword [voice_rx], VOICE_MAGIC
    jne .next_packet
    cmp eax, VOICE_AUDIO_BYTES
    je .audio
    cmp eax, VOICE_CONTROL_BYTES
    jne .next_packet
    cmp byte [voice_rx+4],7
    jne @f
    mov [jpeg_peer],1
    jmp .next_packet
@@:
    cmp byte [voice_rx+4], VIDEO_OFF
    je .video_off
    cmp byte [voice_rx+4], VOICE_END
    je .remote_end
    cmp byte [voice_rx+4], VOICE_HELLO
    jne .next_packet
    lea rax, [r12+5000]
    mov [voice_deadline], rax
    cmp [voice_connected], 0
    jne .next_packet
    mov [voice_connected], 1
    cmp [call_started],0
    jne @f
    mov [call_started],r12
@@:
    mov [clock_next],0
    fastcall refresh_call_clock,r12
    call remember_relay
    mov [voice_auto_relay], 0
    call discovery_close
    mov [voice_reconnecting], 0
    mov [voice_state], voice_live_label
    fastcall voice_send, voice_hello, VOICE_CONTROL_BYTES
    fastcall voice_update_input, [owner]
    cmp [video_requested], 0
    je .next_packet
    mov [video_requested], 0
    fastcall video_toggle, [owner]
    jmp .next_packet
.video_off:
    mov eax, dword [voice_wire_rx+8]
    cmp eax, [video_remote_seq]
    jbe .next_packet
    mov [video_remote_seq], eax
    mov [video_mask], 0
    fastcall video_hide_remote, [owner]
    jmp .next_packet
.audio:
    cmp [voice_connected], 0
    je .next_packet
    cmp byte [voice_rx+4], CHAT_DATA
    je .chat
    cmp byte [voice_rx+4], CHAT_ACK
    jne .media
.chat:
    call chat_receive
    jmp .next_packet
.media:
    cmp byte [voice_rx+4],8
    je @f
    cmp byte [voice_rx+4], VIDEO_DATA
    jne .play_audio
@@:
    fastcall video_receive, [owner]
    jmp .next_packet
.play_audio:
    cmp byte [voice_rx+4], 0
    jne .next_packet
    lea rbx, [voice_output]
.find_output:
    test dword [rbx+24], 10h       ; WHDR_INQUEUE
    jz .play
    add rbx, VOICE_SLOT
    cmp rbx, voice_output_end
    jb .find_output
    jmp .next_packet
.play:
    lea rsi, [voice_rx+VOICE_CONTROL_BYTES]
    lea rdi, [rbx+48]
    mov ecx, VOICE_BYTES/8
    rep movsq
    lea rcx, [rbx+48]
    fastcall apply_playback_volume, rcx
    invoke waveOutWrite, [voice_out], rbx, 48
    test eax, eax
    jz .next_packet
    cmp [voice_play_error_logged], 0
    jne .next_packet
    mov [voice_play_error_logged], 1
    log_error log_playback_write, eax
.next_packet:
    dec r13d
    jnz .packet
.capture:
    cmp [voice_in], 0
    je .done
    mov r13d, VOICE_INPUTS
.send_chunk:
    mov rbx, [voice_input_next]
    test dword [rbx+24], 1
    jz .done
    cmp dword [rbx+12], VOICE_BYTES
    jne .requeue
    lea rsi, [rbx+48]
    lea rdi, [voice_tx+VOICE_CONTROL_BYTES]
    mov ecx, VOICE_BYTES/8
    rep movsq
    fastcall voice_send, voice_tx, VOICE_AUDIO_BYTES
.requeue:
    invoke waveInAddBuffer, [voice_in], rbx, 48
    test eax, eax
    jnz .mic_error
    add rbx, VOICE_SLOT
    cmp rbx, voice_input_end
    jb .advance
    lea rbx, [voice_input]
.advance:
    mov [voice_input_next], rbx
    dec r13d
    jnz .send_chunk
.done:
    ret
.mic_error:
    log_error log_capture_write, eax
    call voice_input_stop
    mov [mic_muted], 1
    mov [mic_state], mic_error_label
    call render_mic
    ret
.remote_end:
    cmp [voice_connected], 0
    jne .end_call
    cmp [voice_reconnecting], 0
    je .done
.end_call:
    fastcall voice_stop, [owner]
    mov [voice_state], voice_ended_label
    jmp .render
.timeout:
    cmp [voice_connected], 0
    je .expire
    mov [voice_connected], 0
    mov [voice_reconnecting], 1
    log_error log_call_lost, 0
    lea rax, [r12+180000]
    mov [voice_deadline], rax
    mov [clock_next],0
    fastcall refresh_call_clock,r12
    call voice_input_stop
    fastcall video_reset, [owner]
    mov [voice_state], voice_reconnect_label
    fastcall voice_update_input, [owner]
    ret
.expire:
    cmp [voice_reconnecting], 0
    jne .general_timeout
    cmp [voice_via_relay], 0
    jne .relay_timeout
    cmp [voice_by_id], 0
    je .general_timeout
    log_error log_discovery_timeout, 0
    jmp .close_timeout
.relay_timeout:
    mov rax, qword [relay_cookie]
    or rax, qword [relay_cookie+8]
    jnz .relay_peer_timeout
    log_error log_relay_timeout, 0
    jmp .close_timeout
.relay_peer_timeout:
    log_error log_relay_peer, 0
    jmp .close_timeout
.general_timeout:
    log_error log_call_timeout, 0
.close_timeout:
    fastcall voice_stop, [owner]
    mov [voice_state], voice_timeout_label
.render:
    fastcall voice_render, [owner]
    ret
endp

proc voice_update_input, owner
    mov [owner], rcx
    cmp [mic_muted], 0
    jne .muted
    cmp [voice_connected], 0
    je .idle
    call voice_input_start
    test eax, eax
    jz .failed
    mov [mic_state], voice_sending_label
    jmp .render
.muted:
    call voice_input_stop
    mov [mic_state], mic_muted_label
    jmp .render
.idle:
    mov [mic_state], mic_idle_label
    jmp .render
.failed:
    mov [mic_muted], 1
    mov [mic_state], mic_error_label
.render:
    fastcall voice_render, [owner]
    ret
endp

proc voice_render uses rbx, owner
    mov [owner], rcx
    mov ebx, 1
    cmp [voice_socket], -1
    je .idle
    xor ebx, ebx
.idle:
    call chat_render
    invoke EnableWindow, [book_button], ebx
    invoke EnableWindow, [voice_call_button], ebx
    invoke EnableWindow, [video_call_button], ebx
    movzx eax, [voice_connected]
    invoke EnableWindow, [screen_button], eax
    movzx eax, [voice_connected]
    lea rdx, [share_label]
    cmp [screen_active], 0
    je .screen_text
    xor eax, eax
    lea rdx, [screen_stop_label]
.screen_text:
    mov ecx, [ui_language]
    mov rdx, [rdx+rcx*8]
    mov [screen_caption], rdx
    or eax, ebx
    invoke EnableWindow, [video_camera_button], eax
    invoke SetWindowTextW, [screen_button], [screen_caption]
    invoke EnableWindow, [mic_test_button], ebx
    invoke EnableWindow, [voice_ip_edit], ebx
    invoke EnableWindow, [peer_edit], ebx
    invoke EnableWindow, [voice_key_edit], ebx
    invoke EnableWindow, [voice_generate_button], ebx
    invoke GetDlgItem, [owner], ID_VOICE_LOCAL
    invoke EnableWindow, rax, ebx
    invoke GetDlgItem, [owner], ID_VOICE_REMOTE
    invoke EnableWindow, rax, ebx
    xor ebx, 1
    invoke EnableWindow, [voice_end_button], ebx
    mov eax, [ui_language]
    mov rdx, [voice_state]
    invoke SetWindowTextW, [voice_status], qword [rdx+rax*8]
    lea rdx, [camera_label]
    cmp [video_camera], 0
    je .camera_text
    lea rdx, [video_mute_label]
.camera_text:
    cmp [preview_active], 0
    je @f
    lea rdx, [screen_stop_label]
@@:
    mov eax, [ui_language]
    invoke SetWindowTextW, [video_camera_button], qword [rdx+rax*8]
    call render_mic
    invoke InvalidateRect, [owner], voice_visual_rect, 0
    ret
endp
