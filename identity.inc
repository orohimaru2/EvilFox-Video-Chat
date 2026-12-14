; A preview contact ID, deliberately distinct from the main client's key ID.
proc ensure_local_id uses rbx rsi
    invoke CreateMutexW, 0, 0, identity_lock
    test rax, rax
    jz .failed
    mov rbx, rax
    invoke WaitForSingleObject, rbx, 2000
    cmp eax, 0
    je .locked
    cmp eax, 80h
    je .locked
    invoke CloseHandle, rbx
    jmp .failed
.locked:
    invoke RegGetValueW, CURRENT_USER, settings_path, own_value, 2, 0, local_id, local_id_bytes
    test eax, eax
    jz .check
    cmp eax, 2
    jne .unlock_failure
    invoke BCryptGenRandom, 0, identity_random, 16, 2
    test eax, eax
    jnz .unlock_failure
    mov rax, qword [own_prefix]
    mov qword [local_id], rax
    lea rsi, [identity_random]
    lea rdx, [local_id+8]
    lea r8, [hex_digits]
    mov ecx, 16
.encode:
    movzx eax, byte [rsi]
    mov r9d, eax
    shr eax, 4
    and r9d, 15
    mov ax, [r8+rax*2]
    mov [rdx], ax
    mov ax, [r8+r9*2]
    mov [rdx+2], ax
    inc rsi
    add rdx, 4
    dec ecx
    jnz .encode
    mov word [rdx], 0
    invoke RegSetKeyValueW, CURRENT_USER, settings_path, own_value, 1, local_id, 74
    test eax, eax
    jnz .unlock_failure
    jmp .success
.check:
    cmp [local_id_bytes], 74
    jne .unlock_failure
    mov rax, qword [own_prefix]
    cmp qword [local_id], rax
    jne .unlock_failure
    cmp word [local_id+72], 0
    jne .unlock_failure
.success:
    invoke ReleaseMutex, rbx
    invoke CloseHandle, rbx
    mov eax, 1
    ret
.unlock_failure:
    invoke ReleaseMutex, rbx
    invoke CloseHandle, rbx
.failed:
    mov word [local_id], 0
    xor eax, eax
    ret
endp
