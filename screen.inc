proc screen_toggle, owner
    mov [owner], rcx
    cmp [voice_connected], 0
    je .done
    cmp [screen_active], 0
    jne .stop
    mov eax, [ui_language]
    invoke MessageBoxW, [owner], qword [screen_question+rax*8], window_title, MB_YESNO or MB_DEFBUTTON2 or MB_ICONQUESTION
    cmp eax, IDYES
    jne .done
    cmp [voice_connected], 0
    je .done
    mov [video_present], 0
    mov [screen_active], 1
    mov [video_next], 0
    mov [voice_state], screen_live
    jmp .render
.stop:
    mov [video_present], 0
    mov [screen_active], 0
    mov [video_ready], 0
    cmp [video_camera], 0
    jne .camera
    fastcall voice_send, video_off_packet, VOICE_CONTROL_BYTES
    mov [voice_state], voice_live_label
    jmp .render
.camera:
    mov [voice_state], video_live_label
.render:
    fastcall voice_render, [owner]
.done:
    ret
endp

proc screen_grab uses rbx rsi rdi r12 r13 r14
    invoke GetDC, 0
    test rax, rax
    jz .done
    mov rbx, rax
    invoke CreateCompatibleDC, rbx
    test rax, rax
    jz .release
    mov r12, rax
    invoke CreateDIBSection, rbx, video_display_format, 0, screen_bits, 0, 0
    test rax, rax
    jz .delete_dc
    mov r13, rax
    invoke SelectObject, r12, r13
    mov r14, rax
    invoke SetStretchBltMode, r12, 4
    invoke GetSystemMetrics, 0
    mov esi, eax
    invoke GetSystemMetrics, 1
    mov edi, eax
    invoke StretchBlt, r12, 0, 0, VIDEO_WIDTH, VIDEO_HEIGHT, rbx, 0, 0, esi, edi, 00CC0020h
    test eax, eax
    jz .restore
    invoke GdiFlush
    mov rsi, [screen_bits]
    lea rdi, [video_local_pixels]
    mov ecx, VIDEO_BYTES/8
    rep movsq
    mov [video_ready], 1
.restore:
    invoke SelectObject, r12, r14
    invoke DeleteObject, r13
.delete_dc:
    invoke DeleteDC, r12
.release:
    invoke ReleaseDC, 0, rbx
.done:
    ret
endp
