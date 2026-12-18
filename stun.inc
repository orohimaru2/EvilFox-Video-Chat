; IPv4 Binding probe. All network work runs on a worker thread.
proc stun_probe uses rbx rsi, owner
    xor esi, esi
    mov [owner], rcx
    invoke WSAStartup, 0202h, winsock_data
    test eax, eax
    jnz .startup_error
    invoke BCryptGenRandom, 0, stun_request+8, 12, 2
    test eax, eax
    jnz .setup_error
    invoke GetAddrInfoW, stun_host, stun_service, stun_hints, stun_addresses
    test eax, eax
    jnz .setup_error
    invoke socket, 2, 2, 17
    cmp rax, -1
    je .socket_error
    mov rbx, rax
    invoke setsockopt, rbx, 0FFFFh, 1006h, stun_timeout, 4
    test eax, eax
    jnz .connection_error
    mov rax, [stun_addresses]
    invoke connect, rbx, qword [rax+32], 16
    test eax, eax
    jnz .connection_error
    mov [stun_attempts], 2
.attempt:
    invoke send, rbx, stun_request, 20, 0
    cmp eax, 20
    jne .connection_error
    invoke recv, rbx, stun_response, 2048, 0
    cmp eax, 20
    jl .receive_error
    mov ecx, eax
    call stun_parse_response
    test eax, eax
    jnz .address_found
    xor esi, esi
    jmp .retry
.receive_error:
    xor esi, esi
    cmp eax, -1
    jne .retry
    invoke WSAGetLastError
    mov esi, eax
.retry:
    dec [stun_attempts]
    jnz .attempt
    jmp .close_socket
.address_found:
    invoke InetNtopW, 2, stun_ip, stun_ip_text, 16
    test rax, rax
    jz .close_socket
    invoke wsprintfW, stun_result, stun_format, stun_ip_text, [stun_port]
    invoke closesocket, rbx
    invoke FreeAddrInfoW, [stun_addresses]
    invoke WSACleanup
    invoke PostMessageW, [owner], WM_STUN_DONE, 1, 0
    xor eax, eax
    ret
.connection_error:
    invoke WSAGetLastError
    mov esi, eax
.close_socket:
    invoke closesocket, rbx
    jmp .release_addresses
.socket_error:
    invoke WSAGetLastError
    mov esi, eax
.release_addresses:
    invoke FreeAddrInfoW, [stun_addresses]
    jmp .cleanup
.setup_error:
    mov esi, eax
.cleanup:
    invoke WSACleanup
    jmp .failed
.startup_error:
    mov esi, eax
.failed:
    invoke PostMessageW, [owner], WM_STUN_DONE, 0, esi
    xor eax, eax
    ret
endp

; ECX = UDP datagram size (at least 20). Return 1 only on a matching
; Binding success response with a complete IPv4 XOR-MAPPED-ADDRESS.
stun_parse_response:
    lea r8, [stun_response]
    cmp word [r8], 0101h
    jne .invalid
    cmp dword [r8+4], 42A41221h
    jne .invalid
    mov rax, qword [stun_request+8]
    cmp [r8+8], rax
    jne .invalid
    mov eax, dword [stun_request+16]
    cmp [r8+16], eax
    jne .invalid
    movzx eax, word [r8+2]
    xchg al, ah
    test eax, 3
    jnz .invalid
    add eax, 20
    cmp eax, ecx
    jne .invalid
    lea r9, [r8+rax]
    add r8, 20
.attribute:
    lea r10, [r8+4]
    cmp r10, r9
    ja .invalid
    movzx edx, word [r8+2]
    xchg dl, dh
    lea eax, [rdx+3]
    and eax, -4
    add rax, r10
    cmp rax, r9
    ja .invalid
    cmp word [r8], 2000h
    jne .next
    cmp edx, 8
    jne .next
    cmp byte [r10+1], 1
    jne .next
    movzx edx, word [r10+2]
    xchg dl, dh
    xor edx, 2112h
    jz .invalid
    mov [stun_port], edx
    mov eax, [r10+4]
    xor eax, 42A41221h
    mov [stun_ip], eax
    mov eax, 1
    ret
.next:
    mov r8, rax
    jmp .attribute
.invalid:
    xor eax, eax
    ret
