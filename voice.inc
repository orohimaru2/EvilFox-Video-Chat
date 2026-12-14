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
    mov [voice_by_id], 0
    mov [voice_route_ready], 0
    invoke GetWindowTextW, [voice_ip_edit], voice_ip_text, 16
    test eax, eax
    jnz .manual_address
    call discovery_prepare
    test eax, eax
    jz .id_error
    mov [voice_by_id], 1
    jmp .local_port
.manual_address:
    invoke InetPtonW, 2, voice_ip_text, voice_remote+4
    cmp eax, 1
    jne .address_error
    mov al, byte [voice_remote+4]
    test al, al
    jz .address_error
    cmp al, 224
    jae .address_error
.local_port:
    invoke GetDlgItemInt, [owner], ID_VOICE_LOCAL, voice_port_valid, 0
    cmp eax, 1024
    jb .address_error
    cmp eax, 65535
    ja .address_error
    xchg al, ah
    mov word [voice_local+2], ax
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
    invoke WSAStartup, 0202h, voice_wsa
    test eax, eax
    jnz .cleanup_error
    mov [voice_wsa_open], 1
    invoke socket, 2, 2, 17
    cmp rax, -1
    je .cleanup_error
    mov [voice_socket], rax
    invoke bind, [voice_socket], voice_local, 16
    test eax, eax
    jnz .cleanup_error
    cmp [voice_by_id], 0
    jne .discovery
    invoke connect, [voice_socket], voice_remote, 16
    test eax, eax
    jnz .cleanup_error
    mov [voice_route_ready], 1
    jmp .nonblock
.discovery:
    call discovery_open
    test eax, eax
    jz .cleanup_error
.nonblock:
    invoke ioctlsocket, [voice_socket], 8004667Eh, voice_nonblock
    test eax, eax
    jnz .cleanup_error
    ; Ignore asynchronous ICMP port-unreachable on a connectionless call.
    invoke WSAIoctl, [voice_socket], 9800000Ch, voice_false, 4, 0, 0, voice_ioctl_bytes, 0, 0
    invoke waveOutOpen, voice_out, 0FFFFFFFFh, mic_format, 0, 0, 0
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
    jz .cleanup_error
    invoke GetTickCount64
    mov [voice_deadline], rax
    add [voice_deadline], 45000
    mov [voice_reconnecting], 0
    mov [voice_hello_at], 0
    mov [voice_state], voice_wait_label
    cmp [voice_by_id], 0
    je .started
    mov [voice_state], voice_discovery_label
.started:
    fastcall voice_render, [owner]
    ret
.id_error:
    mov [voice_state], voice_id_error_label
    jmp .render
.key_error:
    mov [voice_state], voice_key_error_label
    jmp .render
.address_error:
    mov [voice_state], voice_address_error_label
    jmp .render
.audio_error:
    fastcall voice_stop, [owner]
    mov [voice_state], voice_device_error_label
    jmp .render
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
    invoke waveInOpen, voice_in, 0FFFFFFFFh, mic_format, 0, 0, 0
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
    call voice_input_stop
.failed:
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

proc voice_poll uses rbx rsi rdi r12 r13, owner
    mov [owner], rcx
    cmp [voice_socket], -1
    je .done
    invoke GetTickCount64
    mov r12, rax
    cmp r12, [voice_deadline]
    jae .timeout
    fastcall discovery_poll, r12
    cmp [voice_route_ready], 0
    je .done
    cmp r12, [voice_hello_at]
    jb .receive
    lea rax, [r12+500]
    mov [voice_hello_at], rax
    fastcall voice_send, voice_hello, VOICE_CONTROL_BYTES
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
    cmp byte [voice_rx+4], VIDEO_DATA
    jne .play_audio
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
    invoke waveOutWrite, [voice_out], rbx, 48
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
    lea rax, [r12+180000]
    mov [voice_deadline], rax
    call voice_input_stop
    fastcall video_reset, [owner]
    mov [voice_state], voice_reconnect_label
    fastcall voice_update_input, [owner]
    ret
.expire:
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
    invoke EnableWindow, [voice_call_button], ebx
    invoke EnableWindow, [video_call_button], ebx
    movzx eax, [voice_connected]
    invoke EnableWindow, [video_camera_button], eax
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
    mov eax, [ui_language]
    invoke SetWindowTextW, [video_camera_button], qword [rdx+rax*8]
    call render_mic
    invoke InvalidateRect, [owner], voice_visual_rect, 0
    ret
endp
