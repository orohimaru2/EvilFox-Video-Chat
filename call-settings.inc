; Use the Windows default communications device, with the system default
; as a fallback if the communications device cannot open this format.
WAVE_COMMUNICATIONS = 10h

proc open_call_input, handle
    mov [handle], rcx
    fastcall device_find, 0
    cmp eax, -1
    je .automatic
    cmp eax, -2
    je .absent
    invoke waveInOpen, [handle], eax, mic_format, 0, 0, 0
    ret
.absent:
    mov eax, 2
    ret
.automatic:
    invoke waveInOpen, [handle], 0FFFFFFFFh, mic_format, 0, 0, WAVE_COMMUNICATIONS
    test eax, eax
    jz .done
    invoke waveInOpen, [handle], 0FFFFFFFFh, mic_format, 0, 0, 0
.done:
    ret
endp

proc open_call_output
    fastcall open_output_device, voice_out
    ret
endp

proc open_output_device, handle
    mov [handle], rcx
    fastcall device_find, 1
    cmp eax, -1
    je .automatic
    cmp eax, -2
    je .absent
    invoke waveOutOpen, [handle], eax, mic_format, 0, 0, 0
    ret
.absent:
    mov eax, 2
    ret
.automatic:
    invoke waveOutOpen, [handle], 0FFFFFFFFh, mic_format, 0, 0, WAVE_COMMUNICATIONS
    test eax, eax
    jz .done
    invoke waveOutOpen, [handle], 0FFFFFFFFh, mic_format, 0, 0, 0
.done:
    ret
endp

proc apply_playback_volume, samples
    cmp [playback_volume], 100
    je .done
    mov r8d, 100
    mov r9d, VOICE_BYTES/2
.sample:
    movsx eax, word [rcx]
    imul eax, [playback_volume]
    cdq
    idiv r8d
    mov [rcx], ax
    add rcx, 2
    dec r9d
    jnz .sample
.done:
    ret
endp

proc render_volume
    invoke wsprintfW, volume_text, volume_format, [playback_volume]
    xor eax, eax
    cmp [playback_volume], 0
    setne al
    invoke EnableWindow, [volume_down], eax
    xor eax, eax
    cmp [playback_volume], 100
    setb al
    invoke EnableWindow, [volume_up], eax
    invoke InvalidateRect, [main_window], audio_route_rect, 0
    ret
endp

proc show_route_controls uses rbx rsi, owner
    mov [owner], rcx
    mov ebx, [route_visible]
    lea rsi, [route_controls]
.route:
    invoke ShowWindow, qword [rsi], ebx
    add rsi, 8
    cmp rsi, route_controls_end
    jb .route
    xor ebx, 1
.audio:
    invoke ShowWindow, qword [rsi], ebx
    add rsi, 8
    cmp rsi, audio_controls_end
    jb .audio
    invoke InvalidateRect, [owner], audio_route_rect, 0
    ret
endp

proc remember_relay
    cmp [voice_explicit_relay], 0
    je .done
    mov [voice_explicit_relay], 0
    mov rax, qword [voice_remote]
    mov qword [saved_relay], rax
    mov qword [saved_relay+8], 0
    invoke RegSetKeyValueW, CURRENT_USER, settings_path, relay_value, 3, saved_relay, 16
.done:
    ret
endp

proc use_saved_relay
    mov rax, qword [saved_relay]
    mov qword [voice_remote], rax
    mov qword [voice_remote+8], 0
    mov [voice_via_relay], 1
    ret
endp

proc try_automatic_relay, owner
    mov [owner], rcx
    mov [voice_auto_relay], 0
    call discovery_close
    call use_saved_relay
    invoke connect, [voice_socket], voice_remote, 16
    test eax, eax
    jnz .failed
    mov [voice_by_id], 0
    mov [voice_route_ready], 1
    mov [voice_echo], 0
    mov [voice_hello_at], 0
    call relay_prepare
    mov [voice_state], voice_relay_label
    fastcall voice_render, [owner]
    ret
.failed:
    log_socket log_socket_connect
    fastcall voice_stop, [owner]
    mov [voice_state], voice_network_error_label
    fastcall voice_render, [owner]
    ret
endp
