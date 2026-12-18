; 64 menu IDs per class: automatic, then up to 63 hardware slots.
DEV_BASE = 500
DEV_TEST = 700
PREVIEW_TIMER = 4
TONE_TIMER = 5

proc device_name uses rbx rsi, kind, slot
    mov ebx, edx
    mov esi, ecx
    cmp esi, 2
    je .camera
    test esi, esi
    jnz .output
    invoke waveInGetDevCapsW, rbx, dev_caps, 80
    jmp .audio
.output:
    invoke waveOutGetDevCapsW, rbx, dev_caps, 84
.audio:
    test eax, eax
    jnz .missing
    mov word [dev_caps+8+62], 0
    lea rax, [dev_caps+8]
    ret
.camera:
    cmp ebx, 10
    jb @f
    sub ebx,10
    fastcall mf_name,ebx
    ret
@@:
    invoke capGetDriverDescriptionW, ebx, dev_caps, 128, dev_version, 128
    test eax, eax
    jz .missing
    mov word [dev_caps+254], 0
    lea rax, [dev_caps]
    ret
.missing:
    xor eax, eax
    ret
endp

proc device_load uses rbx rsi
    xor ebx, ebx
.next:
    mov esi, ebx
    shl esi, 8
    add rsi, dev_saved
    mov [dev_size], 256
    invoke RegGetValueW, CURRENT_USER, settings_path, qword [dev_keys+rbx*8], 2, 0, rsi, dev_size
    test eax, eax
    jz @f
    mov word [rsi], 0
@@:
    inc ebx
    cmp ebx, 3
    jb .next
    ret
endp

; -1 = automatic, -2 = selected device is absent. Never open an unrelated mic.
proc device_find uses rbx rsi rdi, kind
    mov edi, ecx
    mov esi, ecx
    shl esi, 8
    add rsi, dev_saved
    mov eax, -1
    cmp word [rsi], 0
    je .done
    xor ebx, ebx
.next:
    fastcall device_name, edi, ebx
    test rax, rax
    jz .skip
    invoke lstrcmpW, rax, rsi
    test eax, eax
    mov eax, ebx
    jz .done
.skip:
    inc ebx
    cmp ebx, 63
    jb .next
    mov eax, -2
.done:
    ret
endp

proc device_menu uses rbx rsi rdi r12 r13 r14, parent, kind
    mov [parent], rcx
    mov edi, edx
    imul r12d, edi, 64
    add r12d, DEV_BASE
    invoke CreatePopupMenu
    test rax, rax
    jz .done
    mov rbx, rax
    fastcall device_find, edi
    mov r13d, eax
    mov eax, [ui_language]
    mov r9, [dev_auto+rax*8]
    invoke AppendMenuW, rbx, 0, r12, r9
    xor esi, esi
    xor r14d, r14d
.next:
    fastcall device_name, edi, esi
    test rax, rax
    jz .skip
    inc r14d
    lea r8d, [r12+rsi+1]
    invoke AppendMenuW, rbx, 0, r8, rax
.skip:
    inc esi
    cmp esi, 63
    jb .next
    cmp r13d, -2
    je .missing
    lea eax, [r12+r13+1]
    lea r8d, [r12+63]
    invoke CheckMenuRadioItem, rbx, r12, r8, eax, 0
    test r14d, r14d
    jnz .test
.missing:
    mov eax, [ui_language]
    mov r9, [dev_absent+rax*8]
    invoke AppendMenuW, rbx, 3, 0, r9
    cmp r13d, -2
    jne .test
    mov eax, edi
    shl eax, 8
    add rax, dev_saved
    invoke AppendMenuW, rbx, 3, 0, rax
.test:
    invoke AppendMenuW, rbx, 800h, 0, 0
    cmp edi,2
    jne .device_test
    mov eax,[ui_language]
    mov r9,[flip_title+rax*8]
    mov edx,[camera_flip]
    shl edx,3
    invoke AppendMenuW,rbx,edx,703,r9
.device_test:
    mov rdx, [dev_tests+rdi*8]
    test edi, edi
    jnz .check_preview
    cmp [mic_test], 0
    je @f
    lea rdx, [mic_stop_label]
    jmp @f
.check_preview:
    cmp edi, 2
    jne @f
    cmp [preview_active], 0
    je @f
    lea rdx, [preview_stop]
@@:
    mov eax, [ui_language]
    mov r9, [rdx+rax*8]
    lea r8d, [rdi+DEV_TEST]
    invoke AppendMenuW, rbx, 0, r8, r9
    mov eax, [ui_language]
    mov rdx, [dev_titles+rdi*8]
    mov r9, [rdx+rax*8]
    mov edx, 10h
    cmp [voice_socket], -1
    je @f
    or edx, 3
@@:
    invoke AppendMenuW, [parent], edx, rbx, r9
.done:
    ret
endp

proc device_choose uses rbx rsi rdi, command_id
    sub ecx, DEV_BASE
    mov edi, ecx
    shr edi, 6
    and ecx, 63
    mov ebx, ecx
    mov esi, edi
    shl esi, 8
    add rsi, dev_saved
    cmp edi, 2
    jne @f
    call preview_close
@@:
    cmp edi, 1
    jne @f
    call tone_close
@@:
    test edi, edi
    jnz .choose
    fastcall mic_stop, [main_window]
    mov [mic_test], 0
    mov [mic_state], mic_idle_label
    cmp [mic_muted], 0
    je @f
    mov [mic_state], mic_muted_label
@@:
    call render_mic
.choose:
    test ebx, ebx
    jnz .manual
    mov word [rsi], 0
    jmp .save
.manual:
    dec ebx
    fastcall device_name, edi, ebx
    test rax, rax
    jz .error
    invoke lstrcpyW, rsi, rax
.save:
    invoke lstrlenW, rsi
    lea eax, [rax*2+2]
    invoke RegSetKeyValueW, CURRENT_USER, settings_path, qword [dev_keys+rdi*8], 1, rsi, eax
    test eax, eax
    jnz .error
    status dev_selected
    ret
.error:
    status dev_save_error
    ret
endp

proc preview_close
    invoke KillTimer, [main_window], PREVIEW_TIMER
    cmp [preview_active], 0
    je .done
    mov [preview_active], 0
    call video_close
    fastcall voice_render, [main_window]
    invoke InvalidateRect, [main_window], video_rect, 0
.done:
    ret
endp

proc preview_toggle
    cmp [preview_active], 0
    je .open
    call preview_close
    status help_label
    ret
.open:
    fastcall video_open, [main_window]
    test eax, eax
    jz .error
    mov [preview_active], 1
    invoke SetTimer, [main_window], PREVIEW_TIMER, 66, 0
    test rax, rax
    jz .error
    fastcall voice_render, [main_window]
    status preview_wait
    ret
.error:
    log_error mf_log_preview,[mf_result]
    call preview_close
    status preview_error
    ret
endp

proc preview_poll
    cmp [preview_active], 0
    je .done
    mov [video_ready], 0
    call camera_grab
    cmp [video_ready], 0
    jne .frame
    inc [video_empty_frames]
    cmp [video_empty_frames], 90
    jb .done
    log_error mf_log_timeout,[mf_result]
    call preview_close
    cmp [mf_result],80070005h
    jne @f
    status camera_denied
    ret
@@:
    status preview_error
    ret
.frame:
    mov [video_present], 1
    mov [video_empty_frames], 0
    cmp [current_status], preview_wait
    jne @f
    status preview_ok
@@:
    invoke InvalidateRect, [main_window], video_rect, 0
.done:
    ret
endp

proc tone_close
    invoke KillTimer, [main_window], TONE_TIMER
    cmp [tone_handle], 0
    je .done
    invoke waveOutReset, [tone_handle]
    test dword [tone_header+24], 2
    jz @f
    invoke waveOutUnprepareHeader, [tone_handle], tone_header, 48
@@:
    invoke waveOutClose, [tone_handle]
    mov [tone_handle], 0
.done:
    ret
endp

proc tone_play uses rbx rsi
    call tone_close
    cmp [playback_volume], 0
    je .silent
    fastcall open_output_device, tone_handle
    test eax, eax
    jnz .error
    xor ebx, ebx
.fill:
    mov eax, ebx
    and eax, 31
    movsx eax, word [tone_wave+rax*2]
    imul eax, [playback_volume]
    cdq
    mov ecx, 100
    idiv ecx
    mov word [tone_samples+rbx*2], ax
    inc ebx
    cmp ebx, 6400
    jb .fill
    mov dword [tone_header+24], 0
    invoke waveOutPrepareHeader, [tone_handle], tone_header, 48
    test eax, eax
    jnz .error
    invoke waveOutWrite, [tone_handle], tone_header, 48
    test eax, eax
    jnz .error
    mov [tone_ticks], 20
    invoke SetTimer, [main_window], TONE_TIMER, 100, 0
    test rax, rax
    jz .error
    status tone_wait
    ret
.silent:
    status tone_silent
    ret
.error:
    call tone_close
    status tone_error
    ret
endp

proc tone_poll
    cmp [tone_handle], 0
    je .done
    test dword [tone_header+24], 1
    jnz .played
    dec [tone_ticks]
    jnz .done
    call tone_close
    status tone_error
    ret
.played:
    call tone_close
    status tone_ok
.done:
    ret
endp
