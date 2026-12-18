; Encrypted LAN rendezvous for a pair who selected each other's native ID.
DISCOVERY_BYTES = 4 + 2 + 72 + 72
DISCOVERY_MAGIC = 32444645h

; Read one edit field without accepting a truncated prefix. The caller owns
; 258 UTF-16 units. Whitespace is formatting, all other characters are checked.
proc read_call_field uses rsi rdi, edit, dest
    mov [dest],rdx
    mov rsi,rdx
    mov rdi,rdx
    invoke GetWindowTextW,rcx,rdx,258
    cmp eax,257
    jae .long
.next:
    lodsw
    test ax,ax
    jz .end
    cmp ax,32
    je .next
    cmp ax,0A0h
    je .next
    cmp ax,202Fh
    je .next
    cmp ax,9
    jb .copy
    cmp ax,13
    jbe .next
    cmp ax,'A'
    jb .copy
    cmp ax,'Z'
    ja .copy
    add ax,32
.copy:
    stosw
    jmp .next
.end:
    mov word [rdi],0
    sub rdi,[dest]
    mov rax,rdi
    shr rax,1
    ret
.long:
    mov eax,-1
    ret
endp

proc validate_call_hex, text_ptr, count
.next:
    movzx eax,word [rcx]
    cmp eax,'0'
    jb .bad
    cmp eax,'9'
    jbe .digit
    cmp eax,'a'
    jb .bad
    cmp eax,'f'
    ja .bad
.digit:
    add rcx,2
    dec edx
    jnz .next
    mov eax,1
    ret
.bad:
    xor eax,eax
    ret
endp

; Returns 36 for native IDs, 128 for a contact-only ID, or zero.
proc peer_check
    fastcall read_call_field,[peer_edit],peer_buffer
    mov [input_hint],voice_id_error_label
    mov [input_reason],1
    test eax,eax
    jz .bad
    mov [input_hint],invalid_label
    mov [input_reason],2
    cmp eax,128
    je .legacy
    cmp eax,36
    jne .bad
    mov rax,qword [own_prefix]
    cmp qword [peer_buffer],rax
    jne .bad
    mov [input_reason],3
    fastcall validate_call_hex,peer_buffer+8,32
    test eax,eax
    jz .bad
    mov [input_hint],own_error
    mov [input_reason],5
    cmp word [local_id],0
    je .bad
    invoke lstrcmpW,peer_buffer,local_id
    mov [input_hint],own_not_peer
    mov [input_reason],4
    test eax,eax
    jz .bad
    mov eax,36
    ret
.legacy:
    fastcall validate_call_hex,peer_buffer,128
    test eax,eax
    jz .bad
    mov [input_hint],legacy_call_hint
    mov [input_reason],6
    mov eax,128
    ret
.bad:
    xor eax,eax
    ret
endp

proc discovery_prepare uses rsi rdi
    call peer_check
    cmp eax,36
    jne .bad
    lea rsi,[peer_buffer]
    lea rdi,[discovery_peer]
    mov ecx,37
    rep movsw
    invoke SetWindowTextW,[peer_edit],peer_buffer
    mov eax,1
    ret
.bad:
    xor eax,eax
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
