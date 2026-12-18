; One in-flight UTF-16 message, acknowledged inside the authenticated channel.
CHAT_DATA = 5
CHAT_ACK = 6
CHAT_ID = VOICE_CONTROL_BYTES
CHAT_LENGTH = CHAT_ID+4
CHAT_TEXT = CHAT_LENGTH+2
CHAT_LIMIT = 300

proc chat_render uses rbx
    movzx ebx, [voice_connected]
    mov eax, [chat_visible]
    or eax, ebx
    invoke EnableWindow, [chat_button], eax
    invoke EnableWindow, [chat_input], ebx
    movzx eax, [chat_pending]
    invoke SendMessageW, [chat_input], EM_SETREADONLY, eax, 0
    cmp [chat_pending], 0
    je .ready
    xor ebx, ebx
.ready:
    invoke EnableWindow, [chat_send_button], ebx
    lea rdx, [chat_new]
    cmp [chat_unread], 0
    jne .caption
    lea rdx, [chat_label]
    cmp [chat_visible], 0
    je .caption
    lea rdx, [back_label]
.caption:
    mov eax, [ui_language]
    invoke SetWindowTextW, [chat_button], qword [rdx+rax*8]
    lea rdx, [send_label]
    cmp [chat_pending], 0
    je .send
    lea rdx, [sending_label]
.send:
    mov eax, [ui_language]
    invoke SetWindowTextW, [chat_send_button], qword [rdx+rax*8]
    ret
endp

proc chat_show uses rbx
    mov ebx, [chat_visible]
    invoke ShowWindow, [chat_history], ebx
    invoke ShowWindow, [chat_input], ebx
    invoke ShowWindow, [chat_send_button], ebx
    call chat_render
    invoke InvalidateRect, [main_window], video_rect, 0
    ret
endp

proc chat_reset uses rdi
    mov [chat_visible], 0
    mov [chat_unread], 0
    mov [chat_pending], 0
    mov [chat_last], 0
    mov [chat_sequence], 0
    invoke SetWindowTextW, [chat_input], blank_text
    invoke SetWindowTextW, [chat_history], blank_text
    lea rdi, [chat_packet+CHAT_ID]
    xor eax, eax
    mov ecx, VOICE_BYTES/8
    rep stosq
    call chat_show
    ret
endp

proc chat_append uses rbx rsi, speaker, content
    mov rbx, rcx
    mov rsi, rdx
    invoke SendMessageW, [chat_history], WM_GETTEXTLENGTH, 0, 0
    cmp eax, 30000
    jb .append
    invoke SendMessageW, [chat_history], EM_SETSEL, 0, 4096
    invoke SendMessageW, [chat_history], EM_REPLACESEL, 0, blank_text
.append:
    invoke SendMessageW, [chat_history], WM_GETTEXTLENGTH, 0, 0
    invoke SendMessageW, [chat_history], EM_SETSEL, rax, rax
    mov eax, [ui_language]
    invoke SendMessageW, [chat_history], EM_REPLACESEL, 0, qword [rbx+rax*8]
    invoke SendMessageW, [chat_history], EM_REPLACESEL, 0, rsi
    invoke SendMessageW, [chat_history], EM_REPLACESEL, 0, chat_newline
    invoke SendMessageW, [chat_history], EM_SCROLLCARET, 0, 0
    ret
endp

proc chat_submit uses rdi
    cmp [voice_connected], 0
    je .done
    cmp [chat_pending], 0
    jne .done
    lea rdi, [chat_packet+CHAT_ID]
    xor eax, eax
    mov ecx, VOICE_BYTES/8
    rep stosq
    invoke GetWindowTextW, [chat_input], chat_packet+CHAT_TEXT, CHAT_LIMIT+1
    test eax, eax
    jz .done
    mov word [chat_packet+CHAT_LENGTH], ax
    inc [chat_sequence]
    mov eax, [chat_sequence]
    mov dword [chat_packet+CHAT_ID], eax
    mov [chat_pending], 1
    mov [chat_retry], 0
    mov [chat_attempts], 0
    call chat_render
.done:
    ret
endp

proc chat_poll, now
    cmp [chat_pending], 0
    je .done
    cmp [voice_connected], 0
    je .done
    cmp rcx, [chat_retry]
    jb .done
    cmp [chat_attempts], 8
    jae .timeout
    inc [chat_attempts]
    add rcx, 750
    mov [chat_retry], rcx
    fastcall voice_send, chat_packet, VOICE_AUDIO_BYTES
.done:
    ret
.timeout:
    mov [chat_pending], 0
    call chat_render
    fastcall chat_append, chat_failure, blank_text
    ret
endp

proc chat_receive uses rbx
    mov ebx, dword [voice_rx+CHAT_ID]
    test ebx, ebx
    jz .done
    cmp byte [voice_rx+4], CHAT_ACK
    je .ack
    movzx ecx, word [voice_rx+CHAT_LENGTH]
    test ecx, ecx
    jz .done
    cmp ecx, CHAT_LIMIT
    ja .done
    mov word [voice_rx+CHAT_TEXT+rcx*2], 0
    cmp ebx, [chat_last]
    jbe .reply
    mov [chat_last], ebx
    fastcall chat_append, chat_peer, voice_rx+CHAT_TEXT
    cmp [chat_visible], 0
    jne .reply
    mov [chat_unread], 1
    mov eax, [ui_language]
    invoke SetWindowTextW, [chat_button], qword [chat_new+rax*8]
.reply:
    mov dword [chat_ack_packet+CHAT_ID], ebx
    fastcall voice_send, chat_ack_packet, VOICE_AUDIO_BYTES
    ret
.ack:
    cmp [chat_pending], 0
    je .done
    cmp ebx, [chat_sequence]
    jne .done
    mov [chat_pending], 0
    fastcall chat_append, chat_me, chat_packet+CHAT_TEXT
    invoke SetWindowTextW, [chat_input], blank_text
    call chat_render
.done:
    ret
endp
