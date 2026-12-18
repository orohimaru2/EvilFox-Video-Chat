; Encrypted LAN rendezvous for a pair who selected each other's native ID.
DISCOVERY_BYTES = 4 + 2 + 72 + 72
DISCOVERY_MAGIC = 32444645h

proc discovery_prepare uses rbx
    invoke GetWindowTextW, [peer_edit], discovery_peer, 38
    cmp eax, 36
    jne .invalid
    mov rax, qword [own_prefix]
    cmp qword [discovery_peer], rax
    jne .invalid
    cmp word [local_id], 0
    je .invalid
    invoke lstrcmpW, discovery_peer, local_id
    test eax, eax
    jz .invalid
    lea rbx, [discovery_peer+8]
    mov ecx, 32
.normalize:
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
    jnz .normalize
    invoke lstrcmpW, discovery_peer, local_id
    test eax, eax
    jz .invalid
    mov eax, 1
    ret
.invalid:
    xor eax, eax
    ret
endp

proc discovery_open uses rbx rsi rdi
    invoke socket, 2, 2, 17
    cmp rax, -1
    je .failed
    mov rbx, rax
    mov [discovery_socket], rax
    invoke setsockopt, rbx, 0FFFFh, 4, voice_nonblock, 4
    test eax, eax
    jnz .failed
    invoke bind, rbx, discovery_local, 16
    test eax, eax
    jnz .failed
    invoke setsockopt, rbx, 0, 12, discovery_membership, 8
    test eax, eax
    jnz .failed
    invoke ioctlsocket, rbx, 8004667Eh, voice_nonblock
    test eax, eax
    jnz .failed
    mov ax, word [voice_local+2]
    mov word [discovery_tx+4], ax
    lea rsi, [local_id]
    lea rdi, [discovery_tx+6]
    mov ecx, 9
    rep movsq
    lea rsi, [discovery_peer]
    mov ecx, 9
    rep movsq
    mov [discovery_at], 0
    mov eax, 1
    ret
.failed:
    log_socket log_discovery
    call discovery_close
    xor eax, eax
    ret
endp

proc discovery_close
    cmp [discovery_socket], -1
    je .done
    invoke closesocket, [discovery_socket]
    mov [discovery_socket], -1
.done:
    ret
endp

proc discovery_poll uses rbx rsi rdi, now
    cmp [discovery_socket], -1
    je .done
    cmp rcx, [discovery_at]
    jb .receive
    add rcx, 500
    mov [discovery_at], rcx
    fastcall voice_encrypt, discovery_tx, DISCOVERY_BYTES
    test eax, eax
    jz .receive
    invoke sendto, [discovery_socket], voice_wire_tx, eax, 0, discovery_group, 16
.receive:
    cmp [voice_route_ready], 0
    jne .done
    mov ebx, 16
.packet:
    mov [discovery_source_size], 16
    invoke recvfrom, [discovery_socket], voice_wire_rx, VOICE_ENVELOPE+DISCOVERY_BYTES+1, 0, discovery_source, discovery_source_size
    test eax, eax
    js .done
    cmp eax, VOICE_ENVELOPE+DISCOVERY_BYTES
    jne .next
    invoke BCryptDecrypt, [voice_key], voice_wire_rx+VOICE_ENVELOPE, DISCOVERY_BYTES, voice_gcm_rx, 0, 0, discovery_rx, DISCOVERY_BYTES, voice_crypto_bytes, 0
    test eax, eax
    jnz .next
    cmp dword [discovery_rx], DISCOVERY_MAGIC
    jne .next
    lea rsi, [discovery_rx+6]
    lea rdi, [discovery_peer]
    mov ecx, 9
    repe cmpsq
    jne .next
    lea rdi, [local_id]
    mov ecx, 9
    repe cmpsq
    jne .next
    mov ax, word [discovery_rx+4]
    test ax, ax
    jz .next
    mov word [discovery_source+2], ax
    invoke connect, [voice_socket], discovery_source, 16
    test eax, eax
    jnz .next
    mov [voice_route_ready], 1
    mov [voice_state], voice_wait_label
    ret
.next:
    dec ebx
    jnz .packet
.done:
    ret
endp
