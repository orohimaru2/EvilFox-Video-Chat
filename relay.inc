RELAY_CHALLENGE_MAGIC = 31434645h

proc relay_key
    ; Derive a room ID independent of the nonce and media key usage.
    invoke BCryptHash, 0B1h, voice_secret, 16, relay_domain, relay_domain_bytes, relay_room, 32
    ret
endp

proc relay_prepare
    mov rax, qword [voice_wire_tx]
    mov [relay_session], rax
    mov qword [relay_cookie], 0
    mov qword [relay_cookie+8], 0
    mov [relay_next], 0
    ret
endp

proc relay_poll, now
    cmp [voice_via_relay], 0
    je .done
    cmp rcx, [relay_next]
    jb .done
    add rcx, 2000
    mov [relay_next], rcx
    invoke send, [voice_socket], relay_join, relay_join_bytes, 0
.done:
    ret
endp
