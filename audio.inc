MIC_TIMER = 1
MIC_BUFFER_BYTES = 3200

proc mic_start, owner
    mov [owner], rcx
    mov [mic_peak], 0
    fastcall open_call_input, mic_handle
    test eax, eax
    jnz .failed
    mov dword [mic_header+24], 0
    invoke waveInPrepareHeader, [mic_handle], mic_header, 48
    test eax, eax
    jnz .cleanup
    invoke waveInAddBuffer, [mic_handle], mic_header, 48
    test eax, eax
    jnz .cleanup
    invoke waveInStart, [mic_handle]
    test eax, eax
    jnz .cleanup
    invoke SetTimer, [owner], MIC_TIMER, 50, 0
    test rax, rax
    jz .timer_error
    mov [mic_wait_ticks], 0
    mov [mic_state], mic_wait_label
    ret
.timer_error:
    invoke GetLastError
    log_error log_mic_timer, eax
    jmp .close
.cleanup:
    log_error log_capture, eax
.close:
    fastcall mic_stop, [owner]
    jmp .reset
.failed:
    log_error log_capture, eax
.reset:
    mov [mic_test], 0
    mov [mic_state], mic_error_label
    ret
endp

proc mic_stop, owner
    invoke KillTimer, rcx, MIC_TIMER
    cmp [mic_handle], 0
    je .clear_level
    invoke waveInReset, [mic_handle]
    test dword [mic_header+24], 2   ; WHDR_PREPARED
    jz .close
    invoke waveInUnprepareHeader, [mic_handle], mic_header, 48
.close:
    invoke waveInClose, [mic_handle]
    mov [mic_handle], 0
.clear_level:
    mov [mic_peak], 0
    ret
endp

proc mic_poll, owner
    mov [owner], rcx
    cmp [mic_handle], 0
    je .done
    test dword [mic_header+24], 1   ; WHDR_DONE
    jnz .received
    inc [mic_wait_ticks]
    cmp [mic_wait_ticks], 40
    jb .done
    mov eax, 1460
    jmp .failed
.received:
    mov [mic_wait_ticks], 0
    mov ecx, dword [mic_header+12]
    cmp ecx, MIC_BUFFER_BYTES
    jbe .valid
    xor eax, eax
    jmp .failed
.valid:
    shr ecx, 1
    xor edx, edx
    lea r8, [mic_samples]
    test ecx, ecx
    jz .peak
.sample:
    movsx eax, word [r8]
    test eax, eax
    jns .absolute
    neg eax
.absolute:
    cmp edx, eax
    cmovb edx, eax
    add r8, 2
    dec ecx
    jnz .sample
.peak:
    imul edx, 100
    shr edx, 15
    mov [mic_peak], edx
    mov [mic_state], mic_level_label
    test edx, edx
    jnz @f
    mov [mic_state], mic_quiet_label
@@:
    invoke waveInAddBuffer, [mic_handle], mic_header, 48
    test eax, eax
    jnz .failed
    call render_mic
.done:
    ret
.failed:
    log_error log_capture_write, eax
    fastcall mic_stop, [owner]
    mov [mic_test], 0
    mov [mic_state], mic_error_label
    call render_mic
    ret
endp

proc render_mic
    lea rdx, [mic_test_label]
    cmp [mic_test], 0
    je .test_caption
    lea rdx, [mic_stop_label]
.test_caption:
    mov eax, [ui_language]
    invoke SetWindowTextW, [mic_test_button], qword [rdx+rax*8]
    lea rdx, [mic_mute_label]
    cmp [mic_muted], 0
    je .mute_caption
    lea rdx, [mic_unmute_label]
.mute_caption:
    mov eax, [ui_language]
    invoke SetWindowTextW, [mic_mute_button], qword [rdx+rax*8]
    mov eax, [ui_language]
    mov rdx, [mic_state]
    mov rdx, [rdx+rax*8]
    cmp [mic_state], mic_level_label
    jne .state_caption
    invoke wsprintfW, mic_display, rdx, [mic_peak]
    lea rdx, [mic_display]
.state_caption:
    invoke SetWindowTextW, [mic_status], rdx
    ret
endp
