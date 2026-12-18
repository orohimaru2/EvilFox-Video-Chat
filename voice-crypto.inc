; On wire: 12-byte nonce, 16-byte GCM tag, encrypted message.
; The nonce is a random 64-bit call prefix followed by a 32-bit counter.
VOICE_ENVELOPE = 28
VOICE_CONTROL_BYTES = 13
VOICE_AUDIO_BYTES = VOICE_CONTROL_BYTES + VOICE_BYTES

proc voice_generate_key uses rbx rsi
    invoke BCryptGenRandom, 0, voice_secret, 16, 2
    test eax, eax
    jnz .done
    xor ecx, ecx
    lea rbx, [voice_secret]
    lea rsi, [voice_key_text]
.hex:
    movzx eax, byte [rbx+rcx]
    mov edx, eax
    shr eax, 4
    and edx, 15
    mov ax, [voice_hex+rax*2]
    mov dx, [voice_hex+rdx*2]
    mov [rsi+rcx*4], ax
    mov [rsi+rcx*4+2], dx
    inc ecx
    cmp ecx, 16
    jb .hex
    mov word [rsi+64], 0
    invoke SetWindowTextW, [voice_key_edit], rsi
    invoke SendMessageW, [voice_key_edit], EM_SETSEL, 0, -1
    invoke SendMessageW, [voice_key_edit], WM_COPY, 0, 0
    call voice_clear_secret
    mov eax, 1
.done:
    ret
endp

proc voice_clear_secret
    xor eax, eax
    mov qword [voice_secret], rax
    mov qword [voice_secret+8], rax
    mov ecx, 33
.clear:
    mov word [voice_key_text+rcx*2-2], 0
    dec ecx
    jnz .clear
    ret
endp

proc voice_crypto_start
    invoke GetWindowTextW, [voice_key_edit], voice_key_text, 34
    cmp eax, 32
    jne .format_error
    mov [voice_secret_size], 16
    invoke CryptStringToBinaryW, voice_key_text, 32, 12, voice_secret, voice_secret_size, 0, 0
    test eax, eax
    jz .format_error
    cmp [voice_secret_size], 16
    jne .format_error
    cmp [voice_via_relay], 0
    jne .derive_relay
    cmp [voice_auto_relay], 0
    je .media_key
.derive_relay:
    call relay_key
    test eax, eax
    jnz .failed
.media_key:
    invoke BCryptOpenAlgorithmProvider, voice_aes, voice_aes_name, 0, 0
    test eax, eax
    jnz .failed
    invoke BCryptSetProperty, [voice_aes], voice_mode_name, voice_gcm_name, 32, 0
    test eax, eax
    jnz .failed
    invoke BCryptGenerateSymmetricKey, [voice_aes], voice_key, 0, 0, voice_secret, 16, 0
    test eax, eax
    jnz .failed
    invoke BCryptGenRandom, 0, voice_wire_tx, 8, 2
    test eax, eax
    jnz .failed
    mov dword [voice_wire_tx+8], 0
    mov [voice_echo], 0
    mov [voice_peer_prefix], 0
    mov [voice_peer_seq], 0
    mov [voice_replay_mask], 0
    call voice_clear_secret
    mov eax, 1
    ret
.format_error:
    log_error log_key_format, 0
    jmp .close
.failed:
    log_error log_cng, eax
.close:
    call voice_crypto_stop
    xor eax, eax
    ret
endp

proc voice_crypto_stop
    cmp [voice_key], 0
    je .provider
    invoke BCryptDestroyKey, [voice_key]
    mov [voice_key], 0
.provider:
    cmp [voice_aes], 0
    je .clear
    invoke BCryptCloseAlgorithmProvider, [voice_aes], 0
    mov [voice_aes], 0
.clear:
    call voice_clear_secret
    ret
endp

proc voice_encrypt, packet, packet_bytes
    mov [packet], rcx
    cmp [voice_key], 0
    je .done
    cmp dword [voice_wire_tx+8], -1
    je .done
    inc dword [voice_wire_tx+8]
    mov r10d, edx
    invoke BCryptEncrypt, [voice_key], [packet], r10d, voice_gcm_tx, 0, 0, voice_wire_tx+VOICE_ENVELOPE, VOICE_AUDIO_BYTES, voice_crypto_bytes, 0
    test eax, eax
    jnz .done
    mov eax, [voice_crypto_bytes]
    add eax, VOICE_ENVELOPE
    ret
.done:
    xor eax, eax
    ret
endp

proc voice_send, packet, packet_bytes
    mov rax, [voice_echo]
    mov [rcx+5], rax
    fastcall voice_encrypt, rcx, rdx
    test eax, eax
    jz .done
    invoke send, [voice_socket], voice_wire_tx, eax, 0
.done:
    ret
endp

proc voice_receive
    invoke recv, [voice_socket], voice_wire_rx, VOICE_ENVELOPE+VOICE_AUDIO_BYTES+1, 0
    cmp eax, 20
    jne .voice_packet
    cmp [voice_via_relay], 0
    je .invalid
    cmp dword [voice_wire_rx], RELAY_CHALLENGE_MAGIC
    jne .invalid
    mov rax, qword [voice_wire_rx+4]
    mov qword [relay_cookie], rax
    mov rax, qword [voice_wire_rx+12]
    mov qword [relay_cookie+8], rax
    mov [relay_next], 0
    jmp .invalid
.voice_packet:
    cmp eax, VOICE_ENVELOPE+VOICE_CONTROL_BYTES
    je .decrypt
    cmp eax, VOICE_ENVELOPE+VOICE_AUDIO_BYTES
    jne .done
.decrypt:
    mov rcx, qword [voice_wire_rx]
    cmp rcx, qword [voice_wire_tx]
    je .invalid
    cmp [voice_connected], 0
    je .sequence
    cmp rcx, [voice_peer_prefix]
    jne .invalid
.sequence:
    cmp rcx, [voice_peer_prefix]
    jne .check_tag
    mov edx, dword [voice_wire_rx+8]
    mov r8d, [voice_peer_seq]
    sub r8d, edx
    jb .check_tag
    cmp r8d, 64
    jae .invalid
    bt [voice_replay_mask], r8
    jc .invalid
.check_tag:
    sub eax, VOICE_ENVELOPE
    invoke BCryptDecrypt, [voice_key], voice_wire_rx+VOICE_ENVELOPE, eax, voice_gcm_rx, 0, 0, voice_rx, VOICE_AUDIO_BYTES, voice_crypto_bytes, 0
    test eax, eax
    jnz .invalid
    cmp dword [voice_rx], VOICE_MAGIC
    jne .invalid
    mov rax, qword [voice_wire_rx]
    cmp byte [voice_rx+4], VOICE_HELLO
    jne .require_echo
    cmp [voice_crypto_bytes], VOICE_CONTROL_BYTES
    jne .invalid
    mov [voice_echo], rax
.require_echo:
    mov rdx, qword [voice_wire_tx]
    cmp qword [voice_rx+5], rdx
    jne .invalid
    mov edx, dword [voice_wire_rx+8]
    cmp rax, [voice_peer_prefix]
    jne .new_prefix
    mov ecx, edx
    sub ecx, [voice_peer_seq]
    jbe .out_of_order
    cmp ecx, 64
    jae .new_prefix
    shl [voice_replay_mask], cl
    or [voice_replay_mask], 1
    mov [voice_peer_seq], edx
    jmp .accepted
.out_of_order:
    mov ecx, [voice_peer_seq]
    sub ecx, edx
    bts [voice_replay_mask], rcx
    jmp .accepted
.new_prefix:
    mov [voice_peer_prefix], rax
    mov [voice_peer_seq], edx
    mov [voice_replay_mask], 1
.accepted:
    mov eax, [voice_crypto_bytes]
    ret
.invalid:
    xor eax, eax
.done:
    ret
endp
